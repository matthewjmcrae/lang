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

namespace noria {

  using namespace typecheck_detail;

  PlaceChecker::PlaceChecker(TypeCheckContext& context, TypeRelations& relations,
                             ExpressionChecker& expressions, StructChecker& structs)
      : TypeCheckComponent(context), relations_(relations), expressions_(expressions), structs_(structs) {}

  namespace {

    [[noreturn]] void invalidAssignmentTarget(SourceLocation location) {
      throw CompileError(
          formatDiagnostic(location, DiagnosticStage::TypeCheck,
                           "invalid assignment target; only a variable, or a field or element "
                           "of a variable, can be assigned"));
    }

    const ast::IdentifierExpression* assignmentPlaceRoot(const ast::Expression& expression) {
      const ast::Expression* current = &expression;
      while (true) {
        if (const auto* index = dynamic_cast<const ast::IndexExpression*>(current)) {
          current = index->base.get();
          continue;
        }
        if (const auto* fieldAccess = dynamic_cast<const ast::FieldAccessExpression*>(current)) {
          current = fieldAccess->base.get();
          continue;
        }
        break;
      }
      return dynamic_cast<const ast::IdentifierExpression*>(current);
    }

    // The place as written, such as `h.items[...]`, for diagnostics.
    std::string placeText(const ast::Expression& expression) {
      if (const auto* identifier = dynamic_cast<const ast::IdentifierExpression*>(&expression)) {
        return identifier->name;
      }
      if (const auto* fieldAccess = dynamic_cast<const ast::FieldAccessExpression*>(&expression)) {
        return placeText(*fieldAccess->base) + "." + fieldAccess->fieldName;
      }
      if (const auto* index = dynamic_cast<const ast::IndexExpression*>(&expression)) {
        return placeText(*index->base) + "[...]";
      }
      return "...";
    }

  } // namespace

  PlaceChecker::PlaceVisitor::PlaceVisitor(PlaceChecker& state) : state_(state) {}

  void PlaceChecker::PlaceVisitor::visit(const ast::IdentifierExpression& identifier) {
    name_ = "'" + identifier.name + "'";
    type_ = state_.lookupLocal(identifier.name, identifier.location);
  }

  void PlaceChecker::PlaceVisitor::visit(const ast::IntegerLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::FloatLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::StringLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::BoolLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::UnaryExpression& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::CastExpression& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::BinaryExpression& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::CallExpression& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::ArrayLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::StructLiteral& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::IndexExpression& index) {
    const Type baseType = state_.checkRvalue(*index.base);
    const Type indexType = state_.checkRvalue(*index.index);

    if (baseType == Type::str()) {
      throw CompileError(formatDiagnostic(index.location, DiagnosticStage::TypeCheck,
                                          "str index is not assignable"));
    }

    if (baseType.kind() == TypeKind::Array) {
      if (indexType != Type::i32()) {
        throw CompileError(
            formatDiagnostic(index.index->location, DiagnosticStage::TypeCheck,
                             "index requires i32 index, got " + state_.displayName(indexType)));
      }
      type_ = baseType.elementType();

      if (assignmentPlaceRoot(index) != nullptr) {
        name_ = "an element of '" + placeText(*index.base) + "'";
        return;
      }
      invalidAssignmentTarget(index.location);
    }

    const Type canonical = state_.canonicalStructType(baseType);
    if (const std::optional<StandardContainer> container =
            state_.standardContainerFor(canonical)) {
      const auto requireIndexType = [&](const Type& expected, std::string_view name) {
        if (!state_.isAssignable(expected, indexType)) {
          throw CompileError(formatDiagnostic(index.index->location, DiagnosticStage::TypeCheck,
                                              std::string(name) + " index expects " +
                                                  state_.displayName(expected) + ", got " +
                                                  state_.displayName(indexType)));
        }
      };

      if (*container == StandardContainer::Set) {
        throw CompileError(formatDiagnostic(index.location, DiagnosticStage::TypeCheck,
                                            "set index is not assignable because it only tests "
                                            "membership; use set_insert to add an element"));
      }

      if (*container == StandardContainer::Sequence) {
        requireIndexType(Type::i32(), "sequence");
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Set,
                                                  canonical.typeArguments(), index.location);
        type_ = canonical.typeArguments()[0];
      } else {
        requireIndexType(canonical.typeArguments()[0], "dictionary");
        state_.recordImplicitContainerOperation(*container, ContainerOperation::Insert,
                                                  canonical.typeArguments(), index.location);
        type_ = canonical.typeArguments()[1];
      }

      index.standardContainer = std::make_pair(*container, canonical);
      if (assignmentPlaceRoot(index) != nullptr) {
        name_ = "an element of '" + placeText(*index.base) + "'";
        return;
      }
      invalidAssignmentTarget(index.location);
    }

    throw CompileError(
        formatDiagnostic(index.base->location, DiagnosticStage::TypeCheck,
                         "indexing requires a str, array, Sequence, Dictionary, or Set, got " +
                             state_.displayName(baseType)));
  }

  void PlaceChecker::PlaceVisitor::visit(const ast::FieldAccessExpression& access) {
    const Type baseType = state_.checkRvalue(*access.base);
    if (baseType.kind() != TypeKind::Struct) {
      throw CompileError(
          formatDiagnostic(access.base->location, DiagnosticStage::TypeCheck,
                           "field access requires a struct, got " + state_.displayName(baseType)));
    }

    const StructInfo structInfo = state_.resolveStructInfo(baseType, access.location);
    const auto fieldIndex = structInfo.fieldIndex.find(access.fieldName);
    if (fieldIndex == structInfo.fieldIndex.end()) {
      throw CompileError(formatDiagnostic(access.location, DiagnosticStage::TypeCheck,
                                          "struct '" + state_.displayName(baseType) +
                                              "' has no field '" + access.fieldName + "'"));
    }

    const StructFieldInfo& fieldInfo = structInfo.fields[fieldIndex->second];
    state_.requireFieldVisible(baseType.structName(), fieldInfo, access.location);

    if (assignmentPlaceRoot(*access.base) != nullptr) {
      name_ = "'" + placeText(access) + "'";
      type_ = fieldInfo.type;
      return;
    }
    invalidAssignmentTarget(access.location);
  }

  void PlaceChecker::PlaceVisitor::visit(const ast::ReturnStatement& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::LetStatement& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::IfStatement& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::WhileStatement& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::AssignmentStatement& node) {
    invalidAssignmentTarget(node.location);
  }
  void PlaceChecker::PlaceVisitor::visit(const ast::ExpressionStatement& node) {
    invalidAssignmentTarget(node.location);
  }

  PlaceInfo PlaceChecker::checkPlace(const ast::Expression& place) {
    PlaceVisitor visitor(*this);
    place.accept(visitor);
    return PlaceInfo{visitor.name(), visitor.type()};
  }

} // namespace noria
