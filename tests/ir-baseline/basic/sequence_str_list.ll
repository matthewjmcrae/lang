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

%sequence$s.str$tag.list = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"alpha\00" }
@.str.2 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"beta\00" }
@.str.3 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"alpha\00" }
@.str.4 = private unnamed_addr constant { i32, [5 x i8] } { i32 -1, [5 x i8] c"beta\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.0, i32 0, i32 1
  %t1 = call %sequence$s.str$tag.list @sequence_new$s.str$tag.list(ptr %t0)
  %s.slot2 = alloca %sequence$s.str$tag.list
  %s.owned2 = alloca i1
  store %sequence$s.str$tag.list %t1, ptr %s.slot2
  store i1 true, ptr %s.owned2
  %t3 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t4 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t3, ptr %t4)
  %t5 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t6 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @sequence_push$s.str$tag.list(%sequence$s.str$tag.list %t5, ptr %t6)
  %t7 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t8 = call i32 @sequence_len$s.str$tag.list(%sequence$s.str$tag.list %t7)
  %t9 = icmp ne i32 %t8, 2
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = load i1, ptr %s.owned2
  br i1 %t10, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t11 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t11)
  br label %drop.local.end1
drop.local.end1:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t12 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t13 = call ptr @sequence_get$s.str$tag.list(%sequence$s.str$tag.list %t12, i32 0)
  %t14 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.3, i32 0, i32 1
  %t16 = call i32 @strcmp(ptr %t13, ptr %t14)
  %t15 = icmp ne i32 %t16, 0
  call void @__noria.rt.drop_str(ptr %t13)
  br i1 %t15, label %if.then2, label %if.else2
if.then2:
  %t17 = load i1, ptr %s.owned2
  br i1 %t17, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t18 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t18)
  br label %drop.local.end3
drop.local.end3:
  ret i32 2
if.else2:
  br label %if.end2
if.end2:
  %t19 = load %sequence$s.str$tag.list, ptr %s.slot2
  %t20 = call ptr @sequence_get$s.str$tag.list(%sequence$s.str$tag.list %t19, i32 1)
  %t21 = getelementptr inbounds { i32, [5 x i8] }, ptr @.str.4, i32 0, i32 1
  %t23 = call i32 @strcmp(ptr %t20, ptr %t21)
  %t22 = icmp ne i32 %t23, 0
  call void @__noria.rt.drop_str(ptr %t20)
  br i1 %t22, label %if.then4, label %if.else4
if.then4:
  %t24 = load i1, ptr %s.owned2
  br i1 %t24, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t25 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t25)
  br label %drop.local.end5
drop.local.end5:
  ret i32 3
if.else4:
  br label %if.end4
if.end4:
  %t26 = load i1, ptr %s.owned2
  br i1 %t26, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t27 = load %sequence$s.str$tag.list, ptr %s.slot2
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t27)
  br label %drop.local.end6
drop.local.end6:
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
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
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

define ptr @sequence_get$s.str$tag.list(%sequence$s.str$tag.list %s.param, i32 %index.param) {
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.11, i32 0, i32 1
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
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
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
  %t39 = call ptr @load_at$s.str(ptr %t37, i32 %t38)
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t41 = load %sequence$s.str$tag.list, ptr %s
  call void @__noria_sequence_drop$s.str$tag.list(%sequence$s.str$tag.list %t41)
  br label %drop.local.end5
drop.local.end5:
  ret ptr %t39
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
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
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

define i32 @size_of$s.str() {
entry:
  %t0 = add i32 0, 8
  ret i32 %t0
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

