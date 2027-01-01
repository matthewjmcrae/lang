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
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
define i32 @main() {
entry:
  %t0 = call ptr @malloc(i64 11)
  %t1 = icmp ne ptr %t0, null
  br i1 %t1, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t2 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2)
  unreachable
alloc.ok0:
  store i64 3, ptr %t0
  %t3 = getelementptr inbounds i8, ptr %t0, i64 8
  %t4 = mul i32 0, 1
  %t5 = getelementptr i8, ptr %t3, i32 %t4
  %t6 = zext i1 true to i8
  store i8 %t6, ptr %t5
  %t7 = mul i32 1, 1
  %t8 = getelementptr i8, ptr %t3, i32 %t7
  %t9 = zext i1 false to i8
  store i8 %t9, ptr %t8
  %t10 = mul i32 2, 1
  %t11 = getelementptr i8, ptr %t3, i32 %t10
  %t12 = zext i1 true to i8
  store i8 %t12, ptr %t11
  %flags.slot13 = alloca ptr
  %flags.owned13 = alloca i1
  store ptr %t0, ptr %flags.slot13
  store i1 true, ptr %flags.owned13
  %t14 = load ptr, ptr %flags.slot13
  %t15 = load i64, ptr %t14
  %t16 = zext i32 0 to i64
  %t17 = icmp ult i64 %t16, %t15
  br i1 %t17, label %bounds.ok2, label %bounds.fail2
bounds.fail2:
  %t18 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t18)
  unreachable
bounds.ok2:
  %t19 = getelementptr inbounds i8, ptr %t14, i64 8
  %t20 = mul i32 0, 1
  %t21 = getelementptr i8, ptr %t19, i32 %t20
  %t22 = load i8, ptr %t21
  %t23 = icmp ne i8 %t22, 0
  %t24 = xor i1 %t23, true
  br i1 %t24, label %or.short3, label %or.rhs3
or.short3:
  br label %or.end3
or.rhs3:
  %t25 = load ptr, ptr %flags.slot13
  %t26 = load i64, ptr %t25
  %t27 = zext i32 1 to i64
  %t28 = icmp ult i64 %t27, %t26
  br i1 %t28, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t29 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  unreachable
bounds.ok4:
  %t30 = getelementptr inbounds i8, ptr %t25, i64 8
  %t31 = mul i32 1, 1
  %t32 = getelementptr i8, ptr %t30, i32 %t31
  %t33 = load i8, ptr %t32
  %t34 = icmp ne i8 %t33, 0
  br label %or.rhs.join3
or.rhs.join3:
  br label %or.end3
or.end3:
  %t35 = phi i1 [ true, %or.short3 ], [ %t34, %or.rhs.join3 ]
  br i1 %t35, label %or.short5, label %or.rhs5
or.short5:
  br label %or.end5
or.rhs5:
  %t36 = load ptr, ptr %flags.slot13
  %t37 = load i64, ptr %t36
  %t38 = zext i32 2 to i64
  %t39 = icmp ult i64 %t38, %t37
  br i1 %t39, label %bounds.ok6, label %bounds.fail6
bounds.fail6:
  %t40 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t40)
  unreachable
bounds.ok6:
  %t41 = getelementptr inbounds i8, ptr %t36, i64 8
  %t42 = mul i32 2, 1
  %t43 = getelementptr i8, ptr %t41, i32 %t42
  %t44 = load i8, ptr %t43
  %t45 = icmp ne i8 %t44, 0
  %t46 = xor i1 %t45, true
  br label %or.rhs.join5
or.rhs.join5:
  br label %or.end5
or.end5:
  %t47 = phi i1 [ true, %or.short5 ], [ %t46, %or.rhs.join5 ]
  br i1 %t47, label %if.then1, label %if.else1
if.then1:
  %t48 = load i1, ptr %flags.owned13
  br i1 %t48, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t49 = load ptr, ptr %flags.slot13
  %t50 = load i64, ptr %t49
  call void @free(ptr %t49)
  br label %drop.local.end7
drop.local.end7:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  br i1 true, label %and.rhs9, label %and.short9
and.short9:
  br label %and.end9
and.rhs9:
  %t51 = load ptr, ptr %flags.slot13
  %t52 = load i64, ptr %t51
  %t53 = zext i32 1 to i64
  %t54 = icmp ult i64 %t53, %t52
  br i1 %t54, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t55 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t55)
  unreachable
bounds.ok10:
  %t56 = getelementptr inbounds i8, ptr %t51, i64 8
  %t57 = mul i32 1, 1
  %t58 = getelementptr i8, ptr %t56, i32 %t57
  %t59 = load i8, ptr %t58
  %t60 = icmp ne i8 %t59, 0
  br label %and.rhs.join9
and.rhs.join9:
  br label %and.end9
and.end9:
  %t61 = phi i1 [ false, %and.short9 ], [ %t60, %and.rhs.join9 ]
  br i1 %t61, label %if.then8, label %if.else8
if.then8:
  %t62 = load i1, ptr %flags.owned13
  br i1 %t62, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t63 = load ptr, ptr %flags.slot13
  %t64 = load i64, ptr %t63
  call void @free(ptr %t63)
  br label %drop.local.end11
drop.local.end11:
  ret i32 4
if.else8:
  br label %if.end8
if.end8:
  %t65 = load ptr, ptr %flags.slot13
  %t66 = load i64, ptr %t65
  %t67 = zext i32 1 to i64
  %t68 = icmp ult i64 %t67, %t66
  br i1 %t68, label %bounds.ok12, label %bounds.fail12
bounds.fail12:
  %t69 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t69)
  unreachable
bounds.ok12:
  %t70 = getelementptr inbounds i8, ptr %t65, i64 8
  %t71 = mul i32 1, 1
  %t72 = getelementptr i8, ptr %t70, i32 %t71
  %t73 = zext i1 true to i8
  store i8 %t73, ptr %t72
  %t74 = load ptr, ptr %flags.slot13
  %t75 = load i64, ptr %t74
  %t76 = zext i32 1 to i64
  %t77 = icmp ult i64 %t76, %t75
  br i1 %t77, label %bounds.ok14, label %bounds.fail14
bounds.fail14:
  %t78 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t78)
  unreachable
bounds.ok14:
  %t79 = getelementptr inbounds i8, ptr %t74, i64 8
  %t80 = mul i32 1, 1
  %t81 = getelementptr i8, ptr %t79, i32 %t80
  %t82 = load i8, ptr %t81
  %t83 = icmp ne i8 %t82, 0
  %t84 = xor i1 %t83, true
  br i1 %t84, label %if.then13, label %if.else13
if.then13:
  %t85 = load i1, ptr %flags.owned13
  br i1 %t85, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t86 = load ptr, ptr %flags.slot13
  %t87 = load i64, ptr %t86
  call void @free(ptr %t86)
  br label %drop.local.end15
drop.local.end15:
  ret i32 2
if.else13:
  br label %if.end13
if.end13:
  %t88 = load ptr, ptr %flags.slot13
  %t89 = load i64, ptr %t88
  %t90 = trunc i64 %t89 to i32
  %t91 = icmp ne i32 %t90, 3
  br i1 %t91, label %if.then16, label %if.else16
if.then16:
  %t92 = load i1, ptr %flags.owned13
  br i1 %t92, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t93 = load ptr, ptr %flags.slot13
  %t94 = load i64, ptr %t93
  call void @free(ptr %t93)
  br label %drop.local.end17
drop.local.end17:
  ret i32 3
if.else16:
  br label %if.end16
if.end16:
  %t95 = load i1, ptr %flags.owned13
  br i1 %t95, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t96 = load ptr, ptr %flags.slot13
  %t97 = load i64, ptr %t96
  call void @free(ptr %t96)
  br label %drop.local.end18
drop.local.end18:
  ret i32 0
}

