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

%point = type { i32 }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @forward(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = call i32 @increment(i32 %t0)
  ret i32 %t1
}

define i32 @increment(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = add i32 %t0, 1
  ret i32 %t1
}

define i1 @even(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = icmp eq i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i1 true
if.else0:
  br label %if.end0
if.end0:
  %t2 = load i32, ptr %value
  %t3 = sub i32 %t2, 1
  %t4 = call i1 @odd(i32 %t3)
  ret i1 %t4
}

define i1 @odd(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = icmp eq i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i1 false
if.else0:
  br label %if.end0
if.end0:
  %t2 = load i32, ptr %value
  %t3 = sub i32 %t2, 1
  %t4 = call i1 @even(i32 %t3)
  ret i1 %t4
}

define %point @point(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = alloca %point
  %t1 = load i32, ptr %value
  %t2 = getelementptr inbounds %point, ptr %t0, i32 0, i32 0
  store i32 %t1, ptr %t2
  %t3 = load %point, ptr %t0
  ret %point %t3
}

define ptr @values() {
entry:
  %t0 = call ptr @malloc(i64 20)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 3, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 2, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 3, ptr %t9
  ret ptr %t0
}

define void @announce() {
entry:
  call i32 @putchar(i32 10)
  ret void
}

define i32 @main() {
entry:
  call void @announce()
  %t0 = call %point @point(i32 4)
  %p.slot1 = alloca %point
  store %point %t0, ptr %p.slot1
  %t2 = call ptr @values()
  %numbers.slot3 = alloca ptr
  %numbers.owned3 = alloca i1
  store ptr %t2, ptr %numbers.slot3
  store i1 true, ptr %numbers.owned3
  %t4 = call i1 @even(i32 6)
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = load %point, ptr %p.slot1
  %t6 = alloca %point
  store %point %t5, ptr %t6
  %t7 = getelementptr inbounds %point, ptr %t6, i32 0, i32 0
  %t8 = load i32, ptr %t7
  %t9 = call i32 @identity$s.i32(i32 %t8)
  %t10 = call i32 @forward(i32 %t9)
  %t11 = load ptr, ptr %numbers.slot3
  %t12 = load i64, ptr %t11
  %t13 = trunc i64 %t12 to i32
  %t14 = add i32 %t10, %t13
  %t15 = load i1, ptr %numbers.owned3
  br i1 %t15, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t16 = load ptr, ptr %numbers.slot3
  %t17 = load i64, ptr %t16
  call void @free(ptr %t16)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t14
if.else0:
  br label %if.end0
if.end0:
  %t18 = load i1, ptr %numbers.owned3
  br i1 %t18, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t19 = load ptr, ptr %numbers.slot3
  %t20 = load i64, ptr %t19
  call void @free(ptr %t19)
  br label %drop.local.end2
drop.local.end2:
  ret i32 0
}

define i32 @identity$s.i32(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  ret i32 %t0
}

