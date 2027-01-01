target triple = "arm64-apple-macosx26.0.0"
target datalayout = "e-m:o-i64:64-i128:128-n32:64-S128"
declare i32 @printf(ptr, ...)
declare i32 @putchar(i32)
declare i32 @getchar()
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
@.noria.read_line.nul = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"read_line: NUL byte in input\0A\00" }
@.noria.stdin.peek = internal global i32 -2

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

define i32 @__noria.rt.read_char() {
entry:
  %held = load i32, ptr @.noria.stdin.peek
  %nothing_held = icmp eq i32 %held, -2
  br i1 %nothing_held, label %read, label %take
take:
  %ended = icmp eq i32 %held, -1
  br i1 %ended, label %done, label %consume
consume:
  store i32 -2, ptr @.noria.stdin.peek
  br label %done
read:
  %c = call i32 @getchar()
  %eof = icmp slt i32 %c, 0
  br i1 %eof, label %mark_end, label %done
mark_end:
  store i32 -1, ptr @.noria.stdin.peek
  br label %done
done:
  %result = phi i32 [ -1, %take ], [ %held, %consume ], [ %c, %read ], [ -1, %mark_end ]
  ret i32 %result
}

define i1 @__noria.rt.input_done() {
entry:
  %held = load i32, ptr @.noria.stdin.peek
  %nothing_held = icmp eq i32 %held, -2
  br i1 %nothing_held, label %read, label %done
read:
  %c = call i32 @getchar()
  %eof = icmp slt i32 %c, 0
  %ahead = select i1 %eof, i32 -1, i32 %c
  store i32 %ahead, ptr @.noria.stdin.peek
  br label %done
done:
  %next = phi i32 [ %held, %entry ], [ %ahead, %read ]
  %ended = icmp eq i32 %next, -1
  ret i1 %ended
}

define ptr @__noria.rt.read_line() {
entry:
  %first = call ptr @malloc(i64 68)
  %first_null = icmp eq ptr %first, null
  br i1 %first_null, label %alloc_fail, label %init
init:
  store i32 1, ptr %first
  br label %next
next:
  %buf = phi ptr [ %first, %init ], [ %room, %append ]
  %cap = phi i64 [ 64, %init ], [ %room_cap, %append ]
  %len = phi i64 [ 0, %init ], [ %len1, %append ]
  %c = call i32 @__noria.rt.read_char()
  %ended = icmp eq i32 %c, -1
  %newline = icmp eq i32 %c, 10
  %stop = or i1 %ended, %newline
  br i1 %stop, label %finish, label %check_nul
check_nul:
  %nul = icmp eq i32 %c, 0
  br i1 %nul, label %nul_fail, label %fit
fit:
  %needed = add i64 %len, 2
  %full = icmp ugt i64 %needed, %cap
  br i1 %full, label %grow, label %append
grow:
  %cap2 = mul i64 %cap, 2
  %size2 = add i64 %cap2, 4
  %bigger = call ptr @realloc(ptr %buf, i64 %size2)
  %bigger_null = icmp eq ptr %bigger, null
  br i1 %bigger_null, label %alloc_fail, label %append
append:
  %room = phi ptr [ %buf, %fit ], [ %bigger, %grow ]
  %room_cap = phi i64 [ %cap, %fit ], [ %cap2, %grow ]
  %at = add i64 %len, 4
  %slot = getelementptr i8, ptr %room, i64 %at
  %byte = trunc i32 %c to i8
  store i8 %byte, ptr %slot
  %len1 = add i64 %len, 1
  br label %next
finish:
  %end_at = add i64 %len, 4
  %end = getelementptr i8, ptr %buf, i64 %end_at
  store i8 0, ptr %end
  %bytes = getelementptr i8, ptr %buf, i64 4
  ret ptr %bytes
nul_fail:
  call void @__noria.rt.trap(ptr getelementptr inbounds ({ i32, [30 x i8] }, ptr @.noria.read_line.nul, i32 0, i32 1))
  unreachable
alloc_fail:
  call void @__noria.rt.trap(ptr getelementptr inbounds ({ i32, [18 x i8] }, ptr @.noria.alloc.fail, i32 0, i32 1))
  unreachable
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

@.str.0 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @single_number(ptr %nums.param) {
entry:
  %nums.owned = alloca i1
  %nums = alloca ptr
  store ptr %nums.param, ptr %nums
  store i1 false, ptr %nums.owned
  %acc.slot0 = alloca i32
  store i32 0, ptr %acc.slot0
  %i.slot1 = alloca i32
  store i32 0, ptr %i.slot1
  br label %while.cond0
while.cond0:
  %t2 = load i32, ptr %i.slot1
  %t3 = load ptr, ptr %nums
  %t4 = load i64, ptr %t3
  %t5 = trunc i64 %t4 to i32
  %t6 = icmp slt i32 %t2, %t5
  br i1 %t6, label %while.body0, label %while.end0
while.body0:
  %t7 = load i32, ptr %acc.slot0
  %t8 = load ptr, ptr %nums
  %t9 = load i32, ptr %i.slot1
  %t10 = load i64, ptr %t8
  %t11 = zext i32 %t9 to i64
  %t12 = icmp ult i64 %t11, %t10
  br i1 %t12, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  unreachable
bounds.ok1:
  %t14 = getelementptr inbounds i8, ptr %t8, i64 8
  %t15 = mul i32 %t9, 4
  %t16 = getelementptr i8, ptr %t14, i32 %t15
  %t17 = load i32, ptr %t16
  %t18 = xor i32 %t7, %t17
  store i32 %t18, ptr %acc.slot0
  %t19 = load i32, ptr %i.slot1
  %t20 = add i32 %t19, 1
  store i32 %t20, ptr %i.slot1
  br label %while.cond0
while.end0:
  %t21 = load i32, ptr %acc.slot0
  %t22 = load i1, ptr %nums.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load ptr, ptr %nums
  %t24 = load i64, ptr %t23
  call void @free(ptr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t21
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 28)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 5, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 4, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 1, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 2, ptr %t9
  %t10 = mul i32 3, 4
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  store i32 1, ptr %t11
  %t12 = mul i32 4, 4
  %t13 = getelementptr i8, ptr %t3, i32 %t12
  store i32 2, ptr %t13
  %nums.slot14 = alloca ptr
  %nums.owned14 = alloca i1
  store ptr %t0, ptr %nums.slot14
  store i1 true, ptr %nums.owned14
  %t15 = load ptr, ptr %nums.slot14
  %t16 = call i32 @single_number(ptr %t15)
  %t17 = icmp ne i32 %t16, 4
  br i1 %t17, label %if.then1, label %if.else1
if.then1:
  %t18 = load i1, ptr %nums.owned14
  br i1 %t18, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t19 = load ptr, ptr %nums.slot14
  %t20 = load i64, ptr %t19
  call void @free(ptr %t19)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t21 = call ptr @malloc(i64 12)
  %t22 = icmp ne ptr %t21, null
  br i1 %t22, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t23 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
alloc.ok3:
  store i64 1, ptr %t21
  %t24 = getelementptr inbounds i8, ptr %t21, i64 8
  %t25 = mul i32 0, 4
  %t26 = getelementptr i8, ptr %t24, i32 %t25
  store i32 7, ptr %t26
  %one.slot27 = alloca ptr
  %one.owned27 = alloca i1
  store ptr %t21, ptr %one.slot27
  store i1 true, ptr %one.owned27
  %t28 = load ptr, ptr %one.slot27
  %t29 = call i32 @single_number(ptr %t28)
  %t30 = icmp ne i32 %t29, 7
  br i1 %t30, label %if.then4, label %if.else4
if.then4:
  %t31 = load i1, ptr %one.owned27
  br i1 %t31, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t32 = load ptr, ptr %one.slot27
  %t33 = load i64, ptr %t32
  call void @free(ptr %t32)
  br label %drop.local.end5
drop.local.end5:
  %t34 = load i1, ptr %nums.owned14
  br i1 %t34, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t35 = load ptr, ptr %nums.slot14
  %t36 = load i64, ptr %t35
  call void @free(ptr %t35)
  br label %drop.local.end6
drop.local.end6:
  ret i32 2
if.else4:
  br label %if.end4
if.end4:
  %t37 = load i1, ptr %one.owned27
  br i1 %t37, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t38 = load ptr, ptr %one.slot27
  %t39 = load i64, ptr %t38
  call void @free(ptr %t38)
  br label %drop.local.end7
drop.local.end7:
  %t40 = load i1, ptr %nums.owned14
  br i1 %t40, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t41 = load ptr, ptr %nums.slot14
  %t42 = load i64, ptr %t41
  call void @free(ptr %t41)
  br label %drop.local.end8
drop.local.end8:
  ret i32 0
}

