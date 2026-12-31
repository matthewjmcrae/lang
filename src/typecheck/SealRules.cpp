// The fill-once rule for sealed containers (docs/SYNTAX.md, "Sealed containers").
//
// A flat_map or flat_set, and any container declared `sealed`, takes pushes only until its first
// other use. SealTracker holds that state for the function being checked; the TypeRelations
// methods below turn what the type checker's visitors see into events on it.

#include "TypeCheckerInternal.hpp"

#include "noria/Diagnostic.hpp"
#include "noria/SemanticTables.hpp"

#include <algorithm>
#include <optional>
#include <stddef.h>
#include <stdint.h>
#include <string>
#include <string_view>

namespace noria::typecheck_detail {

  bool isFlatContainer(const Type& canonical) {
    const std::vector<Type>& typeArguments = canonical.typeArguments();
    return !typeArguments.empty() && typeArguments.back().kind() == TypeKind::ImplTag &&
           typeArguments.back().implementationTagValue() == ImplementationTag::FlatMap;
  }

  namespace {

    struct TrackedContainer {
      StandardContainer container;
      bool flat;
    };

    std::string_view flatTagName(StandardContainer container) {
      return container == StandardContainer::Set ? "flat_set" : "flat_map";
    }

    [[noreturn]] void throwSealError(const SourceLocation& location, const std::string& message) {
      // TODO(handoff): #154 asks for a per-file allowlist of these errors in the compiler's config
      // file. The compiler has no config file yet, so every violation is an error. Options: a
      // project config that lists files to exempt, or a marker in the source file itself.
      throw CompileError(formatDiagnostic(location, DiagnosticStage::TypeCheck, message));
    }

    std::string pushDescription(PushForm form, std::string_view callee) {
      switch (form) {
      case PushForm::Call:
        return std::string(callee);
      case PushForm::IndexWrite:
        return "an index assignment";
      case PushForm::IndexRead:
        return "an index read, which inserts a default value for a missing key";
      }
      return {};
    }

    // What to do instead, starting with "; ". Empty when the container has no alternative to offer.
    std::string_view pushHint(StandardContainer container, bool flat, PushForm form) {
      if (form == PushForm::IndexRead) {
        return "; read with dictionary_get or dictionary_get_or";
      }
      if (container == StandardContainer::Dictionary) {
        return flat ? "; use chain_map to add keys later, or dictionary_update to change an "
                      "existing key"
                    : "; use dictionary_update to change an existing key";
      }
      if (container == StandardContainer::Set && flat) {
        return "; use chain_set to add elements later";
      }
      return {};
    }

    // `loopSealLine` is non-zero when the push was accepted where it stands but a later iteration
    // of its loop reaches it after the seal on that line.
    [[noreturn]] void throwSealedPush(const SealTracker::Variable& variable,
                                      const SealTracker::Mark& mark, PushForm form,
                                      std::string_view callee, const SourceLocation& location,
                                      uint32_t loopSealLine = 0) {
      const std::string name = "'" + std::string(variable.name) + "'";
      std::string message =
          "cannot add to " + name + " with " + pushDescription(form, callee) + ": ";

      const std::string_view tag = flatTagName(variable.container);
      if (loopSealLine == 0 && mark.cause == SealTracker::Cause::Parameter) {
        if (variable.flat) {
          message += name + " is a " + std::string(tag) + " parameter, and a " + std::string(tag) +
                     " is sealed outside the function that declares it";
        } else {
          message += name + " is a sealed parameter";
        }
      } else {
        message += name;
        message += variable.flat ? " is a " + std::string(tag) : " is declared sealed";
        if (loopSealLine != 0) {
          message += " and is sealed by its use on line " + std::to_string(loopSealLine) +
                     " before a later iteration of this loop gets here";
        } else if (mark.cause == SealTracker::Cause::Initializer) {
          message += " and was initialized from an existing value on line " +
                     std::to_string(mark.line) + ", which seals it";
        } else {
          message += " and was sealed by its use on line " + std::to_string(mark.line);
        }
      }

      message += pushHint(variable.container, variable.flat, form);
      throwSealError(location, message);
    }

  } // namespace

  void SealTracker::reset(bool enabled) {
    variables_.clear();
    marks_.clear();
    loops_.clear();
    pushSites_.clear();
    exemptOperand_ = nullptr;
    enabled_ = enabled;
    hasKeywordVariables_ = false;
  }

  uint32_t SealTracker::declareOpen(Variable variable) {
    hasKeywordVariables_ = hasKeywordVariables_ || !variable.flat;
    variables_.push_back(variable);
    marks_.push_back(Mark{false, Cause::Use, 0});
    return static_cast<uint32_t>(variables_.size() - 1);
  }

  uint32_t SealTracker::declareSealed(Variable variable, Cause cause, uint32_t line) {
    hasKeywordVariables_ = hasKeywordVariables_ || !variable.flat;
    variables_.push_back(variable);
    marks_.push_back(Mark{true, cause, line});
    return static_cast<uint32_t>(variables_.size() - 1);
  }

  void SealTracker::seal(uint32_t slot, uint32_t line) {
    Mark& mark = marks_[slot];
    if (!mark.sealed) {
      mark = Mark{true, Cause::Use, line};
    }
  }

  void SealTracker::push(uint32_t slot, PushForm form, std::string_view callee,
                         const SourceLocation& location) {
    if (marks_[slot].sealed) [[unlikely]] {
      throwSealedPush(variables_[slot], marks_[slot], form, callee, location);
    }
    if (!loops_.empty()) {
      pushSites_.push_back(PushSite{slot, form, callee, location});
    }
  }

  // A snapshot is never longer than marks_: variables are only added, and a variable declared after
  // the snapshot was taken is out of scope by the time the snapshot is put back.
  void SealTracker::restore(const Snapshot& snapshot) {
    std::copy(snapshot.begin(), snapshot.end(), marks_.begin());
  }

  void SealTracker::join(const Snapshot& snapshot) {
    for (size_t slot = 0; slot < snapshot.size(); ++slot) {
      if (snapshot[slot].sealed && !marks_[slot].sealed) {
        marks_[slot] = snapshot[slot];
      }
    }
  }

  void SealTracker::enterLoop() {
    loops_.push_back(LoopFrame{marks_, pushSites_.size()});
  }

  // One pass over the body is enough. A use seals whatever state it finds, so a second iteration
  // ends in the same state as the first. It can differ only by starting with a variable sealed
  // that the first iteration started with open, and then every push to that variable fails: those
  // are exactly the pushes recorded here.
  void SealTracker::exitLoop(bool bodyFallsThrough) {
    const LoopFrame frame = std::move(loops_.back());
    loops_.pop_back();

    if (bodyFallsThrough) {
      for (size_t index = frame.firstPushSite; index < pushSites_.size(); ++index) {
        const PushSite& site = pushSites_[index];
        // A variable declared inside the loop is a new container on every iteration.
        const bool declaredBeforeLoop = site.slot < frame.head.size();
        if (declaredBeforeLoop && !frame.head[site.slot].sealed && marks_[site.slot].sealed)
            [[unlikely]] {
          throwSealedPush(variables_[site.slot], marks_[site.slot], site.form, site.callee,
                          site.location, marks_[site.slot].line);
        }
      }
    }

    // Pushes stay recorded for the enclosing loop, which they are also inside.
    if (loops_.empty()) {
      pushSites_.clear();
    }
  }

  uint32_t TypeRelations::sealSlotOf(const ast::Expression& expression) const {
    const auto* identifier = dynamic_cast<const ast::IdentifierExpression*>(&expression);
    return identifier == nullptr ? untrackedSealSlot : scopes().sealSlot(identifier->name);
  }

  namespace {

    // The container a declaration puts under the rule, if any. Rejects `sealed` on any other type.
    std::optional<TrackedContainer> trackedContainer(const TypeRelations& relations,
                                                     const SealTracker& seals, const Type& type,
                                                     bool declaredSealed, const std::string& name,
                                                     const SourceLocation& location) {
      std::optional<StandardContainer> container;
      bool flat = false;
      if (type.kind() == TypeKind::Struct) {
        const Type canonical = relations.canonicalStructType(type);
        container = relations.standardContainerFor(canonical);
        flat = container.has_value() && isFlatContainer(canonical);
      }
      if (!container) {
        if (declaredSealed) [[unlikely]] {
          throwSealError(location, "'sealed' applies only to Sequence, Dictionary and Set, but '" +
                                       name + "' has type " + type.name());
        }
        return std::nullopt;
      }
      if (!seals.enabled()) {
        return std::nullopt;
      }

      if (!flat && !declaredSealed) {
        return std::nullopt;
      }
      return TrackedContainer{*container, flat};
    }

    std::string_view modulePathOf(StandardContainer container) {
      for (const StandardContainerInfo& info : standardContainerTable()) {
        if (info.kind == container) {
          return info.modulePath;
        }
      }
      return {};
    }

  } // namespace

  uint32_t TypeRelations::sealSlotForParameter(const ast::Parameter& parameter) {
    const std::optional<TrackedContainer> tracked = trackedContainer(
        *this, seals(), parameter.type, parameter.sealed, parameter.name, parameter.location);
    if (!tracked) {
      return untrackedSealSlot;
    }
    return seals().declareSealed(
        SealTracker::Variable{parameter.name, tracked->container, tracked->flat},
        SealTracker::Cause::Parameter, parameter.location.line);
  }

  uint32_t TypeRelations::sealSlotForLocal(const ast::LetStatement& let, const Type& type) {
    const std::optional<TrackedContainer> tracked =
        trackedContainer(*this, seals(), type, let.sealed, let.name, let.location);
    if (!tracked) {
      return untrackedSealSlot;
    }

    const SealTracker::Variable variable{let.name, tracked->container, tracked->flat};
    if (!let.initializer) {
      return seals().declareOpen(variable);
    }

    // Only a container that this declaration creates is open: a direct call to the container's
    // constructor. A copy or a function's result may already have been used.
    if (const auto* call = dynamic_cast<const ast::CallExpression*>(let.initializer.get())) {
      const auto origin = environment().symbolOrigins.functions.find(call->callee);
      if (call->callee ==
              containerOperationSourceName(tracked->container, ContainerOperation::New) &&
          origin != environment().symbolOrigins.functions.end() &&
          origin->second == modulePathOf(tracked->container)) {
        return seals().declareOpen(variable);
      }
    }
    return seals().declareSealed(variable, SealTracker::Cause::Initializer,
                                 let.initializer->location.line);
  }

  void TypeRelations::sealAssignedVariable(const ast::Expression& target) {
    if (!seals().tracking()) {
      return;
    }
    const uint32_t slot = sealSlotOf(target);
    if (slot != untrackedSealSlot) {
      seals().seal(slot, target.location.line);
    }
  }

  const ContainerEffectInfo*
  TypeRelations::containerEffectOfCallee(const std::string& callee) const {
    if (!seals().enabled()) {
      return nullptr;
    }
    const ContainerEffectInfo* info = findContainerEffect(callee);
    if (info == nullptr) {
      return nullptr;
    }
    const auto origin = environment().symbolOrigins.functions.find(callee);
    if (origin == environment().symbolOrigins.functions.end() ||
        origin->second != info->modulePath) {
      return nullptr;
    }
    return info;
  }

  const ast::Expression*
  TypeRelations::trackedDictionaryOperand(const ast::Expression& base) const {
    if (!seals().tracking()) {
      return nullptr;
    }
    const uint32_t slot = sealSlotOf(base);
    if (slot == untrackedSealSlot ||
        seals().variable(slot).container != StandardContainer::Dictionary) {
      return nullptr;
    }
    return &base;
  }

  void TypeRelations::recordContainerPush(const ast::Expression& operand, PushForm form,
                                          std::string_view callee, StandardContainer container,
                                          bool flat, const SourceLocation& location) {
    if (!seals().enabled()) {
      return;
    }
    const uint32_t slot = seals().tracking() ? sealSlotOf(operand) : untrackedSealSlot;
    if (slot != untrackedSealSlot) {
      seals().push(slot, form, callee, location);
      return;
    }
    if (flat) [[unlikely]] {
      // Every flat local and parameter is tracked, so this one is reached some other way: through
      // a struct field, an array element or a call. Its fill state is not followed, so it counts
      // as sealed.
      throwSealError(location,
                     "cannot add to this " + std::string(flatTagName(container)) + " with " +
                         pushDescription(form, callee) +
                         ": only a local variable can be filled, before its first other use; fill "
                         "a local, then store or return it");
    }
  }

  void TypeRelations::requireSealedParameter(const ast::CallExpression& call, size_t argumentIndex,
                                             bool parameterSealed) const {
    if (parameterSealed) {
      return;
    }
    const ast::Expression& argument = *call.arguments[argumentIndex];
    const uint32_t slot = sealSlotOf(argument);
    // A flat container needs no marker: the parameter's own type seals it in the callee.
    if (slot == untrackedSealSlot || seals().variable(slot).flat) {
      return;
    }
    // Standard-library functions are classified by the container-effect registry instead.
    const auto origin = environment().symbolOrigins.functions.find(call.callee);
    if (origin != environment().symbolOrigins.functions.end() && isStdlibModule(origin->second)) {
      return;
    }
    throwSealError(argument.location, "'" + std::string(seals().variable(slot).name) +
                                          "' is declared sealed, but parameter " +
                                          std::to_string(argumentIndex + 1) + " of '" +
                                          call.callee + "' is not: declare that parameter sealed");
  }

} // namespace noria::typecheck_detail
