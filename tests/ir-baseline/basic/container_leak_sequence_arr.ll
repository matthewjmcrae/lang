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

%sequence$s.bool$tag.arr = type { ptr }
%sequence$s.f64$tag.arr = type { ptr }
%sequence$s.i32$tag.arr = type { ptr }
%sequence$s.str$tag.arr = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_insert: index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_insert: index out of bounds\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_remove: index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_remove: index out of bounds\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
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
  %t0 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2, i32 1)
  %t3 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t3, i32 2)
  %t4 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t4, i32 3)
  %t5 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t5, i32 1, i32 20)
  %t6 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @sequence_insert$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6, i32 1, i32 10)
  %t7 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t8 = call i32 @sequence_remove$s.i32$tag.arr(%sequence$s.i32$tag.arr %t7, i32 0)
  %removed.slot9 = alloca i32
  store i32 %t8, ptr %removed.slot9
  %t10 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t11 = call i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t10)
  %popped.slot12 = alloca i32
  store i32 %t11, ptr %popped.slot12
  %t13 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t14 = call %sequence$s.i32$tag.arr @__noria_sequence_clone$s.i32$tag.arr(%sequence$s.i32$tag.arr %t13)
  %copy.slot15 = alloca %sequence$s.i32$tag.arr
  %copy.owned15 = alloca i1
  store %sequence$s.i32$tag.arr %t14, ptr %copy.slot15
  store i1 true, ptr %copy.owned15
  %t16 = load %sequence$s.i32$tag.arr, ptr %copy.slot15
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t16, i32 99)
  %t17 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %t18 = load i1, ptr %s.owned1
  br i1 %t18, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t19 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t19)
  br label %drop.local.end0
drop.local.end0:
  store %sequence$s.i32$tag.arr %t17, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t20 = load i32, ptr %removed.slot9
  %t21 = icmp ne i32 %t20, 1
  br i1 %t21, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t22 = load i32, ptr %popped.slot12
  %t23 = icmp ne i32 %t22, 3
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t24 = phi i1 [ true, %or.short2 ], [ %t23, %or.rhs.join2 ]
  br i1 %t24, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t25 = load %sequence$s.i32$tag.arr, ptr %copy.slot15
  %t26 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t25)
  %t27 = icmp ne i32 %t26, 3
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t28 = phi i1 [ true, %or.short3 ], [ %t27, %or.rhs.join3 ]
  br i1 %t28, label %if.then1, label %if.else1
if.then1:
  %t29 = load i1, ptr %copy.owned15
  br i1 %t29, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t30 = load %sequence$s.i32$tag.arr, ptr %copy.slot15
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t30)
  br label %drop.local.end4
drop.local.end4:
  %t31 = load i1, ptr %s.owned1
  br i1 %t31, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t32 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t32)
  br label %drop.local.end5
drop.local.end5:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t33 = load i1, ptr %copy.owned15
  br i1 %t33, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t34 = load %sequence$s.i32$tag.arr, ptr %copy.slot15
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t34)
  br label %drop.local.end6
drop.local.end6:
  %t35 = load i1, ptr %s.owned1
  br i1 %t35, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t36 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t36)
  br label %drop.local.end7
drop.local.end7:
  ret i32 0
}

define i32 @check_f64() {
entry:
  %t0 = call %sequence$s.f64$tag.arr @sequence_new$s.f64$tag.arr(double 0.0)
  %s.slot1 = alloca %sequence$s.f64$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.f64$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @sequence_push$s.f64$tag.arr(%sequence$s.f64$tag.arr %t2, double 1.5)
  %t3 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @sequence_push$s.f64$tag.arr(%sequence$s.f64$tag.arr %t3, double 2.5)
  %t4 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t4, i32 0, double 9.5)
  %t5 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  %t6 = call double @sequence_pop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t5)
  %popped.slot7 = alloca double
  store double %t6, ptr %popped.slot7
  %t8 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  %t9 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t8, i32 0)
  %t10 = fcmp une double %t9, 9.5
  br i1 %t10, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t11 = load double, ptr %popped.slot7
  %t12 = fcmp une double %t11, 2.5
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = load i1, ptr %s.owned1
  br i1 %t14, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t15 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t15)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t16 = load i1, ptr %s.owned1
  br i1 %t16, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t17 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t17)
  br label %drop.local.end3
drop.local.end3:
  ret i32 0
}

define i32 @check_bool() {
entry:
  %t0 = call %sequence$s.bool$tag.arr @sequence_new$s.bool$tag.arr(i1 false)
  %s.slot1 = alloca %sequence$s.bool$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.bool$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  call void @sequence_push$s.bool$tag.arr(%sequence$s.bool$tag.arr %t2, i1 true)
  %t3 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  call void @sequence_push$s.bool$tag.arr(%sequence$s.bool$tag.arr %t3, i1 false)
  %t4 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  call void @sequence_set$s.bool$tag.arr(%sequence$s.bool$tag.arr %t4, i32 1, i1 true)
  %t5 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  %t6 = call i1 @sequence_pop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t5)
  %popped.slot7 = alloca i1
  store i1 %t6, ptr %popped.slot7
  %t8 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  %t9 = call i1 @sequence_get$s.bool$tag.arr(%sequence$s.bool$tag.arr %t8, i32 0)
  %t10 = xor i1 %t9, true
  br i1 %t10, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t11 = load i1, ptr %popped.slot7
  %t12 = xor i1 %t11, true
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = load i1, ptr %s.owned1
  br i1 %t14, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t15 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t15)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t16 = load i1, ptr %s.owned1
  br i1 %t16, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t17 = load %sequence$s.bool$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t17)
  br label %drop.local.end3
drop.local.end3:
  ret i32 0
}

define i32 @check_str() {
entry:
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  %t1 = call %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %t0)
  %s.slot2 = alloca %sequence$s.str$tag.arr
  %s.owned2 = alloca i1
  store %sequence$s.str$tag.arr %t1, ptr %s.slot2
  store i1 true, ptr %s.owned2
  %t3 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t4 = call ptr @heap_n(i32 1)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t3, ptr %t4)
  call void @__noria.rt.drop_str(ptr %t4)
  %t5 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t6 = call ptr @heap_n(i32 2)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t5, ptr %t6)
  call void @__noria.rt.drop_str(ptr %t6)
  %t7 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t8 = call ptr @heap_n(i32 3)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t7, ptr %t8)
  call void @__noria.rt.drop_str(ptr %t8)
  %t9 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t10 = call ptr @heap_n(i32 4)
  call void @sequence_set$s.str$tag.arr(%sequence$s.str$tag.arr %t9, i32 1, ptr %t10)
  call void @__noria.rt.drop_str(ptr %t10)
  %t11 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t12 = call ptr @heap_n(i32 5)
  call void @sequence_insert$s.str$tag.arr(%sequence$s.str$tag.arr %t11, i32 1, ptr %t12)
  call void @__noria.rt.drop_str(ptr %t12)
  %t13 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t14 = call ptr @sequence_remove$s.str$tag.arr(%sequence$s.str$tag.arr %t13, i32 0)
  %removed.slot15 = alloca ptr
  %removed.owned15 = alloca i1
  store ptr %t14, ptr %removed.slot15
  store i1 true, ptr %removed.owned15
  %t16 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t17 = call ptr @sequence_pop$s.str$tag.arr(%sequence$s.str$tag.arr %t16)
  %popped.slot18 = alloca ptr
  %popped.owned18 = alloca i1
  store ptr %t17, ptr %popped.slot18
  store i1 true, ptr %popped.owned18
  %t19 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t20 = call %sequence$s.str$tag.arr @__noria_sequence_clone$s.str$tag.arr(%sequence$s.str$tag.arr %t19)
  %copy.slot21 = alloca %sequence$s.str$tag.arr
  %copy.owned21 = alloca i1
  store %sequence$s.str$tag.arr %t20, ptr %copy.slot21
  store i1 true, ptr %copy.owned21
  %t22 = load %sequence$s.str$tag.arr, ptr %copy.slot21
  %t23 = call ptr @heap_n(i32 6)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t22, ptr %t23)
  call void @__noria.rt.drop_str(ptr %t23)
  %t24 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.4, i32 0, i32 1
  %t25 = call %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %t24)
  %t26 = load i1, ptr %s.owned2
  br i1 %t26, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t27 = load %sequence$s.str$tag.arr, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t27)
  br label %drop.local.end0
drop.local.end0:
  store %sequence$s.str$tag.arr %t25, ptr %s.slot2
  store i1 true, ptr %s.owned2
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond1
while.cond1:
  %t29 = load i32, ptr %i.slot28
  %t30 = icmp slt i32 %t29, 8
  br i1 %t30, label %while.body1, label %while.end1
while.body1:
  %t31 = load %sequence$s.str$tag.arr, ptr %s.slot2
  %t32 = load i32, ptr %i.slot28
  %t33 = add i32 %t32, 1
  %t34 = call ptr @heap_n(i32 %t33)
  call void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %t31, ptr %t34)
  call void @__noria.rt.drop_str(ptr %t34)
  %t35 = load i32, ptr %i.slot28
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot28
  br label %while.cond1
while.end1:
  %t37 = load ptr, ptr %removed.slot15
  %t38 = call i64 @strlen(ptr %t37)
  %t39 = trunc i64 %t38 to i32
  %t40 = icmp ne i32 %t39, 1
  br i1 %t40, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t41 = load ptr, ptr %popped.slot18
  %t42 = call i64 @strlen(ptr %t41)
  %t43 = trunc i64 %t42 to i32
  %t44 = icmp ne i32 %t43, 3
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t45 = phi i1 [ true, %or.short3 ], [ %t44, %or.rhs.join3 ]
  br i1 %t45, label %or.short4, label %or.rhs4
or.short4:
  br label %or.end4
or.rhs4:
  %t46 = load %sequence$s.str$tag.arr, ptr %copy.slot21
  %t47 = call i32 @sequence_len$s.str$tag.arr(%sequence$s.str$tag.arr %t46)
  %t48 = icmp ne i32 %t47, 3
  br label %or.rhs.join4
or.rhs.join4:
  br label %or.end4
or.end4:
  %t49 = phi i1 [ true, %or.short4 ], [ %t48, %or.rhs.join4 ]
  br i1 %t49, label %if.then2, label %if.else2
if.then2:
  %t50 = load i1, ptr %copy.owned21
  br i1 %t50, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t51 = load %sequence$s.str$tag.arr, ptr %copy.slot21
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t51)
  br label %drop.local.end5
drop.local.end5:
  %t52 = load i1, ptr %popped.owned18
  br i1 %t52, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t53 = load ptr, ptr %popped.slot18
  call void @__noria.rt.drop_str(ptr %t53)
  br label %drop.local.end6
drop.local.end6:
  %t54 = load i1, ptr %removed.owned15
  br i1 %t54, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t55 = load ptr, ptr %removed.slot15
  call void @__noria.rt.drop_str(ptr %t55)
  br label %drop.local.end7
drop.local.end7:
  %t56 = load i1, ptr %s.owned2
  br i1 %t56, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t57 = load %sequence$s.str$tag.arr, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t57)
  br label %drop.local.end8
drop.local.end8:
  ret i32 1
if.else2:
  br label %if.end2
if.end2:
  %t58 = load i1, ptr %copy.owned21
  br i1 %t58, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t59 = load %sequence$s.str$tag.arr, ptr %copy.slot21
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t59)
  br label %drop.local.end9
drop.local.end9:
  %t60 = load i1, ptr %popped.owned18
  br i1 %t60, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t61 = load ptr, ptr %popped.slot18
  call void @__noria.rt.drop_str(ptr %t61)
  br label %drop.local.end10
drop.local.end10:
  %t62 = load i1, ptr %removed.owned15
  br i1 %t62, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t63 = load ptr, ptr %removed.slot15
  call void @__noria.rt.drop_str(ptr %t63)
  br label %drop.local.end11
drop.local.end11:
  %t64 = load i1, ptr %s.owned2
  br i1 %t64, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t65 = load %sequence$s.str$tag.arr, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t65)
  br label %drop.local.end12
drop.local.end12:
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
  %t2 = call i32 @check_f64()
  %t3 = icmp ne i32 %t2, 0
  br i1 %t3, label %if.then1, label %if.else1
if.then1:
  ret i32 2
if.else1:
  br label %if.end1
if.end1:
  %t4 = call i32 @check_bool()
  %t5 = icmp ne i32 %t4, 0
  br i1 %t5, label %if.then2, label %if.else2
if.then2:
  ret i32 3
if.else2:
  br label %if.end2
if.end2:
  %t6 = call i32 @check_str()
  %t7 = icmp ne i32 %t6, 0
  br i1 %t7, label %if.then3, label %if.else3
if.then3:
  ret i32 4
if.else3:
  br label %if.end3
if.end3:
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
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
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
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

define %sequence$s.bool$tag.arr @__noria_sequence_clone$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.bool$tag.arr, ptr %s
  %t7 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.bool()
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
  %t33 = load %sequence$s.bool$tag.arr, ptr %s
  %t34 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t34, i32 0, i32 0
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
  %t45 = call i1 @load_at$s.bool(ptr %t43, i32 %t44)
  %elem.slot46 = alloca i1
  store i1 %t45, ptr %elem.slot46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load i1, ptr %elem.slot46
  %t50 = call i32 @store_at$s.bool(ptr %t47, i32 %t48, i1 %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  br label %while.cond0
while.end0:
  %t54 = alloca %sequence$s.bool$tag.arr
  %t55 = load ptr, ptr %header.slot13
  %t56 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %sequence$s.bool$tag.arr, ptr %t54
  %t58 = load i1, ptr %s.owned
  br i1 %t58, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t59 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t59)
  br label %drop.local.end1
drop.local.end1:
  ret %sequence$s.bool$tag.arr %t57
}

define %sequence$s.f64$tag.arr @__noria_sequence_clone$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.f64$tag.arr, ptr %s
  %t7 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.f64()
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
  %t33 = load %sequence$s.f64$tag.arr, ptr %s
  %t34 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t34, i32 0, i32 0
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
  %t45 = call double @load_at$s.f64(ptr %t43, i32 %t44)
  %elem.slot46 = alloca double
  store double %t45, ptr %elem.slot46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load double, ptr %elem.slot46
  %t50 = call i32 @store_at$s.f64(ptr %t47, i32 %t48, double %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  br label %while.cond0
while.end0:
  %t54 = alloca %sequence$s.f64$tag.arr
  %t55 = load ptr, ptr %header.slot13
  %t56 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %sequence$s.f64$tag.arr, ptr %t54
  %t58 = load i1, ptr %s.owned
  br i1 %t58, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t59 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t59)
  br label %drop.local.end1
drop.local.end1:
  ret %sequence$s.f64$tag.arr %t57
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

define %sequence$s.str$tag.arr @__noria_sequence_clone$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.str()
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
  %t33 = load %sequence$s.str$tag.arr, ptr %s
  %t34 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t34, i32 0, i32 0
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
  %t45 = call ptr @load_at$s.str(ptr %t43, i32 %t44)
  %elem.slot46 = alloca ptr
  %elem.owned46 = alloca i1
  store ptr %t45, ptr %elem.slot46
  store i1 true, ptr %elem.owned46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load ptr, ptr %elem.slot46
  %t50 = call i32 @store_at$s.str(ptr %t47, i32 %t48, ptr %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  %t54 = load i1, ptr %elem.owned46
  br i1 %t54, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t55 = load ptr, ptr %elem.slot46
  call void @__noria.rt.drop_str(ptr %t55)
  br label %drop.local.end1
drop.local.end1:
  br label %while.cond0
while.end0:
  %t56 = alloca %sequence$s.str$tag.arr
  %t57 = load ptr, ptr %header.slot13
  %t58 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t56, i32 0, i32 0
  store ptr %t57, ptr %t58
  %t59 = load %sequence$s.str$tag.arr, ptr %t56
  %t60 = load i1, ptr %s.owned
  br i1 %t60, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t61 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t61)
  br label %drop.local.end2
drop.local.end2:
  ret %sequence$s.str$tag.arr %t59
}

define void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.bool$tag.arr, ptr %s
  %t7 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = call i32 @drop_at$s.bool(ptr %t16, i32 %t17)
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
  %t25 = load %sequence$s.bool$tag.arr, ptr %s
  %t26 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.f64$tag.arr, ptr %s
  %t7 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = call i32 @drop_at$s.f64(ptr %t16, i32 %t17)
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
  %t25 = load %sequence$s.f64$tag.arr, ptr %s
  %t26 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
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

define void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = call i32 @drop_at$s.str(ptr %t16, i32 %t17)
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
  %t25 = load %sequence$s.str$tag.arr, ptr %s
  %t26 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define i1 @sequence_get$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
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
  %t13 = load %sequence$s.bool$tag.arr, ptr %s
  %t14 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i1 @load_at$s.bool(ptr %t19, i32 %t20)
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret i1 %t21
}

define double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.f64$tag.arr, ptr %s
  %t14 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call double @load_at$s.f64(ptr %t19, i32 %t20)
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret double %t21
}

define void @sequence_insert$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param, i32 %value.param) {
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
  %t10 = icmp sgt i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.9, i32 0, i32 1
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
  %t17 = call i32 @load_i32_at(ptr %t16, i32 1)
  %cap.slot18 = alloca i32
  store i32 %t17, ptr %cap.slot18
  %t19 = load i32, ptr %len.slot5
  %t20 = load i32, ptr %cap.slot18
  %t21 = icmp sge i32 %t19, %t20
  br i1 %t21, label %if.then2, label %if.else2
if.then2:
  %t22 = load i32, ptr %cap.slot18
  %t23 = mul i32 %t22, 2
  %new_cap.slot24 = alloca i32
  store i32 %t23, ptr %new_cap.slot24
  %t25 = load %sequence$s.i32$tag.arr, ptr %s
  %t26 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call ptr @load_ptr_at(ptr %t28, i32 1)
  %old_data.slot30 = alloca ptr
  store ptr %t29, ptr %old_data.slot30
  %t31 = load i32, ptr %new_cap.slot24
  %t32 = call i32 @size_of$s.i32()
  %t33 = mul i32 %t31, %t32
  %new_bytes.slot34 = alloca i32
  store i32 %t33, ptr %new_bytes.slot34
  %t35 = load ptr, ptr %old_data.slot30
  %t36 = load i32, ptr %new_bytes.slot34
  %t37 = call ptr @realloc_bytes(ptr %t35, i32 %t36)
  %new_data.slot38 = alloca ptr
  store ptr %t37, ptr %new_data.slot38
  %t39 = load %sequence$s.i32$tag.arr, ptr %s
  %t40 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load ptr, ptr %new_data.slot38
  %t44 = call i32 @store_ptr_at(ptr %t42, i32 1, ptr %t43)
  %grow0.slot45 = alloca i32
  store i32 %t44, ptr %grow0.slot45
  %t46 = load %sequence$s.i32$tag.arr, ptr %s
  %t47 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = load i32, ptr %new_cap.slot24
  %t51 = call i32 @store_i32_at(ptr %t49, i32 1, i32 %t50)
  %grow1.slot52 = alloca i32
  store i32 %t51, ptr %grow1.slot52
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t53 = load %sequence$s.i32$tag.arr, ptr %s
  %t54 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t53, ptr %t54
  %t55 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t54, i32 0, i32 0
  %t56 = load ptr, ptr %t55
  %t57 = call ptr @load_ptr_at(ptr %t56, i32 1)
  %data.slot58 = alloca ptr
  store ptr %t57, ptr %data.slot58
  %t59 = load ptr, ptr %data.slot58
  %t60 = load i32, ptr %len.slot5
  %t61 = load i32, ptr %value
  %t62 = call i32 @store_at$s.i32(ptr %t59, i32 %t60, i32 %t61)
  %push0.slot63 = alloca i32
  store i32 %t62, ptr %push0.slot63
  %t64 = load %sequence$s.i32$tag.arr, ptr %s
  %t65 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t64, ptr %t65
  %t66 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t65, i32 0, i32 0
  %t67 = load ptr, ptr %t66
  %t68 = load i32, ptr %len.slot5
  %t69 = add i32 %t68, 1
  %t70 = call i32 @store_i32_at(ptr %t67, i32 0, i32 %t69)
  %push1.slot71 = alloca i32
  store i32 %t70, ptr %push1.slot71
  %t72 = load i32, ptr %index
  %t73 = load i32, ptr %len.slot5
  %t74 = icmp eq i32 %t72, %t73
  br i1 %t74, label %if.then3, label %if.else3
if.then3:
  %t75 = load i1, ptr %s.owned
  br i1 %t75, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t76 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t76)
  br label %drop.local.end4
drop.local.end4:
  ret void
if.else3:
  br label %if.end3
if.end3:
  %t77 = load i32, ptr %len.slot5
  %t78 = add i32 %t77, 1
  %new_len.slot79 = alloca i32
  store i32 %t78, ptr %new_len.slot79
  %t80 = load i32, ptr %new_len.slot79
  %t81 = sub i32 %t80, 2
  %i.slot82 = alloca i32
  store i32 %t81, ptr %i.slot82
  br label %while.cond5
while.cond5:
  %t83 = load i32, ptr %i.slot82
  %t84 = load i32, ptr %index
  %t85 = icmp sge i32 %t83, %t84
  br i1 %t85, label %while.body5, label %while.end5
while.body5:
  %t86 = load ptr, ptr %data.slot58
  %t87 = load i32, ptr %i.slot82
  %t88 = call i32 @load_at$s.i32(ptr %t86, i32 %t87)
  %elem.slot89 = alloca i32
  store i32 %t88, ptr %elem.slot89
  %t90 = load ptr, ptr %data.slot58
  %t91 = load i32, ptr %i.slot82
  %t92 = add i32 %t91, 1
  %t93 = call i32 @drop_at$s.i32(ptr %t90, i32 %t92)
  %drop_dst.slot94 = alloca i32
  store i32 %t93, ptr %drop_dst.slot94
  %t95 = load ptr, ptr %data.slot58
  %t96 = load i32, ptr %i.slot82
  %t97 = add i32 %t96, 1
  %t98 = load i32, ptr %elem.slot89
  %t99 = call i32 @store_at$s.i32(ptr %t95, i32 %t97, i32 %t98)
  %shift0.slot100 = alloca i32
  store i32 %t99, ptr %shift0.slot100
  %t101 = load i32, ptr %i.slot82
  %t102 = sub i32 %t101, 1
  store i32 %t102, ptr %i.slot82
  br label %while.cond5
while.end5:
  %t103 = load ptr, ptr %data.slot58
  %t104 = load i32, ptr %index
  %t105 = call i32 @drop_at$s.i32(ptr %t103, i32 %t104)
  %drop_idx.slot106 = alloca i32
  store i32 %t105, ptr %drop_idx.slot106
  %t107 = load ptr, ptr %data.slot58
  %t108 = load i32, ptr %index
  %t109 = load i32, ptr %value
  %t110 = call i32 @store_at$s.i32(ptr %t107, i32 %t108, i32 %t109)
  %insert0.slot111 = alloca i32
  store i32 %t110, ptr %insert0.slot111
  %t112 = load i1, ptr %s.owned
  br i1 %t112, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t113 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t113)
  br label %drop.local.end6
drop.local.end6:
  ret void
}

define void @sequence_insert$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, i32 %index.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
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
  %t10 = icmp sgt i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.str$tag.arr, ptr %s
  %t14 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call i32 @load_i32_at(ptr %t16, i32 1)
  %cap.slot18 = alloca i32
  store i32 %t17, ptr %cap.slot18
  %t19 = load i32, ptr %len.slot5
  %t20 = load i32, ptr %cap.slot18
  %t21 = icmp sge i32 %t19, %t20
  br i1 %t21, label %if.then2, label %if.else2
if.then2:
  %t22 = load i32, ptr %cap.slot18
  %t23 = mul i32 %t22, 2
  %new_cap.slot24 = alloca i32
  store i32 %t23, ptr %new_cap.slot24
  %t25 = load %sequence$s.str$tag.arr, ptr %s
  %t26 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call ptr @load_ptr_at(ptr %t28, i32 1)
  %old_data.slot30 = alloca ptr
  store ptr %t29, ptr %old_data.slot30
  %t31 = load i32, ptr %new_cap.slot24
  %t32 = call i32 @size_of$s.str()
  %t33 = mul i32 %t31, %t32
  %new_bytes.slot34 = alloca i32
  store i32 %t33, ptr %new_bytes.slot34
  %t35 = load ptr, ptr %old_data.slot30
  %t36 = load i32, ptr %new_bytes.slot34
  %t37 = call ptr @realloc_bytes(ptr %t35, i32 %t36)
  %new_data.slot38 = alloca ptr
  store ptr %t37, ptr %new_data.slot38
  %t39 = load %sequence$s.str$tag.arr, ptr %s
  %t40 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load ptr, ptr %new_data.slot38
  %t44 = call i32 @store_ptr_at(ptr %t42, i32 1, ptr %t43)
  %grow0.slot45 = alloca i32
  store i32 %t44, ptr %grow0.slot45
  %t46 = load %sequence$s.str$tag.arr, ptr %s
  %t47 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = load i32, ptr %new_cap.slot24
  %t51 = call i32 @store_i32_at(ptr %t49, i32 1, i32 %t50)
  %grow1.slot52 = alloca i32
  store i32 %t51, ptr %grow1.slot52
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t53 = load %sequence$s.str$tag.arr, ptr %s
  %t54 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t53, ptr %t54
  %t55 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t54, i32 0, i32 0
  %t56 = load ptr, ptr %t55
  %t57 = call ptr @load_ptr_at(ptr %t56, i32 1)
  %data.slot58 = alloca ptr
  store ptr %t57, ptr %data.slot58
  %t59 = load ptr, ptr %data.slot58
  %t60 = load i32, ptr %len.slot5
  %t61 = load ptr, ptr %value
  %t62 = call i32 @store_at$s.str(ptr %t59, i32 %t60, ptr %t61)
  %push0.slot63 = alloca i32
  store i32 %t62, ptr %push0.slot63
  %t64 = load %sequence$s.str$tag.arr, ptr %s
  %t65 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t64, ptr %t65
  %t66 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t65, i32 0, i32 0
  %t67 = load ptr, ptr %t66
  %t68 = load i32, ptr %len.slot5
  %t69 = add i32 %t68, 1
  %t70 = call i32 @store_i32_at(ptr %t67, i32 0, i32 %t69)
  %push1.slot71 = alloca i32
  store i32 %t70, ptr %push1.slot71
  %t72 = load i32, ptr %index
  %t73 = load i32, ptr %len.slot5
  %t74 = icmp eq i32 %t72, %t73
  br i1 %t74, label %if.then3, label %if.else3
if.then3:
  %t75 = load i1, ptr %value.owned
  br i1 %t75, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t76 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t76)
  br label %drop.local.end4
drop.local.end4:
  %t77 = load i1, ptr %s.owned
  br i1 %t77, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t78 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t78)
  br label %drop.local.end5
drop.local.end5:
  ret void
if.else3:
  br label %if.end3
if.end3:
  %t79 = load i32, ptr %len.slot5
  %t80 = add i32 %t79, 1
  %new_len.slot81 = alloca i32
  store i32 %t80, ptr %new_len.slot81
  %t82 = load i32, ptr %new_len.slot81
  %t83 = sub i32 %t82, 2
  %i.slot84 = alloca i32
  store i32 %t83, ptr %i.slot84
  br label %while.cond6
while.cond6:
  %t85 = load i32, ptr %i.slot84
  %t86 = load i32, ptr %index
  %t87 = icmp sge i32 %t85, %t86
  br i1 %t87, label %while.body6, label %while.end6
while.body6:
  %t88 = load ptr, ptr %data.slot58
  %t89 = load i32, ptr %i.slot84
  %t90 = call ptr @load_at$s.str(ptr %t88, i32 %t89)
  %elem.slot91 = alloca ptr
  %elem.owned91 = alloca i1
  store ptr %t90, ptr %elem.slot91
  store i1 true, ptr %elem.owned91
  %t92 = load ptr, ptr %data.slot58
  %t93 = load i32, ptr %i.slot84
  %t94 = add i32 %t93, 1
  %t95 = call i32 @drop_at$s.str(ptr %t92, i32 %t94)
  %drop_dst.slot96 = alloca i32
  store i32 %t95, ptr %drop_dst.slot96
  %t97 = load ptr, ptr %data.slot58
  %t98 = load i32, ptr %i.slot84
  %t99 = add i32 %t98, 1
  %t100 = load ptr, ptr %elem.slot91
  %t101 = call i32 @store_at$s.str(ptr %t97, i32 %t99, ptr %t100)
  %shift0.slot102 = alloca i32
  store i32 %t101, ptr %shift0.slot102
  %t103 = load i32, ptr %i.slot84
  %t104 = sub i32 %t103, 1
  store i32 %t104, ptr %i.slot84
  %t105 = load i1, ptr %elem.owned91
  br i1 %t105, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t106 = load ptr, ptr %elem.slot91
  call void @__noria.rt.drop_str(ptr %t106)
  br label %drop.local.end7
drop.local.end7:
  br label %while.cond6
while.end6:
  %t107 = load ptr, ptr %data.slot58
  %t108 = load i32, ptr %index
  %t109 = call i32 @drop_at$s.str(ptr %t107, i32 %t108)
  %drop_idx.slot110 = alloca i32
  store i32 %t109, ptr %drop_idx.slot110
  %t111 = load ptr, ptr %data.slot58
  %t112 = load i32, ptr %index
  %t113 = load ptr, ptr %value
  %t114 = call i32 @store_at$s.str(ptr %t111, i32 %t112, ptr %t113)
  %insert0.slot115 = alloca i32
  store i32 %t114, ptr %insert0.slot115
  %t116 = load i1, ptr %value.owned
  br i1 %t116, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t117 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t117)
  br label %drop.local.end8
drop.local.end8:
  %t118 = load i1, ptr %s.owned
  br i1 %t118, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t119 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t119)
  br label %drop.local.end9
drop.local.end9:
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

define i32 @sequence_len$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %sequence$s.bool$tag.arr @sequence_new$s.bool$tag.arr(i1 %sample.param) {
entry:
  %sample = alloca i1
  store i1 %sample.param, ptr %sample
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.bool()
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
  %t21 = alloca %sequence$s.bool$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.bool$tag.arr, ptr %t21
  ret %sequence$s.bool$tag.arr %t24
}

define %sequence$s.f64$tag.arr @sequence_new$s.f64$tag.arr(double %sample.param) {
entry:
  %sample = alloca double
  store double %sample.param, ptr %sample
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.f64()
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
  %t21 = alloca %sequence$s.f64$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.f64$tag.arr, ptr %t21
  ret %sequence$s.f64$tag.arr %t24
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

define %sequence$s.str$tag.arr @sequence_new$s.str$tag.arr(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.str()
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
  %t21 = alloca %sequence$s.str$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.str$tag.arr, ptr %t21
  %t25 = load i1, ptr %sample.owned
  br i1 %t25, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t26 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end0
drop.local.end0:
  ret %sequence$s.str$tag.arr %t24
}

define i1 @sequence_pop$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %len.slot5
  %t7 = icmp sle i32 %t6, 0
  br i1 %t7, label %if.then0, label %if.else0
if.then0:
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load %sequence$s.bool$tag.arr, ptr %s
  %t10 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t9, ptr %t10
  %t11 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t10, i32 0, i32 0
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
  %t20 = call i1 @load_at$s.bool(ptr %t18, i32 %t19)
  %value.slot21 = alloca i1
  store i1 %t20, ptr %value.slot21
  %t22 = load ptr, ptr %data.slot14
  %t23 = load i32, ptr %last_index.slot17
  %t24 = call i32 @drop_at$s.bool(ptr %t22, i32 %t23)
  %drop0.slot25 = alloca i32
  store i32 %t24, ptr %drop0.slot25
  %t26 = load %sequence$s.bool$tag.arr, ptr %s
  %t27 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t26, ptr %t27
  %t28 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i32, ptr %len.slot5
  %t31 = sub i32 %t30, 1
  %t32 = call i32 @store_i32_at(ptr %t29, i32 0, i32 %t31)
  %pop0.slot33 = alloca i32
  store i32 %t32, ptr %pop0.slot33
  %t34 = load i1, ptr %value.slot21
  %t35 = load i1, ptr %s.owned
  br i1 %t35, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t36 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t36)
  br label %drop.local.end1
drop.local.end1:
  ret i1 %t34
}

define double @sequence_pop$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %len.slot5
  %t7 = icmp sle i32 %t6, 0
  br i1 %t7, label %if.then0, label %if.else0
if.then0:
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load %sequence$s.f64$tag.arr, ptr %s
  %t10 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t9, ptr %t10
  %t11 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t10, i32 0, i32 0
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
  %t20 = call double @load_at$s.f64(ptr %t18, i32 %t19)
  %value.slot21 = alloca double
  store double %t20, ptr %value.slot21
  %t22 = load ptr, ptr %data.slot14
  %t23 = load i32, ptr %last_index.slot17
  %t24 = call i32 @drop_at$s.f64(ptr %t22, i32 %t23)
  %drop0.slot25 = alloca i32
  store i32 %t24, ptr %drop0.slot25
  %t26 = load %sequence$s.f64$tag.arr, ptr %s
  %t27 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t26, ptr %t27
  %t28 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i32, ptr %len.slot5
  %t31 = sub i32 %t30, 1
  %t32 = call i32 @store_i32_at(ptr %t29, i32 0, i32 %t31)
  %pop0.slot33 = alloca i32
  store i32 %t32, ptr %pop0.slot33
  %t34 = load double, ptr %value.slot21
  %t35 = load i1, ptr %s.owned
  br i1 %t35, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t36 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t36)
  br label %drop.local.end1
drop.local.end1:
  ret double %t34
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
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.13, i32 0, i32 1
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

define ptr @sequence_pop$s.str$tag.arr(%sequence$s.str$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %len.slot5
  %t7 = icmp sle i32 %t6, 0
  br i1 %t7, label %if.then0, label %if.else0
if.then0:
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load %sequence$s.str$tag.arr, ptr %s
  %t10 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t9, ptr %t10
  %t11 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t10, i32 0, i32 0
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
  %t20 = call ptr @load_at$s.str(ptr %t18, i32 %t19)
  %value.slot21 = alloca ptr
  %value.owned21 = alloca i1
  store ptr %t20, ptr %value.slot21
  store i1 true, ptr %value.owned21
  %t22 = load ptr, ptr %data.slot14
  %t23 = load i32, ptr %last_index.slot17
  %t24 = call i32 @drop_at$s.str(ptr %t22, i32 %t23)
  %drop0.slot25 = alloca i32
  store i32 %t24, ptr %drop0.slot25
  %t26 = load %sequence$s.str$tag.arr, ptr %s
  %t27 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t26, ptr %t27
  %t28 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i32, ptr %len.slot5
  %t31 = sub i32 %t30, 1
  %t32 = call i32 @store_i32_at(ptr %t29, i32 0, i32 %t31)
  %pop0.slot33 = alloca i32
  store i32 %t32, ptr %pop0.slot33
  %t34 = load ptr, ptr %value.slot21
  %t35 = load i1, ptr %value.owned21
  %return.result1 = alloca ptr
  br i1 %t35, label %return.move1, label %return.clone1
return.move1:
  store i1 false, ptr %value.owned21
  store ptr %t34, ptr %return.result1
  br label %return.ready1
return.clone1:
  %t36 = call ptr @__noria.rt.clone_str(ptr %t34)
  store ptr %t36, ptr %return.result1
  br label %return.ready1
return.ready1:
  %t37 = load ptr, ptr %return.result1
  %t38 = load i1, ptr %s.owned
  br i1 %t38, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t39 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t39)
  br label %drop.local.end2
drop.local.end2:
  %t40 = load i1, ptr %value.owned21
  br i1 %t40, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t41 = load ptr, ptr %value.slot21
  call void @__noria.rt.drop_str(ptr %t41)
  br label %drop.local.end3
drop.local.end3:
  ret ptr %t37
}

define void @sequence_push$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param, i1 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.bool$tag.arr, ptr %s
  %t7 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = load %sequence$s.bool$tag.arr, ptr %s
  %t19 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.bool()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.bool$tag.arr, ptr %s
  %t33 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.bool$tag.arr, ptr %s
  %t40 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.bool$tag.arr, ptr %s
  %t47 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load i1, ptr %value
  %t55 = call i32 @store_at$s.bool(ptr %t52, i32 %t53, i1 %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.bool$tag.arr, ptr %s
  %t58 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %s.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t66)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @sequence_push$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.f64$tag.arr, ptr %s
  %t7 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = load %sequence$s.f64$tag.arr, ptr %s
  %t19 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.f64()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.f64$tag.arr, ptr %s
  %t33 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.f64$tag.arr, ptr %s
  %t40 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.f64$tag.arr, ptr %s
  %t47 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load double, ptr %value
  %t55 = call i32 @store_at$s.f64(ptr %t52, i32 %t53, double %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.f64$tag.arr, ptr %s
  %t58 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %s.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t66)
  br label %drop.local.end1
drop.local.end1:
  ret void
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

define void @sequence_push$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.str$tag.arr, ptr %s
  %t7 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t7, i32 0, i32 0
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
  %t18 = load %sequence$s.str$tag.arr, ptr %s
  %t19 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.str()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.str$tag.arr, ptr %s
  %t33 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.str$tag.arr, ptr %s
  %t40 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.str$tag.arr, ptr %s
  %t47 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load ptr, ptr %value
  %t55 = call i32 @store_at$s.str(ptr %t52, i32 %t53, ptr %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.str$tag.arr, ptr %s
  %t58 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %value.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end1
drop.local.end1:
  %t67 = load i1, ptr %s.owned
  br i1 %t67, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t68 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t68)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define i32 @sequence_remove$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param) {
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
  %t12 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.15, i32 0, i32 1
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
  %value.slot22 = alloca i32
  store i32 %t21, ptr %value.slot22
  %t23 = load i32, ptr %index
  %t24 = add i32 %t23, 1
  %i.slot25 = alloca i32
  store i32 %t24, ptr %i.slot25
  br label %while.cond2
while.cond2:
  %t26 = load i32, ptr %i.slot25
  %t27 = load i32, ptr %len.slot5
  %t28 = icmp slt i32 %t26, %t27
  br i1 %t28, label %while.body2, label %while.end2
while.body2:
  %t29 = load ptr, ptr %data.slot18
  %t30 = load i32, ptr %i.slot25
  %t31 = call i32 @load_at$s.i32(ptr %t29, i32 %t30)
  %elem.slot32 = alloca i32
  store i32 %t31, ptr %elem.slot32
  %t33 = load ptr, ptr %data.slot18
  %t34 = load i32, ptr %i.slot25
  %t35 = sub i32 %t34, 1
  %t36 = call i32 @drop_at$s.i32(ptr %t33, i32 %t35)
  %drop_dst.slot37 = alloca i32
  store i32 %t36, ptr %drop_dst.slot37
  %t38 = load ptr, ptr %data.slot18
  %t39 = load i32, ptr %i.slot25
  %t40 = sub i32 %t39, 1
  %t41 = load i32, ptr %elem.slot32
  %t42 = call i32 @store_at$s.i32(ptr %t38, i32 %t40, i32 %t41)
  %shift0.slot43 = alloca i32
  store i32 %t42, ptr %shift0.slot43
  %t44 = load i32, ptr %i.slot25
  %t45 = add i32 %t44, 1
  store i32 %t45, ptr %i.slot25
  br label %while.cond2
while.end2:
  %t46 = load ptr, ptr %data.slot18
  %t47 = load i32, ptr %len.slot5
  %t48 = sub i32 %t47, 1
  %t49 = call i32 @drop_at$s.i32(ptr %t46, i32 %t48)
  %drop_end.slot50 = alloca i32
  store i32 %t49, ptr %drop_end.slot50
  %t51 = load %sequence$s.i32$tag.arr, ptr %s
  %t52 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t51, ptr %t52
  %t53 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t52, i32 0, i32 0
  %t54 = load ptr, ptr %t53
  %t55 = load i32, ptr %len.slot5
  %t56 = sub i32 %t55, 1
  %t57 = call i32 @store_i32_at(ptr %t54, i32 0, i32 %t56)
  %remove0.slot58 = alloca i32
  store i32 %t57, ptr %remove0.slot58
  %t59 = load i32, ptr %value.slot22
  %t60 = load i1, ptr %s.owned
  br i1 %t60, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t61 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t61)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t59
}

define ptr @sequence_remove$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.str$tag.arr, ptr %s
  %t14 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call ptr @load_at$s.str(ptr %t19, i32 %t20)
  %value.slot22 = alloca ptr
  %value.owned22 = alloca i1
  store ptr %t21, ptr %value.slot22
  store i1 true, ptr %value.owned22
  %t23 = load i32, ptr %index
  %t24 = add i32 %t23, 1
  %i.slot25 = alloca i32
  store i32 %t24, ptr %i.slot25
  br label %while.cond2
while.cond2:
  %t26 = load i32, ptr %i.slot25
  %t27 = load i32, ptr %len.slot5
  %t28 = icmp slt i32 %t26, %t27
  br i1 %t28, label %while.body2, label %while.end2
while.body2:
  %t29 = load ptr, ptr %data.slot18
  %t30 = load i32, ptr %i.slot25
  %t31 = call ptr @load_at$s.str(ptr %t29, i32 %t30)
  %elem.slot32 = alloca ptr
  %elem.owned32 = alloca i1
  store ptr %t31, ptr %elem.slot32
  store i1 true, ptr %elem.owned32
  %t33 = load ptr, ptr %data.slot18
  %t34 = load i32, ptr %i.slot25
  %t35 = sub i32 %t34, 1
  %t36 = call i32 @drop_at$s.str(ptr %t33, i32 %t35)
  %drop_dst.slot37 = alloca i32
  store i32 %t36, ptr %drop_dst.slot37
  %t38 = load ptr, ptr %data.slot18
  %t39 = load i32, ptr %i.slot25
  %t40 = sub i32 %t39, 1
  %t41 = load ptr, ptr %elem.slot32
  %t42 = call i32 @store_at$s.str(ptr %t38, i32 %t40, ptr %t41)
  %shift0.slot43 = alloca i32
  store i32 %t42, ptr %shift0.slot43
  %t44 = load i32, ptr %i.slot25
  %t45 = add i32 %t44, 1
  store i32 %t45, ptr %i.slot25
  %t46 = load i1, ptr %elem.owned32
  br i1 %t46, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t47 = load ptr, ptr %elem.slot32
  call void @__noria.rt.drop_str(ptr %t47)
  br label %drop.local.end3
drop.local.end3:
  br label %while.cond2
while.end2:
  %t48 = load ptr, ptr %data.slot18
  %t49 = load i32, ptr %len.slot5
  %t50 = sub i32 %t49, 1
  %t51 = call i32 @drop_at$s.str(ptr %t48, i32 %t50)
  %drop_end.slot52 = alloca i32
  store i32 %t51, ptr %drop_end.slot52
  %t53 = load %sequence$s.str$tag.arr, ptr %s
  %t54 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t53, ptr %t54
  %t55 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t54, i32 0, i32 0
  %t56 = load ptr, ptr %t55
  %t57 = load i32, ptr %len.slot5
  %t58 = sub i32 %t57, 1
  %t59 = call i32 @store_i32_at(ptr %t56, i32 0, i32 %t58)
  %remove0.slot60 = alloca i32
  store i32 %t59, ptr %remove0.slot60
  %t61 = load ptr, ptr %value.slot22
  %t62 = load i1, ptr %value.owned22
  %return.result4 = alloca ptr
  br i1 %t62, label %return.move4, label %return.clone4
return.move4:
  store i1 false, ptr %value.owned22
  store ptr %t61, ptr %return.result4
  br label %return.ready4
return.clone4:
  %t63 = call ptr @__noria.rt.clone_str(ptr %t61)
  store ptr %t63, ptr %return.result4
  br label %return.ready4
return.ready4:
  %t64 = load ptr, ptr %return.result4
  %t65 = load i1, ptr %value.owned22
  br i1 %t65, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t66 = load ptr, ptr %value.slot22
  call void @__noria.rt.drop_str(ptr %t66)
  br label %drop.local.end5
drop.local.end5:
  %t67 = load i1, ptr %s.owned
  br i1 %t67, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t68 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t68)
  br label %drop.local.end6
drop.local.end6:
  ret ptr %t64
}

define void @sequence_set$s.bool$tag.arr(%sequence$s.bool$tag.arr %s.param, i32 %index.param, i1 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load %sequence$s.bool$tag.arr, ptr %s
  %t1 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.bool$tag.arr, ptr %s
  %t14 = alloca %sequence$s.bool$tag.arr
  store %sequence$s.bool$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.bool$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @drop_at$s.bool(ptr %t19, i32 %t20)
  %drop0.slot22 = alloca i32
  store i32 %t21, ptr %drop0.slot22
  %t23 = load ptr, ptr %data.slot18
  %t24 = load i32, ptr %index
  %t25 = load i1, ptr %value
  %t26 = call i32 @store_at$s.bool(ptr %t23, i32 %t24, i1 %t25)
  %set0.slot27 = alloca i32
  store i32 %t26, ptr %set0.slot27
  %t28 = load i1, ptr %s.owned
  br i1 %t28, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t29 = load %sequence$s.bool$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.arr(%sequence$s.bool$tag.arr %t29)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param, i32 %index.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.f64$tag.arr, ptr %s
  %t14 = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.f64$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @drop_at$s.f64(ptr %t19, i32 %t20)
  %drop0.slot22 = alloca i32
  store i32 %t21, ptr %drop0.slot22
  %t23 = load ptr, ptr %data.slot18
  %t24 = load i32, ptr %index
  %t25 = load double, ptr %value
  %t26 = call i32 @store_at$s.f64(ptr %t23, i32 %t24, double %t25)
  %set0.slot27 = alloca i32
  store i32 %t26, ptr %set0.slot27
  %t28 = load i1, ptr %s.owned
  br i1 %t28, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t29 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t29)
  br label %drop.local.end2
drop.local.end2:
  ret void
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.19, i32 0, i32 1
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

define void @sequence_set$s.str$tag.arr(%sequence$s.str$tag.arr %s.param, i32 %index.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.arr, ptr %s
  %t1 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.str$tag.arr, ptr %s
  %t14 = alloca %sequence$s.str$tag.arr
  store %sequence$s.str$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.str$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @drop_at$s.str(ptr %t19, i32 %t20)
  %drop0.slot22 = alloca i32
  store i32 %t21, ptr %drop0.slot22
  %t23 = load ptr, ptr %data.slot18
  %t24 = load i32, ptr %index
  %t25 = load ptr, ptr %value
  %t26 = call i32 @store_at$s.str(ptr %t23, i32 %t24, ptr %t25)
  %set0.slot27 = alloca i32
  store i32 %t26, ptr %set0.slot27
  %t28 = load i1, ptr %value.owned
  br i1 %t28, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t29 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t29)
  br label %drop.local.end2
drop.local.end2:
  %t30 = load i1, ptr %s.owned
  br i1 %t30, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t31 = load %sequence$s.str$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.str$tag.arr(%sequence$s.str$tag.arr %t31)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define i32 @drop_at$s.bool(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 1
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
}

define i32 @drop_at$s.f64(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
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

define i32 @drop_at$s.str(ptr %p.param, i32 %index.param) {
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
  call void @__noria.rt.drop_str(ptr %t4)
  ret i32 0
}

define i1 @load_at$s.bool(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 1
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i8, ptr %t3
  %t5 = icmp ne i8 %t4, 0
  ret i1 %t5
}

define double @load_at$s.f64(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load double, ptr %t3
  ret double %t4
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

define ptr @load_at$s.str(ptr %p.param, i32 %index.param) {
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
  %t5 = call ptr @__noria.rt.clone_str(ptr %t4)
  ret ptr %t5
}

define i32 @size_of$s.bool() {
entry:
  %t0 = add i32 0, 1
  ret i32 %t0
}

define i32 @size_of$s.f64() {
entry:
  %t0 = add i32 0, 8
  ret i32 %t0
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @size_of$s.str() {
entry:
  %t0 = add i32 0, 8
  ret i32 %t0
}

define i32 @store_at$s.bool(ptr %p.param, i32 %index.param, i1 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i1, ptr %value
  %t3 = mul i32 %t1, 1
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  %t5 = zext i1 %t2 to i8
  store i8 %t5, ptr %t4
  ret i32 0
}

define i32 @store_at$s.f64(ptr %p.param, i32 %index.param, double %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load double, ptr %value
  %t3 = mul i32 %t1, 8
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store double %t2, ptr %t4
  ret i32 0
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

define i32 @store_at$s.str(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = call ptr @__noria.rt.clone_str(ptr %t2)
  %t4 = mul i32 %t1, 8
  %t5 = getelementptr i8, ptr %t0, i32 %t4
  %t6 = call ptr @__noria.rt.clone_str(ptr %t3)
  store ptr %t6, ptr %t5
  call void @__noria.rt.drop_str(ptr %t3)
  %t7 = load i1, ptr %value.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end0
drop.local.end0:
  ret i32 0
}

