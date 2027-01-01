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
@.str.2 = private unnamed_addr constant { i32, [9 x i8] } { i32 -1, [9 x i8] c"FizzBuzz\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"Fizz\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"Buzz\00" }
define i32 @main() {
entry:
  %i.slot0 = alloca i32
  store i32 1, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = icmp sle i32 %t1, 100
  br i1 %t2, label %while.body0, label %while.end0
while.body0:
  %t3 = load i32, ptr %i.slot0
  %t5 = icmp ne i32 15, 0
  br i1 %t5, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t6 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t6)
  unreachable
integer.divisor.ok2:
  %t7 = icmp eq i32 %t3, -2147483648
  %t8 = icmp eq i32 15, -1
  %t9 = and i1 %t7, %t8
  %t10 = xor i1 %t9, true
  br i1 %t10, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t11 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.overflow.ok3:
  %t4 = srem i32 %t3, 15
  %t12 = icmp eq i32 %t4, 0
  br i1 %t12, label %if.then1, label %if.else1
if.then1:
  %t13 = getelementptr inbounds { i32, [9 x i8] }, ptr @.str.2, i32 0, i32 1
  %t14 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t14, ptr %t13)
  call i32 @putchar(i32 10)
  br label %if.end1
if.else1:
  %t15 = load i32, ptr %i.slot0
  %t17 = icmp ne i32 3, 0
  br i1 %t17, label %integer.divisor.ok5, label %integer.divisor.fail5
integer.divisor.fail5:
  %t18 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t18)
  unreachable
integer.divisor.ok5:
  %t19 = icmp eq i32 %t15, -2147483648
  %t20 = icmp eq i32 3, -1
  %t21 = and i1 %t19, %t20
  %t22 = xor i1 %t21, true
  br i1 %t22, label %integer.overflow.ok6, label %integer.overflow.fail6
integer.overflow.fail6:
  %t23 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
integer.overflow.ok6:
  %t16 = srem i32 %t15, 3
  %t24 = icmp eq i32 %t16, 0
  br i1 %t24, label %if.then4, label %if.else4
if.then4:
  %t25 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.5, i32 0, i32 1
  %t26 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t26, ptr %t25)
  call i32 @putchar(i32 10)
  br label %if.end4
if.else4:
  %t27 = load i32, ptr %i.slot0
  %t29 = icmp ne i32 5, 0
  br i1 %t29, label %integer.divisor.ok8, label %integer.divisor.fail8
integer.divisor.fail8:
  %t30 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
integer.divisor.ok8:
  %t31 = icmp eq i32 %t27, -2147483648
  %t32 = icmp eq i32 5, -1
  %t33 = and i1 %t31, %t32
  %t34 = xor i1 %t33, true
  br i1 %t34, label %integer.overflow.ok9, label %integer.overflow.fail9
integer.overflow.fail9:
  %t35 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t35)
  unreachable
integer.overflow.ok9:
  %t28 = srem i32 %t27, 5
  %t36 = icmp eq i32 %t28, 0
  br i1 %t36, label %if.then7, label %if.else7
if.then7:
  %t37 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.8, i32 0, i32 1
  %t38 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t38, ptr %t37)
  call i32 @putchar(i32 10)
  br label %if.end7
if.else7:
  %t39 = load i32, ptr %i.slot0
  call void @noria_print_int(i32 %t39)
  call i32 @putchar(i32 10)
  br label %if.end7
if.end7:
  br label %if.end4
if.end4:
  br label %if.end1
if.end1:
  %t40 = load i32, ptr %i.slot0
  %t41 = add i32 %t40, 1
  store i32 %t41, ptr %i.slot0
  br label %while.cond0
while.end0:
  ret i32 0
}

