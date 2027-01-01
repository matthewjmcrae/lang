#include "TypeCheckerSupport.hpp"

#include "../internal/AstVisitorAdapters.hpp"
#include "noria/Diagnostic.hpp"

#include <algorithm>
#include <memory>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>
#include <vector>

namespace noria::typecheck_detail {

  namespace {

    // The most lines of code a `util` may have. Kept as one constant so that it can become a
    // project setting.
    constexpr uint32_t maxUtilCodeLines = 100;

    // Appends the name of every function called in the statements it walks, and notes whether any
    // of them is a loop. It derives from the mutator because that is the only recursive AST walker;
    // it changes nothing.
    class CalleeCollector final : public internal::RecursiveAstMutator {
    public:
      explicit CalleeCollector(std::vector<std::string_view>& callees) : callees_(callees) {}

      using internal::RecursiveAstMutator::visit;

      void visit(ast::CallExpression& node) override {
        callees_.push_back(node.callee);
        visitExpressions(node.arguments);
      }

      void visit(ast::WhileStatement& node) override {
        sawLoop_ = true;
        RecursiveAstMutator::visit(node);
      }

      void visit(ast::ForStatement& node) override {
        sawLoop_ = true;
        RecursiveAstMutator::visit(node);
      }

      bool sawLoop() const { return sawLoop_; }

      void collect(const std::vector<std::unique_ptr<ast::Statement>>& body) {
        visitStatements(body);
      }

    private:
      std::vector<std::string_view>& callees_;
      bool sawLoop_ = false;
    };

    // Sorted names of every function that a function with a different name calls.
    std::vector<std::string_view> namesCalledByOtherFunctions(ast::Module& module) {
      std::vector<std::string_view> callees;
      CalleeCollector collector(callees);
      for (ast::Function& function : module.functions) {
        const auto firstOwnCallee = static_cast<ptrdiff_t>(callees.size());
        collector.collect(function.body);
        callees.erase(std::remove(callees.begin() + firstOwnCallee, callees.end(),
                                  std::string_view{function.name}),
                      callees.end());
      }
      std::sort(callees.begin(), callees.end());
      return callees;
    }

    struct BodyFacts {
      bool callsItself = false;
      bool hasLoop = false;
    };

    BodyFacts inspectBody(ast::Function& function) {
      std::vector<std::string_view> callees;
      CalleeCollector collector(callees);
      collector.collect(function.body);
      return BodyFacts{std::find(callees.begin(), callees.end(),
                                 std::string_view{function.name}) != callees.end(),
                       collector.sawLoop()};
    }

    [[noreturn]] void throwKeywordError(const ast::Function& function, std::string_view keyword,
                                        std::string_view brokenPromise) {
      std::string message = "function '" + function.name + "' is declared '";
      message += keyword;
      message += "' but ";
      message += brokenPromise;
      throw CompileError(formatDiagnostic(function.location, DiagnosticStage::TypeCheck, message));
    }

    void requireUtilRules(ast::Function& function) {
      const BodyFacts body = inspectBody(function);
      if (body.hasLoop) [[unlikely]] {
        throwKeywordError(function, "util", "contains a loop");
      }
      if (body.callsItself) [[unlikely]] {
        throwKeywordError(function, "util", "calls itself");
      }
      if (function.codeLineCount > maxUtilCodeLines) [[unlikely]] {
        throwKeywordError(function, "util",
                          "has " + std::to_string(function.codeLineCount) +
                              " lines of code; the limit is " + std::to_string(maxUtilCodeLines));
      }
    }

  } // namespace

  void checkFunctionKeywordRules(ast::Module& module) {
    const bool hasHelper =
        std::any_of(module.functions.begin(), module.functions.end(),
                    [](const ast::Function& function) {
                      return function.keyword == ast::FunctionKeyword::Helper;
                    });
    // Only helpers need the whole program's calls, so programs without one skip that walk.
    const std::vector<std::string_view> calledByOthers =
        hasHelper ? namesCalledByOtherFunctions(module) : std::vector<std::string_view>{};

    for (ast::Function& function : module.functions) {
      switch (function.keyword) {
      case ast::FunctionKeyword::Fn:
        break;
      case ast::FunctionKeyword::Util:
        requireUtilRules(function);
        break;
      case ast::FunctionKeyword::Recfn:
        if (!inspectBody(function).callsItself) [[unlikely]] {
          throwKeywordError(function, "recfn", "never calls itself");
        }
        break;
      case ast::FunctionKeyword::Helper:
        if (!std::binary_search(calledByOthers.begin(), calledByOthers.end(),
                                std::string_view{function.name})) [[unlikely]] {
          throwKeywordError(function, "helper", "no other function calls it");
        }
        break;
      }
    }
  }

} // namespace noria::typecheck_detail
