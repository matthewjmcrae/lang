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

@.str.0 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"a\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"b\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"c\00" }
@.str.4 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"x\00" }
@.str.6 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"y\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.0, i32 0, i32 1
  %t1 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t2 = call ptr @malloc(i64 24)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  store i64 2, ptr %t2
  %t5 = getelementptr inbounds i8, ptr %t2, i64 8
  %t6 = mul i32 0, 8
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  store ptr %t0, ptr %t7
  %t8 = mul i32 1, 8
  %t9 = getelementptr i8, ptr %t5, i32 %t8
  store ptr %t1, ptr %t9
  %tags.slot10 = alloca ptr
  %tags.owned10 = alloca i1
  store ptr %t2, ptr %tags.slot10
  store i1 true, ptr %tags.owned10
  %t11 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.3, i32 0, i32 1
  %t12 = call ptr @malloc(i64 16)
  %t13 = icmp ne ptr %t12, null
  br i1 %t13, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t14 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
alloc.ok1:
  store i64 1, ptr %t12
  %t15 = getelementptr inbounds i8, ptr %t12, i64 8
  %t16 = mul i32 0, 8
  %t17 = getelementptr i8, ptr %t15, i32 %t16
  store ptr %t11, ptr %t17
  %t18 = load i1, ptr %tags.owned10
  br i1 %t18, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t19 = load ptr, ptr %tags.slot10
  %t20 = load i64, ptr %t19
  %t21 = alloca i64
  store i64 0, ptr %t21
  br label %array.drop.cond3
array.drop.cond3:
  %t22 = load i64, ptr %t21
  %t23 = icmp ult i64 %t22, %t20
  br i1 %t23, label %array.drop.body3, label %array.drop.end3
array.drop.body3:
  %t24 = trunc i64 %t22 to i32
  %t25 = getelementptr inbounds i8, ptr %t19, i64 8
  %t26 = mul i32 %t24, 8
  %t27 = getelementptr i8, ptr %t25, i32 %t26
  %t28 = load ptr, ptr %t27
  call void @__noria.rt.drop_str(ptr %t28)
  %t29 = add i64 %t22, 1
  store i64 %t29, ptr %t21
  br label %array.drop.cond3
array.drop.end3:
  call void @free(ptr %t19)
  br label %drop.local.end2
drop.local.end2:
  store ptr %t12, ptr %tags.slot10
  store i1 true, ptr %tags.owned10
  br i1 true, label %if.then4, label %if.else4
if.then4:
  %t30 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.5, i32 0, i32 1
  %t31 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.6, i32 0, i32 1
  %t32 = call ptr @malloc(i64 24)
  %t33 = icmp ne ptr %t32, null
  br i1 %t33, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t34 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t34)
  unreachable
alloc.ok5:
  store i64 2, ptr %t32
  %t35 = getelementptr inbounds i8, ptr %t32, i64 8
  %t36 = mul i32 0, 8
  %t37 = getelementptr i8, ptr %t35, i32 %t36
  store ptr %t30, ptr %t37
  %t38 = mul i32 1, 8
  %t39 = getelementptr i8, ptr %t35, i32 %t38
  store ptr %t31, ptr %t39
  %extra.slot40 = alloca ptr
  %extra.owned40 = alloca i1
  store ptr %t32, ptr %extra.slot40
  store i1 true, ptr %extra.owned40
  %t41 = load ptr, ptr %extra.slot40
  %t42 = load i64, ptr %t41
  %t43 = trunc i64 %t42 to i32
  %t44 = icmp ne i32 %t43, 2
  br i1 %t44, label %if.then6, label %if.else6
if.then6:
  %t45 = load i1, ptr %extra.owned40
  br i1 %t45, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t46 = load ptr, ptr %extra.slot40
  %t47 = load i64, ptr %t46
  %t48 = alloca i64
  store i64 0, ptr %t48
  br label %array.drop.cond8
array.drop.cond8:
  %t49 = load i64, ptr %t48
  %t50 = icmp ult i64 %t49, %t47
  br i1 %t50, label %array.drop.body8, label %array.drop.end8
array.drop.body8:
  %t51 = trunc i64 %t49 to i32
  %t52 = getelementptr inbounds i8, ptr %t46, i64 8
  %t53 = mul i32 %t51, 8
  %t54 = getelementptr i8, ptr %t52, i32 %t53
  %t55 = load ptr, ptr %t54
  call void @__noria.rt.drop_str(ptr %t55)
  %t56 = add i64 %t49, 1
  store i64 %t56, ptr %t48
  br label %array.drop.cond8
array.drop.end8:
  call void @free(ptr %t46)
  br label %drop.local.end7
drop.local.end7:
  %t57 = load i1, ptr %tags.owned10
  br i1 %t57, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t58 = load ptr, ptr %tags.slot10
  %t59 = load i64, ptr %t58
  %t60 = alloca i64
  store i64 0, ptr %t60
  br label %array.drop.cond10
array.drop.cond10:
  %t61 = load i64, ptr %t60
  %t62 = icmp ult i64 %t61, %t59
  br i1 %t62, label %array.drop.body10, label %array.drop.end10
array.drop.body10:
  %t63 = trunc i64 %t61 to i32
  %t64 = getelementptr inbounds i8, ptr %t58, i64 8
  %t65 = mul i32 %t63, 8
  %t66 = getelementptr i8, ptr %t64, i32 %t65
  %t67 = load ptr, ptr %t66
  call void @__noria.rt.drop_str(ptr %t67)
  %t68 = add i64 %t61, 1
  store i64 %t68, ptr %t60
  br label %array.drop.cond10
array.drop.end10:
  call void @free(ptr %t58)
  br label %drop.local.end9
drop.local.end9:
  ret i32 1
if.else6:
  br label %if.end6
if.end6:
  %t69 = load i1, ptr %extra.owned40
  br i1 %t69, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t70 = load ptr, ptr %extra.slot40
  %t71 = load i64, ptr %t70
  %t72 = alloca i64
  store i64 0, ptr %t72
  br label %array.drop.cond12
array.drop.cond12:
  %t73 = load i64, ptr %t72
  %t74 = icmp ult i64 %t73, %t71
  br i1 %t74, label %array.drop.body12, label %array.drop.end12
array.drop.body12:
  %t75 = trunc i64 %t73 to i32
  %t76 = getelementptr inbounds i8, ptr %t70, i64 8
  %t77 = mul i32 %t75, 8
  %t78 = getelementptr i8, ptr %t76, i32 %t77
  %t79 = load ptr, ptr %t78
  call void @__noria.rt.drop_str(ptr %t79)
  %t80 = add i64 %t73, 1
  store i64 %t80, ptr %t72
  br label %array.drop.cond12
array.drop.end12:
  call void @free(ptr %t70)
  br label %drop.local.end11
drop.local.end11:
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t81 = load ptr, ptr %tags.slot10
  %t82 = load i64, ptr %t81
  %t83 = trunc i64 %t82 to i32
  %t84 = icmp ne i32 %t83, 1
  br i1 %t84, label %if.then13, label %if.else13
if.then13:
  %t85 = load i1, ptr %tags.owned10
  br i1 %t85, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t86 = load ptr, ptr %tags.slot10
  %t87 = load i64, ptr %t86
  %t88 = alloca i64
  store i64 0, ptr %t88
  br label %array.drop.cond15
array.drop.cond15:
  %t89 = load i64, ptr %t88
  %t90 = icmp ult i64 %t89, %t87
  br i1 %t90, label %array.drop.body15, label %array.drop.end15
array.drop.body15:
  %t91 = trunc i64 %t89 to i32
  %t92 = getelementptr inbounds i8, ptr %t86, i64 8
  %t93 = mul i32 %t91, 8
  %t94 = getelementptr i8, ptr %t92, i32 %t93
  %t95 = load ptr, ptr %t94
  call void @__noria.rt.drop_str(ptr %t95)
  %t96 = add i64 %t89, 1
  store i64 %t96, ptr %t88
  br label %array.drop.cond15
array.drop.end15:
  call void @free(ptr %t86)
  br label %drop.local.end14
drop.local.end14:
  ret i32 2
if.else13:
  br label %if.end13
if.end13:
  %t97 = load i1, ptr %tags.owned10
  br i1 %t97, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t98 = load ptr, ptr %tags.slot10
  %t99 = load i64, ptr %t98
  %t100 = alloca i64
  store i64 0, ptr %t100
  br label %array.drop.cond17
array.drop.cond17:
  %t101 = load i64, ptr %t100
  %t102 = icmp ult i64 %t101, %t99
  br i1 %t102, label %array.drop.body17, label %array.drop.end17
array.drop.body17:
  %t103 = trunc i64 %t101 to i32
  %t104 = getelementptr inbounds i8, ptr %t98, i64 8
  %t105 = mul i32 %t103, 8
  %t106 = getelementptr i8, ptr %t104, i32 %t105
  %t107 = load ptr, ptr %t106
  call void @__noria.rt.drop_str(ptr %t107)
  %t108 = add i64 %t101, 1
  store i64 %t108, ptr %t100
  br label %array.drop.cond17
array.drop.end17:
  call void @free(ptr %t98)
  br label %drop.local.end16
drop.local.end16:
  ret i32 0
}

