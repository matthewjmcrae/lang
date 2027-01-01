#pragma once

#include <memory>
#include <optional>
#include <stdint.h>
#include <string>
#include <string_view>
#include <vector>

#include "Token.hpp"
#include "noria/AstVisitor.hpp"
#include "noria/Types.hpp"

namespace noria::ast {

  struct ASTNode {
    virtual ~ASTNode() = default;

    virtual void accept(AstVisitor& visitor) const = 0; //REVIEW:: why does this have to be pure virtual lots of duplication in subclasses, they all just visit *this
    virtual void accept(AstMutator& visitor) = 0;
  };

  struct Expression : ASTNode {
    explicit Expression(SourceLocation location) : location(location) {}
    virtual ~Expression() = 0;

    SourceLocation location;
  };

  inline Expression::~Expression() = default;

  struct IntegerLiteral final : Expression {
    IntegerLiteral(int64_t value, SourceLocation location)
        : Expression(location), value(value) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    int64_t value;
  };

  struct FloatLiteral final : Expression {
    FloatLiteral(double value, SourceLocation location) : Expression(location), value(value) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    double value;
  };

  struct StringLiteral final : Expression {
    StringLiteral(std::string value, SourceLocation location)
        : Expression(location), value(std::move(value)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::string value;
  };

  struct BoolLiteral final : Expression {
    BoolLiteral(bool value, SourceLocation location) : Expression(location), value(value) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    bool value;
  };

  enum class BinaryOperator {
    Add,
    Subtract,
    Multiply,
    Divide,
    Modulo,
    And,
    Or,
    BitAnd,
    BitOr,
    BitXor,
    Shl,
    Shr,
    Less,
    LessEqual,
    Greater,
    GreaterEqual,
    Equal,
    NotEqual,
  };

  enum class UnaryOperator {
    Negate,
    Not,
    BitNot,
  };

  struct UnaryExpression final : Expression {
    UnaryExpression(UnaryOperator op, std::unique_ptr<Expression> operand, SourceLocation location)
        : Expression(location), op(op), operand(std::move(operand)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    UnaryOperator op;
    std::unique_ptr<Expression> operand;
  };

  struct CastExpression final : Expression {
    CastExpression(std::unique_ptr<Expression> expression, Type targetType, SourceLocation location)
        : Expression(location), expression(std::move(expression)),
          targetType(std::move(targetType)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> expression;
    Type targetType;
  };

  struct BinaryExpression final : Expression {
    BinaryExpression(BinaryOperator op, std::unique_ptr<Expression> left,
                     std::unique_ptr<Expression> right, SourceLocation location)
        : Expression(location), op(op), left(std::move(left)), right(std::move(right)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    BinaryOperator op;
    std::unique_ptr<Expression> left;
    std::unique_ptr<Expression> right;
  };

  struct IdentifierExpression final : Expression {
    IdentifierExpression(std::string name, SourceLocation location)
        : Expression(location), name(std::move(name)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::string name;
  };

  struct CallExpression final : Expression {
    CallExpression(std::string callee, std::vector<std::unique_ptr<Expression>> arguments,
                   SourceLocation location)
        : Expression(location), callee(std::move(callee)), arguments(std::move(arguments)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::string callee;
    std::vector<std::unique_ptr<Expression>> arguments;
    // True for `@name(...)`, which calls the enclosing test's target.
    bool callsTestTarget = false;
    // True for `name(...)?`: if the call returns INVALID_INPUT, so does the enclosing function.
    bool propagatesInvalidInput = false;
  };

  struct ArrayLiteral final : Expression {
    ArrayLiteral(std::vector<std::unique_ptr<Expression>> elements, SourceLocation location)
        : Expression(location), elements(std::move(elements)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::vector<std::unique_ptr<Expression>> elements;
  };

  struct IndexExpression final : Expression {
    IndexExpression(std::unique_ptr<Expression> base, std::unique_ptr<Expression> index,
                    SourceLocation location)
        : Expression(location), base(std::move(base)), index(std::move(index)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> base;
    std::unique_ptr<Expression> index;
    mutable std::optional<std::pair<StandardContainer, Type>> standardContainer;
  };

  struct StructLiteralField {
    std::string name;
    std::unique_ptr<Expression> value;
    SourceLocation location;
  };

  struct StructLiteral final : Expression {
    StructLiteral(std::string structName, std::vector<Type> typeArgs,
                  std::vector<StructLiteralField> fields, SourceLocation location)
        : Expression(location), structName(std::move(structName)), typeArgs(std::move(typeArgs)),
          fields(std::move(fields)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::string structName;
    std::vector<Type> typeArgs;
    std::vector<StructLiteralField> fields;
  };

  struct FieldAccessExpression final : Expression {
    FieldAccessExpression(std::unique_ptr<Expression> base, std::string fieldName,
                          SourceLocation location)
        : Expression(location), base(std::move(base)), fieldName(std::move(fieldName)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> base;
    std::string fieldName;
  };

  struct Statement : ASTNode {
    explicit Statement(SourceLocation location) : location(location) {}
    virtual ~Statement() = 0;

    SourceLocation location;
  };

  inline Statement::~Statement() = default;

  struct ReturnStatement final : Statement {
    ReturnStatement(std::unique_ptr<Expression> expression, SourceLocation location)
        : Statement(location), expression(std::move(expression)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    // A null expression represents a bare `return;` from a void function.
    std::unique_ptr<Expression> expression;
    // True for `return INVALID_INPUT;`, which has no expression whatever the return type.
    bool invalidInput = false;
  };

  struct LetStatement final : Statement {
    LetStatement(std::string name, std::optional<Type> declaredType,
                 std::unique_ptr<Expression> initializer, SourceLocation location)
        : Statement(location), name(std::move(name)), declaredType(std::move(declaredType)),
          initializer(std::move(initializer)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::string name;
    std::optional<Type> declaredType;
    std::unique_ptr<Expression> initializer;
  };

  struct IfStatement final : Statement {
    IfStatement(std::unique_ptr<Expression> condition,
                std::vector<std::unique_ptr<Statement>> thenBranch,
                std::vector<std::unique_ptr<Statement>> elseBranch, SourceLocation location)
        : Statement(location), condition(std::move(condition)), thenBranch(std::move(thenBranch)),
          elseBranch(std::move(elseBranch)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> condition;
    std::vector<std::unique_ptr<Statement>> thenBranch;
    std::vector<std::unique_ptr<Statement>> elseBranch;
  };

  struct WhileStatement final : Statement {
    WhileStatement(std::unique_ptr<Expression> condition,
                   std::vector<std::unique_ptr<Statement>> body, SourceLocation location)
        : Statement(location), condition(std::move(condition)), body(std::move(body)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> condition;
    std::vector<std::unique_ptr<Statement>> body;
  };

  struct AssignmentStatement final : Statement {
    AssignmentStatement(std::unique_ptr<Expression> lhs, std::unique_ptr<Expression> rhs,
                        SourceLocation location)
        : Statement(location), lhs(std::move(lhs)), rhs(std::move(rhs)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> lhs;
    std::unique_ptr<Expression> rhs;
  };

  struct ExpressionStatement final : Statement {
    ExpressionStatement(std::unique_ptr<Expression> expression, SourceLocation location)
        : Statement(location), expression(std::move(expression)) {}

    void accept(AstVisitor& visitor) const override { visitor.visit(*this); }
    void accept(AstMutator& visitor) override { visitor.visit(*this); }

    std::unique_ptr<Expression> expression;
  };

  struct Parameter {
    std::string name;
    Type type;
    SourceLocation location;
  };

  //REVIEW: what is type parameter
  struct TypeParameter {
    std::string name;
    SourceLocation location;
  };

  enum class FieldVisibility {
    Public,
    Private,
  };

  struct StructField {
    std::string name;
    Type type;
    SourceLocation location;
    FieldVisibility visibility = FieldVisibility::Public;
  };

  struct StructDecl {
    std::string name;
    std::vector<TypeParameter> typeParams;
    std::vector<StructField> fields;
    SourceLocation location;
  };

  // What a `test` declaration adds to its function: the test's own name, and the target named
  // by the `@target` line before it. A target may have several tests; test names are unique.
  struct TestDecl {
    std::string name;
    SourceLocation nameLocation;
    std::string target;
    SourceLocation targetLocation;
  };

  // The keyword a function was declared with. `fn` carries no rule; the type checker enforces what
  // the others promise about the function (see docs/SYNTAX.md, "Functions").
  enum class FunctionKeyword : uint8_t {
    Fn,
    Util,
    Helper,
    Recfn,
  };

  // The marker before a function's keyword. Either marker promises that the function never
  // returns INVALID_INPUT, so its caller has nothing to check.
  enum class FunctionMarker : uint8_t {
    None,
    // `[[allvalid]]`: every input is valid.
    AllValid,
    // `[[assumevalid]]`: the function does not check its inputs. The `/ASSUMES:` line above it
    // states what they must be.
    AssumeValid,
  };

  // How a marker is written in source, for diagnostics. Empty for `None`.
  constexpr std::string_view functionMarkerSpelling(FunctionMarker marker) {
    switch (marker) {
    case FunctionMarker::None:
      return "";
    case FunctionMarker::AllValid:
      return "[[allvalid]]";
    case FunctionMarker::AssumeValid:
      return "[[assumevalid]]";
    }
    return "";
  }

  struct Function {
    std::string name;
    // Empty after parsing means the function's return type must be inferred during type checking.
    std::optional<Type> returnType;
    SourceLocation location;
    std::vector<TypeParameter> typeParams;
    std::vector<Parameter> parameters;
    std::vector<std::unique_ptr<Statement>> body;
    std::optional<ImplementationTag> implTag;
    // `[[allvalid]]` or `[[assumevalid]]`, when the function is declared with one.
    FunctionMarker marker = FunctionMarker::None;
    // True when the body holds `return INVALID_INPUT;` or a `?` call. The parser sets it, so it
    // is known for every function before any body is type-checked.
    bool canReturnInvalidInput = false;
    // Set only for `test` declarations. A test is a void, parameterless function named
    // `<test name>_test`, so the later stages treat it like any other function.
    std::optional<TestDecl> test;
    FunctionKeyword keyword = FunctionKeyword::Fn;
    // Source lines holding at least one token of the declaration, from its keyword to its closing
    // brace. Blank and comment-only lines are not counted. Zero for a function that was not parsed.
    uint32_t codeLineCount = 0;
  };

  struct ImportedName {
    std::string name;
    SourceLocation location;
  };

  struct ImportDecl {
    std::vector<std::string> path;
    std::vector<ImportedName> names;
    SourceLocation location;
  };

  struct Module {
    std::vector<ImportDecl> imports;
    std::vector<StructDecl> structs;
    std::vector<Function> functions;
  };

} // namespace noria::ast
