#pragma once

#include <array>
#include <stdint.h>
#include <string>
#include <string_view>

namespace noria::runtime {

#if defined(__APPLE__)
  inline std::string macOSDeploymentVersion() {
#if defined(__ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__)
    constexpr uint32_t deploymentTarget = __ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__;
    return std::to_string(deploymentTarget / 10000) + "." +
           std::to_string((deploymentTarget / 100) % 100) + "." +
           std::to_string(deploymentTarget % 100);
#else
    return "";
#endif
  }
#endif

  inline std::string targetTriple() {
#if defined(__APPLE__) && defined(__aarch64__)
    return "arm64-apple-macosx" + macOSDeploymentVersion();
#elif defined(__APPLE__) && defined(__x86_64__)
    return "x86_64-apple-macosx" + macOSDeploymentVersion();
#elif defined(__linux__) && defined(__aarch64__)
    return "aarch64-unknown-linux-gnu";
#elif defined(__linux__) && defined(__x86_64__)
    return "x86_64-unknown-linux-gnu";
#else
    return "";
#endif
  }

  inline std::string targetDataLayout() {
#if defined(__APPLE__) && defined(__aarch64__)
    return "e-m:o-i64:64-i128:128-n32:64-S128";
#elif defined(__APPLE__) && defined(__x86_64__)
    return "e-m:o-i64:64-m:x86-64:32-f80:128-n8:16:32:64-S128";
#elif defined(__linux__) && defined(__aarch64__)
    return "e-m:e-i64:64-i128:128-n32:64-S128";
#elif defined(__linux__) && defined(__x86_64__)
    return "e-m:e-i64:64-f80:128-n8:16:32:64-S128";
#else
    return "";
#endif
  }

  constexpr std::array<std::string_view, 12> runtimeDeclarations = {
      "declare i32 @printf(ptr, ...)\n",
      "declare i32 @putchar(i32)\n",
      "declare i32 @getchar()\n",
      "declare double @llvm.sqrt.f64(double)\n",
      "declare double @llvm.pow.f64(double, double)\n",
      "declare i64 @strlen(ptr)\n",
      "declare i32 @strcmp(ptr, ptr)\n",
      "declare ptr @malloc(i64)\n",
      "declare ptr @realloc(ptr, i64)\n",
      "declare void @free(ptr)\n",
      "declare ptr @strcpy(ptr, ptr)\n",
      "declare ptr @strcat(ptr, ptr)\n",
  };

  constexpr std::array<std::string_view, 5> runtimeGlobals = {
      "@.fmt.float = private unnamed_addr constant [3 x i8] c\"%g\\00\"\n",
      "@.fmt.str = private unnamed_addr constant [3 x i8] c\"%s\\00\"\n",
      "@.noria.alloc.fail = private unnamed_addr constant { i32, [18 x i8] } "
      "{ i32 -1, [18 x i8] c\"allocation failed\\00\" }\n",
      // The trap prints these bytes and nothing else, so the message carries its own newline.
      "@.noria.read_line.nul = private unnamed_addr constant { i32, [30 x i8] } "
      "{ i32 -1, [30 x i8] c\"read_line: NUL byte in input\\0A\\00\" }\n",
      // One byte of stdin lookahead: -2 when nothing is held, -1 once stdin has ended, and
      // otherwise the byte that input_done() read ahead.
      "@.noria.stdin.peek = internal global i32 -2\n",
  };

  constexpr std::string_view runtimeDefinitions =
      "define void @noria_print_int(i32 %value) {\n"
      "entry:\n"
      "  %is_zero = icmp eq i32 %value, 0\n"
      "  br i1 %is_zero, label %zero, label %check_sign\n"
      "zero:\n"
      "  call i32 @putchar(i32 48)\n"
      "  ret void\n"
      "check_sign:\n"
      "  %is_neg = icmp slt i32 %value, 0\n"
      "  br i1 %is_neg, label %negate, label %digits\n"
      "negate:\n"
      "  call i32 @putchar(i32 45)\n"
      "  %abs = sub i32 0, %value\n"
      "  br label %digits\n"
      "digits:\n"
      "  %n = phi i32 [ %value, %check_sign ], [ %abs, %negate ]\n"
      "  %v = alloca i32\n"
      "  store i32 %n, ptr %v\n"
      "  %pos = alloca i32\n"
      "  store i32 0, ptr %pos\n"
      "  %buf = alloca [12 x i8]\n"
      "  br label %extract\n"
      "extract:\n"
      "  %cur = load i32, ptr %v\n"
      "  %done = icmp eq i32 %cur, 0\n"
      "  br i1 %done, label %print, label %push\n"
      "push:\n"
      "  %digit = urem i32 %cur, 10\n"
      "  %p = load i32, ptr %pos\n"
      "  %ch = add i32 %digit, 48\n"
      "  %slot = getelementptr [12 x i8], ptr %buf, i32 0, i32 %p\n"
      "  %byte = trunc i32 %ch to i8\n"
      "  store i8 %byte, ptr %slot\n"
      "  %pnext = add i32 %p, 1\n"
      "  store i32 %pnext, ptr %pos\n"
      "  %next = udiv i32 %cur, 10\n"
      "  store i32 %next, ptr %v\n"
      "  br label %extract\n"
      "print:\n"
      "  %count = load i32, ptr %pos\n"
      "  %idx = alloca i32\n"
      "  store i32 %count, ptr %idx\n"
      "  br label %print_loop\n"
      "print_loop:\n"
      "  %i = load i32, ptr %idx\n"
      "  %more = icmp ugt i32 %i, 0\n"
      "  br i1 %more, label %print_one, label %end\n"
      "print_one:\n"
      "  %i1 = sub i32 %i, 1\n"
      "  %cp = getelementptr [12 x i8], ptr %buf, i32 0, i32 %i1\n"
      "  %loaded = load i8, ptr %cp\n"
      "  %c = zext i8 %loaded to i32\n"
      "  call i32 @putchar(i32 %c)\n"
      "  store i32 %i1, ptr %idx\n"
      "  br label %print_loop\n"
      "end:\n"
      "  ret void\n"
      "}\n\n"
      "define i32 @noria_hash_str(ptr %s) {\n"
      "entry:\n"
      "  %len64 = call i64 @strlen(ptr %s)\n"
      "  %len = trunc i64 %len64 to i32\n"
      "  %hash = alloca i32\n"
      "  store i32 5381, ptr %hash\n"
      "  %idx = alloca i32\n"
      "  store i32 0, ptr %idx\n"
      "  br label %loop\n"
      "loop:\n"
      "  %i = load i32, ptr %idx\n"
      "  %done = icmp sge i32 %i, %len\n"
      "  br i1 %done, label %finish, label %body\n"
      "body:\n"
      "  %cp = getelementptr i8, ptr %s, i32 %i\n"
      "  %byte = load i8, ptr %cp\n"
      "  %ch = zext i8 %byte to i32\n"
      "  %cur = load i32, ptr %hash\n"
      "  %scaled = mul i32 %cur, 33\n"
      "  %next = add i32 %scaled, %ch\n"
      "  store i32 %next, ptr %hash\n"
      "  %i1 = add i32 %i, 1\n"
      "  store i32 %i1, ptr %idx\n"
      "  br label %loop\n"
      "finish:\n"
      "  %raw = load i32, ptr %hash\n"
      "  %masked = and i32 %raw, 2147483647\n"
      "  ret i32 %masked\n"
      "}\n\n"
      "define i32 @noria_read_char() {\n"
      "entry:\n"
      "  %held = load i32, ptr @.noria.stdin.peek\n"
      "  %nothing_held = icmp eq i32 %held, -2\n"
      "  br i1 %nothing_held, label %read, label %take\n"
      "take:\n"
      "  %ended = icmp eq i32 %held, -1\n"
      "  br i1 %ended, label %done, label %consume\n"
      "consume:\n"
      "  store i32 -2, ptr @.noria.stdin.peek\n"
      "  br label %done\n"
      "read:\n"
      "  %c = call i32 @getchar()\n"
      "  %eof = icmp slt i32 %c, 0\n"
      "  br i1 %eof, label %mark_end, label %done\n"
      "mark_end:\n"
      "  store i32 -1, ptr @.noria.stdin.peek\n"
      "  br label %done\n"
      "done:\n"
      "  %result = phi i32 [ -1, %take ], [ %held, %consume ], [ %c, %read ], [ -1, %mark_end ]\n"
      "  ret i32 %result\n"
      "}\n\n"
      "define i1 @noria_input_done() {\n"
      "entry:\n"
      "  %held = load i32, ptr @.noria.stdin.peek\n"
      "  %nothing_held = icmp eq i32 %held, -2\n"
      "  br i1 %nothing_held, label %read, label %done\n"
      "read:\n"
      "  %c = call i32 @getchar()\n"
      "  %eof = icmp slt i32 %c, 0\n"
      "  %ahead = select i1 %eof, i32 -1, i32 %c\n"
      "  store i32 %ahead, ptr @.noria.stdin.peek\n"
      "  br label %done\n"
      "done:\n"
      "  %next = phi i32 [ %held, %entry ], [ %ahead, %read ]\n"
      "  %ended = icmp eq i32 %next, -1\n"
      "  ret i1 %ended\n"
      "}\n\n"
      // read_line: a heap str (4-byte tag, bytes, NUL) that doubles its buffer as the line
      // grows. %cap counts the bytes after the tag.
      "define ptr @noria_read_line() {\n"
      "entry:\n"
      "  %first = call ptr @malloc(i64 68)\n"
      "  %first_null = icmp eq ptr %first, null\n"
      "  br i1 %first_null, label %alloc_fail, label %init\n"
      "init:\n"
      "  store i32 1, ptr %first\n"
      "  br label %next\n"
      "next:\n"
      "  %buf = phi ptr [ %first, %init ], [ %room, %append ]\n"
      "  %cap = phi i64 [ 64, %init ], [ %room_cap, %append ]\n"
      "  %len = phi i64 [ 0, %init ], [ %len1, %append ]\n"
      "  %c = call i32 @noria_read_char()\n"
      "  %ended = icmp eq i32 %c, -1\n"
      "  %newline = icmp eq i32 %c, 10\n"
      "  %stop = or i1 %ended, %newline\n"
      "  br i1 %stop, label %finish, label %check_nul\n"
      "check_nul:\n"
      "  %nul = icmp eq i32 %c, 0\n"
      "  br i1 %nul, label %nul_fail, label %fit\n"
      "fit:\n"
      "  %needed = add i64 %len, 2\n"
      "  %full = icmp ugt i64 %needed, %cap\n"
      "  br i1 %full, label %grow, label %append\n"
      "grow:\n"
      "  %cap2 = mul i64 %cap, 2\n"
      "  %size2 = add i64 %cap2, 4\n"
      "  %bigger = call ptr @realloc(ptr %buf, i64 %size2)\n"
      "  %bigger_null = icmp eq ptr %bigger, null\n"
      "  br i1 %bigger_null, label %alloc_fail, label %append\n"
      "append:\n"
      "  %room = phi ptr [ %buf, %fit ], [ %bigger, %grow ]\n"
      "  %room_cap = phi i64 [ %cap, %fit ], [ %cap2, %grow ]\n"
      "  %at = add i64 %len, 4\n"
      "  %slot = getelementptr i8, ptr %room, i64 %at\n"
      "  %byte = trunc i32 %c to i8\n"
      "  store i8 %byte, ptr %slot\n"
      "  %len1 = add i64 %len, 1\n"
      "  br label %next\n"
      "finish:\n"
      "  %end_at = add i64 %len, 4\n"
      "  %end = getelementptr i8, ptr %buf, i64 %end_at\n"
      "  store i8 0, ptr %end\n"
      "  %bytes = getelementptr i8, ptr %buf, i64 4\n"
      "  ret ptr %bytes\n"
      "nul_fail:\n"
      "  call void @__noria.rt.trap(ptr getelementptr inbounds "
      "({ i32, [30 x i8] }, ptr @.noria.read_line.nul, i32 0, i32 1))\n"
      "  unreachable\n"
      "alloc_fail:\n"
      "  call void @__noria.rt.trap(ptr getelementptr inbounds "
      "({ i32, [18 x i8] }, ptr @.noria.alloc.fail, i32 0, i32 1))\n"
      "  unreachable\n"
      "}\n\n"
      "define void @__noria.rt.drop_str(ptr %bytes) {\n"
      "entry:\n"
      "  %base = getelementptr i8, ptr %bytes, i64 -4\n"
      "  %tag = load i32, ptr %base\n"
      "  %heap = icmp sge i32 %tag, 0\n"
      "  br i1 %heap, label %free, label %done\n"
      "free:\n"
      "  call void @free(ptr %base)\n"
      "  br label %done\n"
      "done:\n"
      "  ret void\n"
      "}\n\n"
      "define ptr @__noria.rt.clone_str(ptr %bytes) {\n"
      "entry:\n"
      "  %base = getelementptr i8, ptr %bytes, i64 -4\n"
      "  %tag = load i32, ptr %base\n"
      "  %heap = icmp sge i32 %tag, 0\n"
      "  br i1 %heap, label %copy, label %immortal\n"
      "immortal:\n"
      "  ret ptr %bytes\n"
      "copy:\n"
      "  %len = call i64 @strlen(ptr %bytes)\n"
      "  %payload = add i64 %len, 1\n"
      "  %size = add i64 %payload, 4\n"
      "  %buf = call ptr @malloc(i64 %size)\n"
      "  %null = icmp eq ptr %buf, null\n"
      "  br i1 %null, label %trap, label %init\n"
      "trap:\n"
      "  call void @__noria.rt.trap(ptr @.noria.alloc.fail)\n"
      "  unreachable\n"
      "init:\n"
      "  store i32 1, ptr %buf\n"
      "  %dst = getelementptr i8, ptr %buf, i64 4\n"
      "  call ptr @strcpy(ptr %dst, ptr %bytes)\n"
      "  ret ptr %dst\n"
      "}\n\n";

  // Emitted only for a program whose `main` takes `args`. Builds the `[str]` (i64 count, then
  // one pointer per argument) from argc and argv. Each argv string is copied into a heap str,
  // because a str needs the 4-byte tag in front of its bytes and argv strings have none.
  constexpr std::string_view runtimeProgramArgumentsDefinition =
      "define private ptr @__noria.rt.program_args(i32 %argc, ptr %argv) {\n"
      "entry:\n"
      "  %count = sext i32 %argc to i64\n"
      "  %element_bytes = shl i64 %count, 3\n"
      "  %size = add i64 %element_bytes, 8\n"
      "  %array = call ptr @malloc(i64 %size)\n"
      "  %array_null = icmp eq ptr %array, null\n"
      "  br i1 %array_null, label %alloc_fail, label %init\n"
      "init:\n"
      "  store i64 %count, ptr %array\n"
      "  br label %next\n"
      "next:\n"
      "  %index = phi i64 [ 0, %init ], [ %index1, %copy ]\n"
      "  %more = icmp slt i64 %index, %count\n"
      "  br i1 %more, label %measure, label %done\n"
      "measure:\n"
      "  %source_slot = getelementptr ptr, ptr %argv, i64 %index\n"
      "  %source = load ptr, ptr %source_slot\n"
      "  %len = call i64 @strlen(ptr %source)\n"
      "  %str_size = add i64 %len, 5\n"
      "  %buf = call ptr @malloc(i64 %str_size)\n"
      "  %buf_null = icmp eq ptr %buf, null\n"
      "  br i1 %buf_null, label %alloc_fail, label %copy\n"
      "copy:\n"
      "  store i32 1, ptr %buf\n"
      "  %bytes = getelementptr i8, ptr %buf, i64 4\n"
      "  call ptr @strcpy(ptr %bytes, ptr %source)\n"
      "  %index1 = add i64 %index, 1\n"
      "  %slot = getelementptr ptr, ptr %array, i64 %index1\n"
      "  store ptr %bytes, ptr %slot\n"
      "  br label %next\n"
      "done:\n"
      "  ret ptr %array\n"
      "alloc_fail:\n"
      "  call void @__noria.rt.trap(ptr getelementptr inbounds "
      "({ i32, [18 x i8] }, ptr @.noria.alloc.fail, i32 0, i32 1))\n"
      "  unreachable\n"
      "}\n\n";

  inline std::string_view runtimeTrapDefinition() {
#if defined(__APPLE__) && defined(__aarch64__)
    return "define private void @\"__noria.rt.trap\"(ptr %msg) {\n"
           "entry:\n"
           "  %len = call i64 @strlen(ptr %msg)\n"
           "  call void asm sideeffect \"svc #0x80\", "
           "\"{x16},{x0},{x1},{x2},~{memory}\" (i64 536870916, i64 2, ptr %msg, i64 %len)\n"
           "  call void asm sideeffect \"svc #0x80\", \"{x16},{x0},~{memory}\" (i64 536870913, "
           "i64 70)\n"
           "  unreachable\n"
           "}\n\n";
#elif defined(__APPLE__) && defined(__x86_64__)
    return "define private void @\"__noria.rt.trap\"(ptr %msg) {\n"
           "entry:\n"
           "  %len = call i64 @strlen(ptr %msg)\n"
           "  call void asm sideeffect \"syscall\", "
           "\"{ax},{di},{si},{dx},~{rcx},~{r11},~{memory}\" (i64 536870916, i64 2, ptr %msg, i64 "
           "%len)\n"
           "  call void asm sideeffect \"syscall\", \"{ax},{di},~{rcx},~{r11},~{memory}\" (i64 "
           "536870913, i64 70)\n"
           "  unreachable\n"
           "}\n\n";
#elif defined(__linux__) && defined(__aarch64__)
    return "define private void @\"__noria.rt.trap\"(ptr %msg) {\n"
           "entry:\n"
           "  %len = call i64 @strlen(ptr %msg)\n"
           "  call void asm sideeffect \"svc #0\", \"{x8},{x0},{x1},{x2},~{memory}\" (i64 64, "
           "i64 2, ptr %msg, i64 %len)\n"
           "  call void asm sideeffect \"svc #0\", \"{x8},{x0},~{memory}\" (i64 93, i64 70)\n"
           "  unreachable\n"
           "}\n\n";
#elif defined(__linux__) && defined(__x86_64__)
    return "define private void @\"__noria.rt.trap\"(ptr %msg) {\n"
           "entry:\n"
           "  %len = call i64 @strlen(ptr %msg)\n"
           "  call void asm sideeffect \"syscall\", "
           "\"{ax},{di},{si},{dx},~{rcx},~{r11},~{memory}\" (i64 1, i64 2, ptr %msg, i64 %len)\n"
           "  call void asm sideeffect \"syscall\", \"{ax},{di},~{rcx},~{r11},~{memory}\" (i64 60, "
           "i64 "
           "70)\n"
           "  unreachable\n"
           "}\n\n";
#else
    return "";
#endif
  }

} // namespace noria::runtime
