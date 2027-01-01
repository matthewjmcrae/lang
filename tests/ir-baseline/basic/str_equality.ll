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

@.str.0 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"noria\00" }
@.str.1 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"noria\00" }
@.str.2 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"other\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.5 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"ab\00" }
@.str.6 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"c\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"abc\00" }
define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.0, i32 0, i32 1
  %a.slot1 = alloca ptr
  %a.owned1 = alloca i1
  store ptr %t0, ptr %a.slot1
  store i1 true, ptr %a.owned1
  %t2 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.1, i32 0, i32 1
  %b.slot3 = alloca ptr
  %b.owned3 = alloca i1
  store ptr %t2, ptr %b.slot3
  store i1 true, ptr %b.owned3
  %t4 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.2, i32 0, i32 1
  %c.slot5 = alloca ptr
  %c.owned5 = alloca i1
  store ptr %t4, ptr %c.slot5
  store i1 true, ptr %c.owned5
  %t6 = load ptr, ptr %a.slot1
  %t7 = load ptr, ptr %b.slot3
  %t9 = call i32 @strcmp(ptr %t6, ptr %t7)
  %t8 = icmp ne i32 %t9, 0
  br i1 %t8, label %if.then0, label %if.else0
if.then0:
  %t10 = load i1, ptr %b.owned3
  br i1 %t10, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t11 = load ptr, ptr %b.slot3
  call void @__noria.rt.drop_str(ptr %t11)
  br label %drop.local.end1
drop.local.end1:
  %t12 = load i1, ptr %c.owned5
  br i1 %t12, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t13 = load ptr, ptr %c.slot5
  call void @__noria.rt.drop_str(ptr %t13)
  br label %drop.local.end2
drop.local.end2:
  %t14 = load i1, ptr %a.owned1
  br i1 %t14, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t15 = load ptr, ptr %a.slot1
  call void @__noria.rt.drop_str(ptr %t15)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t16 = load ptr, ptr %a.slot1
  %t17 = load ptr, ptr %c.slot5
  %t19 = call i32 @strcmp(ptr %t16, ptr %t17)
  %t18 = icmp eq i32 %t19, 0
  br i1 %t18, label %if.then4, label %if.else4
if.then4:
  %t20 = load i1, ptr %b.owned3
  br i1 %t20, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t21 = load ptr, ptr %b.slot3
  call void @__noria.rt.drop_str(ptr %t21)
  br label %drop.local.end5
drop.local.end5:
  %t22 = load i1, ptr %c.owned5
  br i1 %t22, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t23 = load ptr, ptr %c.slot5
  call void @__noria.rt.drop_str(ptr %t23)
  br label %drop.local.end6
drop.local.end6:
  %t24 = load i1, ptr %a.owned1
  br i1 %t24, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t25 = load ptr, ptr %a.slot1
  call void @__noria.rt.drop_str(ptr %t25)
  br label %drop.local.end7
drop.local.end7:
  ret i32 2
if.else4:
  br label %if.end4
if.end4:
  %t26 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  %t27 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.4, i32 0, i32 1
  %t29 = call i32 @strcmp(ptr %t26, ptr %t27)
  %t28 = icmp ne i32 %t29, 0
  br i1 %t28, label %if.then8, label %if.else8
if.then8:
  %t30 = load i1, ptr %b.owned3
  br i1 %t30, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t31 = load ptr, ptr %b.slot3
  call void @__noria.rt.drop_str(ptr %t31)
  br label %drop.local.end9
drop.local.end9:
  %t32 = load i1, ptr %c.owned5
  br i1 %t32, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t33 = load ptr, ptr %c.slot5
  call void @__noria.rt.drop_str(ptr %t33)
  br label %drop.local.end10
drop.local.end10:
  %t34 = load i1, ptr %a.owned1
  br i1 %t34, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t35 = load ptr, ptr %a.slot1
  call void @__noria.rt.drop_str(ptr %t35)
  br label %drop.local.end11
drop.local.end11:
  ret i32 3
if.else8:
  br label %if.end8
if.end8:
  %t36 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.5, i32 0, i32 1
  %t37 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.6, i32 0, i32 1
  %t38 = call i64 @strlen(ptr %t36)
  %t39 = call i64 @strlen(ptr %t37)
  %t40 = add i64 %t38, %t39
  %t41 = add i64 %t40, 1
  %t42 = add i64 %t41, 4
  %t43 = call ptr @malloc(i64 %t42)
  %t44 = icmp ne ptr %t43, null
  br i1 %t44, label %alloc.ok13, label %alloc.fail13
alloc.fail13:
  %t45 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t45)
  unreachable
alloc.ok13:
  store i32 1, ptr %t43
  %t46 = getelementptr i8, ptr %t43, i64 4
  call ptr @strcpy(ptr %t46, ptr %t36)
  call ptr @strcat(ptr %t46, ptr %t37)
  %t47 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.8, i32 0, i32 1
  %t49 = call i32 @strcmp(ptr %t46, ptr %t47)
  %t48 = icmp ne i32 %t49, 0
  call void @__noria.rt.drop_str(ptr %t46)
  br i1 %t48, label %if.then12, label %if.else12
if.then12:
  %t50 = load i1, ptr %b.owned3
  br i1 %t50, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t51 = load ptr, ptr %b.slot3
  call void @__noria.rt.drop_str(ptr %t51)
  br label %drop.local.end14
drop.local.end14:
  %t52 = load i1, ptr %c.owned5
  br i1 %t52, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t53 = load ptr, ptr %c.slot5
  call void @__noria.rt.drop_str(ptr %t53)
  br label %drop.local.end15
drop.local.end15:
  %t54 = load i1, ptr %a.owned1
  br i1 %t54, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t55 = load ptr, ptr %a.slot1
  call void @__noria.rt.drop_str(ptr %t55)
  br label %drop.local.end16
drop.local.end16:
  ret i32 4
if.else12:
  br label %if.end12
if.end12:
  %t56 = load i1, ptr %b.owned3
  br i1 %t56, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t57 = load ptr, ptr %b.slot3
  call void @__noria.rt.drop_str(ptr %t57)
  br label %drop.local.end17
drop.local.end17:
  %t58 = load i1, ptr %c.owned5
  br i1 %t58, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t59 = load ptr, ptr %c.slot5
  call void @__noria.rt.drop_str(ptr %t59)
  br label %drop.local.end18
drop.local.end18:
  %t60 = load i1, ptr %a.owned1
  br i1 %t60, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t61 = load ptr, ptr %a.slot1
  call void @__noria.rt.drop_str(ptr %t61)
  br label %drop.local.end19
drop.local.end19:
  ret i32 0
}

