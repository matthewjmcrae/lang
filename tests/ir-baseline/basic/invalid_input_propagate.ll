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

@.str.0 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"sum of \00" }
@.str.1 = private unnamed_addr constant { i32, [11 x i8] } { i32 -1, [11 x i8] c"factorials\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"invalid\00" }
define { i1, i32 } @factorial(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = icmp slt i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  %t2 = insertvalue { i1, i32 } poison, i1 true, 0
  %t3 = insertvalue { i1, i32 } %t2, i32 0, 1
  ret { i1, i32 } %t3
if.else0:
  br label %if.end0
if.end0:
  %t4 = load i32, ptr %n
  %t5 = icmp sle i32 %t4, 1
  br i1 %t5, label %if.then1, label %if.else1
if.then1:
  %t6 = insertvalue { i1, i32 } poison, i1 false, 0
  %t7 = insertvalue { i1, i32 } %t6, i32 1, 1
  ret { i1, i32 } %t7
if.else1:
  br label %if.end1
if.end1:
  %t8 = load i32, ptr %n
  %t9 = load i32, ptr %n
  %t10 = sub i32 %t9, 1
  %t11 = call { i1, i32 } @factorial(i32 %t10)
  %t12 = extractvalue { i1, i32 } %t11, 0
  %t13 = extractvalue { i1, i32 } %t11, 1
  br i1 %t12, label %propagate.invalid2, label %propagate.valid2
propagate.invalid2:
  %t14 = insertvalue { i1, i32 } poison, i1 true, 0
  %t15 = insertvalue { i1, i32 } %t14, i32 0, 1
  ret { i1, i32 } %t15
propagate.valid2:
  %t16 = mul i32 %t8, %t13
  %t17 = insertvalue { i1, i32 } poison, i1 false, 0
  %t18 = insertvalue { i1, i32 } %t17, i32 %t16, 1
  ret { i1, i32 } %t18
}

define i1 @require_small(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %n
  %t1 = icmp sgt i32 %t0, 10
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i1 true
if.else0:
  br label %if.end0
if.end0:
  ret i1 false
}

define { i1, i32 } @sum_of_factorials(i32 %a.param, i32 %b.param) {
entry:
  %a = alloca i32
  store i32 %a.param, ptr %a
  %b = alloca i32
  store i32 %b.param, ptr %b
  %t0 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.0, i32 0, i32 1
  %t1 = getelementptr inbounds { i32, [11 x i8] }, ptr @.str.1, i32 0, i32 1
  %t2 = call i64 @strlen(ptr %t0)
  %t3 = call i64 @strlen(ptr %t1)
  %t4 = add i64 %t2, %t3
  %t5 = add i64 %t4, 1
  %t6 = add i64 %t5, 4
  %t7 = call ptr @malloc(i64 %t6)
  %t8 = icmp ne ptr %t7, null
  br i1 %t8, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t9 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t9)
  unreachable
alloc.ok0:
  store i32 1, ptr %t7
  %t10 = getelementptr i8, ptr %t7, i64 4
  call ptr @strcpy(ptr %t10, ptr %t0)
  call ptr @strcat(ptr %t10, ptr %t1)
  %label.slot11 = alloca ptr
  %label.owned11 = alloca i1
  store ptr %t10, ptr %label.slot11
  store i1 true, ptr %label.owned11
  %t12 = load i32, ptr %a
  %t13 = call i1 @require_small(i32 %t12)
  br i1 %t13, label %propagate.invalid1, label %propagate.valid1
propagate.invalid1:
  %t14 = load i1, ptr %label.owned11
  br i1 %t14, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t15 = load ptr, ptr %label.slot11
  call void @__noria.rt.drop_str(ptr %t15)
  br label %drop.local.end2
drop.local.end2:
  %t16 = insertvalue { i1, i32 } poison, i1 true, 0
  %t17 = insertvalue { i1, i32 } %t16, i32 0, 1
  ret { i1, i32 } %t17
propagate.valid1:
  %t18 = load i32, ptr %a
  %t19 = call { i1, i32 } @factorial(i32 %t18)
  %t20 = extractvalue { i1, i32 } %t19, 0
  %t21 = extractvalue { i1, i32 } %t19, 1
  br i1 %t20, label %propagate.invalid3, label %propagate.valid3
propagate.invalid3:
  %t22 = load i1, ptr %label.owned11
  br i1 %t22, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t23 = load ptr, ptr %label.slot11
  call void @__noria.rt.drop_str(ptr %t23)
  br label %drop.local.end4
drop.local.end4:
  %t24 = insertvalue { i1, i32 } poison, i1 true, 0
  %t25 = insertvalue { i1, i32 } %t24, i32 0, 1
  ret { i1, i32 } %t25
propagate.valid3:
  %first.slot26 = alloca i32
  store i32 %t21, ptr %first.slot26
  %second.slot27 = alloca i32
  store i32 0, ptr %second.slot27
  %t28 = load i32, ptr %b
  %t29 = call { i1, i32 } @factorial(i32 %t28)
  %t30 = extractvalue { i1, i32 } %t29, 0
  %t31 = extractvalue { i1, i32 } %t29, 1
  br i1 %t30, label %propagate.invalid5, label %propagate.valid5
propagate.invalid5:
  %t32 = load i1, ptr %label.owned11
  br i1 %t32, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t33 = load ptr, ptr %label.slot11
  call void @__noria.rt.drop_str(ptr %t33)
  br label %drop.local.end6
drop.local.end6:
  %t34 = insertvalue { i1, i32 } poison, i1 true, 0
  %t35 = insertvalue { i1, i32 } %t34, i32 0, 1
  ret { i1, i32 } %t35
propagate.valid5:
  store i32 %t31, ptr %second.slot27
  %t36 = load ptr, ptr %label.slot11
  %t37 = call i64 @strlen(ptr %t36)
  %t38 = trunc i64 %t37 to i32
  %t39 = icmp eq i32 %t38, 0
  br i1 %t39, label %if.then7, label %if.else7
if.then7:
  %t40 = load i1, ptr %label.owned11
  br i1 %t40, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t41 = load ptr, ptr %label.slot11
  call void @__noria.rt.drop_str(ptr %t41)
  br label %drop.local.end8
drop.local.end8:
  %t42 = insertvalue { i1, i32 } poison, i1 false, 0
  %t43 = insertvalue { i1, i32 } %t42, i32 0, 1
  ret { i1, i32 } %t43
if.else7:
  br label %if.end7
if.end7:
  %t44 = load i32, ptr %first.slot26
  %t45 = load i32, ptr %second.slot27
  %t46 = add i32 %t44, %t45
  %t47 = load i1, ptr %label.owned11
  br i1 %t47, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t48 = load ptr, ptr %label.slot11
  call void @__noria.rt.drop_str(ptr %t48)
  br label %drop.local.end9
drop.local.end9:
  %t49 = insertvalue { i1, i32 } poison, i1 false, 0
  %t50 = insertvalue { i1, i32 } %t49, i32 %t46, 1
  ret { i1, i32 } %t50
}

define { i1, i32 } @checked_sum(i32 %a.param, i32 %b.param) {
entry:
  %a = alloca i32
  store i32 %a.param, ptr %a
  %b = alloca i32
  store i32 %b.param, ptr %b
  %t0 = load i32, ptr %a
  %t1 = load i32, ptr %b
  %t2 = call { i1, i32 } @sum_of_factorials(i32 %t0, i32 %t1)
  %t3 = extractvalue { i1, i32 } %t2, 0
  %t4 = extractvalue { i1, i32 } %t2, 1
  br i1 %t3, label %propagate.invalid0, label %propagate.valid0
propagate.invalid0:
  %t5 = insertvalue { i1, i32 } poison, i1 true, 0
  %t6 = insertvalue { i1, i32 } %t5, i32 0, 1
  ret { i1, i32 } %t6
propagate.valid0:
  %t7 = insertvalue { i1, i32 } poison, i1 false, 0
  %t8 = insertvalue { i1, i32 } %t7, i32 %t4, 1
  ret { i1, i32 } %t8
}

define void @show(i32 %a.param, i32 %b.param) {
entry:
  %a = alloca i32
  store i32 %a.param, ptr %a
  %b = alloca i32
  store i32 %b.param, ptr %b
  %t0 = load i32, ptr %a
  %t1 = load i32, ptr %b
  %t2 = call { i1, i32 } @checked_sum(i32 %t0, i32 %t1)
  %t3 = extractvalue { i1, i32 } %t2, 0
  %t4 = extractvalue { i1, i32 } %t2, 1
  %total.slot5 = alloca i32
  store i32 %t4, ptr %total.slot5
  br i1 %t3, label %if.then0, label %if.else0
if.then0:
  %t6 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.3, i32 0, i32 1
  %t7 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t7, ptr %t6)
  call i32 @putchar(i32 10)
  ret void
if.else0:
  br label %if.end0
if.end0:
  %t8 = load i32, ptr %total.slot5
  call void @noria_print_int(i32 %t8)
  call i32 @putchar(i32 10)
  ret void
}

define i32 @main() {
entry:
  call void @show(i32 3, i32 4)
  call void @show(i32 -1, i32 4)
  call void @show(i32 3, i32 -1)
  call void @show(i32 11, i32 4)
  call void @show(i32 0, i32 5)
  ret i32 0
}

