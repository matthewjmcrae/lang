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

%pixel = type { i8 }
@.str.0 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.1 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.2 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.3 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.4 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.5 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.6 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
define i64 @widest() {
entry:
  ret i64 18446744073709551615
}

define void @show(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = zext i32 %t0 to i64
  %t2 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.0, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t2, i64 %t1)
  call i32 @putchar(i32 10)
  ret void
}

define i32 @main() {
entry:
  %byte.slot0 = alloca i8
  store i8 255, ptr %byte.slot0
  %half.slot1 = alloca i16
  store i16 65535, ptr %half.slot1
  %word.slot2 = alloca i32
  store i32 4294967295, ptr %word.slot2
  %t3 = load i8, ptr %byte.slot0
  %t4 = zext i8 %t3 to i64
  %t5 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.1, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t5, i64 %t4)
  call i32 @putchar(i32 10)
  %t6 = load i16, ptr %half.slot1
  %t7 = zext i16 %t6 to i64
  %t8 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.2, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t8, i64 %t7)
  call i32 @putchar(i32 10)
  %t9 = load i32, ptr %word.slot2
  %t10 = zext i32 %t9 to i64
  %t11 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.3, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t11, i64 %t10)
  call i32 @putchar(i32 10)
  %t12 = call i64 @widest()
  %t13 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.4, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t13, i64 %t12)
  call i32 @putchar(i32 10)
  call void @show(i32 4000000000)
  %unset.slot14 = alloca i64
  store i64 0, ptr %unset.slot14
  %t15 = load i64, ptr %unset.slot14
  %t16 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.5, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t16, i64 %t15)
  call i32 @putchar(i32 10)
  %pixel.slot17 = alloca %pixel
  %t18 = alloca %pixel
  %t19 = getelementptr inbounds %pixel, ptr %t18, i32 0, i32 0
  store i8 0, ptr %t19
  %t20 = load %pixel, ptr %t18
  store %pixel %t20, ptr %pixel.slot17
  %t21 = load %pixel, ptr %pixel.slot17
  %t22 = alloca %pixel
  store %pixel %t21, ptr %t22
  %t23 = getelementptr inbounds %pixel, ptr %t22, i32 0, i32 0
  %t24 = load i8, ptr %t23
  %t25 = zext i8 %t24 to i64
  %t26 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.6, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t26, i64 %t25)
  call i32 @putchar(i32 10)
  ret i32 0
}

