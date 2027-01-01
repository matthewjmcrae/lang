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

@.str.0 = private unnamed_addr constant { i32, [6 x i8] } { i32 -1, [6 x i8] c"Hello\00" }
@.str.1 = private unnamed_addr constant { i32, [9 x i8] } { i32 -1, [9 x i8] c", world!\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"foo\00" }
@.str.4 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"!\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"bar\00" }
@.str.7 = private unnamed_addr constant { i32, [4 x i8] } { i32 -1, [4 x i8] c"baz\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"ab\00" }
@.str.11 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"cd\00" }
@.str.12 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [3 x i8] } { i32 -1, [3 x i8] c"xy\00" }
@.str.14 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c"z\00" }
@.str.15 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"string index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = getelementptr inbounds { i32, [6 x i8] }, ptr @.str.0, i32 0, i32 1
  %t1 = getelementptr inbounds { i32, [9 x i8] }, ptr @.str.1, i32 0, i32 1
  %t2 = call i64 @strlen(ptr %t0)
  %t3 = call i64 @strlen(ptr %t1)
  %t4 = add i64 %t2, %t3
  %t5 = add i64 %t4, 1
  %t6 = add i64 %t5, 4
  %t7 = call ptr @malloc(i64 %t6)
  %t8 = icmp ne ptr %t7, null
  br i1 %t8, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t9 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t9)
  unreachable
alloc.ok0:
  store i32 1, ptr %t7
  %t10 = getelementptr i8, ptr %t7, i64 4
  call ptr @strcpy(ptr %t10, ptr %t0)
  call ptr @strcat(ptr %t10, ptr %t1)
  %t11 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t11, ptr %t10)
  call void @__noria.rt.drop_str(ptr %t10)
  call i32 @putchar(i32 10)
  %t12 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.3, i32 0, i32 1
  %a.slot13 = alloca ptr
  %a.owned13 = alloca i1
  store ptr %t12, ptr %a.slot13
  store i1 true, ptr %a.owned13
  %t14 = load ptr, ptr %a.slot13
  %t15 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.4, i32 0, i32 1
  %t16 = call i64 @strlen(ptr %t14)
  %t17 = call i64 @strlen(ptr %t15)
  %t18 = add i64 %t16, %t17
  %t19 = add i64 %t18, 1
  %t20 = add i64 %t19, 4
  %t21 = call ptr @malloc(i64 %t20)
  %t22 = icmp ne ptr %t21, null
  br i1 %t22, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t23 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t23)
  unreachable
alloc.ok1:
  store i32 1, ptr %t21
  %t24 = getelementptr i8, ptr %t21, i64 4
  call ptr @strcpy(ptr %t24, ptr %t14)
  call ptr @strcat(ptr %t24, ptr %t15)
  %t25 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t25, ptr %t24)
  call void @__noria.rt.drop_str(ptr %t24)
  call i32 @putchar(i32 10)
  %t26 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.6, i32 0, i32 1
  %b.slot27 = alloca ptr
  %b.owned27 = alloca i1
  store ptr %t26, ptr %b.slot27
  store i1 true, ptr %b.owned27
  %t28 = getelementptr inbounds { i32, [4 x i8] }, ptr @.str.7, i32 0, i32 1
  %c.slot29 = alloca ptr
  %c.owned29 = alloca i1
  store ptr %t28, ptr %c.slot29
  store i1 true, ptr %c.owned29
  %t30 = load ptr, ptr %a.slot13
  %t31 = load ptr, ptr %b.slot27
  %t32 = call i64 @strlen(ptr %t30)
  %t33 = call i64 @strlen(ptr %t31)
  %t34 = add i64 %t32, %t33
  %t35 = add i64 %t34, 1
  %t36 = add i64 %t35, 4
  %t37 = call ptr @malloc(i64 %t36)
  %t38 = icmp ne ptr %t37, null
  br i1 %t38, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t39 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t39)
  unreachable
alloc.ok2:
  store i32 1, ptr %t37
  %t40 = getelementptr i8, ptr %t37, i64 4
  call ptr @strcpy(ptr %t40, ptr %t30)
  call ptr @strcat(ptr %t40, ptr %t31)
  %t41 = load ptr, ptr %c.slot29
  %t42 = call i64 @strlen(ptr %t40)
  %t43 = call i64 @strlen(ptr %t41)
  %t44 = add i64 %t42, %t43
  %t45 = add i64 %t44, 1
  %t46 = add i64 %t45, 4
  %t47 = call ptr @malloc(i64 %t46)
  %t48 = icmp ne ptr %t47, null
  br i1 %t48, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t49 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t49)
  unreachable
alloc.ok3:
  store i32 1, ptr %t47
  %t50 = getelementptr i8, ptr %t47, i64 4
  call ptr @strcpy(ptr %t50, ptr %t40)
  call ptr @strcat(ptr %t50, ptr %t41)
  call void @__noria.rt.drop_str(ptr %t40)
  %combined.slot51 = alloca ptr
  %combined.owned51 = alloca i1
  store ptr %t50, ptr %combined.slot51
  store i1 true, ptr %combined.owned51
  %t52 = load ptr, ptr %combined.slot51
  %t53 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t53, ptr %t52)
  call i32 @putchar(i32 10)
  %t54 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.10, i32 0, i32 1
  %t55 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.11, i32 0, i32 1
  %t56 = call i64 @strlen(ptr %t54)
  %t57 = call i64 @strlen(ptr %t55)
  %t58 = add i64 %t56, %t57
  %t59 = add i64 %t58, 1
  %t60 = add i64 %t59, 4
  %t61 = call ptr @malloc(i64 %t60)
  %t62 = icmp ne ptr %t61, null
  br i1 %t62, label %alloc.ok4, label %alloc.fail4
alloc.fail4:
  %t63 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t63)
  unreachable
alloc.ok4:
  store i32 1, ptr %t61
  %t64 = getelementptr i8, ptr %t61, i64 4
  call ptr @strcpy(ptr %t64, ptr %t54)
  call ptr @strcat(ptr %t64, ptr %t55)
  %t65 = call i64 @strlen(ptr %t64)
  %t66 = trunc i64 %t65 to i32
  call void @__noria.rt.drop_str(ptr %t64)
  call void @noria_print_int(i32 %t66)
  call i32 @putchar(i32 10)
  %t67 = getelementptr inbounds { i32, [3 x i8] }, ptr @.str.13, i32 0, i32 1
  %t68 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.14, i32 0, i32 1
  %t69 = call i64 @strlen(ptr %t67)
  %t70 = call i64 @strlen(ptr %t68)
  %t71 = add i64 %t69, %t70
  %t72 = add i64 %t71, 1
  %t73 = add i64 %t72, 4
  %t74 = call ptr @malloc(i64 %t73)
  %t75 = icmp ne ptr %t74, null
  br i1 %t75, label %alloc.ok5, label %alloc.fail5
alloc.fail5:
  %t76 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t76)
  unreachable
alloc.ok5:
  store i32 1, ptr %t74
  %t77 = getelementptr i8, ptr %t74, i64 4
  call ptr @strcpy(ptr %t77, ptr %t67)
  call ptr @strcat(ptr %t77, ptr %t68)
  %t78 = call i64 @strlen(ptr %t77)
  %t79 = zext i32 2 to i64
  %t80 = icmp ult i64 %t79, %t78
  br i1 %t80, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t81 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t81)
  unreachable
bounds.ok6:
  %t82 = getelementptr inbounds i8, ptr %t77, i32 2
  %t83 = load i8, ptr %t82
  %t84 = zext i8 %t83 to i32
  call void @__noria.rt.drop_str(ptr %t77)
  call void @noria_print_int(i32 %t84)
  call i32 @putchar(i32 10)
  %t85 = load i1, ptr %combined.owned51
  br i1 %t85, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t86 = load ptr, ptr %combined.slot51
  call void @__noria.rt.drop_str(ptr %t86)
  br label %drop.local.end7
drop.local.end7:
  %t87 = load i1, ptr %b.owned27
  br i1 %t87, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t88 = load ptr, ptr %b.slot27
  call void @__noria.rt.drop_str(ptr %t88)
  br label %drop.local.end8
drop.local.end8:
  %t89 = load i1, ptr %c.owned29
  br i1 %t89, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t90 = load ptr, ptr %c.slot29
  call void @__noria.rt.drop_str(ptr %t90)
  br label %drop.local.end9
drop.local.end9:
  %t91 = load i1, ptr %a.owned13
  br i1 %t91, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t92 = load ptr, ptr %a.slot13
  call void @__noria.rt.drop_str(ptr %t92)
  br label %drop.local.end10
drop.local.end10:
  ret i32 0
}

