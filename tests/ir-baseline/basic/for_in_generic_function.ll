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

@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"a\00" }
@.str.2 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"bb\00" }
@.str.3 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"ccc\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 20)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 3, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 10, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 20, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 30, ptr %t9
  %numbers.slot10 = alloca ptr
  %numbers.owned10 = alloca i1
  store ptr %t0, ptr %numbers.slot10
  store i1 true, ptr %numbers.owned10
  %t11 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t12 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.2, i32 0, i32 1
  %t13 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.3, i32 0, i32 1
  %t14 = call ptr @malloc(i64 32)
  %t15 = icmp ne ptr %t14, null
  br i1 %t15, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t16 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
alloc.ok1:
  store i64 3, ptr %t14
  %t17 = getelementptr inbounds i8, ptr %t14, i64 8
  %t18 = mul i32 0, 8
  %t19 = getelementptr i8, ptr %t17, i32 %t18
  store ptr %t11, ptr %t19
  %t20 = mul i32 1, 8
  %t21 = getelementptr i8, ptr %t17, i32 %t20
  store ptr %t12, ptr %t21
  %t22 = mul i32 2, 8
  %t23 = getelementptr i8, ptr %t17, i32 %t22
  store ptr %t13, ptr %t23
  %words.slot24 = alloca ptr
  %words.owned24 = alloca i1
  store ptr %t14, ptr %words.slot24
  store i1 true, ptr %words.owned24
  %t25 = load ptr, ptr %numbers.slot10
  %t26 = call i32 @nth$s.i32(ptr %t25, i32 2)
  %t27 = load ptr, ptr %words.slot24
  %t28 = call ptr @nth$s.str(ptr %t27, i32 1)
  %t29 = call i64 @strlen(ptr %t28)
  %t30 = trunc i64 %t29 to i32
  call void @__noria.rt.drop_str(ptr %t28)
  %t31 = add i32 %t26, %t30
  %t32 = load i1, ptr %words.owned24
  br i1 %t32, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t33 = load ptr, ptr %words.slot24
  %t34 = load i64, ptr %t33
  %t35 = alloca i64
  store i64 0, ptr %t35
  br label %array.drop.cond3
array.drop.cond3:
  %t36 = load i64, ptr %t35
  %t37 = icmp ult i64 %t36, %t34
  br i1 %t37, label %array.drop.body3, label %array.drop.end3
array.drop.body3:
  %t38 = trunc i64 %t36 to i32
  %t39 = getelementptr inbounds i8, ptr %t33, i64 8
  %t40 = mul i32 %t38, 8
  %t41 = getelementptr i8, ptr %t39, i32 %t40
  %t42 = load ptr, ptr %t41
  call void @__noria.rt.drop_str(ptr %t42)
  %t43 = add i64 %t36, 1
  store i64 %t43, ptr %t35
  br label %array.drop.cond3
array.drop.end3:
  call void @free(ptr %t33)
  br label %drop.local.end2
drop.local.end2:
  %t44 = load i1, ptr %numbers.owned10
  br i1 %t44, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t45 = load ptr, ptr %numbers.slot10
  %t46 = load i64, ptr %t45
  call void @free(ptr %t45)
  br label %drop.local.end4
drop.local.end4:
  ret i32 %t31
}

define i32 @nth$s.i32(ptr %values.param, i32 %index.param) {
entry:
  %values.owned = alloca i1
  %values = alloca ptr
  store ptr %values.param, ptr %values
  store i1 false, ptr %values.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %position.slot0 = alloca i32
  store i32 0, ptr %position.slot0
  %t1 = load ptr, ptr %values
  %t2 = load i64, ptr %t1
  %t3 = zext i32 0 to i64
  %t4 = icmp ult i64 %t3, %t2
  br i1 %t4, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t5 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
bounds.ok1:
  %t6 = getelementptr inbounds i8, ptr %t1, i64 8
  %t7 = mul i32 0, 4
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  %t9 = load i32, ptr %t8
  %current.slot10 = alloca i32
  store i32 %t9, ptr %current.slot10
  br label %for.cond0
for.cond0:
  br label %for.body0
for.body0:
  %t11 = load i32, ptr %position.slot0
  %t12 = load i32, ptr %index
  %t13 = icmp eq i32 %t11, %t12
  br i1 %t13, label %if.then2, label %if.else2
if.then2:
  %t14 = load i32, ptr %current.slot10
  %t15 = load i1, ptr %values.owned
  br i1 %t15, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t16 = load ptr, ptr %values
  %t17 = load i64, ptr %t16
  call void @free(ptr %t16)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t14
if.else2:
  br label %if.end2
if.end2:
  %t18 = load i32, ptr %position.slot0
  %t19 = add i32 %t18, 1
  store i32 %t19, ptr %position.slot0
  br label %for.step0
for.step0:
  %t20 = load ptr, ptr %values
  %t21 = load i32, ptr %position.slot0
  %t22 = load i64, ptr %t20
  %t23 = zext i32 %t21 to i64
  %t24 = icmp ult i64 %t23, %t22
  br i1 %t24, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t25 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t25)
  unreachable
bounds.ok4:
  %t26 = getelementptr inbounds i8, ptr %t20, i64 8
  %t27 = mul i32 %t21, 4
  %t28 = getelementptr i8, ptr %t26, i32 %t27
  %t29 = load i32, ptr %t28
  store i32 %t29, ptr %current.slot10
  br label %for.cond0
for.end0:
  %t30 = load ptr, ptr %values
  %t31 = load i64, ptr %t30
  %t32 = zext i32 0 to i64
  %t33 = icmp ult i64 %t32, %t31
  br i1 %t33, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t34 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t34)
  unreachable
bounds.ok5:
  %t35 = getelementptr inbounds i8, ptr %t30, i64 8
  %t36 = mul i32 0, 4
  %t37 = getelementptr i8, ptr %t35, i32 %t36
  %t38 = load i32, ptr %t37
  %t39 = load i1, ptr %values.owned
  br i1 %t39, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t40 = load ptr, ptr %values
  %t41 = load i64, ptr %t40
  call void @free(ptr %t40)
  br label %drop.local.end6
drop.local.end6:
  ret i32 %t38
}

define ptr @nth$s.str(ptr %values.param, i32 %index.param) {
entry:
  %values.owned = alloca i1
  %values = alloca ptr
  store ptr %values.param, ptr %values
  store i1 false, ptr %values.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %position.slot0 = alloca i32
  store i32 0, ptr %position.slot0
  %t1 = load ptr, ptr %values
  %t2 = load i64, ptr %t1
  %t3 = zext i32 0 to i64
  %t4 = icmp ult i64 %t3, %t2
  br i1 %t4, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t5 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
bounds.ok1:
  %t6 = getelementptr inbounds i8, ptr %t1, i64 8
  %t7 = mul i32 0, 8
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  %t9 = load ptr, ptr %t8
  %t10 = call ptr @__noria.rt.clone_str(ptr %t9)
  %current.slot11 = alloca ptr
  %current.owned11 = alloca i1
  store ptr %t10, ptr %current.slot11
  store i1 true, ptr %current.owned11
  br label %for.cond0
for.cond0:
  br label %for.body0
for.body0:
  %t12 = load i32, ptr %position.slot0
  %t13 = load i32, ptr %index
  %t14 = icmp eq i32 %t12, %t13
  br i1 %t14, label %if.then2, label %if.else2
if.then2:
  %t15 = load ptr, ptr %current.slot11
  %t16 = load i1, ptr %current.owned11
  %return.result3 = alloca ptr
  br i1 %t16, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %current.owned11
  store ptr %t15, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t17 = call ptr @__noria.rt.clone_str(ptr %t15)
  store ptr %t17, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t18 = load ptr, ptr %return.result3
  %t19 = load i1, ptr %current.owned11
  br i1 %t19, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t20 = load ptr, ptr %current.slot11
  call void @__noria.rt.drop_str(ptr %t20)
  br label %drop.local.end4
drop.local.end4:
  %t21 = load i1, ptr %values.owned
  br i1 %t21, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t22 = load ptr, ptr %values
  %t23 = load i64, ptr %t22
  %t24 = alloca i64
  store i64 0, ptr %t24
  br label %array.drop.cond6
array.drop.cond6:
  %t25 = load i64, ptr %t24
  %t26 = icmp ult i64 %t25, %t23
  br i1 %t26, label %array.drop.body6, label %array.drop.end6
array.drop.body6:
  %t27 = trunc i64 %t25 to i32
  %t28 = getelementptr inbounds i8, ptr %t22, i64 8
  %t29 = mul i32 %t27, 8
  %t30 = getelementptr i8, ptr %t28, i32 %t29
  %t31 = load ptr, ptr %t30
  call void @__noria.rt.drop_str(ptr %t31)
  %t32 = add i64 %t25, 1
  store i64 %t32, ptr %t24
  br label %array.drop.cond6
array.drop.end6:
  call void @free(ptr %t22)
  br label %drop.local.end5
drop.local.end5:
  ret ptr %t18
if.else2:
  br label %if.end2
if.end2:
  %t33 = load i32, ptr %position.slot0
  %t34 = add i32 %t33, 1
  store i32 %t34, ptr %position.slot0
  br label %for.step0
for.step0:
  %t35 = load ptr, ptr %values
  %t36 = load i32, ptr %position.slot0
  %t37 = load i64, ptr %t35
  %t38 = zext i32 %t36 to i64
  %t39 = icmp ult i64 %t38, %t37
  br i1 %t39, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t40 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t40)
  unreachable
bounds.ok7:
  %t41 = getelementptr inbounds i8, ptr %t35, i64 8
  %t42 = mul i32 %t36, 8
  %t43 = getelementptr i8, ptr %t41, i32 %t42
  %t44 = load ptr, ptr %t43
  %t45 = call ptr @__noria.rt.clone_str(ptr %t44)
  %t46 = load i1, ptr %current.owned11
  br i1 %t46, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t47 = load ptr, ptr %current.slot11
  call void @__noria.rt.drop_str(ptr %t47)
  br label %drop.local.end8
drop.local.end8:
  store ptr %t45, ptr %current.slot11
  store i1 true, ptr %current.owned11
  br label %for.cond0
for.end0:
  %t48 = load i1, ptr %current.owned11
  br i1 %t48, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t49 = load ptr, ptr %current.slot11
  call void @__noria.rt.drop_str(ptr %t49)
  br label %drop.local.end9
drop.local.end9:
  %t50 = load ptr, ptr %values
  %t51 = load i64, ptr %t50
  %t52 = zext i32 0 to i64
  %t53 = icmp ult i64 %t52, %t51
  br i1 %t53, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t54 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t54)
  unreachable
bounds.ok10:
  %t55 = getelementptr inbounds i8, ptr %t50, i64 8
  %t56 = mul i32 0, 8
  %t57 = getelementptr i8, ptr %t55, i32 %t56
  %t58 = load ptr, ptr %t57
  %t59 = call ptr @__noria.rt.clone_str(ptr %t58)
  %t60 = load i1, ptr %values.owned
  br i1 %t60, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t61 = load ptr, ptr %values
  %t62 = load i64, ptr %t61
  %t63 = alloca i64
  store i64 0, ptr %t63
  br label %array.drop.cond12
array.drop.cond12:
  %t64 = load i64, ptr %t63
  %t65 = icmp ult i64 %t64, %t62
  br i1 %t65, label %array.drop.body12, label %array.drop.end12
array.drop.body12:
  %t66 = trunc i64 %t64 to i32
  %t67 = getelementptr inbounds i8, ptr %t61, i64 8
  %t68 = mul i32 %t66, 8
  %t69 = getelementptr i8, ptr %t67, i32 %t68
  %t70 = load ptr, ptr %t69
  call void @__noria.rt.drop_str(ptr %t70)
  %t71 = add i64 %t64, 1
  store i64 %t71, ptr %t63
  br label %array.drop.cond12
array.drop.end12:
  call void @free(ptr %t61)
  br label %drop.local.end11
drop.local.end11:
  ret ptr %t59
}

