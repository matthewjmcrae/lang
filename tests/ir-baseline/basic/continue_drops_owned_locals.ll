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
@.str.3 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"!\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"?\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.12 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"|\00" }
@.str.15 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define ptr @dots(i32 %n.param) {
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
  br label %for.cond0
for.cond0:
  %t3 = load i32, ptr %i.slot2
  %t4 = load i32, ptr %n
  %t5 = icmp slt i32 %t3, %t4
  br i1 %t5, label %for.body0, label %for.end0
for.body0:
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
  br label %for.step0
for.step0:
  %t19 = load i32, ptr %i.slot2
  %t20 = add i32 %t19, 1
  store i32 %t20, ptr %i.slot2
  br label %for.cond0
for.end0:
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

define i32 @main() {
entry:
  %kept.slot0 = alloca i32
  store i32 0, ptr %kept.slot0
  %t1 = call ptr @dots(i32 1)
  %prefix.slot2 = alloca ptr
  %prefix.owned2 = alloca i1
  store ptr %t1, ptr %prefix.slot2
  store i1 true, ptr %prefix.owned2
  br label %for.cond0
for.cond0:
  %t3 = load ptr, ptr %prefix.slot2
  %t4 = call i64 @strlen(ptr %t3)
  %t5 = trunc i64 %t4 to i32
  %t6 = icmp slt i32 %t5, 6
  br i1 %t6, label %for.body0, label %for.end0
for.body0:
  %t7 = load ptr, ptr %prefix.slot2
  %t8 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.3, i32 0, i32 1
  %t9 = call i64 @strlen(ptr %t7)
  %t10 = call i64 @strlen(ptr %t8)
  %t11 = add i64 %t9, %t10
  %t12 = add i64 %t11, 1
  %t13 = add i64 %t12, 4
  %t14 = call ptr @malloc(i64 %t13)
  %t15 = icmp ne ptr %t14, null
  br i1 %t15, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t16 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
alloc.ok1:
  store i32 1, ptr %t14
  %t17 = getelementptr i8, ptr %t14, i64 4
  call ptr @strcpy(ptr %t17, ptr %t7)
  call ptr @strcat(ptr %t17, ptr %t8)
  %text.slot18 = alloca ptr
  %text.owned18 = alloca i1
  store ptr %t17, ptr %text.slot18
  store i1 true, ptr %text.owned18
  %t19 = load ptr, ptr %prefix.slot2
  %t20 = call i64 @strlen(ptr %t19)
  %t21 = trunc i64 %t20 to i32
  %t22 = call ptr @malloc(i64 16)
  %t23 = icmp ne ptr %t22, null
  br i1 %t23, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t24 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t24)
  unreachable
alloc.ok2:
  store i64 2, ptr %t22
  %t25 = getelementptr inbounds i8, ptr %t22, i64 8
  %t26 = mul i32 0, 4
  %t27 = getelementptr i8, ptr %t25, i32 %t26
  store i32 %t21, ptr %t27
  %t28 = mul i32 1, 4
  %t29 = getelementptr i8, ptr %t25, i32 %t28
  store i32 0, ptr %t29
  %values.slot30 = alloca ptr
  %values.owned30 = alloca i1
  store ptr %t22, ptr %values.slot30
  store i1 true, ptr %values.owned30
  %t31 = load ptr, ptr %prefix.slot2
  %t32 = call i64 @strlen(ptr %t31)
  %t33 = trunc i64 %t32 to i32
  %t35 = icmp ne i32 2, 0
  br i1 %t35, label %integer.divisor.ok4, label %integer.divisor.fail4
integer.divisor.fail4:
  %t36 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t36)
  unreachable
integer.divisor.ok4:
  %t37 = icmp eq i32 %t33, -2147483648
  %t38 = icmp eq i32 2, -1
  %t39 = and i1 %t37, %t38
  %t40 = xor i1 %t39, true
  br i1 %t40, label %integer.overflow.ok5, label %integer.overflow.fail5
integer.overflow.fail5:
  %t41 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t41)
  unreachable
integer.overflow.ok5:
  %t34 = srem i32 %t33, 2
  %t42 = icmp eq i32 %t34, 0
  br i1 %t42, label %if.then3, label %if.else3
if.then3:
  %t43 = load ptr, ptr %text.slot18
  %t44 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.8, i32 0, i32 1
  %t45 = call i64 @strlen(ptr %t43)
  %t46 = call i64 @strlen(ptr %t44)
  %t47 = add i64 %t45, %t46
  %t48 = add i64 %t47, 1
  %t49 = add i64 %t48, 4
  %t50 = call ptr @malloc(i64 %t49)
  %t51 = icmp ne ptr %t50, null
  br i1 %t51, label %alloc.ok6, label %alloc.fail6
alloc.fail6:
  %t52 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t52)
  unreachable
alloc.ok6:
  store i32 1, ptr %t50
  %t53 = getelementptr i8, ptr %t50, i64 4
  call ptr @strcpy(ptr %t53, ptr %t43)
  call ptr @strcat(ptr %t53, ptr %t44)
  %inner.slot54 = alloca ptr
  %inner.owned54 = alloca i1
  store ptr %t53, ptr %inner.slot54
  store i1 true, ptr %inner.owned54
  %t55 = load ptr, ptr %inner.slot54
  %t56 = call i64 @strlen(ptr %t55)
  %t57 = trunc i64 %t56 to i32
  %t58 = call ptr @malloc(i64 12)
  %t59 = icmp ne ptr %t58, null
  br i1 %t59, label %alloc.ok7, label %alloc.fail7
alloc.fail7:
  %t60 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t60)
  unreachable
alloc.ok7:
  store i64 1, ptr %t58
  %t61 = getelementptr inbounds i8, ptr %t58, i64 8
  %t62 = mul i32 0, 4
  %t63 = getelementptr i8, ptr %t61, i32 %t62
  store i32 %t57, ptr %t63
  %more.slot64 = alloca ptr
  %more.owned64 = alloca i1
  store ptr %t58, ptr %more.slot64
  store i1 true, ptr %more.owned64
  %t65 = load i1, ptr %more.owned64
  br i1 %t65, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t66 = load ptr, ptr %more.slot64
  %t67 = load i64, ptr %t66
  call void @free(ptr %t66)
  br label %drop.local.end8
drop.local.end8:
  %t68 = load i1, ptr %inner.owned54
  br i1 %t68, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t69 = load ptr, ptr %inner.slot54
  call void @__noria.rt.drop_str(ptr %t69)
  br label %drop.local.end9
drop.local.end9:
  %t70 = load i1, ptr %values.owned30
  br i1 %t70, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t71 = load ptr, ptr %values.slot30
  %t72 = load i64, ptr %t71
  call void @free(ptr %t71)
  br label %drop.local.end10
drop.local.end10:
  %t73 = load i1, ptr %text.owned18
  br i1 %t73, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t74 = load ptr, ptr %text.slot18
  call void @__noria.rt.drop_str(ptr %t74)
  br label %drop.local.end11
drop.local.end11:
  br label %for.step0
if.else3:
  br label %if.end3
if.end3:
  %t75 = load i32, ptr %kept.slot0
  %t76 = load ptr, ptr %text.slot18
  %t77 = call i64 @strlen(ptr %t76)
  %t78 = trunc i64 %t77 to i32
  %t79 = add i32 %t75, %t78
  %t80 = load ptr, ptr %values.slot30
  %t81 = load i64, ptr %t80
  %t82 = trunc i64 %t81 to i32
  %t83 = add i32 %t79, %t82
  store i32 %t83, ptr %kept.slot0
  %t84 = load i1, ptr %values.owned30
  br i1 %t84, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t85 = load ptr, ptr %values.slot30
  %t86 = load i64, ptr %t85
  call void @free(ptr %t85)
  br label %drop.local.end12
drop.local.end12:
  %t87 = load i1, ptr %text.owned18
  br i1 %t87, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t88 = load ptr, ptr %text.slot18
  call void @__noria.rt.drop_str(ptr %t88)
  br label %drop.local.end13
drop.local.end13:
  br label %for.step0
for.step0:
  %t89 = load ptr, ptr %prefix.slot2
  %t90 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.11, i32 0, i32 1
  %t91 = call i64 @strlen(ptr %t89)
  %t92 = call i64 @strlen(ptr %t90)
  %t93 = add i64 %t91, %t92
  %t94 = add i64 %t93, 1
  %t95 = add i64 %t94, 4
  %t96 = call ptr @malloc(i64 %t95)
  %t97 = icmp ne ptr %t96, null
  br i1 %t97, label %alloc.ok14, label %alloc.fail14
alloc.fail14:
  %t98 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t98)
  unreachable
alloc.ok14:
  store i32 1, ptr %t96
  %t99 = getelementptr i8, ptr %t96, i64 4
  call ptr @strcpy(ptr %t99, ptr %t89)
  call ptr @strcat(ptr %t99, ptr %t90)
  %t100 = load i1, ptr %prefix.owned2
  br i1 %t100, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t101 = load ptr, ptr %prefix.slot2
  call void @__noria.rt.drop_str(ptr %t101)
  br label %drop.local.end15
drop.local.end15:
  store ptr %t99, ptr %prefix.slot2
  store i1 true, ptr %prefix.owned2
  br label %for.cond0
for.end0:
  %t102 = load i1, ptr %prefix.owned2
  br i1 %t102, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t103 = load ptr, ptr %prefix.slot2
  call void @__noria.rt.drop_str(ptr %t103)
  br label %drop.local.end16
drop.local.end16:
  %laps.slot104 = alloca i32
  store i32 0, ptr %laps.slot104
  br label %while.cond17
while.cond17:
  %t105 = load i32, ptr %laps.slot104
  %t106 = icmp slt i32 %t105, 4
  br i1 %t106, label %while.body17, label %while.end17
while.body17:
  %t107 = load i32, ptr %laps.slot104
  %t108 = add i32 %t107, 1
  store i32 %t108, ptr %laps.slot104
  %t109 = load i32, ptr %laps.slot104
  %t110 = call ptr @dots(i32 %t109)
  %text.slot111 = alloca ptr
  %text.owned111 = alloca i1
  store ptr %t110, ptr %text.slot111
  store i1 true, ptr %text.owned111
  %t112 = load i32, ptr %laps.slot104
  %t113 = call ptr @malloc(i64 12)
  %t114 = icmp ne ptr %t113, null
  br i1 %t114, label %alloc.ok18, label %alloc.fail18
alloc.fail18:
  %t115 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t115)
  unreachable
alloc.ok18:
  store i64 1, ptr %t113
  %t116 = getelementptr inbounds i8, ptr %t113, i64 8
  %t117 = mul i32 0, 4
  %t118 = getelementptr i8, ptr %t116, i32 %t117
  store i32 %t112, ptr %t118
  %values.slot119 = alloca ptr
  %values.owned119 = alloca i1
  store ptr %t113, ptr %values.slot119
  store i1 true, ptr %values.owned119
  %t120 = load i32, ptr %laps.slot104
  %t121 = icmp eq i32 %t120, 2
  br i1 %t121, label %if.then19, label %if.else19
if.then19:
  %t122 = load i1, ptr %values.owned119
  br i1 %t122, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t123 = load ptr, ptr %values.slot119
  %t124 = load i64, ptr %t123
  call void @free(ptr %t123)
  br label %drop.local.end20
drop.local.end20:
  %t125 = load i1, ptr %text.owned111
  br i1 %t125, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t126 = load ptr, ptr %text.slot111
  call void @__noria.rt.drop_str(ptr %t126)
  br label %drop.local.end21
drop.local.end21:
  br label %while.cond17
if.else19:
  br label %if.end19
if.end19:
  %t127 = load i32, ptr %kept.slot0
  %t128 = load ptr, ptr %text.slot111
  %t129 = call i64 @strlen(ptr %t128)
  %t130 = trunc i64 %t129 to i32
  %t131 = add i32 %t127, %t130
  store i32 %t131, ptr %kept.slot0
  %t132 = load i1, ptr %values.owned119
  br i1 %t132, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t133 = load ptr, ptr %values.slot119
  %t134 = load i64, ptr %t133
  call void @free(ptr %t133)
  br label %drop.local.end22
drop.local.end22:
  %t135 = load i1, ptr %text.owned111
  br i1 %t135, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t136 = load ptr, ptr %text.slot111
  call void @__noria.rt.drop_str(ptr %t136)
  br label %drop.local.end23
drop.local.end23:
  br label %while.cond17
while.end17:
  %outer.slot137 = alloca i32
  store i32 0, ptr %outer.slot137
  br label %for.cond24
for.cond24:
  %t138 = load i32, ptr %outer.slot137
  %t139 = icmp slt i32 %t138, 3
  br i1 %t139, label %for.body24, label %for.end24
for.body24:
  %t140 = load i32, ptr %outer.slot137
  %t141 = add i32 %t140, 1
  %t142 = call ptr @dots(i32 %t141)
  %row.slot143 = alloca ptr
  %row.owned143 = alloca i1
  store ptr %t142, ptr %row.slot143
  store i1 true, ptr %row.owned143
  %inner.slot144 = alloca i32
  store i32 0, ptr %inner.slot144
  br label %for.cond25
for.cond25:
  %t145 = load i32, ptr %inner.slot144
  %t146 = icmp slt i32 %t145, 2
  br i1 %t146, label %for.body25, label %for.end25
for.body25:
  %t147 = load ptr, ptr %row.slot143
  %t148 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.14, i32 0, i32 1
  %t149 = call i64 @strlen(ptr %t147)
  %t150 = call i64 @strlen(ptr %t148)
  %t151 = add i64 %t149, %t150
  %t152 = add i64 %t151, 1
  %t153 = add i64 %t152, 4
  %t154 = call ptr @malloc(i64 %t153)
  %t155 = icmp ne ptr %t154, null
  br i1 %t155, label %alloc.ok26, label %alloc.fail26
alloc.fail26:
  %t156 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t156)
  unreachable
alloc.ok26:
  store i32 1, ptr %t154
  %t157 = getelementptr i8, ptr %t154, i64 4
  call ptr @strcpy(ptr %t157, ptr %t147)
  call ptr @strcat(ptr %t157, ptr %t148)
  %cell.slot158 = alloca ptr
  %cell.owned158 = alloca i1
  store ptr %t157, ptr %cell.slot158
  store i1 true, ptr %cell.owned158
  %t159 = load i32, ptr %inner.slot144
  %t160 = icmp eq i32 %t159, 0
  br i1 %t160, label %if.then27, label %if.else27
if.then27:
  %t161 = load i1, ptr %cell.owned158
  br i1 %t161, label %drop.local.body28, label %drop.local.end28
drop.local.body28:
  %t162 = load ptr, ptr %cell.slot158
  call void @__noria.rt.drop_str(ptr %t162)
  br label %drop.local.end28
drop.local.end28:
  br label %for.step25
if.else27:
  br label %if.end27
if.end27:
  %t163 = load i32, ptr %kept.slot0
  %t164 = load ptr, ptr %cell.slot158
  %t165 = call i64 @strlen(ptr %t164)
  %t166 = trunc i64 %t165 to i32
  %t167 = add i32 %t163, %t166
  store i32 %t167, ptr %kept.slot0
  %t168 = load i1, ptr %cell.owned158
  br i1 %t168, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t169 = load ptr, ptr %cell.slot158
  call void @__noria.rt.drop_str(ptr %t169)
  br label %drop.local.end29
drop.local.end29:
  br label %for.step25
for.step25:
  %t170 = load i32, ptr %inner.slot144
  %t171 = add i32 %t170, 1
  store i32 %t171, ptr %inner.slot144
  br label %for.cond25
for.end25:
  %t172 = load i32, ptr %kept.slot0
  %t173 = load ptr, ptr %row.slot143
  %t174 = call i64 @strlen(ptr %t173)
  %t175 = trunc i64 %t174 to i32
  %t176 = add i32 %t172, %t175
  store i32 %t176, ptr %kept.slot0
  %t177 = load i1, ptr %row.owned143
  br i1 %t177, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t178 = load ptr, ptr %row.slot143
  call void @__noria.rt.drop_str(ptr %t178)
  br label %drop.local.end30
drop.local.end30:
  br label %for.step24
for.step24:
  %t179 = load i32, ptr %outer.slot137
  %t180 = add i32 %t179, 1
  store i32 %t180, ptr %outer.slot137
  br label %for.cond24
for.end24:
  %t181 = load i32, ptr %kept.slot0
  %t182 = icmp ne i32 %t181, 41
  br i1 %t182, label %if.then31, label %if.else31
if.then31:
  ret i32 1
if.else31:
  br label %if.end31
if.end31:
  ret i32 0
}

