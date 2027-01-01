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

define { i1, i32 } @__noria.rt.parse_int(ptr %text) {
entry:
  %first = load i8, ptr %text
  %negative = icmp eq i8 %first, 45
  %start = zext i1 %negative to i64
  br label %next
next:
  %index = phi i64 [ %start, %entry ], [ %index1, %accept ]
  %magnitude = phi i64 [ 0, %entry ], [ %grown, %accept ]
  %cp = getelementptr i8, ptr %text, i64 %index
  %byte = load i8, ptr %cp
  %at_end = icmp eq i8 %byte, 0
  br i1 %at_end, label %finish, label %digit
digit:
  %ch = zext i8 %byte to i64
  %d = sub i64 %ch, 48
  %is_digit = icmp ult i64 %d, 10
  br i1 %is_digit, label %grow, label %invalid
grow:
  %scaled = mul i64 %magnitude, 10
  %grown = add i64 %scaled, %d
  %too_big = icmp ugt i64 %grown, 2147483648
  br i1 %too_big, label %invalid, label %accept
accept:
  %index1 = add i64 %index, 1
  br label %next
finish:
  %no_digits = icmp eq i64 %index, %start
  br i1 %no_digits, label %invalid, label %sign
sign:
  %negated = sub i64 0, %magnitude
  %signed = select i1 %negative, i64 %negated, i64 %magnitude
  %above_max = icmp sgt i64 %signed, 2147483647
  br i1 %above_max, label %invalid, label %valid
valid:
  %value = trunc i64 %signed to i32
  %result = insertvalue { i1, i32 } { i1 false, i32 undef }, i32 %value, 1
  ret { i1, i32 } %result
invalid:
  ret { i1, i32 } { i1 true, i32 0 }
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

@.str.0 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [13 x i8] } { i32 -1, [13 x i8] c"not positive\00" }
@.str.5 = private unnamed_addr constant { i32, [9 x i8] } { i32 -1, [9 x i8] c"positive\00" }
@.str.6 = private unnamed_addr constant { i32, [13 x i8] } { i32 -1, [13 x i8] c"three is odd\00" }
define { i1, i32 } @half(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t2 = icmp ne i32 2, 0
  br i1 %t2, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t3 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3)
  unreachable
integer.divisor.ok1:
  %t4 = icmp eq i32 %t0, -2147483648
  %t5 = icmp eq i32 2, -1
  %t6 = and i1 %t4, %t5
  %t7 = xor i1 %t6, true
  br i1 %t7, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t8 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.overflow.ok2:
  %t1 = srem i32 %t0, 2
  %t9 = icmp ne i32 %t1, 0
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = insertvalue { i1, i32 } poison, i1 true, 0
  %t11 = insertvalue { i1, i32 } %t10, i32 0, 1
  ret { i1, i32 } %t11
if.else0:
  br label %if.end0
if.end0:
  %t12 = load i32, ptr %n
  %t14 = icmp ne i32 2, 0
  br i1 %t14, label %integer.divisor.ok3, label %integer.divisor.fail3
integer.divisor.fail3:
  %t15 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.divisor.ok3:
  %t16 = icmp eq i32 %t12, -2147483648
  %t17 = icmp eq i32 2, -1
  %t18 = and i1 %t16, %t17
  %t19 = xor i1 %t18, true
  br i1 %t19, label %integer.overflow.ok4, label %integer.overflow.fail4
integer.overflow.fail4:
  %t20 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t20)
  unreachable
integer.overflow.ok4:
  %t13 = sdiv i32 %t12, 2
  %t21 = insertvalue { i1, i32 } poison, i1 false, 0
  %t22 = insertvalue { i1, i32 } %t21, i32 %t13, 1
  ret { i1, i32 } %t22
}

define i1 @require_positive(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = icmp sle i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i1 true
if.else0:
  br label %if.end0
if.end0:
  ret i1 false
}

define i32 @half_or_zero(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = call { i1, i32 } @half(i32 %t0)
  %t2 = extractvalue { i1, i32 } %t1, 0
  %t3 = extractvalue { i1, i32 } %t1, 1
  %result.slot4 = alloca i32
  store i32 %t3, ptr %result.slot4
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  store i32 0, ptr %result.slot4
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t5 = load i32, ptr %result.slot4
  ret i32 %t5
}

define i32 @half_or_minus_one(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %result.slot0 = alloca i32
  store i32 0, ptr %result.slot0
  %t1 = load i32, ptr %n
  %t2 = call { i1, i32 } @half(i32 %t1)
  %t3 = extractvalue { i1, i32 } %t2, 0
  %t4 = extractvalue { i1, i32 } %t2, 1
  store i32 %t4, ptr %result.slot0
  br i1 %t3, label %if.then0, label %if.else0
if.then0:
  ret i32 -1
if.else0:
  br label %if.end0
if.end0:
  %t5 = load i32, ptr %result.slot0
  ret i32 %t5
}

define i32 @half_or_sign(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = call { i1, i32 } @half(i32 %t0)
  %t2 = extractvalue { i1, i32 } %t1, 0
  %t3 = extractvalue { i1, i32 } %t1, 1
  %result.slot4 = alloca i32
  store i32 %t3, ptr %result.slot4
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t5 = load i32, ptr %n
  %t6 = icmp slt i32 %t5, 0
  br i1 %t6, label %if.then1, label %if.else1
if.then1:
  store i32 -1, ptr %result.slot4
  br label %if.end1
if.else1:
  store i32 1, ptr %result.slot4
  br label %if.end1
if.end1:
  br label %if.end0
if.else0:
  %t7 = load i32, ptr %result.slot4
  %t8 = mul i32 %t7, 100
  store i32 %t8, ptr %result.slot4
  br label %if.end0
if.end0:
  %t9 = load i32, ptr %result.slot4
  ret i32 %t9
}

define void @describe(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = call i1 @require_positive(i32 %t0)
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  %t2 = getelementptr inbounds { i32, [13 x i8] }, ptr @.str.4, i32 0, i32 1
  %t3 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3, ptr %t2)
  br label %if.end0
if.else0:
  %t4 = getelementptr inbounds { i32, [9 x i8] }, ptr @.str.5, i32 0, i32 1
  %t5 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t5, ptr %t4)
  br label %if.end0
if.end0:
  call i32 @putchar(i32 10)
  ret void
}

define void @show(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  call void @noria_print_int(i32 %t0)
  call i32 @putchar(i32 10)
  ret void
}

define i32 @main() {
entry:
  %t0 = call i32 @half_or_zero(i32 8)
  call void @show(i32 %t0)
  %t1 = call i32 @half_or_zero(i32 7)
  call void @show(i32 %t1)
  %t2 = call i32 @half_or_minus_one(i32 10)
  call void @show(i32 %t2)
  %t3 = call i32 @half_or_minus_one(i32 3)
  call void @show(i32 %t3)
  %t4 = call i32 @half_or_sign(i32 6)
  call void @show(i32 %t4)
  %t5 = call i32 @half_or_sign(i32 5)
  call void @show(i32 %t5)
  %t6 = call i32 @half_or_sign(i32 -5)
  call void @show(i32 %t6)
  call void @describe(i32 2)
  call void @describe(i32 -2)
  %t7 = call { i1, i32 } @half(i32 3)
  %t8 = extractvalue { i1, i32 } %t7, 0
  %t9 = extractvalue { i1, i32 } %t7, 1
  %odd.slot10 = alloca i1
  store i1 %t8, ptr %odd.slot10
  %t11 = load i1, ptr %odd.slot10
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [13 x i8] }, ptr @.str.6, i32 0, i32 1
  %t13 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t13, ptr %t12)
  call i32 @putchar(i32 10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  ret i32 0
}

