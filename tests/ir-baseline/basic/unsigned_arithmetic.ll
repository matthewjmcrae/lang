target triple = "arm64-apple-macosx26.0.0"
target datalayout = "e-m:o-i64:64-i128:128-n32:64-S128"
declare i32 @printf(ptr, ...)
declare i32 @putchar(i32)
declare double @llvm.sqrt.f64(double)
declare double @llvm.pow.f64(double, double)
declare i64 @strlen(ptr)
declare i32 @strcmp(ptr, ptr)
declare ptr @malloc(i64)
declare ptr @realloc(ptr, i64)
declare void @free(ptr)
declare ptr @strcpy(ptr, ptr)
declare ptr @strcat(ptr, ptr)
@.fmt.float = private unnamed_addr constant [3 x i8] c"%g\00"
@.fmt.str = private unnamed_addr constant [3 x i8] c"%s\00"
@.noria.alloc.fail = private unnamed_addr constant { i32, [18 x i8] } { i32 -1, [18 x i8] c"allocation failed\00" }

define void @noria_print_int(i32 %value) {
entry:
  %is_zero = icmp eq i32 %value, 0
  br i1 %is_zero, label %zero, label %check_sign
zero:
  call i32 @putchar(i32 48)
  ret void
check_sign:
  %is_neg = icmp slt i32 %value, 0
  br i1 %is_neg, label %negate, label %digits
negate:
  call i32 @putchar(i32 45)
  %abs = sub i32 0, %value
  br label %digits
digits:
  %n = phi i32 [ %value, %check_sign ], [ %abs, %negate ]
  %v = alloca i32
  store i32 %n, ptr %v
  %pos = alloca i32
  store i32 0, ptr %pos
  %buf = alloca [12 x i8]
  br label %extract
extract:
  %cur = load i32, ptr %v
  %done = icmp eq i32 %cur, 0
  br i1 %done, label %print, label %push
push:
  %digit = urem i32 %cur, 10
  %p = load i32, ptr %pos
  %ch = add i32 %digit, 48
  %slot = getelementptr [12 x i8], ptr %buf, i32 0, i32 %p
  %byte = trunc i32 %ch to i8
  store i8 %byte, ptr %slot
  %pnext = add i32 %p, 1
  store i32 %pnext, ptr %pos
  %next = udiv i32 %cur, 10
  store i32 %next, ptr %v
  br label %extract
print:
  %count = load i32, ptr %pos
  %idx = alloca i32
  store i32 %count, ptr %idx
  br label %print_loop
print_loop:
  %i = load i32, ptr %idx
  %more = icmp ugt i32 %i, 0
  br i1 %more, label %print_one, label %end
print_one:
  %i1 = sub i32 %i, 1
  %cp = getelementptr [12 x i8], ptr %buf, i32 0, i32 %i1
  %loaded = load i8, ptr %cp
  %c = zext i8 %loaded to i32
  call i32 @putchar(i32 %c)
  store i32 %i1, ptr %idx
  br label %print_loop
end:
  ret void
}

define i32 @noria_hash_str(ptr %s) {
entry:
  %len64 = call i64 @strlen(ptr %s)
  %len = trunc i64 %len64 to i32
  %hash = alloca i32
  store i32 5381, ptr %hash
  %idx = alloca i32
  store i32 0, ptr %idx
  br label %loop
loop:
  %i = load i32, ptr %idx
  %done = icmp sge i32 %i, %len
  br i1 %done, label %finish, label %body
body:
  %cp = getelementptr i8, ptr %s, i32 %i
  %byte = load i8, ptr %cp
  %ch = zext i8 %byte to i32
  %cur = load i32, ptr %hash
  %scaled = mul i32 %cur, 33
  %next = add i32 %scaled, %ch
  store i32 %next, ptr %hash
  %i1 = add i32 %i, 1
  store i32 %i1, ptr %idx
  br label %loop
finish:
  %raw = load i32, ptr %hash
  %masked = and i32 %raw, 2147483647
  ret i32 %masked
}

define void @__noria.rt.drop_str(ptr %bytes) {
entry:
  %base = getelementptr i8, ptr %bytes, i64 -4
  %tag = load i32, ptr %base
  %heap = icmp sge i32 %tag, 0
  br i1 %heap, label %free, label %done
free:
  call void @free(ptr %base)
  br label %done
done:
  ret void
}

define ptr @__noria.rt.clone_str(ptr %bytes) {
entry:
  %base = getelementptr i8, ptr %bytes, i64 -4
  %tag = load i32, ptr %base
  %heap = icmp sge i32 %tag, 0
  br i1 %heap, label %copy, label %immortal
immortal:
  ret ptr %bytes
copy:
  %len = call i64 @strlen(ptr %bytes)
  %payload = add i64 %len, 1
  %size = add i64 %payload, 4
  %buf = call ptr @malloc(i64 %size)
  %null = icmp eq ptr %buf, null
  br i1 %null, label %trap, label %init
trap:
  call void @__noria.rt.trap(ptr @.noria.alloc.fail)
  unreachable
init:
  store i32 1, ptr %buf
  %dst = getelementptr i8, ptr %buf, i64 4
  call ptr @strcpy(ptr %dst, ptr %bytes)
  ret ptr %dst
}

define private void @"__noria.rt.trap"(ptr %msg) {
entry:
  %len = call i64 @strlen(ptr %msg)
  call void asm sideeffect "svc #0x80", "{x16},{x0},{x1},{x2},~{memory}" (i64 536870916, i64 2, ptr %msg, i64 %len)
  call void asm sideeffect "svc #0x80", "{x16},{x0},~{memory}" (i64 536870913, i64 70)
  unreachable
}

@.str.0 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.4 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..31)\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.6 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.7 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.8 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.9 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.10 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..63)\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.12 = private unnamed_addr constant { i32, [17 x i8] } { i32 -1, [17 x i8] c"unsigned compare\00" }
define i32 @main() {
entry:
  %big.slot0 = alloca i32
  store i32 4000000000, ptr %big.slot0
  %t1 = load i32, ptr %big.slot0
  %t3 = icmp ne i32 3, 0
  br i1 %t3, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t4 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
integer.divisor.ok0:
  %t2 = udiv i32 %t1, 3
  %t5 = zext i32 %t2 to i64
  %t6 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.1, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t6, i64 %t5)
  call i32 @putchar(i32 10)
  %t7 = load i32, ptr %big.slot0
  %t9 = icmp ne i32 7, 0
  br i1 %t9, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t10 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok1:
  %t8 = urem i32 %t7, 7
  %t11 = zext i32 %t8 to i64
  %t12 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.3, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t12, i64 %t11)
  call i32 @putchar(i32 10)
  %t13 = load i32, ptr %big.slot0
  %t15 = icmp ult i32 30, 32
  br i1 %t15, label %integer.shift.ok2, label %integer.shift.fail2
integer.shift.fail2:
  %t16 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.shift.ok2:
  %t14 = lshr i32 %t13, 30
  %t17 = zext i32 %t14 to i64
  %t18 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.5, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t18, i64 %t17)
  call i32 @putchar(i32 10)
  %t19 = load i32, ptr %big.slot0
  %t20 = sub i32 4294967295, %t19
  %t21 = zext i32 %t20 to i64
  %t22 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.6, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t22, i64 %t21)
  call i32 @putchar(i32 10)
  %zero.slot23 = alloca i32
  store i32 0, ptr %zero.slot23
  %t24 = load i32, ptr %zero.slot23
  %t25 = sub i32 %t24, 1
  %t26 = zext i32 %t25 to i64
  %t27 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.7, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t27, i64 %t26)
  call i32 @putchar(i32 10)
  %byte.slot28 = alloca i8
  store i8 255, ptr %byte.slot28
  %t29 = load i8, ptr %byte.slot28
  %t30 = add i8 %t29, 1
  %t31 = zext i8 %t30 to i64
  %t32 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.8, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t32, i64 %t31)
  call i32 @putchar(i32 10)
  %t33 = xor i8 0, -1
  %mask.slot34 = alloca i8
  store i8 %t33, ptr %mask.slot34
  %t35 = load i8, ptr %mask.slot34
  %t36 = zext i8 %t35 to i64
  %t37 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.9, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t37, i64 %t36)
  call i32 @putchar(i32 10)
  %wide.slot38 = alloca i64
  store i64 1, ptr %wide.slot38
  %t39 = load i64, ptr %wide.slot38
  %t41 = icmp ult i64 63, 64
  br i1 %t41, label %integer.shift.ok3, label %integer.shift.fail3
integer.shift.fail3:
  %t42 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t42)
  unreachable
integer.shift.ok3:
  %t40 = shl i64 %t39, 63
  %t43 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.11, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t43, i64 %t40)
  call i32 @putchar(i32 10)
  %t44 = load i32, ptr %big.slot0
  %t45 = icmp ugt i32 %t44, 1
  br i1 %t45, label %if.then4, label %if.else4
if.then4:
  %t46 = getelementptr inbounds { i32, [17 x i8] }, ptr @.str.12, i32 0, i32 1
  %t47 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t47, ptr %t46)
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  call i32 @putchar(i32 10)
  ret i32 0
}

