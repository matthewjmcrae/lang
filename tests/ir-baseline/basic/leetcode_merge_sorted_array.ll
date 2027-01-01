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

@.str.0 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define ptr @merge(ptr %nums1.param, i32 %m.param, ptr %nums2.param, i32 %n.param) {
entry:
  %nums1.owned = alloca i1
  %nums1 = alloca ptr
  store ptr %nums1.param, ptr %nums1
  store i1 false, ptr %nums1.owned
  %m = alloca i32
  store i32 %m.param, ptr %m
  %nums2.owned = alloca i1
  %nums2 = alloca ptr
  store ptr %nums2.param, ptr %nums2
  store i1 false, ptr %nums2.owned
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = load i32, ptr %m
  %t1 = sub i32 %t0, 1
  %i.slot2 = alloca i32
  store i32 %t1, ptr %i.slot2
  %t3 = load i32, ptr %n
  %t4 = sub i32 %t3, 1
  %j.slot5 = alloca i32
  store i32 %t4, ptr %j.slot5
  %t6 = load i32, ptr %m
  %t7 = load i32, ptr %n
  %t8 = add i32 %t6, %t7
  %t9 = sub i32 %t8, 1
  %k.slot10 = alloca i32
  store i32 %t9, ptr %k.slot10
  br label %while.cond0
while.cond0:
  %t11 = load i32, ptr %k.slot10
  %t12 = icmp sge i32 %t11, 0
  br i1 %t12, label %while.body0, label %while.end0
while.body0:
  %t13 = load i32, ptr %j.slot5
  %t14 = icmp slt i32 %t13, 0
  br i1 %t14, label %if.then1, label %if.else1
if.then1:
  %t15 = load ptr, ptr %nums1
  %t16 = load i32, ptr %k.slot10
  %t17 = load i64, ptr %t15
  %t18 = zext i32 %t16 to i64
  %t19 = icmp ult i64 %t18, %t17
  br i1 %t19, label %bounds.ok2, label %bounds.fail2
bounds.fail2:
  %t20 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t20)
  unreachable
bounds.ok2:
  %t21 = getelementptr inbounds i8, ptr %t15, i64 8
  %t22 = mul i32 %t16, 4
  %t23 = getelementptr i8, ptr %t21, i32 %t22
  %t24 = load ptr, ptr %nums1
  %t25 = load i32, ptr %i.slot2
  %t26 = load i64, ptr %t24
  %t27 = zext i32 %t25 to i64
  %t28 = icmp ult i64 %t27, %t26
  br i1 %t28, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t29 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  unreachable
bounds.ok3:
  %t30 = getelementptr inbounds i8, ptr %t24, i64 8
  %t31 = mul i32 %t25, 4
  %t32 = getelementptr i8, ptr %t30, i32 %t31
  %t33 = load i32, ptr %t32
  store i32 %t33, ptr %t23
  %t34 = load i32, ptr %i.slot2
  %t35 = sub i32 %t34, 1
  store i32 %t35, ptr %i.slot2
  br label %if.end1
if.else1:
  %t36 = load i32, ptr %i.slot2
  %t37 = icmp slt i32 %t36, 0
  br i1 %t37, label %if.then4, label %if.else4
if.then4:
  %t38 = load ptr, ptr %nums1
  %t39 = load i32, ptr %k.slot10
  %t40 = load i64, ptr %t38
  %t41 = zext i32 %t39 to i64
  %t42 = icmp ult i64 %t41, %t40
  br i1 %t42, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t43 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t43)
  unreachable
bounds.ok5:
  %t44 = getelementptr inbounds i8, ptr %t38, i64 8
  %t45 = mul i32 %t39, 4
  %t46 = getelementptr i8, ptr %t44, i32 %t45
  %t47 = load ptr, ptr %nums2
  %t48 = load i32, ptr %j.slot5
  %t49 = load i64, ptr %t47
  %t50 = zext i32 %t48 to i64
  %t51 = icmp ult i64 %t50, %t49
  br i1 %t51, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t52 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t52)
  unreachable
bounds.ok6:
  %t53 = getelementptr inbounds i8, ptr %t47, i64 8
  %t54 = mul i32 %t48, 4
  %t55 = getelementptr i8, ptr %t53, i32 %t54
  %t56 = load i32, ptr %t55
  store i32 %t56, ptr %t46
  %t57 = load i32, ptr %j.slot5
  %t58 = sub i32 %t57, 1
  store i32 %t58, ptr %j.slot5
  br label %if.end4
if.else4:
  %t59 = load ptr, ptr %nums1
  %t60 = load i32, ptr %i.slot2
  %t61 = load i64, ptr %t59
  %t62 = zext i32 %t60 to i64
  %t63 = icmp ult i64 %t62, %t61
  br i1 %t63, label %bounds.ok8, label %bounds.fail8
bounds.fail8:
  %t64 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t64)
  unreachable
bounds.ok8:
  %t65 = getelementptr inbounds i8, ptr %t59, i64 8
  %t66 = mul i32 %t60, 4
  %t67 = getelementptr i8, ptr %t65, i32 %t66
  %t68 = load i32, ptr %t67
  %t69 = load ptr, ptr %nums2
  %t70 = load i32, ptr %j.slot5
  %t71 = load i64, ptr %t69
  %t72 = zext i32 %t70 to i64
  %t73 = icmp ult i64 %t72, %t71
  br i1 %t73, label %bounds.ok9, label %bounds.fail9
bounds.fail9:
  %t74 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t74)
  unreachable
bounds.ok9:
  %t75 = getelementptr inbounds i8, ptr %t69, i64 8
  %t76 = mul i32 %t70, 4
  %t77 = getelementptr i8, ptr %t75, i32 %t76
  %t78 = load i32, ptr %t77
  %t79 = icmp sgt i32 %t68, %t78
  br i1 %t79, label %if.then7, label %if.else7
if.then7:
  %t80 = load ptr, ptr %nums1
  %t81 = load i32, ptr %k.slot10
  %t82 = load i64, ptr %t80
  %t83 = zext i32 %t81 to i64
  %t84 = icmp ult i64 %t83, %t82
  br i1 %t84, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t85 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t85)
  unreachable
bounds.ok10:
  %t86 = getelementptr inbounds i8, ptr %t80, i64 8
  %t87 = mul i32 %t81, 4
  %t88 = getelementptr i8, ptr %t86, i32 %t87
  %t89 = load ptr, ptr %nums1
  %t90 = load i32, ptr %i.slot2
  %t91 = load i64, ptr %t89
  %t92 = zext i32 %t90 to i64
  %t93 = icmp ult i64 %t92, %t91
  br i1 %t93, label %bounds.ok11, label %bounds.fail11
bounds.fail11:
  %t94 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t94)
  unreachable
bounds.ok11:
  %t95 = getelementptr inbounds i8, ptr %t89, i64 8
  %t96 = mul i32 %t90, 4
  %t97 = getelementptr i8, ptr %t95, i32 %t96
  %t98 = load i32, ptr %t97
  store i32 %t98, ptr %t88
  %t99 = load i32, ptr %i.slot2
  %t100 = sub i32 %t99, 1
  store i32 %t100, ptr %i.slot2
  br label %if.end7
if.else7:
  %t101 = load ptr, ptr %nums1
  %t102 = load i32, ptr %k.slot10
  %t103 = load i64, ptr %t101
  %t104 = zext i32 %t102 to i64
  %t105 = icmp ult i64 %t104, %t103
  br i1 %t105, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t106 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t106)
  unreachable
bounds.ok12:
  %t107 = getelementptr inbounds i8, ptr %t101, i64 8
  %t108 = mul i32 %t102, 4
  %t109 = getelementptr i8, ptr %t107, i32 %t108
  %t110 = load ptr, ptr %nums2
  %t111 = load i32, ptr %j.slot5
  %t112 = load i64, ptr %t110
  %t113 = zext i32 %t111 to i64
  %t114 = icmp ult i64 %t113, %t112
  br i1 %t114, label %bounds.ok13, label %bounds.fail13
bounds.fail13:
  %t115 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t115)
  unreachable
bounds.ok13:
  %t116 = getelementptr inbounds i8, ptr %t110, i64 8
  %t117 = mul i32 %t111, 4
  %t118 = getelementptr i8, ptr %t116, i32 %t117
  %t119 = load i32, ptr %t118
  store i32 %t119, ptr %t109
  %t120 = load i32, ptr %j.slot5
  %t121 = sub i32 %t120, 1
  store i32 %t121, ptr %j.slot5
  br label %if.end7
if.end7:
  br label %if.end4
if.end4:
  br label %if.end1
if.end1:
  %t122 = load i32, ptr %k.slot10
  %t123 = sub i32 %t122, 1
  store i32 %t123, ptr %k.slot10
  br label %while.cond0
while.end0:
  %t124 = load ptr, ptr %nums1
  %t125 = load i1, ptr %nums1.owned
  %return.result14 = alloca ptr
  br i1 %t125, label %return.move14, label %return.clone14
return.move14:
  store i1 false, ptr %nums1.owned
  store ptr %t124, ptr %return.result14
  br label %return.ready14
return.clone14:
  %t126 = load i64, ptr %t124
  %t127 = mul i64 %t126, 4
  %t128 = add i64 %t127, 8
  %t129 = call ptr @malloc(i64 %t128)
  %t130 = icmp ne ptr %t129, null
  br i1 %t130, label %alloc.ok15, label %alloc.fail15
alloc.fail15:
  %t131 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t131)
  unreachable
alloc.ok15:
  store i64 %t126, ptr %t129
  %t132 = getelementptr inbounds i8, ptr %t124, i64 8
  %t133 = getelementptr inbounds i8, ptr %t129, i64 8
  %t134 = alloca i64
  store i64 0, ptr %t134
  br label %array.clone.cond16
array.clone.cond16:
  %t135 = load i64, ptr %t134
  %t136 = icmp ult i64 %t135, %t126
  br i1 %t136, label %array.clone.body16, label %array.clone.end16
array.clone.body16:
  %t137 = trunc i64 %t135 to i32
  %t138 = mul i32 %t137, 4
  %t139 = getelementptr i8, ptr %t132, i32 %t138
  %t140 = load i32, ptr %t139
  %t141 = mul i32 %t137, 4
  %t142 = getelementptr i8, ptr %t133, i32 %t141
  store i32 %t140, ptr %t142
  %t143 = add i64 %t135, 1
  store i64 %t143, ptr %t134
  br label %array.clone.cond16
array.clone.end16:
  store ptr %t129, ptr %return.result14
  br label %return.ready14
return.ready14:
  %t144 = load ptr, ptr %return.result14
  %t145 = load i1, ptr %nums1.owned
  br i1 %t145, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t146 = load ptr, ptr %nums1
  %t147 = load i64, ptr %t146
  call void @free(ptr %t146)
  br label %drop.local.end17
drop.local.end17:
  %t148 = load i1, ptr %nums2.owned
  br i1 %t148, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t149 = load ptr, ptr %nums2
  %t150 = load i64, ptr %t149
  call void @free(ptr %t149)
  br label %drop.local.end18
drop.local.end18:
  ret ptr %t144
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 32)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 6, ptr %t0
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
  %t10 = mul i32 3, 4
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  store i32 0, ptr %t11
  %t12 = mul i32 4, 4
  %t13 = getelementptr i8, ptr %t3, i32 %t12
  store i32 0, ptr %t13
  %t14 = mul i32 5, 4
  %t15 = getelementptr i8, ptr %t3, i32 %t14
  store i32 0, ptr %t15
  %nums1.slot16 = alloca ptr
  %nums1.owned16 = alloca i1
  store ptr %t0, ptr %nums1.slot16
  store i1 true, ptr %nums1.owned16
  %t17 = call ptr @malloc(i64 20)
  %t18 = icmp ne ptr %t17, null
  br i1 %t18, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t19 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
alloc.ok1:
  store i64 3, ptr %t17
  %t20 = getelementptr inbounds i8, ptr %t17, i64 8
  %t21 = mul i32 0, 4
  %t22 = getelementptr i8, ptr %t20, i32 %t21
  store i32 2, ptr %t22
  %t23 = mul i32 1, 4
  %t24 = getelementptr i8, ptr %t20, i32 %t23
  store i32 5, ptr %t24
  %t25 = mul i32 2, 4
  %t26 = getelementptr i8, ptr %t20, i32 %t25
  store i32 6, ptr %t26
  %nums2.slot27 = alloca ptr
  %nums2.owned27 = alloca i1
  store ptr %t17, ptr %nums2.slot27
  store i1 true, ptr %nums2.owned27
  %t28 = load ptr, ptr %nums1.slot16
  %t29 = load ptr, ptr %nums2.slot27
  %t30 = call ptr @merge(ptr %t28, i32 3, ptr %t29, i32 3)
  %t31 = load i1, ptr %nums1.owned16
  br i1 %t31, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t32 = load ptr, ptr %nums1.slot16
  %t33 = load i64, ptr %t32
  call void @free(ptr %t32)
  br label %drop.local.end2
drop.local.end2:
  store ptr %t30, ptr %nums1.slot16
  store i1 true, ptr %nums1.owned16
  %t34 = load ptr, ptr %nums1.slot16
  %t35 = load i64, ptr %t34
  %t36 = zext i32 0 to i64
  %t37 = icmp ult i64 %t36, %t35
  br i1 %t37, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t38 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t38)
  unreachable
bounds.ok4:
  %t39 = getelementptr inbounds i8, ptr %t34, i64 8
  %t40 = mul i32 0, 4
  %t41 = getelementptr i8, ptr %t39, i32 %t40
  %t42 = load i32, ptr %t41
  %t43 = icmp ne i32 %t42, 1
  br i1 %t43, label %or.short5, label %or.rhs5
or.short5:
  br label %or.end5
or.rhs5:
  %t44 = load ptr, ptr %nums1.slot16
  %t45 = load i64, ptr %t44
  %t46 = zext i32 1 to i64
  %t47 = icmp ult i64 %t46, %t45
  br i1 %t47, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t48 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t48)
  unreachable
bounds.ok6:
  %t49 = getelementptr inbounds i8, ptr %t44, i64 8
  %t50 = mul i32 1, 4
  %t51 = getelementptr i8, ptr %t49, i32 %t50
  %t52 = load i32, ptr %t51
  %t53 = icmp ne i32 %t52, 2
  br label %or.rhs.join5
or.rhs.join5:
  br label %or.end5
or.end5:
  %t54 = phi i1 [ true, %or.short5 ], [ %t53, %or.rhs.join5 ]
  br i1 %t54, label %or.short7, label %or.rhs7
or.short7:
  br label %or.end7
or.rhs7:
  %t55 = load ptr, ptr %nums1.slot16
  %t56 = load i64, ptr %t55
  %t57 = zext i32 2 to i64
  %t58 = icmp ult i64 %t57, %t56
  br i1 %t58, label %bounds.ok8, label %bounds.fail8
bounds.fail8:
  %t59 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t59)
  unreachable
bounds.ok8:
  %t60 = getelementptr inbounds i8, ptr %t55, i64 8
  %t61 = mul i32 2, 4
  %t62 = getelementptr i8, ptr %t60, i32 %t61
  %t63 = load i32, ptr %t62
  %t64 = icmp ne i32 %t63, 2
  br label %or.rhs.join7
or.rhs.join7:
  br label %or.end7
or.end7:
  %t65 = phi i1 [ true, %or.short7 ], [ %t64, %or.rhs.join7 ]
  br i1 %t65, label %if.then3, label %if.else3
if.then3:
  %t66 = load i1, ptr %nums2.owned27
  br i1 %t66, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t67 = load ptr, ptr %nums2.slot27
  %t68 = load i64, ptr %t67
  call void @free(ptr %t67)
  br label %drop.local.end9
drop.local.end9:
  %t69 = load i1, ptr %nums1.owned16
  br i1 %t69, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t70 = load ptr, ptr %nums1.slot16
  %t71 = load i64, ptr %t70
  call void @free(ptr %t70)
  br label %drop.local.end10
drop.local.end10:
  ret i32 1
if.else3:
  br label %if.end3
if.end3:
  %t72 = load ptr, ptr %nums1.slot16
  %t73 = load i64, ptr %t72
  %t74 = zext i32 3 to i64
  %t75 = icmp ult i64 %t74, %t73
  br i1 %t75, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t76 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t76)
  unreachable
bounds.ok12:
  %t77 = getelementptr inbounds i8, ptr %t72, i64 8
  %t78 = mul i32 3, 4
  %t79 = getelementptr i8, ptr %t77, i32 %t78
  %t80 = load i32, ptr %t79
  %t81 = icmp ne i32 %t80, 3
  br i1 %t81, label %or.short13, label %or.rhs13
or.short13:
  br label %or.end13
or.rhs13:
  %t82 = load ptr, ptr %nums1.slot16
  %t83 = load i64, ptr %t82
  %t84 = zext i32 4 to i64
  %t85 = icmp ult i64 %t84, %t83
  br i1 %t85, label %bounds.ok14, label %bounds.fail14
bounds.fail14:
  %t86 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t86)
  unreachable
bounds.ok14:
  %t87 = getelementptr inbounds i8, ptr %t82, i64 8
  %t88 = mul i32 4, 4
  %t89 = getelementptr i8, ptr %t87, i32 %t88
  %t90 = load i32, ptr %t89
  %t91 = icmp ne i32 %t90, 5
  br label %or.rhs.join13
or.rhs.join13:
  br label %or.end13
or.end13:
  %t92 = phi i1 [ true, %or.short13 ], [ %t91, %or.rhs.join13 ]
  br i1 %t92, label %or.short15, label %or.rhs15
or.short15:
  br label %or.end15
or.rhs15:
  %t93 = load ptr, ptr %nums1.slot16
  %t94 = load i64, ptr %t93
  %t95 = zext i32 5 to i64
  %t96 = icmp ult i64 %t95, %t94
  br i1 %t96, label %bounds.ok16, label %bounds.fail16
bounds.fail16:
  %t97 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t97)
  unreachable
bounds.ok16:
  %t98 = getelementptr inbounds i8, ptr %t93, i64 8
  %t99 = mul i32 5, 4
  %t100 = getelementptr i8, ptr %t98, i32 %t99
  %t101 = load i32, ptr %t100
  %t102 = icmp ne i32 %t101, 6
  br label %or.rhs.join15
or.rhs.join15:
  br label %or.end15
or.end15:
  %t103 = phi i1 [ true, %or.short15 ], [ %t102, %or.rhs.join15 ]
  br i1 %t103, label %if.then11, label %if.else11
if.then11:
  %t104 = load i1, ptr %nums2.owned27
  br i1 %t104, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t105 = load ptr, ptr %nums2.slot27
  %t106 = load i64, ptr %t105
  call void @free(ptr %t105)
  br label %drop.local.end17
drop.local.end17:
  %t107 = load i1, ptr %nums1.owned16
  br i1 %t107, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t108 = load ptr, ptr %nums1.slot16
  %t109 = load i64, ptr %t108
  call void @free(ptr %t108)
  br label %drop.local.end18
drop.local.end18:
  ret i32 2
if.else11:
  br label %if.end11
if.end11:
  %t110 = load i1, ptr %nums2.owned27
  br i1 %t110, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t111 = load ptr, ptr %nums2.slot27
  %t112 = load i64, ptr %t111
  call void @free(ptr %t111)
  br label %drop.local.end19
drop.local.end19:
  %t113 = load i1, ptr %nums1.owned16
  br i1 %t113, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t114 = load ptr, ptr %nums1.slot16
  %t115 = load i64, ptr %t114
  call void @free(ptr %t114)
  br label %drop.local.end20
drop.local.end20:
  ret i32 0
}

