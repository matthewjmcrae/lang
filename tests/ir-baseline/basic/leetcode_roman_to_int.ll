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

@.str.0 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"string index out of bounds\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"string index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"III\00" }
@.str.3 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"LVIII\00" }
@.str.4 = private unnamed_addr constant { i32, [8 x i8] } { i32 -1, [8 x i8] c"MCMXCIV\00" }
define i32 @roman_value(i32 %ch.param) {
entry:
  %ch = alloca i32
  store i32 %ch.param, ptr %ch
  %t0 = load i32, ptr %ch
  %t1 = icmp eq i32 %t0, 73
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t2 = load i32, ptr %ch
  %t3 = icmp eq i32 %t2, 86
  br i1 %t3, label %if.then1, label %if.else1
if.then1:
  ret i32 5
if.else1:
  br label %if.end1
if.end1:
  %t4 = load i32, ptr %ch
  %t5 = icmp eq i32 %t4, 88
  br i1 %t5, label %if.then2, label %if.else2
if.then2:
  ret i32 10
if.else2:
  br label %if.end2
if.end2:
  %t6 = load i32, ptr %ch
  %t7 = icmp eq i32 %t6, 76
  br i1 %t7, label %if.then3, label %if.else3
if.then3:
  ret i32 50
if.else3:
  br label %if.end3
if.end3:
  %t8 = load i32, ptr %ch
  %t9 = icmp eq i32 %t8, 67
  br i1 %t9, label %if.then4, label %if.else4
if.then4:
  ret i32 100
if.else4:
  br label %if.end4
if.end4:
  %t10 = load i32, ptr %ch
  %t11 = icmp eq i32 %t10, 68
  br i1 %t11, label %if.then5, label %if.else5
if.then5:
  ret i32 500
if.else5:
  br label %if.end5
if.end5:
  %t12 = load i32, ptr %ch
  %t13 = icmp eq i32 %t12, 77
  br i1 %t13, label %if.then6, label %if.else6
if.then6:
  ret i32 1000
if.else6:
  br label %if.end6
if.end6:
  ret i32 0
}

define i32 @roman_to_int(ptr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca ptr
  store ptr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %total.slot0 = alloca i32
  store i32 0, ptr %total.slot0
  %i.slot1 = alloca i32
  store i32 0, ptr %i.slot1
  br label %while.cond0
while.cond0:
  %t2 = load i32, ptr %i.slot1
  %t3 = load ptr, ptr %s
  %t4 = call i64 @strlen(ptr %t3)
  %t5 = trunc i64 %t4 to i32
  %t6 = icmp slt i32 %t2, %t5
  br i1 %t6, label %while.body0, label %while.end0
while.body0:
  %t7 = load ptr, ptr %s
  %t8 = load i32, ptr %i.slot1
  %t9 = call i64 @strlen(ptr %t7)
  %t10 = zext i32 %t8 to i64
  %t11 = icmp ult i64 %t10, %t9
  br i1 %t11, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
bounds.ok1:
  %t13 = getelementptr inbounds i8, ptr %t7, i32 %t8
  %t14 = load i8, ptr %t13
  %t15 = zext i8 %t14 to i32
  %t16 = call i32 @roman_value(i32 %t15)
  %current.slot17 = alloca i32
  store i32 %t16, ptr %current.slot17
  %t18 = load i32, ptr %i.slot1
  %t19 = add i32 %t18, 1
  %t20 = load ptr, ptr %s
  %t21 = call i64 @strlen(ptr %t20)
  %t22 = trunc i64 %t21 to i32
  %t23 = icmp slt i32 %t19, %t22
  br i1 %t23, label %if.then2, label %if.else2
if.then2:
  %t24 = load ptr, ptr %s
  %t25 = load i32, ptr %i.slot1
  %t26 = add i32 %t25, 1
  %t27 = call i64 @strlen(ptr %t24)
  %t28 = zext i32 %t26 to i64
  %t29 = icmp ult i64 %t28, %t27
  br i1 %t29, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t30 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
bounds.ok3:
  %t31 = getelementptr inbounds i8, ptr %t24, i32 %t26
  %t32 = load i8, ptr %t31
  %t33 = zext i8 %t32 to i32
  %t34 = call i32 @roman_value(i32 %t33)
  %next.slot35 = alloca i32
  store i32 %t34, ptr %next.slot35
  %t36 = load i32, ptr %current.slot17
  %t37 = load i32, ptr %next.slot35
  %t38 = icmp slt i32 %t36, %t37
  br i1 %t38, label %if.then4, label %if.else4
if.then4:
  %t39 = load i32, ptr %total.slot0
  %t40 = load i32, ptr %next.slot35
  %t41 = load i32, ptr %current.slot17
  %t42 = sub i32 %t40, %t41
  %t43 = add i32 %t39, %t42
  store i32 %t43, ptr %total.slot0
  %t44 = load i32, ptr %i.slot1
  %t45 = add i32 %t44, 2
  store i32 %t45, ptr %i.slot1
  br label %if.end4
if.else4:
  %t46 = load i32, ptr %total.slot0
  %t47 = load i32, ptr %current.slot17
  %t48 = add i32 %t46, %t47
  store i32 %t48, ptr %total.slot0
  %t49 = load i32, ptr %i.slot1
  %t50 = add i32 %t49, 1
  store i32 %t50, ptr %i.slot1
  br label %if.end4
if.end4:
  br label %if.end2
if.else2:
  %t51 = load i32, ptr %total.slot0
  %t52 = load i32, ptr %current.slot17
  %t53 = add i32 %t51, %t52
  store i32 %t53, ptr %total.slot0
  %t54 = load i32, ptr %i.slot1
  %t55 = add i32 %t54, 1
  store i32 %t55, ptr %i.slot1
  br label %if.end2
if.end2:
  br label %while.cond0
while.end0:
  %t56 = load i32, ptr %total.slot0
  %t57 = load i1, ptr %s.owned
  br i1 %t57, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t58 = load ptr, ptr %s
  call void @__noria.rt.drop_str(ptr %t58)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t56
}

define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.2, i32 0, i32 1
  %t1 = call i32 @roman_to_int(ptr %t0)
  %t2 = icmp ne i32 %t1, 3
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t3 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.3, i32 0, i32 1
  %t4 = call i32 @roman_to_int(ptr %t3)
  %t5 = icmp ne i32 %t4, 58
  br i1 %t5, label %if.then1, label %if.else1
if.then1:
  ret i32 2
if.else1:
  br label %if.end1
if.end1:
  %t6 = getelementptr inbounds { i32, [8 x i8] }, ptr @.str.4, i32 0, i32 1
  %t7 = call i32 @roman_to_int(ptr %t6)
  %t8 = icmp ne i32 %t7, 1994
  br i1 %t8, label %if.then2, label %if.else2
if.then2:
  ret i32 3
if.else2:
  br label %if.end2
if.end2:
  ret i32 0
}

