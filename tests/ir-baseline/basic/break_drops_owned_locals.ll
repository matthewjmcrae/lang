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
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"!\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.10 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"|\00" }
@.str.11 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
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
  %rounds.slot0 = alloca i32
  store i32 0, ptr %rounds.slot0
  %t1 = call ptr @dots(i32 2)
  %prefix.slot2 = alloca ptr
  %prefix.owned2 = alloca i1
  store ptr %t1, ptr %prefix.slot2
  store i1 true, ptr %prefix.owned2
  br label %for.cond0
for.cond0:
  %t3 = load i32, ptr %rounds.slot0
  %t4 = icmp slt i32 %t3, 50
  br i1 %t4, label %for.body0, label %for.end0
for.body0:
  %t5 = load ptr, ptr %prefix.slot2
  %t6 = load i32, ptr %rounds.slot0
  %t7 = call ptr @dots(i32 %t6)
  %t8 = call i64 @strlen(ptr %t5)
  %t9 = call i64 @strlen(ptr %t7)
  %t10 = add i64 %t8, %t9
  %t11 = add i64 %t10, 1
  %t12 = add i64 %t11, 4
  %t13 = call ptr @malloc(i64 %t12)
  %t14 = icmp ne ptr %t13, null
  br i1 %t14, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t15 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
alloc.ok1:
  store i32 1, ptr %t13
  %t16 = getelementptr i8, ptr %t13, i64 4
  call ptr @strcpy(ptr %t16, ptr %t5)
  call ptr @strcat(ptr %t16, ptr %t7)
  call void @__noria.rt.drop_str(ptr %t7)
  %text.slot17 = alloca ptr
  %text.owned17 = alloca i1
  store ptr %t16, ptr %text.slot17
  store i1 true, ptr %text.owned17
  %t18 = load i32, ptr %rounds.slot0
  %t19 = load i32, ptr %rounds.slot0
  %t20 = add i32 %t19, 1
  %t21 = call ptr @malloc(i64 16)
  %t22 = icmp ne ptr %t21, null
  br i1 %t22, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t23 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
alloc.ok2:
  store i64 2, ptr %t21
  %t24 = getelementptr inbounds i8, ptr %t21, i64 8
  %t25 = mul i32 0, 4
  %t26 = getelementptr i8, ptr %t24, i32 %t25
  store i32 %t18, ptr %t26
  %t27 = mul i32 1, 4
  %t28 = getelementptr i8, ptr %t24, i32 %t27
  store i32 %t20, ptr %t28
  %values.slot29 = alloca ptr
  %values.owned29 = alloca i1
  store ptr %t21, ptr %values.slot29
  store i1 true, ptr %values.owned29
  %t30 = load ptr, ptr %text.slot17
  %t31 = call i64 @strlen(ptr %t30)
  %t32 = trunc i64 %t31 to i32
  %t33 = icmp eq i32 %t32, 5
  br i1 %t33, label %if.then3, label %if.else3
if.then3:
  %t34 = load ptr, ptr %text.slot17
  %t35 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.5, i32 0, i32 1
  %t36 = call i64 @strlen(ptr %t34)
  %t37 = call i64 @strlen(ptr %t35)
  %t38 = add i64 %t36, %t37
  %t39 = add i64 %t38, 1
  %t40 = add i64 %t39, 4
  %t41 = call ptr @malloc(i64 %t40)
  %t42 = icmp ne ptr %t41, null
  br i1 %t42, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t43 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t43)
  unreachable
alloc.ok4:
  store i32 1, ptr %t41
  %t44 = getelementptr i8, ptr %t41, i64 4
  call ptr @strcpy(ptr %t44, ptr %t34)
  call ptr @strcat(ptr %t44, ptr %t35)
  %inner.slot45 = alloca ptr
  %inner.owned45 = alloca i1
  store ptr %t44, ptr %inner.slot45
  store i1 true, ptr %inner.owned45
  %t46 = call ptr @malloc(i64 20)
  %t47 = icmp ne ptr %t46, null
  br i1 %t47, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t48 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t48)
  unreachable
alloc.ok5:
  store i64 3, ptr %t46
  %t49 = getelementptr inbounds i8, ptr %t46, i64 8
  %t50 = mul i32 0, 4
  %t51 = getelementptr i8, ptr %t49, i32 %t50
  store i32 1, ptr %t51
  %t52 = mul i32 1, 4
  %t53 = getelementptr i8, ptr %t49, i32 %t52
  store i32 2, ptr %t53
  %t54 = mul i32 2, 4
  %t55 = getelementptr i8, ptr %t49, i32 %t54
  store i32 3, ptr %t55
  %more.slot56 = alloca ptr
  %more.owned56 = alloca i1
  store ptr %t46, ptr %more.slot56
  store i1 true, ptr %more.owned56
  %t57 = load ptr, ptr %inner.slot45
  %t58 = call i64 @strlen(ptr %t57)
  %t59 = trunc i64 %t58 to i32
  %t60 = load ptr, ptr %more.slot56
  %t61 = load i64, ptr %t60
  %t62 = trunc i64 %t61 to i32
  %t63 = add i32 %t59, %t62
  %t64 = icmp eq i32 %t63, 9
  br i1 %t64, label %if.then6, label %if.else6
if.then6:
  %t65 = load i1, ptr %more.owned56
  br i1 %t65, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t66 = load ptr, ptr %more.slot56
  %t67 = load i64, ptr %t66
  call void @free(ptr %t66)
  br label %drop.local.end7
drop.local.end7:
  %t68 = load i1, ptr %inner.owned45
  br i1 %t68, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t69 = load ptr, ptr %inner.slot45
  call void @__noria.rt.drop_str(ptr %t69)
  br label %drop.local.end8
drop.local.end8:
  %t70 = load i1, ptr %values.owned29
  br i1 %t70, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t71 = load ptr, ptr %values.slot29
  %t72 = load i64, ptr %t71
  call void @free(ptr %t71)
  br label %drop.local.end9
drop.local.end9:
  %t73 = load i1, ptr %text.owned17
  br i1 %t73, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t74 = load ptr, ptr %text.slot17
  call void @__noria.rt.drop_str(ptr %t74)
  br label %drop.local.end10
drop.local.end10:
  br label %for.end0
if.else6:
  br label %if.end6
if.end6:
  %t75 = load i1, ptr %more.owned56
  br i1 %t75, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t76 = load ptr, ptr %more.slot56
  %t77 = load i64, ptr %t76
  call void @free(ptr %t76)
  br label %drop.local.end11
drop.local.end11:
  %t78 = load i1, ptr %inner.owned45
  br i1 %t78, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t79 = load ptr, ptr %inner.slot45
  call void @__noria.rt.drop_str(ptr %t79)
  br label %drop.local.end12
drop.local.end12:
  br label %if.end3
if.else3:
  br label %if.end3
if.end3:
  %t80 = load i1, ptr %values.owned29
  br i1 %t80, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t81 = load ptr, ptr %values.slot29
  %t82 = load i64, ptr %t81
  call void @free(ptr %t81)
  br label %drop.local.end13
drop.local.end13:
  %t83 = load i1, ptr %text.owned17
  br i1 %t83, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t84 = load ptr, ptr %text.slot17
  call void @__noria.rt.drop_str(ptr %t84)
  br label %drop.local.end14
drop.local.end14:
  br label %for.step0
for.step0:
  %t85 = load i32, ptr %rounds.slot0
  %t86 = add i32 %t85, 1
  store i32 %t86, ptr %rounds.slot0
  br label %for.cond0
for.end0:
  %t87 = load i1, ptr %prefix.owned2
  br i1 %t87, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t88 = load ptr, ptr %prefix.slot2
  call void @__noria.rt.drop_str(ptr %t88)
  br label %drop.local.end15
drop.local.end15:
  %t89 = load i32, ptr %rounds.slot0
  %t90 = icmp ne i32 %t89, 3
  br i1 %t90, label %if.then16, label %if.else16
if.then16:
  ret i32 1
if.else16:
  br label %if.end16
if.end16:
  %laps.slot91 = alloca i32
  store i32 0, ptr %laps.slot91
  br label %while.cond17
while.cond17:
  br i1 true, label %while.body17, label %while.end17
while.body17:
  %t92 = load i32, ptr %laps.slot91
  %t93 = call ptr @dots(i32 %t92)
  %text.slot94 = alloca ptr
  %text.owned94 = alloca i1
  store ptr %t93, ptr %text.slot94
  store i1 true, ptr %text.owned94
  %t95 = load i32, ptr %laps.slot91
  %t96 = call ptr @malloc(i64 12)
  %t97 = icmp ne ptr %t96, null
  br i1 %t97, label %alloc.ok18, label %alloc.fail18
alloc.fail18:
  %t98 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t98)
  unreachable
alloc.ok18:
  store i64 1, ptr %t96
  %t99 = getelementptr inbounds i8, ptr %t96, i64 8
  %t100 = mul i32 0, 4
  %t101 = getelementptr i8, ptr %t99, i32 %t100
  store i32 %t95, ptr %t101
  %values.slot102 = alloca ptr
  %values.owned102 = alloca i1
  store ptr %t96, ptr %values.slot102
  store i1 true, ptr %values.owned102
  %t103 = load ptr, ptr %text.slot94
  %t104 = call i64 @strlen(ptr %t103)
  %t105 = trunc i64 %t104 to i32
  %t106 = load ptr, ptr %values.slot102
  %t107 = load i64, ptr %t106
  %t108 = trunc i64 %t107 to i32
  %t109 = add i32 %t105, %t108
  %t110 = icmp eq i32 %t109, 4
  br i1 %t110, label %if.then19, label %if.else19
if.then19:
  %t111 = load i1, ptr %values.owned102
  br i1 %t111, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t112 = load ptr, ptr %values.slot102
  %t113 = load i64, ptr %t112
  call void @free(ptr %t112)
  br label %drop.local.end20
drop.local.end20:
  %t114 = load i1, ptr %text.owned94
  br i1 %t114, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t115 = load ptr, ptr %text.slot94
  call void @__noria.rt.drop_str(ptr %t115)
  br label %drop.local.end21
drop.local.end21:
  br label %while.end17
if.else19:
  br label %if.end19
if.end19:
  %t116 = load i32, ptr %laps.slot91
  %t117 = add i32 %t116, 1
  store i32 %t117, ptr %laps.slot91
  %t118 = load i1, ptr %values.owned102
  br i1 %t118, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t119 = load ptr, ptr %values.slot102
  %t120 = load i64, ptr %t119
  call void @free(ptr %t119)
  br label %drop.local.end22
drop.local.end22:
  %t121 = load i1, ptr %text.owned94
  br i1 %t121, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t122 = load ptr, ptr %text.slot94
  call void @__noria.rt.drop_str(ptr %t122)
  br label %drop.local.end23
drop.local.end23:
  br label %while.cond17
while.end17:
  %t123 = load i32, ptr %laps.slot91
  %t124 = icmp ne i32 %t123, 3
  br i1 %t124, label %if.then24, label %if.else24
if.then24:
  ret i32 2
if.else24:
  br label %if.end24
if.end24:
  %t125 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.9, i32 0, i32 1
  %joined.slot126 = alloca ptr
  %joined.owned126 = alloca i1
  store ptr %t125, ptr %joined.slot126
  store i1 true, ptr %joined.owned126
  %outer.slot127 = alloca i32
  store i32 0, ptr %outer.slot127
  br label %for.cond25
for.cond25:
  %t128 = load i32, ptr %outer.slot127
  %t129 = icmp slt i32 %t128, 3
  br i1 %t129, label %for.body25, label %for.end25
for.body25:
  %t130 = load i32, ptr %outer.slot127
  %t131 = add i32 %t130, 1
  %t132 = call ptr @dots(i32 %t131)
  %row.slot133 = alloca ptr
  %row.owned133 = alloca i1
  store ptr %t132, ptr %row.slot133
  store i1 true, ptr %row.owned133
  %inner.slot134 = alloca i32
  store i32 0, ptr %inner.slot134
  br label %for.cond26
for.cond26:
  br label %for.body26
for.body26:
  %t135 = load ptr, ptr %row.slot133
  %t136 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.10, i32 0, i32 1
  %t137 = call i64 @strlen(ptr %t135)
  %t138 = call i64 @strlen(ptr %t136)
  %t139 = add i64 %t137, %t138
  %t140 = add i64 %t139, 1
  %t141 = add i64 %t140, 4
  %t142 = call ptr @malloc(i64 %t141)
  %t143 = icmp ne ptr %t142, null
  br i1 %t143, label %alloc.ok27, label %alloc.fail27
alloc.fail27:
  %t144 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t144)
  unreachable
alloc.ok27:
  store i32 1, ptr %t142
  %t145 = getelementptr i8, ptr %t142, i64 4
  call ptr @strcpy(ptr %t145, ptr %t135)
  call ptr @strcat(ptr %t145, ptr %t136)
  %cell.slot146 = alloca ptr
  %cell.owned146 = alloca i1
  store ptr %t145, ptr %cell.slot146
  store i1 true, ptr %cell.owned146
  %t147 = load i32, ptr %inner.slot134
  %t148 = load i32, ptr %outer.slot127
  %t149 = icmp eq i32 %t147, %t148
  br i1 %t149, label %if.then28, label %if.else28
if.then28:
  %t150 = load i1, ptr %cell.owned146
  br i1 %t150, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t151 = load ptr, ptr %cell.slot146
  call void @__noria.rt.drop_str(ptr %t151)
  br label %drop.local.end29
drop.local.end29:
  br label %for.end26
if.else28:
  br label %if.end28
if.end28:
  %t152 = load i1, ptr %cell.owned146
  br i1 %t152, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t153 = load ptr, ptr %cell.slot146
  call void @__noria.rt.drop_str(ptr %t153)
  br label %drop.local.end30
drop.local.end30:
  br label %for.step26
for.step26:
  %t154 = load i32, ptr %inner.slot134
  %t155 = add i32 %t154, 1
  store i32 %t155, ptr %inner.slot134
  br label %for.cond26
for.end26:
  %t156 = load ptr, ptr %joined.slot126
  %t157 = load ptr, ptr %row.slot133
  %t158 = call i64 @strlen(ptr %t156)
  %t159 = call i64 @strlen(ptr %t157)
  %t160 = add i64 %t158, %t159
  %t161 = add i64 %t160, 1
  %t162 = add i64 %t161, 4
  %t163 = call ptr @malloc(i64 %t162)
  %t164 = icmp ne ptr %t163, null
  br i1 %t164, label %alloc.ok31, label %alloc.fail31
alloc.fail31:
  %t165 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t165)
  unreachable
alloc.ok31:
  store i32 1, ptr %t163
  %t166 = getelementptr i8, ptr %t163, i64 4
  call ptr @strcpy(ptr %t166, ptr %t156)
  call ptr @strcat(ptr %t166, ptr %t157)
  %t167 = load i1, ptr %joined.owned126
  br i1 %t167, label %drop.local.body32, label %drop.local.end32
drop.local.body32:
  %t168 = load ptr, ptr %joined.slot126
  call void @__noria.rt.drop_str(ptr %t168)
  br label %drop.local.end32
drop.local.end32:
  store ptr %t166, ptr %joined.slot126
  store i1 true, ptr %joined.owned126
  %t169 = load i1, ptr %row.owned133
  br i1 %t169, label %drop.local.body33, label %drop.local.end33
drop.local.body33:
  %t170 = load ptr, ptr %row.slot133
  call void @__noria.rt.drop_str(ptr %t170)
  br label %drop.local.end33
drop.local.end33:
  br label %for.step25
for.step25:
  %t171 = load i32, ptr %outer.slot127
  %t172 = add i32 %t171, 1
  store i32 %t172, ptr %outer.slot127
  br label %for.cond25
for.end25:
  %t173 = load ptr, ptr %joined.slot126
  %t174 = call i64 @strlen(ptr %t173)
  %t175 = trunc i64 %t174 to i32
  %t176 = icmp ne i32 %t175, 6
  br i1 %t176, label %if.then34, label %if.else34
if.then34:
  %t177 = load i1, ptr %joined.owned126
  br i1 %t177, label %drop.local.body35, label %drop.local.end35
drop.local.body35:
  %t178 = load ptr, ptr %joined.slot126
  call void @__noria.rt.drop_str(ptr %t178)
  br label %drop.local.end35
drop.local.end35:
  ret i32 3
if.else34:
  br label %if.end34
if.end34:
  %t179 = load i1, ptr %joined.owned126
  br i1 %t179, label %drop.local.body36, label %drop.local.end36
drop.local.body36:
  %t180 = load ptr, ptr %joined.slot126
  call void @__noria.rt.drop_str(ptr %t180)
  br label %drop.local.end36
drop.local.end36:
  ret i32 0
}

