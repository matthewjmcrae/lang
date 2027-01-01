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

@.str.0 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"invalid\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"0\00" }
@.str.2 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"42\00" }
@.str.3 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"-17\00" }
@.str.4 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"007\00" }
@.str.5 = private unnamed_addr constant { i32, [11 x i8] } { i32 -1, [11 x i8] c"2147483647\00" }
@.str.6 = private unnamed_addr constant { i32, [12 x i8] } { i32 -1, [12 x i8] c"-2147483648\00" }
@.str.7 = private unnamed_addr constant { i32, [11 x i8] } { i32 -1, [11 x i8] c"2147483648\00" }
@.str.8 = private unnamed_addr constant { i32, [12 x i8] } { i32 -1, [12 x i8] c"-2147483649\00" }
@.str.9 = private unnamed_addr constant { i32, [24 x i8] } { i32 -1, [24 x i8] c"99999999999999999999999\00" }
@.str.10 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.11 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"-\00" }
@.str.12 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"12a\00" }
@.str.13 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c" 5\00" }
@.str.14 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"5 \00" }
@.str.15 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"+5\00" }
@.str.16 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"--5\00" }
@.str.17 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"1.5\00" }
@.str.18 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"1\00" }
@.str.19 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"2\00" }
@.str.20 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"40\00" }
@.str.22 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"2\00" }
@.str.23 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"40\00" }
@.str.24 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.25 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"7\00" }
@.str.26 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.27 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [17 x i8] } { i32 -1, [17 x i8] c"checked directly\00" }
@.str.29 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"abc\00" }
define void @show(ptr %text.param) {
entry:
  %text.owned = alloca i1
  %text = alloca ptr
  store ptr %text.param, ptr %text
  store i1 false, ptr %text.owned
  %t0 = load ptr, ptr %text
  %t1 = call { i1, i32 } @__noria.rt.parse_int(ptr %t0)
  %t2 = extractvalue { i1, i32 } %t1, 0
  %t3 = extractvalue { i1, i32 } %t1, 1
  %value.slot4 = alloca i32
  store i32 %t3, ptr %value.slot4
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.0, i32 0, i32 1
  %t6 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t6, ptr %t5)
  call i32 @putchar(i32 10)
  %t7 = load i1, ptr %text.owned
  br i1 %t7, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t8 = load ptr, ptr %text
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end1
drop.local.end1:
  ret void
if.else0:
  br label %if.end0
if.end0:
  %t9 = load i32, ptr %value.slot4
  call void @noria_print_int(i32 %t9)
  call i32 @putchar(i32 10)
  %t10 = load i1, ptr %text.owned
  br i1 %t10, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t11 = load ptr, ptr %text
  call void @__noria.rt.drop_str(ptr %t11)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define { i1, i32 } @sum(ptr %a.param, ptr %b.param) {
entry:
  %a.owned = alloca i1
  %a = alloca ptr
  store ptr %a.param, ptr %a
  store i1 false, ptr %a.owned
  %b.owned = alloca i1
  %b = alloca ptr
  store ptr %b.param, ptr %b
  store i1 false, ptr %b.owned
  %t0 = load ptr, ptr %a
  %t1 = call { i1, i32 } @__noria.rt.parse_int(ptr %t0)
  %t2 = extractvalue { i1, i32 } %t1, 0
  %t3 = extractvalue { i1, i32 } %t1, 1
  br i1 %t2, label %propagate.invalid0, label %propagate.valid0
propagate.invalid0:
  %t4 = load i1, ptr %b.owned
  br i1 %t4, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t5 = load ptr, ptr %b
  call void @__noria.rt.drop_str(ptr %t5)
  br label %drop.local.end1
drop.local.end1:
  %t6 = load i1, ptr %a.owned
  br i1 %t6, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t7 = load ptr, ptr %a
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end2
drop.local.end2:
  %t8 = insertvalue { i1, i32 } poison, i1 true, 0
  %t9 = insertvalue { i1, i32 } %t8, i32 0, 1
  ret { i1, i32 } %t9
propagate.valid0:
  %first.slot10 = alloca i32
  store i32 %t3, ptr %first.slot10
  %t11 = load ptr, ptr %b
  %t12 = call { i1, i32 } @__noria.rt.parse_int(ptr %t11)
  %t13 = extractvalue { i1, i32 } %t12, 0
  %t14 = extractvalue { i1, i32 } %t12, 1
  br i1 %t13, label %propagate.invalid3, label %propagate.valid3
propagate.invalid3:
  %t15 = load i1, ptr %b.owned
  br i1 %t15, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t16 = load ptr, ptr %b
  call void @__noria.rt.drop_str(ptr %t16)
  br label %drop.local.end4
drop.local.end4:
  %t17 = load i1, ptr %a.owned
  br i1 %t17, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t18 = load ptr, ptr %a
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end5
drop.local.end5:
  %t19 = insertvalue { i1, i32 } poison, i1 true, 0
  %t20 = insertvalue { i1, i32 } %t19, i32 0, 1
  ret { i1, i32 } %t20
propagate.valid3:
  %second.slot21 = alloca i32
  store i32 %t14, ptr %second.slot21
  %t22 = load i32, ptr %first.slot10
  %t23 = load i32, ptr %second.slot21
  %t24 = add i32 %t22, %t23
  %t25 = load i1, ptr %b.owned
  br i1 %t25, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t26 = load ptr, ptr %b
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end6
drop.local.end6:
  %t27 = load i1, ptr %a.owned
  br i1 %t27, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t28 = load ptr, ptr %a
  call void @__noria.rt.drop_str(ptr %t28)
  br label %drop.local.end7
drop.local.end7:
  %t29 = insertvalue { i1, i32 } poison, i1 false, 0
  %t30 = insertvalue { i1, i32 } %t29, i32 %t24, 1
  ret { i1, i32 } %t30
}

define i32 @noria_parse_int(ptr %text.param) {
entry:
  %text.owned = alloca i1
  %text = alloca ptr
  store ptr %text.param, ptr %text
  store i1 false, ptr %text.owned
  %t0 = load ptr, ptr %text
  %t1 = call i64 @strlen(ptr %t0)
  %t2 = trunc i64 %t1 to i32
  %t3 = load i1, ptr %text.owned
  br i1 %t3, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t4 = load ptr, ptr %text
  call void @__noria.rt.drop_str(ptr %t4)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t2
}

define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @show(ptr %t0)
  %t1 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @show(ptr %t1)
  %t2 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @show(ptr %t2)
  %t3 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @show(ptr %t3)
  %t4 = getelementptr inbounds { i32, [11 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @show(ptr %t4)
  %t5 = getelementptr inbounds { i32, [12 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @show(ptr %t5)
  %t6 = getelementptr inbounds { i32, [11 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @show(ptr %t6)
  %t7 = getelementptr inbounds { i32, [12 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @show(ptr %t7)
  %t8 = getelementptr inbounds { i32, [24 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @show(ptr %t8)
  %t9 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @show(ptr %t9)
  %t10 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @show(ptr %t10)
  %t11 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @show(ptr %t11)
  %t12 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @show(ptr %t12)
  %t13 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @show(ptr %t13)
  %t14 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @show(ptr %t14)
  %t15 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @show(ptr %t15)
  %t16 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @show(ptr %t16)
  %t17 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.18, i32 0, i32 1
  %t18 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.19, i32 0, i32 1
  %t19 = call i64 @strlen(ptr %t17)
  %t20 = call i64 @strlen(ptr %t18)
  %t21 = add i64 %t19, %t20
  %t22 = add i64 %t21, 1
  %t23 = add i64 %t22, 4
  %t24 = call ptr @malloc(i64 %t23)
  %t25 = icmp ne ptr %t24, null
  br i1 %t25, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t26 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
alloc.ok0:
  store i32 1, ptr %t24
  %t27 = getelementptr i8, ptr %t24, i64 4
  call ptr @strcpy(ptr %t27, ptr %t17)
  call ptr @strcat(ptr %t27, ptr %t18)
  call void @show(ptr %t27)
  call void @__noria.rt.drop_str(ptr %t27)
  %t28 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.21, i32 0, i32 1
  %t29 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.22, i32 0, i32 1
  %t30 = call { i1, i32 } @sum(ptr %t28, ptr %t29)
  %t31 = extractvalue { i1, i32 } %t30, 0
  %t32 = extractvalue { i1, i32 } %t30, 1
  %total.slot33 = alloca i32
  store i32 %t32, ptr %total.slot33
  br i1 %t31, label %if.then1, label %if.else1
if.then1:
  store i32 -1, ptr %total.slot33
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t34 = load i32, ptr %total.slot33
  call void @noria_print_int(i32 %t34)
  call i32 @putchar(i32 10)
  %t35 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.23, i32 0, i32 1
  %t36 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.24, i32 0, i32 1
  %t37 = call { i1, i32 } @sum(ptr %t35, ptr %t36)
  %t38 = extractvalue { i1, i32 } %t37, 0
  %t39 = extractvalue { i1, i32 } %t37, 1
  %bad.slot40 = alloca i32
  store i32 %t39, ptr %bad.slot40
  br i1 %t38, label %if.then2, label %if.else2
if.then2:
  store i32 -1, ptr %bad.slot40
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t41 = load i32, ptr %bad.slot40
  call void @noria_print_int(i32 %t41)
  call i32 @putchar(i32 10)
  %t42 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.25, i32 0, i32 1
  %t43 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.26, i32 0, i32 1
  %t44 = call i64 @strlen(ptr %t42)
  %t45 = call i64 @strlen(ptr %t43)
  %t46 = add i64 %t44, %t45
  %t47 = add i64 %t46, 1
  %t48 = add i64 %t47, 4
  %t49 = call ptr @malloc(i64 %t48)
  %t50 = icmp ne ptr %t49, null
  br i1 %t50, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t51 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t51)
  unreachable
alloc.ok4:
  store i32 1, ptr %t49
  %t52 = getelementptr i8, ptr %t49, i64 4
  call ptr @strcpy(ptr %t52, ptr %t42)
  call ptr @strcat(ptr %t52, ptr %t43)
  %t53 = call { i1, i32 } @__noria.rt.parse_int(ptr %t52)
  call void @__noria.rt.drop_str(ptr %t52)
  %t54 = extractvalue { i1, i32 } %t53, 0
  %t55 = extractvalue { i1, i32 } %t53, 1
  br i1 %t54, label %if.then3, label %if.else3
if.then3:
  %t56 = getelementptr inbounds { i32, [17 x i8] }, ptr @.str.28, i32 0, i32 1
  %t57 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t57, ptr %t56)
  call i32 @putchar(i32 10)
  br label %if.end3
if.else3:
  br label %if.end3
if.end3:
  %t58 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.29, i32 0, i32 1
  %t59 = call i32 @noria_parse_int(ptr %t58)
  call void @noria_print_int(i32 %t59)
  call i32 @putchar(i32 10)
  ret i32 0
}

