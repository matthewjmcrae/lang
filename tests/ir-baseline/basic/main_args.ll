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

define i32 @noria_read_char() {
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

define i1 @noria_input_done() {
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

define ptr @noria_read_line() {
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
  %c = call i32 @noria_read_char()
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
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"[\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"]\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"again\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @__noria.user_main(ptr %args.param) {
entry:
  %args.owned = alloca i1
  %args = alloca ptr
  store ptr %args.param, ptr %args
  store i1 false, ptr %args.owned
  %t0 = load ptr, ptr %args
  %t1 = load i64, ptr %t0
  %t2 = zext i32 0 to i64
  %t3 = icmp ult i64 %t2, %t1
  br i1 %t3, label %bounds.ok1, label %bounds.fail1
bounds.fail1:
  %t4 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
bounds.ok1:
  %t5 = getelementptr inbounds i8, ptr %t0, i64 8
  %t6 = mul i32 0, 8
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  %t8 = load ptr, ptr %t7
  %t9 = call i64 @strlen(ptr %t8)
  %t10 = trunc i64 %t9 to i32
  %t11 = icmp eq i32 %t10, 0
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = load i1, ptr %args.owned
  br i1 %t12, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t13 = load ptr, ptr %args
  %t14 = load i64, ptr %t13
  %t15 = alloca i64
  store i64 0, ptr %t15
  br label %array.drop.cond3
array.drop.cond3:
  %t16 = load i64, ptr %t15
  %t17 = icmp ult i64 %t16, %t14
  br i1 %t17, label %array.drop.body3, label %array.drop.end3
array.drop.body3:
  %t18 = trunc i64 %t16 to i32
  %t19 = getelementptr inbounds i8, ptr %t13, i64 8
  %t20 = mul i32 %t18, 8
  %t21 = getelementptr i8, ptr %t19, i32 %t20
  %t22 = load ptr, ptr %t21
  call void @__noria.rt.drop_str(ptr %t22)
  %t23 = add i64 %t16, 1
  store i64 %t23, ptr %t15
  br label %array.drop.cond3
array.drop.end3:
  call void @free(ptr %t13)
  br label %drop.local.end2
drop.local.end2:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t24 = load ptr, ptr %args
  %t25 = load i64, ptr %t24
  %t26 = trunc i64 %t25 to i32
  call void @noria_print_int(i32 %t26)
  call i32 @putchar(i32 10)
  %index.slot27 = alloca i32
  store i32 1, ptr %index.slot27
  br label %while.cond4
while.cond4:
  %t28 = load i32, ptr %index.slot27
  %t29 = load ptr, ptr %args
  %t30 = load i64, ptr %t29
  %t31 = trunc i64 %t30 to i32
  %t32 = icmp slt i32 %t28, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t34 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t34, ptr %t33)
  %t35 = load ptr, ptr %args
  %t36 = load i32, ptr %index.slot27
  %t37 = load i64, ptr %t35
  %t38 = zext i32 %t36 to i64
  %t39 = icmp ult i64 %t38, %t37
  br i1 %t39, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t40 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t40)
  unreachable
bounds.ok5:
  %t41 = getelementptr inbounds i8, ptr %t35, i64 8
  %t42 = mul i32 %t36, 8
  %t43 = getelementptr i8, ptr %t41, i32 %t42
  %t44 = load ptr, ptr %t43
  %t45 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t45, ptr %t44)
  %t46 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.3, i32 0, i32 1
  %t47 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t47, ptr %t46)
  call i32 @putchar(i32 10)
  %t48 = load i32, ptr %index.slot27
  %t49 = add i32 %t48, 1
  store i32 %t49, ptr %index.slot27
  br label %while.cond4
while.end4:
  %t50 = load ptr, ptr %args
  %t51 = load i64, ptr %t50
  %t52 = trunc i64 %t51 to i32
  %t53 = icmp eq i32 %t52, 4
  br i1 %t53, label %if.then6, label %if.else6
if.then6:
  %t54 = load ptr, ptr %args
  %t55 = load i64, ptr %t54
  %t56 = zext i32 0 to i64
  %t57 = icmp ult i64 %t56, %t55
  br i1 %t57, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t58 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t58)
  unreachable
bounds.ok7:
  %t59 = getelementptr inbounds i8, ptr %t54, i64 8
  %t60 = mul i32 0, 8
  %t61 = getelementptr i8, ptr %t59, i32 %t60
  %t62 = load ptr, ptr %t61
  %t63 = call ptr @__noria.rt.clone_str(ptr %t62)
  %t64 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.5, i32 0, i32 1
  %t65 = call ptr @malloc(i64 24)
  %t66 = icmp ne ptr %t65, null
  br i1 %t66, label %alloc.ok8, label %alloc.fail8
alloc.fail8:
  %t67 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t67)
  unreachable
alloc.ok8:
  store i64 2, ptr %t65
  %t68 = getelementptr inbounds i8, ptr %t65, i64 8
  %t69 = mul i32 0, 8
  %t70 = getelementptr i8, ptr %t68, i32 %t69
  store ptr %t63, ptr %t70
  %t71 = mul i32 1, 8
  %t72 = getelementptr i8, ptr %t68, i32 %t71
  store ptr %t64, ptr %t72
  %t73 = call i32 @__noria.user_main(ptr %t65)
  %t74 = load i64, ptr %t65
  %t75 = alloca i64
  store i64 0, ptr %t75
  br label %array.drop.cond9
array.drop.cond9:
  %t76 = load i64, ptr %t75
  %t77 = icmp ult i64 %t76, %t74
  br i1 %t77, label %array.drop.body9, label %array.drop.end9
array.drop.body9:
  %t78 = trunc i64 %t76 to i32
  %t79 = getelementptr inbounds i8, ptr %t65, i64 8
  %t80 = mul i32 %t78, 8
  %t81 = getelementptr i8, ptr %t79, i32 %t80
  %t82 = load ptr, ptr %t81
  call void @__noria.rt.drop_str(ptr %t82)
  %t83 = add i64 %t76, 1
  store i64 %t83, ptr %t75
  br label %array.drop.cond9
array.drop.end9:
  call void @free(ptr %t65)
  %t84 = load i1, ptr %args.owned
  br i1 %t84, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t85 = load ptr, ptr %args
  %t86 = load i64, ptr %t85
  %t87 = alloca i64
  store i64 0, ptr %t87
  br label %array.drop.cond11
array.drop.cond11:
  %t88 = load i64, ptr %t87
  %t89 = icmp ult i64 %t88, %t86
  br i1 %t89, label %array.drop.body11, label %array.drop.end11
array.drop.body11:
  %t90 = trunc i64 %t88 to i32
  %t91 = getelementptr inbounds i8, ptr %t85, i64 8
  %t92 = mul i32 %t90, 8
  %t93 = getelementptr i8, ptr %t91, i32 %t92
  %t94 = load ptr, ptr %t93
  call void @__noria.rt.drop_str(ptr %t94)
  %t95 = add i64 %t88, 1
  store i64 %t95, ptr %t87
  br label %array.drop.cond11
array.drop.end11:
  call void @free(ptr %t85)
  br label %drop.local.end10
drop.local.end10:
  ret i32 %t73
if.else6:
  br label %if.end6
if.end6:
  %t96 = load i1, ptr %args.owned
  br i1 %t96, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t97 = load ptr, ptr %args
  %t98 = load i64, ptr %t97
  %t99 = alloca i64
  store i64 0, ptr %t99
  br label %array.drop.cond13
array.drop.cond13:
  %t100 = load i64, ptr %t99
  %t101 = icmp ult i64 %t100, %t98
  br i1 %t101, label %array.drop.body13, label %array.drop.end13
array.drop.body13:
  %t102 = trunc i64 %t100 to i32
  %t103 = getelementptr inbounds i8, ptr %t97, i64 8
  %t104 = mul i32 %t102, 8
  %t105 = getelementptr i8, ptr %t103, i32 %t104
  %t106 = load ptr, ptr %t105
  call void @__noria.rt.drop_str(ptr %t106)
  %t107 = add i64 %t100, 1
  store i64 %t107, ptr %t99
  br label %array.drop.cond13
array.drop.end13:
  call void @free(ptr %t97)
  br label %drop.local.end12
drop.local.end12:
  ret i32 0
}

define i32 @main(i32 %argc, ptr %argv) {
entry:
  %args = call ptr @__noria.rt.program_args(i32 %argc, ptr %argv)
  %status = call i32 @__noria.user_main(ptr %args)
  %t0 = load i64, ptr %args
  %t1 = alloca i64
  store i64 0, ptr %t1
  br label %array.drop.cond0
array.drop.cond0:
  %t2 = load i64, ptr %t1
  %t3 = icmp ult i64 %t2, %t0
  br i1 %t3, label %array.drop.body0, label %array.drop.end0
array.drop.body0:
  %t4 = trunc i64 %t2 to i32
  %t5 = getelementptr inbounds i8, ptr %args, i64 8
  %t6 = mul i32 %t4, 8
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  %t8 = load ptr, ptr %t7
  call void @__noria.rt.drop_str(ptr %t8)
  %t9 = add i64 %t2, 1
  store i64 %t9, ptr %t1
  br label %array.drop.cond0
array.drop.end0:
  call void @free(ptr %args)
  ret i32 %status
}

define private ptr @__noria.rt.program_args(i32 %argc, ptr %argv) {
entry:
  %count = sext i32 %argc to i64
  %element_bytes = shl i64 %count, 3
  %size = add i64 %element_bytes, 8
  %array = call ptr @malloc(i64 %size)
  %array_null = icmp eq ptr %array, null
  br i1 %array_null, label %alloc_fail, label %init
init:
  store i64 %count, ptr %array
  br label %next
next:
  %index = phi i64 [ 0, %init ], [ %index1, %copy ]
  %more = icmp slt i64 %index, %count
  br i1 %more, label %measure, label %done
measure:
  %source_slot = getelementptr ptr, ptr %argv, i64 %index
  %source = load ptr, ptr %source_slot
  %len = call i64 @strlen(ptr %source)
  %str_size = add i64 %len, 5
  %buf = call ptr @malloc(i64 %str_size)
  %buf_null = icmp eq ptr %buf, null
  br i1 %buf_null, label %alloc_fail, label %copy
copy:
  store i32 1, ptr %buf
  %bytes = getelementptr i8, ptr %buf, i64 4
  call ptr @strcpy(ptr %bytes, ptr %source)
  %index1 = add i64 %index, 1
  %slot = getelementptr ptr, ptr %array, i64 %index1
  store ptr %bytes, ptr %slot
  br label %next
done:
  ret ptr %array
alloc_fail:
  call void @__noria.rt.trap(ptr getelementptr inbounds ({ i32, [18 x i8] }, ptr @.noria.alloc.fail, i32 0, i32 1))
  unreachable
}

