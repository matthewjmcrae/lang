#include "TypeCheckerInternal.hpp"

#include "noria/Builtins.hpp"
#include "noria/Constraints.hpp"
#include "noria/Diagnostic.hpp"
#include "noria/Monomorphize.hpp"
#include "noria/SemanticTables.hpp"

#include "TypeCheckerSupport.hpp"
#include <algorithm>
#include <limits>
#include <optional>
#include <sstream>
#include <unordered_map>
#include <unordered_set>
#include <utility>

namespace noria {

  using namespace typecheck_detail;

  StatementChecker::StatementChecker(TypeCheckContext& context, TypeRelations& relations,
                                     DeclarationChecker& declarations, ExpressionChecker& expressions,
                                     PlaceChecker& places, StructChecker& structs)
      : TypeCheckComponent(context), relations_(relations), declarations_(declarations),
        expressions_(expressions), places_(places), structs_(structs) {}

  namespace {

    // Finds a `?` call that is not the whole expression.
    class NestedPropagateFinder final : public internal::ExpressionOnlyVisitor {
    public:
      using internal::ExpressionOnlyVisitor::visit;
      explicit NestedPropagateFinder(const ast::Expression& root)
          : ExpressionOnlyVisitor("typecheck"), root_(root) {}

      bool found() const { return found_; }

      void visit(const ast::IntegerLiteral&) override {}
      void visit(const ast::FloatLiteral&) override {}
      void visit(const ast::StringLiteral&) override {}
      void visit(const ast::BoolLiteral&) override {}
      void visit(const ast::IdentifierExpression&) override {}
      void visit(const ast::UnaryExpression& node) override { node.operand->accept(*this); }
      void visit(const ast::CastExpression& node) override { node.expression->accept(*this); }
      void visit(const ast::FieldAccessExpression& node) override { node.base->accept(*this); }

      void visit(const ast::BinaryExpression& node) override {
        node.left->accept(*this);
        node.right->accept(*this);
      }

      void visit(const ast::CallExpression& node) override {
        if (node.propagatesInvalidInput && &node != &root_) {
          found_ = true;
        }
        for (const auto& argument : node.arguments) {
          argument->accept(*this);
        }
      }

      void visit(const ast::ArrayLiteral& node) override {
        for (const auto& element : node.elements) {
          element->accept(*this);
        }
      }

      void visit(const ast::IndexExpression& node) override {
        node.base->accept(*this);
        node.index->accept(*this);
      }

      void visit(const ast::StructLiteral& node) override {
        for (const auto& field : node.fields) {
          field.value->accept(*this);
        }
      }

    private:
      const ast::Expression& root_;
      bool found_ = false;
    };

  } // namespace

  // Only a function that can return INVALID_INPUT can hold a `?`, so the walk is skipped
  // everywhere else.
  bool StatementChecker::nestsPropagatingCall(const ast::Expression& expression) const {
    const ast::Function* function = session().currentFunction;
    if (function == nullptr || !function->canReturnInvalidInput) {
      return false;
    }
    NestedPropagateFinder finder(expression);
    expression.accept(finder);
    return finder.found();
  }

  // Checks an expression owned by a statement. A `?` call may be the whole expression. Deeper
  // in, its early return would abandon temporaries already built for the expression, so every
  // value must then be a scalar (ExpressionChecker::checkRvalue enforces it).
  Type StatementChecker::checkStatementExpression(const ast::Expression& expression,
                                                  std::optional<Type> expected) {
    if (!nestsPropagatingCall(expression)) {
      return expressions_.checkRvalue(expression, std::move(expected));
    }
    session().invalidInput.requireScalarValues = true;
    const Type type = expressions_.checkRvalue(expression, std::move(expected));
    session().invalidInput.requireScalarValues = false;
    return type;
  }

  // A call that is the whole value being stored may return INVALID_INPUT unchecked, because
  // the next statement has to check the local.
  void StatementChecker::acknowledgeWholeCall(const ast::Expression& value) {
    const auto* call = dynamic_cast<const ast::CallExpression*>(&value);
    if (call != nullptr && !call->propagatesInvalidInput) {
      session().invalidInput.acknowledgedCall = call;
      session().invalidInput.acknowledgedCallCanReturnInvalidInput = false;
    }
  }

  // Ends the acknowledgement; true if the stored call can return INVALID_INPUT.
  bool StatementChecker::takeAcknowledgedCall() {
    TypeCheckSession::InvalidInputRules& rules = session().invalidInput;
    rules.acknowledgedCall = nullptr;
    return std::exchange(rules.acknowledgedCallCanReturnInvalidInput, false);
  }

  void StatementChecker::expectInvalidCheck(const std::string& local, SourceLocation location) {
    session().invalidInput.uncheckedLocal = &local;
    session().invalidInput.uncheckedLocation = std::move(location);
  }

  // `statements[index]` stored a call that can return INVALID_INPUT. The next statement must
  // be `if INVALID(local)`, so the local is never read before it is checked.
  void StatementChecker::requireInvalidCheckFollows(
      const std::vector<std::unique_ptr<ast::Statement>>& statements, size_t index) {
    TypeCheckSession::InvalidInputRules& rules = session().invalidInput;
    const std::string& local = *rules.uncheckedLocal;
    rules.uncheckedLocal = nullptr;

    const ast::CallExpression* check = nullptr;
    if (index + 1 < statements.size()) {
      if (const auto* next = dynamic_cast<const ast::IfStatement*>(statements[index + 1].get())) {
        check = dynamic_cast<const ast::CallExpression*>(next->condition.get());
      }
    }

    const std::string_view invalidName =
        builtinSignatures[static_cast<size_t>(BuiltinId::Invalid)].name;
    const ast::IdentifierExpression* checked = nullptr;
    if (check != nullptr && check->callee == invalidName && check->arguments.size() == 1) {
      checked = dynamic_cast<const ast::IdentifierExpression*>(check->arguments[0].get());
    }
    if (checked == nullptr || checked->name != local) {
      throw CompileError(formatDiagnostic(rules.uncheckedLocation, DiagnosticStage::TypeCheck,
                                          "'" + local +
                                              "' may be INVALID_INPUT; the next statement must be "
                                              "'if INVALID(" +
                                              local + ")'"));
    }
    rules.expectedCheck = check;
  }

  StatementChecker::StatementVisitor::StatementVisitor(StatementChecker& state, Type expectedReturnType)
      : StatementOnlyVisitor("typecheck"), state_(state),
        expectedReturnType_(expectedReturnType) {}

  void StatementChecker::StatementVisitor::visit(const ast::LetStatement& letStatement) {
    const bool allowInternal = state_.isStdlibContext();
    std::optional<Type> declaredType = letStatement.declaredType;
    if (declaredType) {
      state_.requireKnownType(*declaredType, letStatement.location, nullptr, false,
                                allowInternal);
    }

    Type localType;
    bool mayBeInvalidInput = false;
    if (letStatement.initializer) {
      state_.acknowledgeWholeCall(*letStatement.initializer);
      const Type initializerType =
          state_.checkStatementExpression(*letStatement.initializer, declaredType);
      mayBeInvalidInput = state_.takeAcknowledgedCall();
      if (declaredType) {
        localType = *declaredType;
        if (!state_.isAssignable(localType, initializerType)) {
          throw CompileError(
              formatDiagnostic(letStatement.initializer->location, DiagnosticStage::TypeCheck,
                               "cannot initialize '" + letStatement.name + "' of type " +
                                   localType.name() + " with " + initializerType.name()));
        }
      } else {
        localType = initializerType;
        if (localType == Type::voidType()) {
          throw CompileError(formatDiagnostic(
              letStatement.initializer->location, DiagnosticStage::TypeCheck,
              "cannot infer local variable '" + letStatement.name + "' from void initializer"));
        }
        state_.requireKnownType(localType, letStatement.location, nullptr, false, allowInternal);
      }
    } else {
      if (!declaredType) {
        throw CompileError(formatDiagnostic(letStatement.location, DiagnosticStage::TypeCheck,
                                            "local declaration '" + letStatement.name +
                                                "' requires a type or initializer"));
      }
      localType = *declaredType;
      state_.requireDefaultInitializable(localType, letStatement.location);
    }

    if (localType == Type::voidType()) {
      throw CompileError(
          formatDiagnostic(letStatement.location, DiagnosticStage::TypeCheck,
                           "local variable '" + letStatement.name + "' cannot have type void"));
    }

    if (!state_.declareLocal(letStatement.name, localType)) {
      throw CompileError(formatDiagnostic(letStatement.location, DiagnosticStage::TypeCheck,
                                          "duplicate local variable '" + letStatement.name + "'"));
    }
    state_.requireContainerOwnershipOps(localType, letStatement.location);
    if (mayBeInvalidInput) {
      state_.expectInvalidCheck(letStatement.name, letStatement.location);
    }

    returned_ = false;
  }

  void StatementChecker::StatementVisitor::visit(const ast::AssignmentStatement& assignmentStatement) {
    const auto* local =
        dynamic_cast<const ast::IdentifierExpression*>(assignmentStatement.lhs.get());

    // A `?` in the target can return early while the value is held, so both sides must then
    // be scalar.
    const bool propagatesInTarget = state_.nestsPropagatingCall(*assignmentStatement.lhs);
    state_.session().invalidInput.requireScalarValues = propagatesInTarget;
    const auto place = state_.checkPlace(*assignmentStatement.lhs);
    if (local != nullptr) {
      state_.acknowledgeWholeCall(*assignmentStatement.rhs);
    }
    const Type valueType =
        propagatesInTarget ? state_.checkRvalue(*assignmentStatement.rhs, place.type)
                           : state_.checkStatementExpression(*assignmentStatement.rhs, place.type);
    state_.session().invalidInput.requireScalarValues = false;
    const bool mayBeInvalidInput = state_.takeAcknowledgedCall();

    if (!state_.isAssignable(place.type, valueType)) {
      throw CompileError(formatDiagnostic(assignmentStatement.rhs->location,
                                          DiagnosticStage::TypeCheck,
                                          "cannot assign " + valueType.name() + " to variable '" +
                                              place.name + "' of type " + place.type.name()));
    }

    if (local != nullptr) {
      // Assigning the whole local replaces an INVALID_INPUT it held.
      state_.scopes().clearInvalid(local->name);
      if (mayBeInvalidInput) {
        state_.expectInvalidCheck(local->name, assignmentStatement.location);
      }
    }

    returned_ = false;
  }

  void StatementChecker::StatementVisitor::visit(const ast::ReturnStatement& returnStatement) {
    if (returnStatement.invalidInput) {
      state_.requireMayReturnInvalidInput(returnStatement.location);
      returned_ = true;
      return;
    }

    if (!returnStatement.expression) {
      if (expectedReturnType_ != Type::voidType()) {
        throw CompileError(formatDiagnostic(returnStatement.location, DiagnosticStage::TypeCheck,
                                            "non-void function must return a value"));
      }
      returned_ = true;
      return;
    }

    if (expectedReturnType_ == Type::voidType()) {
      throw CompileError(formatDiagnostic(returnStatement.location, DiagnosticStage::TypeCheck,
                                          "void function cannot return a value"));
    }

    const Type returnType =
        state_.checkStatementExpression(*returnStatement.expression, expectedReturnType_);

    if (!state_.isAssignable(expectedReturnType_, returnType)) {
      throw CompileError(
          formatDiagnostic(returnStatement.expression->location, DiagnosticStage::TypeCheck,
                           "return type " + returnType.name() + " does not match expected " +
                               expectedReturnType_.name()));
    }

    returned_ = true;
  }

  // `return INVALID_INPUT;` fits any return type, but nothing could check it from `main` or a
  // test, and a marker (`[[allvalid]]` or `[[assumevalid]]`) promises it never happens.
  void StatementChecker::requireMayReturnInvalidInput(SourceLocation location) const {
    const ast::Function* function = session().currentFunction;
    if (function == nullptr) {
      throw CompileError("typecheck: internal error: return checked outside a function");
    }

    std::string message;
    if (function->test) {
      message = "test '" + function->test->name + "' cannot return INVALID_INPUT";
    } else if (function->name == "main") {
      message = "entry point 'main' cannot return INVALID_INPUT";
    } else if (function->marker != ast::FunctionMarker::None) {
      message = "'" + std::string(ast::functionMarkerSpelling(function->marker)) + "' function '" +
                function->name + "' cannot return INVALID_INPUT";
    } else {
      return;
    }
    throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck, message));
  }

  void StatementChecker::StatementVisitor::visit(const ast::IfStatement& ifStatement) {
    // Set when this is the `if INVALID(local)` that must follow a stored call.
    const ast::CallExpression* invalidCheck = state_.session().invalidInput.expectedCheck;
    if (invalidCheck != ifStatement.condition.get()) {
      invalidCheck = nullptr;
    }

    const Type conditionType = state_.checkStatementExpression(*ifStatement.condition);
    if (conditionType != Type::boolean()) {
      throw CompileError(
          formatDiagnostic(ifStatement.condition->location, DiagnosticStage::TypeCheck,
                           "if condition must be bool, got " + conditionType.name()));
    }

    ScopeStack& scopes = state_.scopes();
    if (invalidCheck == nullptr && !scopes.hasInvalidLocals()) {
      const bool thenReturns = [&] {
        auto scope = state_.scopeFrame();
        return state_.checkStatements(ifStatement.thenBranch, expectedReturnType_);
      }();

      const bool elseReturns = [&] {
        auto scope = state_.scopeFrame();
        return state_.checkStatements(ifStatement.elseBranch, expectedReturnType_);
      }();

      returned_ = thenReturns && elseReturns;
      return;
    }

    // Some local holds INVALID_INPUT here or in the then-branch. It stays invalid after the
    // `if` unless each branch assigns it or returns.
    const std::vector<ScopeStack::InvalidLocal> invalidBefore = scopes.invalidLocals();

    bool thenReturns = false;
    {
      auto scope = state_.scopeFrame();
      // The binding, not the name: the block may declare another local with the same name.
      std::optional<ScopeStack::InvalidLocal> checkedLocal;
      if (invalidCheck != nullptr) {
        checkedLocal = scopes.markInvalid(
            static_cast<const ast::IdentifierExpression&>(*invalidCheck->arguments[0]).name);
      }
      thenReturns = state_.checkStatements(ifStatement.thenBranch, expectedReturnType_);
      if (checkedLocal && !thenReturns && scopes.isInvalid(*checkedLocal)) {
        throw CompileError(formatDiagnostic(
            ifStatement.location, DiagnosticStage::TypeCheck,
            "'" + checkedLocal->name +
                "' is still INVALID_INPUT at the end of this block; assign it or return"));
      }
    }
    std::vector<ScopeStack::InvalidLocal> invalidAfterThen;
    if (!thenReturns) {
      invalidAfterThen = scopes.invalidLocals();
    }

    scopes.setInvalidLocals(invalidBefore);
    bool elseReturns = false;
    {
      auto scope = state_.scopeFrame();
      elseReturns = state_.checkStatements(ifStatement.elseBranch, expectedReturnType_);
    }
    if (elseReturns) {
      scopes.setInvalidLocals({});
    }
    scopes.addInvalidLocals(invalidAfterThen);

    returned_ = thenReturns && elseReturns;
  }

  void StatementChecker::StatementVisitor::visit(const ast::WhileStatement& whileStatement) {
    const Type conditionType = state_.checkStatementExpression(*whileStatement.condition);
    if (conditionType != Type::boolean()) {
      throw CompileError(
          formatDiagnostic(whileStatement.condition->location, DiagnosticStage::TypeCheck,
                           "while condition must be bool, got " + conditionType.name()));
    }

    ScopeStack& scopes = state_.scopes();
    if (!scopes.hasInvalidLocals()) {
      auto scope = state_.scopeFrame();
      state_.checkStatements(whileStatement.body, expectedReturnType_);
      returned_ = false;
      return;
    }

    // The body may not run, so an assignment inside it cannot make a local valid afterwards.
    const std::vector<ScopeStack::InvalidLocal> invalidBefore = scopes.invalidLocals();
    {
      auto scope = state_.scopeFrame();
      state_.checkStatements(whileStatement.body, expectedReturnType_);
    }
    scopes.setInvalidLocals(invalidBefore);
    returned_ = false;
  }

  void StatementChecker::StatementVisitor::visit(const ast::ExpressionStatement& expressionStatement) {
    if (dynamic_cast<const ast::CallExpression*>(expressionStatement.expression.get()) == nullptr) {
      throw CompileError(formatDiagnostic(expressionStatement.location, DiagnosticStage::TypeCheck,
                                          "expression statement must be a function call"));
    }

    const Type expressionType = state_.checkStatementExpression(*expressionStatement.expression);
    if (expressionType != Type::voidType()) {
      throw CompileError(formatDiagnostic(expressionStatement.expression->location,
                                          DiagnosticStage::TypeCheck,
                                          "expression statement must call a void function"));
    }

    returned_ = false;
  }

} // namespace noria
