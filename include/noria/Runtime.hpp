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

  constexpr std::array<std::string_view, 11> runtimeDeclarations = {
      "declare i32 @printf(ptr, ...)\n",
      "declare i32 @putchar(i32)\n",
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

  constexpr std::array<std::string_view, 3> runtimeGlobals = {
      "@.fmt.float = private unnamed_addr constant [3 x i8] c\"%g\\00\"\n",
      "@.fmt.str = private unnamed_addr constant [3 x i8] c\"%s\\00\"\n",
      "@.noria.alloc.fail = private unnamed_addr constant { i32, [18 x i8] } "
      "{ i32 -1, [18 x i8] c\"allocation failed\\00\" }\n",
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
      // parse_int: an optional '-' and then one or more decimal digits. The magnitude is kept
      // in an i64 and checked after every digit, so text of any length cannot wrap it.
      "define { i1, i32 } @__noria.rt.parse_int(ptr %text) {\n"
      "entry:\n"
      "  %first = load i8, ptr %text\n"
      "  %negative = icmp eq i8 %first, 45\n"
      "  %start = zext i1 %negative to i64\n"
      "  br label %next\n"
      "next:\n"
      "  %index = phi i64 [ %start, %entry ], [ %index1, %accept ]\n"
      "  %magnitude = phi i64 [ 0, %entry ], [ %grown, %accept ]\n"
      "  %cp = getelementptr i8, ptr %text, i64 %index\n"
      "  %byte = load i8, ptr %cp\n"
      "  %at_end = icmp eq i8 %byte, 0\n"
      "  br i1 %at_end, label %finish, label %digit\n"
      "digit:\n"
      "  %ch = zext i8 %byte to i64\n"
      "  %d = sub i64 %ch, 48\n"
      "  %is_digit = icmp ult i64 %d, 10\n"
      "  br i1 %is_digit, label %grow, label %invalid\n"
      "grow:\n"
      "  %scaled = mul i64 %magnitude, 10\n"
      "  %grown = add i64 %scaled, %d\n"
      "  %too_big = icmp ugt i64 %grown, 2147483648\n"
      "  br i1 %too_big, label %invalid, label %accept\n"
      "accept:\n"
      "  %index1 = add i64 %index, 1\n"
      "  br label %next\n"
      "finish:\n"
      "  %no_digits = icmp eq i64 %index, %start\n"
      "  br i1 %no_digits, label %invalid, label %sign\n"
      "sign:\n"
      "  %negated = sub i64 0, %magnitude\n"
      "  %signed = select i1 %negative, i64 %negated, i64 %magnitude\n"
      "  %above_max = icmp sgt i64 %signed, 2147483647\n"
      "  br i1 %above_max, label %invalid, label %valid\n"
      "valid:\n"
      "  %value = trunc i64 %signed to i32\n"
      "  %result = insertvalue { i1, i32 } { i1 false, i32 undef }, i32 %value, 1\n"
      "  ret { i1, i32 } %result\n"
      "invalid:\n"
      "  ret { i1, i32 } { i1 true, i32 0 }\n"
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
