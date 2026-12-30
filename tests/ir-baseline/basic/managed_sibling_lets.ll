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

%dictionary$s.str$s.str$tag.flat_map = type { ptr }
%sequence$s.str$tag.arr = type { ptr }
%set$s.str$tag.flat_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"p\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"q\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"o\00" }
@.str.4 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"p\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"q\00" }
@.str.7 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"r\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"s\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"a\00" }
@.str.12 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"b\00" }
@.str.13 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"c\00" }
@.str.15 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"d\00" }
@.str.16 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"e\00" }
@.str.18 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"f\00" }
@.str.19 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"g\00" }
@.str.21 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"h\00" }
@.str.22 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"i\00" }
@.str.24 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"j\00" }
@.str.25 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"k\00" }
@.str.29 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"l\00" }
@.str.30 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"m\00" }
@.str.32 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"n\00" }
@.str.33 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"m\00" }
@.str.35 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"n\00" }
@.str.36 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"p\00" }
@.str.38 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"q\00" }
@.str.39 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.41 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.42 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.43 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"s\00" }
@.str.44 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"q\00" }
@.str.45 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.46 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.47 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"r\00" }
@.str.48 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"s\00" }
@.str.49 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.50 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.51 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.52 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"k\00" }
@.str.53 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.54 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.55 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"v\00" }
@.str.56 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"v\00" }
@.str.57 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.58 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"k\00" }
@.str.59 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.60 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.61 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.62 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.63 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.64 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"y\00" }
@.str.65 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"y\00" }
@.str.66 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.67 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.68 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.69 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"z\00" }
@.str.70 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.71 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.72 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"z\00" }
@.str.73 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.74 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"w\00" }
@.str.75 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.76 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.77 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"w\00" }
@.str.78 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.79 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.80 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.81 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.82 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.83 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.84 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.85 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.86 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.87 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.88 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.89 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.90 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.91 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.92 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.93 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.94 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.95 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.96 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.97 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.98 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.99 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.100 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.101 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.102 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.103 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.104 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
define i32 @length(ptr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca ptr
  store ptr %s.param, ptr %s
  store i1 false, ptr %s.owned
  br i1 true, label %if.then0, label %if.else0
if.then0:
  %t0 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.0, i32 0, i32 1
  %t1 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t2 = call i64 @strlen(ptr %t0)
  %t3 = call i64 @strlen(ptr %t1)
  %t4 = add i64 %t2, %t3
  %t5 = add i64 %t4, 1
  %t6 = add i64 %t5, 4
  %t7 = call ptr @malloc(i64 %t6)
  %t8 = icmp ne ptr %t7, null
  br i1 %t8, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t9 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t9)
  unreachable
alloc.ok1:
  store i32 1, ptr %t7
  %t10 = getelementptr i8, ptr %t7, i64 4
  call ptr @strcpy(ptr %t10, ptr %t0)
  call ptr @strcat(ptr %t10, ptr %t1)
  %s.slot11 = alloca ptr
  %s.owned11 = alloca i1
  store ptr %t10, ptr %s.slot11
  store i1 true, ptr %s.owned11
  %t12 = load ptr, ptr %s.slot11
  %t13 = call i64 @strlen(ptr %t12)
  %t14 = trunc i64 %t13 to i32
  %t15 = load i1, ptr %s.owned11
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load ptr, ptr %s.slot11
  call void @__noria.rt.drop_str(ptr %t16)
  br label %drop.local.end2
drop.local.end2:
  %t17 = load i1, ptr %s.owned
  br i1 %t17, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t18 = load ptr, ptr %s
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t14
if.else0:
  br label %if.end0
if.end0:
  %t19 = load ptr, ptr %s
  %t20 = call i64 @strlen(ptr %t19)
  %t21 = trunc i64 %t20 to i32
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t23 = load ptr, ptr %s
  call void @__noria.rt.drop_str(ptr %t23)
  br label %drop.local.end4
drop.local.end4:
  ret i32 %t21
}

define i32 @nested_length() {
entry:
  %t0 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.3, i32 0, i32 1
  %t1 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.4, i32 0, i32 1
  %t2 = call i64 @strlen(ptr %t0)
  %t3 = call i64 @strlen(ptr %t1)
  %t4 = add i64 %t2, %t3
  %t5 = add i64 %t4, 1
  %t6 = add i64 %t5, 4
  %t7 = call ptr @malloc(i64 %t6)
  %t8 = icmp ne ptr %t7, null
  br i1 %t8, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t9 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t9)
  unreachable
alloc.ok0:
  store i32 1, ptr %t7
  %t10 = getelementptr i8, ptr %t7, i64 4
  call ptr @strcpy(ptr %t10, ptr %t0)
  call ptr @strcat(ptr %t10, ptr %t1)
  %s.slot11 = alloca ptr
  %s.owned11 = alloca i1
  store ptr %t10, ptr %s.slot11
  store i1 true, ptr %s.owned11
  br i1 true, label %if.then1, label %if.else1
if.then1:
  %t12 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.6, i32 0, i32 1
  %t13 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.7, i32 0, i32 1
  %t14 = call i64 @strlen(ptr %t12)
  %t15 = call i64 @strlen(ptr %t13)
  %t16 = add i64 %t14, %t15
  %t17 = add i64 %t16, 1
  %t18 = add i64 %t17, 4
  %t19 = call ptr @malloc(i64 %t18)
  %t20 = icmp ne ptr %t19, null
  br i1 %t20, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t21 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
alloc.ok2:
  store i32 1, ptr %t19
  %t22 = getelementptr i8, ptr %t19, i64 4
  call ptr @strcpy(ptr %t22, ptr %t12)
  call ptr @strcat(ptr %t22, ptr %t13)
  %t23 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.9, i32 0, i32 1
  %t24 = call i64 @strlen(ptr %t22)
  %t25 = call i64 @strlen(ptr %t23)
  %t26 = add i64 %t24, %t25
  %t27 = add i64 %t26, 1
  %t28 = add i64 %t27, 4
  %t29 = call ptr @malloc(i64 %t28)
  %t30 = icmp ne ptr %t29, null
  br i1 %t30, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t31 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t31)
  unreachable
alloc.ok3:
  store i32 1, ptr %t29
  %t32 = getelementptr i8, ptr %t29, i64 4
  call ptr @strcpy(ptr %t32, ptr %t22)
  call ptr @strcat(ptr %t32, ptr %t23)
  call void @__noria.rt.drop_str(ptr %t22)
  %s.slot33 = alloca ptr
  %s.owned33 = alloca i1
  store ptr %t32, ptr %s.slot33
  store i1 true, ptr %s.owned33
  %t34 = load ptr, ptr %s.slot33
  %t35 = call i64 @strlen(ptr %t34)
  %t36 = trunc i64 %t35 to i32
  %t37 = load i1, ptr %s.owned33
  br i1 %t37, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t38 = load ptr, ptr %s.slot33
  call void @__noria.rt.drop_str(ptr %t38)
  br label %drop.local.end4
drop.local.end4:
  %t39 = load i1, ptr %s.owned11
  br i1 %t39, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t40 = load ptr, ptr %s.slot11
  call void @__noria.rt.drop_str(ptr %t40)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t36
if.else1:
  br label %if.end1
if.end1:
  %t41 = load ptr, ptr %s.slot11
  %t42 = call i64 @strlen(ptr %t41)
  %t43 = trunc i64 %t42 to i32
  %t44 = load i1, ptr %s.owned11
  br i1 %t44, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t45 = load ptr, ptr %s.slot11
  call void @__noria.rt.drop_str(ptr %t45)
  br label %drop.local.end6
drop.local.end6:
  ret i32 %t43
}

define i32 @main() {
entry:
  %total.slot0 = alloca i32
  store i32 0, ptr %total.slot0
  br i1 true, label %if.then0, label %if.else0
if.then0:
  %t1 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.11, i32 0, i32 1
  %t2 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.12, i32 0, i32 1
  %t3 = call i64 @strlen(ptr %t1)
  %t4 = call i64 @strlen(ptr %t2)
  %t5 = add i64 %t3, %t4
  %t6 = add i64 %t5, 1
  %t7 = add i64 %t6, 4
  %t8 = call ptr @malloc(i64 %t7)
  %t9 = icmp ne ptr %t8, null
  br i1 %t9, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t10 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
alloc.ok1:
  store i32 1, ptr %t8
  %t11 = getelementptr i8, ptr %t8, i64 4
  call ptr @strcpy(ptr %t11, ptr %t1)
  call ptr @strcat(ptr %t11, ptr %t2)
  %s.slot12 = alloca ptr
  %s.owned12 = alloca i1
  store ptr %t11, ptr %s.slot12
  store i1 true, ptr %s.owned12
  %t13 = load i32, ptr %total.slot0
  %t14 = load ptr, ptr %s.slot12
  %t15 = call i64 @strlen(ptr %t14)
  %t16 = trunc i64 %t15 to i32
  %t17 = add i32 %t13, %t16
  store i32 %t17, ptr %total.slot0
  %t18 = load i1, ptr %s.owned12
  br i1 %t18, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t19 = load ptr, ptr %s.slot12
  call void @__noria.rt.drop_str(ptr %t19)
  br label %drop.local.end2
drop.local.end2:
  br label %if.end0
if.else0:
  %t20 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.14, i32 0, i32 1
  %t21 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.15, i32 0, i32 1
  %t22 = call i64 @strlen(ptr %t20)
  %t23 = call i64 @strlen(ptr %t21)
  %t24 = add i64 %t22, %t23
  %t25 = add i64 %t24, 1
  %t26 = add i64 %t25, 4
  %t27 = call ptr @malloc(i64 %t26)
  %t28 = icmp ne ptr %t27, null
  br i1 %t28, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t29 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  unreachable
alloc.ok3:
  store i32 1, ptr %t27
  %t30 = getelementptr i8, ptr %t27, i64 4
  call ptr @strcpy(ptr %t30, ptr %t20)
  call ptr @strcat(ptr %t30, ptr %t21)
  %s.slot31 = alloca ptr
  %s.owned31 = alloca i1
  store ptr %t30, ptr %s.slot31
  store i1 true, ptr %s.owned31
  %t32 = load i32, ptr %total.slot0
  %t33 = load ptr, ptr %s.slot31
  %t34 = call i64 @strlen(ptr %t33)
  %t35 = trunc i64 %t34 to i32
  %t36 = add i32 %t32, %t35
  store i32 %t36, ptr %total.slot0
  %t37 = load i1, ptr %s.owned31
  br i1 %t37, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t38 = load ptr, ptr %s.slot31
  call void @__noria.rt.drop_str(ptr %t38)
  br label %drop.local.end4
drop.local.end4:
  br label %if.end0
if.end0:
  br i1 true, label %if.then5, label %if.else5
if.then5:
  %t39 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.17, i32 0, i32 1
  %t40 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.18, i32 0, i32 1
  %t41 = call i64 @strlen(ptr %t39)
  %t42 = call i64 @strlen(ptr %t40)
  %t43 = add i64 %t41, %t42
  %t44 = add i64 %t43, 1
  %t45 = add i64 %t44, 4
  %t46 = call ptr @malloc(i64 %t45)
  %t47 = icmp ne ptr %t46, null
  br i1 %t47, label %alloc.ok6, label %alloc.fail6
alloc.fail6:
  %t48 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t48)
  unreachable
alloc.ok6:
  store i32 1, ptr %t46
  %t49 = getelementptr i8, ptr %t46, i64 4
  call ptr @strcpy(ptr %t49, ptr %t39)
  call ptr @strcat(ptr %t49, ptr %t40)
  %s.slot50 = alloca ptr
  %s.owned50 = alloca i1
  store ptr %t49, ptr %s.slot50
  store i1 true, ptr %s.owned50
  %t51 = load i32, ptr %total.slot0
  %t52 = load ptr, ptr %s.slot50
  %t53 = call i64 @strlen(ptr %t52)
  %t54 = trunc i64 %t53 to i32
  %t55 = add i32 %t51, %t54
  store i32 %t55, ptr %total.slot0
  %t56 = load i1, ptr %s.owned50
  br i1 %t56, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t57 = load ptr, ptr %s.slot50
  call void @__noria.rt.drop_str(ptr %t57)
  br label %drop.local.end7
drop.local.end7:
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  br label %while.cond8
while.cond8:
  br i1 false, label %while.body8, label %while.end8
while.body8:
  %t58 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.20, i32 0, i32 1
  %t59 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.21, i32 0, i32 1
  %t60 = call i64 @strlen(ptr %t58)
  %t61 = call i64 @strlen(ptr %t59)
  %t62 = add i64 %t60, %t61
  %t63 = add i64 %t62, 1
  %t64 = add i64 %t63, 4
  %t65 = call ptr @malloc(i64 %t64)
  %t66 = icmp ne ptr %t65, null
  br i1 %t66, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t67 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t67)
  unreachable
alloc.ok9:
  store i32 1, ptr %t65
  %t68 = getelementptr i8, ptr %t65, i64 4
  call ptr @strcpy(ptr %t68, ptr %t58)
  call ptr @strcat(ptr %t68, ptr %t59)
  %s.slot69 = alloca ptr
  %s.owned69 = alloca i1
  store ptr %t68, ptr %s.slot69
  store i1 true, ptr %s.owned69
  %t70 = load i32, ptr %total.slot0
  %t71 = load ptr, ptr %s.slot69
  %t72 = call i64 @strlen(ptr %t71)
  %t73 = trunc i64 %t72 to i32
  %t74 = add i32 %t70, %t73
  store i32 %t74, ptr %total.slot0
  %t75 = load i1, ptr %s.owned69
  br i1 %t75, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t76 = load ptr, ptr %s.slot69
  call void @__noria.rt.drop_str(ptr %t76)
  br label %drop.local.end10
drop.local.end10:
  br label %while.cond8
while.end8:
  br i1 true, label %if.then11, label %if.else11
if.then11:
  %t77 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.23, i32 0, i32 1
  %t78 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.24, i32 0, i32 1
  %t79 = call i64 @strlen(ptr %t77)
  %t80 = call i64 @strlen(ptr %t78)
  %t81 = add i64 %t79, %t80
  %t82 = add i64 %t81, 1
  %t83 = add i64 %t82, 4
  %t84 = call ptr @malloc(i64 %t83)
  %t85 = icmp ne ptr %t84, null
  br i1 %t85, label %alloc.ok12, label %alloc.fail12
alloc.fail12:
  %t86 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.25, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t86)
  unreachable
alloc.ok12:
  store i32 1, ptr %t84
  %t87 = getelementptr i8, ptr %t84, i64 4
  call ptr @strcpy(ptr %t87, ptr %t77)
  call ptr @strcat(ptr %t87, ptr %t78)
  %s.slot88 = alloca ptr
  %s.owned88 = alloca i1
  store ptr %t87, ptr %s.slot88
  store i1 true, ptr %s.owned88
  %t89 = load i32, ptr %total.slot0
  %t90 = load ptr, ptr %s.slot88
  %t91 = call i64 @strlen(ptr %t90)
  %t92 = trunc i64 %t91 to i32
  %t93 = add i32 %t89, %t92
  store i32 %t93, ptr %total.slot0
  %t94 = load i1, ptr %s.owned88
  br i1 %t94, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t95 = load ptr, ptr %s.slot88
  call void @__noria.rt.drop_str(ptr %t95)
  br label %drop.local.end13
drop.local.end13:
  br label %if.end11
if.else11:
  br label %if.end11
if.end11:
  br i1 true, label %if.then14, label %if.else14
if.then14:
  %t96 = call ptr @malloc(i64 16)
  %t97 = icmp ne ptr %t96, null
  br i1 %t97, label %alloc.ok15, label %alloc.fail15
alloc.fail15:
  %t98 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.26, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t98)
  unreachable
alloc.ok15:
  store i64 2, ptr %t96
  %t99 = getelementptr inbounds i8, ptr %t96, i64 8
  %t100 = mul i32 0, 4
  %t101 = getelementptr i8, ptr %t99, i32 %t100
  store i32 1, ptr %t101
  %t102 = mul i32 1, 4
  %t103 = getelementptr i8, ptr %t99, i32 %t102
  store i32 2, ptr %t103
  %values.slot104 = alloca ptr
  %values.owned104 = alloca i1
  store ptr %t96, ptr %values.slot104
  store i1 true, ptr %values.owned104
  %t105 = load i32, ptr %total.slot0
  %t106 = load ptr, ptr %values.slot104
  %t107 = load i64, ptr %t106
  %t108 = trunc i64 %t107 to i32
  %t109 = add i32 %t105, %t108
  store i32 %t109, ptr %total.slot0
  %t110 = load i1, ptr %values.owned104
  br i1 %t110, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t111 = load ptr, ptr %values.slot104
  %t112 = load i64, ptr %t111
  call void @free(ptr %t111)
  br label %drop.local.end16
drop.local.end16:
  br label %if.end14
if.else14:
  %t113 = call ptr @malloc(i64 20)
  %t114 = icmp ne ptr %t113, null
  br i1 %t114, label %alloc.ok17, label %alloc.fail17
alloc.fail17:
  %t115 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t115)
  unreachable
alloc.ok17:
  store i64 3, ptr %t113
  %t116 = getelementptr inbounds i8, ptr %t113, i64 8
  %t117 = mul i32 0, 4
  %t118 = getelementptr i8, ptr %t116, i32 %t117
  store i32 3, ptr %t118
  %t119 = mul i32 1, 4
  %t120 = getelementptr i8, ptr %t116, i32 %t119
  store i32 4, ptr %t120
  %t121 = mul i32 2, 4
  %t122 = getelementptr i8, ptr %t116, i32 %t121
  store i32 5, ptr %t122
  %values.slot123 = alloca ptr
  %values.owned123 = alloca i1
  store ptr %t113, ptr %values.slot123
  store i1 true, ptr %values.owned123
  %t124 = load i32, ptr %total.slot0
  %t125 = load ptr, ptr %values.slot123
  %t126 = load i64, ptr %t125
  %t127 = trunc i64 %t126 to i32
  %t128 = add i32 %t124, %t127
  store i32 %t128, ptr %total.slot0
  %t129 = load i1, ptr %values.owned123
  br i1 %t129, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t130 = load ptr, ptr %values.slot123
  %t131 = load i64, ptr %t130
  call void @free(ptr %t130)
  br label %drop.local.end18
drop.local.end18:
  br label %if.end14
if.end14:
  br i1 true, label %if.then19, label %if.else19
if.then19:
  %t132 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.28, i32 0, i32 1
  %t133 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.29, i32 0, i32 1
  %t134 = call i64 @strlen(ptr %t132)
  %t135 = call i64 @strlen(ptr %t133)
  %t136 = add i64 %t134, %t135
  %t137 = add i64 %t136, 1
  %t138 = add i64 %t137, 4
  %t139 = call ptr @malloc(i64 %t138)
  %t140 = icmp ne ptr %t139, null
  br i1 %t140, label %alloc.ok20, label %alloc.fail20
alloc.fail20:
  %t141 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.30, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t141)
  unreachable
alloc.ok20:
  store i32 1, ptr %t139
  %t142 = getelementptr i8, ptr %t139, i64 4
  call ptr @strcpy(ptr %t142, ptr %t132)
  call ptr @strcat(ptr %t142, ptr %t133)
  %t143 = call ptr @wrap$s.str(ptr %t142)
  call void @__noria.rt.drop_str(ptr %t142)
  %s.slot144 = alloca ptr
  %s.owned144 = alloca i1
  store ptr %t143, ptr %s.slot144
  store i1 true, ptr %s.owned144
  %t145 = load i32, ptr %total.slot0
  %t146 = load ptr, ptr %s.slot144
  %t147 = call i64 @strlen(ptr %t146)
  %t148 = trunc i64 %t147 to i32
  %t149 = add i32 %t145, %t148
  store i32 %t149, ptr %total.slot0
  %t150 = load i1, ptr %s.owned144
  br i1 %t150, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t151 = load ptr, ptr %s.slot144
  call void @__noria.rt.drop_str(ptr %t151)
  br label %drop.local.end21
drop.local.end21:
  br label %if.end19
if.else19:
  %t152 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.31, i32 0, i32 1
  %t153 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.32, i32 0, i32 1
  %t154 = call i64 @strlen(ptr %t152)
  %t155 = call i64 @strlen(ptr %t153)
  %t156 = add i64 %t154, %t155
  %t157 = add i64 %t156, 1
  %t158 = add i64 %t157, 4
  %t159 = call ptr @malloc(i64 %t158)
  %t160 = icmp ne ptr %t159, null
  br i1 %t160, label %alloc.ok22, label %alloc.fail22
alloc.fail22:
  %t161 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.33, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t161)
  unreachable
alloc.ok22:
  store i32 1, ptr %t159
  %t162 = getelementptr i8, ptr %t159, i64 4
  call ptr @strcpy(ptr %t162, ptr %t152)
  call ptr @strcat(ptr %t162, ptr %t153)
  %t163 = call ptr @wrap$s.str(ptr %t162)
  call void @__noria.rt.drop_str(ptr %t162)
  %s.slot164 = alloca ptr
  %s.owned164 = alloca i1
  store ptr %t163, ptr %s.slot164
  store i1 true, ptr %s.owned164
  %t165 = load i32, ptr %total.slot0
  %t166 = load ptr, ptr %s.slot164
  %t167 = call i64 @strlen(ptr %t166)
  %t168 = trunc i64 %t167 to i32
  %t169 = add i32 %t165, %t168
  store i32 %t169, ptr %total.slot0
  %t170 = load i1, ptr %s.owned164
  br i1 %t170, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t171 = load ptr, ptr %s.slot164
  call void @__noria.rt.drop_str(ptr %t171)
  br label %drop.local.end23
drop.local.end23:
  br label %if.end19
if.end19:
  br i1 true, label %if.then24, label %if.else24
if.then24:
  %t172 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.34, i32 0, i32 1
  %t173 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.35, i32 0, i32 1
  %t174 = call i64 @strlen(ptr %t172)
  %t175 = call i64 @strlen(ptr %t173)
  %t176 = add i64 %t174, %t175
  %t177 = add i64 %t176, 1
  %t178 = add i64 %t177, 4
  %t179 = call ptr @malloc(i64 %t178)
  %t180 = icmp ne ptr %t179, null
  br i1 %t180, label %alloc.ok25, label %alloc.fail25
alloc.fail25:
  %t181 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.36, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t181)
  unreachable
alloc.ok25:
  store i32 1, ptr %t179
  %t182 = getelementptr i8, ptr %t179, i64 4
  call ptr @strcpy(ptr %t182, ptr %t172)
  call ptr @strcat(ptr %t182, ptr %t173)
  %inferred.slot183 = alloca ptr
  %inferred.owned183 = alloca i1
  store ptr %t182, ptr %inferred.slot183
  store i1 true, ptr %inferred.owned183
  %t184 = load i32, ptr %total.slot0
  %t185 = load ptr, ptr %inferred.slot183
  %t186 = call i64 @strlen(ptr %t185)
  %t187 = trunc i64 %t186 to i32
  %t188 = add i32 %t184, %t187
  store i32 %t188, ptr %total.slot0
  %t189 = load i1, ptr %inferred.owned183
  br i1 %t189, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t190 = load ptr, ptr %inferred.slot183
  call void @__noria.rt.drop_str(ptr %t190)
  br label %drop.local.end26
drop.local.end26:
  br label %if.end24
if.else24:
  %t191 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.37, i32 0, i32 1
  %t192 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.38, i32 0, i32 1
  %t193 = call i64 @strlen(ptr %t191)
  %t194 = call i64 @strlen(ptr %t192)
  %t195 = add i64 %t193, %t194
  %t196 = add i64 %t195, 1
  %t197 = add i64 %t196, 4
  %t198 = call ptr @malloc(i64 %t197)
  %t199 = icmp ne ptr %t198, null
  br i1 %t199, label %alloc.ok27, label %alloc.fail27
alloc.fail27:
  %t200 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t200)
  unreachable
alloc.ok27:
  store i32 1, ptr %t198
  %t201 = getelementptr i8, ptr %t198, i64 4
  call ptr @strcpy(ptr %t201, ptr %t191)
  call ptr @strcat(ptr %t201, ptr %t192)
  %inferred.slot202 = alloca ptr
  %inferred.owned202 = alloca i1
  store ptr %t201, ptr %inferred.slot202
  store i1 true, ptr %inferred.owned202
  %t203 = load i32, ptr %total.slot0
  %t204 = load ptr, ptr %inferred.slot202
  %t205 = call i64 @strlen(ptr %t204)
  %t206 = trunc i64 %t205 to i32
  %t207 = add i32 %t203, %t206
  store i32 %t207, ptr %total.slot0
  %t208 = load i1, ptr %inferred.owned202
  br i1 %t208, label %drop.local.body28, label %drop.local.end28
drop.local.body28:
  %t209 = load ptr, ptr %inferred.slot202
  call void @__noria.rt.drop_str(ptr %t209)
  br label %drop.local.end28
drop.local.end28:
  br label %if.end24
if.end24:
  br i1 true, label %if.then29, label %if.else29
if.then29:
  %empty.slot210 = alloca ptr
  %empty.owned210 = alloca i1
  %t211 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.40, i32 0, i32 1
  store ptr %t211, ptr %empty.slot210
  store i1 true, ptr %empty.owned210
  %t212 = load i32, ptr %total.slot0
  %t213 = load ptr, ptr %empty.slot210
  %t214 = call i64 @strlen(ptr %t213)
  %t215 = trunc i64 %t214 to i32
  %t216 = add i32 %t212, %t215
  store i32 %t216, ptr %total.slot0
  %t217 = load i1, ptr %empty.owned210
  br i1 %t217, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t218 = load ptr, ptr %empty.slot210
  call void @__noria.rt.drop_str(ptr %t218)
  br label %drop.local.end30
drop.local.end30:
  br label %if.end29
if.else29:
  %empty.slot219 = alloca ptr
  %empty.owned219 = alloca i1
  %t220 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.41, i32 0, i32 1
  store ptr %t220, ptr %empty.slot219
  store i1 true, ptr %empty.owned219
  %t221 = load i32, ptr %total.slot0
  %t222 = load ptr, ptr %empty.slot219
  %t223 = call i64 @strlen(ptr %t222)
  %t224 = trunc i64 %t223 to i32
  %t225 = add i32 %t221, %t224
  store i32 %t225, ptr %total.slot0
  %t226 = load i1, ptr %empty.owned219
  br i1 %t226, label %drop.local.body31, label %drop.local.end31
drop.local.body31:
  %t227 = load ptr, ptr %empty.slot219
  call void @__noria.rt.drop_str(ptr %t227)
  br label %drop.local.end31
drop.local.end31:
  br label %if.end29
if.end29:
  br i1 true, label %if.then32, label %if.else32
if.then32:
  %t228 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.42, i32 0, i32 1
  %t229 = call %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %t228)
  %state.slot230 = alloca %sequence$s.str$tag.arr
  %state.owned230 = alloca i1
  store %sequence$s.str$tag.arr %t229, ptr %state.slot230
  store i1 true, ptr %state.owned230
  %t231 = load %sequence$s.str$tag.arr, ptr %state.slot230
  %t232 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.43, i32 0, i32 1
  %t233 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.44, i32 0, i32 1
  %t234 = call i64 @strlen(ptr %t232)
  %t235 = call i64 @strlen(ptr %t233)
  %t236 = add i64 %t234, %t235
  %t237 = add i64 %t236, 1
  %t238 = add i64 %t237, 4
  %t239 = call ptr @malloc(i64 %t238)
  %t240 = icmp ne ptr %t239, null
  br i1 %t240, label %alloc.ok33, label %alloc.fail33
alloc.fail33:
  %t241 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.45, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t241)
  unreachable
alloc.ok33:
  store i32 1, ptr %t239
  %t242 = getelementptr i8, ptr %t239, i64 4
  call ptr @strcpy(ptr %t242, ptr %t232)
  call ptr @strcat(ptr %t242, ptr %t233)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t231, ptr %t242)
  call void @__noria.rt.drop_str(ptr %t242)
  %t243 = load i32, ptr %total.slot0
  %t244 = load %sequence$s.str$tag.arr, ptr %state.slot230
  %t245 = call ptr @sequence_get$s.str$tag.arr(%sequence$s.str$tag.arr %t244, i32 0)
  %t246 = call i64 @strlen(ptr %t245)
  %t247 = trunc i64 %t246 to i32
  call void @__noria.rt.drop_str(ptr %t245)
  %t248 = add i32 %t243, %t247
  store i32 %t248, ptr %total.slot0
  %t249 = load i1, ptr %state.owned230
  br i1 %t249, label %drop.local.body34, label %drop.local.end34
drop.local.body34:
  %t250 = load %sequence$s.str$tag.arr, ptr %state.slot230
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t250)
  br label %drop.local.end34
drop.local.end34:
  br label %if.end32
if.else32:
  %t251 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.46, i32 0, i32 1
  %t252 = call %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %t251)
  %state.slot253 = alloca %sequence$s.str$tag.arr
  %state.owned253 = alloca i1
  store %sequence$s.str$tag.arr %t252, ptr %state.slot253
  store i1 true, ptr %state.owned253
  %t254 = load %sequence$s.str$tag.arr, ptr %state.slot253
  %t255 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.47, i32 0, i32 1
  %t256 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.48, i32 0, i32 1
  %t257 = call i64 @strlen(ptr %t255)
  %t258 = call i64 @strlen(ptr %t256)
  %t259 = add i64 %t257, %t258
  %t260 = add i64 %t259, 1
  %t261 = add i64 %t260, 4
  %t262 = call ptr @malloc(i64 %t261)
  %t263 = icmp ne ptr %t262, null
  br i1 %t263, label %alloc.ok35, label %alloc.fail35
alloc.fail35:
  %t264 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.49, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t264)
  unreachable
alloc.ok35:
  store i32 1, ptr %t262
  %t265 = getelementptr i8, ptr %t262, i64 4
  call ptr @strcpy(ptr %t265, ptr %t255)
  call ptr @strcat(ptr %t265, ptr %t256)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t254, ptr %t265)
  call void @__noria.rt.drop_str(ptr %t265)
  %t266 = load i32, ptr %total.slot0
  %t267 = load %sequence$s.str$tag.arr, ptr %state.slot253
  %t268 = call ptr @sequence_get$s.str$tag.arr(%sequence$s.str$tag.arr %t267, i32 0)
  %t269 = call i64 @strlen(ptr %t268)
  %t270 = trunc i64 %t269 to i32
  call void @__noria.rt.drop_str(ptr %t268)
  %t271 = add i32 %t266, %t270
  store i32 %t271, ptr %total.slot0
  %t272 = load i1, ptr %state.owned253
  br i1 %t272, label %drop.local.body36, label %drop.local.end36
drop.local.body36:
  %t273 = load %sequence$s.str$tag.arr, ptr %state.slot253
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t273)
  br label %drop.local.end36
drop.local.end36:
  br label %if.end32
if.end32:
  br i1 true, label %if.then37, label %if.else37
if.then37:
  %t274 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.50, i32 0, i32 1
  %t275 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.51, i32 0, i32 1
  %t276 = call %dictionary$s.str$s.str$tag.flat_map @dictionary_new$s.str$s.str$tag.flat_map(ptr %t274, ptr %t275)
  %state.slot277 = alloca %dictionary$s.str$s.str$tag.flat_map
  %state.owned277 = alloca i1
  store %dictionary$s.str$s.str$tag.flat_map %t276, ptr %state.slot277
  store i1 true, ptr %state.owned277
  %t278 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot277
  %t279 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.52, i32 0, i32 1
  %t280 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.53, i32 0, i32 1
  %t281 = call i64 @strlen(ptr %t279)
  %t282 = call i64 @strlen(ptr %t280)
  %t283 = add i64 %t281, %t282
  %t284 = add i64 %t283, 1
  %t285 = add i64 %t284, 4
  %t286 = call ptr @malloc(i64 %t285)
  %t287 = icmp ne ptr %t286, null
  br i1 %t287, label %alloc.ok38, label %alloc.fail38
alloc.fail38:
  %t288 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.54, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t288)
  unreachable
alloc.ok38:
  store i32 1, ptr %t286
  %t289 = getelementptr i8, ptr %t286, i64 4
  call ptr @strcpy(ptr %t289, ptr %t279)
  call ptr @strcat(ptr %t289, ptr %t280)
  %t290 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.55, i32 0, i32 1
  %t291 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.56, i32 0, i32 1
  %t292 = call i64 @strlen(ptr %t290)
  %t293 = call i64 @strlen(ptr %t291)
  %t294 = add i64 %t292, %t293
  %t295 = add i64 %t294, 1
  %t296 = add i64 %t295, 4
  %t297 = call ptr @malloc(i64 %t296)
  %t298 = icmp ne ptr %t297, null
  br i1 %t298, label %alloc.ok39, label %alloc.fail39
alloc.fail39:
  %t299 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.57, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t299)
  unreachable
alloc.ok39:
  store i32 1, ptr %t297
  %t300 = getelementptr i8, ptr %t297, i64 4
  call ptr @strcpy(ptr %t300, ptr %t290)
  call ptr @strcat(ptr %t300, ptr %t291)
  call void @dictionary_insert$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t278, ptr %t289, ptr %t300)
  call void @__noria.rt.drop_str(ptr %t289)
  call void @__noria.rt.drop_str(ptr %t300)
  %t301 = load i32, ptr %total.slot0
  %t302 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot277
  %t303 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.58, i32 0, i32 1
  %t304 = call ptr @dictionary_get$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t302, ptr %t303)
  %t305 = call i64 @strlen(ptr %t304)
  %t306 = trunc i64 %t305 to i32
  call void @__noria.rt.drop_str(ptr %t304)
  %t307 = add i32 %t301, %t306
  store i32 %t307, ptr %total.slot0
  %t308 = load i1, ptr %state.owned277
  br i1 %t308, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t309 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot277
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t309)
  br label %drop.local.end40
drop.local.end40:
  br label %if.end37
if.else37:
  %t310 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.59, i32 0, i32 1
  %t311 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.60, i32 0, i32 1
  %t312 = call %dictionary$s.str$s.str$tag.flat_map @dictionary_new$s.str$s.str$tag.flat_map(ptr %t310, ptr %t311)
  %state.slot313 = alloca %dictionary$s.str$s.str$tag.flat_map
  %state.owned313 = alloca i1
  store %dictionary$s.str$s.str$tag.flat_map %t312, ptr %state.slot313
  store i1 true, ptr %state.owned313
  %t314 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot313
  %t315 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.61, i32 0, i32 1
  %t316 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.62, i32 0, i32 1
  %t317 = call i64 @strlen(ptr %t315)
  %t318 = call i64 @strlen(ptr %t316)
  %t319 = add i64 %t317, %t318
  %t320 = add i64 %t319, 1
  %t321 = add i64 %t320, 4
  %t322 = call ptr @malloc(i64 %t321)
  %t323 = icmp ne ptr %t322, null
  br i1 %t323, label %alloc.ok41, label %alloc.fail41
alloc.fail41:
  %t324 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.63, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t324)
  unreachable
alloc.ok41:
  store i32 1, ptr %t322
  %t325 = getelementptr i8, ptr %t322, i64 4
  call ptr @strcpy(ptr %t325, ptr %t315)
  call ptr @strcat(ptr %t325, ptr %t316)
  %t326 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.64, i32 0, i32 1
  %t327 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.65, i32 0, i32 1
  %t328 = call i64 @strlen(ptr %t326)
  %t329 = call i64 @strlen(ptr %t327)
  %t330 = add i64 %t328, %t329
  %t331 = add i64 %t330, 1
  %t332 = add i64 %t331, 4
  %t333 = call ptr @malloc(i64 %t332)
  %t334 = icmp ne ptr %t333, null
  br i1 %t334, label %alloc.ok42, label %alloc.fail42
alloc.fail42:
  %t335 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.66, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t335)
  unreachable
alloc.ok42:
  store i32 1, ptr %t333
  %t336 = getelementptr i8, ptr %t333, i64 4
  call ptr @strcpy(ptr %t336, ptr %t326)
  call ptr @strcat(ptr %t336, ptr %t327)
  call void @dictionary_insert$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t314, ptr %t325, ptr %t336)
  call void @__noria.rt.drop_str(ptr %t325)
  call void @__noria.rt.drop_str(ptr %t336)
  %t337 = load i32, ptr %total.slot0
  %t338 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot313
  %t339 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.67, i32 0, i32 1
  %t340 = call ptr @dictionary_get$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t338, ptr %t339)
  %t341 = call i64 @strlen(ptr %t340)
  %t342 = trunc i64 %t341 to i32
  call void @__noria.rt.drop_str(ptr %t340)
  %t343 = add i32 %t337, %t342
  store i32 %t343, ptr %total.slot0
  %t344 = load i1, ptr %state.owned313
  br i1 %t344, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t345 = load %dictionary$s.str$s.str$tag.flat_map, ptr %state.slot313
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t345)
  br label %drop.local.end43
drop.local.end43:
  br label %if.end37
if.end37:
  br i1 true, label %if.then44, label %if.else44
if.then44:
  %t346 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.68, i32 0, i32 1
  %t347 = call %set$s.str$tag.flat_map @set_new$s.str$tag.flat_map(ptr %t346)
  %state.slot348 = alloca %set$s.str$tag.flat_map
  %state.owned348 = alloca i1
  store %set$s.str$tag.flat_map %t347, ptr %state.slot348
  store i1 true, ptr %state.owned348
  %t349 = load %set$s.str$tag.flat_map, ptr %state.slot348
  %t350 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.69, i32 0, i32 1
  %t351 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.70, i32 0, i32 1
  %t352 = call i64 @strlen(ptr %t350)
  %t353 = call i64 @strlen(ptr %t351)
  %t354 = add i64 %t352, %t353
  %t355 = add i64 %t354, 1
  %t356 = add i64 %t355, 4
  %t357 = call ptr @malloc(i64 %t356)
  %t358 = icmp ne ptr %t357, null
  br i1 %t358, label %alloc.ok45, label %alloc.fail45
alloc.fail45:
  %t359 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.71, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t359)
  unreachable
alloc.ok45:
  store i32 1, ptr %t357
  %t360 = getelementptr i8, ptr %t357, i64 4
  call ptr @strcpy(ptr %t360, ptr %t350)
  call ptr @strcat(ptr %t360, ptr %t351)
  call void @set_insert$s.str$tag.flat_map(%set$s.str$tag.flat_map %t349, ptr %t360)
  call void @__noria.rt.drop_str(ptr %t360)
  %t361 = load %set$s.str$tag.flat_map, ptr %state.slot348
  %t362 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.72, i32 0, i32 1
  %t363 = call i1 @set_contains$s.str$tag.flat_map(%set$s.str$tag.flat_map %t361, ptr %t362)
  br i1 %t363, label %if.then46, label %if.else46
if.then46:
  %t364 = load i32, ptr %total.slot0
  %t365 = add i32 %t364, 1
  store i32 %t365, ptr %total.slot0
  br label %if.end46
if.else46:
  br label %if.end46
if.end46:
  %t366 = load i1, ptr %state.owned348
  br i1 %t366, label %drop.local.body47, label %drop.local.end47
drop.local.body47:
  %t367 = load %set$s.str$tag.flat_map, ptr %state.slot348
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t367)
  br label %drop.local.end47
drop.local.end47:
  br label %if.end44
if.else44:
  %t368 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.73, i32 0, i32 1
  %t369 = call %set$s.str$tag.flat_map @set_new$s.str$tag.flat_map(ptr %t368)
  %state.slot370 = alloca %set$s.str$tag.flat_map
  %state.owned370 = alloca i1
  store %set$s.str$tag.flat_map %t369, ptr %state.slot370
  store i1 true, ptr %state.owned370
  %t371 = load %set$s.str$tag.flat_map, ptr %state.slot370
  %t372 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.74, i32 0, i32 1
  %t373 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.75, i32 0, i32 1
  %t374 = call i64 @strlen(ptr %t372)
  %t375 = call i64 @strlen(ptr %t373)
  %t376 = add i64 %t374, %t375
  %t377 = add i64 %t376, 1
  %t378 = add i64 %t377, 4
  %t379 = call ptr @malloc(i64 %t378)
  %t380 = icmp ne ptr %t379, null
  br i1 %t380, label %alloc.ok48, label %alloc.fail48
alloc.fail48:
  %t381 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.76, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t381)
  unreachable
alloc.ok48:
  store i32 1, ptr %t379
  %t382 = getelementptr i8, ptr %t379, i64 4
  call ptr @strcpy(ptr %t382, ptr %t372)
  call ptr @strcat(ptr %t382, ptr %t373)
  call void @set_insert$s.str$tag.flat_map(%set$s.str$tag.flat_map %t371, ptr %t382)
  call void @__noria.rt.drop_str(ptr %t382)
  %t383 = load %set$s.str$tag.flat_map, ptr %state.slot370
  %t384 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.77, i32 0, i32 1
  %t385 = call i1 @set_contains$s.str$tag.flat_map(%set$s.str$tag.flat_map %t383, ptr %t384)
  br i1 %t385, label %if.then49, label %if.else49
if.then49:
  %t386 = load i32, ptr %total.slot0
  %t387 = add i32 %t386, 1
  store i32 %t387, ptr %total.slot0
  br label %if.end49
if.else49:
  br label %if.end49
if.end49:
  %t388 = load i1, ptr %state.owned370
  br i1 %t388, label %drop.local.body50, label %drop.local.end50
drop.local.body50:
  %t389 = load %set$s.str$tag.flat_map, ptr %state.slot370
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t389)
  br label %drop.local.end50
drop.local.end50:
  br label %if.end44
if.end44:
  %t390 = load i32, ptr %total.slot0
  %t391 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.78, i32 0, i32 1
  %t392 = call i32 @length(ptr %t391)
  %t393 = add i32 %t390, %t392
  store i32 %t393, ptr %total.slot0
  %t394 = load i32, ptr %total.slot0
  %t395 = call i32 @nested_length()
  %t396 = add i32 %t394, %t395
  store i32 %t396, ptr %total.slot0
  %t397 = load i32, ptr %total.slot0
  %t398 = sub i32 %t397, 22
  ret i32 %t398
}

define ptr @bst_min_node(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 0)
  %left.slot2 = alloca ptr
  store ptr %t1, ptr %left.slot2
  %t3 = load ptr, ptr %left.slot2
  %t4 = call ptr @null_ptr()
  %t5 = call i1 @ptr_eq(ptr %t3, ptr %t4)
  br i1 %t5, label %if.then0, label %if.else0
if.then0:
  %t6 = load ptr, ptr %node
  ret ptr %t6
if.else0:
  br label %if.end0
if.end0:
  %t7 = load ptr, ptr %left.slot2
  %t8 = call ptr @bst_min_node(ptr %t7)
  ret ptr %t8
}

define i32 @key_offset() {
entry:
  ret i32 16
}

define i32 @node_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define i32 @align_up(i32 %value.param, i32 %alignment.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %alignment = alloca i32
  store i32 %alignment.param, ptr %alignment
  %t0 = load i32, ptr %value
  %t1 = load i32, ptr %alignment
  %t2 = add i32 %t0, %t1
  %t3 = sub i32 %t2, 1
  %t4 = load i32, ptr %alignment
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.79, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.80, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = sdiv i32 %t3, %t4
  %t13 = load i32, ptr %alignment
  %t14 = mul i32 %t5, %t13
  ret i32 %t14
}

define ptr @alloc_bytes(i32 %size.param) {
entry:
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load i32, ptr %size
  %t1 = sext i32 %t0 to i64
  %t2 = call ptr @malloc(i64 %t1)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.81, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  ret ptr %t2
}

define ptr @byte_offset(ptr %p.param, i32 %bytes.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %bytes = alloca i32
  store i32 %bytes.param, ptr %bytes
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %bytes
  %t2 = getelementptr i8, ptr %t0, i32 %t1
  ret ptr %t2
}

define i32 @field_alignment(i32 %size.param) {
entry:
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load i32, ptr %size
  %t1 = icmp slt i32 %t0, 8
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i32 8
if.else0:
  br label %if.end0
if.end0:
  %t2 = load i32, ptr %size
  ret i32 %t2
}

define ptr @load_ptr_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load ptr, ptr %t3
  ret ptr %t4
}

define ptr @null_ptr() {
entry:
  %t0 = inttoptr i64 0 to ptr
  ret ptr %t0
}

define i1 @ptr_eq(ptr %a.param, ptr %b.param) {
entry:
  %a = alloca ptr
  store ptr %a.param, ptr %a
  %b = alloca ptr
  store ptr %b.param, ptr %b
  %t0 = load ptr, ptr %a
  %t1 = load ptr, ptr %b
  %t2 = icmp eq ptr %t0, %t1
  ret i1 %t2
}

define i32 @release_bytes(ptr %p.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %t0 = load ptr, ptr %p
  call void @free(ptr %t0)
  ret i32 0
}

define i32 @store_ptr_at(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca ptr
  store ptr %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = mul i32 %t1, 8
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store ptr %t2, ptr %t4
  ret i32 0
}

define ptr @chain_alloc_buckets(i32 %bucket_count.param) {
entry:
  %bucket_count = alloca i32
  store i32 %bucket_count.param, ptr %bucket_count
  %t0 = load i32, ptr %bucket_count
  %t1 = mul i32 %t0, 8
  %t2 = call ptr @alloc_bytes(i32 %t1)
  %buckets.slot3 = alloca ptr
  store ptr %t2, ptr %buckets.slot3
  %bucket.slot4 = alloca i32
  store i32 0, ptr %bucket.slot4
  %ignored.slot5 = alloca i32
  store i32 0, ptr %ignored.slot5
  br label %while.cond0
while.cond0:
  %t6 = load i32, ptr %bucket.slot4
  %t7 = load i32, ptr %bucket_count
  %t8 = icmp slt i32 %t6, %t7
  br i1 %t8, label %while.body0, label %while.end0
while.body0:
  %t9 = load ptr, ptr %buckets.slot3
  %t10 = load i32, ptr %bucket.slot4
  %t11 = call ptr @null_ptr()
  %t12 = call i32 @store_ptr_at(ptr %t9, i32 %t10, ptr %t11)
  store i32 %t12, ptr %ignored.slot5
  %t13 = load i32, ptr %bucket.slot4
  %t14 = add i32 %t13, 1
  store i32 %t14, ptr %bucket.slot4
  br label %while.cond0
while.end0:
  %t15 = load ptr, ptr %buckets.slot3
  ret ptr %t15
}

define ptr @chain_bucket_head(ptr %header.param, i32 %hash.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %t0 = load ptr, ptr %header
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 2)
  %t2 = load i32, ptr %hash
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.82, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.83, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = srem i32 %t2, %t4
  %t13 = call ptr @load_ptr_at(ptr %t1, i32 %t5)
  ret ptr %t13
}

define i32 @chain_initial_buckets() {
entry:
  ret i32 8
}

define ptr @chain_new_header(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load ptr, ptr %header.slot1
  %t3 = call i32 @store_i32_at(ptr %t2, i32 0, i32 0)
  %init_len.slot4 = alloca i32
  store i32 %t3, ptr %init_len.slot4
  %t5 = load ptr, ptr %header.slot1
  %t6 = load i32, ptr %key_size
  %t7 = call i32 @store_i32_at(ptr %t5, i32 1, i32 %t6)
  %init_key_size.slot8 = alloca i32
  store i32 %t7, ptr %init_key_size.slot8
  %t9 = load ptr, ptr %header.slot1
  %t10 = load i32, ptr %val_size
  %t11 = call i32 @store_i32_at(ptr %t9, i32 2, i32 %t10)
  %init_val_size.slot12 = alloca i32
  store i32 %t11, ptr %init_val_size.slot12
  %t13 = load ptr, ptr %header.slot1
  %t14 = call i32 @chain_initial_buckets()
  %t15 = call i32 @store_i32_at(ptr %t13, i32 3, i32 %t14)
  %init_count.slot16 = alloca i32
  store i32 %t15, ptr %init_count.slot16
  %t17 = load ptr, ptr %header.slot1
  %t18 = call i32 @chain_initial_buckets()
  %t19 = call ptr @chain_alloc_buckets(i32 %t18)
  %t20 = call i32 @store_ptr_at(ptr %t17, i32 2, ptr %t19)
  %init_buckets.slot21 = alloca i32
  store i32 %t20, ptr %init_buckets.slot21
  %t22 = load ptr, ptr %header.slot1
  ret ptr %t22
}

define i32 @chain_node_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @chain_node_value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @chain_node_hash(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call i32 @load_i32_at(ptr %t0, i32 2)
  ret i32 %t1
}

define i32 @chain_node_key_offset() {
entry:
  ret i32 16
}

define ptr @chain_node_next(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 0)
  ret ptr %t1
}

define i32 @chain_node_value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @chain_node_key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define i32 @chain_rehash(ptr %header.param, i32 %new_count.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %new_count = alloca i32
  store i32 %new_count.param, ptr %new_count
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 3)
  %old_count.slot2 = alloca i32
  store i32 %t1, ptr %old_count.slot2
  %t3 = load ptr, ptr %header
  %t4 = call ptr @load_ptr_at(ptr %t3, i32 2)
  %old_buckets.slot5 = alloca ptr
  store ptr %t4, ptr %old_buckets.slot5
  %t6 = load i32, ptr %new_count
  %t7 = call ptr @chain_alloc_buckets(i32 %t6)
  %new_buckets.slot8 = alloca ptr
  store ptr %t7, ptr %new_buckets.slot8
  %bucket.slot9 = alloca i32
  store i32 0, ptr %bucket.slot9
  %target.slot10 = alloca i32
  store i32 0, ptr %target.slot10
  %t11 = call ptr @null_ptr()
  %node.slot12 = alloca ptr
  store ptr %t11, ptr %node.slot12
  %t13 = call ptr @null_ptr()
  %next.slot14 = alloca ptr
  store ptr %t13, ptr %next.slot14
  %ignored.slot15 = alloca i32
  store i32 0, ptr %ignored.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i32, ptr %bucket.slot9
  %t17 = load i32, ptr %old_count.slot2
  %t18 = icmp slt i32 %t16, %t17
  br i1 %t18, label %while.body0, label %while.end0
while.body0:
  %t19 = load ptr, ptr %old_buckets.slot5
  %t20 = load i32, ptr %bucket.slot9
  %t21 = call ptr @load_ptr_at(ptr %t19, i32 %t20)
  store ptr %t21, ptr %node.slot12
  br label %while.cond1
while.cond1:
  %t22 = load ptr, ptr %node.slot12
  %t23 = call ptr @null_ptr()
  %t24 = call i1 @ptr_eq(ptr %t22, ptr %t23)
  %t25 = xor i1 %t24, true
  br i1 %t25, label %while.body1, label %while.end1
while.body1:
  %t26 = load ptr, ptr %node.slot12
  %t27 = call ptr @chain_node_next(ptr %t26)
  store ptr %t27, ptr %next.slot14
  %t28 = load ptr, ptr %node.slot12
  %t29 = call i32 @chain_node_hash(ptr %t28)
  %t30 = load i32, ptr %new_count
  %t32 = icmp ne i32 %t30, 0
  br i1 %t32, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.84, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
integer.divisor.ok2:
  %t34 = icmp eq i32 %t29, -2147483648
  %t35 = icmp eq i32 %t30, -1
  %t36 = and i1 %t34, %t35
  %t37 = xor i1 %t36, true
  br i1 %t37, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t38 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.85, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t38)
  unreachable
integer.overflow.ok3:
  %t31 = srem i32 %t29, %t30
  store i32 %t31, ptr %target.slot10
  %t39 = load ptr, ptr %node.slot12
  %t40 = load ptr, ptr %new_buckets.slot8
  %t41 = load i32, ptr %target.slot10
  %t42 = call ptr @load_ptr_at(ptr %t40, i32 %t41)
  %t43 = call i32 @store_ptr_at(ptr %t39, i32 0, ptr %t42)
  store i32 %t43, ptr %ignored.slot15
  %t44 = load ptr, ptr %new_buckets.slot8
  %t45 = load i32, ptr %target.slot10
  %t46 = load ptr, ptr %node.slot12
  %t47 = call i32 @store_ptr_at(ptr %t44, i32 %t45, ptr %t46)
  store i32 %t47, ptr %ignored.slot15
  %t48 = load ptr, ptr %next.slot14
  store ptr %t48, ptr %node.slot12
  br label %while.cond1
while.end1:
  %t49 = load i32, ptr %bucket.slot9
  %t50 = add i32 %t49, 1
  store i32 %t50, ptr %bucket.slot9
  br label %while.cond0
while.end0:
  %t51 = load ptr, ptr %old_buckets.slot5
  %t52 = call i32 @release_bytes(ptr %t51)
  store i32 %t52, ptr %ignored.slot15
  %t53 = load ptr, ptr %header
  %t54 = load ptr, ptr %new_buckets.slot8
  %t55 = call i32 @store_ptr_at(ptr %t53, i32 2, ptr %t54)
  store i32 %t55, ptr %ignored.slot15
  %t56 = load ptr, ptr %header
  %t57 = load i32, ptr %new_count
  %t58 = call i32 @store_i32_at(ptr %t56, i32 3, i32 %t57)
  ret i32 %t58
}

define i32 @chain_set_bucket_head(ptr %header.param, i32 %hash.param, ptr %node.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %header
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 2)
  %t2 = load i32, ptr %hash
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.86, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.87, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = srem i32 %t2, %t4
  %t13 = load ptr, ptr %node
  %t14 = call i32 @store_ptr_at(ptr %t1, i32 %t5, ptr %t13)
  ret i32 %t14
}

define i32 @load_i32_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define i32 @store_i32_at(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

define i32 @flat_map_init_table(ptr %table.param, i32 %cap.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_empty()
  %t11 = call i32 @set_slot_status(ptr %t9, i32 %t10)
  %init.slot12 = alloca i32
  store i32 %t11, ptr %init.slot12
  %t13 = load i32, ptr %i.slot0
  %t14 = add i32 %t13, 1
  store i32 %t14, ptr %i.slot0
  br label %while.cond0
while.end0:
  ret i32 0
}

define i32 @set_slot_status(ptr %slot.param, i32 %status.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %status = alloca i32
  store i32 %status.param, ptr %status
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %status
  %t2 = call i32 @store_i32_at(ptr %t0, i32 0, i32 %t1)
  ret i32 %t2
}

define ptr @slot_at(ptr %table.param, i32 %slot_index.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %slot_index = alloca i32
  store i32 %slot_index.param, ptr %slot_index
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load i32, ptr %slot_index
  %t1 = load i32, ptr %stride
  %t2 = mul i32 %t0, %t1
  %bytes.slot3 = alloca i32
  store i32 %t2, ptr %bytes.slot3
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %bytes.slot3
  %t6 = call ptr @byte_offset(ptr %t4, i32 %t5)
  ret ptr %t6
}

define i32 @slot_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @slot_value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @slot_empty() {
entry:
  ret i32 0
}

define i32 @slot_key_offset() {
entry:
  ret i32 8
}

define i32 @slot_occupied() {
entry:
  ret i32 1
}

define i32 @slot_status(ptr %slot.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @load_i32_at(ptr %t0, i32 0)
  ret i32 %t1
}

define i32 @slot_tombstone() {
entry:
  ret i32 2
}

define i32 @slot_value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @slot_key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define ptr @realloc_bytes(ptr %p.param, i32 %size.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %size
  %t2 = sext i32 %t1 to i64
  %t3 = call ptr @realloc(ptr %t0, i64 %t2)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.88, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  ret ptr %t3
}

define %dictionary$s.str$s.str$tag.flat_map @__noria_dictionary_clone$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = call ptr @alloc_bytes(i32 32)
  %header.slot29 = alloca ptr
  store ptr %t28, ptr %header.slot29
  %t30 = load ptr, ptr %header.slot29
  %t31 = call i32 @store_i32_at(ptr %t30, i32 0, i32 0)
  %init_len.slot32 = alloca i32
  store i32 %t31, ptr %init_len.slot32
  %t33 = load ptr, ptr %header.slot29
  %t34 = load i32, ptr %key_size.slot5
  %t35 = call i32 @store_i32_at(ptr %t33, i32 1, i32 %t34)
  %init_key_size.slot36 = alloca i32
  store i32 %t35, ptr %init_key_size.slot36
  %t37 = load ptr, ptr %header.slot29
  %t38 = load i32, ptr %val_size.slot11
  %t39 = call i32 @store_i32_at(ptr %t37, i32 2, i32 %t38)
  %init_val_size.slot40 = alloca i32
  store i32 %t39, ptr %init_val_size.slot40
  %init_cap.slot41 = alloca i32
  store i32 8, ptr %init_cap.slot41
  %t42 = load ptr, ptr %header.slot29
  %t43 = load i32, ptr %init_cap.slot41
  %t44 = call i32 @store_i32_at(ptr %t42, i32 3, i32 %t43)
  %init_cap_store.slot45 = alloca i32
  store i32 %t44, ptr %init_cap_store.slot45
  %t46 = load i32, ptr %init_cap.slot41
  %t47 = load i32, ptr %stride.slot27
  %t48 = mul i32 %t46, %t47
  %table_bytes.slot49 = alloca i32
  store i32 %t48, ptr %table_bytes.slot49
  %t50 = load i32, ptr %table_bytes.slot49
  %t51 = call ptr @alloc_bytes(i32 %t50)
  %new_table.slot52 = alloca ptr
  store ptr %t51, ptr %new_table.slot52
  %t53 = load ptr, ptr %new_table.slot52
  %t54 = load i32, ptr %init_cap.slot41
  %t55 = load i32, ptr %stride.slot27
  %t56 = call i32 @flat_map_init_table(ptr %t53, i32 %t54, i32 %t55)
  %init_table.slot57 = alloca i32
  store i32 %t56, ptr %init_table.slot57
  %t58 = load ptr, ptr %header.slot29
  %t59 = load ptr, ptr %new_table.slot52
  %t60 = call i32 @store_ptr_at(ptr %t58, i32 2, ptr %t59)
  %init_table_ptr.slot61 = alloca i32
  store i32 %t60, ptr %init_table_ptr.slot61
  %t62 = alloca %dictionary$s.str$s.str$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %dictionary$s.str$s.str$tag.flat_map, ptr %t62
  %result.slot66 = alloca %dictionary$s.str$s.str$tag.flat_map
  %result.owned66 = alloca i1
  store %dictionary$s.str$s.str$tag.flat_map %t65, ptr %result.slot66
  store i1 true, ptr %result.owned66
  %i.slot67 = alloca i32
  store i32 0, ptr %i.slot67
  br label %while.cond0
while.cond0:
  %t68 = load i32, ptr %i.slot67
  %t69 = load i32, ptr %cap.slot17
  %t70 = icmp slt i32 %t68, %t69
  br i1 %t70, label %while.body0, label %while.end0
while.body0:
  %t71 = load ptr, ptr %table.slot23
  %t72 = load i32, ptr %i.slot67
  %t73 = load i32, ptr %stride.slot27
  %t74 = call ptr @slot_at(ptr %t71, i32 %t72, i32 %t73)
  %slot.slot75 = alloca ptr
  store ptr %t74, ptr %slot.slot75
  %t76 = load ptr, ptr %slot.slot75
  %t77 = call i32 @slot_status(ptr %t76)
  %t78 = call i32 @slot_occupied()
  %t79 = icmp eq i32 %t77, %t78
  br i1 %t79, label %if.then1, label %if.else1
if.then1:
  %t80 = load ptr, ptr %slot.slot75
  %t81 = load i32, ptr %key_size.slot5
  %t82 = call ptr @slot_key$s.str(ptr %t80, i32 %t81)
  %key.slot83 = alloca ptr
  %key.owned83 = alloca i1
  store ptr %t82, ptr %key.slot83
  store i1 true, ptr %key.owned83
  %t84 = load ptr, ptr %slot.slot75
  %t85 = load i32, ptr %key_size.slot5
  %t86 = load i32, ptr %val_size.slot11
  %t87 = call ptr @slot_value$s.str(ptr %t84, i32 %t85, i32 %t86)
  %value.slot88 = alloca ptr
  %value.owned88 = alloca i1
  store ptr %t87, ptr %value.slot88
  store i1 true, ptr %value.owned88
  %t89 = load %dictionary$s.str$s.str$tag.flat_map, ptr %result.slot66
  %t90 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t89, ptr %t90
  %t91 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t90, i32 0, i32 0
  %t92 = load ptr, ptr %t91
  %t93 = load ptr, ptr %key.slot83
  %t94 = load ptr, ptr %value.slot88
  %t95 = call i1 @flat_map_insert_slot$s.str$s.str(ptr %t92, ptr %t93, ptr %t94)
  %had_key.slot96 = alloca i1
  store i1 %t95, ptr %had_key.slot96
  %t97 = load i1, ptr %had_key.slot96
  %t98 = xor i1 %t97, true
  br i1 %t98, label %if.then2, label %if.else2
if.then2:
  %t99 = load %dictionary$s.str$s.str$tag.flat_map, ptr %result.slot66
  %t100 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = call i32 @load_i32_at(ptr %t102, i32 0)
  %cur_len.slot104 = alloca i32
  store i32 %t103, ptr %cur_len.slot104
  %t105 = load %dictionary$s.str$s.str$tag.flat_map, ptr %result.slot66
  %t106 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t105, ptr %t106
  %t107 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t106, i32 0, i32 0
  %t108 = load ptr, ptr %t107
  %t109 = load i32, ptr %cur_len.slot104
  %t110 = add i32 %t109, 1
  %t111 = call i32 @store_i32_at(ptr %t108, i32 0, i32 %t110)
  %inc.slot112 = alloca i32
  store i32 %t111, ptr %inc.slot112
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t113 = load i1, ptr %value.owned88
  br i1 %t113, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t114 = load ptr, ptr %value.slot88
  call void @__noria.rt.drop_str(ptr %t114)
  br label %drop.local.end3
drop.local.end3:
  %t115 = load i1, ptr %key.owned83
  br i1 %t115, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t116 = load ptr, ptr %key.slot83
  call void @__noria.rt.drop_str(ptr %t116)
  br label %drop.local.end4
drop.local.end4:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t117 = load i32, ptr %i.slot67
  %t118 = add i32 %t117, 1
  store i32 %t118, ptr %i.slot67
  br label %while.cond0
while.end0:
  %t119 = load %dictionary$s.str$s.str$tag.flat_map, ptr %result.slot66
  %t120 = load i1, ptr %result.owned66
  %return.result5 = alloca %dictionary$s.str$s.str$tag.flat_map
  br i1 %t120, label %return.move5, label %return.clone5
return.move5:
  store i1 false, ptr %result.owned66
  store %dictionary$s.str$s.str$tag.flat_map %t119, ptr %return.result5
  br label %return.ready5
return.clone5:
  %t121 = call %dictionary$s.str$s.str$tag.flat_map @__noria_dictionary_clone$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t119)
  store %dictionary$s.str$s.str$tag.flat_map %t121, ptr %return.result5
  br label %return.ready5
return.ready5:
  %t122 = load %dictionary$s.str$s.str$tag.flat_map, ptr %return.result5
  %t123 = load i1, ptr %result.owned66
  br i1 %t123, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t124 = load %dictionary$s.str$s.str$tag.flat_map, ptr %result.slot66
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t124)
  br label %drop.local.end6
drop.local.end6:
  %t125 = load i1, ptr %d.owned
  br i1 %t125, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t126 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t126)
  br label %drop.local.end7
drop.local.end7:
  ret %dictionary$s.str$s.str$tag.flat_map %t122
}

define void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = load ptr, ptr %table.slot23
  %t29 = load i32, ptr %cap.slot17
  %t30 = load i32, ptr %key_size.slot5
  %t31 = load i32, ptr %val_size.slot11
  %t32 = load i32, ptr %stride.slot27
  %t33 = call i32 @flat_map_drop_table$s.str$s.str(ptr %t28, i32 %t29, i32 %t30, i32 %t31, i32 %t32)
  %drop_table.slot34 = alloca i32
  store i32 %t33, ptr %drop_table.slot34
  %t35 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t36 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t35, ptr %t36
  %t37 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t36, i32 0, i32 0
  %t38 = load ptr, ptr %t37
  %t39 = call i32 @release_bytes(ptr %t38)
  %free_header.slot40 = alloca i32
  store i32 %t39, ptr %free_header.slot40
  %t41 = load i1, ptr %d.owned
  br i1 %t41, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t42 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t42)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define %sequence$s.str$tag.arr @__noria_sequence_clone$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.str()
  %t16 = mul i32 %t14, %t15
  %bytes.slot17 = alloca i32
  store i32 %t16, ptr %bytes.slot17
  %t18 = load i32, ptr %bytes.slot17
  %t19 = call ptr @alloc_bytes(i32 %t18)
  %data.slot20 = alloca ptr
  store ptr %t19, ptr %data.slot20
  %t21 = load ptr, ptr %header.slot13
  %t22 = load i32, ptr %len.slot5
  %t23 = call i32 @store_i32_at(ptr %t21, i32 0, i32 %t22)
  %init0.slot24 = alloca i32
  store i32 %t23, ptr %init0.slot24
  %t25 = load ptr, ptr %header.slot13
  %t26 = load i32, ptr %cap.slot11
  %t27 = call i32 @store_i32_at(ptr %t25, i32 1, i32 %t26)
  %init1.slot28 = alloca i32
  store i32 %t27, ptr %init1.slot28
  %t29 = load ptr, ptr %header.slot13
  %t30 = load ptr, ptr %data.slot20
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 1, ptr %t30)
  %init2.slot32 = alloca i32
  store i32 %t31, ptr %init2.slot32
  %t33 = load %sequence$s.str$tag.arr, ptr %s
  %t34 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t34, i32 0, i32 0
  %t36 = load ptr, ptr %t35
  %t37 = call ptr @load_ptr_at(ptr %t36, i32 1)
  %old_data.slot38 = alloca ptr
  store ptr %t37, ptr %old_data.slot38
  %i.slot39 = alloca i32
  store i32 0, ptr %i.slot39
  br label %while.cond0
while.cond0:
  %t40 = load i32, ptr %i.slot39
  %t41 = load i32, ptr %len.slot5
  %t42 = icmp slt i32 %t40, %t41
  br i1 %t42, label %while.body0, label %while.end0
while.body0:
  %t43 = load ptr, ptr %old_data.slot38
  %t44 = load i32, ptr %i.slot39
  %t45 = call ptr @load_at$s.str(ptr %t43, i32 %t44)
  %elem.slot46 = alloca ptr
  %elem.owned46 = alloca i1
  store ptr %t45, ptr %elem.slot46
  store i1 true, ptr %elem.owned46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load ptr, ptr %elem.slot46
  %t50 = call i32 @store_at$s.str(ptr %t47, i32 %t48, ptr %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  %t54 = load i1, ptr %elem.owned46
  br i1 %t54, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t55 = load ptr, ptr %elem.slot46
  call void @__noria.rt.drop_str(ptr %t55)
  br label %drop.local.end1
drop.local.end1:
  br label %while.cond0
while.end0:
  %t56 = alloca %sequence$s.str$tag.arr
  %t57 = load ptr, ptr %header.slot13
  %t58 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t56, i32 0, i32 0
  store ptr %t57, ptr %t58
  %t59 = load %sequence$s.str$tag.arr, ptr %t56
  %t60 = load i1, ptr %s.owned
  br i1 %t60, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t61 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t61)
  br label %drop.local.end2
drop.local.end2:
  ret %sequence$s.str$tag.arr %t59
}

define void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 1)
  %data.slot11 = alloca ptr
  store ptr %t10, ptr %data.slot11
  %i.slot12 = alloca i32
  store i32 0, ptr %i.slot12
  br label %while.cond0
while.cond0:
  %t13 = load i32, ptr %i.slot12
  %t14 = load i32, ptr %len.slot5
  %t15 = icmp slt i32 %t13, %t14
  br i1 %t15, label %while.body0, label %while.end0
while.body0:
  %t16 = load ptr, ptr %data.slot11
  %t17 = load i32, ptr %i.slot12
  %t18 = call i32 @drop_at$s.str(ptr %t16, i32 %t17)
  %drop0.slot19 = alloca i32
  store i32 %t18, ptr %drop0.slot19
  %t20 = load i32, ptr %i.slot12
  %t21 = add i32 %t20, 1
  store i32 %t21, ptr %i.slot12
  br label %while.cond0
while.end0:
  %t22 = load ptr, ptr %data.slot11
  %t23 = call i32 @release_bytes(ptr %t22)
  %free_data.slot24 = alloca i32
  store i32 %t23, ptr %free_data.slot24
  %t25 = load %sequence$s.str$tag.arr, ptr %s
  %t26 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define %set$s.str$tag.flat_map @__noria_set_clone$s.str$tag.flat_map(%set$s.str$tag.flat_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.str$tag.flat_map, ptr %s
  %t1 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %set$s.str$tag.flat_map, ptr %s
  %t7 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %set$s.str$tag.flat_map, ptr %s
  %t13 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %set$s.str$tag.flat_map, ptr %s
  %t19 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = call ptr @alloc_bytes(i32 32)
  %header.slot29 = alloca ptr
  store ptr %t28, ptr %header.slot29
  %t30 = load ptr, ptr %header.slot29
  %t31 = call i32 @store_i32_at(ptr %t30, i32 0, i32 0)
  %init_len.slot32 = alloca i32
  store i32 %t31, ptr %init_len.slot32
  %t33 = load ptr, ptr %header.slot29
  %t34 = load i32, ptr %key_size.slot5
  %t35 = call i32 @store_i32_at(ptr %t33, i32 1, i32 %t34)
  %init_key_size.slot36 = alloca i32
  store i32 %t35, ptr %init_key_size.slot36
  %t37 = load ptr, ptr %header.slot29
  %t38 = load i32, ptr %val_size.slot11
  %t39 = call i32 @store_i32_at(ptr %t37, i32 2, i32 %t38)
  %init_val_size.slot40 = alloca i32
  store i32 %t39, ptr %init_val_size.slot40
  %init_cap.slot41 = alloca i32
  store i32 8, ptr %init_cap.slot41
  %t42 = load ptr, ptr %header.slot29
  %t43 = load i32, ptr %init_cap.slot41
  %t44 = call i32 @store_i32_at(ptr %t42, i32 3, i32 %t43)
  %init_cap_store.slot45 = alloca i32
  store i32 %t44, ptr %init_cap_store.slot45
  %t46 = load i32, ptr %init_cap.slot41
  %t47 = load i32, ptr %stride.slot27
  %t48 = mul i32 %t46, %t47
  %table_bytes.slot49 = alloca i32
  store i32 %t48, ptr %table_bytes.slot49
  %t50 = load i32, ptr %table_bytes.slot49
  %t51 = call ptr @alloc_bytes(i32 %t50)
  %new_table.slot52 = alloca ptr
  store ptr %t51, ptr %new_table.slot52
  %t53 = load ptr, ptr %new_table.slot52
  %t54 = load i32, ptr %init_cap.slot41
  %t55 = load i32, ptr %stride.slot27
  %t56 = call i32 @flat_map_init_table(ptr %t53, i32 %t54, i32 %t55)
  %init_table.slot57 = alloca i32
  store i32 %t56, ptr %init_table.slot57
  %t58 = load ptr, ptr %header.slot29
  %t59 = load ptr, ptr %new_table.slot52
  %t60 = call i32 @store_ptr_at(ptr %t58, i32 2, ptr %t59)
  %init_table_ptr.slot61 = alloca i32
  store i32 %t60, ptr %init_table_ptr.slot61
  %t62 = alloca %set$s.str$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %set$s.str$tag.flat_map, ptr %t62
  %result.slot66 = alloca %set$s.str$tag.flat_map
  %result.owned66 = alloca i1
  store %set$s.str$tag.flat_map %t65, ptr %result.slot66
  store i1 true, ptr %result.owned66
  %i.slot67 = alloca i32
  store i32 0, ptr %i.slot67
  br label %while.cond0
while.cond0:
  %t68 = load i32, ptr %i.slot67
  %t69 = load i32, ptr %cap.slot17
  %t70 = icmp slt i32 %t68, %t69
  br i1 %t70, label %while.body0, label %while.end0
while.body0:
  %t71 = load ptr, ptr %table.slot23
  %t72 = load i32, ptr %i.slot67
  %t73 = load i32, ptr %stride.slot27
  %t74 = call ptr @slot_at(ptr %t71, i32 %t72, i32 %t73)
  %slot.slot75 = alloca ptr
  store ptr %t74, ptr %slot.slot75
  %t76 = load ptr, ptr %slot.slot75
  %t77 = call i32 @slot_status(ptr %t76)
  %t78 = call i32 @slot_occupied()
  %t79 = icmp eq i32 %t77, %t78
  br i1 %t79, label %if.then1, label %if.else1
if.then1:
  %t80 = load ptr, ptr %slot.slot75
  %t81 = load i32, ptr %key_size.slot5
  %t82 = call ptr @slot_key$s.str(ptr %t80, i32 %t81)
  %elem.slot83 = alloca ptr
  %elem.owned83 = alloca i1
  store ptr %t82, ptr %elem.slot83
  store i1 true, ptr %elem.owned83
  %t84 = load %set$s.str$tag.flat_map, ptr %result.slot66
  %t85 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t84, ptr %t85
  %t86 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t85, i32 0, i32 0
  %t87 = load ptr, ptr %t86
  %t88 = load ptr, ptr %elem.slot83
  %t89 = call i1 @flat_map_insert_slot$s.str$s.i32(ptr %t87, ptr %t88, i32 0)
  %had_key.slot90 = alloca i1
  store i1 %t89, ptr %had_key.slot90
  %t91 = load i1, ptr %had_key.slot90
  %t92 = xor i1 %t91, true
  br i1 %t92, label %if.then2, label %if.else2
if.then2:
  %t93 = load %set$s.str$tag.flat_map, ptr %result.slot66
  %t94 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t93, ptr %t94
  %t95 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t94, i32 0, i32 0
  %t96 = load ptr, ptr %t95
  %t97 = call i32 @load_i32_at(ptr %t96, i32 0)
  %cur_len.slot98 = alloca i32
  store i32 %t97, ptr %cur_len.slot98
  %t99 = load %set$s.str$tag.flat_map, ptr %result.slot66
  %t100 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = load i32, ptr %cur_len.slot98
  %t104 = add i32 %t103, 1
  %t105 = call i32 @store_i32_at(ptr %t102, i32 0, i32 %t104)
  %inc.slot106 = alloca i32
  store i32 %t105, ptr %inc.slot106
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t107 = load i1, ptr %elem.owned83
  br i1 %t107, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t108 = load ptr, ptr %elem.slot83
  call void @__noria.rt.drop_str(ptr %t108)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t109 = load i32, ptr %i.slot67
  %t110 = add i32 %t109, 1
  store i32 %t110, ptr %i.slot67
  br label %while.cond0
while.end0:
  %t111 = load %set$s.str$tag.flat_map, ptr %result.slot66
  %t112 = load i1, ptr %result.owned66
  %return.result4 = alloca %set$s.str$tag.flat_map
  br i1 %t112, label %return.move4, label %return.clone4
return.move4:
  store i1 false, ptr %result.owned66
  store %set$s.str$tag.flat_map %t111, ptr %return.result4
  br label %return.ready4
return.clone4:
  %t113 = call %set$s.str$tag.flat_map @__noria_set_clone$s.str$tag.flat_map(%set$s.str$tag.flat_map %t111)
  store %set$s.str$tag.flat_map %t113, ptr %return.result4
  br label %return.ready4
return.ready4:
  %t114 = load %set$s.str$tag.flat_map, ptr %return.result4
  %t115 = load i1, ptr %result.owned66
  br i1 %t115, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t116 = load %set$s.str$tag.flat_map, ptr %result.slot66
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t116)
  br label %drop.local.end5
drop.local.end5:
  %t117 = load i1, ptr %s.owned
  br i1 %t117, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t118 = load %set$s.str$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t118)
  br label %drop.local.end6
drop.local.end6:
  ret %set$s.str$tag.flat_map %t114
}

define void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.str$tag.flat_map, ptr %s
  %t1 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %set$s.str$tag.flat_map, ptr %s
  %t7 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %set$s.str$tag.flat_map, ptr %s
  %t13 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %set$s.str$tag.flat_map, ptr %s
  %t19 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = load ptr, ptr %table.slot23
  %t29 = load i32, ptr %cap.slot17
  %t30 = load i32, ptr %key_size.slot5
  %t31 = load i32, ptr %stride.slot27
  %t32 = call i32 @flat_map_drop_keys$s.str(ptr %t28, i32 %t29, i32 %t30, i32 %t31)
  %drop_table.slot33 = alloca i32
  store i32 %t32, ptr %drop_table.slot33
  %t34 = load %set$s.str$tag.flat_map, ptr %s
  %t35 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t34, ptr %t35
  %t36 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t35, i32 0, i32 0
  %t37 = load ptr, ptr %t36
  %t38 = call i32 @release_bytes(ptr %t37)
  %free_header.slot39 = alloca i32
  store i32 %t38, ptr %free_header.slot39
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t41 = load %set$s.str$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t41)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define ptr @dictionary_get$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %d.param, ptr %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load ptr, ptr %key
  %t17 = call ptr @flat_map_get_slot$s.str(ptr %t15, ptr %t16)
  %slot.slot18 = alloca ptr
  store ptr %t17, ptr %slot.slot18
  %t19 = load ptr, ptr %slot.slot18
  %t20 = call ptr @null_ptr()
  %t21 = call i1 @ptr_eq(ptr %t19, ptr %t20)
  br i1 %t21, label %if.then0, label %if.else0
if.then0:
  %t22 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.89, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t23 = load ptr, ptr %slot.slot18
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call ptr @flat_map_get_value$s.str(ptr %t23, i32 %t24, i32 %t25)
  %t27 = load i1, ptr %key.owned
  br i1 %t27, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t28 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t28)
  br label %drop.local.end1
drop.local.end1:
  %t29 = load i1, ptr %d.owned
  br i1 %t29, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t30 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t30)
  br label %drop.local.end2
drop.local.end2:
  ret ptr %t26
}

define void @dictionary_insert$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %d.param, ptr %key.param, ptr %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = load ptr, ptr %value
  %t6 = call i1 @flat_map_insert_slot$s.str$s.str(ptr %t3, ptr %t4, ptr %t5)
  %had_key.slot7 = alloca i1
  store i1 %t6, ptr %had_key.slot7
  %t8 = load i1, ptr %had_key.slot7
  %t9 = xor i1 %t8, true
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t11 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t10, ptr %t11
  %t12 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t11, i32 0, i32 0
  %t13 = load ptr, ptr %t12
  %t14 = call i32 @load_i32_at(ptr %t13, i32 0)
  %len.slot15 = alloca i32
  store i32 %t14, ptr %len.slot15
  %t16 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  %t17 = alloca %dictionary$s.str$s.str$tag.flat_map
  store %dictionary$s.str$s.str$tag.flat_map %t16, ptr %t17
  %t18 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t17, i32 0, i32 0
  %t19 = load ptr, ptr %t18
  %t20 = load i32, ptr %len.slot15
  %t21 = add i32 %t20, 1
  %t22 = call i32 @store_i32_at(ptr %t19, i32 0, i32 %t21)
  %inc.slot23 = alloca i32
  store i32 %t22, ptr %inc.slot23
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t24 = load i1, ptr %value.owned
  br i1 %t24, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t25 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t25)
  br label %drop.local.end1
drop.local.end1:
  %t26 = load i1, ptr %key.owned
  br i1 %t26, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t27 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t27)
  br label %drop.local.end2
drop.local.end2:
  %t28 = load i1, ptr %d.owned
  br i1 %t28, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t29 = load %dictionary$s.str$s.str$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.flat_map(%dictionary$s.str$s.str$tag.flat_map %t29)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define %dictionary$s.str$s.str$tag.flat_map @dictionary_new$s.str$s.str$tag.flat_map(ptr %ksample.param, ptr %vsample.param) {
entry:
  %ksample.owned = alloca i1
  %ksample = alloca ptr
  store ptr %ksample.param, ptr %ksample
  store i1 false, ptr %ksample.owned
  %vsample.owned = alloca i1
  %vsample = alloca ptr
  store ptr %vsample.param, ptr %vsample
  store i1 false, ptr %vsample.owned
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load ptr, ptr %ksample
  %t3 = call i32 @type_size$s.str(ptr %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = load ptr, ptr %vsample
  %t6 = call i32 @type_size$s.str(ptr %t5)
  %v_size.slot7 = alloca i32
  store i32 %t6, ptr %v_size.slot7
  %t8 = load ptr, ptr %header.slot1
  %t9 = call i32 @store_i32_at(ptr %t8, i32 0, i32 0)
  %init_len.slot10 = alloca i32
  store i32 %t9, ptr %init_len.slot10
  %t11 = load ptr, ptr %header.slot1
  %t12 = load i32, ptr %k_size.slot4
  %t13 = call i32 @store_i32_at(ptr %t11, i32 1, i32 %t12)
  %init_key_size.slot14 = alloca i32
  store i32 %t13, ptr %init_key_size.slot14
  %t15 = load ptr, ptr %header.slot1
  %t16 = load i32, ptr %v_size.slot7
  %t17 = call i32 @store_i32_at(ptr %t15, i32 2, i32 %t16)
  %init_val_size.slot18 = alloca i32
  store i32 %t17, ptr %init_val_size.slot18
  %init_cap.slot19 = alloca i32
  store i32 8, ptr %init_cap.slot19
  %t20 = load ptr, ptr %header.slot1
  %t21 = load i32, ptr %init_cap.slot19
  %t22 = call i32 @store_i32_at(ptr %t20, i32 3, i32 %t21)
  %init_cap_store.slot23 = alloca i32
  store i32 %t22, ptr %init_cap_store.slot23
  %t24 = load i32, ptr %k_size.slot4
  %t25 = load i32, ptr %v_size.slot7
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = load i32, ptr %init_cap.slot19
  %t29 = load i32, ptr %stride.slot27
  %t30 = mul i32 %t28, %t29
  %table_bytes.slot31 = alloca i32
  store i32 %t30, ptr %table_bytes.slot31
  %t32 = load i32, ptr %table_bytes.slot31
  %t33 = call ptr @alloc_bytes(i32 %t32)
  %table.slot34 = alloca ptr
  store ptr %t33, ptr %table.slot34
  %t35 = load ptr, ptr %table.slot34
  %t36 = load i32, ptr %init_cap.slot19
  %t37 = load i32, ptr %stride.slot27
  %t38 = call i32 @flat_map_init_table(ptr %t35, i32 %t36, i32 %t37)
  %init_table.slot39 = alloca i32
  store i32 %t38, ptr %init_table.slot39
  %t40 = load ptr, ptr %header.slot1
  %t41 = load ptr, ptr %table.slot34
  %t42 = call i32 @store_ptr_at(ptr %t40, i32 2, ptr %t41)
  %init_table_ptr.slot43 = alloca i32
  store i32 %t42, ptr %init_table_ptr.slot43
  %t44 = alloca %dictionary$s.str$s.str$tag.flat_map
  %t45 = load ptr, ptr %header.slot1
  %t46 = getelementptr inbounds %dictionary$s.str$s.str$tag.flat_map, ptr %t44, i32 0, i32 0
  store ptr %t45, ptr %t46
  %t47 = load %dictionary$s.str$s.str$tag.flat_map, ptr %t44
  %t48 = load i1, ptr %vsample.owned
  br i1 %t48, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t49 = load ptr, ptr %vsample
  call void @__noria.rt.drop_str(ptr %t49)
  br label %drop.local.end0
drop.local.end0:
  %t50 = load i1, ptr %ksample.owned
  br i1 %t50, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t51 = load ptr, ptr %ksample
  call void @__noria.rt.drop_str(ptr %t51)
  br label %drop.local.end1
drop.local.end1:
  ret %dictionary$s.str$s.str$tag.flat_map %t47
}

define ptr @sequence_get$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.90, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.str$tag.arr, ptr %s
  %t14 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call ptr @load_at$s.str(ptr %t19, i32 %t20)
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret ptr %t21
}

define %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.str()
  %t5 = mul i32 %t3, %t4
  %bytes.slot6 = alloca i32
  store i32 %t5, ptr %bytes.slot6
  %t7 = load i32, ptr %bytes.slot6
  %t8 = call ptr @alloc_bytes(i32 %t7)
  %data.slot9 = alloca ptr
  store ptr %t8, ptr %data.slot9
  %t10 = load ptr, ptr %header.slot2
  %t11 = call i32 @store_i32_at(ptr %t10, i32 0, i32 0)
  %init0.slot12 = alloca i32
  store i32 %t11, ptr %init0.slot12
  %t13 = load ptr, ptr %header.slot2
  %t14 = load i32, ptr %cap.slot0
  %t15 = call i32 @store_i32_at(ptr %t13, i32 1, i32 %t14)
  %init1.slot16 = alloca i32
  store i32 %t15, ptr %init1.slot16
  %t17 = load ptr, ptr %header.slot2
  %t18 = load ptr, ptr %data.slot9
  %t19 = call i32 @store_ptr_at(ptr %t17, i32 1, ptr %t18)
  %init2.slot20 = alloca i32
  store i32 %t19, ptr %init2.slot20
  %t21 = alloca %sequence$s.str$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.str$tag.arr, ptr %t21
  %t25 = load i1, ptr %sample.owned
  br i1 %t25, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t26 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end0
drop.local.end0:
  ret %sequence$s.str$tag.arr %t24
}

define void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = load i32, ptr %len.slot5
  %t13 = load i32, ptr %cap.slot11
  %t14 = icmp sge i32 %t12, %t13
  br i1 %t14, label %if.then0, label %if.else0
if.then0:
  %t15 = load i32, ptr %cap.slot11
  %t16 = mul i32 %t15, 2
  %new_cap.slot17 = alloca i32
  store i32 %t16, ptr %new_cap.slot17
  %t18 = load %sequence$s.str$tag.arr, ptr %s
  %t19 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.str()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.str$tag.arr, ptr %s
  %t33 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.str$tag.arr, ptr %s
  %t40 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.str$tag.arr, ptr %s
  %t47 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load ptr, ptr %value
  %t55 = call i32 @store_at$s.str(ptr %t52, i32 %t53, ptr %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.str$tag.arr, ptr %s
  %t58 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %value.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end1
drop.local.end1:
  %t67 = load i1, ptr %s.owned
  br i1 %t67, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t68 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t68)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define i1 @set_contains$s.str$tag.flat_map(%set$s.str$tag.flat_map %s.param, ptr %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem.owned = alloca i1
  %elem = alloca ptr
  store ptr %elem.param, ptr %elem
  store i1 false, ptr %elem.owned
  %t0 = load %set$s.str$tag.flat_map, ptr %s
  %t1 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %elem
  %t5 = call i1 @flat_map_contains$s.str(ptr %t3, ptr %t4)
  %t6 = load i1, ptr %elem.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load ptr, ptr %elem
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end0
drop.local.end0:
  %t8 = load i1, ptr %s.owned
  br i1 %t8, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t9 = load %set$s.str$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t9)
  br label %drop.local.end1
drop.local.end1:
  ret i1 %t5
}

define void @set_insert$s.str$tag.flat_map(%set$s.str$tag.flat_map %s.param, ptr %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem.owned = alloca i1
  %elem = alloca ptr
  store ptr %elem.param, ptr %elem
  store i1 false, ptr %elem.owned
  %t0 = load %set$s.str$tag.flat_map, ptr %s
  %t1 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %elem
  %t5 = call i1 @flat_map_insert_slot$s.str$s.i32(ptr %t3, ptr %t4, i32 0)
  %had_key.slot6 = alloca i1
  store i1 %t5, ptr %had_key.slot6
  %t7 = load i1, ptr %had_key.slot6
  %t8 = xor i1 %t7, true
  br i1 %t8, label %if.then0, label %if.else0
if.then0:
  %t9 = load %set$s.str$tag.flat_map, ptr %s
  %t10 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t9, ptr %t10
  %t11 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t10, i32 0, i32 0
  %t12 = load ptr, ptr %t11
  %t13 = call i32 @load_i32_at(ptr %t12, i32 0)
  %len.slot14 = alloca i32
  store i32 %t13, ptr %len.slot14
  %t15 = load %set$s.str$tag.flat_map, ptr %s
  %t16 = alloca %set$s.str$tag.flat_map
  store %set$s.str$tag.flat_map %t15, ptr %t16
  %t17 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t16, i32 0, i32 0
  %t18 = load ptr, ptr %t17
  %t19 = load i32, ptr %len.slot14
  %t20 = add i32 %t19, 1
  %t21 = call i32 @store_i32_at(ptr %t18, i32 0, i32 %t20)
  %inc.slot22 = alloca i32
  store i32 %t21, ptr %inc.slot22
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t23 = load i1, ptr %elem.owned
  br i1 %t23, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t24 = load ptr, ptr %elem
  call void @__noria.rt.drop_str(ptr %t24)
  br label %drop.local.end1
drop.local.end1:
  %t25 = load i1, ptr %s.owned
  br i1 %t25, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t26 = load %set$s.str$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.str$tag.flat_map(%set$s.str$tag.flat_map %t26)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define %set$s.str$tag.flat_map @set_new$s.str$tag.flat_map(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load ptr, ptr %sample
  %t3 = call i32 @type_size$s.str(ptr %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = call i32 @type_size$s.i32(i32 0)
  %v_size.slot6 = alloca i32
  store i32 %t5, ptr %v_size.slot6
  %t7 = load ptr, ptr %header.slot1
  %t8 = call i32 @store_i32_at(ptr %t7, i32 0, i32 0)
  %init_len.slot9 = alloca i32
  store i32 %t8, ptr %init_len.slot9
  %t10 = load ptr, ptr %header.slot1
  %t11 = load i32, ptr %k_size.slot4
  %t12 = call i32 @store_i32_at(ptr %t10, i32 1, i32 %t11)
  %init_key_size.slot13 = alloca i32
  store i32 %t12, ptr %init_key_size.slot13
  %t14 = load ptr, ptr %header.slot1
  %t15 = load i32, ptr %v_size.slot6
  %t16 = call i32 @store_i32_at(ptr %t14, i32 2, i32 %t15)
  %init_val_size.slot17 = alloca i32
  store i32 %t16, ptr %init_val_size.slot17
  %init_cap.slot18 = alloca i32
  store i32 8, ptr %init_cap.slot18
  %t19 = load ptr, ptr %header.slot1
  %t20 = load i32, ptr %init_cap.slot18
  %t21 = call i32 @store_i32_at(ptr %t19, i32 3, i32 %t20)
  %init_cap_store.slot22 = alloca i32
  store i32 %t21, ptr %init_cap_store.slot22
  %t23 = load i32, ptr %k_size.slot4
  %t24 = load i32, ptr %v_size.slot6
  %t25 = call i32 @slot_bytes(i32 %t23, i32 %t24)
  %stride.slot26 = alloca i32
  store i32 %t25, ptr %stride.slot26
  %t27 = load i32, ptr %init_cap.slot18
  %t28 = load i32, ptr %stride.slot26
  %t29 = mul i32 %t27, %t28
  %table_bytes.slot30 = alloca i32
  store i32 %t29, ptr %table_bytes.slot30
  %t31 = load i32, ptr %table_bytes.slot30
  %t32 = call ptr @alloc_bytes(i32 %t31)
  %table.slot33 = alloca ptr
  store ptr %t32, ptr %table.slot33
  %t34 = load ptr, ptr %table.slot33
  %t35 = load i32, ptr %init_cap.slot18
  %t36 = load i32, ptr %stride.slot26
  %t37 = call i32 @flat_map_init_table(ptr %t34, i32 %t35, i32 %t36)
  %init_table.slot38 = alloca i32
  store i32 %t37, ptr %init_table.slot38
  %t39 = load ptr, ptr %header.slot1
  %t40 = load ptr, ptr %table.slot33
  %t41 = call i32 @store_ptr_at(ptr %t39, i32 2, ptr %t40)
  %init_table_ptr.slot42 = alloca i32
  store i32 %t41, ptr %init_table_ptr.slot42
  %t43 = alloca %set$s.str$tag.flat_map
  %t44 = load ptr, ptr %header.slot1
  %t45 = getelementptr inbounds %set$s.str$tag.flat_map, ptr %t43, i32 0, i32 0
  store ptr %t44, ptr %t45
  %t46 = load %set$s.str$tag.flat_map, ptr %t43
  %t47 = load i1, ptr %sample.owned
  br i1 %t47, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t48 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t48)
  br label %drop.local.end0
drop.local.end0:
  ret %set$s.str$tag.flat_map %t46
}

define ptr @wrap$s.str(ptr %value.param) {
entry:
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %value
  %t1 = load i1, ptr %value.owned
  %return.result0 = alloca ptr
  br i1 %t1, label %return.move0, label %return.clone0
return.move0:
  store i1 false, ptr %value.owned
  store ptr %t0, ptr %return.result0
  br label %return.ready0
return.clone0:
  %t2 = call ptr @__noria.rt.clone_str(ptr %t0)
  store ptr %t2, ptr %return.result0
  br label %return.ready0
return.ready0:
  %t3 = load ptr, ptr %return.result0
  %t4 = load i1, ptr %value.owned
  br i1 %t4, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t5 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t5)
  br label %drop.local.end1
drop.local.end1:
  ret ptr %t3
}

define i32 @drop_at$s.str(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load ptr, ptr %t3
  call void @__noria.rt.drop_str(ptr %t4)
  ret i32 0
}

define i1 @flat_map_contains$s.str(ptr %header.param, ptr %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load ptr, ptr %header
  %t7 = call ptr @load_ptr_at(ptr %t6, i32 2)
  %table.slot8 = alloca ptr
  store ptr %t7, ptr %table.slot8
  %t9 = load i32, ptr %key_size.slot2
  %t10 = load ptr, ptr %header
  %t11 = call i32 @load_i32_at(ptr %t10, i32 2)
  %t12 = call i32 @slot_bytes(i32 %t9, i32 %t11)
  %stride.slot13 = alloca i32
  store i32 %t12, ptr %stride.slot13
  %t14 = load ptr, ptr %table.slot8
  %t15 = load i32, ptr %cap.slot5
  %t16 = load ptr, ptr %key
  %t17 = load i32, ptr %key_size.slot2
  %t18 = load i32, ptr %stride.slot13
  %t19 = call ptr @flat_map_find_slot$s.str(ptr %t14, i32 %t15, ptr %t16, i32 %t17, i32 %t18)
  %slot.slot20 = alloca ptr
  store ptr %t19, ptr %slot.slot20
  %t21 = load ptr, ptr %slot.slot20
  %t22 = call ptr @null_ptr()
  %t23 = call i1 @ptr_eq(ptr %t21, ptr %t22)
  %t24 = xor i1 %t23, true
  %t25 = load i1, ptr %key.owned
  br i1 %t25, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t26 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t24
}

define i32 @flat_map_drop_keys$s.str(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_status(ptr %t9)
  %st.slot11 = alloca i32
  store i32 %t10, ptr %st.slot11
  %t12 = load i32, ptr %st.slot11
  %t13 = call i32 @slot_occupied()
  %t14 = icmp eq i32 %t12, %t13
  br i1 %t14, label %if.then1, label %if.else1
if.then1:
  %t15 = load ptr, ptr %slot.slot8
  %t16 = load i32, ptr %key_size
  %t17 = call ptr @slot_key$s.str(ptr %t15, i32 %t16)
  %key.slot18 = alloca ptr
  %key.owned18 = alloca i1
  store ptr %t17, ptr %key.slot18
  store i1 true, ptr %key.owned18
  %t19 = load ptr, ptr %slot.slot8
  %t20 = call i32 @slot_key_offset()
  %t21 = call ptr @byte_offset(ptr %t19, i32 %t20)
  %key_ptr.slot22 = alloca ptr
  store ptr %t21, ptr %key_ptr.slot22
  %t23 = load ptr, ptr %key_ptr.slot22
  %t24 = load ptr, ptr %key.slot18
  %t25 = call i32 @drop_witness$s.str(ptr %t23, i32 0, ptr %t24)
  %drop_key.slot26 = alloca i32
  store i32 %t25, ptr %drop_key.slot26
  %t27 = load i1, ptr %key.owned18
  br i1 %t27, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t28 = load ptr, ptr %key.slot18
  call void @__noria.rt.drop_str(ptr %t28)
  br label %drop.local.end2
drop.local.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t29 = load i32, ptr %i.slot0
  %t30 = add i32 %t29, 1
  store i32 %t30, ptr %i.slot0
  br label %while.cond0
while.end0:
  %t31 = load ptr, ptr %table
  %t32 = call i32 @release_bytes(ptr %t31)
  %free0.slot33 = alloca i32
  store i32 %t32, ptr %free0.slot33
  ret i32 0
}

define i32 @flat_map_drop_table$s.str$s.str(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %val_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_status(ptr %t9)
  %st.slot11 = alloca i32
  store i32 %t10, ptr %st.slot11
  %t12 = load i32, ptr %st.slot11
  %t13 = call i32 @slot_occupied()
  %t14 = icmp eq i32 %t12, %t13
  br i1 %t14, label %if.then1, label %if.else1
if.then1:
  %t15 = load ptr, ptr %slot.slot8
  %t16 = load i32, ptr %key_size
  %t17 = call ptr @slot_key$s.str(ptr %t15, i32 %t16)
  %key.slot18 = alloca ptr
  %key.owned18 = alloca i1
  store ptr %t17, ptr %key.slot18
  store i1 true, ptr %key.owned18
  %t19 = load ptr, ptr %slot.slot8
  %t20 = call i32 @slot_key_offset()
  %t21 = call ptr @byte_offset(ptr %t19, i32 %t20)
  %key_ptr.slot22 = alloca ptr
  store ptr %t21, ptr %key_ptr.slot22
  %t23 = load ptr, ptr %key_ptr.slot22
  %t24 = load ptr, ptr %key.slot18
  %t25 = call i32 @drop_witness$s.str(ptr %t23, i32 0, ptr %t24)
  %drop_key.slot26 = alloca i32
  store i32 %t25, ptr %drop_key.slot26
  %t27 = load ptr, ptr %slot.slot8
  %t28 = load i32, ptr %key_size
  %t29 = load i32, ptr %val_size
  %t30 = call ptr @slot_value$s.str(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca ptr
  %value.owned31 = alloca i1
  store ptr %t30, ptr %value.slot31
  store i1 true, ptr %value.owned31
  %t32 = load ptr, ptr %slot.slot8
  %t33 = load i32, ptr %key_size
  %t34 = load i32, ptr %val_size
  %t35 = call i32 @slot_value_offset(i32 %t33, i32 %t34)
  %t36 = call ptr @byte_offset(ptr %t32, i32 %t35)
  %val_ptr.slot37 = alloca ptr
  store ptr %t36, ptr %val_ptr.slot37
  %t38 = load ptr, ptr %val_ptr.slot37
  %t39 = load ptr, ptr %value.slot31
  %t40 = call i32 @drop_witness$s.str(ptr %t38, i32 0, ptr %t39)
  %drop_val.slot41 = alloca i32
  store i32 %t40, ptr %drop_val.slot41
  %t42 = load i1, ptr %value.owned31
  br i1 %t42, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t43 = load ptr, ptr %value.slot31
  call void @__noria.rt.drop_str(ptr %t43)
  br label %drop.local.end2
drop.local.end2:
  %t44 = load i1, ptr %key.owned18
  br i1 %t44, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t45 = load ptr, ptr %key.slot18
  call void @__noria.rt.drop_str(ptr %t45)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t46 = load i32, ptr %i.slot0
  %t47 = add i32 %t46, 1
  store i32 %t47, ptr %i.slot0
  br label %while.cond0
while.end0:
  %t48 = load ptr, ptr %table
  %t49 = call i32 @release_bytes(ptr %t48)
  %free0.slot50 = alloca i32
  store i32 %t49, ptr %free0.slot50
  ret i32 0
}

define ptr @flat_map_get_slot$s.str(ptr %header.param, ptr %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load ptr, ptr %header
  %t7 = call ptr @load_ptr_at(ptr %t6, i32 2)
  %table.slot8 = alloca ptr
  store ptr %t7, ptr %table.slot8
  %t9 = load i32, ptr %key_size.slot2
  %t10 = load ptr, ptr %header
  %t11 = call i32 @load_i32_at(ptr %t10, i32 2)
  %t12 = call i32 @slot_bytes(i32 %t9, i32 %t11)
  %stride.slot13 = alloca i32
  store i32 %t12, ptr %stride.slot13
  %t14 = load ptr, ptr %table.slot8
  %t15 = load i32, ptr %cap.slot5
  %t16 = load ptr, ptr %key
  %t17 = load i32, ptr %key_size.slot2
  %t18 = load i32, ptr %stride.slot13
  %t19 = call ptr @flat_map_find_slot$s.str(ptr %t14, i32 %t15, ptr %t16, i32 %t17, i32 %t18)
  %t20 = load i1, ptr %key.owned
  br i1 %t20, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t21 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t21)
  br label %drop.local.end0
drop.local.end0:
  ret ptr %t19
}

define ptr @flat_map_get_value$s.str(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call ptr @slot_value$s.str(ptr %t0, i32 %t1, i32 %t2)
  ret ptr %t3
}

define i1 @flat_map_insert_slot$s.str$s.i32(ptr %header.param, ptr %key.param, i32 %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load i32, ptr %key_size.slot2
  %t7 = load i32, ptr %val_size.slot5
  %t8 = call i32 @slot_bytes(i32 %t6, i32 %t7)
  %stride.slot9 = alloca i32
  store i32 %t8, ptr %stride.slot9
  %t10 = load ptr, ptr %header
  %t11 = call i32 @flat_map_maybe_grow$s.str$s.i32(ptr %t10)
  %pregrow.slot12 = alloca i32
  store i32 %t11, ptr %pregrow.slot12
  %t13 = load ptr, ptr %header
  %t14 = call i32 @load_i32_at(ptr %t13, i32 3)
  %cap2.slot15 = alloca i32
  store i32 %t14, ptr %cap2.slot15
  %t16 = load ptr, ptr %header
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 2)
  %table2.slot18 = alloca ptr
  store ptr %t17, ptr %table2.slot18
  %t19 = load ptr, ptr %table2.slot18
  %t20 = load i32, ptr %cap2.slot15
  %t21 = load ptr, ptr %key
  %t22 = load i32, ptr %key_size.slot2
  %t23 = load i32, ptr %stride.slot9
  %t24 = call ptr @flat_map_find_insert_slot$s.str(ptr %t19, i32 %t20, ptr %t21, i32 %t22, i32 %t23)
  %slot.slot25 = alloca ptr
  store ptr %t24, ptr %slot.slot25
  %t26 = load ptr, ptr %slot.slot25
  %t27 = call ptr @null_ptr()
  %t28 = call i1 @ptr_eq(ptr %t26, ptr %t27)
  br i1 %t28, label %if.then0, label %if.else0
if.then0:
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.91, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t30 = load ptr, ptr %slot.slot25
  %t31 = call i32 @slot_status(ptr %t30)
  %st.slot32 = alloca i32
  store i32 %t31, ptr %st.slot32
  %t33 = load i32, ptr %st.slot32
  %t34 = call i32 @slot_occupied()
  %t35 = icmp eq i32 %t33, %t34
  %had_key.slot36 = alloca i1
  store i1 %t35, ptr %had_key.slot36
  %t37 = load i1, ptr %had_key.slot36
  br i1 %t37, label %if.then1, label %if.else1
if.then1:
  %t38 = load ptr, ptr %slot.slot25
  %t39 = load i32, ptr %key_size.slot2
  %t40 = call ptr @slot_key$s.str(ptr %t38, i32 %t39)
  %old_key.slot41 = alloca ptr
  %old_key.owned41 = alloca i1
  store ptr %t40, ptr %old_key.slot41
  store i1 true, ptr %old_key.owned41
  %t42 = load ptr, ptr %slot.slot25
  %t43 = call i32 @slot_key_offset()
  %t44 = call ptr @byte_offset(ptr %t42, i32 %t43)
  %key_ptr.slot45 = alloca ptr
  store ptr %t44, ptr %key_ptr.slot45
  %t46 = load ptr, ptr %key_ptr.slot45
  %t47 = load ptr, ptr %old_key.slot41
  %t48 = call i32 @drop_witness$s.str(ptr %t46, i32 0, ptr %t47)
  %drop_key.slot49 = alloca i32
  store i32 %t48, ptr %drop_key.slot49
  %t50 = load ptr, ptr %slot.slot25
  %t51 = load i32, ptr %key_size.slot2
  %t52 = load i32, ptr %val_size.slot5
  %t53 = call i32 @slot_value$s.i32(ptr %t50, i32 %t51, i32 %t52)
  %old_value.slot54 = alloca i32
  store i32 %t53, ptr %old_value.slot54
  %t55 = load ptr, ptr %slot.slot25
  %t56 = load i32, ptr %key_size.slot2
  %t57 = load i32, ptr %val_size.slot5
  %t58 = call i32 @slot_value_offset(i32 %t56, i32 %t57)
  %t59 = call ptr @byte_offset(ptr %t55, i32 %t58)
  %val_ptr.slot60 = alloca ptr
  store ptr %t59, ptr %val_ptr.slot60
  %t61 = load ptr, ptr %val_ptr.slot60
  %t62 = load i32, ptr %old_value.slot54
  %t63 = call i32 @drop_witness$s.i32(ptr %t61, i32 0, i32 %t62)
  %drop_val.slot64 = alloca i32
  store i32 %t63, ptr %drop_val.slot64
  %t65 = load i1, ptr %old_key.owned41
  br i1 %t65, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t66 = load ptr, ptr %old_key.slot41
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end2
drop.local.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t67 = load ptr, ptr %slot.slot25
  %t68 = call i32 @slot_occupied()
  %t69 = call i32 @set_slot_status(ptr %t67, i32 %t68)
  %mark.slot70 = alloca i32
  store i32 %t69, ptr %mark.slot70
  %t71 = load ptr, ptr %slot.slot25
  %t72 = load i32, ptr %key_size.slot2
  %t73 = load ptr, ptr %key
  %t74 = call i32 @set_slot_key$s.str(ptr %t71, i32 %t72, ptr %t73)
  %sk.slot75 = alloca i32
  store i32 %t74, ptr %sk.slot75
  %t76 = load ptr, ptr %slot.slot25
  %t77 = load i32, ptr %key_size.slot2
  %t78 = load i32, ptr %val_size.slot5
  %t79 = load i32, ptr %value
  %t80 = call i32 @set_slot_value$s.i32(ptr %t76, i32 %t77, i32 %t78, i32 %t79)
  %sv.slot81 = alloca i32
  store i32 %t80, ptr %sv.slot81
  %t82 = load i1, ptr %had_key.slot36
  %t83 = load i1, ptr %key.owned
  br i1 %t83, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t84 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t84)
  br label %drop.local.end3
drop.local.end3:
  ret i1 %t82
}

define i1 @flat_map_insert_slot$s.str$s.str(ptr %header.param, ptr %key.param, ptr %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load i32, ptr %key_size.slot2
  %t7 = load i32, ptr %val_size.slot5
  %t8 = call i32 @slot_bytes(i32 %t6, i32 %t7)
  %stride.slot9 = alloca i32
  store i32 %t8, ptr %stride.slot9
  %t10 = load ptr, ptr %header
  %t11 = call i32 @flat_map_maybe_grow$s.str$s.str(ptr %t10)
  %pregrow.slot12 = alloca i32
  store i32 %t11, ptr %pregrow.slot12
  %t13 = load ptr, ptr %header
  %t14 = call i32 @load_i32_at(ptr %t13, i32 3)
  %cap2.slot15 = alloca i32
  store i32 %t14, ptr %cap2.slot15
  %t16 = load ptr, ptr %header
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 2)
  %table2.slot18 = alloca ptr
  store ptr %t17, ptr %table2.slot18
  %t19 = load ptr, ptr %table2.slot18
  %t20 = load i32, ptr %cap2.slot15
  %t21 = load ptr, ptr %key
  %t22 = load i32, ptr %key_size.slot2
  %t23 = load i32, ptr %stride.slot9
  %t24 = call ptr @flat_map_find_insert_slot$s.str(ptr %t19, i32 %t20, ptr %t21, i32 %t22, i32 %t23)
  %slot.slot25 = alloca ptr
  store ptr %t24, ptr %slot.slot25
  %t26 = load ptr, ptr %slot.slot25
  %t27 = call ptr @null_ptr()
  %t28 = call i1 @ptr_eq(ptr %t26, ptr %t27)
  br i1 %t28, label %if.then0, label %if.else0
if.then0:
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.92, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t30 = load ptr, ptr %slot.slot25
  %t31 = call i32 @slot_status(ptr %t30)
  %st.slot32 = alloca i32
  store i32 %t31, ptr %st.slot32
  %t33 = load i32, ptr %st.slot32
  %t34 = call i32 @slot_occupied()
  %t35 = icmp eq i32 %t33, %t34
  %had_key.slot36 = alloca i1
  store i1 %t35, ptr %had_key.slot36
  %t37 = load i1, ptr %had_key.slot36
  br i1 %t37, label %if.then1, label %if.else1
if.then1:
  %t38 = load ptr, ptr %slot.slot25
  %t39 = load i32, ptr %key_size.slot2
  %t40 = call ptr @slot_key$s.str(ptr %t38, i32 %t39)
  %old_key.slot41 = alloca ptr
  %old_key.owned41 = alloca i1
  store ptr %t40, ptr %old_key.slot41
  store i1 true, ptr %old_key.owned41
  %t42 = load ptr, ptr %slot.slot25
  %t43 = call i32 @slot_key_offset()
  %t44 = call ptr @byte_offset(ptr %t42, i32 %t43)
  %key_ptr.slot45 = alloca ptr
  store ptr %t44, ptr %key_ptr.slot45
  %t46 = load ptr, ptr %key_ptr.slot45
  %t47 = load ptr, ptr %old_key.slot41
  %t48 = call i32 @drop_witness$s.str(ptr %t46, i32 0, ptr %t47)
  %drop_key.slot49 = alloca i32
  store i32 %t48, ptr %drop_key.slot49
  %t50 = load ptr, ptr %slot.slot25
  %t51 = load i32, ptr %key_size.slot2
  %t52 = load i32, ptr %val_size.slot5
  %t53 = call ptr @slot_value$s.str(ptr %t50, i32 %t51, i32 %t52)
  %old_value.slot54 = alloca ptr
  %old_value.owned54 = alloca i1
  store ptr %t53, ptr %old_value.slot54
  store i1 true, ptr %old_value.owned54
  %t55 = load ptr, ptr %slot.slot25
  %t56 = load i32, ptr %key_size.slot2
  %t57 = load i32, ptr %val_size.slot5
  %t58 = call i32 @slot_value_offset(i32 %t56, i32 %t57)
  %t59 = call ptr @byte_offset(ptr %t55, i32 %t58)
  %val_ptr.slot60 = alloca ptr
  store ptr %t59, ptr %val_ptr.slot60
  %t61 = load ptr, ptr %val_ptr.slot60
  %t62 = load ptr, ptr %old_value.slot54
  %t63 = call i32 @drop_witness$s.str(ptr %t61, i32 0, ptr %t62)
  %drop_val.slot64 = alloca i32
  store i32 %t63, ptr %drop_val.slot64
  %t65 = load i1, ptr %old_value.owned54
  br i1 %t65, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t66 = load ptr, ptr %old_value.slot54
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end2
drop.local.end2:
  %t67 = load i1, ptr %old_key.owned41
  br i1 %t67, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t68 = load ptr, ptr %old_key.slot41
  call void @__noria.rt.drop_str(ptr %t68)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t69 = load ptr, ptr %slot.slot25
  %t70 = call i32 @slot_occupied()
  %t71 = call i32 @set_slot_status(ptr %t69, i32 %t70)
  %mark.slot72 = alloca i32
  store i32 %t71, ptr %mark.slot72
  %t73 = load ptr, ptr %slot.slot25
  %t74 = load i32, ptr %key_size.slot2
  %t75 = load ptr, ptr %key
  %t76 = call i32 @set_slot_key$s.str(ptr %t73, i32 %t74, ptr %t75)
  %sk.slot77 = alloca i32
  store i32 %t76, ptr %sk.slot77
  %t78 = load ptr, ptr %slot.slot25
  %t79 = load i32, ptr %key_size.slot2
  %t80 = load i32, ptr %val_size.slot5
  %t81 = load ptr, ptr %value
  %t82 = call i32 @set_slot_value$s.str(ptr %t78, i32 %t79, i32 %t80, ptr %t81)
  %sv.slot83 = alloca i32
  store i32 %t82, ptr %sv.slot83
  %t84 = load i1, ptr %had_key.slot36
  %t85 = load i1, ptr %key.owned
  br i1 %t85, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t86 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t86)
  br label %drop.local.end4
drop.local.end4:
  %t87 = load i1, ptr %value.owned
  br i1 %t87, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t88 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t88)
  br label %drop.local.end5
drop.local.end5:
  ret i1 %t84
}

define ptr @load_at$s.str(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load ptr, ptr %t3
  %t5 = call ptr @__noria.rt.clone_str(ptr %t4)
  ret ptr %t5
}

define i32 @size_of$s.str() {
entry:
  %t0 = add i32 0, 8
  ret i32 %t0
}

define ptr @slot_key$s.str(ptr %slot.param, i32 %key_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @slot_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call ptr @load_at$s.str(ptr %t2, i32 0)
  ret ptr %t3
}

define ptr @slot_value$s.str(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = call ptr @load_at$s.str(ptr %t4, i32 0)
  ret ptr %t5
}

define i32 @store_at$s.str(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = call ptr @__noria.rt.clone_str(ptr %t2)
  %t4 = mul i32 %t1, 8
  %t5 = getelementptr i8, ptr %t0, i32 %t4
  %t6 = call ptr @__noria.rt.clone_str(ptr %t3)
  store ptr %t6, ptr %t5
  call void @__noria.rt.drop_str(ptr %t3)
  %t7 = load i1, ptr %value.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end0
drop.local.end0:
  ret i32 0
}

define i32 @type_size$s.i32(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.i32()
  ret i32 %t0
}

define i32 @type_size$s.str(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
  %t0 = call i32 @size_of$s.str()
  %t1 = load i1, ptr %sample.owned
  br i1 %t1, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t2 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t2)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t0
}

define i32 @drop_witness$s.i32(ptr %p.param, i32 %index.param, i32 %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness = alloca i32
  store i32 %witness.param, ptr %witness
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.i32(ptr %t0, i32 %t1)
  ret i32 %t2
}

define i32 @drop_witness$s.str(ptr %p.param, i32 %index.param, ptr %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness.owned = alloca i1
  %witness = alloca ptr
  store ptr %witness.param, ptr %witness
  store i1 false, ptr %witness.owned
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.str(ptr %t0, i32 %t1)
  %t3 = load i1, ptr %witness.owned
  br i1 %t3, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t4 = load ptr, ptr %witness
  call void @__noria.rt.drop_str(ptr %t4)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t2
}

define ptr @flat_map_find_insert_slot$s.str(ptr %table.param, i32 %cap.param, ptr %key.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load ptr, ptr %key
  %t1 = load i32, ptr %cap
  %t2 = call i32 @probe_index$s.str(ptr %t0, i32 %t1)
  %start.slot3 = alloca i32
  store i32 %t2, ptr %start.slot3
  %i.slot4 = alloca i32
  store i32 0, ptr %i.slot4
  %t5 = call ptr @null_ptr()
  %tomb.slot6 = alloca ptr
  store ptr %t5, ptr %tomb.slot6
  br label %while.cond0
while.cond0:
  %t7 = load i32, ptr %i.slot4
  %t8 = load i32, ptr %cap
  %t9 = icmp slt i32 %t7, %t8
  br i1 %t9, label %while.body0, label %while.end0
while.body0:
  %t10 = load i32, ptr %start.slot3
  %t11 = load i32, ptr %i.slot4
  %t12 = add i32 %t10, %t11
  %t13 = load i32, ptr %cap
  %t15 = icmp ne i32 %t13, 0
  br i1 %t15, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t16 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.93, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok1:
  %t17 = icmp eq i32 %t12, -2147483648
  %t18 = icmp eq i32 %t13, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t21 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.94, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok2:
  %t14 = srem i32 %t12, %t13
  %idx.slot22 = alloca i32
  store i32 %t14, ptr %idx.slot22
  %t23 = load ptr, ptr %table
  %t24 = load i32, ptr %idx.slot22
  %t25 = load i32, ptr %stride
  %t26 = call ptr @slot_at(ptr %t23, i32 %t24, i32 %t25)
  %slot.slot27 = alloca ptr
  store ptr %t26, ptr %slot.slot27
  %t28 = load ptr, ptr %slot.slot27
  %t29 = call i32 @slot_status(ptr %t28)
  %st.slot30 = alloca i32
  store i32 %t29, ptr %st.slot30
  %t31 = load i32, ptr %st.slot30
  %t32 = call i32 @slot_empty()
  %t33 = icmp eq i32 %t31, %t32
  br i1 %t33, label %if.then3, label %if.else3
if.then3:
  %t34 = load ptr, ptr %tomb.slot6
  %t35 = call ptr @null_ptr()
  %t36 = call i1 @ptr_eq(ptr %t34, ptr %t35)
  %t37 = xor i1 %t36, true
  br i1 %t37, label %if.then4, label %if.else4
if.then4:
  %t38 = load ptr, ptr %tomb.slot6
  %t39 = load i1, ptr %key.owned
  br i1 %t39, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t40 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t40)
  br label %drop.local.end5
drop.local.end5:
  ret ptr %t38
if.else4:
  br label %if.end4
if.end4:
  %t41 = load ptr, ptr %slot.slot27
  %t42 = load i1, ptr %key.owned
  br i1 %t42, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t43 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t43)
  br label %drop.local.end6
drop.local.end6:
  ret ptr %t41
if.else3:
  br label %if.end3
if.end3:
  %t44 = load i32, ptr %st.slot30
  %t45 = call i32 @slot_tombstone()
  %t46 = icmp eq i32 %t44, %t45
  br i1 %t46, label %if.then7, label %if.else7
if.then7:
  %t47 = load ptr, ptr %tomb.slot6
  %t48 = call ptr @null_ptr()
  %t49 = call i1 @ptr_eq(ptr %t47, ptr %t48)
  br i1 %t49, label %if.then8, label %if.else8
if.then8:
  %t50 = load ptr, ptr %slot.slot27
  store ptr %t50, ptr %tomb.slot6
  br label %if.end8
if.else8:
  br label %if.end8
if.end8:
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  %t51 = load i32, ptr %st.slot30
  %t52 = call i32 @slot_occupied()
  %t53 = icmp eq i32 %t51, %t52
  br i1 %t53, label %if.then9, label %if.else9
if.then9:
  %t54 = load ptr, ptr %slot.slot27
  %t55 = load i32, ptr %key_size
  %t56 = call ptr @slot_key$s.str(ptr %t54, i32 %t55)
  %sk.slot57 = alloca ptr
  %sk.owned57 = alloca i1
  store ptr %t56, ptr %sk.slot57
  store i1 true, ptr %sk.owned57
  %t58 = load ptr, ptr %sk.slot57
  %t59 = load ptr, ptr %key
  %t61 = call i32 @strcmp(ptr %t58, ptr %t59)
  %t60 = icmp eq i32 %t61, 0
  br i1 %t60, label %if.then10, label %if.else10
if.then10:
  %t62 = load ptr, ptr %slot.slot27
  %t63 = load i1, ptr %sk.owned57
  br i1 %t63, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t64 = load ptr, ptr %sk.slot57
  call void @__noria.rt.drop_str(ptr %t64)
  br label %drop.local.end11
drop.local.end11:
  %t65 = load i1, ptr %key.owned
  br i1 %t65, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t66 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end12
drop.local.end12:
  ret ptr %t62
if.else10:
  br label %if.end10
if.end10:
  %t67 = load i1, ptr %sk.owned57
  br i1 %t67, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t68 = load ptr, ptr %sk.slot57
  call void @__noria.rt.drop_str(ptr %t68)
  br label %drop.local.end13
drop.local.end13:
  br label %if.end9
if.else9:
  br label %if.end9
if.end9:
  %t69 = load i32, ptr %i.slot4
  %t70 = add i32 %t69, 1
  store i32 %t70, ptr %i.slot4
  br label %while.cond0
while.end0:
  %t71 = load ptr, ptr %tomb.slot6
  %t72 = call ptr @null_ptr()
  %t73 = call i1 @ptr_eq(ptr %t71, ptr %t72)
  %t74 = xor i1 %t73, true
  br i1 %t74, label %if.then14, label %if.else14
if.then14:
  %t75 = load ptr, ptr %tomb.slot6
  %t76 = load i1, ptr %key.owned
  br i1 %t76, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t77 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t77)
  br label %drop.local.end15
drop.local.end15:
  ret ptr %t75
if.else14:
  br label %if.end14
if.end14:
  %t78 = call ptr @null_ptr()
  %t79 = load i1, ptr %key.owned
  br i1 %t79, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t80 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t80)
  br label %drop.local.end16
drop.local.end16:
  ret ptr %t78
}

define ptr @flat_map_find_slot$s.str(ptr %table.param, i32 %cap.param, ptr %key.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load ptr, ptr %key
  %t1 = load i32, ptr %cap
  %t2 = call i32 @probe_index$s.str(ptr %t0, i32 %t1)
  %start.slot3 = alloca i32
  store i32 %t2, ptr %start.slot3
  %i.slot4 = alloca i32
  store i32 0, ptr %i.slot4
  br label %while.cond0
while.cond0:
  %t5 = load i32, ptr %i.slot4
  %t6 = load i32, ptr %cap
  %t7 = icmp slt i32 %t5, %t6
  br i1 %t7, label %while.body0, label %while.end0
while.body0:
  %t8 = load i32, ptr %start.slot3
  %t9 = load i32, ptr %i.slot4
  %t10 = add i32 %t8, %t9
  %t11 = load i32, ptr %cap
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.95, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok1:
  %t15 = icmp eq i32 %t10, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t19 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.96, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok2:
  %t12 = srem i32 %t10, %t11
  %idx.slot20 = alloca i32
  store i32 %t12, ptr %idx.slot20
  %t21 = load ptr, ptr %table
  %t22 = load i32, ptr %idx.slot20
  %t23 = load i32, ptr %stride
  %t24 = call ptr @slot_at(ptr %t21, i32 %t22, i32 %t23)
  %slot.slot25 = alloca ptr
  store ptr %t24, ptr %slot.slot25
  %t26 = load ptr, ptr %slot.slot25
  %t27 = call i32 @slot_status(ptr %t26)
  %st.slot28 = alloca i32
  store i32 %t27, ptr %st.slot28
  %t29 = load i32, ptr %st.slot28
  %t30 = call i32 @slot_empty()
  %t31 = icmp eq i32 %t29, %t30
  br i1 %t31, label %if.then3, label %if.else3
if.then3:
  %t32 = call ptr @null_ptr()
  %t33 = load i1, ptr %key.owned
  br i1 %t33, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t34 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t34)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t32
if.else3:
  br label %if.end3
if.end3:
  %t35 = load i32, ptr %st.slot28
  %t36 = call i32 @slot_occupied()
  %t37 = icmp eq i32 %t35, %t36
  br i1 %t37, label %if.then5, label %if.else5
if.then5:
  %t38 = load ptr, ptr %slot.slot25
  %t39 = load i32, ptr %key_size
  %t40 = call ptr @slot_key$s.str(ptr %t38, i32 %t39)
  %sk.slot41 = alloca ptr
  %sk.owned41 = alloca i1
  store ptr %t40, ptr %sk.slot41
  store i1 true, ptr %sk.owned41
  %t42 = load ptr, ptr %sk.slot41
  %t43 = load ptr, ptr %key
  %t45 = call i32 @strcmp(ptr %t42, ptr %t43)
  %t44 = icmp eq i32 %t45, 0
  br i1 %t44, label %if.then6, label %if.else6
if.then6:
  %t46 = load ptr, ptr %slot.slot25
  %t47 = load i1, ptr %sk.owned41
  br i1 %t47, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t48 = load ptr, ptr %sk.slot41
  call void @__noria.rt.drop_str(ptr %t48)
  br label %drop.local.end7
drop.local.end7:
  %t49 = load i1, ptr %key.owned
  br i1 %t49, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t50 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t50)
  br label %drop.local.end8
drop.local.end8:
  ret ptr %t46
if.else6:
  br label %if.end6
if.end6:
  %t51 = load i1, ptr %sk.owned41
  br i1 %t51, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t52 = load ptr, ptr %sk.slot41
  call void @__noria.rt.drop_str(ptr %t52)
  br label %drop.local.end9
drop.local.end9:
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t53 = load i32, ptr %i.slot4
  %t54 = add i32 %t53, 1
  store i32 %t54, ptr %i.slot4
  br label %while.cond0
while.end0:
  %t55 = call ptr @null_ptr()
  %t56 = load i1, ptr %key.owned
  br i1 %t56, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t57 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t57)
  br label %drop.local.end10
drop.local.end10:
  ret ptr %t55
}

define i32 @flat_map_maybe_grow$s.str$s.i32(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load i32, ptr %cap.slot5
  %t7 = mul i32 %t6, 3
  %t9 = icmp ne i32 4, 0
  br i1 %t9, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.97, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.98, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.overflow.ok1:
  %t8 = sdiv i32 %t7, 4
  %threshold.slot16 = alloca i32
  store i32 %t8, ptr %threshold.slot16
  %t17 = load i32, ptr %len.slot2
  %t18 = load i32, ptr %threshold.slot16
  %t19 = icmp sge i32 %t17, %t18
  br i1 %t19, label %if.then2, label %if.else2
if.then2:
  %t20 = load i32, ptr %cap.slot5
  %t21 = mul i32 %t20, 2
  %new_cap.slot22 = alloca i32
  store i32 %t21, ptr %new_cap.slot22
  %t23 = load ptr, ptr %header
  %t24 = load i32, ptr %new_cap.slot22
  %t25 = call i32 @flat_map_rehash$s.str$s.i32(ptr %t23, i32 %t24)
  %grow.slot26 = alloca i32
  store i32 %t25, ptr %grow.slot26
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  ret i32 0
}

define i32 @flat_map_maybe_grow$s.str$s.str(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load i32, ptr %cap.slot5
  %t7 = mul i32 %t6, 3
  %t9 = icmp ne i32 4, 0
  br i1 %t9, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.99, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.100, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.overflow.ok1:
  %t8 = sdiv i32 %t7, 4
  %threshold.slot16 = alloca i32
  store i32 %t8, ptr %threshold.slot16
  %t17 = load i32, ptr %len.slot2
  %t18 = load i32, ptr %threshold.slot16
  %t19 = icmp sge i32 %t17, %t18
  br i1 %t19, label %if.then2, label %if.else2
if.then2:
  %t20 = load i32, ptr %cap.slot5
  %t21 = mul i32 %t20, 2
  %new_cap.slot22 = alloca i32
  store i32 %t21, ptr %new_cap.slot22
  %t23 = load ptr, ptr %header
  %t24 = load i32, ptr %new_cap.slot22
  %t25 = call i32 @flat_map_rehash$s.str$s.str(ptr %t23, i32 %t24)
  %grow.slot26 = alloca i32
  store i32 %t25, ptr %grow.slot26
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  ret i32 0
}

define i32 @set_slot_key$s.str(ptr %slot.param, i32 %key_size.param, ptr %key.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @slot_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = load ptr, ptr %key
  %t4 = call i32 @store_at$s.str(ptr %t2, i32 0, ptr %t3)
  %t5 = load i1, ptr %key.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define i32 @set_slot_value$s.i32(ptr %slot.param, i32 %key_size.param, i32 %val_size.param, i32 %value.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load i32, ptr %value
  %t6 = call i32 @store_at$s.i32(ptr %t4, i32 0, i32 %t5)
  ret i32 %t6
}

define i32 @set_slot_value$s.str(ptr %slot.param, i32 %key_size.param, i32 %val_size.param, ptr %value.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load ptr, ptr %value
  %t6 = call i32 @store_at$s.str(ptr %t4, i32 0, ptr %t5)
  %t7 = load i1, ptr %value.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t6
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @slot_value$s.i32(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = call i32 @load_at$s.i32(ptr %t4, i32 0)
  ret i32 %t5
}

define i32 @drop_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
}

define i32 @flat_map_rehash$s.str$s.i32(ptr %header.param, i32 %new_cap.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %new_cap = alloca i32
  store i32 %new_cap.param, ptr %new_cap
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %header
  %t7 = call i32 @load_i32_at(ptr %t6, i32 3)
  %old_cap.slot8 = alloca i32
  store i32 %t7, ptr %old_cap.slot8
  %t9 = load ptr, ptr %header
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %old_table.slot11 = alloca ptr
  store ptr %t10, ptr %old_table.slot11
  %t12 = load i32, ptr %key_size.slot2
  %t13 = load i32, ptr %val_size.slot5
  %t14 = call i32 @slot_bytes(i32 %t12, i32 %t13)
  %stride.slot15 = alloca i32
  store i32 %t14, ptr %stride.slot15
  %t16 = load i32, ptr %new_cap
  %t17 = load i32, ptr %stride.slot15
  %t18 = mul i32 %t16, %t17
  %new_bytes.slot19 = alloca i32
  store i32 %t18, ptr %new_bytes.slot19
  %t20 = load i32, ptr %new_bytes.slot19
  %t21 = call ptr @alloc_bytes(i32 %t20)
  %new_table.slot22 = alloca ptr
  store ptr %t21, ptr %new_table.slot22
  %t23 = load ptr, ptr %new_table.slot22
  %t24 = load i32, ptr %new_cap
  %t25 = load i32, ptr %stride.slot15
  %t26 = call i32 @flat_map_init_table(ptr %t23, i32 %t24, i32 %t25)
  %init0.slot27 = alloca i32
  store i32 %t26, ptr %init0.slot27
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond0
while.cond0:
  %t29 = load i32, ptr %i.slot28
  %t30 = load i32, ptr %old_cap.slot8
  %t31 = icmp slt i32 %t29, %t30
  br i1 %t31, label %while.body0, label %while.end0
while.body0:
  %t32 = load ptr, ptr %old_table.slot11
  %t33 = load i32, ptr %i.slot28
  %t34 = load i32, ptr %stride.slot15
  %t35 = call ptr @slot_at(ptr %t32, i32 %t33, i32 %t34)
  %old_slot.slot36 = alloca ptr
  store ptr %t35, ptr %old_slot.slot36
  %t37 = load ptr, ptr %old_slot.slot36
  %t38 = call i32 @slot_status(ptr %t37)
  %st.slot39 = alloca i32
  store i32 %t38, ptr %st.slot39
  %t40 = load i32, ptr %st.slot39
  %t41 = call i32 @slot_occupied()
  %t42 = icmp eq i32 %t40, %t41
  br i1 %t42, label %if.then1, label %if.else1
if.then1:
  %t43 = load ptr, ptr %old_slot.slot36
  %t44 = load i32, ptr %key_size.slot2
  %t45 = call ptr @slot_key$s.str(ptr %t43, i32 %t44)
  %key.slot46 = alloca ptr
  %key.owned46 = alloca i1
  store ptr %t45, ptr %key.slot46
  store i1 true, ptr %key.owned46
  %t47 = load ptr, ptr %old_slot.slot36
  %t48 = load i32, ptr %key_size.slot2
  %t49 = load i32, ptr %val_size.slot5
  %t50 = call i32 @slot_value$s.i32(ptr %t47, i32 %t48, i32 %t49)
  %value.slot51 = alloca i32
  store i32 %t50, ptr %value.slot51
  %t52 = load ptr, ptr %new_table.slot22
  %t53 = load i32, ptr %new_cap
  %t54 = load ptr, ptr %key.slot46
  %t55 = load i32, ptr %key_size.slot2
  %t56 = load i32, ptr %stride.slot15
  %t57 = call ptr @flat_map_find_insert_slot$s.str(ptr %t52, i32 %t53, ptr %t54, i32 %t55, i32 %t56)
  %target.slot58 = alloca ptr
  store ptr %t57, ptr %target.slot58
  %t59 = load ptr, ptr %target.slot58
  %t60 = call ptr @null_ptr()
  %t61 = call i1 @ptr_eq(ptr %t59, ptr %t60)
  br i1 %t61, label %if.then2, label %if.else2
if.then2:
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.101, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t62)
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t63 = load ptr, ptr %target.slot58
  %t64 = call i32 @slot_occupied()
  %t65 = call i32 @set_slot_status(ptr %t63, i32 %t64)
  %mark.slot66 = alloca i32
  store i32 %t65, ptr %mark.slot66
  %t67 = load ptr, ptr %target.slot58
  %t68 = load i32, ptr %key_size.slot2
  %t69 = load ptr, ptr %key.slot46
  %t70 = call i32 @set_slot_key$s.str(ptr %t67, i32 %t68, ptr %t69)
  %sk.slot71 = alloca i32
  store i32 %t70, ptr %sk.slot71
  %t72 = load ptr, ptr %target.slot58
  %t73 = load i32, ptr %key_size.slot2
  %t74 = load i32, ptr %val_size.slot5
  %t75 = load i32, ptr %value.slot51
  %t76 = call i32 @set_slot_value$s.i32(ptr %t72, i32 %t73, i32 %t74, i32 %t75)
  %sv.slot77 = alloca i32
  store i32 %t76, ptr %sv.slot77
  %t78 = load i1, ptr %key.owned46
  br i1 %t78, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t79 = load ptr, ptr %key.slot46
  call void @__noria.rt.drop_str(ptr %t79)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t80 = load i32, ptr %i.slot28
  %t81 = add i32 %t80, 1
  store i32 %t81, ptr %i.slot28
  br label %while.cond0
while.end0:
  %t82 = load ptr, ptr %old_table.slot11
  %t83 = load i32, ptr %old_cap.slot8
  %t84 = load i32, ptr %key_size.slot2
  %t85 = load i32, ptr %val_size.slot5
  %t86 = load i32, ptr %stride.slot15
  %t87 = call i32 @flat_map_drop_table$s.str$s.i32(ptr %t82, i32 %t83, i32 %t84, i32 %t85, i32 %t86)
  %free0.slot88 = alloca i32
  store i32 %t87, ptr %free0.slot88
  %t89 = load ptr, ptr %header
  %t90 = load ptr, ptr %new_table.slot22
  %t91 = call i32 @store_ptr_at(ptr %t89, i32 2, ptr %t90)
  %patch_table.slot92 = alloca i32
  store i32 %t91, ptr %patch_table.slot92
  %t93 = load ptr, ptr %header
  %t94 = load i32, ptr %new_cap
  %t95 = call i32 @store_i32_at(ptr %t93, i32 3, i32 %t94)
  %patch_cap.slot96 = alloca i32
  store i32 %t95, ptr %patch_cap.slot96
  ret i32 0
}

define i32 @flat_map_rehash$s.str$s.str(ptr %header.param, i32 %new_cap.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %new_cap = alloca i32
  store i32 %new_cap.param, ptr %new_cap
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %header
  %t7 = call i32 @load_i32_at(ptr %t6, i32 3)
  %old_cap.slot8 = alloca i32
  store i32 %t7, ptr %old_cap.slot8
  %t9 = load ptr, ptr %header
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %old_table.slot11 = alloca ptr
  store ptr %t10, ptr %old_table.slot11
  %t12 = load i32, ptr %key_size.slot2
  %t13 = load i32, ptr %val_size.slot5
  %t14 = call i32 @slot_bytes(i32 %t12, i32 %t13)
  %stride.slot15 = alloca i32
  store i32 %t14, ptr %stride.slot15
  %t16 = load i32, ptr %new_cap
  %t17 = load i32, ptr %stride.slot15
  %t18 = mul i32 %t16, %t17
  %new_bytes.slot19 = alloca i32
  store i32 %t18, ptr %new_bytes.slot19
  %t20 = load i32, ptr %new_bytes.slot19
  %t21 = call ptr @alloc_bytes(i32 %t20)
  %new_table.slot22 = alloca ptr
  store ptr %t21, ptr %new_table.slot22
  %t23 = load ptr, ptr %new_table.slot22
  %t24 = load i32, ptr %new_cap
  %t25 = load i32, ptr %stride.slot15
  %t26 = call i32 @flat_map_init_table(ptr %t23, i32 %t24, i32 %t25)
  %init0.slot27 = alloca i32
  store i32 %t26, ptr %init0.slot27
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond0
while.cond0:
  %t29 = load i32, ptr %i.slot28
  %t30 = load i32, ptr %old_cap.slot8
  %t31 = icmp slt i32 %t29, %t30
  br i1 %t31, label %while.body0, label %while.end0
while.body0:
  %t32 = load ptr, ptr %old_table.slot11
  %t33 = load i32, ptr %i.slot28
  %t34 = load i32, ptr %stride.slot15
  %t35 = call ptr @slot_at(ptr %t32, i32 %t33, i32 %t34)
  %old_slot.slot36 = alloca ptr
  store ptr %t35, ptr %old_slot.slot36
  %t37 = load ptr, ptr %old_slot.slot36
  %t38 = call i32 @slot_status(ptr %t37)
  %st.slot39 = alloca i32
  store i32 %t38, ptr %st.slot39
  %t40 = load i32, ptr %st.slot39
  %t41 = call i32 @slot_occupied()
  %t42 = icmp eq i32 %t40, %t41
  br i1 %t42, label %if.then1, label %if.else1
if.then1:
  %t43 = load ptr, ptr %old_slot.slot36
  %t44 = load i32, ptr %key_size.slot2
  %t45 = call ptr @slot_key$s.str(ptr %t43, i32 %t44)
  %key.slot46 = alloca ptr
  %key.owned46 = alloca i1
  store ptr %t45, ptr %key.slot46
  store i1 true, ptr %key.owned46
  %t47 = load ptr, ptr %old_slot.slot36
  %t48 = load i32, ptr %key_size.slot2
  %t49 = load i32, ptr %val_size.slot5
  %t50 = call ptr @slot_value$s.str(ptr %t47, i32 %t48, i32 %t49)
  %value.slot51 = alloca ptr
  %value.owned51 = alloca i1
  store ptr %t50, ptr %value.slot51
  store i1 true, ptr %value.owned51
  %t52 = load ptr, ptr %new_table.slot22
  %t53 = load i32, ptr %new_cap
  %t54 = load ptr, ptr %key.slot46
  %t55 = load i32, ptr %key_size.slot2
  %t56 = load i32, ptr %stride.slot15
  %t57 = call ptr @flat_map_find_insert_slot$s.str(ptr %t52, i32 %t53, ptr %t54, i32 %t55, i32 %t56)
  %target.slot58 = alloca ptr
  store ptr %t57, ptr %target.slot58
  %t59 = load ptr, ptr %target.slot58
  %t60 = call ptr @null_ptr()
  %t61 = call i1 @ptr_eq(ptr %t59, ptr %t60)
  br i1 %t61, label %if.then2, label %if.else2
if.then2:
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.102, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t62)
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t63 = load ptr, ptr %target.slot58
  %t64 = call i32 @slot_occupied()
  %t65 = call i32 @set_slot_status(ptr %t63, i32 %t64)
  %mark.slot66 = alloca i32
  store i32 %t65, ptr %mark.slot66
  %t67 = load ptr, ptr %target.slot58
  %t68 = load i32, ptr %key_size.slot2
  %t69 = load ptr, ptr %key.slot46
  %t70 = call i32 @set_slot_key$s.str(ptr %t67, i32 %t68, ptr %t69)
  %sk.slot71 = alloca i32
  store i32 %t70, ptr %sk.slot71
  %t72 = load ptr, ptr %target.slot58
  %t73 = load i32, ptr %key_size.slot2
  %t74 = load i32, ptr %val_size.slot5
  %t75 = load ptr, ptr %value.slot51
  %t76 = call i32 @set_slot_value$s.str(ptr %t72, i32 %t73, i32 %t74, ptr %t75)
  %sv.slot77 = alloca i32
  store i32 %t76, ptr %sv.slot77
  %t78 = load i1, ptr %value.owned51
  br i1 %t78, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t79 = load ptr, ptr %value.slot51
  call void @__noria.rt.drop_str(ptr %t79)
  br label %drop.local.end3
drop.local.end3:
  %t80 = load i1, ptr %key.owned46
  br i1 %t80, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t81 = load ptr, ptr %key.slot46
  call void @__noria.rt.drop_str(ptr %t81)
  br label %drop.local.end4
drop.local.end4:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t82 = load i32, ptr %i.slot28
  %t83 = add i32 %t82, 1
  store i32 %t83, ptr %i.slot28
  br label %while.cond0
while.end0:
  %t84 = load ptr, ptr %old_table.slot11
  %t85 = load i32, ptr %old_cap.slot8
  %t86 = load i32, ptr %key_size.slot2
  %t87 = load i32, ptr %val_size.slot5
  %t88 = load i32, ptr %stride.slot15
  %t89 = call i32 @flat_map_drop_table$s.str$s.str(ptr %t84, i32 %t85, i32 %t86, i32 %t87, i32 %t88)
  %free0.slot90 = alloca i32
  store i32 %t89, ptr %free0.slot90
  %t91 = load ptr, ptr %header
  %t92 = load ptr, ptr %new_table.slot22
  %t93 = call i32 @store_ptr_at(ptr %t91, i32 2, ptr %t92)
  %patch_table.slot94 = alloca i32
  store i32 %t93, ptr %patch_table.slot94
  %t95 = load ptr, ptr %header
  %t96 = load i32, ptr %new_cap
  %t97 = call i32 @store_i32_at(ptr %t95, i32 3, i32 %t96)
  %patch_cap.slot98 = alloca i32
  store i32 %t97, ptr %patch_cap.slot98
  ret i32 0
}

define i32 @load_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define i32 @probe_index$s.str(ptr %key.param, i32 %cap.param) {
entry:
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %t0 = load ptr, ptr %key
  %t1 = call i32 @hash_of$s.str(ptr %t0)
  %h.slot2 = alloca i32
  store i32 %t1, ptr %h.slot2
  %t3 = load i32, ptr %h.slot2
  %t4 = icmp slt i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = load i32, ptr %h.slot2
  %t6 = sub i32 0, %t5
  store i32 %t6, ptr %h.slot2
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t7 = load i32, ptr %h.slot2
  %t8 = load i32, ptr %cap
  %t10 = icmp ne i32 %t8, 0
  br i1 %t10, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t11 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.103, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.divisor.ok1:
  %t12 = icmp eq i32 %t7, -2147483648
  %t13 = icmp eq i32 %t8, -1
  %t14 = and i1 %t12, %t13
  %t15 = xor i1 %t14, true
  br i1 %t15, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t16 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.104, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.overflow.ok2:
  %t9 = srem i32 %t7, %t8
  %t17 = load i1, ptr %key.owned
  br i1 %t17, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t18 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t9
}

define i32 @store_at$s.i32(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

define i32 @flat_map_drop_table$s.str$s.i32(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %val_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_status(ptr %t9)
  %st.slot11 = alloca i32
  store i32 %t10, ptr %st.slot11
  %t12 = load i32, ptr %st.slot11
  %t13 = call i32 @slot_occupied()
  %t14 = icmp eq i32 %t12, %t13
  br i1 %t14, label %if.then1, label %if.else1
if.then1:
  %t15 = load ptr, ptr %slot.slot8
  %t16 = load i32, ptr %key_size
  %t17 = call ptr @slot_key$s.str(ptr %t15, i32 %t16)
  %key.slot18 = alloca ptr
  %key.owned18 = alloca i1
  store ptr %t17, ptr %key.slot18
  store i1 true, ptr %key.owned18
  %t19 = load ptr, ptr %slot.slot8
  %t20 = call i32 @slot_key_offset()
  %t21 = call ptr @byte_offset(ptr %t19, i32 %t20)
  %key_ptr.slot22 = alloca ptr
  store ptr %t21, ptr %key_ptr.slot22
  %t23 = load ptr, ptr %key_ptr.slot22
  %t24 = load ptr, ptr %key.slot18
  %t25 = call i32 @drop_witness$s.str(ptr %t23, i32 0, ptr %t24)
  %drop_key.slot26 = alloca i32
  store i32 %t25, ptr %drop_key.slot26
  %t27 = load ptr, ptr %slot.slot8
  %t28 = load i32, ptr %key_size
  %t29 = load i32, ptr %val_size
  %t30 = call i32 @slot_value$s.i32(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca i32
  store i32 %t30, ptr %value.slot31
  %t32 = load ptr, ptr %slot.slot8
  %t33 = load i32, ptr %key_size
  %t34 = load i32, ptr %val_size
  %t35 = call i32 @slot_value_offset(i32 %t33, i32 %t34)
  %t36 = call ptr @byte_offset(ptr %t32, i32 %t35)
  %val_ptr.slot37 = alloca ptr
  store ptr %t36, ptr %val_ptr.slot37
  %t38 = load ptr, ptr %val_ptr.slot37
  %t39 = load i32, ptr %value.slot31
  %t40 = call i32 @drop_witness$s.i32(ptr %t38, i32 0, i32 %t39)
  %drop_val.slot41 = alloca i32
  store i32 %t40, ptr %drop_val.slot41
  %t42 = load i1, ptr %key.owned18
  br i1 %t42, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t43 = load ptr, ptr %key.slot18
  call void @__noria.rt.drop_str(ptr %t43)
  br label %drop.local.end2
drop.local.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t44 = load i32, ptr %i.slot0
  %t45 = add i32 %t44, 1
  store i32 %t45, ptr %i.slot0
  br label %while.cond0
while.end0:
  %t46 = load ptr, ptr %table
  %t47 = call i32 @release_bytes(ptr %t46)
  %free0.slot48 = alloca i32
  store i32 %t47, ptr %free0.slot48
  ret i32 0
}

define i32 @hash_of$s.str(ptr %key.param) {
entry:
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %key
  %t1 = call i32 @noria_hash_str(ptr %t0)
  %t2 = load i1, ptr %key.owned
  br i1 %t2, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t3 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t3)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t1
}

