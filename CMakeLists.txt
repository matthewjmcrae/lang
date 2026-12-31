cmake_minimum_required(VERSION 3.20)

project(noria_lang LANGUAGES CXX)

enable_testing()

option(NORIA_ENABLE_SANITIZERS "Build Noria with AddressSanitizer and UndefinedBehaviorSanitizer" OFF)
option(NORIA_BUILD_FUZZER "Build libFuzzer target for compileSource (Clang only)" OFF)
option(NORIA_WARNINGS_AS_ERRORS "Treat compiler warnings as errors (CI turns this on)" OFF)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

set(NORIA_CORE_SOURCES
  src/AstClone.cpp
  src/AstPrinter.cpp
  src/AstVisitor.cpp
  src/codegen/Codegen.cpp
  src/codegen/CodegenAddExpressions.cpp
  src/codegen/CodegenBinaryExpressions.cpp
  src/codegen/CodegenBuiltins.cpp
  src/codegen/CodegenExpressions.cpp
  src/codegen/CodegenMemory.cpp
  src/codegen/CodegenModule.cpp
  src/codegen/CodegenOwnership.cpp
  src/codegen/CodegenPlaces.cpp
  src/codegen/CodegenStatements.cpp
  src/codegen/CodegenStructs.cpp
  src/codegen/CodegenSupport.cpp
  src/CompilerCache.cpp
  src/Compiler.cpp
  src/Constraints.cpp
  src/Diagnostic.cpp
  src/IrEmitter.cpp
  src/internal/SpecializationSupport.cpp
  src/Lexer.cpp
  src/ModuleResolver.cpp
  src/monomorphize/Monomorphize.cpp
  src/monomorphize/SpecializationCache.cpp
  src/monomorphize/SpecializationClone.cpp
  src/monomorphize/SpecializationRewrite.cpp
  src/monomorphize/SpecializationTypes.cpp
  src/parser/Parser.cpp
  src/parser/ParserDeclarations.cpp
  src/parser/ParserExpressions.cpp
  src/parser/ParserStatements.cpp
  src/parser/ParserTypes.cpp
  src/typecheck/FunctionKeywordRules.cpp
  src/typecheck/TypeChecker.cpp
  src/typecheck/TypeCheckerCalls.cpp
  src/typecheck/TypeCheckerContext.cpp
  src/typecheck/TypeCheckerDeclarations.cpp
  src/typecheck/TypeCheckerDriver.cpp
  src/typecheck/TypeCheckerExpressions.cpp
  src/typecheck/TypeCheckerPlaces.cpp
  src/typecheck/TypeCheckerStatements.cpp
  src/typecheck/TypeCheckerStructs.cpp
  src/typecheck/TypeCheckerSupport.cpp
  src/typecheck/TypeRelations.cpp
  src/Types.cpp
)

function(noria_configure_compile target)
  if(CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
    target_compile_options(${target} PRIVATE -Wall -Wextra -Wpedantic)
    if(NORIA_WARNINGS_AS_ERRORS)
      target_compile_options(${target} PRIVATE -Werror)
    endif()
    if(NORIA_ENABLE_SANITIZERS)
      target_compile_options(${target} PRIVATE -fsanitize=address,undefined -fno-omit-frame-pointer)
    endif()
  elseif(NORIA_ENABLE_SANITIZERS)
    message(FATAL_ERROR "NORIA_ENABLE_SANITIZERS requires Clang or GCC")
  endif()
endfunction()

function(noria_configure_executable target)
  noria_configure_compile(${target})
  if(NORIA_ENABLE_SANITIZERS AND CMAKE_CXX_COMPILER_ID MATCHES "Clang|GNU")
    target_link_options(${target} PRIVATE -fsanitize=address,undefined)
  endif()
endfunction()

# Builds tests/<name>_test.cpp against noria_core and registers it as the CTest
# entry <name>, labelled "unit".
function(noria_add_unit_test name)
  add_executable(${name}_test tests/${name}_test.cpp)
  target_link_libraries(${name}_test PRIVATE noria_core)
  noria_configure_executable(${name}_test)
  add_test(NAME ${name} COMMAND ${name}_test)
  set_tests_properties(${name} PROPERTIES LABELS "unit" TIMEOUT 60)
endfunction()

add_library(noria_core OBJECT ${NORIA_CORE_SOURCES})

target_include_directories(noria_core PUBLIC include)
noria_configure_compile(noria_core)

add_executable(noria
  src/main.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(noria PRIVATE include)
noria_configure_executable(noria)

# The compiler looks for <exe dir>/stdlib first (defaultStdlibRoot in src/main.cpp),
# so link it into the build tree: a build folder outside the repo then finds the
# in-tree stdlib the same way <repo>/build does.
if(NOT CMAKE_BINARY_DIR STREQUAL CMAKE_SOURCE_DIR)
  file(CREATE_LINK ${CMAKE_SOURCE_DIR}/stdlib ${CMAKE_BINARY_DIR}/stdlib SYMBOLIC)
endif()

include(GNUInstallDirs)
install(TARGETS noria RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(DIRECTORY stdlib/ DESTINATION ${CMAKE_INSTALL_DATADIR}/noria/stdlib)

add_executable(noria_bench
  bench/noria_bench.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(noria_bench PRIVATE include)
noria_configure_executable(noria_bench)

if(NORIA_ENABLE_SANITIZERS)
  set(NORIA_EXAMPLES_NATIVE_ASAN "1")
else()
  set(NORIA_EXAMPLES_NATIVE_ASAN "0")
endif()

add_test(
  NAME examples
  COMMAND ${CMAKE_COMMAND} -E env
          "BUILD_DIR=${CMAKE_BINARY_DIR}"
          "NORIA_NATIVE_ASAN=${NORIA_EXAMPLES_NATIVE_ASAN}"
          ${CMAKE_SOURCE_DIR}/tests/run_examples.sh
)
noria_add_unit_test(type_representation)
noria_add_unit_test(builtin_registry)
noria_add_unit_test(visitor_smoke)
noria_add_unit_test(ast_clone)
noria_add_unit_test(lfu_cache)
noria_add_unit_test(hash_table)
noria_add_unit_test(compiler_cache)
noria_add_unit_test(compiler_facade)
noria_add_unit_test(module_resolver)
noria_add_unit_test(diagnostic_location)
noria_add_unit_test(generics)
noria_add_unit_test(constraints)
noria_add_unit_test(semantic_tables)
add_test(
  NAME macos_leaks_classify
  COMMAND ${CMAKE_SOURCE_DIR}/tests/macos_leaks_classify_test.sh
)
add_test(
  NAME corpus_count
  COMMAND ${CMAKE_SOURCE_DIR}/tests/corpus_count_check.sh
)

set_tests_properties(examples PROPERTIES LABELS "e2e" TIMEOUT 1200)

# noria_add_unit_test labels the C++ unit tests; the two shell checks get the same label here.
set_tests_properties(macos_leaks_classify corpus_count PROPERTIES LABELS "unit" TIMEOUT 60)

if(NORIA_BUILD_FUZZER)
  if(NOT CMAKE_CXX_COMPILER_ID MATCHES "Clang")
    message(FATAL_ERROR "NORIA_BUILD_FUZZER requires Clang (libFuzzer)")
  endif()

  add_library(noria_core_fuzz OBJECT ${NORIA_CORE_SOURCES})
  target_include_directories(noria_core_fuzz PUBLIC include)
  target_compile_options(noria_core_fuzz PRIVATE
    -Wall -Wextra -Wpedantic
    -fsanitize=address,fuzzer-no-link
    -fno-omit-frame-pointer
  )

  add_executable(noria_compile_fuzzer
    tests/fuzz/compile_fuzzer.cpp
    $<TARGET_OBJECTS:noria_core_fuzz>
  )
  target_include_directories(noria_compile_fuzzer PRIVATE include)
  target_compile_options(noria_compile_fuzzer PRIVATE
    -Wall -Wextra -Wpedantic
    -fsanitize=address,fuzzer
    -fno-omit-frame-pointer
  )
  target_link_options(noria_compile_fuzzer PRIVATE -fsanitize=address,fuzzer)
endif()
