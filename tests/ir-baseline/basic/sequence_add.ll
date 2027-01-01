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

%sequence$s.i32$tag.arr = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [42 x i8] } { i32 -1, [42 x i8] c"sequence addition requires equal lengths\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %left.slot1 = alloca %sequence$s.i32$tag.arr
  %left.owned1 = alloca i1
  store %sequence$s.i32$tag.arr %t0, ptr %left.slot1
  store i1 true, ptr %left.owned1
  %t2 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2, i32 1)
  %t3 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t3, i32 2)
  %t4 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t4, i32 3)
  %t5 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %right.slot6 = alloca %sequence$s.i32$tag.arr
  %right.owned6 = alloca i1
  store %sequence$s.i32$tag.arr %t5, ptr %right.slot6
  store i1 true, ptr %right.owned6
  %t7 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t7, i32 4)
  %t8 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t8, i32 5)
  %t9 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t9, i32 6)
  %t10 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  %t11 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  %t12 = extractvalue %sequence$s.i32$tag.arr %t10, 0
  %t13 = extractvalue %sequence$s.i32$tag.arr %t11, 0
  %t14 = getelementptr i8, ptr %t12, i32 0
  %t15 = getelementptr i8, ptr %t13, i32 0
  %t16 = load i32, ptr %t14
  %t17 = load i32, ptr %t15
  %t18 = icmp eq i32 %t16, %t17
  br i1 %t18, label %sequence.add.length.ok0, label %sequence.add.length.fail0
sequence.add.length.fail0:
  %t19 = getelementptr inbounds { i32, [42 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
sequence.add.length.ok0:
  %t20 = alloca i32
  store i32 0, ptr %t20
  %t21 = call ptr @malloc(i64 16)
  %t22 = icmp ne ptr %t21, null
  br i1 %t22, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t23 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
alloc.ok2:
  %t24 = icmp slt i32 %t16, 4
  %t25 = select i1 %t24, i32 4, i32 %t16
  %t26 = mul i32 %t25, 4
  %t27 = sext i32 %t26 to i64
  %t28 = call ptr @malloc(i64 %t27)
  %t29 = icmp ne ptr %t28, null
  br i1 %t29, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t30 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
alloc.ok3:
  store i32 %t16, ptr %t21
  %t31 = getelementptr i8, ptr %t21, i32 4
  store i32 %t25, ptr %t31
  %t32 = getelementptr i8, ptr %t21, i32 8
  store ptr %t28, ptr %t32
  %t33 = getelementptr i8, ptr %t12, i32 8
  %t34 = load ptr, ptr %t33
  %t35 = getelementptr i8, ptr %t13, i32 8
  %t36 = load ptr, ptr %t35
  br label %sequence.add.cond1
sequence.add.cond1:
  %t37 = load i32, ptr %t20
  %t38 = icmp slt i32 %t37, %t16
  br i1 %t38, label %sequence.add.body1, label %sequence.add.end1
sequence.add.body1:
  %t39 = mul i32 %t37, 4
  %t40 = getelementptr i8, ptr %t34, i32 %t39
  %t41 = mul i32 %t37, 4
  %t42 = getelementptr i8, ptr %t36, i32 %t41
  %t43 = load i32, ptr %t40
  %t44 = load i32, ptr %t42
  %t45 = add i32 %t43, %t44
  %t46 = mul i32 %t37, 4
  %t47 = getelementptr i8, ptr %t28, i32 %t46
  store i32 %t45, ptr %t47
  %t48 = add i32 %t37, 1
  store i32 %t48, ptr %t20
  br label %sequence.add.cond1
sequence.add.end1:
  %t49 = insertvalue %sequence$s.i32$tag.arr undef, ptr %t21, 0
  %sum.slot50 = alloca %sequence$s.i32$tag.arr
  %sum.owned50 = alloca i1
  store %sequence$s.i32$tag.arr %t49, ptr %sum.slot50
  store i1 true, ptr %sum.owned50
  %t51 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  %t52 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t51)
  %t53 = icmp ne i32 %t52, 3
  br i1 %t53, label %if.then4, label %if.else4
if.then4:
  %t54 = load i1, ptr %sum.owned50
  br i1 %t54, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t55 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t55)
  br label %drop.local.end5
drop.local.end5:
  %t56 = load i1, ptr %right.owned6
  br i1 %t56, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t57 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t57)
  br label %drop.local.end6
drop.local.end6:
  %t58 = load i1, ptr %left.owned1
  br i1 %t58, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t59 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t59)
  br label %drop.local.end7
drop.local.end7:
  ret i32 1
if.else4:
  br label %if.end4
if.end4:
  %t60 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  %t61 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t60, i32 0)
  %t62 = icmp ne i32 %t61, 5
  br i1 %t62, label %or.short9, label %or.rhs9
or.short9:
  br label %or.end9
or.rhs9:
  %t63 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  %t64 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t63, i32 1)
  %t65 = icmp ne i32 %t64, 7
  br label %or.rhs.join9
or.rhs.join9:
  br label %or.end9
or.end9:
  %t66 = phi i1 [ true, %or.short9 ], [ %t65, %or.rhs.join9 ]
  br i1 %t66, label %or.short10, label %or.rhs10
or.short10:
  br label %or.end10
or.rhs10:
  %t67 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  %t68 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t67, i32 2)
  %t69 = icmp ne i32 %t68, 9
  br label %or.rhs.join10
or.rhs.join10:
  br label %or.end10
or.end10:
  %t70 = phi i1 [ true, %or.short10 ], [ %t69, %or.rhs.join10 ]
  br i1 %t70, label %if.then8, label %if.else8
if.then8:
  %t71 = load i1, ptr %sum.owned50
  br i1 %t71, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t72 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t72)
  br label %drop.local.end11
drop.local.end11:
  %t73 = load i1, ptr %right.owned6
  br i1 %t73, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t74 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t74)
  br label %drop.local.end12
drop.local.end12:
  %t75 = load i1, ptr %left.owned1
  br i1 %t75, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t76 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t76)
  br label %drop.local.end13
drop.local.end13:
  ret i32 2
if.else8:
  br label %if.end8
if.end8:
  %t77 = load i1, ptr %sum.owned50
  br i1 %t77, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t78 = load %sequence$s.i32$tag.arr, ptr %sum.slot50
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t78)
  br label %drop.local.end14
drop.local.end14:
  %t79 = load i1, ptr %right.owned6
  br i1 %t79, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t80 = load %sequence$s.i32$tag.arr, ptr %right.slot6
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t80)
  br label %drop.local.end15
drop.local.end15:
  %t81 = load i1, ptr %left.owned1
  br i1 %t81, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t82 = load %sequence$s.i32$tag.arr, ptr %left.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t82)
  br label %drop.local.end16
drop.local.end16:
  ret i32 0
}

define ptr @alloc_bytes(i32 %size.param) {
entry:
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load i32, ptr %size
  %t1 = sext i32 %t0 to i64
  %t2 = call ptr @malloc(i64 %t1)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  ret ptr %t2
}

define i32 @load_i32_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define ptr @load_ptr_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load ptr, ptr %t3
  ret ptr %t4
}

define i1 @ptr_eq(ptr %a.param, ptr %b.param) {
entry:
  %a = alloca ptr
  store ptr %a.param, ptr %a
  %b = alloca ptr
  store ptr %b.param, ptr %b
  %t0 = load ptr, ptr %a
  %t1 = load ptr, ptr %b
  %t2 = icmp eq ptr %t0, %t1
  ret i1 %t2
}

define ptr @realloc_bytes(ptr %p.param, i32 %size.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %size
  %t2 = sext i32 %t1 to i64
  %t3 = call ptr @realloc(ptr %t0, i64 %t2)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  ret ptr %t3
}

define i32 @release_bytes(ptr %p.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %t0 = load ptr, ptr %p
  call void @free(ptr %t0)
  ret i32 0
}

define i32 @store_i32_at(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

define i32 @store_ptr_at(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca ptr
  store ptr %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = mul i32 %t1, 8
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store ptr %t2, ptr %t4
  ret i32 0
}

define %sequence$s.i32$tag.arr @__noria_sequence_clone$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.i32()
  %t16 = mul i32 %t14, %t15
  %bytes.slot17 = alloca i32
  store i32 %t16, ptr %bytes.slot17
  %t18 = load i32, ptr %bytes.slot17
  %t19 = call ptr @alloc_bytes(i32 %t18)
  %data.slot20 = alloca ptr
  store ptr %t19, ptr %data.slot20
  %t21 = load ptr, ptr %header.slot13
  %t22 = load i32, ptr %len.slot5
  %t23 = call i32 @store_i32_at(ptr %t21, i32 0, i32 %t22)
  %init0.slot24 = alloca i32
  store i32 %t23, ptr %init0.slot24
  %t25 = load ptr, ptr %header.slot13
  %t26 = load i32, ptr %cap.slot11
  %t27 = call i32 @store_i32_at(ptr %t25, i32 1, i32 %t26)
  %init1.slot28 = alloca i32
  store i32 %t27, ptr %init1.slot28
  %t29 = load ptr, ptr %header.slot13
  %t30 = load ptr, ptr %data.slot20
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 1, ptr %t30)
  %init2.slot32 = alloca i32
  store i32 %t31, ptr %init2.slot32
  %t33 = load %sequence$s.i32$tag.arr, ptr %s
  %t34 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t34, i32 0, i32 0
  %t36 = load ptr, ptr %t35
  %t37 = call ptr @load_ptr_at(ptr %t36, i32 1)
  %old_data.slot38 = alloca ptr
  store ptr %t37, ptr %old_data.slot38
  %i.slot39 = alloca i32
  store i32 0, ptr %i.slot39
  br label %while.cond0
while.cond0:
  %t40 = load i32, ptr %i.slot39
  %t41 = load i32, ptr %len.slot5
  %t42 = icmp slt i32 %t40, %t41
  br i1 %t42, label %while.body0, label %while.end0
while.body0:
  %t43 = load ptr, ptr %old_data.slot38
  %t44 = load i32, ptr %i.slot39
  %t45 = call i32 @load_at$s.i32(ptr %t43, i32 %t44)
  %elem.slot46 = alloca i32
  store i32 %t45, ptr %elem.slot46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load i32, ptr %elem.slot46
  %t50 = call i32 @store_at$s.i32(ptr %t47, i32 %t48, i32 %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  br label %while.cond0
while.end0:
  %t54 = alloca %sequence$s.i32$tag.arr
  %t55 = load ptr, ptr %header.slot13
  %t56 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %sequence$s.i32$tag.arr, ptr %t54
  %t58 = load i1, ptr %s.owned
  br i1 %t58, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t59 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t59)
  br label %drop.local.end1
drop.local.end1:
  ret %sequence$s.i32$tag.arr %t57
}

define void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 1)
  %data.slot11 = alloca ptr
  store ptr %t10, ptr %data.slot11
  %i.slot12 = alloca i32
  store i32 0, ptr %i.slot12
  br label %while.cond0
while.cond0:
  %t13 = load i32, ptr %i.slot12
  %t14 = load i32, ptr %len.slot5
  %t15 = icmp slt i32 %t13, %t14
  br i1 %t15, label %while.body0, label %while.end0
while.body0:
  %t16 = load ptr, ptr %data.slot11
  %t17 = load i32, ptr %i.slot12
  %t18 = call i32 @drop_at$s.i32(ptr %t16, i32 %t17)
  %drop0.slot19 = alloca i32
  store i32 %t18, ptr %drop0.slot19
  %t20 = load i32, ptr %i.slot12
  %t21 = add i32 %t20, 1
  store i32 %t21, ptr %i.slot12
  br label %while.cond0
while.end0:
  %t22 = load ptr, ptr %data.slot11
  %t23 = call i32 @release_bytes(ptr %t22)
  %free_data.slot24 = alloca i32
  store i32 %t23, ptr %free_data.slot24
  %t25 = load %sequence$s.i32$tag.arr, ptr %s
  %t26 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.arr, ptr %s
  %t14 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @load_at$s.i32(ptr %t19, i32 %t20)
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t21
}

define i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.i32()
  %t5 = mul i32 %t3, %t4
  %bytes.slot6 = alloca i32
  store i32 %t5, ptr %bytes.slot6
  %t7 = load i32, ptr %bytes.slot6
  %t8 = call ptr @alloc_bytes(i32 %t7)
  %data.slot9 = alloca ptr
  store ptr %t8, ptr %data.slot9
  %t10 = load ptr, ptr %header.slot2
  %t11 = call i32 @store_i32_at(ptr %t10, i32 0, i32 0)
  %init0.slot12 = alloca i32
  store i32 %t11, ptr %init0.slot12
  %t13 = load ptr, ptr %header.slot2
  %t14 = load i32, ptr %cap.slot0
  %t15 = call i32 @store_i32_at(ptr %t13, i32 1, i32 %t14)
  %init1.slot16 = alloca i32
  store i32 %t15, ptr %init1.slot16
  %t17 = load ptr, ptr %header.slot2
  %t18 = load ptr, ptr %data.slot9
  %t19 = call i32 @store_ptr_at(ptr %t17, i32 1, ptr %t18)
  %init2.slot20 = alloca i32
  store i32 %t19, ptr %init2.slot20
  %t21 = alloca %sequence$s.i32$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.i32$tag.arr, ptr %t21
  ret %sequence$s.i32$tag.arr %t24
}

define void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = load i32, ptr %len.slot5
  %t13 = load i32, ptr %cap.slot11
  %t14 = icmp sge i32 %t12, %t13
  br i1 %t14, label %if.then0, label %if.else0
if.then0:
  %t15 = load i32, ptr %cap.slot11
  %t16 = mul i32 %t15, 2
  %new_cap.slot17 = alloca i32
  store i32 %t16, ptr %new_cap.slot17
  %t18 = load %sequence$s.i32$tag.arr, ptr %s
  %t19 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.i32()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.i32$tag.arr, ptr %s
  %t33 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.i32$tag.arr, ptr %s
  %t40 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.i32$tag.arr, ptr %s
  %t47 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load i32, ptr %value
  %t55 = call i32 @store_at$s.i32(ptr %t52, i32 %t53, i32 %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.i32$tag.arr, ptr %s
  %t58 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %s.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t66)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define i32 @drop_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
}

define i32 @load_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @store_at$s.i32(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

