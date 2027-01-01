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
define i32 @count_flags(ptr %flags.param) {
entry:
  %flags.owned = alloca i1
  %flags = alloca ptr
  store ptr %flags.param, ptr %flags
  store i1 false, ptr %flags.owned
  %t0 = load ptr, ptr %flags
  %t1 = load i64, ptr %t0
  %t2 = trunc i64 %t1 to i32
  %t3 = load i1, ptr %flags.owned
  br i1 %t3, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t4 = load ptr, ptr %flags
  %t5 = load i64, ptr %t4
  call void @free(ptr %t4)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t2
}

define ptr @empty_floats() {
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
  ret ptr %t0
}

define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 8)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 0, ptr %t0
  %values.slot3 = alloca ptr
  %values.owned3 = alloca i1
  store ptr %t0, ptr %values.slot3
  store i1 true, ptr %values.owned3
  %t4 = call ptr @malloc(i64 8)
  %t5 = icmp ne ptr %t4, null
  br i1 %t5, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t6 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t6)
  unreachable
alloc.ok1:
  store i64 0, ptr %t4
  %t7 = load i1, ptr %values.owned3
  br i1 %t7, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t8 = load ptr, ptr %values.slot3
  %t9 = load i64, ptr %t8
  call void @free(ptr %t8)
  br label %drop.local.end2
drop.local.end2:
  store ptr %t4, ptr %values.slot3
  store i1 true, ptr %values.owned3
  %t10 = call ptr @malloc(i64 8)
  %t11 = icmp ne ptr %t10, null
  br i1 %t11, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t12 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
alloc.ok3:
  store i64 0, ptr %t10
  %names.slot13 = alloca ptr
  %names.owned13 = alloca i1
  store ptr %t10, ptr %names.slot13
  store i1 true, ptr %names.owned13
  %t14 = alloca %holder
  %t15 = call ptr @malloc(i64 8)
  %t16 = icmp ne ptr %t15, null
  br i1 %t16, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t17 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
alloc.ok4:
  store i64 0, ptr %t15
  %t18 = getelementptr inbounds %holder, ptr %t14, i32 0, i32 0
  store ptr %t15, ptr %t18
  %t19 = load %holder, ptr %t14
  %holder.slot20 = alloca %holder
  %holder.owned20 = alloca i1
  store %holder %t19, ptr %holder.slot20
  store i1 true, ptr %holder.owned20
  %t21 = getelementptr inbounds %holder, ptr %holder.slot20, i32 0, i32 0
  %t22 = call ptr @malloc(i64 8)
  %t23 = icmp ne ptr %t22, null
  br i1 %t23, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t24 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t24)
  unreachable
alloc.ok5:
  store i64 0, ptr %t22
  %t25 = load ptr, ptr %t21
  %t26 = load i64, ptr %t25
  %t27 = alloca i64
  store i64 0, ptr %t27
  br label %array.drop.cond6
array.drop.cond6:
  %t28 = load i64, ptr %t27
  %t29 = icmp ult i64 %t28, %t26
  br i1 %t29, label %array.drop.body6, label %array.drop.end6
array.drop.body6:
  %t30 = trunc i64 %t28 to i32
  %t31 = getelementptr inbounds i8, ptr %t25, i64 8
  %t32 = mul i32 %t30, 8
  %t33 = getelementptr i8, ptr %t31, i32 %t32
  %t34 = load ptr, ptr %t33
  %t35 = load i64, ptr %t34
  call void @free(ptr %t34)
  %t36 = add i64 %t28, 1
  store i64 %t36, ptr %t27
  br label %array.drop.cond6
array.drop.end6:
  call void @free(ptr %t25)
  store ptr %t22, ptr %t21
  %t37 = load ptr, ptr %values.slot3
  %t38 = load i64, ptr %t37
  %t39 = trunc i64 %t38 to i32
  %t40 = load ptr, ptr %names.slot13
  %t41 = load i64, ptr %t40
  %t42 = trunc i64 %t41 to i32
  %t43 = add i32 %t39, %t42
  %t44 = call ptr @malloc(i64 8)
  %t45 = icmp ne ptr %t44, null
  br i1 %t45, label %alloc.ok7, label %alloc.fail7
alloc.fail7:
  %t46 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t46)
  unreachable
alloc.ok7:
  store i64 0, ptr %t44
  %t47 = call i32 @count_flags(ptr %t44)
  %t48 = load i64, ptr %t44
  call void @free(ptr %t44)
  %t49 = add i32 %t43, %t47
  %t50 = call ptr @empty_floats()
  %t51 = load i64, ptr %t50
  %t52 = trunc i64 %t51 to i32
  %t53 = load i64, ptr %t50
  call void @free(ptr %t50)
  %t54 = add i32 %t49, %t52
  %t55 = load %holder, ptr %holder.slot20
  %t56 = alloca %holder
  store %holder %t55, ptr %t56
  %t57 = getelementptr inbounds %holder, ptr %t56, i32 0, i32 0
  %t58 = load ptr, ptr %t57
  %t59 = load i64, ptr %t58
  %t60 = trunc i64 %t59 to i32
  %t61 = add i32 %t54, %t60
  %t62 = alloca %holder
  %t63 = call ptr @malloc(i64 8)
  %t64 = icmp ne ptr %t63, null
  br i1 %t64, label %alloc.ok8, label %alloc.fail8
alloc.fail8:
  %t65 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t65)
  unreachable
alloc.ok8:
  store i64 0, ptr %t63
  %t66 = getelementptr inbounds %holder, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t66
  %t67 = load %holder, ptr %t62
  %t68 = alloca %holder
  store %holder %t67, ptr %t68
  %t69 = getelementptr inbounds %holder, ptr %t68, i32 0, i32 0
  %t70 = load ptr, ptr %t69
  %t71 = load i64, ptr %t70
  %t72 = mul i64 %t71, 8
  %t73 = add i64 %t72, 8
  %t74 = call ptr @malloc(i64 %t73)
  %t75 = icmp ne ptr %t74, null
  br i1 %t75, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t76 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t76)
  unreachable
alloc.ok9:
  store i64 %t71, ptr %t74
  %t77 = getelementptr inbounds i8, ptr %t70, i64 8
  %t78 = getelementptr inbounds i8, ptr %t74, i64 8
  %t79 = alloca i64
  store i64 0, ptr %t79
  br label %array.clone.cond10
array.clone.cond10:
  %t80 = load i64, ptr %t79
  %t81 = icmp ult i64 %t80, %t71
  br i1 %t81, label %array.clone.body10, label %array.clone.end10
array.clone.body10:
  %t82 = trunc i64 %t80 to i32
  %t83 = mul i32 %t82, 8
  %t84 = getelementptr i8, ptr %t77, i32 %t83
  %t85 = load ptr, ptr %t84
  %t86 = load i64, ptr %t85
  %t87 = mul i64 %t86, 4
  %t88 = add i64 %t87, 8
  %t89 = call ptr @malloc(i64 %t88)
  %t90 = icmp ne ptr %t89, null
  br i1 %t90, label %alloc.ok11, label %alloc.fail11
alloc.fail11:
  %t91 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t91)
  unreachable
alloc.ok11:
  store i64 %t86, ptr %t89
  %t92 = getelementptr inbounds i8, ptr %t85, i64 8
  %t93 = getelementptr inbounds i8, ptr %t89, i64 8
  %t94 = alloca i64
  store i64 0, ptr %t94
  br label %array.clone.cond12
array.clone.cond12:
  %t95 = load i64, ptr %t94
  %t96 = icmp ult i64 %t95, %t86
  br i1 %t96, label %array.clone.body12, label %array.clone.end12
array.clone.body12:
  %t97 = trunc i64 %t95 to i32
  %t98 = mul i32 %t97, 4
  %t99 = getelementptr i8, ptr %t92, i32 %t98
  %t100 = load i32, ptr %t99
  %t101 = mul i32 %t97, 4
  %t102 = getelementptr i8, ptr %t93, i32 %t101
  store i32 %t100, ptr %t102
  %t103 = add i64 %t95, 1
  store i64 %t103, ptr %t94
  br label %array.clone.cond12
array.clone.end12:
  %t104 = mul i32 %t82, 8
  %t105 = getelementptr i8, ptr %t78, i32 %t104
  store ptr %t89, ptr %t105
  %t106 = add i64 %t80, 1
  store i64 %t106, ptr %t79
  br label %array.clone.cond10
array.clone.end10:
  %t107 = alloca %holder
  store %holder %t67, ptr %t107
  %t108 = getelementptr inbounds %holder, ptr %t107, i32 0, i32 0
  %t109 = load ptr, ptr %t108
  %t110 = load i64, ptr %t109
  %t111 = alloca i64
  store i64 0, ptr %t111
  br label %array.drop.cond13
array.drop.cond13:
  %t112 = load i64, ptr %t111
  %t113 = icmp ult i64 %t112, %t110
  br i1 %t113, label %array.drop.body13, label %array.drop.end13
array.drop.body13:
  %t114 = trunc i64 %t112 to i32
  %t115 = getelementptr inbounds i8, ptr %t109, i64 8
  %t116 = mul i32 %t114, 8
  %t117 = getelementptr i8, ptr %t115, i32 %t116
  %t118 = load ptr, ptr %t117
  %t119 = load i64, ptr %t118
  call void @free(ptr %t118)
  %t120 = add i64 %t112, 1
  store i64 %t120, ptr %t111
  br label %array.drop.cond13
array.drop.end13:
  call void @free(ptr %t109)
  %t121 = load i64, ptr %t74
  %t122 = trunc i64 %t121 to i32
  %t123 = load i64, ptr %t74
  %t124 = alloca i64
  store i64 0, ptr %t124
  br label %array.drop.cond14
array.drop.cond14:
  %t125 = load i64, ptr %t124
  %t126 = icmp ult i64 %t125, %t123
  br i1 %t126, label %array.drop.body14, label %array.drop.end14
array.drop.body14:
  %t127 = trunc i64 %t125 to i32
  %t128 = getelementptr inbounds i8, ptr %t74, i64 8
  %t129 = mul i32 %t127, 8
  %t130 = getelementptr i8, ptr %t128, i32 %t129
  %t131 = load ptr, ptr %t130
  %t132 = load i64, ptr %t131
  call void @free(ptr %t131)
  %t133 = add i64 %t125, 1
  store i64 %t133, ptr %t124
  br label %array.drop.cond14
array.drop.end14:
  call void @free(ptr %t74)
  %t134 = add i32 %t61, %t122
  %t135 = load i1, ptr %holder.owned20
  br i1 %t135, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t136 = load %holder, ptr %holder.slot20
  %t137 = alloca %holder
  store %holder %t136, ptr %t137
  %t138 = getelementptr inbounds %holder, ptr %t137, i32 0, i32 0
  %t139 = load ptr, ptr %t138
  %t140 = load i64, ptr %t139
  %t141 = alloca i64
  store i64 0, ptr %t141
  br label %array.drop.cond16
array.drop.cond16:
  %t142 = load i64, ptr %t141
  %t143 = icmp ult i64 %t142, %t140
  br i1 %t143, label %array.drop.body16, label %array.drop.end16
array.drop.body16:
  %t144 = trunc i64 %t142 to i32
  %t145 = getelementptr inbounds i8, ptr %t139, i64 8
  %t146 = mul i32 %t144, 8
  %t147 = getelementptr i8, ptr %t145, i32 %t146
  %t148 = load ptr, ptr %t147
  %t149 = load i64, ptr %t148
  call void @free(ptr %t148)
  %t150 = add i64 %t142, 1
  store i64 %t150, ptr %t141
  br label %array.drop.cond16
array.drop.end16:
  call void @free(ptr %t139)
  br label %drop.local.end15
drop.local.end15:
  %t151 = load i1, ptr %names.owned13
  br i1 %t151, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t152 = load ptr, ptr %names.slot13
  %t153 = load i64, ptr %t152
  %t154 = alloca i64
  store i64 0, ptr %t154
  br label %array.drop.cond18
array.drop.cond18:
  %t155 = load i64, ptr %t154
  %t156 = icmp ult i64 %t155, %t153
  br i1 %t156, label %array.drop.body18, label %array.drop.end18
array.drop.body18:
  %t157 = trunc i64 %t155 to i32
  %t158 = getelementptr inbounds i8, ptr %t152, i64 8
  %t159 = mul i32 %t157, 8
  %t160 = getelementptr i8, ptr %t158, i32 %t159
  %t161 = load ptr, ptr %t160
  call void @__noria.rt.drop_str(ptr %t161)
  %t162 = add i64 %t155, 1
  store i64 %t162, ptr %t154
  br label %array.drop.cond18
array.drop.end18:
  call void @free(ptr %t152)
  br label %drop.local.end17
drop.local.end17:
  %t163 = load i1, ptr %values.owned3
  br i1 %t163, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t164 = load ptr, ptr %values.slot3
  %t165 = load i64, ptr %t164
  call void @free(ptr %t164)
  br label %drop.local.end19
drop.local.end19:
  ret i32 %t134
}

