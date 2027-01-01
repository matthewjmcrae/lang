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

%holder = type { ptr, ptr }
%wrap = type { %holder }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = alloca %holder
  %t1 = call ptr @malloc(i64 16)
  %t2 = icmp ne ptr %t1, null
  br i1 %t2, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t3 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3)
  unreachable
alloc.ok0:
  store i64 2, ptr %t1
  %t4 = getelementptr inbounds i8, ptr %t1, i64 8
  %t5 = mul i32 0, 4
  %t6 = getelementptr i8, ptr %t4, i32 %t5
  store i32 1, ptr %t6
  %t7 = mul i32 1, 4
  %t8 = getelementptr i8, ptr %t4, i32 %t7
  store i32 2, ptr %t8
  %t9 = getelementptr inbounds %holder, ptr %t0, i32 0, i32 0
  store ptr %t1, ptr %t9
  %t10 = call ptr @malloc(i64 16)
  %t11 = icmp ne ptr %t10, null
  br i1 %t11, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t12 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
alloc.ok1:
  store i64 2, ptr %t10
  %t13 = getelementptr inbounds i8, ptr %t10, i64 8
  %t14 = mul i32 0, 4
  %t15 = getelementptr i8, ptr %t13, i32 %t14
  store i32 3, ptr %t15
  %t16 = mul i32 1, 4
  %t17 = getelementptr i8, ptr %t13, i32 %t16
  store i32 4, ptr %t17
  %t18 = call ptr @malloc(i64 16)
  %t19 = icmp ne ptr %t18, null
  br i1 %t19, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t20 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t20)
  unreachable
alloc.ok2:
  store i64 2, ptr %t18
  %t21 = getelementptr inbounds i8, ptr %t18, i64 8
  %t22 = mul i32 0, 4
  %t23 = getelementptr i8, ptr %t21, i32 %t22
  store i32 5, ptr %t23
  %t24 = mul i32 1, 4
  %t25 = getelementptr i8, ptr %t21, i32 %t24
  store i32 6, ptr %t25
  %t26 = call ptr @malloc(i64 24)
  %t27 = icmp ne ptr %t26, null
  br i1 %t27, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t28 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t28)
  unreachable
alloc.ok3:
  store i64 2, ptr %t26
  %t29 = getelementptr inbounds i8, ptr %t26, i64 8
  %t30 = mul i32 0, 8
  %t31 = getelementptr i8, ptr %t29, i32 %t30
  store ptr %t10, ptr %t31
  %t32 = mul i32 1, 8
  %t33 = getelementptr i8, ptr %t29, i32 %t32
  store ptr %t18, ptr %t33
  %t34 = getelementptr inbounds %holder, ptr %t0, i32 0, i32 1
  store ptr %t26, ptr %t34
  %t35 = load %holder, ptr %t0
  %h.slot36 = alloca %holder
  %h.owned36 = alloca i1
  store %holder %t35, ptr %h.slot36
  store i1 true, ptr %h.owned36
  %t37 = load %holder, ptr %h.slot36
  %t38 = alloca %holder
  store %holder %t37, ptr %t38
  %t39 = getelementptr inbounds %holder, ptr %t38, i32 0, i32 0
  %t40 = load ptr, ptr %t39
  %t41 = load i64, ptr %t40
  %t42 = zext i32 0 to i64
  %t43 = icmp ult i64 %t42, %t41
  br i1 %t43, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t44 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t44)
  unreachable
bounds.ok4:
  %t45 = getelementptr inbounds i8, ptr %t40, i64 8
  %t46 = mul i32 0, 4
  %t47 = getelementptr i8, ptr %t45, i32 %t46
  store i32 50, ptr %t47
  %t48 = load %holder, ptr %h.slot36
  %t49 = alloca %holder
  store %holder %t48, ptr %t49
  %t50 = getelementptr inbounds %holder, ptr %t49, i32 0, i32 1
  %t51 = load ptr, ptr %t50
  %t52 = load i64, ptr %t51
  %t53 = zext i32 0 to i64
  %t54 = icmp ult i64 %t53, %t52
  br i1 %t54, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t55 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t55)
  unreachable
bounds.ok5:
  %t56 = getelementptr inbounds i8, ptr %t51, i64 8
  %t57 = mul i32 0, 8
  %t58 = getelementptr i8, ptr %t56, i32 %t57
  %t59 = load ptr, ptr %t58
  %t60 = load i64, ptr %t59
  %t61 = zext i32 1 to i64
  %t62 = icmp ult i64 %t61, %t60
  br i1 %t62, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t63 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t63)
  unreachable
bounds.ok6:
  %t64 = getelementptr inbounds i8, ptr %t59, i64 8
  %t65 = mul i32 1, 4
  %t66 = getelementptr i8, ptr %t64, i32 %t65
  store i32 9, ptr %t66
  %t67 = alloca %wrap
  %t68 = alloca %holder
  %t69 = call ptr @malloc(i64 16)
  %t70 = icmp ne ptr %t69, null
  br i1 %t70, label %alloc.ok7, label %alloc.fail7
alloc.fail7:
  %t71 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t71)
  unreachable
alloc.ok7:
  store i64 2, ptr %t69
  %t72 = getelementptr inbounds i8, ptr %t69, i64 8
  %t73 = mul i32 0, 4
  %t74 = getelementptr i8, ptr %t72, i32 %t73
  store i32 0, ptr %t74
  %t75 = mul i32 1, 4
  %t76 = getelementptr i8, ptr %t72, i32 %t75
  store i32 0, ptr %t76
  %t77 = getelementptr inbounds %holder, ptr %t68, i32 0, i32 0
  store ptr %t69, ptr %t77
  %t78 = call ptr @malloc(i64 16)
  %t79 = icmp ne ptr %t78, null
  br i1 %t79, label %alloc.ok8, label %alloc.fail8
alloc.fail8:
  %t80 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t80)
  unreachable
alloc.ok8:
  store i64 2, ptr %t78
  %t81 = getelementptr inbounds i8, ptr %t78, i64 8
  %t82 = mul i32 0, 4
  %t83 = getelementptr i8, ptr %t81, i32 %t82
  store i32 0, ptr %t83
  %t84 = mul i32 1, 4
  %t85 = getelementptr i8, ptr %t81, i32 %t84
  store i32 0, ptr %t85
  %t86 = call ptr @malloc(i64 16)
  %t87 = icmp ne ptr %t86, null
  br i1 %t87, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t88 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t88)
  unreachable
alloc.ok9:
  store i64 2, ptr %t86
  %t89 = getelementptr inbounds i8, ptr %t86, i64 8
  %t90 = mul i32 0, 4
  %t91 = getelementptr i8, ptr %t89, i32 %t90
  store i32 0, ptr %t91
  %t92 = mul i32 1, 4
  %t93 = getelementptr i8, ptr %t89, i32 %t92
  store i32 0, ptr %t93
  %t94 = call ptr @malloc(i64 24)
  %t95 = icmp ne ptr %t94, null
  br i1 %t95, label %alloc.ok10, label %alloc.fail10
alloc.fail10:
  %t96 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t96)
  unreachable
alloc.ok10:
  store i64 2, ptr %t94
  %t97 = getelementptr inbounds i8, ptr %t94, i64 8
  %t98 = mul i32 0, 8
  %t99 = getelementptr i8, ptr %t97, i32 %t98
  store ptr %t78, ptr %t99
  %t100 = mul i32 1, 8
  %t101 = getelementptr i8, ptr %t97, i32 %t100
  store ptr %t86, ptr %t101
  %t102 = getelementptr inbounds %holder, ptr %t68, i32 0, i32 1
  store ptr %t94, ptr %t102
  %t103 = load %holder, ptr %t68
  %t104 = getelementptr inbounds %wrap, ptr %t67, i32 0, i32 0
  store %holder %t103, ptr %t104
  %t105 = load %wrap, ptr %t67
  %w.slot106 = alloca %wrap
  %w.owned106 = alloca i1
  store %wrap %t105, ptr %w.slot106
  store i1 true, ptr %w.owned106
  %t107 = load %wrap, ptr %w.slot106
  %t108 = alloca %wrap
  store %wrap %t107, ptr %t108
  %t109 = getelementptr inbounds %wrap, ptr %t108, i32 0, i32 0
  %t110 = load %holder, ptr %t109
  %t111 = alloca %holder
  store %holder %t110, ptr %t111
  %t112 = getelementptr inbounds %holder, ptr %t111, i32 0, i32 0
  %t113 = load ptr, ptr %t112
  %t114 = load i64, ptr %t113
  %t115 = zext i32 1 to i64
  %t116 = icmp ult i64 %t115, %t114
  br i1 %t116, label %bounds.ok11, label %bounds.fail11
bounds.fail11:
  %t117 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t117)
  unreachable
bounds.ok11:
  %t118 = getelementptr inbounds i8, ptr %t113, i64 8
  %t119 = mul i32 1, 4
  %t120 = getelementptr i8, ptr %t118, i32 %t119
  store i32 7, ptr %t120
  %t121 = load %holder, ptr %h.slot36
  %t122 = alloca %holder
  store %holder %t121, ptr %t122
  %t123 = getelementptr inbounds %holder, ptr %t122, i32 0, i32 0
  %t124 = load ptr, ptr %t123
  %t125 = load i64, ptr %t124
  %t126 = zext i32 0 to i64
  %t127 = icmp ult i64 %t126, %t125
  br i1 %t127, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t128 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t128)
  unreachable
bounds.ok12:
  %t129 = getelementptr inbounds i8, ptr %t124, i64 8
  %t130 = mul i32 0, 4
  %t131 = getelementptr i8, ptr %t129, i32 %t130
  %t132 = load i32, ptr %t131
  %t133 = load %holder, ptr %h.slot36
  %t134 = alloca %holder
  store %holder %t133, ptr %t134
  %t135 = getelementptr inbounds %holder, ptr %t134, i32 0, i32 0
  %t136 = load ptr, ptr %t135
  %t137 = load i64, ptr %t136
  %t138 = zext i32 1 to i64
  %t139 = icmp ult i64 %t138, %t137
  br i1 %t139, label %bounds.ok13, label %bounds.fail13
bounds.fail13:
  %t140 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t140)
  unreachable
bounds.ok13:
  %t141 = getelementptr inbounds i8, ptr %t136, i64 8
  %t142 = mul i32 1, 4
  %t143 = getelementptr i8, ptr %t141, i32 %t142
  %t144 = load i32, ptr %t143
  %t145 = add i32 %t132, %t144
  %t146 = load %holder, ptr %h.slot36
  %t147 = alloca %holder
  store %holder %t146, ptr %t147
  %t148 = getelementptr inbounds %holder, ptr %t147, i32 0, i32 1
  %t149 = load ptr, ptr %t148
  %t150 = load i64, ptr %t149
  %t151 = zext i32 0 to i64
  %t152 = icmp ult i64 %t151, %t150
  br i1 %t152, label %bounds.ok14, label %bounds.fail14
bounds.fail14:
  %t153 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t153)
  unreachable
bounds.ok14:
  %t154 = getelementptr inbounds i8, ptr %t149, i64 8
  %t155 = mul i32 0, 8
  %t156 = getelementptr i8, ptr %t154, i32 %t155
  %t157 = load ptr, ptr %t156
  %t158 = load i64, ptr %t157
  %t159 = zext i32 1 to i64
  %t160 = icmp ult i64 %t159, %t158
  br i1 %t160, label %bounds.ok15, label %bounds.fail15
bounds.fail15:
  %t161 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t161)
  unreachable
bounds.ok15:
  %t162 = getelementptr inbounds i8, ptr %t157, i64 8
  %t163 = mul i32 1, 4
  %t164 = getelementptr i8, ptr %t162, i32 %t163
  %t165 = load i32, ptr %t164
  %t166 = add i32 %t145, %t165
  %t167 = load %wrap, ptr %w.slot106
  %t168 = alloca %wrap
  store %wrap %t167, ptr %t168
  %t169 = getelementptr inbounds %wrap, ptr %t168, i32 0, i32 0
  %t170 = load %holder, ptr %t169
  %t171 = alloca %holder
  store %holder %t170, ptr %t171
  %t172 = getelementptr inbounds %holder, ptr %t171, i32 0, i32 0
  %t173 = load ptr, ptr %t172
  %t174 = load i64, ptr %t173
  %t175 = zext i32 1 to i64
  %t176 = icmp ult i64 %t175, %t174
  br i1 %t176, label %bounds.ok16, label %bounds.fail16
bounds.fail16:
  %t177 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t177)
  unreachable
bounds.ok16:
  %t178 = getelementptr inbounds i8, ptr %t173, i64 8
  %t179 = mul i32 1, 4
  %t180 = getelementptr i8, ptr %t178, i32 %t179
  %t181 = load i32, ptr %t180
  %t182 = add i32 %t166, %t181
  %t183 = load i1, ptr %w.owned106
  br i1 %t183, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t184 = load %wrap, ptr %w.slot106
  %t185 = alloca %wrap
  store %wrap %t184, ptr %t185
  %t186 = getelementptr inbounds %wrap, ptr %t185, i32 0, i32 0
  %t187 = load %holder, ptr %t186
  %t188 = alloca %holder
  store %holder %t187, ptr %t188
  %t189 = getelementptr inbounds %holder, ptr %t188, i32 0, i32 0
  %t190 = load ptr, ptr %t189
  %t191 = load i64, ptr %t190
  call void @free(ptr %t190)
  %t192 = getelementptr inbounds %holder, ptr %t188, i32 0, i32 1
  %t193 = load ptr, ptr %t192
  %t194 = load i64, ptr %t193
  %t195 = alloca i64
  store i64 0, ptr %t195
  br label %array.drop.cond18
array.drop.cond18:
  %t196 = load i64, ptr %t195
  %t197 = icmp ult i64 %t196, %t194
  br i1 %t197, label %array.drop.body18, label %array.drop.end18
array.drop.body18:
  %t198 = trunc i64 %t196 to i32
  %t199 = getelementptr inbounds i8, ptr %t193, i64 8
  %t200 = mul i32 %t198, 8
  %t201 = getelementptr i8, ptr %t199, i32 %t200
  %t202 = load ptr, ptr %t201
  %t203 = load i64, ptr %t202
  call void @free(ptr %t202)
  %t204 = add i64 %t196, 1
  store i64 %t204, ptr %t195
  br label %array.drop.cond18
array.drop.end18:
  call void @free(ptr %t193)
  br label %drop.local.end17
drop.local.end17:
  %t205 = load i1, ptr %h.owned36
  br i1 %t205, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t206 = load %holder, ptr %h.slot36
  %t207 = alloca %holder
  store %holder %t206, ptr %t207
  %t208 = getelementptr inbounds %holder, ptr %t207, i32 0, i32 0
  %t209 = load ptr, ptr %t208
  %t210 = load i64, ptr %t209
  call void @free(ptr %t209)
  %t211 = getelementptr inbounds %holder, ptr %t207, i32 0, i32 1
  %t212 = load ptr, ptr %t211
  %t213 = load i64, ptr %t212
  %t214 = alloca i64
  store i64 0, ptr %t214
  br label %array.drop.cond20
array.drop.cond20:
  %t215 = load i64, ptr %t214
  %t216 = icmp ult i64 %t215, %t213
  br i1 %t216, label %array.drop.body20, label %array.drop.end20
array.drop.body20:
  %t217 = trunc i64 %t215 to i32
  %t218 = getelementptr inbounds i8, ptr %t212, i64 8
  %t219 = mul i32 %t217, 8
  %t220 = getelementptr i8, ptr %t218, i32 %t219
  %t221 = load ptr, ptr %t220
  %t222 = load i64, ptr %t221
  call void @free(ptr %t221)
  %t223 = add i64 %t215, 1
  store i64 %t223, ptr %t214
  br label %array.drop.cond20
array.drop.end20:
  call void @free(ptr %t212)
  br label %drop.local.end19
drop.local.end19:
  ret i32 %t182
}

