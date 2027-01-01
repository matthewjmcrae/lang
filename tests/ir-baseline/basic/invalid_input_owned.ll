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

@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [7 x i8] } { i32 -1, [7 x i8] c"hello \00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.6 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"!\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [7 x i8] } { i32 -1, [7 x i8] c"nobody\00" }
@.str.9 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"ada\00" }
@.str.10 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.11 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.12 = private unnamed_addr constant { i32, [12 x i8] } { i32 -1, [12 x i8] c"no greeting\00" }
@.str.13 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"no pair\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"left\00" }
@.str.17 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"right\00" }
@.str.18 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"neither\00" }
@.str.19 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
define { i1, ptr } @greeting(ptr %name.param) {
entry:
  %name.owned = alloca i1
  %name = alloca ptr
  store ptr %name.param, ptr %name
  store i1 false, ptr %name.owned
  %t0 = load ptr, ptr %name
  %t1 = call i64 @strlen(ptr %t0)
  %t2 = trunc i64 %t1 to i32
  %t3 = icmp eq i32 %t2, 0
  br i1 %t3, label %if.then0, label %if.else0
if.then0:
  %t4 = load i1, ptr %name.owned
  br i1 %t4, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t5 = load ptr, ptr %name
  call void @__noria.rt.drop_str(ptr %t5)
  br label %drop.local.end1
drop.local.end1:
  %t6 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.0, i32 0, i32 1
  %t7 = insertvalue { i1, ptr } poison, i1 true, 0
  %t8 = insertvalue { i1, ptr } %t7, ptr %t6, 1
  ret { i1, ptr } %t8
if.else0:
  br label %if.end0
if.end0:
  %t9 = getelementptr inbounds { i32, [7 x i8] }, ptr @.str.1, i32 0, i32 1
  %t10 = load ptr, ptr %name
  %t11 = call i64 @strlen(ptr %t9)
  %t12 = call i64 @strlen(ptr %t10)
  %t13 = add i64 %t11, %t12
  %t14 = add i64 %t13, 1
  %t15 = add i64 %t14, 4
  %t16 = call ptr @malloc(i64 %t15)
  %t17 = icmp ne ptr %t16, null
  br i1 %t17, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t18 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t18)
  unreachable
alloc.ok2:
  store i32 1, ptr %t16
  %t19 = getelementptr i8, ptr %t16, i64 4
  call ptr @strcpy(ptr %t19, ptr %t9)
  call ptr @strcat(ptr %t19, ptr %t10)
  %t20 = load i1, ptr %name.owned
  br i1 %t20, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t21 = load ptr, ptr %name
  call void @__noria.rt.drop_str(ptr %t21)
  br label %drop.local.end3
drop.local.end3:
  %t22 = insertvalue { i1, ptr } poison, i1 false, 0
  %t23 = insertvalue { i1, ptr } %t22, ptr %t19, 1
  ret { i1, ptr } %t23
}

define { i1, ptr } @pair_of(i32 %value.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load i32, ptr %value
  %t1 = icmp slt i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  %t2 = call ptr @malloc(i64 8)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok1:
  store i64 0, ptr %t2
  %t5 = insertvalue { i1, ptr } poison, i1 true, 0
  %t6 = insertvalue { i1, ptr } %t5, ptr %t2, 1
  ret { i1, ptr } %t6
if.else0:
  br label %if.end0
if.end0:
  %t7 = load i32, ptr %value
  %t8 = load i32, ptr %value
  %t9 = call ptr @malloc(i64 16)
  %t10 = icmp ne ptr %t9, null
  br i1 %t10, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t11 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
alloc.ok2:
  store i64 2, ptr %t9
  %t12 = getelementptr inbounds i8, ptr %t9, i64 8
  %t13 = mul i32 0, 4
  %t14 = getelementptr i8, ptr %t12, i32 %t13
  store i32 %t7, ptr %t14
  %t15 = mul i32 1, 4
  %t16 = getelementptr i8, ptr %t12, i32 %t15
  store i32 %t8, ptr %t16
  %t17 = insertvalue { i1, ptr } poison, i1 false, 0
  %t18 = insertvalue { i1, ptr } %t17, ptr %t9, 1
  ret { i1, ptr } %t18
}

define { i1, ptr } @shout(ptr %name.param) {
entry:
  %name.owned = alloca i1
  %name = alloca ptr
  store ptr %name.param, ptr %name
  store i1 false, ptr %name.owned
  %t0 = load ptr, ptr %name
  %t1 = call { i1, ptr } @greeting(ptr %t0)
  %t2 = extractvalue { i1, ptr } %t1, 0
  %t3 = extractvalue { i1, ptr } %t1, 1
  br i1 %t2, label %propagate.invalid0, label %propagate.valid0
propagate.invalid0:
  call void @__noria.rt.drop_str(ptr %t3)
  %t4 = load i1, ptr %name.owned
  br i1 %t4, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t5 = load ptr, ptr %name
  call void @__noria.rt.drop_str(ptr %t5)
  br label %drop.local.end1
drop.local.end1:
  %t6 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.5, i32 0, i32 1
  %t7 = insertvalue { i1, ptr } poison, i1 true, 0
  %t8 = insertvalue { i1, ptr } %t7, ptr %t6, 1
  ret { i1, ptr } %t8
propagate.valid0:
  %text.slot9 = alloca ptr
  %text.owned9 = alloca i1
  store ptr %t3, ptr %text.slot9
  store i1 true, ptr %text.owned9
  %t10 = load ptr, ptr %text.slot9
  %t11 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.6, i32 0, i32 1
  %t12 = call i64 @strlen(ptr %t10)
  %t13 = call i64 @strlen(ptr %t11)
  %t14 = add i64 %t12, %t13
  %t15 = add i64 %t14, 1
  %t16 = add i64 %t15, 4
  %t17 = call ptr @malloc(i64 %t16)
  %t18 = icmp ne ptr %t17, null
  br i1 %t18, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t19 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
alloc.ok2:
  store i32 1, ptr %t17
  %t20 = getelementptr i8, ptr %t17, i64 4
  call ptr @strcpy(ptr %t20, ptr %t10)
  call ptr @strcat(ptr %t20, ptr %t11)
  %t21 = load i1, ptr %text.owned9
  br i1 %t21, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t22 = load ptr, ptr %text.slot9
  call void @__noria.rt.drop_str(ptr %t22)
  br label %drop.local.end3
drop.local.end3:
  %t23 = load i1, ptr %name.owned
  br i1 %t23, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t24 = load ptr, ptr %name
  call void @__noria.rt.drop_str(ptr %t24)
  br label %drop.local.end4
drop.local.end4:
  %t25 = insertvalue { i1, ptr } poison, i1 false, 0
  %t26 = insertvalue { i1, ptr } %t25, ptr %t20, 1
  ret { i1, ptr } %t26
}

define void @show(ptr %name.param) {
entry:
  %name.owned = alloca i1
  %name = alloca ptr
  store ptr %name.param, ptr %name
  store i1 false, ptr %name.owned
  %t0 = load ptr, ptr %name
  %t1 = call { i1, ptr } @shout(ptr %t0)
  %t2 = extractvalue { i1, ptr } %t1, 0
  %t3 = extractvalue { i1, ptr } %t1, 1
  %text.slot4 = alloca ptr
  %text.owned4 = alloca i1
  store ptr %t3, ptr %text.slot4
  store i1 true, ptr %text.owned4
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [7 x i8] }, ptr @.str.8, i32 0, i32 1
  %t6 = load i1, ptr %text.owned4
  br i1 %t6, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t7 = load ptr, ptr %text.slot4
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end1
drop.local.end1:
  %t8 = call ptr @__noria.rt.clone_str(ptr %t5)
  store ptr %t8, ptr %text.slot4
  store i1 true, ptr %text.owned4
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load ptr, ptr %text.slot4
  %t10 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t10, ptr %t9)
  call i32 @putchar(i32 10)
  %t11 = load i1, ptr %text.owned4
  br i1 %t11, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t12 = load ptr, ptr %text.slot4
  call void @__noria.rt.drop_str(ptr %t12)
  br label %drop.local.end2
drop.local.end2:
  %t13 = load i1, ptr %name.owned
  br i1 %t13, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t14 = load ptr, ptr %name
  call void @__noria.rt.drop_str(ptr %t14)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @show(ptr %t0)
  %t1 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @show(ptr %t1)
  %t2 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.11, i32 0, i32 1
  %t3 = call { i1, ptr } @greeting(ptr %t2)
  %t4 = extractvalue { i1, ptr } %t3, 0
  %t5 = extractvalue { i1, ptr } %t3, 1
  call void @__noria.rt.drop_str(ptr %t5)
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t6 = getelementptr inbounds { i32, [12 x i8] }, ptr @.str.12, i32 0, i32 1
  %t7 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t7, ptr %t6)
  call i32 @putchar(i32 10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t8 = call { i1, ptr } @pair_of(i32 -1)
  %t9 = extractvalue { i1, ptr } %t8, 0
  %t10 = extractvalue { i1, ptr } %t8, 1
  %t11 = load i64, ptr %t10
  call void @free(ptr %t10)
  br i1 %t9, label %if.then1, label %if.else1
if.then1:
  %t12 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.13, i32 0, i32 1
  %t13 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t13, ptr %t12)
  call i32 @putchar(i32 10)
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t14 = call { i1, ptr } @pair_of(i32 7)
  %t15 = extractvalue { i1, ptr } %t14, 0
  %t16 = extractvalue { i1, ptr } %t14, 1
  %pair.slot17 = alloca ptr
  %pair.owned17 = alloca i1
  store ptr %t16, ptr %pair.slot17
  store i1 true, ptr %pair.owned17
  br i1 %t15, label %if.then2, label %if.else2
if.then2:
  %t18 = load i1, ptr %pair.owned17
  br i1 %t18, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t19 = load ptr, ptr %pair.slot17
  %t20 = load i64, ptr %t19
  call void @free(ptr %t19)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else2:
  br label %if.end2
if.end2:
  %t21 = load ptr, ptr %pair.slot17
  %t22 = load i64, ptr %t21
  %t23 = zext i32 0 to i64
  %t24 = icmp ult i64 %t23, %t22
  br i1 %t24, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t25 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t25)
  unreachable
bounds.ok4:
  %t26 = getelementptr inbounds i8, ptr %t21, i64 8
  %t27 = mul i32 0, 4
  %t28 = getelementptr i8, ptr %t26, i32 %t27
  %t29 = load i32, ptr %t28
  %t30 = load ptr, ptr %pair.slot17
  %t31 = load i64, ptr %t30
  %t32 = zext i32 1 to i64
  %t33 = icmp ult i64 %t32, %t31
  br i1 %t33, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t34 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t34)
  unreachable
bounds.ok5:
  %t35 = getelementptr inbounds i8, ptr %t30, i64 8
  %t36 = mul i32 1, 4
  %t37 = getelementptr i8, ptr %t35, i32 %t36
  %t38 = load i32, ptr %t37
  %t39 = add i32 %t29, %t38
  call void @noria_print_int(i32 %t39)
  call i32 @putchar(i32 10)
  %t40 = call { i1, i32 } @pick$s.i32(i32 10, i32 20, i32 1)
  %t41 = extractvalue { i1, i32 } %t40, 0
  %t42 = extractvalue { i1, i32 } %t40, 1
  %number.slot43 = alloca i32
  store i32 %t42, ptr %number.slot43
  br i1 %t41, label %if.then6, label %if.else6
if.then6:
  store i32 -1, ptr %number.slot43
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  %t44 = load i32, ptr %number.slot43
  call void @noria_print_int(i32 %t44)
  call i32 @putchar(i32 10)
  %t45 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.16, i32 0, i32 1
  %t46 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.17, i32 0, i32 1
  %t47 = call { i1, ptr } @pick$s.str(ptr %t45, ptr %t46, i32 5)
  %t48 = extractvalue { i1, ptr } %t47, 0
  %t49 = extractvalue { i1, ptr } %t47, 1
  %word.slot50 = alloca ptr
  %word.owned50 = alloca i1
  store ptr %t49, ptr %word.slot50
  store i1 true, ptr %word.owned50
  br i1 %t48, label %if.then7, label %if.else7
if.then7:
  %t51 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.18, i32 0, i32 1
  %t52 = load i1, ptr %word.owned50
  br i1 %t52, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t53 = load ptr, ptr %word.slot50
  call void @__noria.rt.drop_str(ptr %t53)
  br label %drop.local.end8
drop.local.end8:
  %t54 = call ptr @__noria.rt.clone_str(ptr %t51)
  store ptr %t54, ptr %word.slot50
  store i1 true, ptr %word.owned50
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  %t55 = load ptr, ptr %word.slot50
  %t56 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t56, ptr %t55)
  call i32 @putchar(i32 10)
  %t57 = load i1, ptr %word.owned50
  br i1 %t57, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t58 = load ptr, ptr %word.slot50
  call void @__noria.rt.drop_str(ptr %t58)
  br label %drop.local.end9
drop.local.end9:
  %t59 = load i1, ptr %pair.owned17
  br i1 %t59, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t60 = load ptr, ptr %pair.slot17
  %t61 = load i64, ptr %t60
  call void @free(ptr %t60)
  br label %drop.local.end10
drop.local.end10:
  ret i32 0
}

define { i1, i32 } @pick$s.i32(i32 %first.param, i32 %second.param, i32 %index.param) {
entry:
  %first = alloca i32
  store i32 %first.param, ptr %first
  %second = alloca i32
  store i32 %second.param, ptr %second
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load i32, ptr %index
  %t1 = icmp eq i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  %t2 = load i32, ptr %first
  %t3 = insertvalue { i1, i32 } poison, i1 false, 0
  %t4 = insertvalue { i1, i32 } %t3, i32 %t2, 1
  ret { i1, i32 } %t4
if.else0:
  br label %if.end0
if.end0:
  %t5 = load i32, ptr %index
  %t6 = icmp eq i32 %t5, 1
  br i1 %t6, label %if.then1, label %if.else1
if.then1:
  %t7 = load i32, ptr %second
  %t8 = insertvalue { i1, i32 } poison, i1 false, 0
  %t9 = insertvalue { i1, i32 } %t8, i32 %t7, 1
  ret { i1, i32 } %t9
if.else1:
  br label %if.end1
if.end1:
  %t10 = insertvalue { i1, i32 } poison, i1 true, 0
  %t11 = insertvalue { i1, i32 } %t10, i32 0, 1
  ret { i1, i32 } %t11
}

define { i1, ptr } @pick$s.str(ptr %first.param, ptr %second.param, i32 %index.param) {
entry:
  %first.owned = alloca i1
  %first = alloca ptr
  store ptr %first.param, ptr %first
  store i1 false, ptr %first.owned
  %second.owned = alloca i1
  %second = alloca ptr
  store ptr %second.param, ptr %second
  store i1 false, ptr %second.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load i32, ptr %index
  %t1 = icmp eq i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  %t2 = load ptr, ptr %first
  %t3 = load i1, ptr %first.owned
  %return.result1 = alloca ptr
  br i1 %t3, label %return.move1, label %return.clone1
return.move1:
  store i1 false, ptr %first.owned
  store ptr %t2, ptr %return.result1
  br label %return.ready1
return.clone1:
  %t4 = call ptr @__noria.rt.clone_str(ptr %t2)
  store ptr %t4, ptr %return.result1
  br label %return.ready1
return.ready1:
  %t5 = load ptr, ptr %return.result1
  %t6 = load i1, ptr %second.owned
  br i1 %t6, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t7 = load ptr, ptr %second
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end2
drop.local.end2:
  %t8 = load i1, ptr %first.owned
  br i1 %t8, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t9 = load ptr, ptr %first
  call void @__noria.rt.drop_str(ptr %t9)
  br label %drop.local.end3
drop.local.end3:
  %t10 = insertvalue { i1, ptr } poison, i1 false, 0
  %t11 = insertvalue { i1, ptr } %t10, ptr %t5, 1
  ret { i1, ptr } %t11
if.else0:
  br label %if.end0
if.end0:
  %t12 = load i32, ptr %index
  %t13 = icmp eq i32 %t12, 1
  br i1 %t13, label %if.then4, label %if.else4
if.then4:
  %t14 = load ptr, ptr %second
  %t15 = load i1, ptr %second.owned
  %return.result5 = alloca ptr
  br i1 %t15, label %return.move5, label %return.clone5
return.move5:
  store i1 false, ptr %second.owned
  store ptr %t14, ptr %return.result5
  br label %return.ready5
return.clone5:
  %t16 = call ptr @__noria.rt.clone_str(ptr %t14)
  store ptr %t16, ptr %return.result5
  br label %return.ready5
return.ready5:
  %t17 = load ptr, ptr %return.result5
  %t18 = load i1, ptr %second.owned
  br i1 %t18, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t19 = load ptr, ptr %second
  call void @__noria.rt.drop_str(ptr %t19)
  br label %drop.local.end6
drop.local.end6:
  %t20 = load i1, ptr %first.owned
  br i1 %t20, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t21 = load ptr, ptr %first
  call void @__noria.rt.drop_str(ptr %t21)
  br label %drop.local.end7
drop.local.end7:
  %t22 = insertvalue { i1, ptr } poison, i1 false, 0
  %t23 = insertvalue { i1, ptr } %t22, ptr %t17, 1
  ret { i1, ptr } %t23
if.else4:
  br label %if.end4
if.end4:
  %t24 = load i1, ptr %second.owned
  br i1 %t24, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t25 = load ptr, ptr %second
  call void @__noria.rt.drop_str(ptr %t25)
  br label %drop.local.end8
drop.local.end8:
  %t26 = load i1, ptr %first.owned
  br i1 %t26, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t27 = load ptr, ptr %first
  call void @__noria.rt.drop_str(ptr %t27)
  br label %drop.local.end9
drop.local.end9:
  %t28 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.19, i32 0, i32 1
  %t29 = insertvalue { i1, ptr } poison, i1 true, 0
  %t30 = insertvalue { i1, ptr } %t29, ptr %t28, 1
  ret { i1, ptr } %t30
}

