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
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @max_subarray(ptr %nums.param) {
entry:
  %nums.owned = alloca i1
  %nums = alloca ptr
  store ptr %nums.param, ptr %nums
  store i1 false, ptr %nums.owned
  %t0 = load ptr, ptr %nums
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
  %best.slot9 = alloca i32
  store i32 %t8, ptr %best.slot9
  %t10 = load ptr, ptr %nums
  %t11 = load i64, ptr %t10
  %t12 = zext i32 0 to i64
  %t13 = icmp ult i64 %t12, %t11
  br i1 %t13, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
bounds.ok1:
  %t15 = getelementptr inbounds i8, ptr %t10, i64 8
  %t16 = mul i32 0, 4
  %t17 = getelementptr i8, ptr %t15, i32 %t16
  %t18 = load i32, ptr %t17
  %current.slot19 = alloca i32
  store i32 %t18, ptr %current.slot19
  %i.slot20 = alloca i32
  store i32 1, ptr %i.slot20
  br label %while.cond2
while.cond2:
  %t21 = load i32, ptr %i.slot20
  %t22 = load ptr, ptr %nums
  %t23 = load i64, ptr %t22
  %t24 = trunc i64 %t23 to i32
  %t25 = icmp slt i32 %t21, %t24
  br i1 %t25, label %while.body2, label %while.end2
while.body2:
  %t26 = load i32, ptr %current.slot19
  %t27 = load ptr, ptr %nums
  %t28 = load i32, ptr %i.slot20
  %t29 = load i64, ptr %t27
  %t30 = zext i32 %t28 to i64
  %t31 = icmp ult i64 %t30, %t29
  br i1 %t31, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t32 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t32)
  unreachable
bounds.ok4:
  %t33 = getelementptr inbounds i8, ptr %t27, i64 8
  %t34 = mul i32 %t28, 4
  %t35 = getelementptr i8, ptr %t33, i32 %t34
  %t36 = load i32, ptr %t35
  %t37 = add i32 %t26, %t36
  %t38 = load ptr, ptr %nums
  %t39 = load i32, ptr %i.slot20
  %t40 = load i64, ptr %t38
  %t41 = zext i32 %t39 to i64
  %t42 = icmp ult i64 %t41, %t40
  br i1 %t42, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t43 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t43)
  unreachable
bounds.ok5:
  %t44 = getelementptr inbounds i8, ptr %t38, i64 8
  %t45 = mul i32 %t39, 4
  %t46 = getelementptr i8, ptr %t44, i32 %t45
  %t47 = load i32, ptr %t46
  %t48 = icmp sgt i32 %t37, %t47
  br i1 %t48, label %if.then3, label %if.else3
if.then3:
  %t49 = load i32, ptr %current.slot19
  %t50 = load ptr, ptr %nums
  %t51 = load i32, ptr %i.slot20
  %t52 = load i64, ptr %t50
  %t53 = zext i32 %t51 to i64
  %t54 = icmp ult i64 %t53, %t52
  br i1 %t54, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t55 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t55)
  unreachable
bounds.ok6:
  %t56 = getelementptr inbounds i8, ptr %t50, i64 8
  %t57 = mul i32 %t51, 4
  %t58 = getelementptr i8, ptr %t56, i32 %t57
  %t59 = load i32, ptr %t58
  %t60 = add i32 %t49, %t59
  store i32 %t60, ptr %current.slot19
  br label %if.end3
if.else3:
  %t61 = load ptr, ptr %nums
  %t62 = load i32, ptr %i.slot20
  %t63 = load i64, ptr %t61
  %t64 = zext i32 %t62 to i64
  %t65 = icmp ult i64 %t64, %t63
  br i1 %t65, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t66 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t66)
  unreachable
bounds.ok7:
  %t67 = getelementptr inbounds i8, ptr %t61, i64 8
  %t68 = mul i32 %t62, 4
  %t69 = getelementptr i8, ptr %t67, i32 %t68
  %t70 = load i32, ptr %t69
  store i32 %t70, ptr %current.slot19
  br label %if.end3
if.end3:
  %t71 = load i32, ptr %current.slot19
  %t72 = load i32, ptr %best.slot9
  %t73 = icmp sgt i32 %t71, %t72
  br i1 %t73, label %if.then8, label %if.else8
if.then8:
  %t74 = load i32, ptr %current.slot19
  store i32 %t74, ptr %best.slot9
  br label %if.end8
if.else8:
  br label %if.end8
if.end8:
  %t75 = load i32, ptr %i.slot20
  %t76 = add i32 %t75, 1
  store i32 %t76, ptr %i.slot20
  br label %while.cond2
while.end2:
  %t77 = load i32, ptr %best.slot9
  %t78 = load i1, ptr %nums.owned
  br i1 %t78, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t79 = load ptr, ptr %nums
  %t80 = load i64, ptr %t79
  call void @free(ptr %t79)
  br label %drop.local.end9
drop.local.end9:
  ret i32 %t77
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 44)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 9, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 -2, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 1, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 -3, ptr %t9
  %t10 = mul i32 3, 4
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  store i32 4, ptr %t11
  %t12 = mul i32 4, 4
  %t13 = getelementptr i8, ptr %t3, i32 %t12
  store i32 -1, ptr %t13
  %t14 = mul i32 5, 4
  %t15 = getelementptr i8, ptr %t3, i32 %t14
  store i32 2, ptr %t15
  %t16 = mul i32 6, 4
  %t17 = getelementptr i8, ptr %t3, i32 %t16
  store i32 1, ptr %t17
  %t18 = mul i32 7, 4
  %t19 = getelementptr i8, ptr %t3, i32 %t18
  store i32 -5, ptr %t19
  %t20 = mul i32 8, 4
  %t21 = getelementptr i8, ptr %t3, i32 %t20
  store i32 4, ptr %t21
  %nums.slot22 = alloca ptr
  %nums.owned22 = alloca i1
  store ptr %t0, ptr %nums.slot22
  store i1 true, ptr %nums.owned22
  %t23 = load ptr, ptr %nums.slot22
  %t24 = call i32 @max_subarray(ptr %t23)
  %t25 = icmp ne i32 %t24, 6
  br i1 %t25, label %if.then1, label %if.else1
if.then1:
  %t26 = load i1, ptr %nums.owned22
  br i1 %t26, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t27 = load ptr, ptr %nums.slot22
  %t28 = load i64, ptr %t27
  call void @free(ptr %t27)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t29 = call ptr @malloc(i64 12)
  %t30 = icmp ne ptr %t29, null
  br i1 %t30, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t31 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t31)
  unreachable
alloc.ok3:
  store i64 1, ptr %t29
  %t32 = getelementptr inbounds i8, ptr %t29, i64 8
  %t33 = mul i32 0, 4
  %t34 = getelementptr i8, ptr %t32, i32 %t33
  store i32 -3, ptr %t34
  %single.slot35 = alloca ptr
  %single.owned35 = alloca i1
  store ptr %t29, ptr %single.slot35
  store i1 true, ptr %single.owned35
  %t36 = load ptr, ptr %single.slot35
  %t37 = call i32 @max_subarray(ptr %t36)
  %t38 = icmp ne i32 %t37, -3
  br i1 %t38, label %if.then4, label %if.else4
if.then4:
  %t39 = load i1, ptr %single.owned35
  br i1 %t39, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t40 = load ptr, ptr %single.slot35
  %t41 = load i64, ptr %t40
  call void @free(ptr %t40)
  br label %drop.local.end5
drop.local.end5:
  %t42 = load i1, ptr %nums.owned22
  br i1 %t42, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t43 = load ptr, ptr %nums.slot22
  %t44 = load i64, ptr %t43
  call void @free(ptr %t43)
  br label %drop.local.end6
drop.local.end6:
  ret i32 2
if.else4:
  br label %if.end4
if.end4:
  %t45 = load i1, ptr %single.owned35
  br i1 %t45, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t46 = load ptr, ptr %single.slot35
  %t47 = load i64, ptr %t46
  call void @free(ptr %t46)
  br label %drop.local.end7
drop.local.end7:
  %t48 = load i1, ptr %nums.owned22
  br i1 %t48, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t49 = load ptr, ptr %nums.slot22
  %t50 = load i64, ptr %t49
  call void @free(ptr %t49)
  br label %drop.local.end8
drop.local.end8:
  ret i32 0
}

