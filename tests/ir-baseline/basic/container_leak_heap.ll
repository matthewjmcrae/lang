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

%sequence$s.f64$tag.arr = type { ptr }
%sequence$s.f64$tag.list = type { ptr }
%sequence$s.i32$tag.arr = type { ptr }
%sequence$s.i32$tag.list = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.25 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.32 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.33 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.35 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.39 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.42 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.44 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.45 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.46 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.47 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.48 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.49 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
define i32 @check_arr_i32() {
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
  %t13 = call %sequence$s.i32$tag.arr @__noria_sequence_clone$s.i32$tag.arr(%sequence$s.i32$tag.arr %t12)
  %copy.slot14 = alloca %sequence$s.i32$tag.arr
  %copy.owned14 = alloca i1
  store %sequence$s.i32$tag.arr %t13, ptr %copy.slot14
  store i1 true, ptr %copy.owned14
  %t15 = load %sequence$s.i32$tag.arr, ptr %copy.slot14
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t15, i32 0)
  %t16 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %t17 = load i1, ptr %s.owned1
  br i1 %t17, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t18 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t18)
  br label %drop.local.end0
drop.local.end0:
  store %sequence$s.i32$tag.arr %t16, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t19 = load i32, ptr %a.slot8
  %t20 = icmp ne i32 %t19, 1
  br i1 %t20, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t21 = load i32, ptr %b.slot11
  %t22 = icmp ne i32 %t21, 3
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t23 = phi i1 [ true, %or.short2 ], [ %t22, %or.rhs.join2 ]
  br i1 %t23, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t24 = load %sequence$s.i32$tag.arr, ptr %copy.slot14
  %t25 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t24)
  %t26 = icmp ne i32 %t25, 3
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t27 = phi i1 [ true, %or.short3 ], [ %t26, %or.rhs.join3 ]
  br i1 %t27, label %if.then1, label %if.else1
if.then1:
  %t28 = load i1, ptr %copy.owned14
  br i1 %t28, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t29 = load %sequence$s.i32$tag.arr, ptr %copy.slot14
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t29)
  br label %drop.local.end4
drop.local.end4:
  %t30 = load i1, ptr %s.owned1
  br i1 %t30, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t31 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t31)
  br label %drop.local.end5
drop.local.end5:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t32 = load i1, ptr %copy.owned14
  br i1 %t32, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t33 = load %sequence$s.i32$tag.arr, ptr %copy.slot14
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t33)
  br label %drop.local.end6
drop.local.end6:
  %t34 = load i1, ptr %s.owned1
  br i1 %t34, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t35 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t35)
  br label %drop.local.end7
drop.local.end7:
  ret i32 0
}

define i32 @check_arr_f64() {
entry:
  %t0 = call %sequence$s.f64$tag.arr @sequence_new$s.f64$tag.arr(double 0.0)
  %s.slot1 = alloca %sequence$s.f64$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.f64$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @heappush$s.f64$tag.arr(%sequence$s.f64$tag.arr %t2, double 5.5)
  %t3 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @heappush$s.f64$tag.arr(%sequence$s.f64$tag.arr %t3, double 3.5)
  %t4 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @heappush$s.f64$tag.arr(%sequence$s.f64$tag.arr %t4, double 7.5)
  %t5 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  %t6 = call double @heappop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t5)
  %a.slot7 = alloca double
  store double %t6, ptr %a.slot7
  %t8 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  %t9 = call double @heappop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t8)
  %b.slot10 = alloca double
  store double %t9, ptr %b.slot10
  %t11 = load double, ptr %a.slot7
  %t12 = fcmp une double %t11, 3.5
  br i1 %t12, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t13 = load double, ptr %b.slot10
  %t14 = fcmp une double %t13, 5.5
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t15 = phi i1 [ true, %or.short1 ], [ %t14, %or.rhs.join1 ]
  br i1 %t15, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t16 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  %t17 = call i32 @sequence_len$s.f64$tag.arr(%sequence$s.f64$tag.arr %t16)
  %t18 = icmp ne i32 %t17, 1
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t19 = phi i1 [ true, %or.short2 ], [ %t18, %or.rhs.join2 ]
  br i1 %t19, label %if.then0, label %if.else0
if.then0:
  %t20 = load i1, ptr %s.owned1
  br i1 %t20, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t21 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t21)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t22 = load i1, ptr %s.owned1
  br i1 %t22, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t23 = load %sequence$s.f64$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t23)
  br label %drop.local.end4
drop.local.end4:
  ret i32 0
}

define i32 @check_list_i32() {
entry:
  %t0 = call %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %t2, i32 5)
  %t3 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %t3, i32 3)
  %t4 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %t4, i32 7)
  %t5 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %t5, i32 1)
  %t6 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t7 = call i32 @heappop$s.i32$tag.list(%sequence$s.i32$tag.list %t6)
  %a.slot8 = alloca i32
  store i32 %t7, ptr %a.slot8
  %t9 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t10 = call i32 @heappop$s.i32$tag.list(%sequence$s.i32$tag.list %t9)
  %b.slot11 = alloca i32
  store i32 %t10, ptr %b.slot11
  %t12 = load i32, ptr %a.slot8
  %t13 = icmp ne i32 %t12, 1
  br i1 %t13, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t14 = load i32, ptr %b.slot11
  %t15 = icmp ne i32 %t14, 3
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t16 = phi i1 [ true, %or.short1 ], [ %t15, %or.rhs.join1 ]
  br i1 %t16, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t17 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t18 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t17)
  %t19 = icmp ne i32 %t18, 2
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t20 = phi i1 [ true, %or.short2 ], [ %t19, %or.rhs.join2 ]
  br i1 %t20, label %if.then0, label %if.else0
if.then0:
  %t21 = load i1, ptr %s.owned1
  br i1 %t21, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t22 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t22)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t23 = load i1, ptr %s.owned1
  br i1 %t23, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t24 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t24)
  br label %drop.local.end4
drop.local.end4:
  ret i32 0
}

define i32 @check_list_f64() {
entry:
  %t0 = call %sequence$s.f64$tag.list @sequence_new$s.f64$tag.list(double 0.0)
  %s.slot1 = alloca %sequence$s.f64$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.f64$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @heappush$s.f64$tag.list(%sequence$s.f64$tag.list %t2, double 5.5)
  %t3 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @heappush$s.f64$tag.list(%sequence$s.f64$tag.list %t3, double 3.5)
  %t4 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @heappush$s.f64$tag.list(%sequence$s.f64$tag.list %t4, double 7.5)
  %t5 = load %sequence$s.f64$tag.list, ptr %s.slot1
  %t6 = call double @heappop$s.f64$tag.list(%sequence$s.f64$tag.list %t5)
  %a.slot7 = alloca double
  store double %t6, ptr %a.slot7
  %t8 = load %sequence$s.f64$tag.list, ptr %s.slot1
  %t9 = call double @heappop$s.f64$tag.list(%sequence$s.f64$tag.list %t8)
  %b.slot10 = alloca double
  store double %t9, ptr %b.slot10
  %t11 = load double, ptr %a.slot7
  %t12 = fcmp une double %t11, 3.5
  br i1 %t12, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t13 = load double, ptr %b.slot10
  %t14 = fcmp une double %t13, 5.5
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t15 = phi i1 [ true, %or.short1 ], [ %t14, %or.rhs.join1 ]
  br i1 %t15, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t16 = load %sequence$s.f64$tag.list, ptr %s.slot1
  %t17 = call i32 @sequence_len$s.f64$tag.list(%sequence$s.f64$tag.list %t16)
  %t18 = icmp ne i32 %t17, 1
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t19 = phi i1 [ true, %or.short2 ], [ %t18, %or.rhs.join2 ]
  br i1 %t19, label %if.then0, label %if.else0
if.then0:
  %t20 = load i1, ptr %s.owned1
  br i1 %t20, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t21 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t21)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t22 = load i1, ptr %s.owned1
  br i1 %t22, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t23 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t23)
  br label %drop.local.end4
drop.local.end4:
  ret i32 0
}

define i32 @main() {
entry:
  %t0 = call i32 @check_arr_i32()
  %t1 = icmp ne i32 %t0, 0
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t2 = call i32 @check_arr_f64()
  %t3 = icmp ne i32 %t2, 0
  br i1 %t3, label %if.then1, label %if.else1
if.then1:
  ret i32 2
if.else1:
  br label %if.end1
if.end1:
  %t4 = call i32 @check_list_i32()
  %t5 = icmp ne i32 %t4, 0
  br i1 %t5, label %if.then2, label %if.else2
if.then2:
  ret i32 3
if.else2:
  br label %if.end2
if.end2:
  %t6 = call i32 @check_list_f64()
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

define %sequence$s.f64$tag.list @__noria_sequence_clone$s.f64$tag.list(%sequence$s.f64$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call ptr @alloc_bytes(i32 20)
  %new_sentinel.slot6 = alloca ptr
  store ptr %t5, ptr %new_sentinel.slot6
  %t7 = load ptr, ptr %new_sentinel.slot6
  %t8 = load ptr, ptr %new_sentinel.slot6
  %t9 = call i32 @store_ptr_at(ptr %t7, i32 0, ptr %t8)
  %self0.slot10 = alloca i32
  store i32 %t9, ptr %self0.slot10
  %t11 = load ptr, ptr %new_sentinel.slot6
  %t12 = load ptr, ptr %new_sentinel.slot6
  %t13 = call i32 @store_ptr_at(ptr %t11, i32 1, ptr %t12)
  %self1.slot14 = alloca i32
  store i32 %t13, ptr %self1.slot14
  %t15 = load ptr, ptr %new_sentinel.slot6
  %t16 = call i32 @store_i32_at(ptr %t15, i32 4, i32 0)
  %init_len.slot17 = alloca i32
  store i32 %t16, ptr %init_len.slot17
  %t18 = call i32 @size_of$s.f64()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
integer.overflow.ok1:
  %t19 = sdiv i32 16, %t18
  %value_idx.slot27 = alloca i32
  store i32 %t19, ptr %value_idx.slot27
  %t28 = load ptr, ptr %sentinel.slot4
  %t29 = call ptr @load_ptr_at(ptr %t28, i32 1)
  %node.slot30 = alloca ptr
  store ptr %t29, ptr %node.slot30
  br label %while.cond2
while.cond2:
  %t31 = load ptr, ptr %node.slot30
  %t32 = load ptr, ptr %sentinel.slot4
  %t33 = call i1 @ptr_eq(ptr %t31, ptr %t32)
  %t34 = xor i1 %t33, true
  br i1 %t34, label %while.body2, label %while.end2
while.body2:
  %t35 = load ptr, ptr %node.slot30
  %t36 = load i32, ptr %value_idx.slot27
  %t37 = call double @load_at$s.f64(ptr %t35, i32 %t36)
  %elem.slot38 = alloca double
  store double %t37, ptr %elem.slot38
  %t39 = call i32 @size_of$s.f64()
  %t40 = add i32 16, %t39
  %node_bytes.slot41 = alloca i32
  store i32 %t40, ptr %node_bytes.slot41
  %t42 = load i32, ptr %node_bytes.slot41
  %t43 = call ptr @alloc_bytes(i32 %t42)
  %new_node.slot44 = alloca ptr
  store ptr %t43, ptr %new_node.slot44
  %t45 = load ptr, ptr %new_node.slot44
  %t46 = load i32, ptr %value_idx.slot27
  %t47 = load double, ptr %elem.slot38
  %t48 = call i32 @store_at$s.f64(ptr %t45, i32 %t46, double %t47)
  %store_val.slot49 = alloca i32
  store i32 %t48, ptr %store_val.slot49
  %t50 = load ptr, ptr %new_sentinel.slot6
  %t51 = call ptr @load_ptr_at(ptr %t50, i32 0)
  %last.slot52 = alloca ptr
  store ptr %t51, ptr %last.slot52
  %t53 = load ptr, ptr %new_node.slot44
  %t54 = load ptr, ptr %last.slot52
  %t55 = call i32 @store_ptr_at(ptr %t53, i32 0, ptr %t54)
  %link_prev.slot56 = alloca i32
  store i32 %t55, ptr %link_prev.slot56
  %t57 = load ptr, ptr %new_node.slot44
  %t58 = load ptr, ptr %new_sentinel.slot6
  %t59 = call i32 @store_ptr_at(ptr %t57, i32 1, ptr %t58)
  %link_next.slot60 = alloca i32
  store i32 %t59, ptr %link_next.slot60
  %t61 = load ptr, ptr %last.slot52
  %t62 = load ptr, ptr %new_node.slot44
  %t63 = call i32 @store_ptr_at(ptr %t61, i32 1, ptr %t62)
  %patch_last.slot64 = alloca i32
  store i32 %t63, ptr %patch_last.slot64
  %t65 = load ptr, ptr %new_sentinel.slot6
  %t66 = load ptr, ptr %new_node.slot44
  %t67 = call i32 @store_ptr_at(ptr %t65, i32 0, ptr %t66)
  %patch_sent.slot68 = alloca i32
  store i32 %t67, ptr %patch_sent.slot68
  %t69 = load ptr, ptr %new_sentinel.slot6
  %t70 = call i32 @load_i32_at(ptr %t69, i32 4)
  %cur_len.slot71 = alloca i32
  store i32 %t70, ptr %cur_len.slot71
  %t72 = load ptr, ptr %new_sentinel.slot6
  %t73 = load i32, ptr %cur_len.slot71
  %t74 = add i32 %t73, 1
  %t75 = call i32 @store_i32_at(ptr %t72, i32 4, i32 %t74)
  %new_len.slot76 = alloca i32
  store i32 %t75, ptr %new_len.slot76
  %t77 = load ptr, ptr %node.slot30
  %t78 = call ptr @load_ptr_at(ptr %t77, i32 1)
  store ptr %t78, ptr %node.slot30
  br label %while.cond2
while.end2:
  %t79 = alloca %sequence$s.f64$tag.list
  %t80 = load ptr, ptr %new_sentinel.slot6
  %t81 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t79, i32 0, i32 0
  store ptr %t80, ptr %t81
  %t82 = load %sequence$s.f64$tag.list, ptr %t79
  %t83 = load i1, ptr %s.owned
  br i1 %t83, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t84 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t84)
  br label %drop.local.end3
drop.local.end3:
  ret %sequence$s.f64$tag.list %t82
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

define %sequence$s.i32$tag.list @__noria_sequence_clone$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call ptr @alloc_bytes(i32 20)
  %new_sentinel.slot6 = alloca ptr
  store ptr %t5, ptr %new_sentinel.slot6
  %t7 = load ptr, ptr %new_sentinel.slot6
  %t8 = load ptr, ptr %new_sentinel.slot6
  %t9 = call i32 @store_ptr_at(ptr %t7, i32 0, ptr %t8)
  %self0.slot10 = alloca i32
  store i32 %t9, ptr %self0.slot10
  %t11 = load ptr, ptr %new_sentinel.slot6
  %t12 = load ptr, ptr %new_sentinel.slot6
  %t13 = call i32 @store_ptr_at(ptr %t11, i32 1, ptr %t12)
  %self1.slot14 = alloca i32
  store i32 %t13, ptr %self1.slot14
  %t15 = load ptr, ptr %new_sentinel.slot6
  %t16 = call i32 @store_i32_at(ptr %t15, i32 4, i32 0)
  %init_len.slot17 = alloca i32
  store i32 %t16, ptr %init_len.slot17
  %t18 = call i32 @size_of$s.i32()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
integer.overflow.ok1:
  %t19 = sdiv i32 16, %t18
  %value_idx.slot27 = alloca i32
  store i32 %t19, ptr %value_idx.slot27
  %t28 = load ptr, ptr %sentinel.slot4
  %t29 = call ptr @load_ptr_at(ptr %t28, i32 1)
  %node.slot30 = alloca ptr
  store ptr %t29, ptr %node.slot30
  br label %while.cond2
while.cond2:
  %t31 = load ptr, ptr %node.slot30
  %t32 = load ptr, ptr %sentinel.slot4
  %t33 = call i1 @ptr_eq(ptr %t31, ptr %t32)
  %t34 = xor i1 %t33, true
  br i1 %t34, label %while.body2, label %while.end2
while.body2:
  %t35 = load ptr, ptr %node.slot30
  %t36 = load i32, ptr %value_idx.slot27
  %t37 = call i32 @load_at$s.i32(ptr %t35, i32 %t36)
  %elem.slot38 = alloca i32
  store i32 %t37, ptr %elem.slot38
  %t39 = call i32 @size_of$s.i32()
  %t40 = add i32 16, %t39
  %node_bytes.slot41 = alloca i32
  store i32 %t40, ptr %node_bytes.slot41
  %t42 = load i32, ptr %node_bytes.slot41
  %t43 = call ptr @alloc_bytes(i32 %t42)
  %new_node.slot44 = alloca ptr
  store ptr %t43, ptr %new_node.slot44
  %t45 = load ptr, ptr %new_node.slot44
  %t46 = load i32, ptr %value_idx.slot27
  %t47 = load i32, ptr %elem.slot38
  %t48 = call i32 @store_at$s.i32(ptr %t45, i32 %t46, i32 %t47)
  %store_val.slot49 = alloca i32
  store i32 %t48, ptr %store_val.slot49
  %t50 = load ptr, ptr %new_sentinel.slot6
  %t51 = call ptr @load_ptr_at(ptr %t50, i32 0)
  %last.slot52 = alloca ptr
  store ptr %t51, ptr %last.slot52
  %t53 = load ptr, ptr %new_node.slot44
  %t54 = load ptr, ptr %last.slot52
  %t55 = call i32 @store_ptr_at(ptr %t53, i32 0, ptr %t54)
  %link_prev.slot56 = alloca i32
  store i32 %t55, ptr %link_prev.slot56
  %t57 = load ptr, ptr %new_node.slot44
  %t58 = load ptr, ptr %new_sentinel.slot6
  %t59 = call i32 @store_ptr_at(ptr %t57, i32 1, ptr %t58)
  %link_next.slot60 = alloca i32
  store i32 %t59, ptr %link_next.slot60
  %t61 = load ptr, ptr %last.slot52
  %t62 = load ptr, ptr %new_node.slot44
  %t63 = call i32 @store_ptr_at(ptr %t61, i32 1, ptr %t62)
  %patch_last.slot64 = alloca i32
  store i32 %t63, ptr %patch_last.slot64
  %t65 = load ptr, ptr %new_sentinel.slot6
  %t66 = load ptr, ptr %new_node.slot44
  %t67 = call i32 @store_ptr_at(ptr %t65, i32 0, ptr %t66)
  %patch_sent.slot68 = alloca i32
  store i32 %t67, ptr %patch_sent.slot68
  %t69 = load ptr, ptr %new_sentinel.slot6
  %t70 = call i32 @load_i32_at(ptr %t69, i32 4)
  %cur_len.slot71 = alloca i32
  store i32 %t70, ptr %cur_len.slot71
  %t72 = load ptr, ptr %new_sentinel.slot6
  %t73 = load i32, ptr %cur_len.slot71
  %t74 = add i32 %t73, 1
  %t75 = call i32 @store_i32_at(ptr %t72, i32 4, i32 %t74)
  %new_len.slot76 = alloca i32
  store i32 %t75, ptr %new_len.slot76
  %t77 = load ptr, ptr %node.slot30
  %t78 = call ptr @load_ptr_at(ptr %t77, i32 1)
  store ptr %t78, ptr %node.slot30
  br label %while.cond2
while.end2:
  %t79 = alloca %sequence$s.i32$tag.list
  %t80 = load ptr, ptr %new_sentinel.slot6
  %t81 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t79, i32 0, i32 0
  store ptr %t80, ptr %t81
  %t82 = load %sequence$s.i32$tag.list, ptr %t79
  %t83 = load i1, ptr %s.owned
  br i1 %t83, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t84 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t84)
  br label %drop.local.end3
drop.local.end3:
  ret %sequence$s.i32$tag.list %t82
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

define void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.f64()
  %t7 = icmp ne i32 %t5, 0
  br i1 %t7, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  unreachable
integer.overflow.ok1:
  %t6 = sdiv i32 16, %t5
  %value_idx.slot14 = alloca i32
  store i32 %t6, ptr %value_idx.slot14
  %t15 = load ptr, ptr %sentinel.slot4
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 1)
  %node.slot17 = alloca ptr
  store ptr %t16, ptr %node.slot17
  br label %while.cond2
while.cond2:
  %t18 = load ptr, ptr %node.slot17
  %t19 = load ptr, ptr %sentinel.slot4
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br i1 %t21, label %while.body2, label %while.end2
while.body2:
  %t22 = load ptr, ptr %node.slot17
  %t23 = call ptr @load_ptr_at(ptr %t22, i32 1)
  %next.slot24 = alloca ptr
  store ptr %t23, ptr %next.slot24
  %t25 = load ptr, ptr %node.slot17
  %t26 = load i32, ptr %value_idx.slot14
  %t27 = call i32 @drop_at$s.f64(ptr %t25, i32 %t26)
  %drop0.slot28 = alloca i32
  store i32 %t27, ptr %drop0.slot28
  %t29 = load ptr, ptr %node.slot17
  %t30 = call i32 @release_bytes(ptr %t29)
  %free0.slot31 = alloca i32
  store i32 %t30, ptr %free0.slot31
  %t32 = load ptr, ptr %next.slot24
  store ptr %t32, ptr %node.slot17
  br label %while.cond2
while.end2:
  %t33 = load ptr, ptr %sentinel.slot4
  %t34 = call i32 @release_bytes(ptr %t33)
  %free_sent.slot35 = alloca i32
  store i32 %t34, ptr %free_sent.slot35
  %t36 = load i1, ptr %s.owned
  br i1 %t36, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t37 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t37)
  br label %drop.local.end3
drop.local.end3:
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

define void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.i32()
  %t7 = icmp ne i32 %t5, 0
  br i1 %t7, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  unreachable
integer.overflow.ok1:
  %t6 = sdiv i32 16, %t5
  %value_idx.slot14 = alloca i32
  store i32 %t6, ptr %value_idx.slot14
  %t15 = load ptr, ptr %sentinel.slot4
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 1)
  %node.slot17 = alloca ptr
  store ptr %t16, ptr %node.slot17
  br label %while.cond2
while.cond2:
  %t18 = load ptr, ptr %node.slot17
  %t19 = load ptr, ptr %sentinel.slot4
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br i1 %t21, label %while.body2, label %while.end2
while.body2:
  %t22 = load ptr, ptr %node.slot17
  %t23 = call ptr @load_ptr_at(ptr %t22, i32 1)
  %next.slot24 = alloca ptr
  store ptr %t23, ptr %next.slot24
  %t25 = load ptr, ptr %node.slot17
  %t26 = load i32, ptr %value_idx.slot14
  %t27 = call i32 @drop_at$s.i32(ptr %t25, i32 %t26)
  %drop0.slot28 = alloca i32
  store i32 %t27, ptr %drop0.slot28
  %t29 = load ptr, ptr %node.slot17
  %t30 = call i32 @release_bytes(ptr %t29)
  %free0.slot31 = alloca i32
  store i32 %t30, ptr %free0.slot31
  %t32 = load ptr, ptr %next.slot24
  store ptr %t32, ptr %node.slot17
  br label %while.cond2
while.end2:
  %t33 = load ptr, ptr %sentinel.slot4
  %t34 = call i32 @release_bytes(ptr %t33)
  %free_sent.slot35 = alloca i32
  store i32 %t34, ptr %free_sent.slot35
  %t36 = load i1, ptr %s.owned
  br i1 %t36, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t37 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t37)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define double @heappop$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = call i32 @sequence_len$s.f64$tag.arr(%sequence$s.f64$tag.arr %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.f64$tag.arr, ptr %s
  %t7 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t6, i32 0)
  %root.slot8 = alloca double
  store double %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.f64$tag.arr, ptr %s
  %t12 = call double @sequence_pop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t11)
  %_.slot13 = alloca double
  store double %t12, ptr %_.slot13
  %t14 = load double, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t16)
  br label %drop.local.end2
drop.local.end2:
  ret double %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.f64$tag.arr, ptr %s
  %t18 = call double @sequence_pop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t17)
  %last.slot19 = alloca double
  store double %t18, ptr %last.slot19
  %t20 = load %sequence$s.f64$tag.arr, ptr %s
  %t21 = load double, ptr %last.slot19
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t20, i32 0, double %t21)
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
  %t42 = load %sequence$s.f64$tag.arr, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t42, i32 %t43)
  %t45 = load %sequence$s.f64$tag.arr, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t45, i32 %t46)
  %t48 = fcmp olt double %t44, %t47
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
  %t53 = load %sequence$s.f64$tag.arr, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t53, i32 %t54)
  %t56 = load %sequence$s.f64$tag.arr, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t56, i32 %t57)
  %t59 = fcmp olt double %t55, %t58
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
  %t64 = load %sequence$s.f64$tag.arr, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t64, i32 %t65)
  %tmp.slot67 = alloca double
  store double %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.f64$tag.arr, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t68, i32 %t69)
  %sval.slot71 = alloca double
  store double %t70, ptr %sval.slot71
  %t72 = load %sequence$s.f64$tag.arr, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load double, ptr %sval.slot71
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t72, i32 %t73, double %t74)
  %t75 = load %sequence$s.f64$tag.arr, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load double, ptr %tmp.slot67
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t75, i32 %t76, double %t77)
  %t78 = load i32, ptr %smallest.slot38
  store i32 %t78, ptr %i.slot25
  br label %if.end8
if.end8:
  br label %while.cond3
while.end3:
  %t79 = load double, ptr %root.slot8
  %t80 = load i1, ptr %s.owned
  br i1 %t80, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t81 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t81)
  br label %drop.local.end9
drop.local.end9:
  ret double %t79
}

define double @heappop$s.f64$tag.list(%sequence$s.f64$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = call i32 @sequence_len$s.f64$tag.list(%sequence$s.f64$tag.list %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.f64$tag.list, ptr %s
  %t7 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t6, i32 0)
  %root.slot8 = alloca double
  store double %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.f64$tag.list, ptr %s
  %t12 = call double @sequence_pop$s.f64$tag.list(%sequence$s.f64$tag.list %t11)
  %_.slot13 = alloca double
  store double %t12, ptr %_.slot13
  %t14 = load double, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t16)
  br label %drop.local.end2
drop.local.end2:
  ret double %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.f64$tag.list, ptr %s
  %t18 = call double @sequence_pop$s.f64$tag.list(%sequence$s.f64$tag.list %t17)
  %last.slot19 = alloca double
  store double %t18, ptr %last.slot19
  %t20 = load %sequence$s.f64$tag.list, ptr %s
  %t21 = load double, ptr %last.slot19
  call void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %t20, i32 0, double %t21)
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
  %t42 = load %sequence$s.f64$tag.list, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t42, i32 %t43)
  %t45 = load %sequence$s.f64$tag.list, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t45, i32 %t46)
  %t48 = fcmp olt double %t44, %t47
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
  %t53 = load %sequence$s.f64$tag.list, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t53, i32 %t54)
  %t56 = load %sequence$s.f64$tag.list, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t56, i32 %t57)
  %t59 = fcmp olt double %t55, %t58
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
  %t64 = load %sequence$s.f64$tag.list, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t64, i32 %t65)
  %tmp.slot67 = alloca double
  store double %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.f64$tag.list, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t68, i32 %t69)
  %sval.slot71 = alloca double
  store double %t70, ptr %sval.slot71
  %t72 = load %sequence$s.f64$tag.list, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load double, ptr %sval.slot71
  call void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %t72, i32 %t73, double %t74)
  %t75 = load %sequence$s.f64$tag.list, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load double, ptr %tmp.slot67
  call void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %t75, i32 %t76, double %t77)
  %t78 = load i32, ptr %smallest.slot38
  store i32 %t78, ptr %i.slot25
  br label %if.end8
if.end8:
  br label %while.cond3
while.end3:
  %t79 = load double, ptr %root.slot8
  %t80 = load i1, ptr %s.owned
  br i1 %t80, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t81 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t81)
  br label %drop.local.end9
drop.local.end9:
  ret double %t79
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
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.12, i32 0, i32 1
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

define i32 @heappop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.i32$tag.list, ptr %s
  %t7 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t6, i32 0)
  %root.slot8 = alloca i32
  store i32 %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.i32$tag.list, ptr %s
  %t12 = call i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %t11)
  %_.slot13 = alloca i32
  store i32 %t12, ptr %_.slot13
  %t14 = load i32, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t16)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.i32$tag.list, ptr %s
  %t18 = call i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %t17)
  %last.slot19 = alloca i32
  store i32 %t18, ptr %last.slot19
  %t20 = load %sequence$s.i32$tag.list, ptr %s
  %t21 = load i32, ptr %last.slot19
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t20, i32 0, i32 %t21)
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
  %t42 = load %sequence$s.i32$tag.list, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t42, i32 %t43)
  %t45 = load %sequence$s.i32$tag.list, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t45, i32 %t46)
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
  %t53 = load %sequence$s.i32$tag.list, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t53, i32 %t54)
  %t56 = load %sequence$s.i32$tag.list, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t56, i32 %t57)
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
  %t64 = load %sequence$s.i32$tag.list, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t64, i32 %t65)
  %tmp.slot67 = alloca i32
  store i32 %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.i32$tag.list, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t68, i32 %t69)
  %sval.slot71 = alloca i32
  store i32 %t70, ptr %sval.slot71
  %t72 = load %sequence$s.i32$tag.list, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load i32, ptr %sval.slot71
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t72, i32 %t73, i32 %t74)
  %t75 = load %sequence$s.i32$tag.list, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load i32, ptr %tmp.slot67
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t75, i32 %t76, i32 %t77)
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
  %t81 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t81)
  br label %drop.local.end9
drop.local.end9:
  ret i32 %t79
}

define void @heappush$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.arr
  store %sequence$s.f64$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.arr, ptr %s
  %t1 = load double, ptr %value
  call void @sequence_push$s.f64$tag.arr(%sequence$s.f64$tag.arr %t0, double %t1)
  %t2 = load %sequence$s.f64$tag.arr, ptr %s
  %t3 = call i32 @sequence_len$s.f64$tag.arr(%sequence$s.f64$tag.arr %t2)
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
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.f64$tag.arr, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t23, i32 %t24)
  %t26 = load %sequence$s.f64$tag.arr, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t26, i32 %t27)
  %t29 = fcmp olt double %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.f64$tag.arr, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t30, i32 %t31)
  %tmp.slot33 = alloca double
  store double %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.f64$tag.arr, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call double @sequence_get$s.f64$tag.arr(%sequence$s.f64$tag.arr %t34, i32 %t35)
  %pval.slot37 = alloca double
  store double %t36, ptr %pval.slot37
  %t38 = load %sequence$s.f64$tag.arr, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load double, ptr %pval.slot37
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t38, i32 %t39, double %t40)
  %t41 = load %sequence$s.f64$tag.arr, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load double, ptr %tmp.slot33
  call void @sequence_set$s.f64$tag.arr(%sequence$s.f64$tag.arr %t41, i32 %t42, double %t43)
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
  %t46 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
}

define void @heappush$s.f64$tag.list(%sequence$s.f64$tag.list %s.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = load double, ptr %value
  call void @sequence_push$s.f64$tag.list(%sequence$s.f64$tag.list %t0, double %t1)
  %t2 = load %sequence$s.f64$tag.list, ptr %s
  %t3 = call i32 @sequence_len$s.f64$tag.list(%sequence$s.f64$tag.list %t2)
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
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.f64$tag.list, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t23, i32 %t24)
  %t26 = load %sequence$s.f64$tag.list, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t26, i32 %t27)
  %t29 = fcmp olt double %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.f64$tag.list, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t30, i32 %t31)
  %tmp.slot33 = alloca double
  store double %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.f64$tag.list, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t34, i32 %t35)
  %pval.slot37 = alloca double
  store double %t36, ptr %pval.slot37
  %t38 = load %sequence$s.f64$tag.list, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load double, ptr %pval.slot37
  call void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %t38, i32 %t39, double %t40)
  %t41 = load %sequence$s.f64$tag.list, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load double, ptr %tmp.slot33
  call void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %t41, i32 %t42, double %t43)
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
  %t46 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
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
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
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

define void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = load i32, ptr %value
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t0, i32 %t1)
  %t2 = load %sequence$s.i32$tag.list, ptr %s
  %t3 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t2)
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
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.i32$tag.list, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t23, i32 %t24)
  %t26 = load %sequence$s.i32$tag.list, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t26, i32 %t27)
  %t29 = icmp slt i32 %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.i32$tag.list, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t30, i32 %t31)
  %tmp.slot33 = alloca i32
  store i32 %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.i32$tag.list, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t34, i32 %t35)
  %pval.slot37 = alloca i32
  store i32 %t36, ptr %pval.slot37
  %t38 = load %sequence$s.i32$tag.list, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load i32, ptr %pval.slot37
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t38, i32 %t39, i32 %t40)
  %t41 = load %sequence$s.i32$tag.list, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load i32, ptr %tmp.slot33
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t41, i32 %t42, i32 %t43)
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
  %t46 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
}

define i32 @sequence_len$s.f64$tag.arr(%sequence$s.f64$tag.arr %s.param) {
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
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.f64$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.arr(%sequence$s.f64$tag.arr %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define i32 @sequence_len$s.f64$tag.list(%sequence$s.f64$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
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

define i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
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

define %sequence$s.f64$tag.list @sequence_new$s.f64$tag.list(double %sample.param) {
entry:
  %sample = alloca double
  store double %sample.param, ptr %sample
  %t0 = call ptr @alloc_bytes(i32 20)
  %sentinel.slot1 = alloca ptr
  store ptr %t0, ptr %sentinel.slot1
  %t2 = load ptr, ptr %sentinel.slot1
  %t3 = load ptr, ptr %sentinel.slot1
  %t4 = call i32 @store_ptr_at(ptr %t2, i32 0, ptr %t3)
  %self0.slot5 = alloca i32
  store i32 %t4, ptr %self0.slot5
  %t6 = load ptr, ptr %sentinel.slot1
  %t7 = load ptr, ptr %sentinel.slot1
  %t8 = call i32 @store_ptr_at(ptr %t6, i32 1, ptr %t7)
  %self1.slot9 = alloca i32
  store i32 %t8, ptr %self1.slot9
  %t10 = load ptr, ptr %sentinel.slot1
  %t11 = call i32 @store_i32_at(ptr %t10, i32 4, i32 0)
  %init_len.slot12 = alloca i32
  store i32 %t11, ptr %init_len.slot12
  %t13 = alloca %sequence$s.f64$tag.list
  %t14 = load ptr, ptr %sentinel.slot1
  %t15 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t13, i32 0, i32 0
  store ptr %t14, ptr %t15
  %t16 = load %sequence$s.f64$tag.list, ptr %t13
  ret %sequence$s.f64$tag.list %t16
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

define %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call ptr @alloc_bytes(i32 20)
  %sentinel.slot1 = alloca ptr
  store ptr %t0, ptr %sentinel.slot1
  %t2 = load ptr, ptr %sentinel.slot1
  %t3 = load ptr, ptr %sentinel.slot1
  %t4 = call i32 @store_ptr_at(ptr %t2, i32 0, ptr %t3)
  %self0.slot5 = alloca i32
  store i32 %t4, ptr %self0.slot5
  %t6 = load ptr, ptr %sentinel.slot1
  %t7 = load ptr, ptr %sentinel.slot1
  %t8 = call i32 @store_ptr_at(ptr %t6, i32 1, ptr %t7)
  %self1.slot9 = alloca i32
  store i32 %t8, ptr %self1.slot9
  %t10 = load ptr, ptr %sentinel.slot1
  %t11 = call i32 @store_i32_at(ptr %t10, i32 4, i32 0)
  %init_len.slot12 = alloca i32
  store i32 %t11, ptr %init_len.slot12
  %t13 = alloca %sequence$s.i32$tag.list
  %t14 = load ptr, ptr %sentinel.slot1
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t13, i32 0, i32 0
  store ptr %t14, ptr %t15
  %t16 = load %sequence$s.i32$tag.list, ptr %t13
  ret %sequence$s.i32$tag.list %t16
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.22, i32 0, i32 1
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

define double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.23, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.f64$tag.list, ptr %s
  %t14 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.f64()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.24, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.25, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call double @load_at$s.f64(ptr %t37, i32 %t38)
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t41 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t41)
  br label %drop.local.end5
drop.local.end5:
  ret double %t39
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.26, i32 0, i32 1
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

define i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.list, ptr %s
  %t14 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.i32()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.28, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.29, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call i32 @load_at$s.i32(ptr %t37, i32 %t38)
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t41 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t41)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t39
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
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.30, i32 0, i32 1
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

define double @sequence_pop$s.f64$tag.list(%sequence$s.f64$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %len.slot7
  %t9 = icmp sle i32 %t8, 0
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.31, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t11 = load ptr, ptr %sentinel.slot4
  %t12 = call ptr @load_ptr_at(ptr %t11, i32 0)
  %last.slot13 = alloca ptr
  store ptr %t12, ptr %last.slot13
  %t14 = call i32 @size_of$s.f64()
  %t16 = icmp ne i32 %t14, 0
  br i1 %t16, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.33, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.overflow.ok2:
  %t15 = sdiv i32 16, %t14
  %value_idx.slot23 = alloca i32
  store i32 %t15, ptr %value_idx.slot23
  %t24 = load ptr, ptr %last.slot13
  %t25 = load i32, ptr %value_idx.slot23
  %t26 = call double @load_at$s.f64(ptr %t24, i32 %t25)
  %value.slot27 = alloca double
  store double %t26, ptr %value.slot27
  %t28 = load ptr, ptr %last.slot13
  %t29 = load i32, ptr %value_idx.slot23
  %t30 = call i32 @drop_at$s.f64(ptr %t28, i32 %t29)
  %drop0.slot31 = alloca i32
  store i32 %t30, ptr %drop0.slot31
  %t32 = load ptr, ptr %last.slot13
  %t33 = call ptr @load_ptr_at(ptr %t32, i32 0)
  %prev.slot34 = alloca ptr
  store ptr %t33, ptr %prev.slot34
  %t35 = load ptr, ptr %sentinel.slot4
  %t36 = load ptr, ptr %prev.slot34
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 0, ptr %t36)
  %patch_sent.slot38 = alloca i32
  store i32 %t37, ptr %patch_sent.slot38
  %t39 = load ptr, ptr %prev.slot34
  %t40 = load ptr, ptr %sentinel.slot4
  %t41 = call i32 @store_ptr_at(ptr %t39, i32 1, ptr %t40)
  %patch_prev.slot42 = alloca i32
  store i32 %t41, ptr %patch_prev.slot42
  %t43 = load ptr, ptr %sentinel.slot4
  %t44 = load i32, ptr %len.slot7
  %t45 = sub i32 %t44, 1
  %t46 = call i32 @store_i32_at(ptr %t43, i32 4, i32 %t45)
  %dec.slot47 = alloca i32
  store i32 %t46, ptr %dec.slot47
  %t48 = load ptr, ptr %last.slot13
  %t49 = call i32 @release_bytes(ptr %t48)
  %free0.slot50 = alloca i32
  store i32 %t49, ptr %free0.slot50
  %t51 = load double, ptr %value.slot27
  %t52 = load i1, ptr %s.owned
  br i1 %t52, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t53 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t53)
  br label %drop.local.end3
drop.local.end3:
  ret double %t51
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
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.34, i32 0, i32 1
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

define i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %len.slot7
  %t9 = icmp sle i32 %t8, 0
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t11 = load ptr, ptr %sentinel.slot4
  %t12 = call ptr @load_ptr_at(ptr %t11, i32 0)
  %last.slot13 = alloca ptr
  store ptr %t12, ptr %last.slot13
  %t14 = call i32 @size_of$s.i32()
  %t16 = icmp ne i32 %t14, 0
  br i1 %t16, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.36, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.overflow.ok2:
  %t15 = sdiv i32 16, %t14
  %value_idx.slot23 = alloca i32
  store i32 %t15, ptr %value_idx.slot23
  %t24 = load ptr, ptr %last.slot13
  %t25 = load i32, ptr %value_idx.slot23
  %t26 = call i32 @load_at$s.i32(ptr %t24, i32 %t25)
  %value.slot27 = alloca i32
  store i32 %t26, ptr %value.slot27
  %t28 = load ptr, ptr %last.slot13
  %t29 = load i32, ptr %value_idx.slot23
  %t30 = call i32 @drop_at$s.i32(ptr %t28, i32 %t29)
  %drop0.slot31 = alloca i32
  store i32 %t30, ptr %drop0.slot31
  %t32 = load ptr, ptr %last.slot13
  %t33 = call ptr @load_ptr_at(ptr %t32, i32 0)
  %prev.slot34 = alloca ptr
  store ptr %t33, ptr %prev.slot34
  %t35 = load ptr, ptr %sentinel.slot4
  %t36 = load ptr, ptr %prev.slot34
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 0, ptr %t36)
  %patch_sent.slot38 = alloca i32
  store i32 %t37, ptr %patch_sent.slot38
  %t39 = load ptr, ptr %prev.slot34
  %t40 = load ptr, ptr %sentinel.slot4
  %t41 = call i32 @store_ptr_at(ptr %t39, i32 1, ptr %t40)
  %patch_prev.slot42 = alloca i32
  store i32 %t41, ptr %patch_prev.slot42
  %t43 = load ptr, ptr %sentinel.slot4
  %t44 = load i32, ptr %len.slot7
  %t45 = sub i32 %t44, 1
  %t46 = call i32 @store_i32_at(ptr %t43, i32 4, i32 %t45)
  %dec.slot47 = alloca i32
  store i32 %t46, ptr %dec.slot47
  %t48 = load ptr, ptr %last.slot13
  %t49 = call i32 @release_bytes(ptr %t48)
  %free0.slot50 = alloca i32
  store i32 %t49, ptr %free0.slot50
  %t51 = load i32, ptr %value.slot27
  %t52 = load i1, ptr %s.owned
  br i1 %t52, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t53 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t53)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t51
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

define void @sequence_push$s.f64$tag.list(%sequence$s.f64$tag.list %s.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.f64()
  %t6 = add i32 16, %t5
  %node_bytes.slot7 = alloca i32
  store i32 %t6, ptr %node_bytes.slot7
  %t8 = load i32, ptr %node_bytes.slot7
  %t9 = call ptr @alloc_bytes(i32 %t8)
  %node.slot10 = alloca ptr
  store ptr %t9, ptr %node.slot10
  %t11 = call i32 @size_of$s.f64()
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.38, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok1:
  %t12 = sdiv i32 16, %t11
  %value_idx.slot20 = alloca i32
  store i32 %t12, ptr %value_idx.slot20
  %t21 = load ptr, ptr %node.slot10
  %t22 = load i32, ptr %value_idx.slot20
  %t23 = load double, ptr %value
  %t24 = call i32 @store_at$s.f64(ptr %t21, i32 %t22, double %t23)
  %store_val.slot25 = alloca i32
  store i32 %t24, ptr %store_val.slot25
  %t26 = load ptr, ptr %sentinel.slot4
  %t27 = call ptr @load_ptr_at(ptr %t26, i32 0)
  %last.slot28 = alloca ptr
  store ptr %t27, ptr %last.slot28
  %t29 = load ptr, ptr %node.slot10
  %t30 = load ptr, ptr %last.slot28
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 0, ptr %t30)
  %link_prev.slot32 = alloca i32
  store i32 %t31, ptr %link_prev.slot32
  %t33 = load ptr, ptr %node.slot10
  %t34 = load ptr, ptr %sentinel.slot4
  %t35 = call i32 @store_ptr_at(ptr %t33, i32 1, ptr %t34)
  %link_next.slot36 = alloca i32
  store i32 %t35, ptr %link_next.slot36
  %t37 = load ptr, ptr %last.slot28
  %t38 = load ptr, ptr %node.slot10
  %t39 = call i32 @store_ptr_at(ptr %t37, i32 1, ptr %t38)
  %patch_last.slot40 = alloca i32
  store i32 %t39, ptr %patch_last.slot40
  %t41 = load ptr, ptr %sentinel.slot4
  %t42 = load ptr, ptr %node.slot10
  %t43 = call i32 @store_ptr_at(ptr %t41, i32 0, ptr %t42)
  %patch_sent.slot44 = alloca i32
  store i32 %t43, ptr %patch_sent.slot44
  %t45 = load ptr, ptr %sentinel.slot4
  %t46 = call i32 @load_i32_at(ptr %t45, i32 4)
  %len.slot47 = alloca i32
  store i32 %t46, ptr %len.slot47
  %t48 = load ptr, ptr %sentinel.slot4
  %t49 = load i32, ptr %len.slot47
  %t50 = add i32 %t49, 1
  %t51 = call i32 @store_i32_at(ptr %t48, i32 4, i32 %t50)
  %new_len.slot52 = alloca i32
  store i32 %t51, ptr %new_len.slot52
  %t53 = load i1, ptr %s.owned
  br i1 %t53, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t54 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t54)
  br label %drop.local.end2
drop.local.end2:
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

define void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.i32()
  %t6 = add i32 16, %t5
  %node_bytes.slot7 = alloca i32
  store i32 %t6, ptr %node_bytes.slot7
  %t8 = load i32, ptr %node_bytes.slot7
  %t9 = call ptr @alloc_bytes(i32 %t8)
  %node.slot10 = alloca ptr
  store ptr %t9, ptr %node.slot10
  %t11 = call i32 @size_of$s.i32()
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.40, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.41, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok1:
  %t12 = sdiv i32 16, %t11
  %value_idx.slot20 = alloca i32
  store i32 %t12, ptr %value_idx.slot20
  %t21 = load ptr, ptr %node.slot10
  %t22 = load i32, ptr %value_idx.slot20
  %t23 = load i32, ptr %value
  %t24 = call i32 @store_at$s.i32(ptr %t21, i32 %t22, i32 %t23)
  %store_val.slot25 = alloca i32
  store i32 %t24, ptr %store_val.slot25
  %t26 = load ptr, ptr %sentinel.slot4
  %t27 = call ptr @load_ptr_at(ptr %t26, i32 0)
  %last.slot28 = alloca ptr
  store ptr %t27, ptr %last.slot28
  %t29 = load ptr, ptr %node.slot10
  %t30 = load ptr, ptr %last.slot28
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 0, ptr %t30)
  %link_prev.slot32 = alloca i32
  store i32 %t31, ptr %link_prev.slot32
  %t33 = load ptr, ptr %node.slot10
  %t34 = load ptr, ptr %sentinel.slot4
  %t35 = call i32 @store_ptr_at(ptr %t33, i32 1, ptr %t34)
  %link_next.slot36 = alloca i32
  store i32 %t35, ptr %link_next.slot36
  %t37 = load ptr, ptr %last.slot28
  %t38 = load ptr, ptr %node.slot10
  %t39 = call i32 @store_ptr_at(ptr %t37, i32 1, ptr %t38)
  %patch_last.slot40 = alloca i32
  store i32 %t39, ptr %patch_last.slot40
  %t41 = load ptr, ptr %sentinel.slot4
  %t42 = load ptr, ptr %node.slot10
  %t43 = call i32 @store_ptr_at(ptr %t41, i32 0, ptr %t42)
  %patch_sent.slot44 = alloca i32
  store i32 %t43, ptr %patch_sent.slot44
  %t45 = load ptr, ptr %sentinel.slot4
  %t46 = call i32 @load_i32_at(ptr %t45, i32 4)
  %len.slot47 = alloca i32
  store i32 %t46, ptr %len.slot47
  %t48 = load ptr, ptr %sentinel.slot4
  %t49 = load i32, ptr %len.slot47
  %t50 = add i32 %t49, 1
  %t51 = call i32 @store_i32_at(ptr %t48, i32 4, i32 %t50)
  %new_len.slot52 = alloca i32
  store i32 %t51, ptr %new_len.slot52
  %t53 = load i1, ptr %s.owned
  br i1 %t53, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t54 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t54)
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.42, i32 0, i32 1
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

define void @sequence_set$s.f64$tag.list(%sequence$s.f64$tag.list %s.param, i32 %index.param, double %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %sequence$s.f64$tag.list, ptr %s
  %t1 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.43, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.f64$tag.list, ptr %s
  %t14 = alloca %sequence$s.f64$tag.list
  store %sequence$s.f64$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.f64$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.f64()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.44, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.45, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call i32 @drop_at$s.f64(ptr %t37, i32 %t38)
  %drop0.slot40 = alloca i32
  store i32 %t39, ptr %drop0.slot40
  %t41 = load ptr, ptr %node.slot18
  %t42 = load i32, ptr %value_idx.slot28
  %t43 = load double, ptr %value
  %t44 = call i32 @store_at$s.f64(ptr %t41, i32 %t42, double %t43)
  %set0.slot45 = alloca i32
  store i32 %t44, ptr %set0.slot45
  %t46 = load i1, ptr %s.owned
  br i1 %t46, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t47 = load %sequence$s.f64$tag.list, ptr %s
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t47)
  br label %drop.local.end5
drop.local.end5:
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.46, i32 0, i32 1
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

define void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.47, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.list, ptr %s
  %t14 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.i32()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.48, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.49, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call i32 @drop_at$s.i32(ptr %t37, i32 %t38)
  %drop0.slot40 = alloca i32
  store i32 %t39, ptr %drop0.slot40
  %t41 = load ptr, ptr %node.slot18
  %t42 = load i32, ptr %value_idx.slot28
  %t43 = load i32, ptr %value
  %t44 = call i32 @store_at$s.i32(ptr %t41, i32 %t42, i32 %t43)
  %set0.slot45 = alloca i32
  store i32 %t44, ptr %set0.slot45
  %t46 = load i1, ptr %s.owned
  br i1 %t46, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t47 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t47)
  br label %drop.local.end5
drop.local.end5:
  ret void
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

