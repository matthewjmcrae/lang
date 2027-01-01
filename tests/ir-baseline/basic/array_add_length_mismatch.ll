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
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [39 x i8] } { i32 -1, [39 x i8] c"array addition requires equal lengths\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 16)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 2, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 4
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  store i32 1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 2, ptr %t7
  %left.slot8 = alloca ptr
  %left.owned8 = alloca i1
  store ptr %t0, ptr %left.slot8
  store i1 true, ptr %left.owned8
  %t9 = call ptr @malloc(i64 20)
  %t10 = icmp ne ptr %t9, null
  br i1 %t10, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t11 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
alloc.ok1:
  store i64 3, ptr %t9
  %t12 = getelementptr inbounds i8, ptr %t9, i64 8
  %t13 = mul i32 0, 4
  %t14 = getelementptr i8, ptr %t12, i32 %t13
  store i32 3, ptr %t14
  %t15 = mul i32 1, 4
  %t16 = getelementptr i8, ptr %t12, i32 %t15
  store i32 4, ptr %t16
  %t17 = mul i32 2, 4
  %t18 = getelementptr i8, ptr %t12, i32 %t17
  store i32 5, ptr %t18
  %right.slot19 = alloca ptr
  %right.owned19 = alloca i1
  store ptr %t9, ptr %right.slot19
  store i1 true, ptr %right.owned19
  %t20 = load ptr, ptr %left.slot8
  %t21 = load ptr, ptr %right.slot19
  %t22 = load i64, ptr %t20
  %t23 = load i64, ptr %t21
  %t24 = icmp eq i64 %t22, %t23
  br i1 %t24, label %array.add.length.ok2, label %array.add.length.fail2
array.add.length.fail2:
  %t25 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t25)
  unreachable
array.add.length.ok2:
  %t26 = mul i64 %t22, 4
  %t27 = add i64 %t26, 8
  %t28 = call ptr @malloc(i64 %t27)
  %t29 = icmp ne ptr %t28, null
  br i1 %t29, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t30 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
alloc.ok3:
  store i64 %t22, ptr %t28
  %t31 = getelementptr inbounds i8, ptr %t20, i64 8
  %t32 = getelementptr inbounds i8, ptr %t21, i64 8
  %t33 = getelementptr inbounds i8, ptr %t28, i64 8
  %t34 = alloca i64
  store i64 0, ptr %t34
  br label %array.add.cond4
array.add.cond4:
  %t35 = load i64, ptr %t34
  %t36 = icmp ult i64 %t35, %t22
  br i1 %t36, label %array.add.body4, label %array.add.end4
array.add.body4:
  %t37 = trunc i64 %t35 to i32
  %t38 = mul i32 %t37, 4
  %t39 = getelementptr i8, ptr %t31, i32 %t38
  %t40 = mul i32 %t37, 4
  %t41 = getelementptr i8, ptr %t32, i32 %t40
  %t42 = load i32, ptr %t39
  %t43 = load i32, ptr %t41
  %t44 = add i32 %t42, %t43
  %t45 = mul i32 %t37, 4
  %t46 = getelementptr i8, ptr %t33, i32 %t45
  store i32 %t44, ptr %t46
  %t47 = add i64 %t35, 1
  store i64 %t47, ptr %t34
  br label %array.add.cond4
array.add.end4:
  %sum.slot48 = alloca ptr
  %sum.owned48 = alloca i1
  store ptr %t28, ptr %sum.slot48
  store i1 true, ptr %sum.owned48
  %t49 = load ptr, ptr %sum.slot48
  %t50 = load i64, ptr %t49
  %t51 = zext i32 0 to i64
  %t52 = icmp ult i64 %t51, %t50
  br i1 %t52, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t53 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t53)
  unreachable
bounds.ok5:
  %t54 = getelementptr inbounds i8, ptr %t49, i64 8
  %t55 = mul i32 0, 4
  %t56 = getelementptr i8, ptr %t54, i32 %t55
  %t57 = load i32, ptr %t56
  %t58 = load i1, ptr %sum.owned48
  br i1 %t58, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t59 = load ptr, ptr %sum.slot48
  %t60 = load i64, ptr %t59
  call void @free(ptr %t59)
  br label %drop.local.end6
drop.local.end6:
  %t61 = load i1, ptr %right.owned19
  br i1 %t61, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t62 = load ptr, ptr %right.slot19
  %t63 = load i64, ptr %t62
  call void @free(ptr %t62)
  br label %drop.local.end7
drop.local.end7:
  %t64 = load i1, ptr %left.owned8
  br i1 %t64, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t65 = load ptr, ptr %left.slot8
  %t66 = load i64, ptr %t65
  call void @free(ptr %t65)
  br label %drop.local.end8
drop.local.end8:
  ret i32 %t57
}

