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

%box$s.i32 = type { i32 }
%box$st.box$s.i32 = type { %box$s.i32 }
%box$st.box$st.box$s.i32 = type { %box$st.box$s.i32 }
@.str.0 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..31)\0A\00" }
define i32 @unwrap(%box$st.box$s.i32 %b.param) {
entry:
  %b = alloca %box$st.box$s.i32
  store %box$st.box$s.i32 %b.param, ptr %b
  %t0 = load %box$st.box$s.i32, ptr %b
  %t1 = alloca %box$st.box$s.i32
  store %box$st.box$s.i32 %t0, ptr %t1
  %t2 = getelementptr inbounds %box$st.box$s.i32, ptr %t1, i32 0, i32 0
  %t3 = load %box$s.i32, ptr %t2
  %t4 = alloca %box$s.i32
  store %box$s.i32 %t3, ptr %t4
  %t5 = getelementptr inbounds %box$s.i32, ptr %t4, i32 0, i32 0
  %t6 = load i32, ptr %t5
  ret i32 %t6
}

define i1 @less_than_half(i32 %x.param, i32 %y.param) {
entry:
  %x = alloca i32
  store i32 %x.param, ptr %x
  %y = alloca i32
  store i32 %y.param, ptr %y
  %t0 = load i32, ptr %x
  %t1 = load i32, ptr %y
  %t3 = icmp ult i32 1, 32
  br i1 %t3, label %integer.shift.ok0, label %integer.shift.fail0
integer.shift.fail0:
  %t4 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
integer.shift.ok0:
  %t2 = ashr i32 %t1, 1
  %t5 = icmp slt i32 %t0, %t2
  ret i1 %t5
}

define i32 @main() {
entry:
  %t0 = alloca %box$st.box$s.i32
  %t1 = alloca %box$s.i32
  %t2 = getelementptr inbounds %box$s.i32, ptr %t1, i32 0, i32 0
  store i32 2, ptr %t2
  %t3 = load %box$s.i32, ptr %t1
  %t4 = getelementptr inbounds %box$st.box$s.i32, ptr %t0, i32 0, i32 0
  store %box$s.i32 %t3, ptr %t4
  %t5 = load %box$st.box$s.i32, ptr %t0
  %two.slot6 = alloca %box$st.box$s.i32
  store %box$st.box$s.i32 %t5, ptr %two.slot6
  %t7 = alloca %box$st.box$st.box$s.i32
  %t8 = alloca %box$st.box$s.i32
  %t9 = alloca %box$s.i32
  %t10 = getelementptr inbounds %box$s.i32, ptr %t9, i32 0, i32 0
  store i32 3, ptr %t10
  %t11 = load %box$s.i32, ptr %t9
  %t12 = getelementptr inbounds %box$st.box$s.i32, ptr %t8, i32 0, i32 0
  store %box$s.i32 %t11, ptr %t12
  %t13 = load %box$st.box$s.i32, ptr %t8
  %t14 = getelementptr inbounds %box$st.box$st.box$s.i32, ptr %t7, i32 0, i32 0
  store %box$st.box$s.i32 %t13, ptr %t14
  %t15 = load %box$st.box$st.box$s.i32, ptr %t7
  %three.slot16 = alloca %box$st.box$st.box$s.i32
  store %box$st.box$st.box$s.i32 %t15, ptr %three.slot16
  %t17 = alloca %box$s.i32
  %t18 = getelementptr inbounds %box$s.i32, ptr %t17, i32 0, i32 0
  store i32 5, ptr %t18
  %t19 = load %box$s.i32, ptr %t17
  %five.slot20 = alloca %box$s.i32
  store %box$s.i32 %t19, ptr %five.slot20
  %t21 = call i1 @less_than_half(i32 1, i32 8)
  br i1 %t21, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t22 = call i1 @less_than_half(i32 5, i32 8)
  %t23 = xor i1 %t22, true
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t24 = phi i1 [ false, %and.short1 ], [ %t23, %and.rhs.join1 ]
  br i1 %t24, label %if.then0, label %if.else0
if.then0:
  %t25 = load %box$st.box$s.i32, ptr %two.slot6
  %t26 = call i32 @unwrap(%box$st.box$s.i32 %t25)
  %t27 = load %box$st.box$st.box$s.i32, ptr %three.slot16
  %t28 = alloca %box$st.box$st.box$s.i32
  store %box$st.box$st.box$s.i32 %t27, ptr %t28
  %t29 = getelementptr inbounds %box$st.box$st.box$s.i32, ptr %t28, i32 0, i32 0
  %t30 = load %box$st.box$s.i32, ptr %t29
  %t31 = alloca %box$st.box$s.i32
  store %box$st.box$s.i32 %t30, ptr %t31
  %t32 = getelementptr inbounds %box$st.box$s.i32, ptr %t31, i32 0, i32 0
  %t33 = load %box$s.i32, ptr %t32
  %t34 = alloca %box$s.i32
  store %box$s.i32 %t33, ptr %t34
  %t35 = getelementptr inbounds %box$s.i32, ptr %t34, i32 0, i32 0
  %t36 = load i32, ptr %t35
  %t37 = add i32 %t26, %t36
  %t38 = load %box$s.i32, ptr %five.slot20
  %t39 = alloca %box$s.i32
  store %box$s.i32 %t38, ptr %t39
  %t40 = getelementptr inbounds %box$s.i32, ptr %t39, i32 0, i32 0
  %t41 = load i32, ptr %t40
  %t42 = add i32 %t37, %t41
  ret i32 %t42
if.else0:
  br label %if.end0
if.end0:
  ret i32 0
}

