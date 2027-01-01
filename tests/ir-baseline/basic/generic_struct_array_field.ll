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

%holder$s.i32 = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = alloca %holder$s.i32
  %t1 = call ptr @malloc(i64 20)
  %t2 = icmp ne ptr %t1, null
  br i1 %t2, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t3 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3)
  unreachable
alloc.ok0:
  store i64 3, ptr %t1
  %t4 = getelementptr inbounds i8, ptr %t1, i64 8
  %t5 = mul i32 0, 4
  %t6 = getelementptr i8, ptr %t4, i32 %t5
  store i32 1, ptr %t6
  %t7 = mul i32 1, 4
  %t8 = getelementptr i8, ptr %t4, i32 %t7
  store i32 2, ptr %t8
  %t9 = mul i32 2, 4
  %t10 = getelementptr i8, ptr %t4, i32 %t9
  store i32 3, ptr %t10
  %t11 = getelementptr inbounds %holder$s.i32, ptr %t0, i32 0, i32 0
  store ptr %t1, ptr %t11
  %t12 = load %holder$s.i32, ptr %t0
  %h.slot13 = alloca %holder$s.i32
  %h.owned13 = alloca i1
  store %holder$s.i32 %t12, ptr %h.slot13
  store i1 true, ptr %h.owned13
  %t14 = load %holder$s.i32, ptr %h.slot13
  %t15 = alloca %holder$s.i32
  store %holder$s.i32 %t14, ptr %t15
  %t16 = getelementptr inbounds %holder$s.i32, ptr %t15, i32 0, i32 0
  %t17 = load ptr, ptr %t16
  %t18 = load i64, ptr %t17
  %t19 = zext i32 0 to i64
  %t20 = icmp ult i64 %t19, %t18
  br i1 %t20, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
bounds.ok1:
  %t22 = getelementptr inbounds i8, ptr %t17, i64 8
  %t23 = mul i32 0, 4
  %t24 = getelementptr i8, ptr %t22, i32 %t23
  %t25 = load i32, ptr %t24
  %t26 = load %holder$s.i32, ptr %h.slot13
  %t27 = alloca %holder$s.i32
  store %holder$s.i32 %t26, ptr %t27
  %t28 = getelementptr inbounds %holder$s.i32, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i64, ptr %t29
  %t31 = zext i32 1 to i64
  %t32 = icmp ult i64 %t31, %t30
  br i1 %t32, label %bounds.ok2, label %bounds.fail2
bounds.fail2:
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
bounds.ok2:
  %t34 = getelementptr inbounds i8, ptr %t29, i64 8
  %t35 = mul i32 1, 4
  %t36 = getelementptr i8, ptr %t34, i32 %t35
  %t37 = load i32, ptr %t36
  %t38 = add i32 %t25, %t37
  %t39 = load %holder$s.i32, ptr %h.slot13
  %t40 = alloca %holder$s.i32
  store %holder$s.i32 %t39, ptr %t40
  %t41 = getelementptr inbounds %holder$s.i32, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i64, ptr %t42
  %t44 = zext i32 2 to i64
  %t45 = icmp ult i64 %t44, %t43
  br i1 %t45, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t46 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t46)
  unreachable
bounds.ok3:
  %t47 = getelementptr inbounds i8, ptr %t42, i64 8
  %t48 = mul i32 2, 4
  %t49 = getelementptr i8, ptr %t47, i32 %t48
  %t50 = load i32, ptr %t49
  %t51 = add i32 %t38, %t50
  %t52 = load i1, ptr %h.owned13
  br i1 %t52, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t53 = load %holder$s.i32, ptr %h.slot13
  %t54 = alloca %holder$s.i32
  store %holder$s.i32 %t53, ptr %t54
  %t55 = getelementptr inbounds %holder$s.i32, ptr %t54, i32 0, i32 0
  %t56 = load ptr, ptr %t55
  %t57 = load i64, ptr %t56
  call void @free(ptr %t56)
  br label %drop.local.end4
drop.local.end4:
  ret i32 %t51
}

