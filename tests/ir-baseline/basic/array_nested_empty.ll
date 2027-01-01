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

%holder = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define ptr @empty_grid() {
entry:
  %t0 = call ptr @malloc(i64 8)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 0, ptr %t0
  %t3 = call ptr @malloc(i64 16)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok1:
  store i64 1, ptr %t3
  %t6 = getelementptr inbounds i8, ptr %t3, i64 8
  %t7 = mul i32 0, 8
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  store ptr %t0, ptr %t8
  ret ptr %t3
}

define i32 @row_count(ptr %grid.param) {
entry:
  %grid.owned = alloca i1
  %grid = alloca ptr
  store ptr %grid.param, ptr %grid
  store i1 false, ptr %grid.owned
  %t0 = load ptr, ptr %grid
  %t1 = load i64, ptr %t0
  %t2 = trunc i64 %t1 to i32
  %t3 = load i1, ptr %grid.owned
  br i1 %t3, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t4 = load ptr, ptr %grid
  %t5 = load i64, ptr %t4
  %t6 = alloca i64
  store i64 0, ptr %t6
  br label %array.drop.cond1
array.drop.cond1:
  %t7 = load i64, ptr %t6
  %t8 = icmp ult i64 %t7, %t5
  br i1 %t8, label %array.drop.body1, label %array.drop.end1
array.drop.body1:
  %t9 = trunc i64 %t7 to i32
  %t10 = getelementptr inbounds i8, ptr %t4, i64 8
  %t11 = mul i32 %t9, 8
  %t12 = getelementptr i8, ptr %t10, i32 %t11
  %t13 = load ptr, ptr %t12
  %t14 = load i64, ptr %t13
  call void @free(ptr %t13)
  %t15 = add i64 %t7, 1
  store i64 %t15, ptr %t6
  br label %array.drop.cond1
array.drop.end1:
  call void @free(ptr %t4)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t2
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 8)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 0, ptr %t0
  %t3 = call ptr @malloc(i64 16)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok1:
  store i64 1, ptr %t3
  %t6 = getelementptr inbounds i8, ptr %t3, i64 8
  %t7 = mul i32 0, 8
  %t8 = getelementptr i8, ptr %t6, i32 %t7
  store ptr %t0, ptr %t8
  %grid.slot9 = alloca ptr
  %grid.owned9 = alloca i1
  store ptr %t3, ptr %grid.slot9
  store i1 true, ptr %grid.owned9
  %t10 = call ptr @malloc(i64 12)
  %t11 = icmp ne ptr %t10, null
  br i1 %t11, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t12 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
alloc.ok2:
  store i64 1, ptr %t10
  %t13 = getelementptr inbounds i8, ptr %t10, i64 8
  %t14 = mul i32 0, 4
  %t15 = getelementptr i8, ptr %t13, i32 %t14
  store i32 1, ptr %t15
  %t16 = call ptr @malloc(i64 8)
  %t17 = icmp ne ptr %t16, null
  br i1 %t17, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t18 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t18)
  unreachable
alloc.ok3:
  store i64 0, ptr %t16
  %t19 = call ptr @malloc(i64 24)
  %t20 = icmp ne ptr %t19, null
  br i1 %t20, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t21 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
alloc.ok4:
  store i64 2, ptr %t19
  %t22 = getelementptr inbounds i8, ptr %t19, i64 8
  %t23 = mul i32 0, 8
  %t24 = getelementptr i8, ptr %t22, i32 %t23
  store ptr %t10, ptr %t24
  %t25 = mul i32 1, 8
  %t26 = getelementptr i8, ptr %t22, i32 %t25
  store ptr %t16, ptr %t26
  %mixed.slot27 = alloca ptr
  %mixed.owned27 = alloca i1
  store ptr %t19, ptr %mixed.slot27
  store i1 true, ptr %mixed.owned27
  %t28 = call ptr @malloc(i64 8)
  %t29 = icmp ne ptr %t28, null
  br i1 %t29, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t30 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t30)
  unreachable
alloc.ok5:
  store i64 0, ptr %t28
  %t31 = call ptr @malloc(i64 12)
  %t32 = icmp ne ptr %t31, null
  br i1 %t32, label %alloc.ok6, label %alloc.fail6
alloc.fail6:
  %t33 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
alloc.ok6:
  store i64 1, ptr %t31
  %t34 = getelementptr inbounds i8, ptr %t31, i64 8
  %t35 = mul i32 0, 4
  %t36 = getelementptr i8, ptr %t34, i32 %t35
  store i32 2, ptr %t36
  %t37 = call ptr @malloc(i64 24)
  %t38 = icmp ne ptr %t37, null
  br i1 %t38, label %alloc.ok7, label %alloc.fail7
alloc.fail7:
  %t39 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t39)
  unreachable
alloc.ok7:
  store i64 2, ptr %t37
  %t40 = getelementptr inbounds i8, ptr %t37, i64 8
  %t41 = mul i32 0, 8
  %t42 = getelementptr i8, ptr %t40, i32 %t41
  store ptr %t28, ptr %t42
  %t43 = mul i32 1, 8
  %t44 = getelementptr i8, ptr %t40, i32 %t43
  store ptr %t31, ptr %t44
  %leading.slot45 = alloca ptr
  %leading.owned45 = alloca i1
  store ptr %t37, ptr %leading.slot45
  store i1 true, ptr %leading.owned45
  %t46 = alloca %holder
  %t47 = call ptr @malloc(i64 8)
  %t48 = icmp ne ptr %t47, null
  br i1 %t48, label %alloc.ok8, label %alloc.fail8
alloc.fail8:
  %t49 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t49)
  unreachable
alloc.ok8:
  store i64 0, ptr %t47
  %t50 = call ptr @malloc(i64 16)
  %t51 = icmp ne ptr %t50, null
  br i1 %t51, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t52 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t52)
  unreachable
alloc.ok9:
  store i64 1, ptr %t50
  %t53 = getelementptr inbounds i8, ptr %t50, i64 8
  %t54 = mul i32 0, 8
  %t55 = getelementptr i8, ptr %t53, i32 %t54
  store ptr %t47, ptr %t55
  %t56 = getelementptr inbounds %holder, ptr %t46, i32 0, i32 0
  store ptr %t50, ptr %t56
  %t57 = load %holder, ptr %t46
  %holder.slot58 = alloca %holder
  %holder.owned58 = alloca i1
  store %holder %t57, ptr %holder.slot58
  store i1 true, ptr %holder.owned58
  %t59 = load ptr, ptr %grid.slot9
  %t60 = load i64, ptr %t59
  %t61 = trunc i64 %t60 to i32
  %t62 = load ptr, ptr %grid.slot9
  %t63 = load i64, ptr %t62
  %t64 = zext i32 0 to i64
  %t65 = icmp ult i64 %t64, %t63
  br i1 %t65, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t66 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t66)
  unreachable
bounds.ok10:
  %t67 = getelementptr inbounds i8, ptr %t62, i64 8
  %t68 = mul i32 0, 8
  %t69 = getelementptr i8, ptr %t67, i32 %t68
  %t70 = load ptr, ptr %t69
  %t71 = load i64, ptr %t70
  %t72 = trunc i64 %t71 to i32
  %t73 = add i32 %t61, %t72
  %t74 = load ptr, ptr %mixed.slot27
  %t75 = load i64, ptr %t74
  %t76 = trunc i64 %t75 to i32
  %t77 = add i32 %t73, %t76
  %t78 = load ptr, ptr %mixed.slot27
  %t79 = load i64, ptr %t78
  %t80 = zext i32 0 to i64
  %t81 = icmp ult i64 %t80, %t79
  br i1 %t81, label %bounds.ok11, label %bounds.fail11
bounds.fail11:
  %t82 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t82)
  unreachable
bounds.ok11:
  %t83 = getelementptr inbounds i8, ptr %t78, i64 8
  %t84 = mul i32 0, 8
  %t85 = getelementptr i8, ptr %t83, i32 %t84
  %t86 = load ptr, ptr %t85
  %t87 = load i64, ptr %t86
  %t88 = trunc i64 %t87 to i32
  %t89 = add i32 %t77, %t88
  %t90 = load ptr, ptr %mixed.slot27
  %t91 = load i64, ptr %t90
  %t92 = zext i32 1 to i64
  %t93 = icmp ult i64 %t92, %t91
  br i1 %t93, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t94 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t94)
  unreachable
bounds.ok12:
  %t95 = getelementptr inbounds i8, ptr %t90, i64 8
  %t96 = mul i32 1, 8
  %t97 = getelementptr i8, ptr %t95, i32 %t96
  %t98 = load ptr, ptr %t97
  %t99 = load i64, ptr %t98
  %t100 = trunc i64 %t99 to i32
  %t101 = add i32 %t89, %t100
  %t102 = load ptr, ptr %leading.slot45
  %t103 = load i64, ptr %t102
  %t104 = trunc i64 %t103 to i32
  %t105 = add i32 %t101, %t104
  %t106 = load ptr, ptr %leading.slot45
  %t107 = load i64, ptr %t106
  %t108 = zext i32 0 to i64
  %t109 = icmp ult i64 %t108, %t107
  br i1 %t109, label %bounds.ok13, label %bounds.fail13
bounds.fail13:
  %t110 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t110)
  unreachable
bounds.ok13:
  %t111 = getelementptr inbounds i8, ptr %t106, i64 8
  %t112 = mul i32 0, 8
  %t113 = getelementptr i8, ptr %t111, i32 %t112
  %t114 = load ptr, ptr %t113
  %t115 = load i64, ptr %t114
  %t116 = trunc i64 %t115 to i32
  %t117 = add i32 %t105, %t116
  %t118 = load ptr, ptr %leading.slot45
  %t119 = load i64, ptr %t118
  %t120 = zext i32 1 to i64
  %t121 = icmp ult i64 %t120, %t119
  br i1 %t121, label %bounds.ok14, label %bounds.fail14
bounds.fail14:
  %t122 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t122)
  unreachable
bounds.ok14:
  %t123 = getelementptr inbounds i8, ptr %t118, i64 8
  %t124 = mul i32 1, 8
  %t125 = getelementptr i8, ptr %t123, i32 %t124
  %t126 = load ptr, ptr %t125
  %t127 = load i64, ptr %t126
  %t128 = trunc i64 %t127 to i32
  %t129 = add i32 %t117, %t128
  %t130 = call ptr @empty_grid()
  %t131 = load i64, ptr %t130
  %t132 = trunc i64 %t131 to i32
  %t133 = load i64, ptr %t130
  %t134 = alloca i64
  store i64 0, ptr %t134
  br label %array.drop.cond15
array.drop.cond15:
  %t135 = load i64, ptr %t134
  %t136 = icmp ult i64 %t135, %t133
  br i1 %t136, label %array.drop.body15, label %array.drop.end15
array.drop.body15:
  %t137 = trunc i64 %t135 to i32
  %t138 = getelementptr inbounds i8, ptr %t130, i64 8
  %t139 = mul i32 %t137, 8
  %t140 = getelementptr i8, ptr %t138, i32 %t139
  %t141 = load ptr, ptr %t140
  %t142 = load i64, ptr %t141
  call void @free(ptr %t141)
  %t143 = add i64 %t135, 1
  store i64 %t143, ptr %t134
  br label %array.drop.cond15
array.drop.end15:
  call void @free(ptr %t130)
  %t144 = add i32 %t129, %t132
  %t145 = call ptr @malloc(i64 8)
  %t146 = icmp ne ptr %t145, null
  br i1 %t146, label %alloc.ok16, label %alloc.fail16
alloc.fail16:
  %t147 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t147)
  unreachable
alloc.ok16:
  store i64 0, ptr %t145
  %t148 = call ptr @malloc(i64 16)
  %t149 = icmp ne ptr %t148, null
  br i1 %t149, label %alloc.ok17, label %alloc.fail17
alloc.fail17:
  %t150 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t150)
  unreachable
alloc.ok17:
  store i64 1, ptr %t148
  %t151 = getelementptr inbounds i8, ptr %t148, i64 8
  %t152 = mul i32 0, 8
  %t153 = getelementptr i8, ptr %t151, i32 %t152
  store ptr %t145, ptr %t153
  %t154 = call i32 @row_count(ptr %t148)
  %t155 = load i64, ptr %t148
  %t156 = alloca i64
  store i64 0, ptr %t156
  br label %array.drop.cond18
array.drop.cond18:
  %t157 = load i64, ptr %t156
  %t158 = icmp ult i64 %t157, %t155
  br i1 %t158, label %array.drop.body18, label %array.drop.end18
array.drop.body18:
  %t159 = trunc i64 %t157 to i32
  %t160 = getelementptr inbounds i8, ptr %t148, i64 8
  %t161 = mul i32 %t159, 8
  %t162 = getelementptr i8, ptr %t160, i32 %t161
  %t163 = load ptr, ptr %t162
  %t164 = load i64, ptr %t163
  call void @free(ptr %t163)
  %t165 = add i64 %t157, 1
  store i64 %t165, ptr %t156
  br label %array.drop.cond18
array.drop.end18:
  call void @free(ptr %t148)
  %t166 = add i32 %t144, %t154
  %t167 = load %holder, ptr %holder.slot58
  %t168 = alloca %holder
  store %holder %t167, ptr %t168
  %t169 = getelementptr inbounds %holder, ptr %t168, i32 0, i32 0
  %t170 = load ptr, ptr %t169
  %t171 = load i64, ptr %t170
  %t172 = trunc i64 %t171 to i32
  %t173 = add i32 %t166, %t172
  %t174 = load %holder, ptr %holder.slot58
  %t175 = alloca %holder
  store %holder %t174, ptr %t175
  %t176 = getelementptr inbounds %holder, ptr %t175, i32 0, i32 0
  %t177 = load ptr, ptr %t176
  %t178 = load i64, ptr %t177
  %t179 = zext i32 0 to i64
  %t180 = icmp ult i64 %t179, %t178
  br i1 %t180, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t181 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t181)
  unreachable
bounds.ok19:
  %t182 = getelementptr inbounds i8, ptr %t177, i64 8
  %t183 = mul i32 0, 8
  %t184 = getelementptr i8, ptr %t182, i32 %t183
  %t185 = load ptr, ptr %t184
  %t186 = load i64, ptr %t185
  %t187 = trunc i64 %t186 to i32
  %t188 = add i32 %t173, %t187
  %t189 = load i1, ptr %holder.owned58
  br i1 %t189, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t190 = load %holder, ptr %holder.slot58
  %t191 = alloca %holder
  store %holder %t190, ptr %t191
  %t192 = getelementptr inbounds %holder, ptr %t191, i32 0, i32 0
  %t193 = load ptr, ptr %t192
  %t194 = load i64, ptr %t193
  %t195 = alloca i64
  store i64 0, ptr %t195
  br label %array.drop.cond21
array.drop.cond21:
  %t196 = load i64, ptr %t195
  %t197 = icmp ult i64 %t196, %t194
  br i1 %t197, label %array.drop.body21, label %array.drop.end21
array.drop.body21:
  %t198 = trunc i64 %t196 to i32
  %t199 = getelementptr inbounds i8, ptr %t193, i64 8
  %t200 = mul i32 %t198, 8
  %t201 = getelementptr i8, ptr %t199, i32 %t200
  %t202 = load ptr, ptr %t201
  %t203 = load i64, ptr %t202
  call void @free(ptr %t202)
  %t204 = add i64 %t196, 1
  store i64 %t204, ptr %t195
  br label %array.drop.cond21
array.drop.end21:
  call void @free(ptr %t193)
  br label %drop.local.end20
drop.local.end20:
  %t205 = load i1, ptr %mixed.owned27
  br i1 %t205, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t206 = load ptr, ptr %mixed.slot27
  %t207 = load i64, ptr %t206
  %t208 = alloca i64
  store i64 0, ptr %t208
  br label %array.drop.cond23
array.drop.cond23:
  %t209 = load i64, ptr %t208
  %t210 = icmp ult i64 %t209, %t207
  br i1 %t210, label %array.drop.body23, label %array.drop.end23
array.drop.body23:
  %t211 = trunc i64 %t209 to i32
  %t212 = getelementptr inbounds i8, ptr %t206, i64 8
  %t213 = mul i32 %t211, 8
  %t214 = getelementptr i8, ptr %t212, i32 %t213
  %t215 = load ptr, ptr %t214
  %t216 = load i64, ptr %t215
  call void @free(ptr %t215)
  %t217 = add i64 %t209, 1
  store i64 %t217, ptr %t208
  br label %array.drop.cond23
array.drop.end23:
  call void @free(ptr %t206)
  br label %drop.local.end22
drop.local.end22:
  %t218 = load i1, ptr %leading.owned45
  br i1 %t218, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t219 = load ptr, ptr %leading.slot45
  %t220 = load i64, ptr %t219
  %t221 = alloca i64
  store i64 0, ptr %t221
  br label %array.drop.cond25
array.drop.cond25:
  %t222 = load i64, ptr %t221
  %t223 = icmp ult i64 %t222, %t220
  br i1 %t223, label %array.drop.body25, label %array.drop.end25
array.drop.body25:
  %t224 = trunc i64 %t222 to i32
  %t225 = getelementptr inbounds i8, ptr %t219, i64 8
  %t226 = mul i32 %t224, 8
  %t227 = getelementptr i8, ptr %t225, i32 %t226
  %t228 = load ptr, ptr %t227
  %t229 = load i64, ptr %t228
  call void @free(ptr %t228)
  %t230 = add i64 %t222, 1
  store i64 %t230, ptr %t221
  br label %array.drop.cond25
array.drop.end25:
  call void @free(ptr %t219)
  br label %drop.local.end24
drop.local.end24:
  %t231 = load i1, ptr %grid.owned9
  br i1 %t231, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t232 = load ptr, ptr %grid.slot9
  %t233 = load i64, ptr %t232
  %t234 = alloca i64
  store i64 0, ptr %t234
  br label %array.drop.cond27
array.drop.cond27:
  %t235 = load i64, ptr %t234
  %t236 = icmp ult i64 %t235, %t233
  br i1 %t236, label %array.drop.body27, label %array.drop.end27
array.drop.body27:
  %t237 = trunc i64 %t235 to i32
  %t238 = getelementptr inbounds i8, ptr %t232, i64 8
  %t239 = mul i32 %t237, 8
  %t240 = getelementptr i8, ptr %t238, i32 %t239
  %t241 = load ptr, ptr %t240
  %t242 = load i64, ptr %t241
  call void @free(ptr %t241)
  %t243 = add i64 %t235, 1
  store i64 %t243, ptr %t234
  br label %array.drop.cond27
array.drop.end27:
  call void @free(ptr %t232)
  br label %drop.local.end26
drop.local.end26:
  ret i32 %t188
}

