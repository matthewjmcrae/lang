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

%sequence$s.bool$tag.list = type { ptr }
%sequence$s.f64$tag.list = type { ptr }
%sequence$s.i32$tag.list = type { ptr }
%sequence$s.str$tag.list = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.25 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_insert: index out of bounds\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.32 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.33 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_insert: index out of bounds\0A\00" }
@.str.35 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.39 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.42 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.44 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.45 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.46 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.47 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.48 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.49 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.50 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.51 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.52 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.53 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.54 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.55 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.56 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.57 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.58 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.59 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_remove: index out of bounds\0A\00" }
@.str.60 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.61 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.62 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"sequence_remove: index out of bounds\0A\00" }
@.str.63 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.64 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.65 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.66 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.67 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.68 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.69 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.70 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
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
  %t0 = call %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t2, i32 1)
  %t3 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t3, i32 2)
  %t4 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t4, i32 3)
  %t5 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t5, i32 1, i32 20)
  %t6 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @sequence_insert$s.i32$tag.list(%sequence$s.i32$tag.list %t6, i32 1, i32 10)
  %t7 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t8 = call i32 @sequence_remove$s.i32$tag.list(%sequence$s.i32$tag.list %t7, i32 0)
  %removed.slot9 = alloca i32
  store i32 %t8, ptr %removed.slot9
  %t10 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t11 = call i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %t10)
  %popped.slot12 = alloca i32
  store i32 %t11, ptr %popped.slot12
  %t13 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t14 = call %sequence$s.i32$tag.list @__noria_sequence_clone$s.i32$tag.list(%sequence$s.i32$tag.list %t13)
  %copy.slot15 = alloca %sequence$s.i32$tag.list
  %copy.owned15 = alloca i1
  store %sequence$s.i32$tag.list %t14, ptr %copy.slot15
  store i1 true, ptr %copy.owned15
  %t16 = load %sequence$s.i32$tag.list, ptr %copy.slot15
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t16, i32 99)
  %t17 = call %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 0)
  %t18 = load i1, ptr %s.owned1
  br i1 %t18, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t19 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t19)
  br label %drop.local.end0
drop.local.end0:
  store %sequence$s.i32$tag.list %t17, ptr %s.slot1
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
  %t25 = load %sequence$s.i32$tag.list, ptr %copy.slot15
  %t26 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t25)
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
  %t30 = load %sequence$s.i32$tag.list, ptr %copy.slot15
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t30)
  br label %drop.local.end4
drop.local.end4:
  %t31 = load i1, ptr %s.owned1
  br i1 %t31, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t32 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t32)
  br label %drop.local.end5
drop.local.end5:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t33 = load i1, ptr %copy.owned15
  br i1 %t33, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t34 = load %sequence$s.i32$tag.list, ptr %copy.slot15
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t34)
  br label %drop.local.end6
drop.local.end6:
  %t35 = load i1, ptr %s.owned1
  br i1 %t35, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t36 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t36)
  br label %drop.local.end7
drop.local.end7:
  ret i32 0
}

define i32 @check_f64() {
entry:
  %t0 = call %sequence$s.f64$tag.list @sequence_new$s.f64$tag.list(double 0.0)
  %s.slot1 = alloca %sequence$s.f64$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.f64$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @sequence_push$s.f64$tag.list(%sequence$s.f64$tag.list %t2, double 1.5)
  %t3 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @sequence_push$s.f64$tag.list(%sequence$s.f64$tag.list %t3, double 2.5)
  %t4 = load %sequence$s.f64$tag.list, ptr %s.slot1
  %t5 = call double @sequence_pop$s.f64$tag.list(%sequence$s.f64$tag.list %t4)
  %popped.slot6 = alloca double
  store double %t5, ptr %popped.slot6
  %t7 = load %sequence$s.f64$tag.list, ptr %s.slot1
  %t8 = call double @sequence_get$s.f64$tag.list(%sequence$s.f64$tag.list %t7, i32 0)
  %t9 = fcmp une double %t8, 1.5
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load double, ptr %popped.slot6
  %t11 = fcmp une double %t10, 2.5
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t12 = phi i1 [ true, %or.short1 ], [ %t11, %or.rhs.join1 ]
  br i1 %t12, label %if.then0, label %if.else0
if.then0:
  %t13 = load i1, ptr %s.owned1
  br i1 %t13, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t14 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t14)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t15 = load i1, ptr %s.owned1
  br i1 %t15, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t16 = load %sequence$s.f64$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.f64$tag.list(%sequence$s.f64$tag.list %t16)
  br label %drop.local.end3
drop.local.end3:
  ret i32 0
}

define i32 @check_bool() {
entry:
  %t0 = call %sequence$s.bool$tag.list @sequence_new$s.bool$tag.list(i1 false)
  %s.slot1 = alloca %sequence$s.bool$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.bool$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = load %sequence$s.bool$tag.list, ptr %s.slot1
  call void @sequence_push$s.bool$tag.list(%sequence$s.bool$tag.list %t2, i1 true)
  %t3 = load %sequence$s.bool$tag.list, ptr %s.slot1
  call void @sequence_push$s.bool$tag.list(%sequence$s.bool$tag.list %t3, i1 false)
  %t4 = load %sequence$s.bool$tag.list, ptr %s.slot1
  %t5 = call i1 @sequence_pop$s.bool$tag.list(%sequence$s.bool$tag.list %t4)
  %popped.slot6 = alloca i1
  store i1 %t5, ptr %popped.slot6
  %t7 = load %sequence$s.bool$tag.list, ptr %s.slot1
  %t8 = call i1 @sequence_get$s.bool$tag.list(%sequence$s.bool$tag.list %t7, i32 0)
  %t9 = xor i1 %t8, true
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load i1, ptr %popped.slot6
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = load i1, ptr %s.owned1
  br i1 %t12, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t13 = load %sequence$s.bool$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t13)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t14 = load i1, ptr %s.owned1
  br i1 %t14, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t15 = load %sequence$s.bool$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t15)
  br label %drop.local.end3
drop.local.end3:
  ret i32 0
}

define i32 @check_str() {
entry:
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  %t1 = call %sequence$s.str$tag.list @sequence_new$s.str$tag.list(ptr %t0)
  %s.slot2 = alloca %sequence$s.str$tag.list
  %s.owned2 = alloca i1
  store %sequence$s.str$tag.list %t1, ptr %s.slot2
  store i1 true, ptr %s.owned2
  %t3 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t4 = call ptr @heap_n(i32 1)
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t3, ptr %t4)
  call void @__noria.rt.drop_str(ptr %t4)
  %t5 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t6 = call ptr @heap_n(i32 2)
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t5, ptr %t6)
  call void @__noria.rt.drop_str(ptr %t6)
  %t7 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t8 = call ptr @heap_n(i32 3)
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t7, ptr %t8)
  call void @__noria.rt.drop_str(ptr %t8)
  %t9 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t10 = call ptr @heap_n(i32 4)
  call void @sequence_set$s.str$tag.list(%sequence$s.str$tag.list %t9, i32 1, ptr %t10)
  call void @__noria.rt.drop_str(ptr %t10)
  %t11 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t12 = call ptr @heap_n(i32 5)
  call void @sequence_insert$s.str$tag.list(%sequence$s.str$tag.list %t11, i32 1, ptr %t12)
  call void @__noria.rt.drop_str(ptr %t12)
  %t13 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t14 = call ptr @sequence_remove$s.str$tag.list(%sequence$s.str$tag.list %t13, i32 0)
  %removed.slot15 = alloca ptr
  %removed.owned15 = alloca i1
  store ptr %t14, ptr %removed.slot15
  store i1 true, ptr %removed.owned15
  %t16 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t17 = call ptr @sequence_pop$s.str$tag.list(%sequence$s.str$tag.list %t16)
  %popped.slot18 = alloca ptr
  %popped.owned18 = alloca i1
  store ptr %t17, ptr %popped.slot18
  store i1 true, ptr %popped.owned18
  %t19 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t20 = call %sequence$s.str$tag.list @__noria_sequence_clone$s.str$tag.list(%sequence$s.str$tag.list %t19)
  %copy.slot21 = alloca %sequence$s.str$tag.list
  %copy.owned21 = alloca i1
  store %sequence$s.str$tag.list %t20, ptr %copy.slot21
  store i1 true, ptr %copy.owned21
  %t22 = load %sequence$s.str$tag.list, ptr %copy.slot21
  %t23 = call ptr @heap_n(i32 6)
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t22, ptr %t23)
  call void @__noria.rt.drop_str(ptr %t23)
  %t24 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.4, i32 0, i32 1
  %t25 = call %sequence$s.str$tag.list @sequence_new$s.str$tag.list(ptr %t24)
  %t26 = load i1, ptr %s.owned2
  br i1 %t26, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t27 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t27)
  br label %drop.local.end0
drop.local.end0:
  store %sequence$s.str$tag.list %t25, ptr %s.slot2
  store i1 true, ptr %s.owned2
  %t28 = load ptr, ptr %removed.slot15
  %t29 = call i64 @strlen(ptr %t28)
  %t30 = trunc i64 %t29 to i32
  %t31 = icmp ne i32 %t30, 1
  br i1 %t31, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t32 = load ptr, ptr %popped.slot18
  %t33 = call i64 @strlen(ptr %t32)
  %t34 = trunc i64 %t33 to i32
  %t35 = icmp ne i32 %t34, 3
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t36 = phi i1 [ true, %or.short2 ], [ %t35, %or.rhs.join2 ]
  br i1 %t36, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t37 = load %sequence$s.str$tag.list, ptr %copy.slot21
  %t38 = call i32 @sequence_len$s.str$tag.list(%sequence$s.str$tag.list %t37)
  %t39 = icmp ne i32 %t38, 3
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t40 = phi i1 [ true, %or.short3 ], [ %t39, %or.rhs.join3 ]
  br i1 %t40, label %if.then1, label %if.else1
if.then1:
  %t41 = load i1, ptr %copy.owned21
  br i1 %t41, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t42 = load %sequence$s.str$tag.list, ptr %copy.slot21
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t42)
  br label %drop.local.end4
drop.local.end4:
  %t43 = load i1, ptr %popped.owned18
  br i1 %t43, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t44 = load ptr, ptr %popped.slot18
  call void @__noria.rt.drop_str(ptr %t44)
  br label %drop.local.end5
drop.local.end5:
  %t45 = load i1, ptr %removed.owned15
  br i1 %t45, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t46 = load ptr, ptr %removed.slot15
  call void @__noria.rt.drop_str(ptr %t46)
  br label %drop.local.end6
drop.local.end6:
  %t47 = load i1, ptr %s.owned2
  br i1 %t47, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t48 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t48)
  br label %drop.local.end7
drop.local.end7:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t49 = load i1, ptr %copy.owned21
  br i1 %t49, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t50 = load %sequence$s.str$tag.list, ptr %copy.slot21
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t50)
  br label %drop.local.end8
drop.local.end8:
  %t51 = load i1, ptr %popped.owned18
  br i1 %t51, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t52 = load ptr, ptr %popped.slot18
  call void @__noria.rt.drop_str(ptr %t52)
  br label %drop.local.end9
drop.local.end9:
  %t53 = load i1, ptr %removed.owned15
  br i1 %t53, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t54 = load ptr, ptr %removed.slot15
  call void @__noria.rt.drop_str(ptr %t54)
  br label %drop.local.end10
drop.local.end10:
  %t55 = load i1, ptr %s.owned2
  br i1 %t55, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t56 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t56)
  br label %drop.local.end11
drop.local.end11:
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

define %sequence$s.bool$tag.list @__noria_sequence_clone$s.bool$tag.list(%sequence$s.bool$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.list, ptr %s
  %t1 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t1, i32 0, i32 0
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
  %t18 = call i32 @size_of$s.bool()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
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
  %t37 = call i1 @load_at$s.bool(ptr %t35, i32 %t36)
  %elem.slot38 = alloca i1
  store i1 %t37, ptr %elem.slot38
  %t39 = call i32 @size_of$s.bool()
  %t40 = add i32 16, %t39
  %node_bytes.slot41 = alloca i32
  store i32 %t40, ptr %node_bytes.slot41
  %t42 = load i32, ptr %node_bytes.slot41
  %t43 = call ptr @alloc_bytes(i32 %t42)
  %new_node.slot44 = alloca ptr
  store ptr %t43, ptr %new_node.slot44
  %t45 = load ptr, ptr %new_node.slot44
  %t46 = load i32, ptr %value_idx.slot27
  %t47 = load i1, ptr %elem.slot38
  %t48 = call i32 @store_at$s.bool(ptr %t45, i32 %t46, i1 %t47)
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
  %t79 = alloca %sequence$s.bool$tag.list
  %t80 = load ptr, ptr %new_sentinel.slot6
  %t81 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t79, i32 0, i32 0
  store ptr %t80, ptr %t81
  %t82 = load %sequence$s.bool$tag.list, ptr %t79
  %t83 = load i1, ptr %s.owned
  br i1 %t83, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t84 = load %sequence$s.bool$tag.list, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t84)
  br label %drop.local.end3
drop.local.end3:
  ret %sequence$s.bool$tag.list %t82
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
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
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
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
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

define %sequence$s.str$tag.list @__noria_sequence_clone$s.str$tag.list(%sequence$s.str$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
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
  %t18 = call i32 @size_of$s.str()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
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
  %t37 = call ptr @load_at$s.str(ptr %t35, i32 %t36)
  %elem.slot38 = alloca ptr
  %elem.owned38 = alloca i1
  store ptr %t37, ptr %elem.slot38
  store i1 true, ptr %elem.owned38
  %t39 = call i32 @size_of$s.str()
  %t40 = add i32 16, %t39
  %node_bytes.slot41 = alloca i32
  store i32 %t40, ptr %node_bytes.slot41
  %t42 = load i32, ptr %node_bytes.slot41
  %t43 = call ptr @alloc_bytes(i32 %t42)
  %new_node.slot44 = alloca ptr
  store ptr %t43, ptr %new_node.slot44
  %t45 = load ptr, ptr %new_node.slot44
  %t46 = load i32, ptr %value_idx.slot27
  %t47 = load ptr, ptr %elem.slot38
  %t48 = call i32 @store_at$s.str(ptr %t45, i32 %t46, ptr %t47)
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
  %t79 = load i1, ptr %elem.owned38
  br i1 %t79, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t80 = load ptr, ptr %elem.slot38
  call void @__noria.rt.drop_str(ptr %t80)
  br label %drop.local.end3
drop.local.end3:
  br label %while.cond2
while.end2:
  %t81 = alloca %sequence$s.str$tag.list
  %t82 = load ptr, ptr %new_sentinel.slot6
  %t83 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t81, i32 0, i32 0
  store ptr %t82, ptr %t83
  %t84 = load %sequence$s.str$tag.list, ptr %t81
  %t85 = load i1, ptr %s.owned
  br i1 %t85, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t86 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t86)
  br label %drop.local.end4
drop.local.end4:
  ret %sequence$s.str$tag.list %t84
}

define void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.list, ptr %s
  %t1 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.bool()
  %t7 = icmp ne i32 %t5, 0
  br i1 %t7, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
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
  %t27 = call i32 @drop_at$s.bool(ptr %t25, i32 %t26)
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
  %t37 = load %sequence$s.bool$tag.list, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t37)
  br label %drop.local.end3
drop.local.end3:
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
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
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
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.20, i32 0, i32 1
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

define void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.str()
  %t7 = icmp ne i32 %t5, 0
  br i1 %t7, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.22, i32 0, i32 1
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
  %t27 = call i32 @drop_at$s.str(ptr %t25, i32 %t26)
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
  %t37 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t37)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define i1 @sequence_get$s.bool$tag.list(%sequence$s.bool$tag.list %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.bool$tag.list, ptr %s
  %t1 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t1, i32 0, i32 0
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
  %t13 = load %sequence$s.bool$tag.list, ptr %s
  %t14 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.bool()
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
  %t39 = call i1 @load_at$s.bool(ptr %t37, i32 %t38)
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t41 = load %sequence$s.bool$tag.list, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t41)
  br label %drop.local.end5
drop.local.end5:
  ret i1 %t39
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.26, i32 0, i32 1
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
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.28, i32 0, i32 1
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

define void @sequence_insert$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param, i32 %value.param) {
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
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %index
  %t9 = icmp slt i32 %t8, 0
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load i32, ptr %index
  %t11 = load i32, ptr %len.slot7
  %t12 = icmp sgt i32 %t10, %t11
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.29, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t15 = load i32, ptr %index
  %t16 = load i32, ptr %len.slot7
  %t17 = icmp eq i32 %t15, %t16
  br i1 %t17, label %if.then2, label %if.else2
if.then2:
  %t18 = call i32 @size_of$s.i32()
  %t19 = add i32 16, %t18
  %node_bytes.slot20 = alloca i32
  store i32 %t19, ptr %node_bytes.slot20
  %t21 = load i32, ptr %node_bytes.slot20
  %t22 = call ptr @alloc_bytes(i32 %t21)
  %node.slot23 = alloca ptr
  store ptr %t22, ptr %node.slot23
  %t24 = call i32 @size_of$s.i32()
  %t26 = icmp ne i32 %t24, 0
  br i1 %t26, label %integer.divisor.ok3, label %integer.divisor.fail3
integer.divisor.fail3:
  %t27 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.30, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.divisor.ok3:
  %t28 = icmp eq i32 16, -2147483648
  %t29 = icmp eq i32 %t24, -1
  %t30 = and i1 %t28, %t29
  %t31 = xor i1 %t30, true
  br i1 %t31, label %integer.overflow.ok4, label %integer.overflow.fail4
integer.overflow.fail4:
  %t32 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.31, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t32)
  unreachable
integer.overflow.ok4:
  %t25 = sdiv i32 16, %t24
  %value_idx.slot33 = alloca i32
  store i32 %t25, ptr %value_idx.slot33
  %t34 = load ptr, ptr %node.slot23
  %t35 = load i32, ptr %value_idx.slot33
  %t36 = load i32, ptr %value
  %t37 = call i32 @store_at$s.i32(ptr %t34, i32 %t35, i32 %t36)
  %store_val.slot38 = alloca i32
  store i32 %t37, ptr %store_val.slot38
  %t39 = load ptr, ptr %sentinel.slot4
  %t40 = call ptr @load_ptr_at(ptr %t39, i32 0)
  %last.slot41 = alloca ptr
  store ptr %t40, ptr %last.slot41
  %t42 = load ptr, ptr %node.slot23
  %t43 = load ptr, ptr %last.slot41
  %t44 = call i32 @store_ptr_at(ptr %t42, i32 0, ptr %t43)
  %link_prev.slot45 = alloca i32
  store i32 %t44, ptr %link_prev.slot45
  %t46 = load ptr, ptr %node.slot23
  %t47 = load ptr, ptr %sentinel.slot4
  %t48 = call i32 @store_ptr_at(ptr %t46, i32 1, ptr %t47)
  %link_next.slot49 = alloca i32
  store i32 %t48, ptr %link_next.slot49
  %t50 = load ptr, ptr %last.slot41
  %t51 = load ptr, ptr %node.slot23
  %t52 = call i32 @store_ptr_at(ptr %t50, i32 1, ptr %t51)
  %patch_last.slot53 = alloca i32
  store i32 %t52, ptr %patch_last.slot53
  %t54 = load ptr, ptr %sentinel.slot4
  %t55 = load ptr, ptr %node.slot23
  %t56 = call i32 @store_ptr_at(ptr %t54, i32 0, ptr %t55)
  %patch_sent.slot57 = alloca i32
  store i32 %t56, ptr %patch_sent.slot57
  %t58 = load ptr, ptr %sentinel.slot4
  %t59 = load i32, ptr %len.slot7
  %t60 = add i32 %t59, 1
  %t61 = call i32 @store_i32_at(ptr %t58, i32 4, i32 %t60)
  %new_len.slot62 = alloca i32
  store i32 %t61, ptr %new_len.slot62
  %t63 = load i1, ptr %s.owned
  br i1 %t63, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t64 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t64)
  br label %drop.local.end5
drop.local.end5:
  ret void
if.else2:
  br label %if.end2
if.end2:
  %t65 = load ptr, ptr %sentinel.slot4
  %t66 = call ptr @load_ptr_at(ptr %t65, i32 1)
  %node.slot67 = alloca ptr
  store ptr %t66, ptr %node.slot67
  %i.slot68 = alloca i32
  store i32 0, ptr %i.slot68
  br label %while.cond6
while.cond6:
  %t69 = load i32, ptr %i.slot68
  %t70 = load i32, ptr %index
  %t71 = icmp slt i32 %t69, %t70
  br i1 %t71, label %while.body6, label %while.end6
while.body6:
  %t72 = load ptr, ptr %node.slot67
  %t73 = call ptr @load_ptr_at(ptr %t72, i32 1)
  store ptr %t73, ptr %node.slot67
  %t74 = load i32, ptr %i.slot68
  %t75 = add i32 %t74, 1
  store i32 %t75, ptr %i.slot68
  br label %while.cond6
while.end6:
  %t76 = load ptr, ptr %node.slot67
  %t77 = call ptr @load_ptr_at(ptr %t76, i32 0)
  %before.slot78 = alloca ptr
  store ptr %t77, ptr %before.slot78
  %t79 = call i32 @size_of$s.i32()
  %t80 = add i32 16, %t79
  %node_bytes.slot81 = alloca i32
  store i32 %t80, ptr %node_bytes.slot81
  %t82 = load i32, ptr %node_bytes.slot81
  %t83 = call ptr @alloc_bytes(i32 %t82)
  %new_node.slot84 = alloca ptr
  store ptr %t83, ptr %new_node.slot84
  %t85 = call i32 @size_of$s.i32()
  %t87 = icmp ne i32 %t85, 0
  br i1 %t87, label %integer.divisor.ok7, label %integer.divisor.fail7
integer.divisor.fail7:
  %t88 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t88)
  unreachable
integer.divisor.ok7:
  %t89 = icmp eq i32 16, -2147483648
  %t90 = icmp eq i32 %t85, -1
  %t91 = and i1 %t89, %t90
  %t92 = xor i1 %t91, true
  br i1 %t92, label %integer.overflow.ok8, label %integer.overflow.fail8
integer.overflow.fail8:
  %t93 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.33, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t93)
  unreachable
integer.overflow.ok8:
  %t86 = sdiv i32 16, %t85
  %value_idx.slot94 = alloca i32
  store i32 %t86, ptr %value_idx.slot94
  %t95 = load ptr, ptr %new_node.slot84
  %t96 = load i32, ptr %value_idx.slot94
  %t97 = load i32, ptr %value
  %t98 = call i32 @store_at$s.i32(ptr %t95, i32 %t96, i32 %t97)
  %store_val.slot99 = alloca i32
  store i32 %t98, ptr %store_val.slot99
  %t100 = load ptr, ptr %new_node.slot84
  %t101 = load ptr, ptr %before.slot78
  %t102 = call i32 @store_ptr_at(ptr %t100, i32 0, ptr %t101)
  %link_prev.slot103 = alloca i32
  store i32 %t102, ptr %link_prev.slot103
  %t104 = load ptr, ptr %new_node.slot84
  %t105 = load ptr, ptr %node.slot67
  %t106 = call i32 @store_ptr_at(ptr %t104, i32 1, ptr %t105)
  %link_next.slot107 = alloca i32
  store i32 %t106, ptr %link_next.slot107
  %t108 = load ptr, ptr %before.slot78
  %t109 = load ptr, ptr %new_node.slot84
  %t110 = call i32 @store_ptr_at(ptr %t108, i32 1, ptr %t109)
  %patch_before.slot111 = alloca i32
  store i32 %t110, ptr %patch_before.slot111
  %t112 = load ptr, ptr %node.slot67
  %t113 = load ptr, ptr %new_node.slot84
  %t114 = call i32 @store_ptr_at(ptr %t112, i32 0, ptr %t113)
  %patch_node.slot115 = alloca i32
  store i32 %t114, ptr %patch_node.slot115
  %t116 = load ptr, ptr %sentinel.slot4
  %t117 = load i32, ptr %len.slot7
  %t118 = add i32 %t117, 1
  %t119 = call i32 @store_i32_at(ptr %t116, i32 4, i32 %t118)
  %new_len.slot120 = alloca i32
  store i32 %t119, ptr %new_len.slot120
  %t121 = load i1, ptr %s.owned
  br i1 %t121, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t122 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t122)
  br label %drop.local.end9
drop.local.end9:
  ret void
}

define void @sequence_insert$s.str$tag.list(%sequence$s.str$tag.list %s.param, i32 %index.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %index
  %t9 = icmp slt i32 %t8, 0
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load i32, ptr %index
  %t11 = load i32, ptr %len.slot7
  %t12 = icmp sgt i32 %t10, %t11
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.34, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t15 = load i32, ptr %index
  %t16 = load i32, ptr %len.slot7
  %t17 = icmp eq i32 %t15, %t16
  br i1 %t17, label %if.then2, label %if.else2
if.then2:
  %t18 = call i32 @size_of$s.str()
  %t19 = add i32 16, %t18
  %node_bytes.slot20 = alloca i32
  store i32 %t19, ptr %node_bytes.slot20
  %t21 = load i32, ptr %node_bytes.slot20
  %t22 = call ptr @alloc_bytes(i32 %t21)
  %node.slot23 = alloca ptr
  store ptr %t22, ptr %node.slot23
  %t24 = call i32 @size_of$s.str()
  %t26 = icmp ne i32 %t24, 0
  br i1 %t26, label %integer.divisor.ok3, label %integer.divisor.fail3
integer.divisor.fail3:
  %t27 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.divisor.ok3:
  %t28 = icmp eq i32 16, -2147483648
  %t29 = icmp eq i32 %t24, -1
  %t30 = and i1 %t28, %t29
  %t31 = xor i1 %t30, true
  br i1 %t31, label %integer.overflow.ok4, label %integer.overflow.fail4
integer.overflow.fail4:
  %t32 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.36, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t32)
  unreachable
integer.overflow.ok4:
  %t25 = sdiv i32 16, %t24
  %value_idx.slot33 = alloca i32
  store i32 %t25, ptr %value_idx.slot33
  %t34 = load ptr, ptr %node.slot23
  %t35 = load i32, ptr %value_idx.slot33
  %t36 = load ptr, ptr %value
  %t37 = call i32 @store_at$s.str(ptr %t34, i32 %t35, ptr %t36)
  %store_val.slot38 = alloca i32
  store i32 %t37, ptr %store_val.slot38
  %t39 = load ptr, ptr %sentinel.slot4
  %t40 = call ptr @load_ptr_at(ptr %t39, i32 0)
  %last.slot41 = alloca ptr
  store ptr %t40, ptr %last.slot41
  %t42 = load ptr, ptr %node.slot23
  %t43 = load ptr, ptr %last.slot41
  %t44 = call i32 @store_ptr_at(ptr %t42, i32 0, ptr %t43)
  %link_prev.slot45 = alloca i32
  store i32 %t44, ptr %link_prev.slot45
  %t46 = load ptr, ptr %node.slot23
  %t47 = load ptr, ptr %sentinel.slot4
  %t48 = call i32 @store_ptr_at(ptr %t46, i32 1, ptr %t47)
  %link_next.slot49 = alloca i32
  store i32 %t48, ptr %link_next.slot49
  %t50 = load ptr, ptr %last.slot41
  %t51 = load ptr, ptr %node.slot23
  %t52 = call i32 @store_ptr_at(ptr %t50, i32 1, ptr %t51)
  %patch_last.slot53 = alloca i32
  store i32 %t52, ptr %patch_last.slot53
  %t54 = load ptr, ptr %sentinel.slot4
  %t55 = load ptr, ptr %node.slot23
  %t56 = call i32 @store_ptr_at(ptr %t54, i32 0, ptr %t55)
  %patch_sent.slot57 = alloca i32
  store i32 %t56, ptr %patch_sent.slot57
  %t58 = load ptr, ptr %sentinel.slot4
  %t59 = load i32, ptr %len.slot7
  %t60 = add i32 %t59, 1
  %t61 = call i32 @store_i32_at(ptr %t58, i32 4, i32 %t60)
  %new_len.slot62 = alloca i32
  store i32 %t61, ptr %new_len.slot62
  %t63 = load i1, ptr %value.owned
  br i1 %t63, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t64 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t64)
  br label %drop.local.end5
drop.local.end5:
  %t65 = load i1, ptr %s.owned
  br i1 %t65, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t66 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t66)
  br label %drop.local.end6
drop.local.end6:
  ret void
if.else2:
  br label %if.end2
if.end2:
  %t67 = load ptr, ptr %sentinel.slot4
  %t68 = call ptr @load_ptr_at(ptr %t67, i32 1)
  %node.slot69 = alloca ptr
  store ptr %t68, ptr %node.slot69
  %i.slot70 = alloca i32
  store i32 0, ptr %i.slot70
  br label %while.cond7
while.cond7:
  %t71 = load i32, ptr %i.slot70
  %t72 = load i32, ptr %index
  %t73 = icmp slt i32 %t71, %t72
  br i1 %t73, label %while.body7, label %while.end7
while.body7:
  %t74 = load ptr, ptr %node.slot69
  %t75 = call ptr @load_ptr_at(ptr %t74, i32 1)
  store ptr %t75, ptr %node.slot69
  %t76 = load i32, ptr %i.slot70
  %t77 = add i32 %t76, 1
  store i32 %t77, ptr %i.slot70
  br label %while.cond7
while.end7:
  %t78 = load ptr, ptr %node.slot69
  %t79 = call ptr @load_ptr_at(ptr %t78, i32 0)
  %before.slot80 = alloca ptr
  store ptr %t79, ptr %before.slot80
  %t81 = call i32 @size_of$s.str()
  %t82 = add i32 16, %t81
  %node_bytes.slot83 = alloca i32
  store i32 %t82, ptr %node_bytes.slot83
  %t84 = load i32, ptr %node_bytes.slot83
  %t85 = call ptr @alloc_bytes(i32 %t84)
  %new_node.slot86 = alloca ptr
  store ptr %t85, ptr %new_node.slot86
  %t87 = call i32 @size_of$s.str()
  %t89 = icmp ne i32 %t87, 0
  br i1 %t89, label %integer.divisor.ok8, label %integer.divisor.fail8
integer.divisor.fail8:
  %t90 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t90)
  unreachable
integer.divisor.ok8:
  %t91 = icmp eq i32 16, -2147483648
  %t92 = icmp eq i32 %t87, -1
  %t93 = and i1 %t91, %t92
  %t94 = xor i1 %t93, true
  br i1 %t94, label %integer.overflow.ok9, label %integer.overflow.fail9
integer.overflow.fail9:
  %t95 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.38, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t95)
  unreachable
integer.overflow.ok9:
  %t88 = sdiv i32 16, %t87
  %value_idx.slot96 = alloca i32
  store i32 %t88, ptr %value_idx.slot96
  %t97 = load ptr, ptr %new_node.slot86
  %t98 = load i32, ptr %value_idx.slot96
  %t99 = load ptr, ptr %value
  %t100 = call i32 @store_at$s.str(ptr %t97, i32 %t98, ptr %t99)
  %store_val.slot101 = alloca i32
  store i32 %t100, ptr %store_val.slot101
  %t102 = load ptr, ptr %new_node.slot86
  %t103 = load ptr, ptr %before.slot80
  %t104 = call i32 @store_ptr_at(ptr %t102, i32 0, ptr %t103)
  %link_prev.slot105 = alloca i32
  store i32 %t104, ptr %link_prev.slot105
  %t106 = load ptr, ptr %new_node.slot86
  %t107 = load ptr, ptr %node.slot69
  %t108 = call i32 @store_ptr_at(ptr %t106, i32 1, ptr %t107)
  %link_next.slot109 = alloca i32
  store i32 %t108, ptr %link_next.slot109
  %t110 = load ptr, ptr %before.slot80
  %t111 = load ptr, ptr %new_node.slot86
  %t112 = call i32 @store_ptr_at(ptr %t110, i32 1, ptr %t111)
  %patch_before.slot113 = alloca i32
  store i32 %t112, ptr %patch_before.slot113
  %t114 = load ptr, ptr %node.slot69
  %t115 = load ptr, ptr %new_node.slot86
  %t116 = call i32 @store_ptr_at(ptr %t114, i32 0, ptr %t115)
  %patch_node.slot117 = alloca i32
  store i32 %t116, ptr %patch_node.slot117
  %t118 = load ptr, ptr %sentinel.slot4
  %t119 = load i32, ptr %len.slot7
  %t120 = add i32 %t119, 1
  %t121 = call i32 @store_i32_at(ptr %t118, i32 4, i32 %t120)
  %new_len.slot122 = alloca i32
  store i32 %t121, ptr %new_len.slot122
  %t123 = load i1, ptr %s.owned
  br i1 %t123, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t124 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t124)
  br label %drop.local.end10
drop.local.end10:
  %t125 = load i1, ptr %value.owned
  br i1 %t125, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t126 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t126)
  br label %drop.local.end11
drop.local.end11:
  ret void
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

define i32 @sequence_len$s.str$tag.list(%sequence$s.str$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %sequence$s.bool$tag.list @sequence_new$s.bool$tag.list(i1 %sample.param) {
entry:
  %sample = alloca i1
  store i1 %sample.param, ptr %sample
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
  %t13 = alloca %sequence$s.bool$tag.list
  %t14 = load ptr, ptr %sentinel.slot1
  %t15 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t13, i32 0, i32 0
  store ptr %t14, ptr %t15
  %t16 = load %sequence$s.bool$tag.list, ptr %t13
  ret %sequence$s.bool$tag.list %t16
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

define %sequence$s.str$tag.list @sequence_new$s.str$tag.list(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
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
  %t13 = alloca %sequence$s.str$tag.list
  %t14 = load ptr, ptr %sentinel.slot1
  %t15 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t13, i32 0, i32 0
  store ptr %t14, ptr %t15
  %t16 = load %sequence$s.str$tag.list, ptr %t13
  %t17 = load i1, ptr %sample.owned
  br i1 %t17, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t18 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end0
drop.local.end0:
  ret %sequence$s.str$tag.list %t16
}

define i1 @sequence_pop$s.bool$tag.list(%sequence$s.bool$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.bool$tag.list, ptr %s
  %t1 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t1, i32 0, i32 0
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
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t11 = load ptr, ptr %sentinel.slot4
  %t12 = call ptr @load_ptr_at(ptr %t11, i32 0)
  %last.slot13 = alloca ptr
  store ptr %t12, ptr %last.slot13
  %t14 = call i32 @size_of$s.bool()
  %t16 = icmp ne i32 %t14, 0
  br i1 %t16, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.40, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.41, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.overflow.ok2:
  %t15 = sdiv i32 16, %t14
  %value_idx.slot23 = alloca i32
  store i32 %t15, ptr %value_idx.slot23
  %t24 = load ptr, ptr %last.slot13
  %t25 = load i32, ptr %value_idx.slot23
  %t26 = call i1 @load_at$s.bool(ptr %t24, i32 %t25)
  %value.slot27 = alloca i1
  store i1 %t26, ptr %value.slot27
  %t28 = load ptr, ptr %last.slot13
  %t29 = load i32, ptr %value_idx.slot23
  %t30 = call i32 @drop_at$s.bool(ptr %t28, i32 %t29)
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
  %t51 = load i1, ptr %value.slot27
  %t52 = load i1, ptr %s.owned
  br i1 %t52, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t53 = load %sequence$s.bool$tag.list, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t53)
  br label %drop.local.end3
drop.local.end3:
  ret i1 %t51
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
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.42, i32 0, i32 1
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
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.43, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.44, i32 0, i32 1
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
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.45, i32 0, i32 1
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
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.46, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.47, i32 0, i32 1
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

define ptr @sequence_pop$s.str$tag.list(%sequence$s.str$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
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
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.48, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t11 = load ptr, ptr %sentinel.slot4
  %t12 = call ptr @load_ptr_at(ptr %t11, i32 0)
  %last.slot13 = alloca ptr
  store ptr %t12, ptr %last.slot13
  %t14 = call i32 @size_of$s.str()
  %t16 = icmp ne i32 %t14, 0
  br i1 %t16, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.49, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.50, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.overflow.ok2:
  %t15 = sdiv i32 16, %t14
  %value_idx.slot23 = alloca i32
  store i32 %t15, ptr %value_idx.slot23
  %t24 = load ptr, ptr %last.slot13
  %t25 = load i32, ptr %value_idx.slot23
  %t26 = call ptr @load_at$s.str(ptr %t24, i32 %t25)
  %value.slot27 = alloca ptr
  %value.owned27 = alloca i1
  store ptr %t26, ptr %value.slot27
  store i1 true, ptr %value.owned27
  %t28 = load ptr, ptr %last.slot13
  %t29 = load i32, ptr %value_idx.slot23
  %t30 = call i32 @drop_at$s.str(ptr %t28, i32 %t29)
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
  %t51 = load ptr, ptr %value.slot27
  %t52 = load i1, ptr %value.owned27
  %return.result3 = alloca ptr
  br i1 %t52, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %value.owned27
  store ptr %t51, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t53 = call ptr @__noria.rt.clone_str(ptr %t51)
  store ptr %t53, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t54 = load ptr, ptr %return.result3
  %t55 = load i1, ptr %value.owned27
  br i1 %t55, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t56 = load ptr, ptr %value.slot27
  call void @__noria.rt.drop_str(ptr %t56)
  br label %drop.local.end4
drop.local.end4:
  %t57 = load i1, ptr %s.owned
  br i1 %t57, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t58 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t58)
  br label %drop.local.end5
drop.local.end5:
  ret ptr %t54
}

define void @sequence_push$s.bool$tag.list(%sequence$s.bool$tag.list %s.param, i1 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load %sequence$s.bool$tag.list, ptr %s
  %t1 = alloca %sequence$s.bool$tag.list
  store %sequence$s.bool$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.bool$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.bool()
  %t6 = add i32 16, %t5
  %node_bytes.slot7 = alloca i32
  store i32 %t6, ptr %node_bytes.slot7
  %t8 = load i32, ptr %node_bytes.slot7
  %t9 = call ptr @alloc_bytes(i32 %t8)
  %node.slot10 = alloca ptr
  store ptr %t9, ptr %node.slot10
  %t11 = call i32 @size_of$s.bool()
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.51, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.52, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok1:
  %t12 = sdiv i32 16, %t11
  %value_idx.slot20 = alloca i32
  store i32 %t12, ptr %value_idx.slot20
  %t21 = load ptr, ptr %node.slot10
  %t22 = load i32, ptr %value_idx.slot20
  %t23 = load i1, ptr %value
  %t24 = call i32 @store_at$s.bool(ptr %t21, i32 %t22, i1 %t23)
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
  %t54 = load %sequence$s.bool$tag.list, ptr %s
  call void @__noria_sequence_drop$s.bool$tag.list(%sequence$s.bool$tag.list %t54)
  br label %drop.local.end2
drop.local.end2:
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
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.53, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.54, i32 0, i32 1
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
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.55, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.56, i32 0, i32 1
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

define void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %s.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.str()
  %t6 = add i32 16, %t5
  %node_bytes.slot7 = alloca i32
  store i32 %t6, ptr %node_bytes.slot7
  %t8 = load i32, ptr %node_bytes.slot7
  %t9 = call ptr @alloc_bytes(i32 %t8)
  %node.slot10 = alloca ptr
  store ptr %t9, ptr %node.slot10
  %t11 = call i32 @size_of$s.str()
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.57, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.58, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok1:
  %t12 = sdiv i32 16, %t11
  %value_idx.slot20 = alloca i32
  store i32 %t12, ptr %value_idx.slot20
  %t21 = load ptr, ptr %node.slot10
  %t22 = load i32, ptr %value_idx.slot20
  %t23 = load ptr, ptr %value
  %t24 = call i32 @store_at$s.str(ptr %t21, i32 %t22, ptr %t23)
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
  %t53 = load i1, ptr %value.owned
  br i1 %t53, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t54 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t54)
  br label %drop.local.end2
drop.local.end2:
  %t55 = load i1, ptr %s.owned
  br i1 %t55, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t56 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t56)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define i32 @sequence_remove$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param) {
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
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %index
  %t9 = icmp slt i32 %t8, 0
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load i32, ptr %index
  %t11 = load i32, ptr %len.slot7
  %t12 = icmp sge i32 %t10, %t11
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.59, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t15 = load ptr, ptr %sentinel.slot4
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 1)
  %node.slot17 = alloca ptr
  store ptr %t16, ptr %node.slot17
  %t18 = call i32 @size_of$s.i32()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.60, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok2:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.61, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
integer.overflow.ok3:
  %t19 = sdiv i32 16, %t18
  %value_idx.slot27 = alloca i32
  store i32 %t19, ptr %value_idx.slot27
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond4
while.cond4:
  %t29 = load i32, ptr %i.slot28
  %t30 = load i32, ptr %index
  %t31 = icmp slt i32 %t29, %t30
  br i1 %t31, label %while.body4, label %while.end4
while.body4:
  %t32 = load ptr, ptr %node.slot17
  %t33 = call ptr @load_ptr_at(ptr %t32, i32 1)
  store ptr %t33, ptr %node.slot17
  %t34 = load i32, ptr %i.slot28
  %t35 = add i32 %t34, 1
  store i32 %t35, ptr %i.slot28
  br label %while.cond4
while.end4:
  %t36 = load ptr, ptr %node.slot17
  %t37 = load i32, ptr %value_idx.slot27
  %t38 = call i32 @load_at$s.i32(ptr %t36, i32 %t37)
  %value.slot39 = alloca i32
  store i32 %t38, ptr %value.slot39
  %t40 = load ptr, ptr %node.slot17
  %t41 = load i32, ptr %value_idx.slot27
  %t42 = call i32 @drop_at$s.i32(ptr %t40, i32 %t41)
  %drop0.slot43 = alloca i32
  store i32 %t42, ptr %drop0.slot43
  %t44 = load ptr, ptr %node.slot17
  %t45 = call ptr @load_ptr_at(ptr %t44, i32 0)
  %prev.slot46 = alloca ptr
  store ptr %t45, ptr %prev.slot46
  %t47 = load ptr, ptr %node.slot17
  %t48 = call ptr @load_ptr_at(ptr %t47, i32 1)
  %next.slot49 = alloca ptr
  store ptr %t48, ptr %next.slot49
  %t50 = load ptr, ptr %prev.slot46
  %t51 = load ptr, ptr %next.slot49
  %t52 = call i32 @store_ptr_at(ptr %t50, i32 1, ptr %t51)
  %patch_prev.slot53 = alloca i32
  store i32 %t52, ptr %patch_prev.slot53
  %t54 = load ptr, ptr %next.slot49
  %t55 = load ptr, ptr %prev.slot46
  %t56 = call i32 @store_ptr_at(ptr %t54, i32 0, ptr %t55)
  %patch_next.slot57 = alloca i32
  store i32 %t56, ptr %patch_next.slot57
  %t58 = load ptr, ptr %sentinel.slot4
  %t59 = load i32, ptr %len.slot7
  %t60 = sub i32 %t59, 1
  %t61 = call i32 @store_i32_at(ptr %t58, i32 4, i32 %t60)
  %dec.slot62 = alloca i32
  store i32 %t61, ptr %dec.slot62
  %t63 = load ptr, ptr %node.slot17
  %t64 = call i32 @release_bytes(ptr %t63)
  %free0.slot65 = alloca i32
  store i32 %t64, ptr %free0.slot65
  %t66 = load i32, ptr %value.slot39
  %t67 = load i1, ptr %s.owned
  br i1 %t67, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t68 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t68)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t66
}

define ptr @sequence_remove$s.str$tag.list(%sequence$s.str$tag.list %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %index
  %t9 = icmp slt i32 %t8, 0
  br i1 %t9, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t10 = load i32, ptr %index
  %t11 = load i32, ptr %len.slot7
  %t12 = icmp sge i32 %t10, %t11
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t13 = phi i1 [ true, %or.short1 ], [ %t12, %or.rhs.join1 ]
  br i1 %t13, label %if.then0, label %if.else0
if.then0:
  %t14 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.62, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t15 = load ptr, ptr %sentinel.slot4
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 1)
  %node.slot17 = alloca ptr
  store ptr %t16, ptr %node.slot17
  %t18 = call i32 @size_of$s.str()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.63, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok2:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.64, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
integer.overflow.ok3:
  %t19 = sdiv i32 16, %t18
  %value_idx.slot27 = alloca i32
  store i32 %t19, ptr %value_idx.slot27
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond4
while.cond4:
  %t29 = load i32, ptr %i.slot28
  %t30 = load i32, ptr %index
  %t31 = icmp slt i32 %t29, %t30
  br i1 %t31, label %while.body4, label %while.end4
while.body4:
  %t32 = load ptr, ptr %node.slot17
  %t33 = call ptr @load_ptr_at(ptr %t32, i32 1)
  store ptr %t33, ptr %node.slot17
  %t34 = load i32, ptr %i.slot28
  %t35 = add i32 %t34, 1
  store i32 %t35, ptr %i.slot28
  br label %while.cond4
while.end4:
  %t36 = load ptr, ptr %node.slot17
  %t37 = load i32, ptr %value_idx.slot27
  %t38 = call ptr @load_at$s.str(ptr %t36, i32 %t37)
  %value.slot39 = alloca ptr
  %value.owned39 = alloca i1
  store ptr %t38, ptr %value.slot39
  store i1 true, ptr %value.owned39
  %t40 = load ptr, ptr %node.slot17
  %t41 = load i32, ptr %value_idx.slot27
  %t42 = call i32 @drop_at$s.str(ptr %t40, i32 %t41)
  %drop0.slot43 = alloca i32
  store i32 %t42, ptr %drop0.slot43
  %t44 = load ptr, ptr %node.slot17
  %t45 = call ptr @load_ptr_at(ptr %t44, i32 0)
  %prev.slot46 = alloca ptr
  store ptr %t45, ptr %prev.slot46
  %t47 = load ptr, ptr %node.slot17
  %t48 = call ptr @load_ptr_at(ptr %t47, i32 1)
  %next.slot49 = alloca ptr
  store ptr %t48, ptr %next.slot49
  %t50 = load ptr, ptr %prev.slot46
  %t51 = load ptr, ptr %next.slot49
  %t52 = call i32 @store_ptr_at(ptr %t50, i32 1, ptr %t51)
  %patch_prev.slot53 = alloca i32
  store i32 %t52, ptr %patch_prev.slot53
  %t54 = load ptr, ptr %next.slot49
  %t55 = load ptr, ptr %prev.slot46
  %t56 = call i32 @store_ptr_at(ptr %t54, i32 0, ptr %t55)
  %patch_next.slot57 = alloca i32
  store i32 %t56, ptr %patch_next.slot57
  %t58 = load ptr, ptr %sentinel.slot4
  %t59 = load i32, ptr %len.slot7
  %t60 = sub i32 %t59, 1
  %t61 = call i32 @store_i32_at(ptr %t58, i32 4, i32 %t60)
  %dec.slot62 = alloca i32
  store i32 %t61, ptr %dec.slot62
  %t63 = load ptr, ptr %node.slot17
  %t64 = call i32 @release_bytes(ptr %t63)
  %free0.slot65 = alloca i32
  store i32 %t64, ptr %free0.slot65
  %t66 = load ptr, ptr %value.slot39
  %t67 = load i1, ptr %value.owned39
  %return.result5 = alloca ptr
  br i1 %t67, label %return.move5, label %return.clone5
return.move5:
  store i1 false, ptr %value.owned39
  store ptr %t66, ptr %return.result5
  br label %return.ready5
return.clone5:
  %t68 = call ptr @__noria.rt.clone_str(ptr %t66)
  store ptr %t68, ptr %return.result5
  br label %return.ready5
return.ready5:
  %t69 = load ptr, ptr %return.result5
  %t70 = load i1, ptr %value.owned39
  br i1 %t70, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t71 = load ptr, ptr %value.slot39
  call void @__noria.rt.drop_str(ptr %t71)
  br label %drop.local.end6
drop.local.end6:
  %t72 = load i1, ptr %s.owned
  br i1 %t72, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t73 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t73)
  br label %drop.local.end7
drop.local.end7:
  ret ptr %t69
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.65, i32 0, i32 1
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
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.66, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.67, i32 0, i32 1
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

define void @sequence_set$s.str$tag.list(%sequence$s.str$tag.list %s.param, i32 %index.param, ptr %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %sequence$s.str$tag.list, ptr %s
  %t1 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t1, i32 0, i32 0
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.68, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.str$tag.list, ptr %s
  %t14 = alloca %sequence$s.str$tag.list
  store %sequence$s.str$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.str$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.str()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.69, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.70, i32 0, i32 1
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
  %t39 = call i32 @drop_at$s.str(ptr %t37, i32 %t38)
  %drop0.slot40 = alloca i32
  store i32 %t39, ptr %drop0.slot40
  %t41 = load ptr, ptr %node.slot18
  %t42 = load i32, ptr %value_idx.slot28
  %t43 = load ptr, ptr %value
  %t44 = call i32 @store_at$s.str(ptr %t41, i32 %t42, ptr %t43)
  %set0.slot45 = alloca i32
  store i32 %t44, ptr %set0.slot45
  %t46 = load i1, ptr %value.owned
  br i1 %t46, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t47 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t47)
  br label %drop.local.end5
drop.local.end5:
  %t48 = load i1, ptr %s.owned
  br i1 %t48, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t49 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t49)
  br label %drop.local.end6
drop.local.end6:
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

