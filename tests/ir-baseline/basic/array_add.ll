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
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [39 x i8] } { i32 -1, [39 x i8] c"array addition requires equal lengths\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [39 x i8] } { i32 -1, [39 x i8] c"array addition requires equal lengths\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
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
  store i32 1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 2, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 3, ptr %t9
  %left.slot10 = alloca ptr
  %left.owned10 = alloca i1
  store ptr %t0, ptr %left.slot10
  store i1 true, ptr %left.owned10
  %t11 = call ptr @malloc(i64 20)
  %t12 = icmp ne ptr %t11, null
  br i1 %t12, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t13 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  unreachable
alloc.ok1:
  store i64 3, ptr %t11
  %t14 = getelementptr inbounds i8, ptr %t11, i64 8
  %t15 = mul i32 0, 4
  %t16 = getelementptr i8, ptr %t14, i32 %t15
  store i32 4, ptr %t16
  %t17 = mul i32 1, 4
  %t18 = getelementptr i8, ptr %t14, i32 %t17
  store i32 5, ptr %t18
  %t19 = mul i32 2, 4
  %t20 = getelementptr i8, ptr %t14, i32 %t19
  store i32 6, ptr %t20
  %right.slot21 = alloca ptr
  %right.owned21 = alloca i1
  store ptr %t11, ptr %right.slot21
  store i1 true, ptr %right.owned21
  %t22 = load ptr, ptr %left.slot10
  %t23 = load ptr, ptr %right.slot21
  %t24 = load i64, ptr %t22
  %t25 = load i64, ptr %t23
  %t26 = icmp eq i64 %t24, %t25
  br i1 %t26, label %array.add.length.ok2, label %array.add.length.fail2
array.add.length.fail2:
  %t27 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
array.add.length.ok2:
  %t28 = mul i64 %t24, 4
  %t29 = add i64 %t28, 8
  %t30 = call ptr @malloc(i64 %t29)
  %t31 = icmp ne ptr %t30, null
  br i1 %t31, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t32 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t32)
  unreachable
alloc.ok3:
  store i64 %t24, ptr %t30
  %t33 = getelementptr inbounds i8, ptr %t22, i64 8
  %t34 = getelementptr inbounds i8, ptr %t23, i64 8
  %t35 = getelementptr inbounds i8, ptr %t30, i64 8
  %t36 = alloca i64
  store i64 0, ptr %t36
  br label %array.add.cond4
array.add.cond4:
  %t37 = load i64, ptr %t36
  %t38 = icmp ult i64 %t37, %t24
  br i1 %t38, label %array.add.body4, label %array.add.end4
array.add.body4:
  %t39 = trunc i64 %t37 to i32
  %t40 = mul i32 %t39, 4
  %t41 = getelementptr i8, ptr %t33, i32 %t40
  %t42 = mul i32 %t39, 4
  %t43 = getelementptr i8, ptr %t34, i32 %t42
  %t44 = load i32, ptr %t41
  %t45 = load i32, ptr %t43
  %t46 = add i32 %t44, %t45
  %t47 = mul i32 %t39, 4
  %t48 = getelementptr i8, ptr %t35, i32 %t47
  store i32 %t46, ptr %t48
  %t49 = add i64 %t37, 1
  store i64 %t49, ptr %t36
  br label %array.add.cond4
array.add.end4:
  %sum.slot50 = alloca ptr
  %sum.owned50 = alloca i1
  store ptr %t30, ptr %sum.slot50
  store i1 true, ptr %sum.owned50
  %t51 = load ptr, ptr %sum.slot50
  %t52 = load i64, ptr %t51
  %t53 = trunc i64 %t52 to i32
  %t54 = icmp ne i32 %t53, 3
  br i1 %t54, label %if.then5, label %if.else5
if.then5:
  %t55 = load i1, ptr %sum.owned50
  br i1 %t55, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t56 = load ptr, ptr %sum.slot50
  %t57 = load i64, ptr %t56
  call void @free(ptr %t56)
  br label %drop.local.end6
drop.local.end6:
  %t58 = load i1, ptr %right.owned21
  br i1 %t58, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t59 = load ptr, ptr %right.slot21
  %t60 = load i64, ptr %t59
  call void @free(ptr %t59)
  br label %drop.local.end7
drop.local.end7:
  %t61 = load i1, ptr %left.owned10
  br i1 %t61, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t62 = load ptr, ptr %left.slot10
  %t63 = load i64, ptr %t62
  call void @free(ptr %t62)
  br label %drop.local.end8
drop.local.end8:
  ret i32 1
if.else5:
  br label %if.end5
if.end5:
  %t64 = load ptr, ptr %sum.slot50
  %t65 = load i64, ptr %t64
  %t66 = zext i32 0 to i64
  %t67 = icmp ult i64 %t66, %t65
  br i1 %t67, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t68 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t68)
  unreachable
bounds.ok10:
  %t69 = getelementptr inbounds i8, ptr %t64, i64 8
  %t70 = mul i32 0, 4
  %t71 = getelementptr i8, ptr %t69, i32 %t70
  %t72 = load i32, ptr %t71
  %t73 = icmp ne i32 %t72, 5
  br i1 %t73, label %or.short11, label %or.rhs11
or.short11:
  br label %or.end11
or.rhs11:
  %t74 = load ptr, ptr %sum.slot50
  %t75 = load i64, ptr %t74
  %t76 = zext i32 1 to i64
  %t77 = icmp ult i64 %t76, %t75
  br i1 %t77, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t78 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t78)
  unreachable
bounds.ok12:
  %t79 = getelementptr inbounds i8, ptr %t74, i64 8
  %t80 = mul i32 1, 4
  %t81 = getelementptr i8, ptr %t79, i32 %t80
  %t82 = load i32, ptr %t81
  %t83 = icmp ne i32 %t82, 7
  br label %or.rhs.join11
or.rhs.join11:
  br label %or.end11
or.end11:
  %t84 = phi i1 [ true, %or.short11 ], [ %t83, %or.rhs.join11 ]
  br i1 %t84, label %or.short13, label %or.rhs13
or.short13:
  br label %or.end13
or.rhs13:
  %t85 = load ptr, ptr %sum.slot50
  %t86 = load i64, ptr %t85
  %t87 = zext i32 2 to i64
  %t88 = icmp ult i64 %t87, %t86
  br i1 %t88, label %bounds.ok14, label %bounds.fail14
bounds.fail14:
  %t89 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t89)
  unreachable
bounds.ok14:
  %t90 = getelementptr inbounds i8, ptr %t85, i64 8
  %t91 = mul i32 2, 4
  %t92 = getelementptr i8, ptr %t90, i32 %t91
  %t93 = load i32, ptr %t92
  %t94 = icmp ne i32 %t93, 9
  br label %or.rhs.join13
or.rhs.join13:
  br label %or.end13
or.end13:
  %t95 = phi i1 [ true, %or.short13 ], [ %t94, %or.rhs.join13 ]
  br i1 %t95, label %if.then9, label %if.else9
if.then9:
  %t96 = load i1, ptr %sum.owned50
  br i1 %t96, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t97 = load ptr, ptr %sum.slot50
  %t98 = load i64, ptr %t97
  call void @free(ptr %t97)
  br label %drop.local.end15
drop.local.end15:
  %t99 = load i1, ptr %right.owned21
  br i1 %t99, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t100 = load ptr, ptr %right.slot21
  %t101 = load i64, ptr %t100
  call void @free(ptr %t100)
  br label %drop.local.end16
drop.local.end16:
  %t102 = load i1, ptr %left.owned10
  br i1 %t102, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t103 = load ptr, ptr %left.slot10
  %t104 = load i64, ptr %t103
  call void @free(ptr %t103)
  br label %drop.local.end17
drop.local.end17:
  ret i32 2
if.else9:
  br label %if.end9
if.end9:
  %t105 = call ptr @malloc(i64 16)
  %t106 = icmp ne ptr %t105, null
  br i1 %t106, label %alloc.ok18, label %alloc.fail18
alloc.fail18:
  %t107 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t107)
  unreachable
alloc.ok18:
  store i64 2, ptr %t105
  %t108 = getelementptr inbounds i8, ptr %t105, i64 8
  %t109 = mul i32 0, 4
  %t110 = getelementptr i8, ptr %t108, i32 %t109
  store i32 1, ptr %t110
  %t111 = mul i32 1, 4
  %t112 = getelementptr i8, ptr %t108, i32 %t111
  store i32 2, ptr %t112
  %t113 = call ptr @malloc(i64 16)
  %t114 = icmp ne ptr %t113, null
  br i1 %t114, label %alloc.ok19, label %alloc.fail19
alloc.fail19:
  %t115 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t115)
  unreachable
alloc.ok19:
  store i64 2, ptr %t113
  %t116 = getelementptr inbounds i8, ptr %t113, i64 8
  %t117 = mul i32 0, 4
  %t118 = getelementptr i8, ptr %t116, i32 %t117
  store i32 3, ptr %t118
  %t119 = mul i32 1, 4
  %t120 = getelementptr i8, ptr %t116, i32 %t119
  store i32 4, ptr %t120
  %t121 = call ptr @malloc(i64 24)
  %t122 = icmp ne ptr %t121, null
  br i1 %t122, label %alloc.ok20, label %alloc.fail20
alloc.fail20:
  %t123 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t123)
  unreachable
alloc.ok20:
  store i64 2, ptr %t121
  %t124 = getelementptr inbounds i8, ptr %t121, i64 8
  %t125 = mul i32 0, 8
  %t126 = getelementptr i8, ptr %t124, i32 %t125
  store ptr %t105, ptr %t126
  %t127 = mul i32 1, 8
  %t128 = getelementptr i8, ptr %t124, i32 %t127
  store ptr %t113, ptr %t128
  %t129 = call ptr @malloc(i64 16)
  %t130 = icmp ne ptr %t129, null
  br i1 %t130, label %alloc.ok21, label %alloc.fail21
alloc.fail21:
  %t131 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t131)
  unreachable
alloc.ok21:
  store i64 2, ptr %t129
  %t132 = getelementptr inbounds i8, ptr %t129, i64 8
  %t133 = mul i32 0, 4
  %t134 = getelementptr i8, ptr %t132, i32 %t133
  store i32 10, ptr %t134
  %t135 = mul i32 1, 4
  %t136 = getelementptr i8, ptr %t132, i32 %t135
  store i32 20, ptr %t136
  %t137 = call ptr @malloc(i64 16)
  %t138 = icmp ne ptr %t137, null
  br i1 %t138, label %alloc.ok22, label %alloc.fail22
alloc.fail22:
  %t139 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t139)
  unreachable
alloc.ok22:
  store i64 2, ptr %t137
  %t140 = getelementptr inbounds i8, ptr %t137, i64 8
  %t141 = mul i32 0, 4
  %t142 = getelementptr i8, ptr %t140, i32 %t141
  store i32 30, ptr %t142
  %t143 = mul i32 1, 4
  %t144 = getelementptr i8, ptr %t140, i32 %t143
  store i32 40, ptr %t144
  %t145 = call ptr @malloc(i64 24)
  %t146 = icmp ne ptr %t145, null
  br i1 %t146, label %alloc.ok23, label %alloc.fail23
alloc.fail23:
  %t147 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t147)
  unreachable
alloc.ok23:
  store i64 2, ptr %t145
  %t148 = getelementptr inbounds i8, ptr %t145, i64 8
  %t149 = mul i32 0, 8
  %t150 = getelementptr i8, ptr %t148, i32 %t149
  store ptr %t129, ptr %t150
  %t151 = mul i32 1, 8
  %t152 = getelementptr i8, ptr %t148, i32 %t151
  store ptr %t137, ptr %t152
  %t153 = load i64, ptr %t121
  %t154 = load i64, ptr %t145
  %t155 = icmp eq i64 %t153, %t154
  br i1 %t155, label %array.add.length.ok24, label %array.add.length.fail24
array.add.length.fail24:
  %t156 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t156)
  unreachable
array.add.length.ok24:
  %t157 = mul i64 %t153, 8
  %t158 = add i64 %t157, 8
  %t159 = call ptr @malloc(i64 %t158)
  %t160 = icmp ne ptr %t159, null
  br i1 %t160, label %alloc.ok25, label %alloc.fail25
alloc.fail25:
  %t161 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t161)
  unreachable
alloc.ok25:
  store i64 %t153, ptr %t159
  %t162 = getelementptr inbounds i8, ptr %t121, i64 8
  %t163 = getelementptr inbounds i8, ptr %t145, i64 8
  %t164 = getelementptr inbounds i8, ptr %t159, i64 8
  %t165 = alloca i64
  store i64 0, ptr %t165
  br label %array.add.cond26
array.add.cond26:
  %t166 = load i64, ptr %t165
  %t167 = icmp ult i64 %t166, %t153
  br i1 %t167, label %array.add.body26, label %array.add.end26
array.add.body26:
  %t168 = trunc i64 %t166 to i32
  %t169 = mul i32 %t168, 8
  %t170 = getelementptr i8, ptr %t162, i32 %t169
  %t171 = mul i32 %t168, 8
  %t172 = getelementptr i8, ptr %t163, i32 %t171
  %t173 = load ptr, ptr %t170
  %t174 = load ptr, ptr %t172
  %t175 = load i64, ptr %t173
  %t176 = load i64, ptr %t174
  %t177 = icmp eq i64 %t175, %t176
  br i1 %t177, label %array.add.length.ok27, label %array.add.length.fail27
array.add.length.fail27:
  %t178 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t178)
  unreachable
array.add.length.ok27:
  %t179 = mul i64 %t175, 4
  %t180 = add i64 %t179, 8
  %t181 = call ptr @malloc(i64 %t180)
  %t182 = icmp ne ptr %t181, null
  br i1 %t182, label %alloc.ok28, label %alloc.fail28
alloc.fail28:
  %t183 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t183)
  unreachable
alloc.ok28:
  store i64 %t175, ptr %t181
  %t184 = getelementptr inbounds i8, ptr %t173, i64 8
  %t185 = getelementptr inbounds i8, ptr %t174, i64 8
  %t186 = getelementptr inbounds i8, ptr %t181, i64 8
  %t187 = alloca i64
  store i64 0, ptr %t187
  br label %array.add.cond29
array.add.cond29:
  %t188 = load i64, ptr %t187
  %t189 = icmp ult i64 %t188, %t175
  br i1 %t189, label %array.add.body29, label %array.add.end29
array.add.body29:
  %t190 = trunc i64 %t188 to i32
  %t191 = mul i32 %t190, 4
  %t192 = getelementptr i8, ptr %t184, i32 %t191
  %t193 = mul i32 %t190, 4
  %t194 = getelementptr i8, ptr %t185, i32 %t193
  %t195 = load i32, ptr %t192
  %t196 = load i32, ptr %t194
  %t197 = add i32 %t195, %t196
  %t198 = mul i32 %t190, 4
  %t199 = getelementptr i8, ptr %t186, i32 %t198
  store i32 %t197, ptr %t199
  %t200 = add i64 %t188, 1
  store i64 %t200, ptr %t187
  br label %array.add.cond29
array.add.end29:
  %t201 = mul i32 %t168, 8
  %t202 = getelementptr i8, ptr %t164, i32 %t201
  store ptr %t181, ptr %t202
  %t203 = add i64 %t166, 1
  store i64 %t203, ptr %t165
  br label %array.add.cond26
array.add.end26:
  %t204 = load i64, ptr %t121
  %t205 = alloca i64
  store i64 0, ptr %t205
  br label %array.drop.cond30
array.drop.cond30:
  %t206 = load i64, ptr %t205
  %t207 = icmp ult i64 %t206, %t204
  br i1 %t207, label %array.drop.body30, label %array.drop.end30
array.drop.body30:
  %t208 = trunc i64 %t206 to i32
  %t209 = getelementptr inbounds i8, ptr %t121, i64 8
  %t210 = mul i32 %t208, 8
  %t211 = getelementptr i8, ptr %t209, i32 %t210
  %t212 = load ptr, ptr %t211
  %t213 = load i64, ptr %t212
  call void @free(ptr %t212)
  %t214 = add i64 %t206, 1
  store i64 %t214, ptr %t205
  br label %array.drop.cond30
array.drop.end30:
  call void @free(ptr %t121)
  %t215 = load i64, ptr %t145
  %t216 = alloca i64
  store i64 0, ptr %t216
  br label %array.drop.cond31
array.drop.cond31:
  %t217 = load i64, ptr %t216
  %t218 = icmp ult i64 %t217, %t215
  br i1 %t218, label %array.drop.body31, label %array.drop.end31
array.drop.body31:
  %t219 = trunc i64 %t217 to i32
  %t220 = getelementptr inbounds i8, ptr %t145, i64 8
  %t221 = mul i32 %t219, 8
  %t222 = getelementptr i8, ptr %t220, i32 %t221
  %t223 = load ptr, ptr %t222
  %t224 = load i64, ptr %t223
  call void @free(ptr %t223)
  %t225 = add i64 %t217, 1
  store i64 %t225, ptr %t216
  br label %array.drop.cond31
array.drop.end31:
  call void @free(ptr %t145)
  %nested.slot226 = alloca ptr
  %nested.owned226 = alloca i1
  store ptr %t159, ptr %nested.slot226
  store i1 true, ptr %nested.owned226
  %t227 = load ptr, ptr %nested.slot226
  %t228 = load i64, ptr %t227
  %t229 = zext i32 0 to i64
  %t230 = icmp ult i64 %t229, %t228
  br i1 %t230, label %bounds.ok33, label %bounds.fail33
bounds.fail33:
  %t231 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t231)
  unreachable
bounds.ok33:
  %t232 = getelementptr inbounds i8, ptr %t227, i64 8
  %t233 = mul i32 0, 8
  %t234 = getelementptr i8, ptr %t232, i32 %t233
  %t235 = load ptr, ptr %t234
  %t236 = load i64, ptr %t235
  %t237 = zext i32 0 to i64
  %t238 = icmp ult i64 %t237, %t236
  br i1 %t238, label %bounds.ok34, label %bounds.fail34
bounds.fail34:
  %t239 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t239)
  unreachable
bounds.ok34:
  %t240 = getelementptr inbounds i8, ptr %t235, i64 8
  %t241 = mul i32 0, 4
  %t242 = getelementptr i8, ptr %t240, i32 %t241
  %t243 = load i32, ptr %t242
  %t244 = icmp ne i32 %t243, 11
  br i1 %t244, label %or.short35, label %or.rhs35
or.short35:
  br label %or.end35
or.rhs35:
  %t245 = load ptr, ptr %nested.slot226
  %t246 = load i64, ptr %t245
  %t247 = zext i32 0 to i64
  %t248 = icmp ult i64 %t247, %t246
  br i1 %t248, label %bounds.ok36, label %bounds.fail36
bounds.fail36:
  %t249 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t249)
  unreachable
bounds.ok36:
  %t250 = getelementptr inbounds i8, ptr %t245, i64 8
  %t251 = mul i32 0, 8
  %t252 = getelementptr i8, ptr %t250, i32 %t251
  %t253 = load ptr, ptr %t252
  %t254 = load i64, ptr %t253
  %t255 = zext i32 1 to i64
  %t256 = icmp ult i64 %t255, %t254
  br i1 %t256, label %bounds.ok37, label %bounds.fail37
bounds.fail37:
  %t257 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t257)
  unreachable
bounds.ok37:
  %t258 = getelementptr inbounds i8, ptr %t253, i64 8
  %t259 = mul i32 1, 4
  %t260 = getelementptr i8, ptr %t258, i32 %t259
  %t261 = load i32, ptr %t260
  %t262 = icmp ne i32 %t261, 22
  br label %or.rhs.join35
or.rhs.join35:
  br label %or.end35
or.end35:
  %t263 = phi i1 [ true, %or.short35 ], [ %t262, %or.rhs.join35 ]
  br i1 %t263, label %if.then32, label %if.else32
if.then32:
  %t264 = load i1, ptr %nested.owned226
  br i1 %t264, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t265 = load ptr, ptr %nested.slot226
  %t266 = load i64, ptr %t265
  %t267 = alloca i64
  store i64 0, ptr %t267
  br label %array.drop.cond39
array.drop.cond39:
  %t268 = load i64, ptr %t267
  %t269 = icmp ult i64 %t268, %t266
  br i1 %t269, label %array.drop.body39, label %array.drop.end39
array.drop.body39:
  %t270 = trunc i64 %t268 to i32
  %t271 = getelementptr inbounds i8, ptr %t265, i64 8
  %t272 = mul i32 %t270, 8
  %t273 = getelementptr i8, ptr %t271, i32 %t272
  %t274 = load ptr, ptr %t273
  %t275 = load i64, ptr %t274
  call void @free(ptr %t274)
  %t276 = add i64 %t268, 1
  store i64 %t276, ptr %t267
  br label %array.drop.cond39
array.drop.end39:
  call void @free(ptr %t265)
  br label %drop.local.end38
drop.local.end38:
  %t277 = load i1, ptr %sum.owned50
  br i1 %t277, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t278 = load ptr, ptr %sum.slot50
  %t279 = load i64, ptr %t278
  call void @free(ptr %t278)
  br label %drop.local.end40
drop.local.end40:
  %t280 = load i1, ptr %right.owned21
  br i1 %t280, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t281 = load ptr, ptr %right.slot21
  %t282 = load i64, ptr %t281
  call void @free(ptr %t281)
  br label %drop.local.end41
drop.local.end41:
  %t283 = load i1, ptr %left.owned10
  br i1 %t283, label %drop.local.body42, label %drop.local.end42
drop.local.body42:
  %t284 = load ptr, ptr %left.slot10
  %t285 = load i64, ptr %t284
  call void @free(ptr %t284)
  br label %drop.local.end42
drop.local.end42:
  ret i32 3
if.else32:
  br label %if.end32
if.end32:
  %t286 = load ptr, ptr %nested.slot226
  %t287 = load i64, ptr %t286
  %t288 = zext i32 1 to i64
  %t289 = icmp ult i64 %t288, %t287
  br i1 %t289, label %bounds.ok44, label %bounds.fail44
bounds.fail44:
  %t290 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t290)
  unreachable
bounds.ok44:
  %t291 = getelementptr inbounds i8, ptr %t286, i64 8
  %t292 = mul i32 1, 8
  %t293 = getelementptr i8, ptr %t291, i32 %t292
  %t294 = load ptr, ptr %t293
  %t295 = load i64, ptr %t294
  %t296 = zext i32 0 to i64
  %t297 = icmp ult i64 %t296, %t295
  br i1 %t297, label %bounds.ok45, label %bounds.fail45
bounds.fail45:
  %t298 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t298)
  unreachable
bounds.ok45:
  %t299 = getelementptr inbounds i8, ptr %t294, i64 8
  %t300 = mul i32 0, 4
  %t301 = getelementptr i8, ptr %t299, i32 %t300
  %t302 = load i32, ptr %t301
  %t303 = icmp ne i32 %t302, 33
  br i1 %t303, label %or.short46, label %or.rhs46
or.short46:
  br label %or.end46
or.rhs46:
  %t304 = load ptr, ptr %nested.slot226
  %t305 = load i64, ptr %t304
  %t306 = zext i32 1 to i64
  %t307 = icmp ult i64 %t306, %t305
  br i1 %t307, label %bounds.ok47, label %bounds.fail47
bounds.fail47:
  %t308 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.23, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t308)
  unreachable
bounds.ok47:
  %t309 = getelementptr inbounds i8, ptr %t304, i64 8
  %t310 = mul i32 1, 8
  %t311 = getelementptr i8, ptr %t309, i32 %t310
  %t312 = load ptr, ptr %t311
  %t313 = load i64, ptr %t312
  %t314 = zext i32 1 to i64
  %t315 = icmp ult i64 %t314, %t313
  br i1 %t315, label %bounds.ok48, label %bounds.fail48
bounds.fail48:
  %t316 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.24, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t316)
  unreachable
bounds.ok48:
  %t317 = getelementptr inbounds i8, ptr %t312, i64 8
  %t318 = mul i32 1, 4
  %t319 = getelementptr i8, ptr %t317, i32 %t318
  %t320 = load i32, ptr %t319
  %t321 = icmp ne i32 %t320, 44
  br label %or.rhs.join46
or.rhs.join46:
  br label %or.end46
or.end46:
  %t322 = phi i1 [ true, %or.short46 ], [ %t321, %or.rhs.join46 ]
  br i1 %t322, label %if.then43, label %if.else43
if.then43:
  %t323 = load i1, ptr %nested.owned226
  br i1 %t323, label %drop.local.body49, label %drop.local.end49
drop.local.body49:
  %t324 = load ptr, ptr %nested.slot226
  %t325 = load i64, ptr %t324
  %t326 = alloca i64
  store i64 0, ptr %t326
  br label %array.drop.cond50
array.drop.cond50:
  %t327 = load i64, ptr %t326
  %t328 = icmp ult i64 %t327, %t325
  br i1 %t328, label %array.drop.body50, label %array.drop.end50
array.drop.body50:
  %t329 = trunc i64 %t327 to i32
  %t330 = getelementptr inbounds i8, ptr %t324, i64 8
  %t331 = mul i32 %t329, 8
  %t332 = getelementptr i8, ptr %t330, i32 %t331
  %t333 = load ptr, ptr %t332
  %t334 = load i64, ptr %t333
  call void @free(ptr %t333)
  %t335 = add i64 %t327, 1
  store i64 %t335, ptr %t326
  br label %array.drop.cond50
array.drop.end50:
  call void @free(ptr %t324)
  br label %drop.local.end49
drop.local.end49:
  %t336 = load i1, ptr %sum.owned50
  br i1 %t336, label %drop.local.body51, label %drop.local.end51
drop.local.body51:
  %t337 = load ptr, ptr %sum.slot50
  %t338 = load i64, ptr %t337
  call void @free(ptr %t337)
  br label %drop.local.end51
drop.local.end51:
  %t339 = load i1, ptr %right.owned21
  br i1 %t339, label %drop.local.body52, label %drop.local.end52
drop.local.body52:
  %t340 = load ptr, ptr %right.slot21
  %t341 = load i64, ptr %t340
  call void @free(ptr %t340)
  br label %drop.local.end52
drop.local.end52:
  %t342 = load i1, ptr %left.owned10
  br i1 %t342, label %drop.local.body53, label %drop.local.end53
drop.local.body53:
  %t343 = load ptr, ptr %left.slot10
  %t344 = load i64, ptr %t343
  call void @free(ptr %t343)
  br label %drop.local.end53
drop.local.end53:
  ret i32 4
if.else43:
  br label %if.end43
if.end43:
  %t345 = load i1, ptr %nested.owned226
  br i1 %t345, label %drop.local.body54, label %drop.local.end54
drop.local.body54:
  %t346 = load ptr, ptr %nested.slot226
  %t347 = load i64, ptr %t346
  %t348 = alloca i64
  store i64 0, ptr %t348
  br label %array.drop.cond55
array.drop.cond55:
  %t349 = load i64, ptr %t348
  %t350 = icmp ult i64 %t349, %t347
  br i1 %t350, label %array.drop.body55, label %array.drop.end55
array.drop.body55:
  %t351 = trunc i64 %t349 to i32
  %t352 = getelementptr inbounds i8, ptr %t346, i64 8
  %t353 = mul i32 %t351, 8
  %t354 = getelementptr i8, ptr %t352, i32 %t353
  %t355 = load ptr, ptr %t354
  %t356 = load i64, ptr %t355
  call void @free(ptr %t355)
  %t357 = add i64 %t349, 1
  store i64 %t357, ptr %t348
  br label %array.drop.cond55
array.drop.end55:
  call void @free(ptr %t346)
  br label %drop.local.end54
drop.local.end54:
  %t358 = load i1, ptr %sum.owned50
  br i1 %t358, label %drop.local.body56, label %drop.local.end56
drop.local.body56:
  %t359 = load ptr, ptr %sum.slot50
  %t360 = load i64, ptr %t359
  call void @free(ptr %t359)
  br label %drop.local.end56
drop.local.end56:
  %t361 = load i1, ptr %right.owned21
  br i1 %t361, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t362 = load ptr, ptr %right.slot21
  %t363 = load i64, ptr %t362
  call void @free(ptr %t362)
  br label %drop.local.end57
drop.local.end57:
  %t364 = load i1, ptr %left.owned10
  br i1 %t364, label %drop.local.body58, label %drop.local.end58
drop.local.body58:
  %t365 = load ptr, ptr %left.slot10
  %t366 = load i64, ptr %t365
  call void @free(ptr %t365)
  br label %drop.local.end58
drop.local.end58:
  ret i32 0
}

