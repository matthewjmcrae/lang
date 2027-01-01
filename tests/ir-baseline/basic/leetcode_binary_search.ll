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

@.str.0 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @search(ptr %nums.param, i32 %target.param) {
entry:
  %nums.owned = alloca i1
  %nums = alloca ptr
  store ptr %nums.param, ptr %nums
  store i1 false, ptr %nums.owned
  %target = alloca i32
  store i32 %target.param, ptr %target
  %lo.slot0 = alloca i32
  store i32 0, ptr %lo.slot0
  %t1 = load ptr, ptr %nums
  %t2 = load i64, ptr %t1
  %t3 = trunc i64 %t2 to i32
  %t4 = sub i32 %t3, 1
  %hi.slot5 = alloca i32
  store i32 %t4, ptr %hi.slot5
  br label %while.cond0
while.cond0:
  %t6 = load i32, ptr %lo.slot0
  %t7 = load i32, ptr %hi.slot5
  %t8 = icmp sle i32 %t6, %t7
  br i1 %t8, label %while.body0, label %while.end0
while.body0:
  %t9 = load i32, ptr %lo.slot0
  %t10 = load i32, ptr %hi.slot5
  %t11 = load i32, ptr %lo.slot0
  %t12 = sub i32 %t10, %t11
  %t14 = icmp ne i32 2, 0
  br i1 %t14, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t15 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.divisor.ok1:
  %t16 = icmp eq i32 %t12, -2147483648
  %t17 = icmp eq i32 2, -1
  %t18 = and i1 %t16, %t17
  %t19 = xor i1 %t18, true
  br i1 %t19, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t20 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t20)
  unreachable
integer.overflow.ok2:
  %t13 = sdiv i32 %t12, 2
  %t21 = add i32 %t9, %t13
  %mid.slot22 = alloca i32
  store i32 %t21, ptr %mid.slot22
  %t23 = load ptr, ptr %nums
  %t24 = load i32, ptr %mid.slot22
  %t25 = load i64, ptr %t23
  %t26 = zext i32 %t24 to i64
  %t27 = icmp ult i64 %t26, %t25
  br i1 %t27, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t28 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t28)
  unreachable
bounds.ok4:
  %t29 = getelementptr inbounds i8, ptr %t23, i64 8
  %t30 = mul i32 %t24, 4
  %t31 = getelementptr i8, ptr %t29, i32 %t30
  %t32 = load i32, ptr %t31
  %t33 = load i32, ptr %target
  %t34 = icmp eq i32 %t32, %t33
  br i1 %t34, label %if.then3, label %if.else3
if.then3:
  %t35 = load i32, ptr %mid.slot22
  %t36 = load i1, ptr %nums.owned
  br i1 %t36, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t37 = load ptr, ptr %nums
  %t38 = load i64, ptr %t37
  call void @free(ptr %t37)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t35
if.else3:
  br label %if.end3
if.end3:
  %t39 = load ptr, ptr %nums
  %t40 = load i32, ptr %mid.slot22
  %t41 = load i64, ptr %t39
  %t42 = zext i32 %t40 to i64
  %t43 = icmp ult i64 %t42, %t41
  br i1 %t43, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t44 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t44)
  unreachable
bounds.ok7:
  %t45 = getelementptr inbounds i8, ptr %t39, i64 8
  %t46 = mul i32 %t40, 4
  %t47 = getelementptr i8, ptr %t45, i32 %t46
  %t48 = load i32, ptr %t47
  %t49 = load i32, ptr %target
  %t50 = icmp slt i32 %t48, %t49
  br i1 %t50, label %if.then6, label %if.else6
if.then6:
  %t51 = load i32, ptr %mid.slot22
  %t52 = add i32 %t51, 1
  store i32 %t52, ptr %lo.slot0
  br label %if.end6
if.else6:
  %t53 = load i32, ptr %mid.slot22
  %t54 = sub i32 %t53, 1
  store i32 %t54, ptr %hi.slot5
  br label %if.end6
if.end6:
  br label %while.cond0
while.end0:
  %t55 = load i1, ptr %nums.owned
  br i1 %t55, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t56 = load ptr, ptr %nums
  %t57 = load i64, ptr %t56
  call void @free(ptr %t56)
  br label %drop.local.end8
drop.local.end8:
  ret i32 -1
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 32)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 6, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 -1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 0, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 3, ptr %t9
  %t10 = mul i32 3, 4
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  store i32 5, ptr %t11
  %t12 = mul i32 4, 4
  %t13 = getelementptr i8, ptr %t3, i32 %t12
  store i32 9, ptr %t13
  %t14 = mul i32 5, 4
  %t15 = getelementptr i8, ptr %t3, i32 %t14
  store i32 12, ptr %t15
  %nums.slot16 = alloca ptr
  %nums.owned16 = alloca i1
  store ptr %t0, ptr %nums.slot16
  store i1 true, ptr %nums.owned16
  %t17 = load ptr, ptr %nums.slot16
  %t18 = call i32 @search(ptr %t17, i32 9)
  %t19 = icmp ne i32 %t18, 4
  br i1 %t19, label %if.then1, label %if.else1
if.then1:
  %t20 = load i1, ptr %nums.owned16
  br i1 %t20, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t21 = load ptr, ptr %nums.slot16
  %t22 = load i64, ptr %t21
  call void @free(ptr %t21)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t23 = load ptr, ptr %nums.slot16
  %t24 = call i32 @search(ptr %t23, i32 2)
  %t25 = icmp ne i32 %t24, -1
  br i1 %t25, label %if.then3, label %if.else3
if.then3:
  %t26 = load i1, ptr %nums.owned16
  br i1 %t26, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t27 = load ptr, ptr %nums.slot16
  %t28 = load i64, ptr %t27
  call void @free(ptr %t27)
  br label %drop.local.end4
drop.local.end4:
  ret i32 2
if.else3:
  br label %if.end3
if.end3:
  %t29 = load ptr, ptr %nums.slot16
  %t30 = call i32 @search(ptr %t29, i32 -1)
  %t31 = icmp ne i32 %t30, 0
  br i1 %t31, label %if.then5, label %if.else5
if.then5:
  %t32 = load i1, ptr %nums.owned16
  br i1 %t32, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t33 = load ptr, ptr %nums.slot16
  %t34 = load i64, ptr %t33
  call void @free(ptr %t33)
  br label %drop.local.end6
drop.local.end6:
  ret i32 3
if.else5:
  br label %if.end5
if.end5:
  %t35 = load i1, ptr %nums.owned16
  br i1 %t35, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t36 = load ptr, ptr %nums.slot16
  %t37 = load i64, ptr %t36
  call void @free(ptr %t36)
  br label %drop.local.end7
drop.local.end7:
  ret i32 0
}

