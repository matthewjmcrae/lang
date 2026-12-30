#include "TypeCheckerSupport.hpp"

#include "../internal/AstVisitorAdapters.hpp"
#include "noria/Diagnostic.hpp"

#include <algorithm>
#include <memory>
#include <stddef.h>
#include <string>
#include <string_view>
#include <vector>

namespace noria::typecheck_detail {

  namespace {

    // Appends the name of every function called in the statements it walks. It derives from the
    // mutator because that is the only recursive AST walker; it changes nothing.
    class CalleeCollector final : public internal::RecursiveAstMutator {
    public:
      explicit CalleeCollector(std::vector<std::string_view>& callees) : callees_(callees) {}

      using internal::RecursiveAstMutator::visit;

      void visit(ast::CallExpression& node) override {
        callees_.push_back(node.callee);
        visitExpressions(node.arguments);
      }

      void collect(const std::vector<std::unique_ptr<ast::Statement>>& body) {
        visitStatements(body);
      }

    private:
      std::vector<std::string_view>& callees_;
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

    bool callsItself(ast::Function& function) {
      std::vector<std::string_view> callees;
      CalleeCollector(callees).collect(function.body);
      return std::find(callees.begin(), callees.end(), std::string_view{function.name}) !=
             callees.end();
    }

    [[noreturn]] void throwKeywordError(const ast::Function& function, std::string_view keyword,
                                        std::string_view brokenPromise) {
      std::string message = "function '" + function.name + "' is declared '";
      message += keyword;
      message += "' but ";
      message += brokenPromise;
      throw CompileError(formatDiagnostic(function.location, DiagnosticStage::TypeCheck, message));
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
      case ast::FunctionKeyword::Util:
        break;
      case ast::FunctionKeyword::Recfn:
        if (!callsItself(function)) [[unlikely]] {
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
