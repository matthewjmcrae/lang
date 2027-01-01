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

%payload = type { i1, double, ptr, ptr }
%wrapper = type { %payload }
%box$s.str = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.8 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.9 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.12 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.13 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %values.slot0 = alloca ptr
  %values.owned0 = alloca i1
  %t1 = call ptr @malloc(i64 8)
  %t2 = icmp ne ptr %t1, null
  br i1 %t2, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t3 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3)
  unreachable
alloc.ok0:
  store i64 0, ptr %t1
  store ptr %t1, ptr %values.slot0
  store i1 true, ptr %values.owned0
  %nested.slot4 = alloca ptr
  %nested.owned4 = alloca i1
  %t5 = call ptr @malloc(i64 8)
  %t6 = icmp ne ptr %t5, null
  br i1 %t6, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t7 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
alloc.ok1:
  store i64 0, ptr %t5
  store ptr %t5, ptr %nested.slot4
  store i1 true, ptr %nested.owned4
  %s.slot8 = alloca ptr
  %s.owned8 = alloca i1
  %t9 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.2, i32 0, i32 1
  store ptr %t9, ptr %s.slot8
  store i1 true, ptr %s.owned8
  %payload.slot10 = alloca %payload
  %payload.owned10 = alloca i1
  %t11 = alloca %payload
  %t12 = getelementptr inbounds %payload, ptr %t11, i32 0, i32 0
  store i1 false, ptr %t12
  %t13 = getelementptr inbounds %payload, ptr %t11, i32 0, i32 1
  store double 0.0, ptr %t13
  %t14 = getelementptr inbounds %payload, ptr %t11, i32 0, i32 2
  %t15 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  store ptr %t15, ptr %t14
  %t16 = getelementptr inbounds %payload, ptr %t11, i32 0, i32 3
  %t17 = call ptr @malloc(i64 8)
  %t18 = icmp ne ptr %t17, null
  br i1 %t18, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t19 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
alloc.ok2:
  store i64 0, ptr %t17
  store ptr %t17, ptr %t16
  %t20 = load %payload, ptr %t11
  store %payload %t20, ptr %payload.slot10
  store i1 true, ptr %payload.owned10
  %wrapper.slot21 = alloca %wrapper
  %wrapper.owned21 = alloca i1
  %t22 = alloca %wrapper
  %t23 = getelementptr inbounds %wrapper, ptr %t22, i32 0, i32 0
  %t24 = getelementptr inbounds %payload, ptr %t23, i32 0, i32 0
  store i1 false, ptr %t24
  %t25 = getelementptr inbounds %payload, ptr %t23, i32 0, i32 1
  store double 0.0, ptr %t25
  %t26 = getelementptr inbounds %payload, ptr %t23, i32 0, i32 2
  %t27 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.5, i32 0, i32 1
  store ptr %t27, ptr %t26
  %t28 = getelementptr inbounds %payload, ptr %t23, i32 0, i32 3
  %t29 = call ptr @malloc(i64 8)
  %t30 = icmp ne ptr %t29, null
  br i1 %t30, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t31 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t31)
  unreachable
alloc.ok3:
  store i64 0, ptr %t29
  store ptr %t29, ptr %t28
  %t32 = load %wrapper, ptr %t22
  store %wrapper %t32, ptr %wrapper.slot21
  store i1 true, ptr %wrapper.owned21
  %boxed.slot33 = alloca %box$s.str
  %boxed.owned33 = alloca i1
  %t34 = alloca %box$s.str
  %t35 = getelementptr inbounds %box$s.str, ptr %t34, i32 0, i32 0
  %t36 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.7, i32 0, i32 1
  store ptr %t36, ptr %t35
  %t37 = load %box$s.str, ptr %t34
  store %box$s.str %t37, ptr %boxed.slot33
  store i1 true, ptr %boxed.owned33
  %t38 = load ptr, ptr %values.slot0
  %t39 = load i64, ptr %t38
  %t40 = trunc i64 %t39 to i32
  %t41 = icmp ne i32 %t40, 0
  br i1 %t41, label %if.then4, label %if.else4
if.then4:
  %t42 = load i1, ptr %boxed.owned33
  br i1 %t42, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t43 = load %box$s.str, ptr %boxed.slot33
  %t44 = alloca %box$s.str
  store %box$s.str %t43, ptr %t44
  %t45 = getelementptr inbounds %box$s.str, ptr %t44, i32 0, i32 0
  %t46 = load ptr, ptr %t45
  call void @__noria.rt.drop_str(ptr %t46)
  br label %drop.local.end5
drop.local.end5:
  %t47 = load i1, ptr %payload.owned10
  br i1 %t47, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t48 = load %payload, ptr %payload.slot10
  %t49 = alloca %payload
  store %payload %t48, ptr %t49
  %t50 = getelementptr inbounds %payload, ptr %t49, i32 0, i32 2
  %t51 = load ptr, ptr %t50
  call void @__noria.rt.drop_str(ptr %t51)
  %t52 = getelementptr inbounds %payload, ptr %t49, i32 0, i32 3
  %t53 = load ptr, ptr %t52
  %t54 = load i64, ptr %t53
  call void @free(ptr %t53)
  br label %drop.local.end6
drop.local.end6:
  %t55 = load i1, ptr %values.owned0
  br i1 %t55, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t56 = load ptr, ptr %values.slot0
  %t57 = load i64, ptr %t56
  call void @free(ptr %t56)
  br label %drop.local.end7
drop.local.end7:
  %t58 = load i1, ptr %wrapper.owned21
  br i1 %t58, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t59 = load %wrapper, ptr %wrapper.slot21
  %t60 = alloca %wrapper
  store %wrapper %t59, ptr %t60
  %t61 = getelementptr inbounds %wrapper, ptr %t60, i32 0, i32 0
  %t62 = load %payload, ptr %t61
  %t63 = alloca %payload
  store %payload %t62, ptr %t63
  %t64 = getelementptr inbounds %payload, ptr %t63, i32 0, i32 2
  %t65 = load ptr, ptr %t64
  call void @__noria.rt.drop_str(ptr %t65)
  %t66 = getelementptr inbounds %payload, ptr %t63, i32 0, i32 3
  %t67 = load ptr, ptr %t66
  %t68 = load i64, ptr %t67
  call void @free(ptr %t67)
  br label %drop.local.end8
drop.local.end8:
  %t69 = load i1, ptr %nested.owned4
  br i1 %t69, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t70 = load ptr, ptr %nested.slot4
  %t71 = load i64, ptr %t70
  %t72 = alloca i64
  store i64 0, ptr %t72
  br label %array.drop.cond10
array.drop.cond10:
  %t73 = load i64, ptr %t72
  %t74 = icmp ult i64 %t73, %t71
  br i1 %t74, label %array.drop.body10, label %array.drop.end10
array.drop.body10:
  %t75 = trunc i64 %t73 to i32
  %t76 = getelementptr inbounds i8, ptr %t70, i64 8
  %t77 = mul i32 %t75, 8
  %t78 = getelementptr i8, ptr %t76, i32 %t77
  %t79 = load ptr, ptr %t78
  %t80 = load i64, ptr %t79
  call void @free(ptr %t79)
  %t81 = add i64 %t73, 1
  store i64 %t81, ptr %t72
  br label %array.drop.cond10
array.drop.end10:
  call void @free(ptr %t70)
  br label %drop.local.end9
drop.local.end9:
  %t82 = load i1, ptr %s.owned8
  br i1 %t82, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t83 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t83)
  br label %drop.local.end11
drop.local.end11:
  ret i32 1
if.else4:
  br label %if.end4
if.end4:
  %t84 = load ptr, ptr %nested.slot4
  %t85 = load i64, ptr %t84
  %t86 = trunc i64 %t85 to i32
  %t87 = icmp ne i32 %t86, 0
  br i1 %t87, label %if.then12, label %if.else12
if.then12:
  %t88 = load i1, ptr %boxed.owned33
  br i1 %t88, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t89 = load %box$s.str, ptr %boxed.slot33
  %t90 = alloca %box$s.str
  store %box$s.str %t89, ptr %t90
  %t91 = getelementptr inbounds %box$s.str, ptr %t90, i32 0, i32 0
  %t92 = load ptr, ptr %t91
  call void @__noria.rt.drop_str(ptr %t92)
  br label %drop.local.end13
drop.local.end13:
  %t93 = load i1, ptr %payload.owned10
  br i1 %t93, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t94 = load %payload, ptr %payload.slot10
  %t95 = alloca %payload
  store %payload %t94, ptr %t95
  %t96 = getelementptr inbounds %payload, ptr %t95, i32 0, i32 2
  %t97 = load ptr, ptr %t96
  call void @__noria.rt.drop_str(ptr %t97)
  %t98 = getelementptr inbounds %payload, ptr %t95, i32 0, i32 3
  %t99 = load ptr, ptr %t98
  %t100 = load i64, ptr %t99
  call void @free(ptr %t99)
  br label %drop.local.end14
drop.local.end14:
  %t101 = load i1, ptr %values.owned0
  br i1 %t101, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t102 = load ptr, ptr %values.slot0
  %t103 = load i64, ptr %t102
  call void @free(ptr %t102)
  br label %drop.local.end15
drop.local.end15:
  %t104 = load i1, ptr %wrapper.owned21
  br i1 %t104, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t105 = load %wrapper, ptr %wrapper.slot21
  %t106 = alloca %wrapper
  store %wrapper %t105, ptr %t106
  %t107 = getelementptr inbounds %wrapper, ptr %t106, i32 0, i32 0
  %t108 = load %payload, ptr %t107
  %t109 = alloca %payload
  store %payload %t108, ptr %t109
  %t110 = getelementptr inbounds %payload, ptr %t109, i32 0, i32 2
  %t111 = load ptr, ptr %t110
  call void @__noria.rt.drop_str(ptr %t111)
  %t112 = getelementptr inbounds %payload, ptr %t109, i32 0, i32 3
  %t113 = load ptr, ptr %t112
  %t114 = load i64, ptr %t113
  call void @free(ptr %t113)
  br label %drop.local.end16
drop.local.end16:
  %t115 = load i1, ptr %nested.owned4
  br i1 %t115, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t116 = load ptr, ptr %nested.slot4
  %t117 = load i64, ptr %t116
  %t118 = alloca i64
  store i64 0, ptr %t118
  br label %array.drop.cond18
array.drop.cond18:
  %t119 = load i64, ptr %t118
  %t120 = icmp ult i64 %t119, %t117
  br i1 %t120, label %array.drop.body18, label %array.drop.end18
array.drop.body18:
  %t121 = trunc i64 %t119 to i32
  %t122 = getelementptr inbounds i8, ptr %t116, i64 8
  %t123 = mul i32 %t121, 8
  %t124 = getelementptr i8, ptr %t122, i32 %t123
  %t125 = load ptr, ptr %t124
  %t126 = load i64, ptr %t125
  call void @free(ptr %t125)
  %t127 = add i64 %t119, 1
  store i64 %t127, ptr %t118
  br label %array.drop.cond18
array.drop.end18:
  call void @free(ptr %t116)
  br label %drop.local.end17
drop.local.end17:
  %t128 = load i1, ptr %s.owned8
  br i1 %t128, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t129 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t129)
  br label %drop.local.end19
drop.local.end19:
  ret i32 2
if.else12:
  br label %if.end12
if.end12:
  %t130 = load ptr, ptr %s.slot8
  %t131 = call i64 @strlen(ptr %t130)
  %t132 = trunc i64 %t131 to i32
  %t133 = icmp ne i32 %t132, 0
  br i1 %t133, label %if.then20, label %if.else20
if.then20:
  %t134 = load i1, ptr %boxed.owned33
  br i1 %t134, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t135 = load %box$s.str, ptr %boxed.slot33
  %t136 = alloca %box$s.str
  store %box$s.str %t135, ptr %t136
  %t137 = getelementptr inbounds %box$s.str, ptr %t136, i32 0, i32 0
  %t138 = load ptr, ptr %t137
  call void @__noria.rt.drop_str(ptr %t138)
  br label %drop.local.end21
drop.local.end21:
  %t139 = load i1, ptr %payload.owned10
  br i1 %t139, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t140 = load %payload, ptr %payload.slot10
  %t141 = alloca %payload
  store %payload %t140, ptr %t141
  %t142 = getelementptr inbounds %payload, ptr %t141, i32 0, i32 2
  %t143 = load ptr, ptr %t142
  call void @__noria.rt.drop_str(ptr %t143)
  %t144 = getelementptr inbounds %payload, ptr %t141, i32 0, i32 3
  %t145 = load ptr, ptr %t144
  %t146 = load i64, ptr %t145
  call void @free(ptr %t145)
  br label %drop.local.end22
drop.local.end22:
  %t147 = load i1, ptr %values.owned0
  br i1 %t147, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t148 = load ptr, ptr %values.slot0
  %t149 = load i64, ptr %t148
  call void @free(ptr %t148)
  br label %drop.local.end23
drop.local.end23:
  %t150 = load i1, ptr %wrapper.owned21
  br i1 %t150, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t151 = load %wrapper, ptr %wrapper.slot21
  %t152 = alloca %wrapper
  store %wrapper %t151, ptr %t152
  %t153 = getelementptr inbounds %wrapper, ptr %t152, i32 0, i32 0
  %t154 = load %payload, ptr %t153
  %t155 = alloca %payload
  store %payload %t154, ptr %t155
  %t156 = getelementptr inbounds %payload, ptr %t155, i32 0, i32 2
  %t157 = load ptr, ptr %t156
  call void @__noria.rt.drop_str(ptr %t157)
  %t158 = getelementptr inbounds %payload, ptr %t155, i32 0, i32 3
  %t159 = load ptr, ptr %t158
  %t160 = load i64, ptr %t159
  call void @free(ptr %t159)
  br label %drop.local.end24
drop.local.end24:
  %t161 = load i1, ptr %nested.owned4
  br i1 %t161, label %drop.local.body25, label %drop.local.end25
drop.local.body25:
  %t162 = load ptr, ptr %nested.slot4
  %t163 = load i64, ptr %t162
  %t164 = alloca i64
  store i64 0, ptr %t164
  br label %array.drop.cond26
array.drop.cond26:
  %t165 = load i64, ptr %t164
  %t166 = icmp ult i64 %t165, %t163
  br i1 %t166, label %array.drop.body26, label %array.drop.end26
array.drop.body26:
  %t167 = trunc i64 %t165 to i32
  %t168 = getelementptr inbounds i8, ptr %t162, i64 8
  %t169 = mul i32 %t167, 8
  %t170 = getelementptr i8, ptr %t168, i32 %t169
  %t171 = load ptr, ptr %t170
  %t172 = load i64, ptr %t171
  call void @free(ptr %t171)
  %t173 = add i64 %t165, 1
  store i64 %t173, ptr %t164
  br label %array.drop.cond26
array.drop.end26:
  call void @free(ptr %t162)
  br label %drop.local.end25
drop.local.end25:
  %t174 = load i1, ptr %s.owned8
  br i1 %t174, label %drop.local.body27, label %drop.local.end27
drop.local.body27:
  %t175 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t175)
  br label %drop.local.end27
drop.local.end27:
  ret i32 3
if.else20:
  br label %if.end20
if.end20:
  %t176 = load ptr, ptr %s.slot8
  %t177 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.8, i32 0, i32 1
  %t179 = call i32 @strcmp(ptr %t176, ptr %t177)
  %t178 = icmp ne i32 %t179, 0
  br i1 %t178, label %if.then28, label %if.else28
if.then28:
  %t180 = load i1, ptr %boxed.owned33
  br i1 %t180, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t181 = load %box$s.str, ptr %boxed.slot33
  %t182 = alloca %box$s.str
  store %box$s.str %t181, ptr %t182
  %t183 = getelementptr inbounds %box$s.str, ptr %t182, i32 0, i32 0
  %t184 = load ptr, ptr %t183
  call void @__noria.rt.drop_str(ptr %t184)
  br label %drop.local.end29
drop.local.end29:
  %t185 = load i1, ptr %payload.owned10
  br i1 %t185, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t186 = load %payload, ptr %payload.slot10
  %t187 = alloca %payload
  store %payload %t186, ptr %t187
  %t188 = getelementptr inbounds %payload, ptr %t187, i32 0, i32 2
  %t189 = load ptr, ptr %t188
  call void @__noria.rt.drop_str(ptr %t189)
  %t190 = getelementptr inbounds %payload, ptr %t187, i32 0, i32 3
  %t191 = load ptr, ptr %t190
  %t192 = load i64, ptr %t191
  call void @free(ptr %t191)
  br label %drop.local.end30
drop.local.end30:
  %t193 = load i1, ptr %values.owned0
  br i1 %t193, label %drop.local.body31, label %drop.local.end31
drop.local.body31:
  %t194 = load ptr, ptr %values.slot0
  %t195 = load i64, ptr %t194
  call void @free(ptr %t194)
  br label %drop.local.end31
drop.local.end31:
  %t196 = load i1, ptr %wrapper.owned21
  br i1 %t196, label %drop.local.body32, label %drop.local.end32
drop.local.body32:
  %t197 = load %wrapper, ptr %wrapper.slot21
  %t198 = alloca %wrapper
  store %wrapper %t197, ptr %t198
  %t199 = getelementptr inbounds %wrapper, ptr %t198, i32 0, i32 0
  %t200 = load %payload, ptr %t199
  %t201 = alloca %payload
  store %payload %t200, ptr %t201
  %t202 = getelementptr inbounds %payload, ptr %t201, i32 0, i32 2
  %t203 = load ptr, ptr %t202
  call void @__noria.rt.drop_str(ptr %t203)
  %t204 = getelementptr inbounds %payload, ptr %t201, i32 0, i32 3
  %t205 = load ptr, ptr %t204
  %t206 = load i64, ptr %t205
  call void @free(ptr %t205)
  br label %drop.local.end32
drop.local.end32:
  %t207 = load i1, ptr %nested.owned4
  br i1 %t207, label %drop.local.body33, label %drop.local.end33
drop.local.body33:
  %t208 = load ptr, ptr %nested.slot4
  %t209 = load i64, ptr %t208
  %t210 = alloca i64
  store i64 0, ptr %t210
  br label %array.drop.cond34
array.drop.cond34:
  %t211 = load i64, ptr %t210
  %t212 = icmp ult i64 %t211, %t209
  br i1 %t212, label %array.drop.body34, label %array.drop.end34
array.drop.body34:
  %t213 = trunc i64 %t211 to i32
  %t214 = getelementptr inbounds i8, ptr %t208, i64 8
  %t215 = mul i32 %t213, 8
  %t216 = getelementptr i8, ptr %t214, i32 %t215
  %t217 = load ptr, ptr %t216
  %t218 = load i64, ptr %t217
  call void @free(ptr %t217)
  %t219 = add i64 %t211, 1
  store i64 %t219, ptr %t210
  br label %array.drop.cond34
array.drop.end34:
  call void @free(ptr %t208)
  br label %drop.local.end33
drop.local.end33:
  %t220 = load i1, ptr %s.owned8
  br i1 %t220, label %drop.local.body35, label %drop.local.end35
drop.local.body35:
  %t221 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t221)
  br label %drop.local.end35
drop.local.end35:
  ret i32 4
if.else28:
  br label %if.end28
if.end28:
  %t222 = load ptr, ptr %s.slot8
  %t223 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.9, i32 0, i32 1
  %t224 = call i64 @strlen(ptr %t222)
  %t225 = call i64 @strlen(ptr %t223)
  %t226 = add i64 %t224, %t225
  %t227 = add i64 %t226, 1
  %t228 = add i64 %t227, 4
  %t229 = call ptr @malloc(i64 %t228)
  %t230 = icmp ne ptr %t229, null
  br i1 %t230, label %alloc.ok37, label %alloc.fail37
alloc.fail37:
  %t231 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t231)
  unreachable
alloc.ok37:
  store i32 1, ptr %t229
  %t232 = getelementptr i8, ptr %t229, i64 4
  call ptr @strcpy(ptr %t232, ptr %t222)
  call ptr @strcat(ptr %t232, ptr %t223)
  %t233 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.11, i32 0, i32 1
  %t235 = call i32 @strcmp(ptr %t232, ptr %t233)
  %t234 = icmp ne i32 %t235, 0
  call void @__noria.rt.drop_str(ptr %t232)
  br i1 %t234, label %if.then36, label %if.else36
if.then36:
  %t236 = load i1, ptr %boxed.owned33
  br i1 %t236, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t237 = load %box$s.str, ptr %boxed.slot33
  %t238 = alloca %box$s.str
  store %box$s.str %t237, ptr %t238
  %t239 = getelementptr inbounds %box$s.str, ptr %t238, i32 0, i32 0
  %t240 = load ptr, ptr %t239
  call void @__noria.rt.drop_str(ptr %t240)
  br label %drop.local.end38
drop.local.end38:
  %t241 = load i1, ptr %payload.owned10
  br i1 %t241, label %drop.local.body39, label %drop.local.end39
drop.local.body39:
  %t242 = load %payload, ptr %payload.slot10
  %t243 = alloca %payload
  store %payload %t242, ptr %t243
  %t244 = getelementptr inbounds %payload, ptr %t243, i32 0, i32 2
  %t245 = load ptr, ptr %t244
  call void @__noria.rt.drop_str(ptr %t245)
  %t246 = getelementptr inbounds %payload, ptr %t243, i32 0, i32 3
  %t247 = load ptr, ptr %t246
  %t248 = load i64, ptr %t247
  call void @free(ptr %t247)
  br label %drop.local.end39
drop.local.end39:
  %t249 = load i1, ptr %values.owned0
  br i1 %t249, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t250 = load ptr, ptr %values.slot0
  %t251 = load i64, ptr %t250
  call void @free(ptr %t250)
  br label %drop.local.end40
drop.local.end40:
  %t252 = load i1, ptr %wrapper.owned21
  br i1 %t252, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t253 = load %wrapper, ptr %wrapper.slot21
  %t254 = alloca %wrapper
  store %wrapper %t253, ptr %t254
  %t255 = getelementptr inbounds %wrapper, ptr %t254, i32 0, i32 0
  %t256 = load %payload, ptr %t255
  %t257 = alloca %payload
  store %payload %t256, ptr %t257
  %t258 = getelementptr inbounds %payload, ptr %t257, i32 0, i32 2
  %t259 = load ptr, ptr %t258
  call void @__noria.rt.drop_str(ptr %t259)
  %t260 = getelementptr inbounds %payload, ptr %t257, i32 0, i32 3
  %t261 = load ptr, ptr %t260
  %t262 = load i64, ptr %t261
  call void @free(ptr %t261)
  br label %drop.local.end41
drop.local.end41:
  %t263 = load i1, ptr %nested.owned4
  br i1 %t263, label %drop.local.body42, label %drop.local.end42
drop.local.body42:
  %t264 = load ptr, ptr %nested.slot4
  %t265 = load i64, ptr %t264
  %t266 = alloca i64
  store i64 0, ptr %t266
  br label %array.drop.cond43
array.drop.cond43:
  %t267 = load i64, ptr %t266
  %t268 = icmp ult i64 %t267, %t265
  br i1 %t268, label %array.drop.body43, label %array.drop.end43
array.drop.body43:
  %t269 = trunc i64 %t267 to i32
  %t270 = getelementptr inbounds i8, ptr %t264, i64 8
  %t271 = mul i32 %t269, 8
  %t272 = getelementptr i8, ptr %t270, i32 %t271
  %t273 = load ptr, ptr %t272
  %t274 = load i64, ptr %t273
  call void @free(ptr %t273)
  %t275 = add i64 %t267, 1
  store i64 %t275, ptr %t266
  br label %array.drop.cond43
array.drop.end43:
  call void @free(ptr %t264)
  br label %drop.local.end42
drop.local.end42:
  %t276 = load i1, ptr %s.owned8
  br i1 %t276, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t277 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t277)
  br label %drop.local.end44
drop.local.end44:
  ret i32 5
if.else36:
  br label %if.end36
if.end36:
  %t278 = load %payload, ptr %payload.slot10
  %t279 = alloca %payload
  store %payload %t278, ptr %t279
  %t280 = getelementptr inbounds %payload, ptr %t279, i32 0, i32 0
  %t281 = load i1, ptr %t280
  br i1 %t281, label %if.then45, label %if.else45
if.then45:
  %t282 = load i1, ptr %boxed.owned33
  br i1 %t282, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t283 = load %box$s.str, ptr %boxed.slot33
  %t284 = alloca %box$s.str
  store %box$s.str %t283, ptr %t284
  %t285 = getelementptr inbounds %box$s.str, ptr %t284, i32 0, i32 0
  %t286 = load ptr, ptr %t285
  call void @__noria.rt.drop_str(ptr %t286)
  br label %drop.local.end46
drop.local.end46:
  %t287 = load i1, ptr %payload.owned10
  br i1 %t287, label %drop.local.body47, label %drop.local.end47
drop.local.body47:
  %t288 = load %payload, ptr %payload.slot10
  %t289 = alloca %payload
  store %payload %t288, ptr %t289
  %t290 = getelementptr inbounds %payload, ptr %t289, i32 0, i32 2
  %t291 = load ptr, ptr %t290
  call void @__noria.rt.drop_str(ptr %t291)
  %t292 = getelementptr inbounds %payload, ptr %t289, i32 0, i32 3
  %t293 = load ptr, ptr %t292
  %t294 = load i64, ptr %t293
  call void @free(ptr %t293)
  br label %drop.local.end47
drop.local.end47:
  %t295 = load i1, ptr %values.owned0
  br i1 %t295, label %drop.local.body48, label %drop.local.end48
drop.local.body48:
  %t296 = load ptr, ptr %values.slot0
  %t297 = load i64, ptr %t296
  call void @free(ptr %t296)
  br label %drop.local.end48
drop.local.end48:
  %t298 = load i1, ptr %wrapper.owned21
  br i1 %t298, label %drop.local.body49, label %drop.local.end49
drop.local.body49:
  %t299 = load %wrapper, ptr %wrapper.slot21
  %t300 = alloca %wrapper
  store %wrapper %t299, ptr %t300
  %t301 = getelementptr inbounds %wrapper, ptr %t300, i32 0, i32 0
  %t302 = load %payload, ptr %t301
  %t303 = alloca %payload
  store %payload %t302, ptr %t303
  %t304 = getelementptr inbounds %payload, ptr %t303, i32 0, i32 2
  %t305 = load ptr, ptr %t304
  call void @__noria.rt.drop_str(ptr %t305)
  %t306 = getelementptr inbounds %payload, ptr %t303, i32 0, i32 3
  %t307 = load ptr, ptr %t306
  %t308 = load i64, ptr %t307
  call void @free(ptr %t307)
  br label %drop.local.end49
drop.local.end49:
  %t309 = load i1, ptr %nested.owned4
  br i1 %t309, label %drop.local.body50, label %drop.local.end50
drop.local.body50:
  %t310 = load ptr, ptr %nested.slot4
  %t311 = load i64, ptr %t310
  %t312 = alloca i64
  store i64 0, ptr %t312
  br label %array.drop.cond51
array.drop.cond51:
  %t313 = load i64, ptr %t312
  %t314 = icmp ult i64 %t313, %t311
  br i1 %t314, label %array.drop.body51, label %array.drop.end51
array.drop.body51:
  %t315 = trunc i64 %t313 to i32
  %t316 = getelementptr inbounds i8, ptr %t310, i64 8
  %t317 = mul i32 %t315, 8
  %t318 = getelementptr i8, ptr %t316, i32 %t317
  %t319 = load ptr, ptr %t318
  %t320 = load i64, ptr %t319
  call void @free(ptr %t319)
  %t321 = add i64 %t313, 1
  store i64 %t321, ptr %t312
  br label %array.drop.cond51
array.drop.end51:
  call void @free(ptr %t310)
  br label %drop.local.end50
drop.local.end50:
  %t322 = load i1, ptr %s.owned8
  br i1 %t322, label %drop.local.body52, label %drop.local.end52
drop.local.body52:
  %t323 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t323)
  br label %drop.local.end52
drop.local.end52:
  ret i32 6
if.else45:
  br label %if.end45
if.end45:
  %t324 = load %payload, ptr %payload.slot10
  %t325 = alloca %payload
  store %payload %t324, ptr %t325
  %t326 = getelementptr inbounds %payload, ptr %t325, i32 0, i32 1
  %t327 = load double, ptr %t326
  %t328 = fcmp une double %t327, 0.0
  br i1 %t328, label %if.then53, label %if.else53
if.then53:
  %t329 = load i1, ptr %boxed.owned33
  br i1 %t329, label %drop.local.body54, label %drop.local.end54
drop.local.body54:
  %t330 = load %box$s.str, ptr %boxed.slot33
  %t331 = alloca %box$s.str
  store %box$s.str %t330, ptr %t331
  %t332 = getelementptr inbounds %box$s.str, ptr %t331, i32 0, i32 0
  %t333 = load ptr, ptr %t332
  call void @__noria.rt.drop_str(ptr %t333)
  br label %drop.local.end54
drop.local.end54:
  %t334 = load i1, ptr %payload.owned10
  br i1 %t334, label %drop.local.body55, label %drop.local.end55
drop.local.body55:
  %t335 = load %payload, ptr %payload.slot10
  %t336 = alloca %payload
  store %payload %t335, ptr %t336
  %t337 = getelementptr inbounds %payload, ptr %t336, i32 0, i32 2
  %t338 = load ptr, ptr %t337
  call void @__noria.rt.drop_str(ptr %t338)
  %t339 = getelementptr inbounds %payload, ptr %t336, i32 0, i32 3
  %t340 = load ptr, ptr %t339
  %t341 = load i64, ptr %t340
  call void @free(ptr %t340)
  br label %drop.local.end55
drop.local.end55:
  %t342 = load i1, ptr %values.owned0
  br i1 %t342, label %drop.local.body56, label %drop.local.end56
drop.local.body56:
  %t343 = load ptr, ptr %values.slot0
  %t344 = load i64, ptr %t343
  call void @free(ptr %t343)
  br label %drop.local.end56
drop.local.end56:
  %t345 = load i1, ptr %wrapper.owned21
  br i1 %t345, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t346 = load %wrapper, ptr %wrapper.slot21
  %t347 = alloca %wrapper
  store %wrapper %t346, ptr %t347
  %t348 = getelementptr inbounds %wrapper, ptr %t347, i32 0, i32 0
  %t349 = load %payload, ptr %t348
  %t350 = alloca %payload
  store %payload %t349, ptr %t350
  %t351 = getelementptr inbounds %payload, ptr %t350, i32 0, i32 2
  %t352 = load ptr, ptr %t351
  call void @__noria.rt.drop_str(ptr %t352)
  %t353 = getelementptr inbounds %payload, ptr %t350, i32 0, i32 3
  %t354 = load ptr, ptr %t353
  %t355 = load i64, ptr %t354
  call void @free(ptr %t354)
  br label %drop.local.end57
drop.local.end57:
  %t356 = load i1, ptr %nested.owned4
  br i1 %t356, label %drop.local.body58, label %drop.local.end58
drop.local.body58:
  %t357 = load ptr, ptr %nested.slot4
  %t358 = load i64, ptr %t357
  %t359 = alloca i64
  store i64 0, ptr %t359
  br label %array.drop.cond59
array.drop.cond59:
  %t360 = load i64, ptr %t359
  %t361 = icmp ult i64 %t360, %t358
  br i1 %t361, label %array.drop.body59, label %array.drop.end59
array.drop.body59:
  %t362 = trunc i64 %t360 to i32
  %t363 = getelementptr inbounds i8, ptr %t357, i64 8
  %t364 = mul i32 %t362, 8
  %t365 = getelementptr i8, ptr %t363, i32 %t364
  %t366 = load ptr, ptr %t365
  %t367 = load i64, ptr %t366
  call void @free(ptr %t366)
  %t368 = add i64 %t360, 1
  store i64 %t368, ptr %t359
  br label %array.drop.cond59
array.drop.end59:
  call void @free(ptr %t357)
  br label %drop.local.end58
drop.local.end58:
  %t369 = load i1, ptr %s.owned8
  br i1 %t369, label %drop.local.body60, label %drop.local.end60
drop.local.body60:
  %t370 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t370)
  br label %drop.local.end60
drop.local.end60:
  ret i32 7
if.else53:
  br label %if.end53
if.end53:
  %t371 = load %payload, ptr %payload.slot10
  %t372 = alloca %payload
  store %payload %t371, ptr %t372
  %t373 = getelementptr inbounds %payload, ptr %t372, i32 0, i32 2
  %t374 = load ptr, ptr %t373
  %t375 = call i64 @strlen(ptr %t374)
  %t376 = trunc i64 %t375 to i32
  %t377 = icmp ne i32 %t376, 0
  br i1 %t377, label %if.then61, label %if.else61
if.then61:
  %t378 = load i1, ptr %boxed.owned33
  br i1 %t378, label %drop.local.body62, label %drop.local.end62
drop.local.body62:
  %t379 = load %box$s.str, ptr %boxed.slot33
  %t380 = alloca %box$s.str
  store %box$s.str %t379, ptr %t380
  %t381 = getelementptr inbounds %box$s.str, ptr %t380, i32 0, i32 0
  %t382 = load ptr, ptr %t381
  call void @__noria.rt.drop_str(ptr %t382)
  br label %drop.local.end62
drop.local.end62:
  %t383 = load i1, ptr %payload.owned10
  br i1 %t383, label %drop.local.body63, label %drop.local.end63
drop.local.body63:
  %t384 = load %payload, ptr %payload.slot10
  %t385 = alloca %payload
  store %payload %t384, ptr %t385
  %t386 = getelementptr inbounds %payload, ptr %t385, i32 0, i32 2
  %t387 = load ptr, ptr %t386
  call void @__noria.rt.drop_str(ptr %t387)
  %t388 = getelementptr inbounds %payload, ptr %t385, i32 0, i32 3
  %t389 = load ptr, ptr %t388
  %t390 = load i64, ptr %t389
  call void @free(ptr %t389)
  br label %drop.local.end63
drop.local.end63:
  %t391 = load i1, ptr %values.owned0
  br i1 %t391, label %drop.local.body64, label %drop.local.end64
drop.local.body64:
  %t392 = load ptr, ptr %values.slot0
  %t393 = load i64, ptr %t392
  call void @free(ptr %t392)
  br label %drop.local.end64
drop.local.end64:
  %t394 = load i1, ptr %wrapper.owned21
  br i1 %t394, label %drop.local.body65, label %drop.local.end65
drop.local.body65:
  %t395 = load %wrapper, ptr %wrapper.slot21
  %t396 = alloca %wrapper
  store %wrapper %t395, ptr %t396
  %t397 = getelementptr inbounds %wrapper, ptr %t396, i32 0, i32 0
  %t398 = load %payload, ptr %t397
  %t399 = alloca %payload
  store %payload %t398, ptr %t399
  %t400 = getelementptr inbounds %payload, ptr %t399, i32 0, i32 2
  %t401 = load ptr, ptr %t400
  call void @__noria.rt.drop_str(ptr %t401)
  %t402 = getelementptr inbounds %payload, ptr %t399, i32 0, i32 3
  %t403 = load ptr, ptr %t402
  %t404 = load i64, ptr %t403
  call void @free(ptr %t403)
  br label %drop.local.end65
drop.local.end65:
  %t405 = load i1, ptr %nested.owned4
  br i1 %t405, label %drop.local.body66, label %drop.local.end66
drop.local.body66:
  %t406 = load ptr, ptr %nested.slot4
  %t407 = load i64, ptr %t406
  %t408 = alloca i64
  store i64 0, ptr %t408
  br label %array.drop.cond67
array.drop.cond67:
  %t409 = load i64, ptr %t408
  %t410 = icmp ult i64 %t409, %t407
  br i1 %t410, label %array.drop.body67, label %array.drop.end67
array.drop.body67:
  %t411 = trunc i64 %t409 to i32
  %t412 = getelementptr inbounds i8, ptr %t406, i64 8
  %t413 = mul i32 %t411, 8
  %t414 = getelementptr i8, ptr %t412, i32 %t413
  %t415 = load ptr, ptr %t414
  %t416 = load i64, ptr %t415
  call void @free(ptr %t415)
  %t417 = add i64 %t409, 1
  store i64 %t417, ptr %t408
  br label %array.drop.cond67
array.drop.end67:
  call void @free(ptr %t406)
  br label %drop.local.end66
drop.local.end66:
  %t418 = load i1, ptr %s.owned8
  br i1 %t418, label %drop.local.body68, label %drop.local.end68
drop.local.body68:
  %t419 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t419)
  br label %drop.local.end68
drop.local.end68:
  ret i32 8
if.else61:
  br label %if.end61
if.end61:
  %t420 = load %payload, ptr %payload.slot10
  %t421 = alloca %payload
  store %payload %t420, ptr %t421
  %t422 = getelementptr inbounds %payload, ptr %t421, i32 0, i32 3
  %t423 = load ptr, ptr %t422
  %t424 = load i64, ptr %t423
  %t425 = trunc i64 %t424 to i32
  %t426 = icmp ne i32 %t425, 0
  br i1 %t426, label %if.then69, label %if.else69
if.then69:
  %t427 = load i1, ptr %boxed.owned33
  br i1 %t427, label %drop.local.body70, label %drop.local.end70
drop.local.body70:
  %t428 = load %box$s.str, ptr %boxed.slot33
  %t429 = alloca %box$s.str
  store %box$s.str %t428, ptr %t429
  %t430 = getelementptr inbounds %box$s.str, ptr %t429, i32 0, i32 0
  %t431 = load ptr, ptr %t430
  call void @__noria.rt.drop_str(ptr %t431)
  br label %drop.local.end70
drop.local.end70:
  %t432 = load i1, ptr %payload.owned10
  br i1 %t432, label %drop.local.body71, label %drop.local.end71
drop.local.body71:
  %t433 = load %payload, ptr %payload.slot10
  %t434 = alloca %payload
  store %payload %t433, ptr %t434
  %t435 = getelementptr inbounds %payload, ptr %t434, i32 0, i32 2
  %t436 = load ptr, ptr %t435
  call void @__noria.rt.drop_str(ptr %t436)
  %t437 = getelementptr inbounds %payload, ptr %t434, i32 0, i32 3
  %t438 = load ptr, ptr %t437
  %t439 = load i64, ptr %t438
  call void @free(ptr %t438)
  br label %drop.local.end71
drop.local.end71:
  %t440 = load i1, ptr %values.owned0
  br i1 %t440, label %drop.local.body72, label %drop.local.end72
drop.local.body72:
  %t441 = load ptr, ptr %values.slot0
  %t442 = load i64, ptr %t441
  call void @free(ptr %t441)
  br label %drop.local.end72
drop.local.end72:
  %t443 = load i1, ptr %wrapper.owned21
  br i1 %t443, label %drop.local.body73, label %drop.local.end73
drop.local.body73:
  %t444 = load %wrapper, ptr %wrapper.slot21
  %t445 = alloca %wrapper
  store %wrapper %t444, ptr %t445
  %t446 = getelementptr inbounds %wrapper, ptr %t445, i32 0, i32 0
  %t447 = load %payload, ptr %t446
  %t448 = alloca %payload
  store %payload %t447, ptr %t448
  %t449 = getelementptr inbounds %payload, ptr %t448, i32 0, i32 2
  %t450 = load ptr, ptr %t449
  call void @__noria.rt.drop_str(ptr %t450)
  %t451 = getelementptr inbounds %payload, ptr %t448, i32 0, i32 3
  %t452 = load ptr, ptr %t451
  %t453 = load i64, ptr %t452
  call void @free(ptr %t452)
  br label %drop.local.end73
drop.local.end73:
  %t454 = load i1, ptr %nested.owned4
  br i1 %t454, label %drop.local.body74, label %drop.local.end74
drop.local.body74:
  %t455 = load ptr, ptr %nested.slot4
  %t456 = load i64, ptr %t455
  %t457 = alloca i64
  store i64 0, ptr %t457
  br label %array.drop.cond75
array.drop.cond75:
  %t458 = load i64, ptr %t457
  %t459 = icmp ult i64 %t458, %t456
  br i1 %t459, label %array.drop.body75, label %array.drop.end75
array.drop.body75:
  %t460 = trunc i64 %t458 to i32
  %t461 = getelementptr inbounds i8, ptr %t455, i64 8
  %t462 = mul i32 %t460, 8
  %t463 = getelementptr i8, ptr %t461, i32 %t462
  %t464 = load ptr, ptr %t463
  %t465 = load i64, ptr %t464
  call void @free(ptr %t464)
  %t466 = add i64 %t458, 1
  store i64 %t466, ptr %t457
  br label %array.drop.cond75
array.drop.end75:
  call void @free(ptr %t455)
  br label %drop.local.end74
drop.local.end74:
  %t467 = load i1, ptr %s.owned8
  br i1 %t467, label %drop.local.body76, label %drop.local.end76
drop.local.body76:
  %t468 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t468)
  br label %drop.local.end76
drop.local.end76:
  ret i32 9
if.else69:
  br label %if.end69
if.end69:
  %t469 = load %wrapper, ptr %wrapper.slot21
  %t470 = alloca %wrapper
  store %wrapper %t469, ptr %t470
  %t471 = getelementptr inbounds %wrapper, ptr %t470, i32 0, i32 0
  %t472 = load %payload, ptr %t471
  %t473 = alloca %payload
  store %payload %t472, ptr %t473
  %t474 = getelementptr inbounds %payload, ptr %t473, i32 0, i32 2
  %t475 = load ptr, ptr %t474
  %t476 = call i64 @strlen(ptr %t475)
  %t477 = trunc i64 %t476 to i32
  %t478 = icmp ne i32 %t477, 0
  br i1 %t478, label %if.then77, label %if.else77
if.then77:
  %t479 = load i1, ptr %boxed.owned33
  br i1 %t479, label %drop.local.body78, label %drop.local.end78
drop.local.body78:
  %t480 = load %box$s.str, ptr %boxed.slot33
  %t481 = alloca %box$s.str
  store %box$s.str %t480, ptr %t481
  %t482 = getelementptr inbounds %box$s.str, ptr %t481, i32 0, i32 0
  %t483 = load ptr, ptr %t482
  call void @__noria.rt.drop_str(ptr %t483)
  br label %drop.local.end78
drop.local.end78:
  %t484 = load i1, ptr %payload.owned10
  br i1 %t484, label %drop.local.body79, label %drop.local.end79
drop.local.body79:
  %t485 = load %payload, ptr %payload.slot10
  %t486 = alloca %payload
  store %payload %t485, ptr %t486
  %t487 = getelementptr inbounds %payload, ptr %t486, i32 0, i32 2
  %t488 = load ptr, ptr %t487
  call void @__noria.rt.drop_str(ptr %t488)
  %t489 = getelementptr inbounds %payload, ptr %t486, i32 0, i32 3
  %t490 = load ptr, ptr %t489
  %t491 = load i64, ptr %t490
  call void @free(ptr %t490)
  br label %drop.local.end79
drop.local.end79:
  %t492 = load i1, ptr %values.owned0
  br i1 %t492, label %drop.local.body80, label %drop.local.end80
drop.local.body80:
  %t493 = load ptr, ptr %values.slot0
  %t494 = load i64, ptr %t493
  call void @free(ptr %t493)
  br label %drop.local.end80
drop.local.end80:
  %t495 = load i1, ptr %wrapper.owned21
  br i1 %t495, label %drop.local.body81, label %drop.local.end81
drop.local.body81:
  %t496 = load %wrapper, ptr %wrapper.slot21
  %t497 = alloca %wrapper
  store %wrapper %t496, ptr %t497
  %t498 = getelementptr inbounds %wrapper, ptr %t497, i32 0, i32 0
  %t499 = load %payload, ptr %t498
  %t500 = alloca %payload
  store %payload %t499, ptr %t500
  %t501 = getelementptr inbounds %payload, ptr %t500, i32 0, i32 2
  %t502 = load ptr, ptr %t501
  call void @__noria.rt.drop_str(ptr %t502)
  %t503 = getelementptr inbounds %payload, ptr %t500, i32 0, i32 3
  %t504 = load ptr, ptr %t503
  %t505 = load i64, ptr %t504
  call void @free(ptr %t504)
  br label %drop.local.end81
drop.local.end81:
  %t506 = load i1, ptr %nested.owned4
  br i1 %t506, label %drop.local.body82, label %drop.local.end82
drop.local.body82:
  %t507 = load ptr, ptr %nested.slot4
  %t508 = load i64, ptr %t507
  %t509 = alloca i64
  store i64 0, ptr %t509
  br label %array.drop.cond83
array.drop.cond83:
  %t510 = load i64, ptr %t509
  %t511 = icmp ult i64 %t510, %t508
  br i1 %t511, label %array.drop.body83, label %array.drop.end83
array.drop.body83:
  %t512 = trunc i64 %t510 to i32
  %t513 = getelementptr inbounds i8, ptr %t507, i64 8
  %t514 = mul i32 %t512, 8
  %t515 = getelementptr i8, ptr %t513, i32 %t514
  %t516 = load ptr, ptr %t515
  %t517 = load i64, ptr %t516
  call void @free(ptr %t516)
  %t518 = add i64 %t510, 1
  store i64 %t518, ptr %t509
  br label %array.drop.cond83
array.drop.end83:
  call void @free(ptr %t507)
  br label %drop.local.end82
drop.local.end82:
  %t519 = load i1, ptr %s.owned8
  br i1 %t519, label %drop.local.body84, label %drop.local.end84
drop.local.body84:
  %t520 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t520)
  br label %drop.local.end84
drop.local.end84:
  ret i32 10
if.else77:
  br label %if.end77
if.end77:
  %t521 = load %wrapper, ptr %wrapper.slot21
  %t522 = alloca %wrapper
  store %wrapper %t521, ptr %t522
  %t523 = getelementptr inbounds %wrapper, ptr %t522, i32 0, i32 0
  %t524 = load %payload, ptr %t523
  %t525 = alloca %payload
  store %payload %t524, ptr %t525
  %t526 = getelementptr inbounds %payload, ptr %t525, i32 0, i32 3
  %t527 = load ptr, ptr %t526
  %t528 = load i64, ptr %t527
  %t529 = trunc i64 %t528 to i32
  %t530 = icmp ne i32 %t529, 0
  br i1 %t530, label %if.then85, label %if.else85
if.then85:
  %t531 = load i1, ptr %boxed.owned33
  br i1 %t531, label %drop.local.body86, label %drop.local.end86
drop.local.body86:
  %t532 = load %box$s.str, ptr %boxed.slot33
  %t533 = alloca %box$s.str
  store %box$s.str %t532, ptr %t533
  %t534 = getelementptr inbounds %box$s.str, ptr %t533, i32 0, i32 0
  %t535 = load ptr, ptr %t534
  call void @__noria.rt.drop_str(ptr %t535)
  br label %drop.local.end86
drop.local.end86:
  %t536 = load i1, ptr %payload.owned10
  br i1 %t536, label %drop.local.body87, label %drop.local.end87
drop.local.body87:
  %t537 = load %payload, ptr %payload.slot10
  %t538 = alloca %payload
  store %payload %t537, ptr %t538
  %t539 = getelementptr inbounds %payload, ptr %t538, i32 0, i32 2
  %t540 = load ptr, ptr %t539
  call void @__noria.rt.drop_str(ptr %t540)
  %t541 = getelementptr inbounds %payload, ptr %t538, i32 0, i32 3
  %t542 = load ptr, ptr %t541
  %t543 = load i64, ptr %t542
  call void @free(ptr %t542)
  br label %drop.local.end87
drop.local.end87:
  %t544 = load i1, ptr %values.owned0
  br i1 %t544, label %drop.local.body88, label %drop.local.end88
drop.local.body88:
  %t545 = load ptr, ptr %values.slot0
  %t546 = load i64, ptr %t545
  call void @free(ptr %t545)
  br label %drop.local.end88
drop.local.end88:
  %t547 = load i1, ptr %wrapper.owned21
  br i1 %t547, label %drop.local.body89, label %drop.local.end89
drop.local.body89:
  %t548 = load %wrapper, ptr %wrapper.slot21
  %t549 = alloca %wrapper
  store %wrapper %t548, ptr %t549
  %t550 = getelementptr inbounds %wrapper, ptr %t549, i32 0, i32 0
  %t551 = load %payload, ptr %t550
  %t552 = alloca %payload
  store %payload %t551, ptr %t552
  %t553 = getelementptr inbounds %payload, ptr %t552, i32 0, i32 2
  %t554 = load ptr, ptr %t553
  call void @__noria.rt.drop_str(ptr %t554)
  %t555 = getelementptr inbounds %payload, ptr %t552, i32 0, i32 3
  %t556 = load ptr, ptr %t555
  %t557 = load i64, ptr %t556
  call void @free(ptr %t556)
  br label %drop.local.end89
drop.local.end89:
  %t558 = load i1, ptr %nested.owned4
  br i1 %t558, label %drop.local.body90, label %drop.local.end90
drop.local.body90:
  %t559 = load ptr, ptr %nested.slot4
  %t560 = load i64, ptr %t559
  %t561 = alloca i64
  store i64 0, ptr %t561
  br label %array.drop.cond91
array.drop.cond91:
  %t562 = load i64, ptr %t561
  %t563 = icmp ult i64 %t562, %t560
  br i1 %t563, label %array.drop.body91, label %array.drop.end91
array.drop.body91:
  %t564 = trunc i64 %t562 to i32
  %t565 = getelementptr inbounds i8, ptr %t559, i64 8
  %t566 = mul i32 %t564, 8
  %t567 = getelementptr i8, ptr %t565, i32 %t566
  %t568 = load ptr, ptr %t567
  %t569 = load i64, ptr %t568
  call void @free(ptr %t568)
  %t570 = add i64 %t562, 1
  store i64 %t570, ptr %t561
  br label %array.drop.cond91
array.drop.end91:
  call void @free(ptr %t559)
  br label %drop.local.end90
drop.local.end90:
  %t571 = load i1, ptr %s.owned8
  br i1 %t571, label %drop.local.body92, label %drop.local.end92
drop.local.body92:
  %t572 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t572)
  br label %drop.local.end92
drop.local.end92:
  ret i32 11
if.else85:
  br label %if.end85
if.end85:
  %t573 = load %box$s.str, ptr %boxed.slot33
  %t574 = alloca %box$s.str
  store %box$s.str %t573, ptr %t574
  %t575 = getelementptr inbounds %box$s.str, ptr %t574, i32 0, i32 0
  %t576 = load ptr, ptr %t575
  %t577 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.12, i32 0, i32 1
  %t579 = call i32 @strcmp(ptr %t576, ptr %t577)
  %t578 = icmp ne i32 %t579, 0
  br i1 %t578, label %if.then93, label %if.else93
if.then93:
  %t580 = load i1, ptr %boxed.owned33
  br i1 %t580, label %drop.local.body94, label %drop.local.end94
drop.local.body94:
  %t581 = load %box$s.str, ptr %boxed.slot33
  %t582 = alloca %box$s.str
  store %box$s.str %t581, ptr %t582
  %t583 = getelementptr inbounds %box$s.str, ptr %t582, i32 0, i32 0
  %t584 = load ptr, ptr %t583
  call void @__noria.rt.drop_str(ptr %t584)
  br label %drop.local.end94
drop.local.end94:
  %t585 = load i1, ptr %payload.owned10
  br i1 %t585, label %drop.local.body95, label %drop.local.end95
drop.local.body95:
  %t586 = load %payload, ptr %payload.slot10
  %t587 = alloca %payload
  store %payload %t586, ptr %t587
  %t588 = getelementptr inbounds %payload, ptr %t587, i32 0, i32 2
  %t589 = load ptr, ptr %t588
  call void @__noria.rt.drop_str(ptr %t589)
  %t590 = getelementptr inbounds %payload, ptr %t587, i32 0, i32 3
  %t591 = load ptr, ptr %t590
  %t592 = load i64, ptr %t591
  call void @free(ptr %t591)
  br label %drop.local.end95
drop.local.end95:
  %t593 = load i1, ptr %values.owned0
  br i1 %t593, label %drop.local.body96, label %drop.local.end96
drop.local.body96:
  %t594 = load ptr, ptr %values.slot0
  %t595 = load i64, ptr %t594
  call void @free(ptr %t594)
  br label %drop.local.end96
drop.local.end96:
  %t596 = load i1, ptr %wrapper.owned21
  br i1 %t596, label %drop.local.body97, label %drop.local.end97
drop.local.body97:
  %t597 = load %wrapper, ptr %wrapper.slot21
  %t598 = alloca %wrapper
  store %wrapper %t597, ptr %t598
  %t599 = getelementptr inbounds %wrapper, ptr %t598, i32 0, i32 0
  %t600 = load %payload, ptr %t599
  %t601 = alloca %payload
  store %payload %t600, ptr %t601
  %t602 = getelementptr inbounds %payload, ptr %t601, i32 0, i32 2
  %t603 = load ptr, ptr %t602
  call void @__noria.rt.drop_str(ptr %t603)
  %t604 = getelementptr inbounds %payload, ptr %t601, i32 0, i32 3
  %t605 = load ptr, ptr %t604
  %t606 = load i64, ptr %t605
  call void @free(ptr %t605)
  br label %drop.local.end97
drop.local.end97:
  %t607 = load i1, ptr %nested.owned4
  br i1 %t607, label %drop.local.body98, label %drop.local.end98
drop.local.body98:
  %t608 = load ptr, ptr %nested.slot4
  %t609 = load i64, ptr %t608
  %t610 = alloca i64
  store i64 0, ptr %t610
  br label %array.drop.cond99
array.drop.cond99:
  %t611 = load i64, ptr %t610
  %t612 = icmp ult i64 %t611, %t609
  br i1 %t612, label %array.drop.body99, label %array.drop.end99
array.drop.body99:
  %t613 = trunc i64 %t611 to i32
  %t614 = getelementptr inbounds i8, ptr %t608, i64 8
  %t615 = mul i32 %t613, 8
  %t616 = getelementptr i8, ptr %t614, i32 %t615
  %t617 = load ptr, ptr %t616
  %t618 = load i64, ptr %t617
  call void @free(ptr %t617)
  %t619 = add i64 %t611, 1
  store i64 %t619, ptr %t610
  br label %array.drop.cond99
array.drop.end99:
  call void @free(ptr %t608)
  br label %drop.local.end98
drop.local.end98:
  %t620 = load i1, ptr %s.owned8
  br i1 %t620, label %drop.local.body100, label %drop.local.end100
drop.local.body100:
  %t621 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t621)
  br label %drop.local.end100
drop.local.end100:
  ret i32 12
if.else93:
  br label %if.end93
if.end93:
  %t622 = call ptr @malloc(i64 16)
  %t623 = icmp ne ptr %t622, null
  br i1 %t623, label %alloc.ok101, label %alloc.fail101
alloc.fail101:
  %t624 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t624)
  unreachable
alloc.ok101:
  store i64 2, ptr %t622
  %t625 = getelementptr inbounds i8, ptr %t622, i64 8
  %t626 = mul i32 0, 4
  %t627 = getelementptr i8, ptr %t625, i32 %t626
  store i32 7, ptr %t627
  %t628 = mul i32 1, 4
  %t629 = getelementptr i8, ptr %t625, i32 %t628
  store i32 8, ptr %t629
  %t630 = load i1, ptr %values.owned0
  br i1 %t630, label %drop.local.body102, label %drop.local.end102
drop.local.body102:
  %t631 = load ptr, ptr %values.slot0
  %t632 = load i64, ptr %t631
  call void @free(ptr %t631)
  br label %drop.local.end102
drop.local.end102:
  store ptr %t622, ptr %values.slot0
  store i1 true, ptr %values.owned0
  %t633 = load ptr, ptr %values.slot0
  %t634 = load i64, ptr %t633
  %t635 = zext i32 0 to i64
  %t636 = icmp ult i64 %t635, %t634
  br i1 %t636, label %bounds.ok104, label %bounds.fail104
bounds.fail104:
  %t637 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t637)
  unreachable
bounds.ok104:
  %t638 = getelementptr inbounds i8, ptr %t633, i64 8
  %t639 = mul i32 0, 4
  %t640 = getelementptr i8, ptr %t638, i32 %t639
  %t641 = load i32, ptr %t640
  %t642 = load ptr, ptr %values.slot0
  %t643 = load i64, ptr %t642
  %t644 = zext i32 1 to i64
  %t645 = icmp ult i64 %t644, %t643
  br i1 %t645, label %bounds.ok105, label %bounds.fail105
bounds.fail105:
  %t646 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t646)
  unreachable
bounds.ok105:
  %t647 = getelementptr inbounds i8, ptr %t642, i64 8
  %t648 = mul i32 1, 4
  %t649 = getelementptr i8, ptr %t647, i32 %t648
  %t650 = load i32, ptr %t649
  %t651 = add i32 %t641, %t650
  %t652 = icmp ne i32 %t651, 15
  br i1 %t652, label %if.then103, label %if.else103
if.then103:
  %t653 = load i1, ptr %boxed.owned33
  br i1 %t653, label %drop.local.body106, label %drop.local.end106
drop.local.body106:
  %t654 = load %box$s.str, ptr %boxed.slot33
  %t655 = alloca %box$s.str
  store %box$s.str %t654, ptr %t655
  %t656 = getelementptr inbounds %box$s.str, ptr %t655, i32 0, i32 0
  %t657 = load ptr, ptr %t656
  call void @__noria.rt.drop_str(ptr %t657)
  br label %drop.local.end106
drop.local.end106:
  %t658 = load i1, ptr %payload.owned10
  br i1 %t658, label %drop.local.body107, label %drop.local.end107
drop.local.body107:
  %t659 = load %payload, ptr %payload.slot10
  %t660 = alloca %payload
  store %payload %t659, ptr %t660
  %t661 = getelementptr inbounds %payload, ptr %t660, i32 0, i32 2
  %t662 = load ptr, ptr %t661
  call void @__noria.rt.drop_str(ptr %t662)
  %t663 = getelementptr inbounds %payload, ptr %t660, i32 0, i32 3
  %t664 = load ptr, ptr %t663
  %t665 = load i64, ptr %t664
  call void @free(ptr %t664)
  br label %drop.local.end107
drop.local.end107:
  %t666 = load i1, ptr %values.owned0
  br i1 %t666, label %drop.local.body108, label %drop.local.end108
drop.local.body108:
  %t667 = load ptr, ptr %values.slot0
  %t668 = load i64, ptr %t667
  call void @free(ptr %t667)
  br label %drop.local.end108
drop.local.end108:
  %t669 = load i1, ptr %wrapper.owned21
  br i1 %t669, label %drop.local.body109, label %drop.local.end109
drop.local.body109:
  %t670 = load %wrapper, ptr %wrapper.slot21
  %t671 = alloca %wrapper
  store %wrapper %t670, ptr %t671
  %t672 = getelementptr inbounds %wrapper, ptr %t671, i32 0, i32 0
  %t673 = load %payload, ptr %t672
  %t674 = alloca %payload
  store %payload %t673, ptr %t674
  %t675 = getelementptr inbounds %payload, ptr %t674, i32 0, i32 2
  %t676 = load ptr, ptr %t675
  call void @__noria.rt.drop_str(ptr %t676)
  %t677 = getelementptr inbounds %payload, ptr %t674, i32 0, i32 3
  %t678 = load ptr, ptr %t677
  %t679 = load i64, ptr %t678
  call void @free(ptr %t678)
  br label %drop.local.end109
drop.local.end109:
  %t680 = load i1, ptr %nested.owned4
  br i1 %t680, label %drop.local.body110, label %drop.local.end110
drop.local.body110:
  %t681 = load ptr, ptr %nested.slot4
  %t682 = load i64, ptr %t681
  %t683 = alloca i64
  store i64 0, ptr %t683
  br label %array.drop.cond111
array.drop.cond111:
  %t684 = load i64, ptr %t683
  %t685 = icmp ult i64 %t684, %t682
  br i1 %t685, label %array.drop.body111, label %array.drop.end111
array.drop.body111:
  %t686 = trunc i64 %t684 to i32
  %t687 = getelementptr inbounds i8, ptr %t681, i64 8
  %t688 = mul i32 %t686, 8
  %t689 = getelementptr i8, ptr %t687, i32 %t688
  %t690 = load ptr, ptr %t689
  %t691 = load i64, ptr %t690
  call void @free(ptr %t690)
  %t692 = add i64 %t684, 1
  store i64 %t692, ptr %t683
  br label %array.drop.cond111
array.drop.end111:
  call void @free(ptr %t681)
  br label %drop.local.end110
drop.local.end110:
  %t693 = load i1, ptr %s.owned8
  br i1 %t693, label %drop.local.body112, label %drop.local.end112
drop.local.body112:
  %t694 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t694)
  br label %drop.local.end112
drop.local.end112:
  ret i32 13
if.else103:
  br label %if.end103
if.end103:
  %t695 = load i1, ptr %boxed.owned33
  br i1 %t695, label %drop.local.body113, label %drop.local.end113
drop.local.body113:
  %t696 = load %box$s.str, ptr %boxed.slot33
  %t697 = alloca %box$s.str
  store %box$s.str %t696, ptr %t697
  %t698 = getelementptr inbounds %box$s.str, ptr %t697, i32 0, i32 0
  %t699 = load ptr, ptr %t698
  call void @__noria.rt.drop_str(ptr %t699)
  br label %drop.local.end113
drop.local.end113:
  %t700 = load i1, ptr %payload.owned10
  br i1 %t700, label %drop.local.body114, label %drop.local.end114
drop.local.body114:
  %t701 = load %payload, ptr %payload.slot10
  %t702 = alloca %payload
  store %payload %t701, ptr %t702
  %t703 = getelementptr inbounds %payload, ptr %t702, i32 0, i32 2
  %t704 = load ptr, ptr %t703
  call void @__noria.rt.drop_str(ptr %t704)
  %t705 = getelementptr inbounds %payload, ptr %t702, i32 0, i32 3
  %t706 = load ptr, ptr %t705
  %t707 = load i64, ptr %t706
  call void @free(ptr %t706)
  br label %drop.local.end114
drop.local.end114:
  %t708 = load i1, ptr %values.owned0
  br i1 %t708, label %drop.local.body115, label %drop.local.end115
drop.local.body115:
  %t709 = load ptr, ptr %values.slot0
  %t710 = load i64, ptr %t709
  call void @free(ptr %t709)
  br label %drop.local.end115
drop.local.end115:
  %t711 = load i1, ptr %wrapper.owned21
  br i1 %t711, label %drop.local.body116, label %drop.local.end116
drop.local.body116:
  %t712 = load %wrapper, ptr %wrapper.slot21
  %t713 = alloca %wrapper
  store %wrapper %t712, ptr %t713
  %t714 = getelementptr inbounds %wrapper, ptr %t713, i32 0, i32 0
  %t715 = load %payload, ptr %t714
  %t716 = alloca %payload
  store %payload %t715, ptr %t716
  %t717 = getelementptr inbounds %payload, ptr %t716, i32 0, i32 2
  %t718 = load ptr, ptr %t717
  call void @__noria.rt.drop_str(ptr %t718)
  %t719 = getelementptr inbounds %payload, ptr %t716, i32 0, i32 3
  %t720 = load ptr, ptr %t719
  %t721 = load i64, ptr %t720
  call void @free(ptr %t720)
  br label %drop.local.end116
drop.local.end116:
  %t722 = load i1, ptr %nested.owned4
  br i1 %t722, label %drop.local.body117, label %drop.local.end117
drop.local.body117:
  %t723 = load ptr, ptr %nested.slot4
  %t724 = load i64, ptr %t723
  %t725 = alloca i64
  store i64 0, ptr %t725
  br label %array.drop.cond118
array.drop.cond118:
  %t726 = load i64, ptr %t725
  %t727 = icmp ult i64 %t726, %t724
  br i1 %t727, label %array.drop.body118, label %array.drop.end118
array.drop.body118:
  %t728 = trunc i64 %t726 to i32
  %t729 = getelementptr inbounds i8, ptr %t723, i64 8
  %t730 = mul i32 %t728, 8
  %t731 = getelementptr i8, ptr %t729, i32 %t730
  %t732 = load ptr, ptr %t731
  %t733 = load i64, ptr %t732
  call void @free(ptr %t732)
  %t734 = add i64 %t726, 1
  store i64 %t734, ptr %t725
  br label %array.drop.cond118
array.drop.end118:
  call void @free(ptr %t723)
  br label %drop.local.end117
drop.local.end117:
  %t735 = load i1, ptr %s.owned8
  br i1 %t735, label %drop.local.body119, label %drop.local.end119
drop.local.body119:
  %t736 = load ptr, ptr %s.slot8
  call void @__noria.rt.drop_str(ptr %t736)
  br label %drop.local.end119
drop.local.end119:
  ret i32 0
}

