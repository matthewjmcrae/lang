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
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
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
  store i32 1, ptr %t5
  %t6 = mul i32 1, 4
  %t7 = getelementptr i8, ptr %t3, i32 %t6
  store i32 2, ptr %t7
  %t8 = mul i32 2, 4
  %t9 = getelementptr i8, ptr %t3, i32 %t8
  store i32 3, ptr %t9
  %a.slot10 = alloca ptr
  %a.owned10 = alloca i1
  store ptr %t0, ptr %a.slot10
  store i1 true, ptr %a.owned10
  %t11 = load ptr, ptr %a.slot10
  %t12 = load i64, ptr %t11
  %t13 = zext i32 1 to i64
  %t14 = icmp ult i64 %t13, %t12
  br i1 %t14, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
bounds.ok1:
  %t16 = getelementptr inbounds i8, ptr %t11, i64 8
  %t17 = mul i32 1, 4
  %t18 = getelementptr i8, ptr %t16, i32 %t17
  %t19 = load ptr, ptr %a.slot10
  %t20 = load i64, ptr %t19
  %t21 = zext i32 1 to i64
  %t22 = icmp ult i64 %t21, %t20
  br i1 %t22, label %bounds.ok2, label %bounds.fail2
bounds.fail2:
  %t23 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
bounds.ok2:
  %t24 = getelementptr inbounds i8, ptr %t19, i64 8
  %t25 = mul i32 1, 4
  %t26 = getelementptr i8, ptr %t24, i32 %t25
  %t27 = load i32, ptr %t26
  %t28 = add i32 %t27, 1
  store i32 %t28, ptr %t18
  %t29 = load ptr, ptr %a.slot10
  %t30 = load i64, ptr %t29
  %t31 = zext i32 1 to i64
  %t32 = icmp ult i64 %t31, %t30
  br i1 %t32, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
bounds.ok3:
  %t34 = getelementptr inbounds i8, ptr %t29, i64 8
  %t35 = mul i32 1, 4
  %t36 = getelementptr i8, ptr %t34, i32 %t35
  %t37 = load i32, ptr %t36
  call void @noria_print_int(i32 %t37)
  call i32 @putchar(i32 10)
  %t38 = call ptr @malloc(i64 16)
  %t39 = icmp ne ptr %t38, null
  br i1 %t39, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t40 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t40)
  unreachable
alloc.ok4:
  store i64 2, ptr %t38
  %t41 = getelementptr inbounds i8, ptr %t38, i64 8
  %t42 = mul i32 0, 4
  %t43 = getelementptr i8, ptr %t41, i32 %t42
  store i32 1, ptr %t43
  %t44 = mul i32 1, 4
  %t45 = getelementptr i8, ptr %t41, i32 %t44
  store i32 2, ptr %t45
  %t46 = call ptr @malloc(i64 16)
  %t47 = icmp ne ptr %t46, null
  br i1 %t47, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t48 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t48)
  unreachable
alloc.ok5:
  store i64 2, ptr %t46
  %t49 = getelementptr inbounds i8, ptr %t46, i64 8
  %t50 = mul i32 0, 4
  %t51 = getelementptr i8, ptr %t49, i32 %t50
  store i32 3, ptr %t51
  %t52 = mul i32 1, 4
  %t53 = getelementptr i8, ptr %t49, i32 %t52
  store i32 4, ptr %t53
  %t54 = call ptr @malloc(i64 24)
  %t55 = icmp ne ptr %t54, null
  br i1 %t55, label %alloc.ok6, label %alloc.fail6
alloc.fail6:
  %t56 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t56)
  unreachable
alloc.ok6:
  store i64 2, ptr %t54
  %t57 = getelementptr inbounds i8, ptr %t54, i64 8
  %t58 = mul i32 0, 8
  %t59 = getelementptr i8, ptr %t57, i32 %t58
  store ptr %t38, ptr %t59
  %t60 = mul i32 1, 8
  %t61 = getelementptr i8, ptr %t57, i32 %t60
  store ptr %t46, ptr %t61
  %m.slot62 = alloca ptr
  %m.owned62 = alloca i1
  store ptr %t54, ptr %m.slot62
  store i1 true, ptr %m.owned62
  %t63 = load ptr, ptr %m.slot62
  %t64 = load i64, ptr %t63
  %t65 = zext i32 0 to i64
  %t66 = icmp ult i64 %t65, %t64
  br i1 %t66, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t67 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t67)
  unreachable
bounds.ok7:
  %t68 = getelementptr inbounds i8, ptr %t63, i64 8
  %t69 = mul i32 0, 8
  %t70 = getelementptr i8, ptr %t68, i32 %t69
  %t71 = load ptr, ptr %t70
  %t72 = load i64, ptr %t71
  %t73 = zext i32 1 to i64
  %t74 = icmp ult i64 %t73, %t72
  br i1 %t74, label %bounds.ok8, label %bounds.fail8
bounds.fail8:
  %t75 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t75)
  unreachable
bounds.ok8:
  %t76 = getelementptr inbounds i8, ptr %t71, i64 8
  %t77 = mul i32 1, 4
  %t78 = getelementptr i8, ptr %t76, i32 %t77
  store i32 99, ptr %t78
  %t79 = load ptr, ptr %m.slot62
  %t80 = load i64, ptr %t79
  %t81 = zext i32 0 to i64
  %t82 = icmp ult i64 %t81, %t80
  br i1 %t82, label %bounds.ok9, label %bounds.fail9
bounds.fail9:
  %t83 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t83)
  unreachable
bounds.ok9:
  %t84 = getelementptr inbounds i8, ptr %t79, i64 8
  %t85 = mul i32 0, 8
  %t86 = getelementptr i8, ptr %t84, i32 %t85
  %t87 = load ptr, ptr %t86
  %t88 = load i64, ptr %t87
  %t89 = zext i32 1 to i64
  %t90 = icmp ult i64 %t89, %t88
  br i1 %t90, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t91 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t91)
  unreachable
bounds.ok10:
  %t92 = getelementptr inbounds i8, ptr %t87, i64 8
  %t93 = mul i32 1, 4
  %t94 = getelementptr i8, ptr %t92, i32 %t93
  %t95 = load i32, ptr %t94
  call void @noria_print_int(i32 %t95)
  call i32 @putchar(i32 10)
  %t96 = load i1, ptr %m.owned62
  br i1 %t96, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t97 = load ptr, ptr %m.slot62
  %t98 = load i64, ptr %t97
  %t99 = alloca i64
  store i64 0, ptr %t99
  br label %array.drop.cond12
array.drop.cond12:
  %t100 = load i64, ptr %t99
  %t101 = icmp ult i64 %t100, %t98
  br i1 %t101, label %array.drop.body12, label %array.drop.end12
array.drop.body12:
  %t102 = trunc i64 %t100 to i32
  %t103 = getelementptr inbounds i8, ptr %t97, i64 8
  %t104 = mul i32 %t102, 8
  %t105 = getelementptr i8, ptr %t103, i32 %t104
  %t106 = load ptr, ptr %t105
  %t107 = load i64, ptr %t106
  call void @free(ptr %t106)
  %t108 = add i64 %t100, 1
  store i64 %t108, ptr %t99
  br label %array.drop.cond12
array.drop.end12:
  call void @free(ptr %t97)
  br label %drop.local.end11
drop.local.end11:
  %t109 = load i1, ptr %a.owned10
  br i1 %t109, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t110 = load ptr, ptr %a.slot10
  %t111 = load i64, ptr %t110
  call void @free(ptr %t110)
  br label %drop.local.end13
drop.local.end13:
  ret i32 0
}

