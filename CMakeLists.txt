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

add_executable(type_representation_test
  tests/type_representation_test.cpp
  src/Types.cpp
)

target_include_directories(type_representation_test PRIVATE include)
noria_configure_executable(type_representation_test)

add_executable(builtin_registry_test
  tests/builtin_registry_test.cpp
  src/Types.cpp
)

target_include_directories(builtin_registry_test PRIVATE include)
noria_configure_executable(builtin_registry_test)

add_executable(visitor_smoke_test
  tests/visitor_smoke_test.cpp
  src/AstPrinter.cpp
  src/AstVisitor.cpp
  src/Types.cpp
)

target_include_directories(visitor_smoke_test PRIVATE include)
noria_configure_executable(visitor_smoke_test)

add_executable(ast_clone_test
  tests/ast_clone_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(ast_clone_test PRIVATE include)
noria_configure_executable(ast_clone_test)

add_executable(lfu_cache_test
  tests/lfu_cache_test.cpp
)

target_include_directories(lfu_cache_test PRIVATE include)
noria_configure_executable(lfu_cache_test)

add_executable(hash_table_test
  tests/hash_table_test.cpp
)

target_include_directories(hash_table_test PRIVATE include)
noria_configure_executable(hash_table_test)

add_executable(compiler_cache_test
  tests/compiler_cache_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(compiler_cache_test PRIVATE include)
noria_configure_executable(compiler_cache_test)

add_executable(compiler_facade_test
  tests/compiler_facade_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(compiler_facade_test PRIVATE include)
noria_configure_executable(compiler_facade_test)

add_executable(module_resolver_test
  tests/module_resolver_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(module_resolver_test PRIVATE include)
noria_configure_executable(module_resolver_test)

add_executable(diagnostic_location_test
  tests/diagnostic_location_test.cpp
  src/Diagnostic.cpp
)

target_include_directories(diagnostic_location_test PRIVATE include)
noria_configure_executable(diagnostic_location_test)

add_executable(generics_test
  tests/generics_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(generics_test PRIVATE include)
noria_configure_executable(generics_test)

add_executable(constraints_test
  tests/constraints_test.cpp
  src/Constraints.cpp
  src/Types.cpp
)

target_include_directories(constraints_test PRIVATE include)
noria_configure_executable(constraints_test)

add_executable(semantic_tables_test
  tests/semantic_tables_test.cpp
  src/Types.cpp
)

target_include_directories(semantic_tables_test PRIVATE include)
noria_configure_executable(semantic_tables_test)

add_executable(fuzz_dictionary_test
  tests/fuzz_dictionary_test.cpp
  $<TARGET_OBJECTS:noria_core>
)

target_include_directories(fuzz_dictionary_test PRIVATE include)
noria_configure_executable(fuzz_dictionary_test)

# opt is needed only by the fuzz IR check and its test. LLVM_BIN is where the Justfile and
# CI say the LLVM tools are.
find_program(NORIA_OPT_EXECUTABLE opt HINTS ENV LLVM_BIN)
if(NORIA_OPT_EXECUTABLE)
  set(NORIA_FUZZ_OPT_PATH "${NORIA_OPT_EXECUTABLE}")
else()
  set(NORIA_FUZZ_OPT_PATH "")
endif()

add_executable(fuzz_verify_ir_test
  tests/fuzz_verify_ir_test.cpp
  tests/fuzz/verify_ir.cpp
)

target_include_directories(fuzz_verify_ir_test PRIVATE tests)
noria_configure_executable(fuzz_verify_ir_test)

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
add_test(NAME type_representation COMMAND type_representation_test)
add_test(NAME builtin_registry COMMAND builtin_registry_test)
add_test(NAME visitor_smoke COMMAND visitor_smoke_test)
add_test(NAME ast_clone COMMAND ast_clone_test)
add_test(NAME lfu_cache COMMAND lfu_cache_test)
add_test(NAME hash_table COMMAND hash_table_test)
add_test(NAME compiler_cache COMMAND compiler_cache_test)
add_test(NAME compiler_facade COMMAND compiler_facade_test)
add_test(NAME module_resolver COMMAND module_resolver_test)
add_test(NAME diagnostic_location COMMAND diagnostic_location_test)
add_test(NAME generics COMMAND generics_test)
add_test(NAME constraints COMMAND constraints_test)
add_test(NAME semantic_tables COMMAND semantic_tables_test)
add_test(
  NAME fuzz_dictionary
  COMMAND fuzz_dictionary_test ${CMAKE_SOURCE_DIR}/tests/fuzz/noria.dict
)
# With no opt the path is empty, and the test skips itself unless NORIA_REQUIRE_LLVM_TOOLS=1.
add_test(NAME fuzz_verify_ir COMMAND fuzz_verify_ir_test "${NORIA_FUZZ_OPT_PATH}")
add_test(
  NAME macos_leaks_classify
  COMMAND ${CMAKE_SOURCE_DIR}/tests/macos_leaks_classify_test.sh
)
add_test(
  NAME corpus_count
  COMMAND ${CMAKE_SOURCE_DIR}/tests/corpus_count_check.sh
)

set_tests_properties(examples PROPERTIES LABELS "e2e" TIMEOUT 1200)

set(NORIA_UNIT_TESTS
  type_representation
  builtin_registry
  visitor_smoke
  ast_clone
  lfu_cache
  hash_table
  compiler_cache
  compiler_facade
  module_resolver
  diagnostic_location
  generics
  constraints
  semantic_tables
  fuzz_dictionary
  fuzz_verify_ir
  macos_leaks_classify
  corpus_count
)
set_tests_properties(${NORIA_UNIT_TESTS} PROPERTIES LABELS "unit" TIMEOUT 60)

if(NORIA_BUILD_FUZZER)
  if(NOT CMAKE_CXX_COMPILER_ID MATCHES "Clang")
    message(FATAL_ERROR "NORIA_BUILD_FUZZER requires Clang (libFuzzer)")
  endif()

  # ASan and UBSan together. -fno-sanitize-recover makes undefined behaviour stop the run,
  # so the fuzzer records it as a finding instead of printing a warning and carrying on.
  # -O1 -g whatever the build type: fast enough to fuzz, with usable stack traces.
  set(NORIA_FUZZ_COMPILE_OPTIONS
    -Wall -Wextra -Wpedantic
    -O1 -g
    -fno-sanitize-recover=undefined
    -fno-omit-frame-pointer
  )

  add_library(noria_core_fuzz OBJECT ${NORIA_CORE_SOURCES})
  target_include_directories(noria_core_fuzz PUBLIC include)
  target_compile_options(noria_core_fuzz PRIVATE
    ${NORIA_FUZZ_COMPILE_OPTIONS}
    -fsanitize=address,undefined,fuzzer-no-link
  )

  # Both targets share tests/fuzz/compile_fuzzer.cpp.
  function(noria_add_fuzz_target target)
    add_executable(${target}
      tests/fuzz/compile_fuzzer.cpp
      $<TARGET_OBJECTS:noria_core_fuzz>
      ${ARGN}
    )
    target_include_directories(${target} PRIVATE include)
    target_compile_definitions(${target} PRIVATE
      NORIA_FUZZ_STDLIB_DIR="${CMAKE_SOURCE_DIR}/stdlib"
    )
    target_compile_options(${target} PRIVATE
      ${NORIA_FUZZ_COMPILE_OPTIONS}
      -fsanitize=address,undefined,fuzzer
    )
    target_link_options(${target} PRIVATE -fsanitize=address,undefined,fuzzer)
  endfunction()

  # Compiles each input and stops at IR.
  noria_add_fuzz_target(noria_compile_fuzzer)

  # Also asks opt whether the emitted IR is valid. Slower, so it is run nightly only.
  if(NORIA_OPT_EXECUTABLE)
    noria_add_fuzz_target(noria_ir_fuzzer tests/fuzz/verify_ir.cpp)
    target_compile_definitions(noria_ir_fuzzer PRIVATE
      NORIA_FUZZ_VERIFY_IR=1
      NORIA_FUZZ_OPT_PATH="${NORIA_FUZZ_OPT_PATH}"
    )
  else()
    message(STATUS "opt not found: noria_ir_fuzzer is not built (set LLVM_BIN)")
  endif()
endif()
