#include "noria/Ast.hpp"
#include "noria/AstPrinter.hpp"
#include "noria/AstVisitor.hpp"
#include "noria/Types.hpp"

#include <cstdlib>
#include <iostream>
#include <memory>
#include <sstream>
#include <stdint.h>
#include <string>

namespace {

  int failures = 0;

  void expect(bool condition, const char* message) {
    if (!condition) {
      std::cerr << "FAIL: " << message << '\n';
      ++failures;
    }
  }

  class CountingVisitor final : public noria::ast::AstVisitor {
  public:
    void visit(const noria::ast::IntegerLiteral&) override { ++integerLiteral_; }
    void visit(const noria::ast::FloatLiteral&) override { ++floatLiteral_; }
    void visit(const noria::ast::StringLiteral&) override { ++stringLiteral_; }
    void visit(const noria::ast::BoolLiteral&) override { ++boolLiteral_; }
    void visit(const noria::ast::UnaryExpression&) override { ++unaryExpression_; }
    void visit(const noria::ast::CastExpression&) override { ++castExpression_; }
    void visit(const noria::ast::BinaryExpression&) override { ++binaryExpression_; }
    void visit(const noria::ast::IdentifierExpression&) override { ++identifierExpression_; }
    void visit(const noria::ast::CallExpression&) override { ++callExpression_; }
    void visit(const noria::ast::ArrayLiteral&) override { ++arrayLiteral_; }
    void visit(const noria::ast::IndexExpression&) override { ++indexExpression_; }
    void visit(const noria::ast::StructLiteral&) override { ++structLiteral_; }
    void visit(const noria::ast::FieldAccessExpression&) override { ++fieldAccessExpression_; }

    void visit(const noria::ast::ReturnStatement&) override { ++returnStatement_; }
    void visit(const noria::ast::LetStatement&) override { ++letStatement_; }
    void visit(const noria::ast::IfStatement&) override { ++ifStatement_; }
    void visit(const noria::ast::WhileStatement&) override { ++whileStatement_; }
    void visit(const noria::ast::ForStatement&) override { ++forStatement_; }
    void visit(const noria::ast::BreakStatement&) override { ++breakStatement_; }
    void visit(const noria::ast::ContinueStatement&) override { ++continueStatement_; }
    void visit(const noria::ast::AssignmentStatement&) override { ++assignmentStatement_; }
    void visit(const noria::ast::ExpressionStatement&) override { ++expressionStatement_; }

    int integerLiteralCount() const { return integerLiteral_; }
    int returnStatementCount() const { return returnStatement_; }

    void expectEachOnce() const {
      expect(integerLiteral_ == 1, "IntegerLiteral visited once");
      expect(floatLiteral_ == 1, "FloatLiteral visited once");
      expect(stringLiteral_ == 1, "StringLiteral visited once");
      expect(boolLiteral_ == 1, "BoolLiteral visited once");
      expect(unaryExpression_ == 1, "UnaryExpression visited once");
      expect(castExpression_ == 1, "CastExpression visited once");
      expect(binaryExpression_ == 1, "BinaryExpression visited once");
      expect(identifierExpression_ == 1, "IdentifierExpression visited once");
      expect(callExpression_ == 1, "CallExpression visited once");
      expect(arrayLiteral_ == 1, "ArrayLiteral visited once");
      expect(indexExpression_ == 1, "IndexExpression visited once");
      expect(structLiteral_ == 1, "StructLiteral visited once");
      expect(fieldAccessExpression_ == 1, "FieldAccessExpression visited once");
      expect(returnStatement_ == 1, "ReturnStatement visited once");
      expect(letStatement_ == 1, "LetStatement visited once");
      expect(ifStatement_ == 1, "IfStatement visited once");
      expect(whileStatement_ == 1, "WhileStatement visited once");
      expect(forStatement_ == 1, "ForStatement visited once");
      expect(breakStatement_ == 1, "BreakStatement visited once");
      expect(continueStatement_ == 1, "ContinueStatement visited once");
      expect(assignmentStatement_ == 1, "AssignmentStatement visited once");
      expect(expressionStatement_ == 1, "ExpressionStatement visited once");
    }

  private:
    int integerLiteral_ = 0;
    int floatLiteral_ = 0;
    int stringLiteral_ = 0;
    int boolLiteral_ = 0;
    int unaryExpression_ = 0;
    int castExpression_ = 0;
    int binaryExpression_ = 0;
    int identifierExpression_ = 0;
    int callExpression_ = 0;
    int arrayLiteral_ = 0;
    int indexExpression_ = 0;
    int structLiteral_ = 0;
    int fieldAccessExpression_ = 0;
    int returnStatement_ = 0;
    int letStatement_ = 0;
    int ifStatement_ = 0;
    int whileStatement_ = 0;
    uint32_t forStatement_ = 0;
    uint32_t breakStatement_ = 0;
    uint32_t continueStatement_ = 0;
    int assignmentStatement_ = 0;
    int expressionStatement_ = 0;
  };

  class RenameMutableVisitor final : public noria::ast::AstMutator {
  public:
    void visit(noria::ast::IdentifierExpression& node) override { node.name = "renamed"; }
    void visit(noria::ast::LetStatement& node) override { node.name = "renamed_let"; }

    void visit(noria::ast::IntegerLiteral&) override {}
    void visit(noria::ast::FloatLiteral&) override {}
    void visit(noria::ast::StringLiteral&) override {}
    void visit(noria::ast::BoolLiteral&) override {}
    void visit(noria::ast::UnaryExpression&) override {}
    void visit(noria::ast::CastExpression&) override {}
    void visit(noria::ast::BinaryExpression&) override {}
    void visit(noria::ast::CallExpression&) override {}
    void visit(noria::ast::ArrayLiteral&) override {}
    void visit(noria::ast::IndexExpression&) override {}
    void visit(noria::ast::StructLiteral&) override {}
    void visit(noria::ast::FieldAccessExpression&) override {}

    void visit(noria::ast::ReturnStatement&) override {}
    void visit(noria::ast::IfStatement&) override {}
    void visit(noria::ast::WhileStatement&) override {}
    void visit(noria::ast::ForStatement&) override {}
    void visit(noria::ast::BreakStatement&) override {}
    void visit(noria::ast::ContinueStatement&) override {}
    void visit(noria::ast::AssignmentStatement&) override {}
    void visit(noria::ast::ExpressionStatement&) override {}
  };

  noria::ast::Module buildPrintSmokeModule() {
    using noria::SourceLocation;
    using noria::Type;
    using noria::ast::ArrayLiteral;
    using noria::ast::AssignmentStatement;
    using noria::ast::BinaryExpression;
    using noria::ast::BinaryOperator;
    using noria::ast::BoolLiteral;
    using noria::ast::BreakStatement;
    using noria::ast::CallExpression;
    using noria::ast::CastExpression;
    using noria::ast::ContinueStatement;
    using noria::ast::ExpressionStatement;
    using noria::ast::FloatLiteral;
    using noria::ast::ForStatement;
    using noria::ast::Function;
    using noria::ast::IdentifierExpression;
    using noria::ast::IfStatement;
    using noria::ast::IndexExpression;
    using noria::ast::IntegerLiteral;
    using noria::ast::LetStatement;
    using noria::ast::Module;
    using noria::ast::ReturnStatement;
    using noria::ast::StringLiteral;
    using noria::ast::UnaryExpression;
    using noria::ast::UnaryOperator;
    using noria::ast::WhileStatement;

    const SourceLocation loc{.file = {}, .line = 1, .column = 1};

    Function function;
    function.name = "visitor_smoke";
    function.returnType = Type::i32();
    function.location = loc;

    function.body.push_back(std::make_unique<LetStatement>(
        "x", Type::i32(), std::make_unique<IntegerLiteral>(1, loc), loc));

    function.body.push_back(std::make_unique<AssignmentStatement>(
        std::make_unique<IdentifierExpression>("x", loc),
        std::make_unique<IdentifierExpression>("x", loc), loc));

    std::vector<std::unique_ptr<noria::ast::Expression>> printArguments;
    printArguments.push_back(std::make_unique<StringLiteral>("ok", loc));
    function.body.push_back(std::make_unique<ExpressionStatement>(
        std::make_unique<CallExpression>("print", std::move(printArguments), loc), loc));

    function.body.push_back(std::make_unique<ReturnStatement>(
        std::make_unique<IndexExpression>(std::make_unique<StringLiteral>("ab", loc),
                                          std::make_unique<IntegerLiteral>(0, loc), loc),
        loc));

    auto ifCondition = std::make_unique<UnaryExpression>(
        UnaryOperator::Not, std::make_unique<BoolLiteral>(false, loc), loc);

    std::vector<std::unique_ptr<noria::ast::Statement>> whileBody;
    whileBody.push_back(
        std::make_unique<AssignmentStatement>(std::make_unique<IdentifierExpression>("x", loc),
                                              std::make_unique<IntegerLiteral>(2, loc), loc));

    auto whileCondition = std::make_unique<BinaryExpression>(
        BinaryOperator::Less,
        std::make_unique<CastExpression>(std::make_unique<FloatLiteral>(3.0, loc), Type::i32(),
                                         loc),
        std::make_unique<IntegerLiteral>(4, loc), loc);

    std::vector<std::unique_ptr<noria::ast::Statement>> thenBranch;
    thenBranch.push_back(
        std::make_unique<WhileStatement>(std::move(whileCondition), std::move(whileBody), loc));

    std::vector<std::unique_ptr<noria::ast::Statement>> elseBranch;
    elseBranch.push_back(std::make_unique<ReturnStatement>(
        std::make_unique<CastExpression>(
            std::make_unique<UnaryExpression>(UnaryOperator::Negate,
                                              std::make_unique<FloatLiteral>(5.0, loc), loc),
            Type::i32(), loc),
        loc));

    function.body.push_back(std::make_unique<IfStatement>(
        std::move(ifCondition), std::move(thenBranch), std::move(elseBranch), loc));

    std::vector<std::unique_ptr<noria::ast::Statement>> forBody;
    forBody.push_back(std::make_unique<ContinueStatement>(loc));
    forBody.push_back(std::make_unique<BreakStatement>(loc));
    function.body.push_back(std::make_unique<ForStatement>(
        std::make_unique<LetStatement>("i", Type::i32(), std::make_unique<IntegerLiteral>(7, loc),
                                       loc),
        std::make_unique<BoolLiteral>(true, loc),
        std::make_unique<AssignmentStatement>(std::make_unique<IdentifierExpression>("i", loc),
                                              std::make_unique<IntegerLiteral>(8, loc), loc),
        std::move(forBody), loc));

    function.body.push_back(std::make_unique<ReturnStatement>(
        std::make_unique<BinaryExpression>(BinaryOperator::Add,
                                           std::make_unique<IdentifierExpression>("x", loc),
                                           std::make_unique<IntegerLiteral>(6, loc), loc),
        loc));

    Module module;
    module.functions.push_back(std::move(function));
    Function procedure;
    procedure.name = "bare_return";
    procedure.returnType = Type::voidType();
    procedure.location = loc;
    procedure.body.push_back(std::make_unique<ReturnStatement>(nullptr, loc));
    module.functions.push_back(std::move(procedure));
    return module;
  }

  void expectLabel(const std::string& output, std::string_view label, const char* message) {
    expect(output.find(label) != std::string::npos, message);
  }

} // namespace

int main() {
  using noria::SourceLocation;
  using noria::Type;
  using noria::ast::ArrayLiteral;
  using noria::ast::AssignmentStatement;
  using noria::ast::BinaryExpression;
  using noria::ast::BinaryOperator;
  using noria::ast::BoolLiteral;
  using noria::ast::BreakStatement;
  using noria::ast::CallExpression;
  using noria::ast::CastExpression;
  using noria::ast::ContinueStatement;
  using noria::ast::ExpressionStatement;
  using noria::ast::FieldAccessExpression;
  using noria::ast::FloatLiteral;
  using noria::ast::ForStatement;
  using noria::ast::IdentifierExpression;
  using noria::ast::IfStatement;
  using noria::ast::IndexExpression;
  using noria::ast::IntegerLiteral;
  using noria::ast::LetStatement;
  using noria::ast::ReturnStatement;
  using noria::ast::StringLiteral;
  using noria::ast::StructLiteral;
  using noria::ast::StructLiteralField;
  using noria::ast::UnaryExpression;
  using noria::ast::UnaryOperator;
  using noria::ast::WhileStatement;

  const SourceLocation loc{.file = {}, .line = 1, .column = 1};
  CountingVisitor counter;

  IntegerLiteral integerLiteral(0, loc);
  FloatLiteral floatLiteral(0.0, loc);
  StringLiteral stringLiteral("s", loc);
  BoolLiteral boolLiteral(true, loc);
  IdentifierExpression identifierExpression("v", loc);
  UnaryExpression unaryExpression(UnaryOperator::Not, std::make_unique<BoolLiteral>(false, loc),
                                  loc);
  CastExpression castExpression(std::make_unique<FloatLiteral>(1.0, loc), Type::i32(), loc);
  BinaryExpression binaryExpression(BinaryOperator::Add, std::make_unique<IntegerLiteral>(1, loc),
                                    std::make_unique<IntegerLiteral>(2, loc), loc);
  std::vector<std::unique_ptr<noria::ast::Expression>> callArguments;
  callArguments.push_back(std::make_unique<StringLiteral>("a", loc));
  CallExpression callExpression("f", std::move(callArguments), loc);
  IndexExpression indexExpression(std::make_unique<StringLiteral>("x", loc),
                                  std::make_unique<IntegerLiteral>(0, loc), loc);
  std::vector<std::unique_ptr<noria::ast::Expression>> arrayElements;
  arrayElements.push_back(std::make_unique<IntegerLiteral>(1, loc));
  ArrayLiteral arrayLiteral(std::move(arrayElements), loc);
  std::vector<StructLiteralField> structFields;
  structFields.push_back(StructLiteralField{"x", std::make_unique<IntegerLiteral>(1, loc), loc});
  StructLiteral structLiteral("Point", std::vector<Type>{}, std::move(structFields), loc);
  FieldAccessExpression fieldAccessExpression(std::make_unique<IdentifierExpression>("p", loc), "x",
                                              loc);

  ReturnStatement returnStatement(std::make_unique<IntegerLiteral>(1, loc), loc);
  ReturnStatement bareReturnStatement(nullptr, loc);
  LetStatement letStatement("a", Type::i32(), std::make_unique<IntegerLiteral>(1, loc), loc);
  IfStatement ifStatement(std::make_unique<BoolLiteral>(true, loc),
                          std::vector<std::unique_ptr<noria::ast::Statement>>{},
                          std::vector<std::unique_ptr<noria::ast::Statement>>{}, loc);
  WhileStatement whileStatement(std::make_unique<BoolLiteral>(true, loc),
                                std::vector<std::unique_ptr<noria::ast::Statement>>{}, loc);
  ForStatement forStatement(nullptr, nullptr, nullptr,
                            std::vector<std::unique_ptr<noria::ast::Statement>>{}, loc);
  BreakStatement breakStatement(loc);
  ContinueStatement continueStatement(loc);
  AssignmentStatement assignmentStatement(std::make_unique<IdentifierExpression>("a", loc),
                                          std::make_unique<IntegerLiteral>(1, loc), loc);
  ExpressionStatement expressionStatement(std::make_unique<IntegerLiteral>(1, loc), loc);

  integerLiteral.accept(counter);
  floatLiteral.accept(counter);
  stringLiteral.accept(counter);
  boolLiteral.accept(counter);
  identifierExpression.accept(counter);
  unaryExpression.accept(counter);
  castExpression.accept(counter);
  binaryExpression.accept(counter);
  callExpression.accept(counter);
  arrayLiteral.accept(counter);
  structLiteral.accept(counter);
  fieldAccessExpression.accept(counter);
  indexExpression.accept(counter);
  returnStatement.accept(counter);
  letStatement.accept(counter);
  ifStatement.accept(counter);
  whileStatement.accept(counter);
  forStatement.accept(counter);
  breakStatement.accept(counter);
  continueStatement.accept(counter);
  assignmentStatement.accept(counter);
  expressionStatement.accept(counter);

  counter.expectEachOnce();

  CountingVisitor bareReturnCounter;
  bareReturnStatement.accept(bareReturnCounter);
  expect(bareReturnCounter.returnStatementCount() == 1, "Bare ReturnStatement visits normally");

  CountingVisitor baseCounter;
  const noria::ast::ASTNode& baseNode = integerLiteral;
  baseNode.accept(baseCounter);
  expect(baseCounter.integerLiteralCount() == 1, "AstVisitor dispatches through ASTNode base");

  RenameMutableVisitor renamer;
  IdentifierExpression mutableIdentifier("before", loc);
  mutableIdentifier.accept(renamer);
  expect(mutableIdentifier.name == "renamed", "MutableAstVisitor can mutate expression");

  IdentifierExpression mutableBaseIdentifier("before", loc);
  noria::ast::ASTNode& mutableBaseNode = mutableBaseIdentifier;
  mutableBaseNode.accept(renamer);
  expect(mutableBaseIdentifier.name == "renamed",
         "MutableAstVisitor can mutate through ASTNode base");

  LetStatement mutableLet("before", Type::i32(), std::make_unique<IntegerLiteral>(1, loc), loc);
  mutableLet.accept(renamer);
  expect(mutableLet.name == "renamed_let", "MutableAstVisitor can mutate statement");

  const noria::ast::Module module = buildPrintSmokeModule();
  std::ostringstream printed;
  noria::printAst(module, printed);
  const std::string output = printed.str();

  expectLabel(output, "Module", "printAst contains Module");
  expectLabel(output, "Function visitor_smoke", "printAst contains Function visitor_smoke");
  expectLabel(output, "Block", "printAst contains Block");
  expectLabel(output, "Let x: i32", "printAst contains Let x: i32");
  expectLabel(output, "Integer ", "printAst contains Integer");
  expectLabel(output, "Assign", "printAst contains Assign");
  expectLabel(output, "Identifier x", "printAst contains Identifier x");
  expectLabel(output, "ExprStmt", "printAst contains ExprStmt");
  expectLabel(output, "Call print", "printAst contains Call print");
  expectLabel(output, "Index", "printAst contains Index");
  expectLabel(output, "String \"ok\"", "printAst contains String");
  expectLabel(output, "If", "printAst contains If");
  expectLabel(output, "Condition", "printAst contains Condition");
  expectLabel(output, "Unary !", "printAst contains Unary !");
  expectLabel(output, "Bool false", "printAst contains Bool false");
  expectLabel(output, "Then", "printAst contains Then");
  expectLabel(output, "While", "printAst contains While");
  expectLabel(output, "Body", "printAst contains Body");
  expectLabel(output, "Binary <", "printAst contains Binary <");
  expectLabel(output, "Cast i32", "printAst contains Cast i32");
  expectLabel(output, "Float ", "printAst contains Float");
  expectLabel(output, "Else", "printAst contains Else");
  expectLabel(output, "Return", "printAst contains Return");
  expectLabel(output, "Unary -", "printAst contains Unary -");
  expectLabel(output, "Binary +", "printAst contains Binary +");
  expectLabel(output, "For\n", "printAst contains For");
  expectLabel(output, "Init\n", "printAst contains the for Init clause");
  expectLabel(output, "Let i: i32", "printAst prints the for initializer");
  expectLabel(output, "Step\n", "printAst contains the for Step clause");
  expectLabel(output, "Continue\n", "printAst contains Continue");
  expectLabel(output, "Break\n", "printAst contains Break");

  if (failures != 0) {
    std::cerr << failures << " visitor smoke test failure(s)\n";
    return EXIT_FAILURE;
  }

  return EXIT_SUCCESS;
}
