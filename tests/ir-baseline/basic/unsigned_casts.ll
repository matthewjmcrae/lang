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

@.str.0 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.1 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"invalid i32 to ui64 cast\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.3 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"invalid ui64 to ui8 cast\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.5 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.6 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"invalid f64 to ui32 cast\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.8 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"%llu\00" }
@.str.9 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"nonzero\00" }
define i32 @main() {
entry:
  %small.slot0 = alloca i8
  store i8 200, ptr %small.slot0
  %t1 = load i8, ptr %small.slot0
  %t2 = zext i8 %t1 to i32
  call void @noria_print_int(i32 %t2)
  call i32 @putchar(i32 10)
  %big.slot3 = alloca i32
  store i32 4000000000, ptr %big.slot3
  %t4 = load i32, ptr %big.slot3
  %t5 = zext i32 %t4 to i64
  %t6 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.0, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t6, i64 %t5)
  call i32 @putchar(i32 10)
  %positive.slot7 = alloca i32
  store i32 70000, ptr %positive.slot7
  %t8 = load i32, ptr %positive.slot7
  %t9 = icmp sge i32 %t8, 0
  br i1 %t9, label %cast.ok0, label %cast.fail0
cast.fail0:
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
cast.ok0:
  %t11 = sext i32 %t8 to i64
  %t12 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.2, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t12, i64 %t11)
  call i32 @putchar(i32 10)
  %fits.slot13 = alloca i64
  store i64 255, ptr %fits.slot13
  %t14 = load i64, ptr %fits.slot13
  %t15 = icmp ule i64 %t14, 255
  br i1 %t15, label %cast.ok1, label %cast.fail1
cast.fail1:
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
cast.ok1:
  %t17 = trunc i64 %t14 to i8
  %t18 = zext i8 %t17 to i64
  %t19 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.4, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t19, i64 %t18)
  call i32 @putchar(i32 10)
  %t20 = zext i32 4000000000 to i64
  %t21 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.5, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t21, i64 %t20)
  call i32 @putchar(i32 10)
  %t22 = load i32, ptr %big.slot3
  %t23 = uitofp i32 %t22 to double
  %t24 = getelementptr inbounds [3 x i8], ptr @.fmt.float, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t24, double %t23)
  call i32 @putchar(i32 10)
  %t25 = fcmp ogt double 3999999999.5, -1.0
  %t26 = fcmp olt double 3999999999.5, 4294967296.0
  %t27 = and i1 %t25, %t26
  br i1 %t27, label %cast.ok2, label %cast.fail2
cast.fail2:
  %t28 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t28)
  unreachable
cast.ok2:
  %t29 = fptoui double 3999999999.5 to i32
  %t30 = zext i32 %t29 to i64
  %t31 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.7, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t31, i64 %t30)
  call i32 @putchar(i32 10)
  %t32 = zext i1 true to i16
  %t33 = zext i16 %t32 to i64
  %t34 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.8, i32 0, i32 1
  call i32 (ptr, ...) @printf(ptr %t34, i64 %t33)
  call i32 @putchar(i32 10)
  %t35 = load i32, ptr %big.slot3
  %t36 = icmp ne i32 %t35, 0
  br i1 %t36, label %if.then3, label %if.else3
if.then3:
  %t37 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.9, i32 0, i32 1
  %t38 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t38, ptr %t37)
  br label %if.end3
if.else3:
  br label %if.end3
if.end3:
  call i32 @putchar(i32 10)
  ret i32 0
}

