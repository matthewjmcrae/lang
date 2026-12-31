#include "TypeCheckerInternal.hpp"

#include "noria/Builtins.hpp"
#include "noria/Diagnostic.hpp"

#include <algorithm>
#include <memory>
#include <stddef.h>
#include <string>
#include <vector>

namespace noria::typecheck_detail {

  namespace {

    // Appends every call in the visited statements, in visit order.
    class CalleeCollector final : public ast::AstVisitor {
    public:
      explicit CalleeCollector(std::vector<const ast::CallExpression*>& calls) : calls_(calls) {}

      void visitStatements(const std::vector<std::unique_ptr<ast::Statement>>& statements) {
        for (const auto& statement : statements) {
          statement->accept(*this);
        }
      }

      void visit(const ast::IntegerLiteral&) override {}
      void visit(const ast::FloatLiteral&) override {}
      void visit(const ast::StringLiteral&) override {}
      void visit(const ast::BoolLiteral&) override {}
      void visit(const ast::IdentifierExpression&) override {}
      void visit(const ast::UnaryExpression& node) override { node.operand->accept(*this); }
      void visit(const ast::CastExpression& node) override { node.expression->accept(*this); }

      void visit(const ast::BinaryExpression& node) override {
        node.left->accept(*this);
        node.right->accept(*this);
      }

      void visit(const ast::CallExpression& node) override {
        calls_.push_back(&node);
        visitExpressions(node.arguments);
      }

      void visit(const ast::ArrayLiteral& node) override { visitExpressions(node.elements); }

      void visit(const ast::IndexExpression& node) override {
        node.base->accept(*this);
        node.index->accept(*this);
      }

      void visit(const ast::StructLiteral& node) override {
        for (const auto& field : node.fields) {
          field.value->accept(*this);
        }
      }

      void visit(const ast::FieldAccessExpression& node) override { node.base->accept(*this); }

      void visit(const ast::ReturnStatement& node) override { visitOptional(node.expression); }
      void visit(const ast::LetStatement& node) override { visitOptional(node.initializer); }

      void visit(const ast::IfStatement& node) override {
        node.condition->accept(*this);
        visitStatements(node.thenBranch);
        visitStatements(node.elseBranch);
      }

      void visit(const ast::WhileStatement& node) override {
        node.condition->accept(*this);
        visitStatements(node.body);
      }

      void visit(const ast::AssignmentStatement& node) override {
        node.lhs->accept(*this);
        node.rhs->accept(*this);
      }

      void visit(const ast::ExpressionStatement& node) override { node.expression->accept(*this); }

    private:
      void visitExpressions(const std::vector<std::unique_ptr<ast::Expression>>& expressions) {
        for (const auto& expression : expressions) {
          expression->accept(*this);
        }
      }

      void visitOptional(const std::unique_ptr<ast::Expression>& expression) {
        if (expression) {
          expression->accept(*this);
        }
      }

      std::vector<const ast::CallExpression*>& calls_;
    };

    [[noreturn]] void throwTestError(SourceLocation location, const std::string& message) {
      throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck, message));
    }

    bool definesFunction(const ast::Module& module, size_t firstTest, const std::string& name) {
      const auto programEnd = module.functions.begin() + static_cast<std::ptrdiff_t>(firstTest);
      return std::any_of(module.functions.begin(), programEnd,
                         [&](const ast::Function& function) { return function.name == name; });
    }

    // Whether `from` calls `to`, directly or through other functions in the program. Only
    // names are followed, so every implementation of a generic family counts.
    bool callGraphReaches(const ast::Module& module, size_t firstTest, const std::string& from,
                          const std::string& to) {
      // `reached` doubles as the work list: every name before `next` has had its bodies walked.
      std::vector<std::string> reached{from};
      std::vector<const ast::CallExpression*> calls;
      for (size_t next = 0; next < reached.size(); ++next) {
        const std::string name = reached[next];
        calls.clear();
        CalleeCollector collector(calls);
        for (size_t index = 0; index < firstTest; ++index) {
          if (module.functions[index].name == name) {
            collector.visitStatements(module.functions[index].body);
          }
        }

        for (const ast::CallExpression* call : calls) {
          const std::string& callee = call->callee;
          if (callee == to) {
            return true;
          }
          if (lookupBuiltin(callee) == nullptr &&
              std::find(reached.begin(), reached.end(), callee) == reached.end()) {
            reached.push_back(callee);
          }
        }
      }
      return false;
    }

    // Whether `name` is defined in the program, and every definition of it (a generic family
    // can have several) is declared `util`. `main` never counts: the test runner replaces it.
    bool isUtilFunction(const ast::Module& module, size_t firstTest, const std::string& name) {
      if (name == "main") {
        return false;
      }
      bool found = false;
      for (size_t index = 0; index < firstTest; ++index) {
        const ast::Function& function = module.functions[index];
        if (function.name == name) {
          if (function.keyword != ast::FunctionKeyword::Util) {
            return false;
          }
          found = true;
        }
      }
      return found;
    }

  } // namespace

  size_t moveTestsToEnd(ast::Module& module) {
    // Tests go last so that dropping them later never shifts the index of another function.
    const auto firstTest = std::stable_partition(
        module.functions.begin(), module.functions.end(),
        [](const ast::Function& function) { return !function.test.has_value(); });
    return static_cast<size_t>(firstTest - module.functions.begin());
  }

  std::vector<std::string> checkTestDeclarations(const ast::Module& module, size_t firstTest) {
    for (size_t index = firstTest; index < module.functions.size(); ++index) {
      const ast::Function& function = module.functions[index];
      const ast::TestDecl& test = *function.test;

      if (!definesFunction(module, firstTest, test.target)) {
        throwTestError(test.targetLocation, "unknown test target '" + test.target + "'");
      }
      if (test.target == "main") {
        throwTestError(test.targetLocation, "cannot test entry point 'main'");
      }
      // `noria test` replaces `main` with the test runner, so a target must not call it.
      if (callGraphReaches(module, firstTest, test.target, "main")) {
        throwTestError(test.targetLocation, "test target '" + test.target +
                                                "' calls entry point 'main', which a test cannot run");
      }
      if (definesFunction(module, firstTest, function.name)) {
        throwTestError(test.nameLocation, "test '" + test.name + "' conflicts with function '" +
                                              function.name + "'");
      }
      // Several tests may share a target, but each needs its own name.
      for (size_t earlier = firstTest; earlier < index; ++earlier) {
        if (module.functions[earlier].test->name == test.name) {
          throwTestError(test.nameLocation, "duplicate test '" + test.name + "'");
        }
      }
    }

    // Any test may call a util function, so each one the tests call is checked once here.
    // Other callees are rejected at the call while the test body is type-checked.
    std::vector<std::string> utilities;
    std::vector<const ast::CallExpression*> calls;
    for (size_t index = firstTest; index < module.functions.size(); ++index) {
      const ast::TestDecl& test = *module.functions[index].test;
      calls.clear();
      CalleeCollector collector(calls);
      collector.visitStatements(module.functions[index].body);
      for (const ast::CallExpression* call : calls) {
        const std::string& callee = call->callee;
        if (call->callsTestTarget || !isUtilFunction(module, firstTest, callee) ||
            std::find(utilities.begin(), utilities.end(), callee) != utilities.end()) {
          continue;
        }
        // `noria test` replaces `main` with the test runner, so the call would recurse into it.
        if (callGraphReaches(module, firstTest, callee, "main")) {
          throwTestError(call->location, "test '" + test.name + "' cannot call util '" + callee +
                                             "', which calls entry point 'main'");
        }
        utilities.push_back(callee);
      }
    }
    std::sort(utilities.begin(), utilities.end());
    return utilities;
  }

} // namespace noria::typecheck_detail
