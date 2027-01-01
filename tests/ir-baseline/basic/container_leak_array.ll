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

@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define ptr @heap_n(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.0, i32 0, i32 1
  %s.slot1 = alloca ptr
  %s.owned1 = alloca i1
  store ptr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %i.slot2 = alloca i32
  store i32 0, ptr %i.slot2
  br label %while.cond0
while.cond0:
  %t3 = load i32, ptr %i.slot2
  %t4 = load i32, ptr %n
  %t5 = icmp slt i32 %t3, %t4
  br i1 %t5, label %while.body0, label %while.end0
while.body0:
  %t6 = load ptr, ptr %s.slot1
  %t7 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t8 = call i64 @strlen(ptr %t6)
  %t9 = call i64 @strlen(ptr %t7)
  %t10 = add i64 %t8, %t9
  %t11 = add i64 %t10, 1
  %t12 = add i64 %t11, 4
  %t13 = call ptr @malloc(i64 %t12)
  %t14 = icmp ne ptr %t13, null
  br i1 %t14, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t15 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
alloc.ok1:
  store i32 1, ptr %t13
  %t16 = getelementptr i8, ptr %t13, i64 4
  call ptr @strcpy(ptr %t16, ptr %t6)
  call ptr @strcat(ptr %t16, ptr %t7)
  %t17 = load i1, ptr %s.owned1
  br i1 %t17, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t18 = load ptr, ptr %s.slot1
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end2
drop.local.end2:
  store ptr %t16, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t19 = load i32, ptr %i.slot2
  %t20 = add i32 %t19, 1
  store i32 %t20, ptr %i.slot2
  br label %while.cond0
while.end0:
  %t21 = load ptr, ptr %s.slot1
  %t22 = load i1, ptr %s.owned1
  %return.result3 = alloca ptr
  br i1 %t22, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %s.owned1
  store ptr %t21, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t23 = call ptr @__noria.rt.clone_str(ptr %t21)
  store ptr %t23, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t24 = load ptr, ptr %return.result3
  %t25 = load i1, ptr %s.owned1
  br i1 %t25, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t26 = load ptr, ptr %s.slot1
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t24
}

define i32 @check_i32() {
entry:
  %t0 = call ptr @malloc(i64 20)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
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
  %t13 = zext i32 1 to i64
  %t14 = icmp ult i64 %t13, %t12
  br i1 %t14, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
bounds.ok1:
  %t16 = getelementptr inbounds i8, ptr %t11, i64 8
  %t17 = mul i32 1, 4
  %t18 = getelementptr i8, ptr %t16, i32 %t17
  store i32 20, ptr %t18
  %t19 = load ptr, ptr %a.slot10
  %t20 = load i64, ptr %t19
  %t21 = mul i64 %t20, 4
  %t22 = add i64 %t21, 8
  %t23 = call ptr @malloc(i64 %t22)
  %t24 = icmp ne ptr %t23, null
  br i1 %t24, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t25 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t25)
  unreachable
alloc.ok2:
  store i64 %t20, ptr %t23
  %t26 = getelementptr inbounds i8, ptr %t19, i64 8
  %t27 = getelementptr inbounds i8, ptr %t23, i64 8
  %t28 = alloca i64
  store i64 0, ptr %t28
  br label %array.clone.cond3
array.clone.cond3:
  %t29 = load i64, ptr %t28
  %t30 = icmp ult i64 %t29, %t20
  br i1 %t30, label %array.clone.body3, label %array.clone.end3
array.clone.body3:
  %t31 = trunc i64 %t29 to i32
  %t32 = mul i32 %t31, 4
  %t33 = getelementptr i8, ptr %t26, i32 %t32
  %t34 = load i32, ptr %t33
  %t35 = mul i32 %t31, 4
  %t36 = getelementptr i8, ptr %t27, i32 %t35
  store i32 %t34, ptr %t36
  %t37 = add i64 %t29, 1
  store i64 %t37, ptr %t28
  br label %array.clone.cond3
array.clone.end3:
  %copy.slot38 = alloca ptr
  %copy.owned38 = alloca i1
  store ptr %t23, ptr %copy.slot38
  store i1 true, ptr %copy.owned38
  %t39 = load ptr, ptr %copy.slot38
  %t40 = load i64, ptr %t39
  %t41 = zext i32 0 to i64
  %t42 = icmp ult i64 %t41, %t40
  br i1 %t42, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t43 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t43)
  unreachable
bounds.ok4:
  %t44 = getelementptr inbounds i8, ptr %t39, i64 8
  %t45 = mul i32 0, 4
  %t46 = getelementptr i8, ptr %t44, i32 %t45
  store i32 9, ptr %t46
  %t47 = call ptr @malloc(i64 16)
  %t48 = icmp ne ptr %t47, null
  br i1 %t48, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t49 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t49)
  unreachable
alloc.ok5:
  store i64 2, ptr %t47
  %t50 = getelementptr inbounds i8, ptr %t47, i64 8
  %t51 = mul i32 0, 4
  %t52 = getelementptr i8, ptr %t50, i32 %t51
  store i32 4, ptr %t52
  %t53 = mul i32 1, 4
  %t54 = getelementptr i8, ptr %t50, i32 %t53
  store i32 5, ptr %t54
  %t55 = load i1, ptr %a.owned10
  br i1 %t55, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t56 = load ptr, ptr %a.slot10
  %t57 = load i64, ptr %t56
  call void @free(ptr %t56)
  br label %drop.local.end6
drop.local.end6:
  store ptr %t47, ptr %a.slot10
  store i1 true, ptr %a.owned10
  br i1 true, label %if.then7, label %if.else7
if.then7:
  %t58 = call ptr @malloc(i64 20)
  %t59 = icmp ne ptr %t58, null
  br i1 %t59, label %alloc.ok8, label %alloc.fail8
alloc.fail8:
  %t60 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t60)
  unreachable
alloc.ok8:
  store i64 3, ptr %t58
  %t61 = getelementptr inbounds i8, ptr %t58, i64 8
  %t62 = mul i32 0, 4
  %t63 = getelementptr i8, ptr %t61, i32 %t62
  store i32 7, ptr %t63
  %t64 = mul i32 1, 4
  %t65 = getelementptr i8, ptr %t61, i32 %t64
  store i32 8, ptr %t65
  %t66 = mul i32 2, 4
  %t67 = getelementptr i8, ptr %t61, i32 %t66
  store i32 9, ptr %t67
  %nested.slot68 = alloca ptr
  %nested.owned68 = alloca i1
  store ptr %t58, ptr %nested.slot68
  store i1 true, ptr %nested.owned68
  %t69 = load ptr, ptr %nested.slot68
  %t70 = load i64, ptr %t69
  %t71 = trunc i64 %t70 to i32
  %t72 = icmp ne i32 %t71, 3
  br i1 %t72, label %if.then9, label %if.else9
if.then9:
  %t73 = load i1, ptr %nested.owned68
  br i1 %t73, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t74 = load ptr, ptr %nested.slot68
  %t75 = load i64, ptr %t74
  call void @free(ptr %t74)
  br label %drop.local.end10
drop.local.end10:
  %t76 = load i1, ptr %copy.owned38
  br i1 %t76, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t77 = load ptr, ptr %copy.slot38
  %t78 = load i64, ptr %t77
  call void @free(ptr %t77)
  br label %drop.local.end11
drop.local.end11:
  %t79 = load i1, ptr %a.owned10
  br i1 %t79, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t80 = load ptr, ptr %a.slot10
  %t81 = load i64, ptr %t80
  call void @free(ptr %t80)
  br label %drop.local.end12
drop.local.end12:
  ret i32 1
if.else9:
  br label %if.end9
if.end9:
  %t82 = load i1, ptr %nested.owned68
  br i1 %t82, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t83 = load ptr, ptr %nested.slot68
  %t84 = load i64, ptr %t83
  call void @free(ptr %t83)
  br label %drop.local.end13
drop.local.end13:
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  %t85 = load ptr, ptr %a.slot10
  %t86 = load i64, ptr %t85
  %t87 = trunc i64 %t86 to i32
  %t88 = icmp ne i32 %t87, 2
  br i1 %t88, label %or.short15, label %or.rhs15
or.short15:
  br label %or.end15
or.rhs15:
  %t89 = load ptr, ptr %copy.slot38
  %t90 = load i64, ptr %t89
  %t91 = zext i32 0 to i64
  %t92 = icmp ult i64 %t91, %t90
  br i1 %t92, label %bounds.ok16, label %bounds.fail16
bounds.fail16:
  %t93 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t93)
  unreachable
bounds.ok16:
  %t94 = getelementptr inbounds i8, ptr %t89, i64 8
  %t95 = mul i32 0, 4
  %t96 = getelementptr i8, ptr %t94, i32 %t95
  %t97 = load i32, ptr %t96
  %t98 = icmp ne i32 %t97, 9
  br label %or.rhs.join15
or.rhs.join15:
  br label %or.end15
or.end15:
  %t99 = phi i1 [ true, %or.short15 ], [ %t98, %or.rhs.join15 ]
  br i1 %t99, label %or.short17, label %or.rhs17
or.short17:
  br label %or.end17
or.rhs17:
  %t100 = load ptr, ptr %copy.slot38
  %t101 = load i64, ptr %t100
  %t102 = zext i32 1 to i64
  %t103 = icmp ult i64 %t102, %t101
  br i1 %t103, label %bounds.ok18, label %bounds.fail18
bounds.fail18:
  %t104 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t104)
  unreachable
bounds.ok18:
  %t105 = getelementptr inbounds i8, ptr %t100, i64 8
  %t106 = mul i32 1, 4
  %t107 = getelementptr i8, ptr %t105, i32 %t106
  %t108 = load i32, ptr %t107
  %t109 = icmp ne i32 %t108, 20
  br label %or.rhs.join17
or.rhs.join17:
  br label %or.end17
or.end17:
  %t110 = phi i1 [ true, %or.short17 ], [ %t109, %or.rhs.join17 ]
  br i1 %t110, label %if.then14, label %if.else14
if.then14:
  %t111 = load i1, ptr %copy.owned38
  br i1 %t111, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t112 = load ptr, ptr %copy.slot38
  %t113 = load i64, ptr %t112
  call void @free(ptr %t112)
  br label %drop.local.end19
drop.local.end19:
  %t114 = load i1, ptr %a.owned10
  br i1 %t114, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t115 = load ptr, ptr %a.slot10
  %t116 = load i64, ptr %t115
  call void @free(ptr %t115)
  br label %drop.local.end20
drop.local.end20:
  ret i32 1
if.else14:
  br label %if.end14
if.end14:
  %t117 = load i1, ptr %copy.owned38
  br i1 %t117, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t118 = load ptr, ptr %copy.slot38
  %t119 = load i64, ptr %t118
  call void @free(ptr %t118)
  br label %drop.local.end21
drop.local.end21:
  %t120 = load i1, ptr %a.owned10
  br i1 %t120, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t121 = load ptr, ptr %a.slot10
  %t122 = load i64, ptr %t121
  call void @free(ptr %t121)
  br label %drop.local.end22
drop.local.end22:
  ret i32 0
}

define i32 @check_str() {
entry:
  %t0 = call ptr @heap_n(i32 1)
  %t1 = call ptr @heap_n(i32 2)
  %t2 = call ptr @heap_n(i32 3)
  %t3 = call ptr @malloc(i64 32)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  store i64 3, ptr %t3
  %t6 = getelementptr inbounds i8, ptr %t3, i64 8
  %t7 = mul i32 0, 8
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  store ptr %t0, ptr %t8
  %t9 = mul i32 1, 8
  %t10 = getelementptr i8, ptr %t6, i32 %t9
  store ptr %t1, ptr %t10
  %t11 = mul i32 2, 8
  %t12 = getelementptr i8, ptr %t6, i32 %t11
  store ptr %t2, ptr %t12
  %a.slot13 = alloca ptr
  %a.owned13 = alloca i1
  store ptr %t3, ptr %a.slot13
  store i1 true, ptr %a.owned13
  %t14 = load ptr, ptr %a.slot13
  %t15 = load i64, ptr %t14
  %t16 = zext i32 1 to i64
  %t17 = icmp ult i64 %t16, %t15
  br i1 %t17, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t18 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t18)
  unreachable
bounds.ok1:
  %t19 = getelementptr inbounds i8, ptr %t14, i64 8
  %t20 = mul i32 1, 8
  %t21 = getelementptr i8, ptr %t19, i32 %t20
  %t22 = call ptr @heap_n(i32 4)
  %t23 = load ptr, ptr %t21
  call void @__noria.rt.drop_str(ptr %t23)
  store ptr %t22, ptr %t21
  %t24 = load ptr, ptr %a.slot13
  %t25 = load i64, ptr %t24
  %t26 = mul i64 %t25, 8
  %t27 = add i64 %t26, 8
  %t28 = call ptr @malloc(i64 %t27)
  %t29 = icmp ne ptr %t28, null
  br i1 %t29, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t30 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
alloc.ok2:
  store i64 %t25, ptr %t28
  %t31 = getelementptr inbounds i8, ptr %t24, i64 8
  %t32 = getelementptr inbounds i8, ptr %t28, i64 8
  %t33 = alloca i64
  store i64 0, ptr %t33
  br label %array.clone.cond3
array.clone.cond3:
  %t34 = load i64, ptr %t33
  %t35 = icmp ult i64 %t34, %t25
  br i1 %t35, label %array.clone.body3, label %array.clone.end3
array.clone.body3:
  %t36 = trunc i64 %t34 to i32
  %t37 = mul i32 %t36, 8
  %t38 = getelementptr i8, ptr %t31, i32 %t37
  %t39 = load ptr, ptr %t38
  %t40 = call ptr @__noria.rt.clone_str(ptr %t39)
  %t41 = mul i32 %t36, 8
  %t42 = getelementptr i8, ptr %t32, i32 %t41
  store ptr %t40, ptr %t42
  %t43 = add i64 %t34, 1
  store i64 %t43, ptr %t33
  br label %array.clone.cond3
array.clone.end3:
  %copy.slot44 = alloca ptr
  %copy.owned44 = alloca i1
  store ptr %t28, ptr %copy.slot44
  store i1 true, ptr %copy.owned44
  %t45 = load ptr, ptr %copy.slot44
  %t46 = load i64, ptr %t45
  %t47 = zext i32 0 to i64
  %t48 = icmp ult i64 %t47, %t46
  br i1 %t48, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t49 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t49)
  unreachable
bounds.ok4:
  %t50 = getelementptr inbounds i8, ptr %t45, i64 8
  %t51 = mul i32 0, 8
  %t52 = getelementptr i8, ptr %t50, i32 %t51
  %t53 = call ptr @heap_n(i32 5)
  %t54 = load ptr, ptr %t52
  call void @__noria.rt.drop_str(ptr %t54)
  store ptr %t53, ptr %t52
  %t55 = call ptr @heap_n(i32 6)
  %t56 = call ptr @heap_n(i32 7)
  %t57 = call ptr @malloc(i64 24)
  %t58 = icmp ne ptr %t57, null
  br i1 %t58, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t59 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t59)
  unreachable
alloc.ok5:
  store i64 2, ptr %t57
  %t60 = getelementptr inbounds i8, ptr %t57, i64 8
  %t61 = mul i32 0, 8
  %t62 = getelementptr i8, ptr %t60, i32 %t61
  store ptr %t55, ptr %t62
  %t63 = mul i32 1, 8
  %t64 = getelementptr i8, ptr %t60, i32 %t63
  store ptr %t56, ptr %t64
  %t65 = load i1, ptr %a.owned13
  br i1 %t65, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t66 = load ptr, ptr %a.slot13
  %t67 = load i64, ptr %t66
  %t68 = alloca i64
  store i64 0, ptr %t68
  br label %array.drop.cond7
array.drop.cond7:
  %t69 = load i64, ptr %t68
  %t70 = icmp ult i64 %t69, %t67
  br i1 %t70, label %array.drop.body7, label %array.drop.end7
array.drop.body7:
  %t71 = trunc i64 %t69 to i32
  %t72 = getelementptr inbounds i8, ptr %t66, i64 8
  %t73 = mul i32 %t71, 8
  %t74 = getelementptr i8, ptr %t72, i32 %t73
  %t75 = load ptr, ptr %t74
  call void @__noria.rt.drop_str(ptr %t75)
  %t76 = add i64 %t69, 1
  store i64 %t76, ptr %t68
  br label %array.drop.cond7
array.drop.end7:
  call void @free(ptr %t66)
  br label %drop.local.end6
drop.local.end6:
  store ptr %t57, ptr %a.slot13
  store i1 true, ptr %a.owned13
  br i1 true, label %if.then8, label %if.else8
if.then8:
  %t77 = call ptr @heap_n(i32 8)
  %t78 = call ptr @heap_n(i32 9)
  %t79 = call ptr @malloc(i64 24)
  %t80 = icmp ne ptr %t79, null
  br i1 %t80, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t81 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t81)
  unreachable
alloc.ok9:
  store i64 2, ptr %t79
  %t82 = getelementptr inbounds i8, ptr %t79, i64 8
  %t83 = mul i32 0, 8
  %t84 = getelementptr i8, ptr %t82, i32 %t83
  store ptr %t77, ptr %t84
  %t85 = mul i32 1, 8
  %t86 = getelementptr i8, ptr %t82, i32 %t85
  store ptr %t78, ptr %t86
  %nested.slot87 = alloca ptr
  %nested.owned87 = alloca i1
  store ptr %t79, ptr %nested.slot87
  store i1 true, ptr %nested.owned87
  %t88 = load ptr, ptr %nested.slot87
  %t89 = load i64, ptr %t88
  %t90 = trunc i64 %t89 to i32
  %t91 = icmp ne i32 %t90, 2
  br i1 %t91, label %or.short11, label %or.rhs11
or.short11:
  br label %or.end11
or.rhs11:
  %t92 = load ptr, ptr %nested.slot87
  %t93 = load i64, ptr %t92
  %t94 = zext i32 0 to i64
  %t95 = icmp ult i64 %t94, %t93
  br i1 %t95, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t96 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t96)
  unreachable
bounds.ok12:
  %t97 = getelementptr inbounds i8, ptr %t92, i64 8
  %t98 = mul i32 0, 8
  %t99 = getelementptr i8, ptr %t97, i32 %t98
  %t100 = load ptr, ptr %t99
  %t101 = call i64 @strlen(ptr %t100)
  %t102 = trunc i64 %t101 to i32
  %t103 = icmp ne i32 %t102, 8
  br label %or.rhs.join11
or.rhs.join11:
  br label %or.end11
or.end11:
  %t104 = phi i1 [ true, %or.short11 ], [ %t103, %or.rhs.join11 ]
  br i1 %t104, label %if.then10, label %if.else10
if.then10:
  %t105 = load i1, ptr %nested.owned87
  br i1 %t105, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t106 = load ptr, ptr %nested.slot87
  %t107 = load i64, ptr %t106
  %t108 = alloca i64
  store i64 0, ptr %t108
  br label %array.drop.cond14
array.drop.cond14:
  %t109 = load i64, ptr %t108
  %t110 = icmp ult i64 %t109, %t107
  br i1 %t110, label %array.drop.body14, label %array.drop.end14
array.drop.body14:
  %t111 = trunc i64 %t109 to i32
  %t112 = getelementptr inbounds i8, ptr %t106, i64 8
  %t113 = mul i32 %t111, 8
  %t114 = getelementptr i8, ptr %t112, i32 %t113
  %t115 = load ptr, ptr %t114
  call void @__noria.rt.drop_str(ptr %t115)
  %t116 = add i64 %t109, 1
  store i64 %t116, ptr %t108
  br label %array.drop.cond14
array.drop.end14:
  call void @free(ptr %t106)
  br label %drop.local.end13
drop.local.end13:
  %t117 = load i1, ptr %copy.owned44
  br i1 %t117, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t118 = load ptr, ptr %copy.slot44
  %t119 = load i64, ptr %t118
  %t120 = alloca i64
  store i64 0, ptr %t120
  br label %array.drop.cond16
array.drop.cond16:
  %t121 = load i64, ptr %t120
  %t122 = icmp ult i64 %t121, %t119
  br i1 %t122, label %array.drop.body16, label %array.drop.end16
array.drop.body16:
  %t123 = trunc i64 %t121 to i32
  %t124 = getelementptr inbounds i8, ptr %t118, i64 8
  %t125 = mul i32 %t123, 8
  %t126 = getelementptr i8, ptr %t124, i32 %t125
  %t127 = load ptr, ptr %t126
  call void @__noria.rt.drop_str(ptr %t127)
  %t128 = add i64 %t121, 1
  store i64 %t128, ptr %t120
  br label %array.drop.cond16
array.drop.end16:
  call void @free(ptr %t118)
  br label %drop.local.end15
drop.local.end15:
  %t129 = load i1, ptr %a.owned13
  br i1 %t129, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t130 = load ptr, ptr %a.slot13
  %t131 = load i64, ptr %t130
  %t132 = alloca i64
  store i64 0, ptr %t132
  br label %array.drop.cond18
array.drop.cond18:
  %t133 = load i64, ptr %t132
  %t134 = icmp ult i64 %t133, %t131
  br i1 %t134, label %array.drop.body18, label %array.drop.end18
array.drop.body18:
  %t135 = trunc i64 %t133 to i32
  %t136 = getelementptr inbounds i8, ptr %t130, i64 8
  %t137 = mul i32 %t135, 8
  %t138 = getelementptr i8, ptr %t136, i32 %t137
  %t139 = load ptr, ptr %t138
  call void @__noria.rt.drop_str(ptr %t139)
  %t140 = add i64 %t133, 1
  store i64 %t140, ptr %t132
  br label %array.drop.cond18
array.drop.end18:
  call void @free(ptr %t130)
  br label %drop.local.end17
drop.local.end17:
  ret i32 1
if.else10:
  br label %if.end10
if.end10:
  %t141 = load i1, ptr %nested.owned87
  br i1 %t141, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t142 = load ptr, ptr %nested.slot87
  %t143 = load i64, ptr %t142
  %t144 = alloca i64
  store i64 0, ptr %t144
  br label %array.drop.cond20
array.drop.cond20:
  %t145 = load i64, ptr %t144
  %t146 = icmp ult i64 %t145, %t143
  br i1 %t146, label %array.drop.body20, label %array.drop.end20
array.drop.body20:
  %t147 = trunc i64 %t145 to i32
  %t148 = getelementptr inbounds i8, ptr %t142, i64 8
  %t149 = mul i32 %t147, 8
  %t150 = getelementptr i8, ptr %t148, i32 %t149
  %t151 = load ptr, ptr %t150
  call void @__noria.rt.drop_str(ptr %t151)
  %t152 = add i64 %t145, 1
  store i64 %t152, ptr %t144
  br label %array.drop.cond20
array.drop.end20:
  call void @free(ptr %t142)
  br label %drop.local.end19
drop.local.end19:
  br label %if.end8
if.else8:
  br label %if.end8
if.end8:
  %t153 = load ptr, ptr %a.slot13
  %t154 = load i64, ptr %t153
  %t155 = trunc i64 %t154 to i32
  %t156 = icmp ne i32 %t155, 2
  br i1 %t156, label %or.short22, label %or.rhs22
or.short22:
  br label %or.end22
or.rhs22:
  %t157 = load ptr, ptr %copy.slot44
  %t158 = load i64, ptr %t157
  %t159 = trunc i64 %t158 to i32
  %t160 = icmp ne i32 %t159, 3
  br label %or.rhs.join22
or.rhs.join22:
  br label %or.end22
or.end22:
  %t161 = phi i1 [ true, %or.short22 ], [ %t160, %or.rhs.join22 ]
  br i1 %t161, label %or.short23, label %or.rhs23
or.short23:
  br label %or.end23
or.rhs23:
  %t162 = load ptr, ptr %copy.slot44
  %t163 = load i64, ptr %t162
  %t164 = zext i32 0 to i64
  %t165 = icmp ult i64 %t164, %t163
  br i1 %t165, label %bounds.ok24, label %bounds.fail24
bounds.fail24:
  %t166 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t166)
  unreachable
bounds.ok24:
  %t167 = getelementptr inbounds i8, ptr %t162, i64 8
  %t168 = mul i32 0, 8
  %t169 = getelementptr i8, ptr %t167, i32 %t168
  %t170 = load ptr, ptr %t169
  %t171 = call i64 @strlen(ptr %t170)
  %t172 = trunc i64 %t171 to i32
  %t173 = icmp ne i32 %t172, 5
  br label %or.rhs.join23
or.rhs.join23:
  br label %or.end23
or.end23:
  %t174 = phi i1 [ true, %or.short23 ], [ %t173, %or.rhs.join23 ]
  br i1 %t174, label %or.short25, label %or.rhs25
or.short25:
  br label %or.end25
or.rhs25:
  %t175 = load ptr, ptr %copy.slot44
  %t176 = load i64, ptr %t175
  %t177 = zext i32 1 to i64
  %t178 = icmp ult i64 %t177, %t176
  br i1 %t178, label %bounds.ok26, label %bounds.fail26
bounds.fail26:
  %t179 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t179)
  unreachable
bounds.ok26:
  %t180 = getelementptr inbounds i8, ptr %t175, i64 8
  %t181 = mul i32 1, 8
  %t182 = getelementptr i8, ptr %t180, i32 %t181
  %t183 = load ptr, ptr %t182
  %t184 = call i64 @strlen(ptr %t183)
  %t185 = trunc i64 %t184 to i32
  %t186 = icmp ne i32 %t185, 4
  br label %or.rhs.join25
or.rhs.join25:
  br label %or.end25
or.end25:
  %t187 = phi i1 [ true, %or.short25 ], [ %t186, %or.rhs.join25 ]
  br i1 %t187, label %if.then21, label %if.else21
if.then21:
  %t188 = load i1, ptr %copy.owned44
  br i1 %t188, label %drop.local.body27, label %drop.local.end27
drop.local.body27:
  %t189 = load ptr, ptr %copy.slot44
  %t190 = load i64, ptr %t189
  %t191 = alloca i64
  store i64 0, ptr %t191
  br label %array.drop.cond28
array.drop.cond28:
  %t192 = load i64, ptr %t191
  %t193 = icmp ult i64 %t192, %t190
  br i1 %t193, label %array.drop.body28, label %array.drop.end28
array.drop.body28:
  %t194 = trunc i64 %t192 to i32
  %t195 = getelementptr inbounds i8, ptr %t189, i64 8
  %t196 = mul i32 %t194, 8
  %t197 = getelementptr i8, ptr %t195, i32 %t196
  %t198 = load ptr, ptr %t197
  call void @__noria.rt.drop_str(ptr %t198)
  %t199 = add i64 %t192, 1
  store i64 %t199, ptr %t191
  br label %array.drop.cond28
array.drop.end28:
  call void @free(ptr %t189)
  br label %drop.local.end27
drop.local.end27:
  %t200 = load i1, ptr %a.owned13
  br i1 %t200, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t201 = load ptr, ptr %a.slot13
  %t202 = load i64, ptr %t201
  %t203 = alloca i64
  store i64 0, ptr %t203
  br label %array.drop.cond30
array.drop.cond30:
  %t204 = load i64, ptr %t203
  %t205 = icmp ult i64 %t204, %t202
  br i1 %t205, label %array.drop.body30, label %array.drop.end30
array.drop.body30:
  %t206 = trunc i64 %t204 to i32
  %t207 = getelementptr inbounds i8, ptr %t201, i64 8
  %t208 = mul i32 %t206, 8
  %t209 = getelementptr i8, ptr %t207, i32 %t208
  %t210 = load ptr, ptr %t209
  call void @__noria.rt.drop_str(ptr %t210)
  %t211 = add i64 %t204, 1
  store i64 %t211, ptr %t203
  br label %array.drop.cond30
array.drop.end30:
  call void @free(ptr %t201)
  br label %drop.local.end29
drop.local.end29:
  ret i32 1
if.else21:
  br label %if.end21
if.end21:
  %t212 = load i1, ptr %copy.owned44
  br i1 %t212, label %drop.local.body31, label %drop.local.end31
drop.local.body31:
  %t213 = load ptr, ptr %copy.slot44
  %t214 = load i64, ptr %t213
  %t215 = alloca i64
  store i64 0, ptr %t215
  br label %array.drop.cond32
array.drop.cond32:
  %t216 = load i64, ptr %t215
  %t217 = icmp ult i64 %t216, %t214
  br i1 %t217, label %array.drop.body32, label %array.drop.end32
array.drop.body32:
  %t218 = trunc i64 %t216 to i32
  %t219 = getelementptr inbounds i8, ptr %t213, i64 8
  %t220 = mul i32 %t218, 8
  %t221 = getelementptr i8, ptr %t219, i32 %t220
  %t222 = load ptr, ptr %t221
  call void @__noria.rt.drop_str(ptr %t222)
  %t223 = add i64 %t216, 1
  store i64 %t223, ptr %t215
  br label %array.drop.cond32
array.drop.end32:
  call void @free(ptr %t213)
  br label %drop.local.end31
drop.local.end31:
  %t224 = load i1, ptr %a.owned13
  br i1 %t224, label %drop.local.body33, label %drop.local.end33
drop.local.body33:
  %t225 = load ptr, ptr %a.slot13
  %t226 = load i64, ptr %t225
  %t227 = alloca i64
  store i64 0, ptr %t227
  br label %array.drop.cond34
array.drop.cond34:
  %t228 = load i64, ptr %t227
  %t229 = icmp ult i64 %t228, %t226
  br i1 %t229, label %array.drop.body34, label %array.drop.end34
array.drop.body34:
  %t230 = trunc i64 %t228 to i32
  %t231 = getelementptr inbounds i8, ptr %t225, i64 8
  %t232 = mul i32 %t230, 8
  %t233 = getelementptr i8, ptr %t231, i32 %t232
  %t234 = load ptr, ptr %t233
  call void @__noria.rt.drop_str(ptr %t234)
  %t235 = add i64 %t228, 1
  store i64 %t235, ptr %t227
  br label %array.drop.cond34
array.drop.end34:
  call void @free(ptr %t225)
  br label %drop.local.end33
drop.local.end33:
  ret i32 0
}

define i32 @main() {
entry:
  %t0 = call i32 @check_i32()
  %t1 = icmp ne i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t2 = call i32 @check_str()
  %t3 = icmp ne i32 %t2, 0
  br i1 %t3, label %if.then1, label %if.else1
if.then1:
  ret i32 2
if.else1:
  br label %if.end1
if.end1:
  ret i32 0
}

