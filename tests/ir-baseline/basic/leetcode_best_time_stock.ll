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
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @max_profit(ptr %prices.param) {
entry:
  %prices.owned = alloca i1
  %prices = alloca ptr
  store ptr %prices.param, ptr %prices
  store i1 false, ptr %prices.owned
  %t0 = load ptr, ptr %prices
  %t1 = load i64, ptr %t0
  %t2 = zext i32 0 to i64
  %t3 = icmp ult i64 %t2, %t1
  br i1 %t3, label %bounds.ok0, label %bounds.fail0
bounds.fail0:
  %t4 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
bounds.ok0:
  %t5 = getelementptr inbounds i8, ptr %t0, i64 8
  %t6 = mul i32 0, 4
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  %t8 = load i32, ptr %t7
  %lowest.slot9 = alloca i32
  store i32 %t8, ptr %lowest.slot9
  %best.slot10 = alloca i32
  store i32 0, ptr %best.slot10
  %i.slot11 = alloca i32
  store i32 1, ptr %i.slot11
  br label %while.cond1
while.cond1:
  %t12 = load i32, ptr %i.slot11
  %t13 = load ptr, ptr %prices
  %t14 = load i64, ptr %t13
  %t15 = trunc i64 %t14 to i32
  %t16 = icmp slt i32 %t12, %t15
  br i1 %t16, label %while.body1, label %while.end1
while.body1:
  %t17 = load ptr, ptr %prices
  %t18 = load i32, ptr %i.slot11
  %t19 = load i64, ptr %t17
  %t20 = zext i32 %t18 to i64
  %t21 = icmp ult i64 %t20, %t19
  br i1 %t21, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
bounds.ok3:
  %t23 = getelementptr inbounds i8, ptr %t17, i64 8
  %t24 = mul i32 %t18, 4
  %t25 = getelementptr i8, ptr %t23, i32 %t24
  %t26 = load i32, ptr %t25
  %t27 = load i32, ptr %lowest.slot9
  %t28 = sub i32 %t26, %t27
  %t29 = load i32, ptr %best.slot10
  %t30 = icmp sgt i32 %t28, %t29
  br i1 %t30, label %if.then2, label %if.else2
if.then2:
  %t31 = load ptr, ptr %prices
  %t32 = load i32, ptr %i.slot11
  %t33 = load i64, ptr %t31
  %t34 = zext i32 %t32 to i64
  %t35 = icmp ult i64 %t34, %t33
  br i1 %t35, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t36 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t36)
  unreachable
bounds.ok4:
  %t37 = getelementptr inbounds i8, ptr %t31, i64 8
  %t38 = mul i32 %t32, 4
  %t39 = getelementptr i8, ptr %t37, i32 %t38
  %t40 = load i32, ptr %t39
  %t41 = load i32, ptr %lowest.slot9
  %t42 = sub i32 %t40, %t41
  store i32 %t42, ptr %best.slot10
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t43 = load ptr, ptr %prices
  %t44 = load i32, ptr %i.slot11
  %t45 = load i64, ptr %t43
  %t46 = zext i32 %t44 to i64
  %t47 = icmp ult i64 %t46, %t45
  br i1 %t47, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t48 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t48)
  unreachable
bounds.ok6:
  %t49 = getelementptr inbounds i8, ptr %t43, i64 8
  %t50 = mul i32 %t44, 4
  %t51 = getelementptr i8, ptr %t49, i32 %t50
  %t52 = load i32, ptr %t51
  %t53 = load i32, ptr %lowest.slot9
  %t54 = icmp slt i32 %t52, %t53
  br i1 %t54, label %if.then5, label %if.else5
if.then5:
  %t55 = load ptr, ptr %prices
  %t56 = load i32, ptr %i.slot11
  %t57 = load i64, ptr %t55
  %t58 = zext i32 %t56 to i64
  %t59 = icmp ult i64 %t58, %t57
  br i1 %t59, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t60 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t60)
  unreachable
bounds.ok7:
  %t61 = getelementptr inbounds i8, ptr %t55, i64 8
  %t62 = mul i32 %t56, 4
  %t63 = getelementptr i8, ptr %t61, i32 %t62
  %t64 = load i32, ptr %t63
  store i32 %t64, ptr %lowest.slot9
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t65 = load i32, ptr %i.slot11
  %t66 = add i32 %t65, 1
  store i32 %t66, ptr %i.slot11
  br label %while.cond1
while.end1:
  %t67 = load i32, ptr %best.slot10
  %t68 = load i1, ptr %prices.owned
  br i1 %t68, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t69 = load ptr, ptr %prices
  %t70 = load i64, ptr %t69
  call void @free(ptr %t69)
  br label %drop.local.end8
drop.local.end8:
  ret i32 %t67
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 32)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 6, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 7, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 1, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 5, ptr %t9
  %t10 = mul i32 3, 4
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  store i32 3, ptr %t11
  %t12 = mul i32 4, 4
  %t13 = getelementptr i8, ptr %t3, i32 %t12
  store i32 6, ptr %t13
  %t14 = mul i32 5, 4
  %t15 = getelementptr i8, ptr %t3, i32 %t14
  store i32 4, ptr %t15
  %prices.slot16 = alloca ptr
  %prices.owned16 = alloca i1
  store ptr %t0, ptr %prices.slot16
  store i1 true, ptr %prices.owned16
  %t17 = load ptr, ptr %prices.slot16
  %t18 = call i32 @max_profit(ptr %t17)
  %t19 = icmp ne i32 %t18, 5
  br i1 %t19, label %if.then1, label %if.else1
if.then1:
  %t20 = load i1, ptr %prices.owned16
  br i1 %t20, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t21 = load ptr, ptr %prices.slot16
  %t22 = load i64, ptr %t21
  call void @free(ptr %t21)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t23 = call ptr @malloc(i64 28)
  %t24 = icmp ne ptr %t23, null
  br i1 %t24, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t25 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t25)
  unreachable
alloc.ok3:
  store i64 5, ptr %t23
  %t26 = getelementptr inbounds i8, ptr %t23, i64 8
  %t27 = mul i32 0, 4
  %t28 = getelementptr i8, ptr %t26, i32 %t27
  store i32 7, ptr %t28
  %t29 = mul i32 1, 4
  %t30 = getelementptr i8, ptr %t26, i32 %t29
  store i32 6, ptr %t30
  %t31 = mul i32 2, 4
  %t32 = getelementptr i8, ptr %t26, i32 %t31
  store i32 4, ptr %t32
  %t33 = mul i32 3, 4
  %t34 = getelementptr i8, ptr %t26, i32 %t33
  store i32 3, ptr %t34
  %t35 = mul i32 4, 4
  %t36 = getelementptr i8, ptr %t26, i32 %t35
  store i32 1, ptr %t36
  %down.slot37 = alloca ptr
  %down.owned37 = alloca i1
  store ptr %t23, ptr %down.slot37
  store i1 true, ptr %down.owned37
  %t38 = load ptr, ptr %down.slot37
  %t39 = call i32 @max_profit(ptr %t38)
  %t40 = icmp ne i32 %t39, 0
  br i1 %t40, label %if.then4, label %if.else4
if.then4:
  %t41 = load i1, ptr %down.owned37
  br i1 %t41, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t42 = load ptr, ptr %down.slot37
  %t43 = load i64, ptr %t42
  call void @free(ptr %t42)
  br label %drop.local.end5
drop.local.end5:
  %t44 = load i1, ptr %prices.owned16
  br i1 %t44, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t45 = load ptr, ptr %prices.slot16
  %t46 = load i64, ptr %t45
  call void @free(ptr %t45)
  br label %drop.local.end6
drop.local.end6:
  ret i32 2
if.else4:
  br label %if.end4
if.end4:
  %t47 = load i1, ptr %down.owned37
  br i1 %t47, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t48 = load ptr, ptr %down.slot37
  %t49 = load i64, ptr %t48
  call void @free(ptr %t48)
  br label %drop.local.end7
drop.local.end7:
  %t50 = load i1, ptr %prices.owned16
  br i1 %t50, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t51 = load ptr, ptr %prices.slot16
  %t52 = load i64, ptr %t51
  call void @free(ptr %t51)
  br label %drop.local.end8
drop.local.end8:
  ret i32 0
}

