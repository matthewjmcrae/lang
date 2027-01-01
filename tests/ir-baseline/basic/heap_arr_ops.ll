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
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
define i32 @check_push_pop() {
entry:
  %t0 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2, i32 5)
  %t3 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t3, i32 3)
  %t4 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t4, i32 7)
  %t5 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t5, i32 1)
  %t6 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t7 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6)
  %a.slot8 = alloca i32
  store i32 %t7, ptr %a.slot8
  %t9 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t10 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t9)
  %b.slot11 = alloca i32
  store i32 %t10, ptr %b.slot11
  %t12 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t13 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t12)
  %c.slot14 = alloca i32
  store i32 %t13, ptr %c.slot14
  %t15 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t16 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t15)
  %d.slot17 = alloca i32
  store i32 %t16, ptr %d.slot17
  %t18 = load i32, ptr %a.slot8
  %t19 = icmp ne i32 %t18, 1
  br i1 %t19, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t20 = load i32, ptr %b.slot11
  %t21 = icmp ne i32 %t20, 3
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t22 = phi i1 [ true, %or.short1 ], [ %t21, %or.rhs.join1 ]
  br i1 %t22, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t23 = load i32, ptr %c.slot14
  %t24 = icmp ne i32 %t23, 5
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t25 = phi i1 [ true, %or.short2 ], [ %t24, %or.rhs.join2 ]
  br i1 %t25, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t26 = load i32, ptr %d.slot17
  %t27 = icmp ne i32 %t26, 7
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t28 = phi i1 [ true, %or.short3 ], [ %t27, %or.rhs.join3 ]
  br i1 %t28, label %if.then0, label %if.else0
if.then0:
  %t29 = load i1, ptr %s.owned1
  br i1 %t29, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t30 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t30)
  br label %drop.local.end4
drop.local.end4:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t31 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t32 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t31)
  %t33 = icmp ne i32 %t32, 0
  br i1 %t33, label %if.then5, label %if.else5
if.then5:
  %t34 = load i1, ptr %s.owned1
  br i1 %t34, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t35 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t35)
  br label %drop.local.end6
drop.local.end6:
  ret i32 2
if.else5:
  br label %if.end5
if.end5:
  %t36 = load i1, ptr %s.owned1
  br i1 %t36, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t37 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t37)
  br label %drop.local.end7
drop.local.end7:
  ret i32 0
}

define i32 @check_heapify() {
entry:
  %t0 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2, i32 4)
  %t3 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t3, i32 1)
  %t4 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t4, i32 3)
  %t5 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t5, i32 2)
  %t6 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6, i32 16)
  %t7 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t7, i32 9)
  %t8 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t8, i32 10)
  %t9 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @heapify$s.i32$tag.arr(%sequence$s.i32$tag.arr %t9)
  %t10 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t11 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t10)
  %a.slot12 = alloca i32
  store i32 %t11, ptr %a.slot12
  %t13 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t14 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t13)
  %b.slot15 = alloca i32
  store i32 %t14, ptr %b.slot15
  %t16 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t17 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t16)
  %c.slot18 = alloca i32
  store i32 %t17, ptr %c.slot18
  %t19 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t20 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t19)
  %d.slot21 = alloca i32
  store i32 %t20, ptr %d.slot21
  %t22 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t23 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t22)
  %e.slot24 = alloca i32
  store i32 %t23, ptr %e.slot24
  %t25 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t26 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t25)
  %f.slot27 = alloca i32
  store i32 %t26, ptr %f.slot27
  %t28 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t29 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t28)
  %g.slot30 = alloca i32
  store i32 %t29, ptr %g.slot30
  %t31 = load i32, ptr %a.slot12
  %t32 = icmp ne i32 %t31, 1
  br i1 %t32, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t33 = load i32, ptr %b.slot15
  %t34 = icmp ne i32 %t33, 2
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t35 = phi i1 [ true, %or.short1 ], [ %t34, %or.rhs.join1 ]
  br i1 %t35, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t36 = load i32, ptr %c.slot18
  %t37 = icmp ne i32 %t36, 3
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t38 = phi i1 [ true, %or.short2 ], [ %t37, %or.rhs.join2 ]
  br i1 %t38, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t39 = load i32, ptr %d.slot21
  %t40 = icmp ne i32 %t39, 4
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t41 = phi i1 [ true, %or.short3 ], [ %t40, %or.rhs.join3 ]
  br i1 %t41, label %or.short4, label %or.rhs4
or.short4:
  br label %or.end4
or.rhs4:
  %t42 = load i32, ptr %e.slot24
  %t43 = icmp ne i32 %t42, 9
  br label %or.rhs.join4
or.rhs.join4:
  br label %or.end4
or.end4:
  %t44 = phi i1 [ true, %or.short4 ], [ %t43, %or.rhs.join4 ]
  br i1 %t44, label %or.short5, label %or.rhs5
or.short5:
  br label %or.end5
or.rhs5:
  %t45 = load i32, ptr %f.slot27
  %t46 = icmp ne i32 %t45, 10
  br label %or.rhs.join5
or.rhs.join5:
  br label %or.end5
or.end5:
  %t47 = phi i1 [ true, %or.short5 ], [ %t46, %or.rhs.join5 ]
  br i1 %t47, label %or.short6, label %or.rhs6
or.short6:
  br label %or.end6
or.rhs6:
  %t48 = load i32, ptr %g.slot30
  %t49 = icmp ne i32 %t48, 16
  br label %or.rhs.join6
or.rhs.join6:
  br label %or.end6
or.end6:
  %t50 = phi i1 [ true, %or.short6 ], [ %t49, %or.rhs.join6 ]
  br i1 %t50, label %if.then0, label %if.else0
if.then0:
  %t51 = load i1, ptr %s.owned1
  br i1 %t51, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t52 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t52)
  br label %drop.local.end7
drop.local.end7:
  ret i32 3
if.else0:
  br label %if.end0
if.end0:
  %t53 = load i1, ptr %s.owned1
  br i1 %t53, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t54 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t54)
  br label %drop.local.end8
drop.local.end8:
  ret i32 0
}

define i32 @main() {
entry:
  %t0 = call i32 @check_push_pop()
  %r1.slot1 = alloca i32
  store i32 %t0, ptr %r1.slot1
  %t2 = load i32, ptr %r1.slot1
  %t3 = icmp ne i32 %t2, 0
  br i1 %t3, label %if.then0, label %if.else0
if.then0:
  %t4 = load i32, ptr %r1.slot1
  ret i32 %t4
if.else0:
  br label %if.end0
if.end0:
  %t5 = call i32 @check_heapify()
  ret i32 %t5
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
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
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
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

define void @heapify$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 1
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6)
  br label %drop.local.end1
drop.local.end1:
  ret void
if.else0:
  br label %if.end0
if.end0:
  %t7 = load i32, ptr %len.slot2
  %t9 = icmp ne i32 2, 0
  br i1 %t9, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok2:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 2, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.overflow.ok3:
  %t8 = sdiv i32 %t7, 2
  %t16 = sub i32 %t8, 1
  %start.slot17 = alloca i32
  store i32 %t16, ptr %start.slot17
  %t18 = load i32, ptr %start.slot17
  %idx.slot19 = alloca i32
  store i32 %t18, ptr %idx.slot19
  br label %while.cond4
while.cond4:
  %t20 = load i32, ptr %idx.slot19
  %t21 = icmp sge i32 %t20, 0
  br i1 %t21, label %while.body4, label %while.end4
while.body4:
  %t22 = load i32, ptr %idx.slot19
  %i.slot23 = alloca i32
  store i32 %t22, ptr %i.slot23
  %done.slot24 = alloca i1
  store i1 false, ptr %done.slot24
  br label %while.cond5
while.cond5:
  %t25 = load i1, ptr %done.slot24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %while.body5, label %while.end5
while.body5:
  %t27 = load i32, ptr %i.slot23
  %t28 = mul i32 2, %t27
  %t29 = add i32 %t28, 1
  %left.slot30 = alloca i32
  store i32 %t29, ptr %left.slot30
  %t31 = load i32, ptr %i.slot23
  %t32 = mul i32 2, %t31
  %t33 = add i32 %t32, 2
  %right.slot34 = alloca i32
  store i32 %t33, ptr %right.slot34
  %t35 = load i32, ptr %i.slot23
  %smallest.slot36 = alloca i32
  store i32 %t35, ptr %smallest.slot36
  %t37 = load i32, ptr %left.slot30
  %t38 = load i32, ptr %len.slot2
  %t39 = icmp slt i32 %t37, %t38
  br i1 %t39, label %if.then6, label %if.else6
if.then6:
  %t40 = load %sequence$s.i32$tag.arr, ptr %s
  %t41 = load i32, ptr %left.slot30
  %t42 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t40, i32 %t41)
  %t43 = load %sequence$s.i32$tag.arr, ptr %s
  %t44 = load i32, ptr %smallest.slot36
  %t45 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t43, i32 %t44)
  %t46 = icmp slt i32 %t42, %t45
  br i1 %t46, label %if.then7, label %if.else7
if.then7:
  %t47 = load i32, ptr %left.slot30
  store i32 %t47, ptr %smallest.slot36
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  %t48 = load i32, ptr %right.slot34
  %t49 = load i32, ptr %len.slot2
  %t50 = icmp slt i32 %t48, %t49
  br i1 %t50, label %if.then8, label %if.else8
if.then8:
  %t51 = load %sequence$s.i32$tag.arr, ptr %s
  %t52 = load i32, ptr %right.slot34
  %t53 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t51, i32 %t52)
  %t54 = load %sequence$s.i32$tag.arr, ptr %s
  %t55 = load i32, ptr %smallest.slot36
  %t56 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t54, i32 %t55)
  %t57 = icmp slt i32 %t53, %t56
  br i1 %t57, label %if.then9, label %if.else9
if.then9:
  %t58 = load i32, ptr %right.slot34
  store i32 %t58, ptr %smallest.slot36
  br label %if.end9
if.else9:
  br label %if.end9
if.end9:
  br label %if.end8
if.else8:
  br label %if.end8
if.end8:
  %t59 = load i32, ptr %smallest.slot36
  %t60 = load i32, ptr %i.slot23
  %t61 = icmp eq i32 %t59, %t60
  br i1 %t61, label %if.then10, label %if.else10
if.then10:
  store i1 true, ptr %done.slot24
  br label %if.end10
if.else10:
  %t62 = load %sequence$s.i32$tag.arr, ptr %s
  %t63 = load i32, ptr %i.slot23
  %t64 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t62, i32 %t63)
  %tmp.slot65 = alloca i32
  store i32 %t64, ptr %tmp.slot65
  %t66 = load %sequence$s.i32$tag.arr, ptr %s
  %t67 = load i32, ptr %smallest.slot36
  %t68 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t66, i32 %t67)
  %sval.slot69 = alloca i32
  store i32 %t68, ptr %sval.slot69
  %t70 = load %sequence$s.i32$tag.arr, ptr %s
  %t71 = load i32, ptr %i.slot23
  %t72 = load i32, ptr %sval.slot69
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t70, i32 %t71, i32 %t72)
  %t73 = load %sequence$s.i32$tag.arr, ptr %s
  %t74 = load i32, ptr %smallest.slot36
  %t75 = load i32, ptr %tmp.slot65
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t73, i32 %t74, i32 %t75)
  %t76 = load i32, ptr %smallest.slot36
  store i32 %t76, ptr %i.slot23
  br label %if.end10
if.end10:
  br label %while.cond5
while.end5:
  %t77 = load i32, ptr %idx.slot19
  %t78 = sub i32 %t77, 1
  store i32 %t78, ptr %idx.slot19
  br label %while.cond4
while.end4:
  %t79 = load i1, ptr %s.owned
  br i1 %t79, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t80 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t80)
  br label %drop.local.end11
drop.local.end11:
  ret void
}

define i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6, i32 0)
  %root.slot8 = alloca i32
  store i32 %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.i32$tag.arr, ptr %s
  %t12 = call i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t11)
  %_.slot13 = alloca i32
  store i32 %t12, ptr %_.slot13
  %t14 = load i32, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t16)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.i32$tag.arr, ptr %s
  %t18 = call i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t17)
  %last.slot19 = alloca i32
  store i32 %t18, ptr %last.slot19
  %t20 = load %sequence$s.i32$tag.arr, ptr %s
  %t21 = load i32, ptr %last.slot19
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t20, i32 0, i32 %t21)
  %t22 = load i32, ptr %len.slot2
  %t23 = sub i32 %t22, 1
  %size.slot24 = alloca i32
  store i32 %t23, ptr %size.slot24
  %i.slot25 = alloca i32
  store i32 0, ptr %i.slot25
  %done.slot26 = alloca i1
  store i1 false, ptr %done.slot26
  br label %while.cond3
while.cond3:
  %t27 = load i1, ptr %done.slot26
  %t28 = xor i1 %t27, true
  br i1 %t28, label %while.body3, label %while.end3
while.body3:
  %t29 = load i32, ptr %i.slot25
  %t30 = mul i32 2, %t29
  %t31 = add i32 %t30, 1
  %left.slot32 = alloca i32
  store i32 %t31, ptr %left.slot32
  %t33 = load i32, ptr %i.slot25
  %t34 = mul i32 2, %t33
  %t35 = add i32 %t34, 2
  %right.slot36 = alloca i32
  store i32 %t35, ptr %right.slot36
  %t37 = load i32, ptr %i.slot25
  %smallest.slot38 = alloca i32
  store i32 %t37, ptr %smallest.slot38
  %t39 = load i32, ptr %left.slot32
  %t40 = load i32, ptr %size.slot24
  %t41 = icmp slt i32 %t39, %t40
  br i1 %t41, label %if.then4, label %if.else4
if.then4:
  %t42 = load %sequence$s.i32$tag.arr, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t42, i32 %t43)
  %t45 = load %sequence$s.i32$tag.arr, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t45, i32 %t46)
  %t48 = icmp slt i32 %t44, %t47
  br i1 %t48, label %if.then5, label %if.else5
if.then5:
  %t49 = load i32, ptr %left.slot32
  store i32 %t49, ptr %smallest.slot38
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t50 = load i32, ptr %right.slot36
  %t51 = load i32, ptr %size.slot24
  %t52 = icmp slt i32 %t50, %t51
  br i1 %t52, label %if.then6, label %if.else6
if.then6:
  %t53 = load %sequence$s.i32$tag.arr, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t53, i32 %t54)
  %t56 = load %sequence$s.i32$tag.arr, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t56, i32 %t57)
  %t59 = icmp slt i32 %t55, %t58
  br i1 %t59, label %if.then7, label %if.else7
if.then7:
  %t60 = load i32, ptr %right.slot36
  store i32 %t60, ptr %smallest.slot38
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  %t61 = load i32, ptr %smallest.slot38
  %t62 = load i32, ptr %i.slot25
  %t63 = icmp eq i32 %t61, %t62
  br i1 %t63, label %if.then8, label %if.else8
if.then8:
  store i1 true, ptr %done.slot26
  br label %if.end8
if.else8:
  %t64 = load %sequence$s.i32$tag.arr, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t64, i32 %t65)
  %tmp.slot67 = alloca i32
  store i32 %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.i32$tag.arr, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t68, i32 %t69)
  %sval.slot71 = alloca i32
  store i32 %t70, ptr %sval.slot71
  %t72 = load %sequence$s.i32$tag.arr, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load i32, ptr %sval.slot71
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t72, i32 %t73, i32 %t74)
  %t75 = load %sequence$s.i32$tag.arr, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load i32, ptr %tmp.slot67
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t75, i32 %t76, i32 %t77)
  %t78 = load i32, ptr %smallest.slot38
  store i32 %t78, ptr %i.slot25
  br label %if.end8
if.end8:
  br label %while.cond3
while.end3:
  %t79 = load i32, ptr %root.slot8
  %t80 = load i1, ptr %s.owned
  br i1 %t80, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t81 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t81)
  br label %drop.local.end9
drop.local.end9:
  ret i32 %t79
}

define void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = load i32, ptr %value
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t0, i32 %t1)
  %t2 = load %sequence$s.i32$tag.arr, ptr %s
  %t3 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2)
  %t4 = sub i32 %t3, 1
  %i.slot5 = alloca i32
  store i32 %t4, ptr %i.slot5
  %done.slot6 = alloca i1
  store i1 false, ptr %done.slot6
  br label %while.cond0
while.cond0:
  %t7 = load i1, ptr %done.slot6
  %t8 = xor i1 %t7, true
  br i1 %t8, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t9 = load i32, ptr %i.slot5
  %t10 = icmp sgt i32 %t9, 0
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t11 = phi i1 [ false, %and.short1 ], [ %t10, %and.rhs.join1 ]
  br i1 %t11, label %while.body0, label %while.end0
while.body0:
  %t12 = load i32, ptr %i.slot5
  %t13 = sub i32 %t12, 1
  %t15 = icmp ne i32 2, 0
  br i1 %t15, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.i32$tag.arr, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t23, i32 %t24)
  %t26 = load %sequence$s.i32$tag.arr, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t26, i32 %t27)
  %t29 = icmp slt i32 %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.i32$tag.arr, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t30, i32 %t31)
  %tmp.slot33 = alloca i32
  store i32 %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.i32$tag.arr, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t34, i32 %t35)
  %pval.slot37 = alloca i32
  store i32 %t36, ptr %pval.slot37
  %t38 = load %sequence$s.i32$tag.arr, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load i32, ptr %pval.slot37
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t38, i32 %t39, i32 %t40)
  %t41 = load %sequence$s.i32$tag.arr, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load i32, ptr %tmp.slot33
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t41, i32 %t42, i32 %t43)
  %t44 = load i32, ptr %parent.slot22
  store i32 %t44, ptr %i.slot5
  br label %if.end4
if.else4:
  store i1 true, ptr %done.slot6
  br label %if.end4
if.end4:
  br label %while.cond0
while.end0:
  %t45 = load i1, ptr %s.owned
  br i1 %t45, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t46 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.7, i32 0, i32 1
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

define i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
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
  %t6 = load i32, ptr %len.slot5
  %t7 = icmp sle i32 %t6, 0
  br i1 %t7, label %if.then0, label %if.else0
if.then0:
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load %sequence$s.i32$tag.arr, ptr %s
  %t10 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t9, ptr %t10
  %t11 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t10, i32 0, i32 0
  %t12 = load ptr, ptr %t11
  %t13 = call ptr @load_ptr_at(ptr %t12, i32 1)
  %data.slot14 = alloca ptr
  store ptr %t13, ptr %data.slot14
  %t15 = load i32, ptr %len.slot5
  %t16 = sub i32 %t15, 1
  %last_index.slot17 = alloca i32
  store i32 %t16, ptr %last_index.slot17
  %t18 = load ptr, ptr %data.slot14
  %t19 = load i32, ptr %last_index.slot17
  %t20 = call i32 @load_at$s.i32(ptr %t18, i32 %t19)
  %value.slot21 = alloca i32
  store i32 %t20, ptr %value.slot21
  %t22 = load ptr, ptr %data.slot14
  %t23 = load i32, ptr %last_index.slot17
  %t24 = call i32 @drop_at$s.i32(ptr %t22, i32 %t23)
  %drop0.slot25 = alloca i32
  store i32 %t24, ptr %drop0.slot25
  %t26 = load %sequence$s.i32$tag.arr, ptr %s
  %t27 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t26, ptr %t27
  %t28 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i32, ptr %len.slot5
  %t31 = sub i32 %t30, 1
  %t32 = call i32 @store_i32_at(ptr %t29, i32 0, i32 %t31)
  %pop0.slot33 = alloca i32
  store i32 %t32, ptr %pop0.slot33
  %t34 = load i32, ptr %value.slot21
  %t35 = load i1, ptr %s.owned
  br i1 %t35, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t36 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t36)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t34
}

define void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.9, i32 0, i32 1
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
  %t21 = call i32 @drop_at$s.i32(ptr %t19, i32 %t20)
  %drop0.slot22 = alloca i32
  store i32 %t21, ptr %drop0.slot22
  %t23 = load ptr, ptr %data.slot18
  %t24 = load i32, ptr %index
  %t25 = load i32, ptr %value
  %t26 = call i32 @store_at$s.i32(ptr %t23, i32 %t24, i32 %t25)
  %set0.slot27 = alloca i32
  store i32 %t26, ptr %set0.slot27
  %t28 = load i1, ptr %s.owned
  br i1 %t28, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t29 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t29)
  br label %drop.local.end2
drop.local.end2:
  ret void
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

