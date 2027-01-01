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

%bag = type { ptr, ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"probe\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @sum_nums(%bag %b.param) {
entry:
  %b.owned = alloca i1
  %b = alloca %bag
  %t0 = alloca %bag
  store %bag %b.param, ptr %t0
  %t1 = getelementptr inbounds %bag, ptr %t0, i32 0, i32 0
  %t2 = load ptr, ptr %t1
  %t3 = call ptr @__noria.rt.clone_str(ptr %t2)
  store ptr %t3, ptr %t1
  %t4 = getelementptr inbounds %bag, ptr %t0, i32 0, i32 1
  %t5 = load ptr, ptr %t4
  %t6 = load i64, ptr %t5
  %t7 = mul i64 %t6, 4
  %t8 = add i64 %t7, 8
  %t9 = call ptr @malloc(i64 %t8)
  %t10 = icmp ne ptr %t9, null
  br i1 %t10, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t11 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
alloc.ok0:
  store i64 %t6, ptr %t9
  %t12 = getelementptr inbounds i8, ptr %t5, i64 8
  %t13 = getelementptr inbounds i8, ptr %t9, i64 8
  %t14 = alloca i64
  store i64 0, ptr %t14
  br label %array.clone.cond1
array.clone.cond1:
  %t15 = load i64, ptr %t14
  %t16 = icmp ult i64 %t15, %t6
  br i1 %t16, label %array.clone.body1, label %array.clone.end1
array.clone.body1:
  %t17 = trunc i64 %t15 to i32
  %t18 = mul i32 %t17, 4
  %t19 = getelementptr i8, ptr %t12, i32 %t18
  %t20 = load i32, ptr %t19
  %t21 = mul i32 %t17, 4
  %t22 = getelementptr i8, ptr %t13, i32 %t21
  store i32 %t20, ptr %t22
  %t23 = add i64 %t15, 1
  store i64 %t23, ptr %t14
  br label %array.clone.cond1
array.clone.end1:
  store ptr %t9, ptr %t4
  %t24 = load %bag, ptr %t0
  store %bag %t24, ptr %b
  store i1 true, ptr %b.owned
  %total.slot25 = alloca i32
  store i32 0, ptr %total.slot25
  %index.slot26 = alloca i32
  store i32 0, ptr %index.slot26
  br label %while.cond2
while.cond2:
  %t27 = load i32, ptr %index.slot26
  %t28 = load %bag, ptr %b
  %t29 = alloca %bag
  store %bag %t28, ptr %t29
  %t30 = getelementptr inbounds %bag, ptr %t29, i32 0, i32 1
  %t31 = load ptr, ptr %t30
  %t32 = load i64, ptr %t31
  %t33 = trunc i64 %t32 to i32
  %t34 = icmp slt i32 %t27, %t33
  br i1 %t34, label %while.body2, label %while.end2
while.body2:
  %t35 = load i32, ptr %total.slot25
  %t36 = load %bag, ptr %b
  %t37 = alloca %bag
  store %bag %t36, ptr %t37
  %t38 = getelementptr inbounds %bag, ptr %t37, i32 0, i32 1
  %t39 = load ptr, ptr %t38
  %t40 = load i32, ptr %index.slot26
  %t41 = load i64, ptr %t39
  %t42 = zext i32 %t40 to i64
  %t43 = icmp ult i64 %t42, %t41
  br i1 %t43, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t44 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t44)
  unreachable
bounds.ok3:
  %t45 = getelementptr inbounds i8, ptr %t39, i64 8
  %t46 = mul i32 %t40, 4
  %t47 = getelementptr i8, ptr %t45, i32 %t46
  %t48 = load i32, ptr %t47
  %t49 = add i32 %t35, %t48
  store i32 %t49, ptr %total.slot25
  %t50 = load i32, ptr %index.slot26
  %t51 = add i32 %t50, 1
  store i32 %t51, ptr %index.slot26
  br label %while.cond2
while.end2:
  %t52 = load i32, ptr %total.slot25
  %t53 = load i1, ptr %b.owned
  br i1 %t53, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t54 = load %bag, ptr %b
  %t55 = alloca %bag
  store %bag %t54, ptr %t55
  %t56 = getelementptr inbounds %bag, ptr %t55, i32 0, i32 0
  %t57 = load ptr, ptr %t56
  call void @__noria.rt.drop_str(ptr %t57)
  %t58 = getelementptr inbounds %bag, ptr %t55, i32 0, i32 1
  %t59 = load ptr, ptr %t58
  %t60 = load i64, ptr %t59
  call void @free(ptr %t59)
  br label %drop.local.end4
drop.local.end4:
  ret i32 %t52
}

define i32 @main() {
entry:
  %t0 = alloca %bag
  %t1 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.2, i32 0, i32 1
  %t2 = getelementptr inbounds %bag, ptr %t0, i32 0, i32 0
  store ptr %t1, ptr %t2
  %t3 = call ptr @malloc(i64 16)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  store i64 2, ptr %t3
  %t6 = getelementptr inbounds i8, ptr %t3, i64 8
  %t7 = mul i32 0, 4
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  store i32 10, ptr %t8
  %t9 = mul i32 1, 4
  %t10 = getelementptr i8, ptr %t6, i32 %t9
  store i32 13, ptr %t10
  %t11 = getelementptr inbounds %bag, ptr %t0, i32 0, i32 1
  store ptr %t3, ptr %t11
  %t12 = load %bag, ptr %t0
  %bag.slot13 = alloca %bag
  %bag.owned13 = alloca i1
  store %bag %t12, ptr %bag.slot13
  store i1 true, ptr %bag.owned13
  %t14 = load %bag, ptr %bag.slot13
  %t15 = call i32 @sum_nums(%bag %t14)
  %t16 = load i1, ptr %bag.owned13
  br i1 %t16, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t17 = load %bag, ptr %bag.slot13
  %t18 = alloca %bag
  store %bag %t17, ptr %t18
  %t19 = getelementptr inbounds %bag, ptr %t18, i32 0, i32 0
  %t20 = load ptr, ptr %t19
  call void @__noria.rt.drop_str(ptr %t20)
  %t21 = getelementptr inbounds %bag, ptr %t18, i32 0, i32 1
  %t22 = load ptr, ptr %t21
  %t23 = load i64, ptr %t22
  call void @free(ptr %t22)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t15
}

