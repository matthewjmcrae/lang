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

@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 20)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 3, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 2, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 3, ptr %t9
  %a.slot10 = alloca ptr
  %a.owned10 = alloca i1
  store ptr %t0, ptr %a.slot10
  store i1 true, ptr %a.owned10
  %t11 = load ptr, ptr %a.slot10
  %t12 = load i64, ptr %t11
  %t13 = mul i64 %t12, 4
  %t14 = add i64 %t13, 8
  %t15 = call ptr @malloc(i64 %t14)
  %t16 = icmp ne ptr %t15, null
  br i1 %t16, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t17 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
alloc.ok1:
  store i64 %t12, ptr %t15
  %t18 = getelementptr inbounds i8, ptr %t11, i64 8
  %t19 = getelementptr inbounds i8, ptr %t15, i64 8
  %t20 = alloca i64
  store i64 0, ptr %t20
  br label %array.clone.cond2
array.clone.cond2:
  %t21 = load i64, ptr %t20
  %t22 = icmp ult i64 %t21, %t12
  br i1 %t22, label %array.clone.body2, label %array.clone.end2
array.clone.body2:
  %t23 = trunc i64 %t21 to i32
  %t24 = mul i32 %t23, 4
  %t25 = getelementptr i8, ptr %t18, i32 %t24
  %t26 = load i32, ptr %t25
  %t27 = mul i32 %t23, 4
  %t28 = getelementptr i8, ptr %t19, i32 %t27
  store i32 %t26, ptr %t28
  %t29 = add i64 %t21, 1
  store i64 %t29, ptr %t20
  br label %array.clone.cond2
array.clone.end2:
  %b.slot30 = alloca ptr
  %b.owned30 = alloca i1
  store ptr %t15, ptr %b.slot30
  store i1 true, ptr %b.owned30
  %t31 = load ptr, ptr %b.slot30
  %t32 = load i64, ptr %t31
  %t33 = zext i32 0 to i64
  %t34 = icmp ult i64 %t33, %t32
  br i1 %t34, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t35 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t35)
  unreachable
bounds.ok3:
  %t36 = getelementptr inbounds i8, ptr %t31, i64 8
  %t37 = mul i32 0, 4
  %t38 = getelementptr i8, ptr %t36, i32 %t37
  store i32 99, ptr %t38
  %t39 = load ptr, ptr %a.slot10
  %t40 = load i64, ptr %t39
  %t41 = zext i32 0 to i64
  %t42 = icmp ult i64 %t41, %t40
  br i1 %t42, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t43 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t43)
  unreachable
bounds.ok5:
  %t44 = getelementptr inbounds i8, ptr %t39, i64 8
  %t45 = mul i32 0, 4
  %t46 = getelementptr i8, ptr %t44, i32 %t45
  %t47 = load i32, ptr %t46
  %t48 = icmp ne i32 %t47, 1
  br i1 %t48, label %if.then4, label %if.else4
if.then4:
  %t49 = load i1, ptr %b.owned30
  br i1 %t49, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t50 = load ptr, ptr %b.slot30
  %t51 = load i64, ptr %t50
  call void @free(ptr %t50)
  br label %drop.local.end6
drop.local.end6:
  %t52 = load i1, ptr %a.owned10
  br i1 %t52, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t53 = load ptr, ptr %a.slot10
  %t54 = load i64, ptr %t53
  call void @free(ptr %t53)
  br label %drop.local.end7
drop.local.end7:
  ret i32 1
if.else4:
  br label %if.end4
if.end4:
  %t55 = load ptr, ptr %b.slot30
  %t56 = load i64, ptr %t55
  %t57 = zext i32 0 to i64
  %t58 = icmp ult i64 %t57, %t56
  br i1 %t58, label %bounds.ok9, label %bounds.fail9
bounds.fail9:
  %t59 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t59)
  unreachable
bounds.ok9:
  %t60 = getelementptr inbounds i8, ptr %t55, i64 8
  %t61 = mul i32 0, 4
  %t62 = getelementptr i8, ptr %t60, i32 %t61
  %t63 = load i32, ptr %t62
  %t64 = icmp ne i32 %t63, 99
  br i1 %t64, label %if.then8, label %if.else8
if.then8:
  %t65 = load i1, ptr %b.owned30
  br i1 %t65, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t66 = load ptr, ptr %b.slot30
  %t67 = load i64, ptr %t66
  call void @free(ptr %t66)
  br label %drop.local.end10
drop.local.end10:
  %t68 = load i1, ptr %a.owned10
  br i1 %t68, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t69 = load ptr, ptr %a.slot10
  %t70 = load i64, ptr %t69
  call void @free(ptr %t69)
  br label %drop.local.end11
drop.local.end11:
  ret i32 2
if.else8:
  br label %if.end8
if.end8:
  %t71 = load i1, ptr %b.owned30
  br i1 %t71, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t72 = load ptr, ptr %b.slot30
  %t73 = load i64, ptr %t72
  call void @free(ptr %t72)
  br label %drop.local.end12
drop.local.end12:
  %t74 = load i1, ptr %a.owned10
  br i1 %t74, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t75 = load ptr, ptr %a.slot10
  %t76 = load i64, ptr %t75
  call void @free(ptr %t75)
  br label %drop.local.end13
drop.local.end13:
  ret i32 0
}

