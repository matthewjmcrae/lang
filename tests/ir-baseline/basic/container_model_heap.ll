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

%sequence$s.i32$tag.arr = type { ptr }
%sequence$s.i32$tag.list = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [40 x i8] } { i32 -1, [40 x i8] c"heap arr checkpoint len mismatch at op \00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [40 x i8] } { i32 -1, [40 x i8] c"heap arr checkpoint min mismatch at op \00" }
@.str.11 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [29 x i8] } { i32 -1, [29 x i8] c"heap arr pop mismatch at op \00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"heap arr final len mismatch\00" }
@.str.17 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [41 x i8] } { i32 -1, [41 x i8] c"heap list checkpoint len mismatch at op \00" }
@.str.25 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [41 x i8] } { i32 -1, [41 x i8] c"heap list checkpoint min mismatch at op \00" }
@.str.28 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"heap list pop mismatch at op \00" }
@.str.32 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.33 = private unnamed_addr constant { i32, [29 x i8] } { i32 -1, [29 x i8] c"heap list final len mismatch\00" }
@.str.34 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.35 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.39 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [21 x i8] } { i32 -1, [21 x i8] c"heappop: empty heap\0A\00" }
@.str.42 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.44 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.45 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.46 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.47 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
@.str.48 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.49 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.50 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.51 = private unnamed_addr constant { i32, [30 x i8] } { i32 -1, [30 x i8] c"sequence_pop: empty sequence\0A\00" }
@.str.52 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.53 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.54 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.55 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.56 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.57 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_set: index out of bounds\0A\00" }
@.str.58 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.59 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
define i32 @run_arr() {
entry:
  %t0 = call %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.arr
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.arr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = call ptr @malloc(i64 1208)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  store i64 300, ptr %t2
  %t5 = getelementptr inbounds i8, ptr %t2, i64 8
  %t6 = mul i32 0, 4
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  store i32 0, ptr %t7
  %t8 = mul i32 1, 4
  %t9 = getelementptr i8, ptr %t5, i32 %t8
  store i32 0, ptr %t9
  %t10 = mul i32 2, 4
  %t11 = getelementptr i8, ptr %t5, i32 %t10
  store i32 0, ptr %t11
  %t12 = mul i32 3, 4
  %t13 = getelementptr i8, ptr %t5, i32 %t12
  store i32 0, ptr %t13
  %t14 = mul i32 4, 4
  %t15 = getelementptr i8, ptr %t5, i32 %t14
  store i32 0, ptr %t15
  %t16 = mul i32 5, 4
  %t17 = getelementptr i8, ptr %t5, i32 %t16
  store i32 0, ptr %t17
  %t18 = mul i32 6, 4
  %t19 = getelementptr i8, ptr %t5, i32 %t18
  store i32 0, ptr %t19
  %t20 = mul i32 7, 4
  %t21 = getelementptr i8, ptr %t5, i32 %t20
  store i32 0, ptr %t21
  %t22 = mul i32 8, 4
  %t23 = getelementptr i8, ptr %t5, i32 %t22
  store i32 0, ptr %t23
  %t24 = mul i32 9, 4
  %t25 = getelementptr i8, ptr %t5, i32 %t24
  store i32 0, ptr %t25
  %t26 = mul i32 10, 4
  %t27 = getelementptr i8, ptr %t5, i32 %t26
  store i32 0, ptr %t27
  %t28 = mul i32 11, 4
  %t29 = getelementptr i8, ptr %t5, i32 %t28
  store i32 0, ptr %t29
  %t30 = mul i32 12, 4
  %t31 = getelementptr i8, ptr %t5, i32 %t30
  store i32 0, ptr %t31
  %t32 = mul i32 13, 4
  %t33 = getelementptr i8, ptr %t5, i32 %t32
  store i32 0, ptr %t33
  %t34 = mul i32 14, 4
  %t35 = getelementptr i8, ptr %t5, i32 %t34
  store i32 0, ptr %t35
  %t36 = mul i32 15, 4
  %t37 = getelementptr i8, ptr %t5, i32 %t36
  store i32 0, ptr %t37
  %t38 = mul i32 16, 4
  %t39 = getelementptr i8, ptr %t5, i32 %t38
  store i32 0, ptr %t39
  %t40 = mul i32 17, 4
  %t41 = getelementptr i8, ptr %t5, i32 %t40
  store i32 0, ptr %t41
  %t42 = mul i32 18, 4
  %t43 = getelementptr i8, ptr %t5, i32 %t42
  store i32 0, ptr %t43
  %t44 = mul i32 19, 4
  %t45 = getelementptr i8, ptr %t5, i32 %t44
  store i32 0, ptr %t45
  %t46 = mul i32 20, 4
  %t47 = getelementptr i8, ptr %t5, i32 %t46
  store i32 0, ptr %t47
  %t48 = mul i32 21, 4
  %t49 = getelementptr i8, ptr %t5, i32 %t48
  store i32 0, ptr %t49
  %t50 = mul i32 22, 4
  %t51 = getelementptr i8, ptr %t5, i32 %t50
  store i32 0, ptr %t51
  %t52 = mul i32 23, 4
  %t53 = getelementptr i8, ptr %t5, i32 %t52
  store i32 0, ptr %t53
  %t54 = mul i32 24, 4
  %t55 = getelementptr i8, ptr %t5, i32 %t54
  store i32 0, ptr %t55
  %t56 = mul i32 25, 4
  %t57 = getelementptr i8, ptr %t5, i32 %t56
  store i32 0, ptr %t57
  %t58 = mul i32 26, 4
  %t59 = getelementptr i8, ptr %t5, i32 %t58
  store i32 0, ptr %t59
  %t60 = mul i32 27, 4
  %t61 = getelementptr i8, ptr %t5, i32 %t60
  store i32 0, ptr %t61
  %t62 = mul i32 28, 4
  %t63 = getelementptr i8, ptr %t5, i32 %t62
  store i32 0, ptr %t63
  %t64 = mul i32 29, 4
  %t65 = getelementptr i8, ptr %t5, i32 %t64
  store i32 0, ptr %t65
  %t66 = mul i32 30, 4
  %t67 = getelementptr i8, ptr %t5, i32 %t66
  store i32 0, ptr %t67
  %t68 = mul i32 31, 4
  %t69 = getelementptr i8, ptr %t5, i32 %t68
  store i32 0, ptr %t69
  %t70 = mul i32 32, 4
  %t71 = getelementptr i8, ptr %t5, i32 %t70
  store i32 0, ptr %t71
  %t72 = mul i32 33, 4
  %t73 = getelementptr i8, ptr %t5, i32 %t72
  store i32 0, ptr %t73
  %t74 = mul i32 34, 4
  %t75 = getelementptr i8, ptr %t5, i32 %t74
  store i32 0, ptr %t75
  %t76 = mul i32 35, 4
  %t77 = getelementptr i8, ptr %t5, i32 %t76
  store i32 0, ptr %t77
  %t78 = mul i32 36, 4
  %t79 = getelementptr i8, ptr %t5, i32 %t78
  store i32 0, ptr %t79
  %t80 = mul i32 37, 4
  %t81 = getelementptr i8, ptr %t5, i32 %t80
  store i32 0, ptr %t81
  %t82 = mul i32 38, 4
  %t83 = getelementptr i8, ptr %t5, i32 %t82
  store i32 0, ptr %t83
  %t84 = mul i32 39, 4
  %t85 = getelementptr i8, ptr %t5, i32 %t84
  store i32 0, ptr %t85
  %t86 = mul i32 40, 4
  %t87 = getelementptr i8, ptr %t5, i32 %t86
  store i32 0, ptr %t87
  %t88 = mul i32 41, 4
  %t89 = getelementptr i8, ptr %t5, i32 %t88
  store i32 0, ptr %t89
  %t90 = mul i32 42, 4
  %t91 = getelementptr i8, ptr %t5, i32 %t90
  store i32 0, ptr %t91
  %t92 = mul i32 43, 4
  %t93 = getelementptr i8, ptr %t5, i32 %t92
  store i32 0, ptr %t93
  %t94 = mul i32 44, 4
  %t95 = getelementptr i8, ptr %t5, i32 %t94
  store i32 0, ptr %t95
  %t96 = mul i32 45, 4
  %t97 = getelementptr i8, ptr %t5, i32 %t96
  store i32 0, ptr %t97
  %t98 = mul i32 46, 4
  %t99 = getelementptr i8, ptr %t5, i32 %t98
  store i32 0, ptr %t99
  %t100 = mul i32 47, 4
  %t101 = getelementptr i8, ptr %t5, i32 %t100
  store i32 0, ptr %t101
  %t102 = mul i32 48, 4
  %t103 = getelementptr i8, ptr %t5, i32 %t102
  store i32 0, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 0, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 0, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 0, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 0, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 0, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 0, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 0, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 0, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 0, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 0, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 0, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 0, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 0, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 0, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 0, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 0, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 0, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 0, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 0, ptr %t141
  %t142 = mul i32 68, 4
  %t143 = getelementptr i8, ptr %t5, i32 %t142
  store i32 0, ptr %t143
  %t144 = mul i32 69, 4
  %t145 = getelementptr i8, ptr %t5, i32 %t144
  store i32 0, ptr %t145
  %t146 = mul i32 70, 4
  %t147 = getelementptr i8, ptr %t5, i32 %t146
  store i32 0, ptr %t147
  %t148 = mul i32 71, 4
  %t149 = getelementptr i8, ptr %t5, i32 %t148
  store i32 0, ptr %t149
  %t150 = mul i32 72, 4
  %t151 = getelementptr i8, ptr %t5, i32 %t150
  store i32 0, ptr %t151
  %t152 = mul i32 73, 4
  %t153 = getelementptr i8, ptr %t5, i32 %t152
  store i32 0, ptr %t153
  %t154 = mul i32 74, 4
  %t155 = getelementptr i8, ptr %t5, i32 %t154
  store i32 0, ptr %t155
  %t156 = mul i32 75, 4
  %t157 = getelementptr i8, ptr %t5, i32 %t156
  store i32 0, ptr %t157
  %t158 = mul i32 76, 4
  %t159 = getelementptr i8, ptr %t5, i32 %t158
  store i32 0, ptr %t159
  %t160 = mul i32 77, 4
  %t161 = getelementptr i8, ptr %t5, i32 %t160
  store i32 0, ptr %t161
  %t162 = mul i32 78, 4
  %t163 = getelementptr i8, ptr %t5, i32 %t162
  store i32 0, ptr %t163
  %t164 = mul i32 79, 4
  %t165 = getelementptr i8, ptr %t5, i32 %t164
  store i32 0, ptr %t165
  %t166 = mul i32 80, 4
  %t167 = getelementptr i8, ptr %t5, i32 %t166
  store i32 0, ptr %t167
  %t168 = mul i32 81, 4
  %t169 = getelementptr i8, ptr %t5, i32 %t168
  store i32 0, ptr %t169
  %t170 = mul i32 82, 4
  %t171 = getelementptr i8, ptr %t5, i32 %t170
  store i32 0, ptr %t171
  %t172 = mul i32 83, 4
  %t173 = getelementptr i8, ptr %t5, i32 %t172
  store i32 0, ptr %t173
  %t174 = mul i32 84, 4
  %t175 = getelementptr i8, ptr %t5, i32 %t174
  store i32 0, ptr %t175
  %t176 = mul i32 85, 4
  %t177 = getelementptr i8, ptr %t5, i32 %t176
  store i32 0, ptr %t177
  %t178 = mul i32 86, 4
  %t179 = getelementptr i8, ptr %t5, i32 %t178
  store i32 0, ptr %t179
  %t180 = mul i32 87, 4
  %t181 = getelementptr i8, ptr %t5, i32 %t180
  store i32 0, ptr %t181
  %t182 = mul i32 88, 4
  %t183 = getelementptr i8, ptr %t5, i32 %t182
  store i32 0, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 0, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 0, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 0, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 0, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 0, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 0, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 0, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 0, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 0, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 0, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 0, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 0, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 0, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 0, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 0, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 0, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 0, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 0, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 0, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 0, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 0, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 0, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 0, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 0, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 0, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 0, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 0, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 0, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 0, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 0, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 0, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 0, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 0, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 0, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 0, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 0, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 0, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 0, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 0, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 0, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 0, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 0, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 0, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 0, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 0, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 0, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 0, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 0, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 0, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 0, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 0, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 0, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 0, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 0, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 0, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 0, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 0, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 0, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 0, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 0, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 0, ptr %t305
  %t306 = mul i32 150, 4
  %t307 = getelementptr i8, ptr %t5, i32 %t306
  store i32 0, ptr %t307
  %t308 = mul i32 151, 4
  %t309 = getelementptr i8, ptr %t5, i32 %t308
  store i32 0, ptr %t309
  %t310 = mul i32 152, 4
  %t311 = getelementptr i8, ptr %t5, i32 %t310
  store i32 0, ptr %t311
  %t312 = mul i32 153, 4
  %t313 = getelementptr i8, ptr %t5, i32 %t312
  store i32 0, ptr %t313
  %t314 = mul i32 154, 4
  %t315 = getelementptr i8, ptr %t5, i32 %t314
  store i32 0, ptr %t315
  %t316 = mul i32 155, 4
  %t317 = getelementptr i8, ptr %t5, i32 %t316
  store i32 0, ptr %t317
  %t318 = mul i32 156, 4
  %t319 = getelementptr i8, ptr %t5, i32 %t318
  store i32 0, ptr %t319
  %t320 = mul i32 157, 4
  %t321 = getelementptr i8, ptr %t5, i32 %t320
  store i32 0, ptr %t321
  %t322 = mul i32 158, 4
  %t323 = getelementptr i8, ptr %t5, i32 %t322
  store i32 0, ptr %t323
  %t324 = mul i32 159, 4
  %t325 = getelementptr i8, ptr %t5, i32 %t324
  store i32 0, ptr %t325
  %t326 = mul i32 160, 4
  %t327 = getelementptr i8, ptr %t5, i32 %t326
  store i32 0, ptr %t327
  %t328 = mul i32 161, 4
  %t329 = getelementptr i8, ptr %t5, i32 %t328
  store i32 0, ptr %t329
  %t330 = mul i32 162, 4
  %t331 = getelementptr i8, ptr %t5, i32 %t330
  store i32 0, ptr %t331
  %t332 = mul i32 163, 4
  %t333 = getelementptr i8, ptr %t5, i32 %t332
  store i32 0, ptr %t333
  %t334 = mul i32 164, 4
  %t335 = getelementptr i8, ptr %t5, i32 %t334
  store i32 0, ptr %t335
  %t336 = mul i32 165, 4
  %t337 = getelementptr i8, ptr %t5, i32 %t336
  store i32 0, ptr %t337
  %t338 = mul i32 166, 4
  %t339 = getelementptr i8, ptr %t5, i32 %t338
  store i32 0, ptr %t339
  %t340 = mul i32 167, 4
  %t341 = getelementptr i8, ptr %t5, i32 %t340
  store i32 0, ptr %t341
  %t342 = mul i32 168, 4
  %t343 = getelementptr i8, ptr %t5, i32 %t342
  store i32 0, ptr %t343
  %t344 = mul i32 169, 4
  %t345 = getelementptr i8, ptr %t5, i32 %t344
  store i32 0, ptr %t345
  %t346 = mul i32 170, 4
  %t347 = getelementptr i8, ptr %t5, i32 %t346
  store i32 0, ptr %t347
  %t348 = mul i32 171, 4
  %t349 = getelementptr i8, ptr %t5, i32 %t348
  store i32 0, ptr %t349
  %t350 = mul i32 172, 4
  %t351 = getelementptr i8, ptr %t5, i32 %t350
  store i32 0, ptr %t351
  %t352 = mul i32 173, 4
  %t353 = getelementptr i8, ptr %t5, i32 %t352
  store i32 0, ptr %t353
  %t354 = mul i32 174, 4
  %t355 = getelementptr i8, ptr %t5, i32 %t354
  store i32 0, ptr %t355
  %t356 = mul i32 175, 4
  %t357 = getelementptr i8, ptr %t5, i32 %t356
  store i32 0, ptr %t357
  %t358 = mul i32 176, 4
  %t359 = getelementptr i8, ptr %t5, i32 %t358
  store i32 0, ptr %t359
  %t360 = mul i32 177, 4
  %t361 = getelementptr i8, ptr %t5, i32 %t360
  store i32 0, ptr %t361
  %t362 = mul i32 178, 4
  %t363 = getelementptr i8, ptr %t5, i32 %t362
  store i32 0, ptr %t363
  %t364 = mul i32 179, 4
  %t365 = getelementptr i8, ptr %t5, i32 %t364
  store i32 0, ptr %t365
  %t366 = mul i32 180, 4
  %t367 = getelementptr i8, ptr %t5, i32 %t366
  store i32 0, ptr %t367
  %t368 = mul i32 181, 4
  %t369 = getelementptr i8, ptr %t5, i32 %t368
  store i32 0, ptr %t369
  %t370 = mul i32 182, 4
  %t371 = getelementptr i8, ptr %t5, i32 %t370
  store i32 0, ptr %t371
  %t372 = mul i32 183, 4
  %t373 = getelementptr i8, ptr %t5, i32 %t372
  store i32 0, ptr %t373
  %t374 = mul i32 184, 4
  %t375 = getelementptr i8, ptr %t5, i32 %t374
  store i32 0, ptr %t375
  %t376 = mul i32 185, 4
  %t377 = getelementptr i8, ptr %t5, i32 %t376
  store i32 0, ptr %t377
  %t378 = mul i32 186, 4
  %t379 = getelementptr i8, ptr %t5, i32 %t378
  store i32 0, ptr %t379
  %t380 = mul i32 187, 4
  %t381 = getelementptr i8, ptr %t5, i32 %t380
  store i32 0, ptr %t381
  %t382 = mul i32 188, 4
  %t383 = getelementptr i8, ptr %t5, i32 %t382
  store i32 0, ptr %t383
  %t384 = mul i32 189, 4
  %t385 = getelementptr i8, ptr %t5, i32 %t384
  store i32 0, ptr %t385
  %t386 = mul i32 190, 4
  %t387 = getelementptr i8, ptr %t5, i32 %t386
  store i32 0, ptr %t387
  %t388 = mul i32 191, 4
  %t389 = getelementptr i8, ptr %t5, i32 %t388
  store i32 0, ptr %t389
  %t390 = mul i32 192, 4
  %t391 = getelementptr i8, ptr %t5, i32 %t390
  store i32 0, ptr %t391
  %t392 = mul i32 193, 4
  %t393 = getelementptr i8, ptr %t5, i32 %t392
  store i32 0, ptr %t393
  %t394 = mul i32 194, 4
  %t395 = getelementptr i8, ptr %t5, i32 %t394
  store i32 0, ptr %t395
  %t396 = mul i32 195, 4
  %t397 = getelementptr i8, ptr %t5, i32 %t396
  store i32 0, ptr %t397
  %t398 = mul i32 196, 4
  %t399 = getelementptr i8, ptr %t5, i32 %t398
  store i32 0, ptr %t399
  %t400 = mul i32 197, 4
  %t401 = getelementptr i8, ptr %t5, i32 %t400
  store i32 0, ptr %t401
  %t402 = mul i32 198, 4
  %t403 = getelementptr i8, ptr %t5, i32 %t402
  store i32 0, ptr %t403
  %t404 = mul i32 199, 4
  %t405 = getelementptr i8, ptr %t5, i32 %t404
  store i32 0, ptr %t405
  %t406 = mul i32 200, 4
  %t407 = getelementptr i8, ptr %t5, i32 %t406
  store i32 0, ptr %t407
  %t408 = mul i32 201, 4
  %t409 = getelementptr i8, ptr %t5, i32 %t408
  store i32 0, ptr %t409
  %t410 = mul i32 202, 4
  %t411 = getelementptr i8, ptr %t5, i32 %t410
  store i32 0, ptr %t411
  %t412 = mul i32 203, 4
  %t413 = getelementptr i8, ptr %t5, i32 %t412
  store i32 0, ptr %t413
  %t414 = mul i32 204, 4
  %t415 = getelementptr i8, ptr %t5, i32 %t414
  store i32 0, ptr %t415
  %t416 = mul i32 205, 4
  %t417 = getelementptr i8, ptr %t5, i32 %t416
  store i32 0, ptr %t417
  %t418 = mul i32 206, 4
  %t419 = getelementptr i8, ptr %t5, i32 %t418
  store i32 0, ptr %t419
  %t420 = mul i32 207, 4
  %t421 = getelementptr i8, ptr %t5, i32 %t420
  store i32 0, ptr %t421
  %t422 = mul i32 208, 4
  %t423 = getelementptr i8, ptr %t5, i32 %t422
  store i32 0, ptr %t423
  %t424 = mul i32 209, 4
  %t425 = getelementptr i8, ptr %t5, i32 %t424
  store i32 0, ptr %t425
  %t426 = mul i32 210, 4
  %t427 = getelementptr i8, ptr %t5, i32 %t426
  store i32 0, ptr %t427
  %t428 = mul i32 211, 4
  %t429 = getelementptr i8, ptr %t5, i32 %t428
  store i32 0, ptr %t429
  %t430 = mul i32 212, 4
  %t431 = getelementptr i8, ptr %t5, i32 %t430
  store i32 0, ptr %t431
  %t432 = mul i32 213, 4
  %t433 = getelementptr i8, ptr %t5, i32 %t432
  store i32 0, ptr %t433
  %t434 = mul i32 214, 4
  %t435 = getelementptr i8, ptr %t5, i32 %t434
  store i32 0, ptr %t435
  %t436 = mul i32 215, 4
  %t437 = getelementptr i8, ptr %t5, i32 %t436
  store i32 0, ptr %t437
  %t438 = mul i32 216, 4
  %t439 = getelementptr i8, ptr %t5, i32 %t438
  store i32 0, ptr %t439
  %t440 = mul i32 217, 4
  %t441 = getelementptr i8, ptr %t5, i32 %t440
  store i32 0, ptr %t441
  %t442 = mul i32 218, 4
  %t443 = getelementptr i8, ptr %t5, i32 %t442
  store i32 0, ptr %t443
  %t444 = mul i32 219, 4
  %t445 = getelementptr i8, ptr %t5, i32 %t444
  store i32 0, ptr %t445
  %t446 = mul i32 220, 4
  %t447 = getelementptr i8, ptr %t5, i32 %t446
  store i32 0, ptr %t447
  %t448 = mul i32 221, 4
  %t449 = getelementptr i8, ptr %t5, i32 %t448
  store i32 0, ptr %t449
  %t450 = mul i32 222, 4
  %t451 = getelementptr i8, ptr %t5, i32 %t450
  store i32 0, ptr %t451
  %t452 = mul i32 223, 4
  %t453 = getelementptr i8, ptr %t5, i32 %t452
  store i32 0, ptr %t453
  %t454 = mul i32 224, 4
  %t455 = getelementptr i8, ptr %t5, i32 %t454
  store i32 0, ptr %t455
  %t456 = mul i32 225, 4
  %t457 = getelementptr i8, ptr %t5, i32 %t456
  store i32 0, ptr %t457
  %t458 = mul i32 226, 4
  %t459 = getelementptr i8, ptr %t5, i32 %t458
  store i32 0, ptr %t459
  %t460 = mul i32 227, 4
  %t461 = getelementptr i8, ptr %t5, i32 %t460
  store i32 0, ptr %t461
  %t462 = mul i32 228, 4
  %t463 = getelementptr i8, ptr %t5, i32 %t462
  store i32 0, ptr %t463
  %t464 = mul i32 229, 4
  %t465 = getelementptr i8, ptr %t5, i32 %t464
  store i32 0, ptr %t465
  %t466 = mul i32 230, 4
  %t467 = getelementptr i8, ptr %t5, i32 %t466
  store i32 0, ptr %t467
  %t468 = mul i32 231, 4
  %t469 = getelementptr i8, ptr %t5, i32 %t468
  store i32 0, ptr %t469
  %t470 = mul i32 232, 4
  %t471 = getelementptr i8, ptr %t5, i32 %t470
  store i32 0, ptr %t471
  %t472 = mul i32 233, 4
  %t473 = getelementptr i8, ptr %t5, i32 %t472
  store i32 0, ptr %t473
  %t474 = mul i32 234, 4
  %t475 = getelementptr i8, ptr %t5, i32 %t474
  store i32 0, ptr %t475
  %t476 = mul i32 235, 4
  %t477 = getelementptr i8, ptr %t5, i32 %t476
  store i32 0, ptr %t477
  %t478 = mul i32 236, 4
  %t479 = getelementptr i8, ptr %t5, i32 %t478
  store i32 0, ptr %t479
  %t480 = mul i32 237, 4
  %t481 = getelementptr i8, ptr %t5, i32 %t480
  store i32 0, ptr %t481
  %t482 = mul i32 238, 4
  %t483 = getelementptr i8, ptr %t5, i32 %t482
  store i32 0, ptr %t483
  %t484 = mul i32 239, 4
  %t485 = getelementptr i8, ptr %t5, i32 %t484
  store i32 0, ptr %t485
  %t486 = mul i32 240, 4
  %t487 = getelementptr i8, ptr %t5, i32 %t486
  store i32 0, ptr %t487
  %t488 = mul i32 241, 4
  %t489 = getelementptr i8, ptr %t5, i32 %t488
  store i32 0, ptr %t489
  %t490 = mul i32 242, 4
  %t491 = getelementptr i8, ptr %t5, i32 %t490
  store i32 0, ptr %t491
  %t492 = mul i32 243, 4
  %t493 = getelementptr i8, ptr %t5, i32 %t492
  store i32 0, ptr %t493
  %t494 = mul i32 244, 4
  %t495 = getelementptr i8, ptr %t5, i32 %t494
  store i32 0, ptr %t495
  %t496 = mul i32 245, 4
  %t497 = getelementptr i8, ptr %t5, i32 %t496
  store i32 0, ptr %t497
  %t498 = mul i32 246, 4
  %t499 = getelementptr i8, ptr %t5, i32 %t498
  store i32 0, ptr %t499
  %t500 = mul i32 247, 4
  %t501 = getelementptr i8, ptr %t5, i32 %t500
  store i32 0, ptr %t501
  %t502 = mul i32 248, 4
  %t503 = getelementptr i8, ptr %t5, i32 %t502
  store i32 0, ptr %t503
  %t504 = mul i32 249, 4
  %t505 = getelementptr i8, ptr %t5, i32 %t504
  store i32 0, ptr %t505
  %t506 = mul i32 250, 4
  %t507 = getelementptr i8, ptr %t5, i32 %t506
  store i32 0, ptr %t507
  %t508 = mul i32 251, 4
  %t509 = getelementptr i8, ptr %t5, i32 %t508
  store i32 0, ptr %t509
  %t510 = mul i32 252, 4
  %t511 = getelementptr i8, ptr %t5, i32 %t510
  store i32 0, ptr %t511
  %t512 = mul i32 253, 4
  %t513 = getelementptr i8, ptr %t5, i32 %t512
  store i32 0, ptr %t513
  %t514 = mul i32 254, 4
  %t515 = getelementptr i8, ptr %t5, i32 %t514
  store i32 0, ptr %t515
  %t516 = mul i32 255, 4
  %t517 = getelementptr i8, ptr %t5, i32 %t516
  store i32 0, ptr %t517
  %t518 = mul i32 256, 4
  %t519 = getelementptr i8, ptr %t5, i32 %t518
  store i32 0, ptr %t519
  %t520 = mul i32 257, 4
  %t521 = getelementptr i8, ptr %t5, i32 %t520
  store i32 0, ptr %t521
  %t522 = mul i32 258, 4
  %t523 = getelementptr i8, ptr %t5, i32 %t522
  store i32 0, ptr %t523
  %t524 = mul i32 259, 4
  %t525 = getelementptr i8, ptr %t5, i32 %t524
  store i32 0, ptr %t525
  %t526 = mul i32 260, 4
  %t527 = getelementptr i8, ptr %t5, i32 %t526
  store i32 0, ptr %t527
  %t528 = mul i32 261, 4
  %t529 = getelementptr i8, ptr %t5, i32 %t528
  store i32 0, ptr %t529
  %t530 = mul i32 262, 4
  %t531 = getelementptr i8, ptr %t5, i32 %t530
  store i32 0, ptr %t531
  %t532 = mul i32 263, 4
  %t533 = getelementptr i8, ptr %t5, i32 %t532
  store i32 0, ptr %t533
  %t534 = mul i32 264, 4
  %t535 = getelementptr i8, ptr %t5, i32 %t534
  store i32 0, ptr %t535
  %t536 = mul i32 265, 4
  %t537 = getelementptr i8, ptr %t5, i32 %t536
  store i32 0, ptr %t537
  %t538 = mul i32 266, 4
  %t539 = getelementptr i8, ptr %t5, i32 %t538
  store i32 0, ptr %t539
  %t540 = mul i32 267, 4
  %t541 = getelementptr i8, ptr %t5, i32 %t540
  store i32 0, ptr %t541
  %t542 = mul i32 268, 4
  %t543 = getelementptr i8, ptr %t5, i32 %t542
  store i32 0, ptr %t543
  %t544 = mul i32 269, 4
  %t545 = getelementptr i8, ptr %t5, i32 %t544
  store i32 0, ptr %t545
  %t546 = mul i32 270, 4
  %t547 = getelementptr i8, ptr %t5, i32 %t546
  store i32 0, ptr %t547
  %t548 = mul i32 271, 4
  %t549 = getelementptr i8, ptr %t5, i32 %t548
  store i32 0, ptr %t549
  %t550 = mul i32 272, 4
  %t551 = getelementptr i8, ptr %t5, i32 %t550
  store i32 0, ptr %t551
  %t552 = mul i32 273, 4
  %t553 = getelementptr i8, ptr %t5, i32 %t552
  store i32 0, ptr %t553
  %t554 = mul i32 274, 4
  %t555 = getelementptr i8, ptr %t5, i32 %t554
  store i32 0, ptr %t555
  %t556 = mul i32 275, 4
  %t557 = getelementptr i8, ptr %t5, i32 %t556
  store i32 0, ptr %t557
  %t558 = mul i32 276, 4
  %t559 = getelementptr i8, ptr %t5, i32 %t558
  store i32 0, ptr %t559
  %t560 = mul i32 277, 4
  %t561 = getelementptr i8, ptr %t5, i32 %t560
  store i32 0, ptr %t561
  %t562 = mul i32 278, 4
  %t563 = getelementptr i8, ptr %t5, i32 %t562
  store i32 0, ptr %t563
  %t564 = mul i32 279, 4
  %t565 = getelementptr i8, ptr %t5, i32 %t564
  store i32 0, ptr %t565
  %t566 = mul i32 280, 4
  %t567 = getelementptr i8, ptr %t5, i32 %t566
  store i32 0, ptr %t567
  %t568 = mul i32 281, 4
  %t569 = getelementptr i8, ptr %t5, i32 %t568
  store i32 0, ptr %t569
  %t570 = mul i32 282, 4
  %t571 = getelementptr i8, ptr %t5, i32 %t570
  store i32 0, ptr %t571
  %t572 = mul i32 283, 4
  %t573 = getelementptr i8, ptr %t5, i32 %t572
  store i32 0, ptr %t573
  %t574 = mul i32 284, 4
  %t575 = getelementptr i8, ptr %t5, i32 %t574
  store i32 0, ptr %t575
  %t576 = mul i32 285, 4
  %t577 = getelementptr i8, ptr %t5, i32 %t576
  store i32 0, ptr %t577
  %t578 = mul i32 286, 4
  %t579 = getelementptr i8, ptr %t5, i32 %t578
  store i32 0, ptr %t579
  %t580 = mul i32 287, 4
  %t581 = getelementptr i8, ptr %t5, i32 %t580
  store i32 0, ptr %t581
  %t582 = mul i32 288, 4
  %t583 = getelementptr i8, ptr %t5, i32 %t582
  store i32 0, ptr %t583
  %t584 = mul i32 289, 4
  %t585 = getelementptr i8, ptr %t5, i32 %t584
  store i32 0, ptr %t585
  %t586 = mul i32 290, 4
  %t587 = getelementptr i8, ptr %t5, i32 %t586
  store i32 0, ptr %t587
  %t588 = mul i32 291, 4
  %t589 = getelementptr i8, ptr %t5, i32 %t588
  store i32 0, ptr %t589
  %t590 = mul i32 292, 4
  %t591 = getelementptr i8, ptr %t5, i32 %t590
  store i32 0, ptr %t591
  %t592 = mul i32 293, 4
  %t593 = getelementptr i8, ptr %t5, i32 %t592
  store i32 0, ptr %t593
  %t594 = mul i32 294, 4
  %t595 = getelementptr i8, ptr %t5, i32 %t594
  store i32 0, ptr %t595
  %t596 = mul i32 295, 4
  %t597 = getelementptr i8, ptr %t5, i32 %t596
  store i32 0, ptr %t597
  %t598 = mul i32 296, 4
  %t599 = getelementptr i8, ptr %t5, i32 %t598
  store i32 0, ptr %t599
  %t600 = mul i32 297, 4
  %t601 = getelementptr i8, ptr %t5, i32 %t600
  store i32 0, ptr %t601
  %t602 = mul i32 298, 4
  %t603 = getelementptr i8, ptr %t5, i32 %t602
  store i32 0, ptr %t603
  %t604 = mul i32 299, 4
  %t605 = getelementptr i8, ptr %t5, i32 %t604
  store i32 0, ptr %t605
  %ops.slot606 = alloca ptr
  %ops.owned606 = alloca i1
  store ptr %t2, ptr %ops.slot606
  store i1 true, ptr %ops.owned606
  %t607 = call ptr @malloc(i64 1208)
  %t608 = icmp ne ptr %t607, null
  br i1 %t608, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t609 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t609)
  unreachable
alloc.ok1:
  store i64 300, ptr %t607
  %t610 = getelementptr inbounds i8, ptr %t607, i64 8
  %t611 = mul i32 0, 4
  %t612 = getelementptr i8, ptr %t610, i32 %t611
  store i32 74, ptr %t612
  %t613 = mul i32 1, 4
  %t614 = getelementptr i8, ptr %t610, i32 %t613
  store i32 96, ptr %t614
  %t615 = mul i32 2, 4
  %t616 = getelementptr i8, ptr %t610, i32 %t615
  store i32 87, ptr %t616
  %t617 = mul i32 3, 4
  %t618 = getelementptr i8, ptr %t610, i32 %t617
  store i32 354, ptr %t618
  %t619 = mul i32 4, 4
  %t620 = getelementptr i8, ptr %t610, i32 %t619
  store i32 460, ptr %t620
  %t621 = mul i32 5, 4
  %t622 = getelementptr i8, ptr %t610, i32 %t621
  store i32 317, ptr %t622
  %t623 = mul i32 6, 4
  %t624 = getelementptr i8, ptr %t610, i32 %t623
  store i32 39, ptr %t624
  %t625 = mul i32 7, 4
  %t626 = getelementptr i8, ptr %t610, i32 %t625
  store i32 439, ptr %t626
  %t627 = mul i32 8, 4
  %t628 = getelementptr i8, ptr %t610, i32 %t627
  store i32 181, ptr %t628
  %t629 = mul i32 9, 4
  %t630 = getelementptr i8, ptr %t610, i32 %t629
  store i32 173, ptr %t630
  %t631 = mul i32 10, 4
  %t632 = getelementptr i8, ptr %t610, i32 %t631
  store i32 22, ptr %t632
  %t633 = mul i32 11, 4
  %t634 = getelementptr i8, ptr %t610, i32 %t633
  store i32 236, ptr %t634
  %t635 = mul i32 12, 4
  %t636 = getelementptr i8, ptr %t610, i32 %t635
  store i32 99, ptr %t636
  %t637 = mul i32 13, 4
  %t638 = getelementptr i8, ptr %t610, i32 %t637
  store i32 93, ptr %t638
  %t639 = mul i32 14, 4
  %t640 = getelementptr i8, ptr %t610, i32 %t639
  store i32 484, ptr %t640
  %t641 = mul i32 15, 4
  %t642 = getelementptr i8, ptr %t610, i32 %t641
  store i32 425, ptr %t642
  %t643 = mul i32 16, 4
  %t644 = getelementptr i8, ptr %t610, i32 %t643
  store i32 319, ptr %t644
  %t645 = mul i32 17, 4
  %t646 = getelementptr i8, ptr %t610, i32 %t645
  store i32 114, ptr %t646
  %t647 = mul i32 18, 4
  %t648 = getelementptr i8, ptr %t610, i32 %t647
  store i32 264, ptr %t648
  %t649 = mul i32 19, 4
  %t650 = getelementptr i8, ptr %t610, i32 %t649
  store i32 73, ptr %t650
  %t651 = mul i32 20, 4
  %t652 = getelementptr i8, ptr %t610, i32 %t651
  store i32 346, ptr %t652
  %t653 = mul i32 21, 4
  %t654 = getelementptr i8, ptr %t610, i32 %t653
  store i32 313, ptr %t654
  %t655 = mul i32 22, 4
  %t656 = getelementptr i8, ptr %t610, i32 %t655
  store i32 48, ptr %t656
  %t657 = mul i32 23, 4
  %t658 = getelementptr i8, ptr %t610, i32 %t657
  store i32 352, ptr %t658
  %t659 = mul i32 24, 4
  %t660 = getelementptr i8, ptr %t610, i32 %t659
  store i32 443, ptr %t660
  %t661 = mul i32 25, 4
  %t662 = getelementptr i8, ptr %t610, i32 %t661
  store i32 28, ptr %t662
  %t663 = mul i32 26, 4
  %t664 = getelementptr i8, ptr %t610, i32 %t663
  store i32 352, ptr %t664
  %t665 = mul i32 27, 4
  %t666 = getelementptr i8, ptr %t610, i32 %t665
  store i32 123, ptr %t666
  %t667 = mul i32 28, 4
  %t668 = getelementptr i8, ptr %t610, i32 %t667
  store i32 119, ptr %t668
  %t669 = mul i32 29, 4
  %t670 = getelementptr i8, ptr %t610, i32 %t669
  store i32 79, ptr %t670
  %t671 = mul i32 30, 4
  %t672 = getelementptr i8, ptr %t610, i32 %t671
  store i32 247, ptr %t672
  %t673 = mul i32 31, 4
  %t674 = getelementptr i8, ptr %t610, i32 %t673
  store i32 490, ptr %t674
  %t675 = mul i32 32, 4
  %t676 = getelementptr i8, ptr %t610, i32 %t675
  store i32 253, ptr %t676
  %t677 = mul i32 33, 4
  %t678 = getelementptr i8, ptr %t610, i32 %t677
  store i32 362, ptr %t678
  %t679 = mul i32 34, 4
  %t680 = getelementptr i8, ptr %t610, i32 %t679
  store i32 179, ptr %t680
  %t681 = mul i32 35, 4
  %t682 = getelementptr i8, ptr %t610, i32 %t681
  store i32 162, ptr %t682
  %t683 = mul i32 36, 4
  %t684 = getelementptr i8, ptr %t610, i32 %t683
  store i32 421, ptr %t684
  %t685 = mul i32 37, 4
  %t686 = getelementptr i8, ptr %t610, i32 %t685
  store i32 303, ptr %t686
  %t687 = mul i32 38, 4
  %t688 = getelementptr i8, ptr %t610, i32 %t687
  store i32 13, ptr %t688
  %t689 = mul i32 39, 4
  %t690 = getelementptr i8, ptr %t610, i32 %t689
  store i32 328, ptr %t690
  %t691 = mul i32 40, 4
  %t692 = getelementptr i8, ptr %t610, i32 %t691
  store i32 339, ptr %t692
  %t693 = mul i32 41, 4
  %t694 = getelementptr i8, ptr %t610, i32 %t693
  store i32 315, ptr %t694
  %t695 = mul i32 42, 4
  %t696 = getelementptr i8, ptr %t610, i32 %t695
  store i32 149, ptr %t696
  %t697 = mul i32 43, 4
  %t698 = getelementptr i8, ptr %t610, i32 %t697
  store i32 368, ptr %t698
  %t699 = mul i32 44, 4
  %t700 = getelementptr i8, ptr %t610, i32 %t699
  store i32 489, ptr %t700
  %t701 = mul i32 45, 4
  %t702 = getelementptr i8, ptr %t610, i32 %t701
  store i32 75, ptr %t702
  %t703 = mul i32 46, 4
  %t704 = getelementptr i8, ptr %t610, i32 %t703
  store i32 367, ptr %t704
  %t705 = mul i32 47, 4
  %t706 = getelementptr i8, ptr %t610, i32 %t705
  store i32 481, ptr %t706
  %t707 = mul i32 48, 4
  %t708 = getelementptr i8, ptr %t610, i32 %t707
  store i32 369, ptr %t708
  %t709 = mul i32 49, 4
  %t710 = getelementptr i8, ptr %t610, i32 %t709
  store i32 246, ptr %t710
  %t711 = mul i32 50, 4
  %t712 = getelementptr i8, ptr %t610, i32 %t711
  store i32 304, ptr %t712
  %t713 = mul i32 51, 4
  %t714 = getelementptr i8, ptr %t610, i32 %t713
  store i32 250, ptr %t714
  %t715 = mul i32 52, 4
  %t716 = getelementptr i8, ptr %t610, i32 %t715
  store i32 435, ptr %t716
  %t717 = mul i32 53, 4
  %t718 = getelementptr i8, ptr %t610, i32 %t717
  store i32 101, ptr %t718
  %t719 = mul i32 54, 4
  %t720 = getelementptr i8, ptr %t610, i32 %t719
  store i32 60, ptr %t720
  %t721 = mul i32 55, 4
  %t722 = getelementptr i8, ptr %t610, i32 %t721
  store i32 74, ptr %t722
  %t723 = mul i32 56, 4
  %t724 = getelementptr i8, ptr %t610, i32 %t723
  store i32 199, ptr %t724
  %t725 = mul i32 57, 4
  %t726 = getelementptr i8, ptr %t610, i32 %t725
  store i32 67, ptr %t726
  %t727 = mul i32 58, 4
  %t728 = getelementptr i8, ptr %t610, i32 %t727
  store i32 8, ptr %t728
  %t729 = mul i32 59, 4
  %t730 = getelementptr i8, ptr %t610, i32 %t729
  store i32 40, ptr %t730
  %t731 = mul i32 60, 4
  %t732 = getelementptr i8, ptr %t610, i32 %t731
  store i32 429, ptr %t732
  %t733 = mul i32 61, 4
  %t734 = getelementptr i8, ptr %t610, i32 %t733
  store i32 122, ptr %t734
  %t735 = mul i32 62, 4
  %t736 = getelementptr i8, ptr %t610, i32 %t735
  store i32 239, ptr %t736
  %t737 = mul i32 63, 4
  %t738 = getelementptr i8, ptr %t610, i32 %t737
  store i32 166, ptr %t738
  %t739 = mul i32 64, 4
  %t740 = getelementptr i8, ptr %t610, i32 %t739
  store i32 72, ptr %t740
  %t741 = mul i32 65, 4
  %t742 = getelementptr i8, ptr %t610, i32 %t741
  store i32 162, ptr %t742
  %t743 = mul i32 66, 4
  %t744 = getelementptr i8, ptr %t610, i32 %t743
  store i32 122, ptr %t744
  %t745 = mul i32 67, 4
  %t746 = getelementptr i8, ptr %t610, i32 %t745
  store i32 88, ptr %t746
  %t747 = mul i32 68, 4
  %t748 = getelementptr i8, ptr %t610, i32 %t747
  store i32 313, ptr %t748
  %t749 = mul i32 69, 4
  %t750 = getelementptr i8, ptr %t610, i32 %t749
  store i32 264, ptr %t750
  %t751 = mul i32 70, 4
  %t752 = getelementptr i8, ptr %t610, i32 %t751
  store i32 102, ptr %t752
  %t753 = mul i32 71, 4
  %t754 = getelementptr i8, ptr %t610, i32 %t753
  store i32 139, ptr %t754
  %t755 = mul i32 72, 4
  %t756 = getelementptr i8, ptr %t610, i32 %t755
  store i32 253, ptr %t756
  %t757 = mul i32 73, 4
  %t758 = getelementptr i8, ptr %t610, i32 %t757
  store i32 295, ptr %t758
  %t759 = mul i32 74, 4
  %t760 = getelementptr i8, ptr %t610, i32 %t759
  store i32 92, ptr %t760
  %t761 = mul i32 75, 4
  %t762 = getelementptr i8, ptr %t610, i32 %t761
  store i32 299, ptr %t762
  %t763 = mul i32 76, 4
  %t764 = getelementptr i8, ptr %t610, i32 %t763
  store i32 301, ptr %t764
  %t765 = mul i32 77, 4
  %t766 = getelementptr i8, ptr %t610, i32 %t765
  store i32 9, ptr %t766
  %t767 = mul i32 78, 4
  %t768 = getelementptr i8, ptr %t610, i32 %t767
  store i32 47, ptr %t768
  %t769 = mul i32 79, 4
  %t770 = getelementptr i8, ptr %t610, i32 %t769
  store i32 127, ptr %t770
  %t771 = mul i32 80, 4
  %t772 = getelementptr i8, ptr %t610, i32 %t771
  store i32 184, ptr %t772
  %t773 = mul i32 81, 4
  %t774 = getelementptr i8, ptr %t610, i32 %t773
  store i32 494, ptr %t774
  %t775 = mul i32 82, 4
  %t776 = getelementptr i8, ptr %t610, i32 %t775
  store i32 173, ptr %t776
  %t777 = mul i32 83, 4
  %t778 = getelementptr i8, ptr %t610, i32 %t777
  store i32 15, ptr %t778
  %t779 = mul i32 84, 4
  %t780 = getelementptr i8, ptr %t610, i32 %t779
  store i32 120, ptr %t780
  %t781 = mul i32 85, 4
  %t782 = getelementptr i8, ptr %t610, i32 %t781
  store i32 53, ptr %t782
  %t783 = mul i32 86, 4
  %t784 = getelementptr i8, ptr %t610, i32 %t783
  store i32 340, ptr %t784
  %t785 = mul i32 87, 4
  %t786 = getelementptr i8, ptr %t610, i32 %t785
  store i32 418, ptr %t786
  %t787 = mul i32 88, 4
  %t788 = getelementptr i8, ptr %t610, i32 %t787
  store i32 158, ptr %t788
  %t789 = mul i32 89, 4
  %t790 = getelementptr i8, ptr %t610, i32 %t789
  store i32 481, ptr %t790
  %t791 = mul i32 90, 4
  %t792 = getelementptr i8, ptr %t610, i32 %t791
  store i32 62, ptr %t792
  %t793 = mul i32 91, 4
  %t794 = getelementptr i8, ptr %t610, i32 %t793
  store i32 430, ptr %t794
  %t795 = mul i32 92, 4
  %t796 = getelementptr i8, ptr %t610, i32 %t795
  store i32 155, ptr %t796
  %t797 = mul i32 93, 4
  %t798 = getelementptr i8, ptr %t610, i32 %t797
  store i32 247, ptr %t798
  %t799 = mul i32 94, 4
  %t800 = getelementptr i8, ptr %t610, i32 %t799
  store i32 256, ptr %t800
  %t801 = mul i32 95, 4
  %t802 = getelementptr i8, ptr %t610, i32 %t801
  store i32 334, ptr %t802
  %t803 = mul i32 96, 4
  %t804 = getelementptr i8, ptr %t610, i32 %t803
  store i32 446, ptr %t804
  %t805 = mul i32 97, 4
  %t806 = getelementptr i8, ptr %t610, i32 %t805
  store i32 76, ptr %t806
  %t807 = mul i32 98, 4
  %t808 = getelementptr i8, ptr %t610, i32 %t807
  store i32 43, ptr %t808
  %t809 = mul i32 99, 4
  %t810 = getelementptr i8, ptr %t610, i32 %t809
  store i32 485, ptr %t810
  %t811 = mul i32 100, 4
  %t812 = getelementptr i8, ptr %t610, i32 %t811
  store i32 117, ptr %t812
  %t813 = mul i32 101, 4
  %t814 = getelementptr i8, ptr %t610, i32 %t813
  store i32 474, ptr %t814
  %t815 = mul i32 102, 4
  %t816 = getelementptr i8, ptr %t610, i32 %t815
  store i32 261, ptr %t816
  %t817 = mul i32 103, 4
  %t818 = getelementptr i8, ptr %t610, i32 %t817
  store i32 166, ptr %t818
  %t819 = mul i32 104, 4
  %t820 = getelementptr i8, ptr %t610, i32 %t819
  store i32 480, ptr %t820
  %t821 = mul i32 105, 4
  %t822 = getelementptr i8, ptr %t610, i32 %t821
  store i32 95, ptr %t822
  %t823 = mul i32 106, 4
  %t824 = getelementptr i8, ptr %t610, i32 %t823
  store i32 149, ptr %t824
  %t825 = mul i32 107, 4
  %t826 = getelementptr i8, ptr %t610, i32 %t825
  store i32 299, ptr %t826
  %t827 = mul i32 108, 4
  %t828 = getelementptr i8, ptr %t610, i32 %t827
  store i32 188, ptr %t828
  %t829 = mul i32 109, 4
  %t830 = getelementptr i8, ptr %t610, i32 %t829
  store i32 79, ptr %t830
  %t831 = mul i32 110, 4
  %t832 = getelementptr i8, ptr %t610, i32 %t831
  store i32 137, ptr %t832
  %t833 = mul i32 111, 4
  %t834 = getelementptr i8, ptr %t610, i32 %t833
  store i32 82, ptr %t834
  %t835 = mul i32 112, 4
  %t836 = getelementptr i8, ptr %t610, i32 %t835
  store i32 499, ptr %t836
  %t837 = mul i32 113, 4
  %t838 = getelementptr i8, ptr %t610, i32 %t837
  store i32 249, ptr %t838
  %t839 = mul i32 114, 4
  %t840 = getelementptr i8, ptr %t610, i32 %t839
  store i32 333, ptr %t840
  %t841 = mul i32 115, 4
  %t842 = getelementptr i8, ptr %t610, i32 %t841
  store i32 42, ptr %t842
  %t843 = mul i32 116, 4
  %t844 = getelementptr i8, ptr %t610, i32 %t843
  store i32 197, ptr %t844
  %t845 = mul i32 117, 4
  %t846 = getelementptr i8, ptr %t610, i32 %t845
  store i32 249, ptr %t846
  %t847 = mul i32 118, 4
  %t848 = getelementptr i8, ptr %t610, i32 %t847
  store i32 155, ptr %t848
  %t849 = mul i32 119, 4
  %t850 = getelementptr i8, ptr %t610, i32 %t849
  store i32 496, ptr %t850
  %t851 = mul i32 120, 4
  %t852 = getelementptr i8, ptr %t610, i32 %t851
  store i32 203, ptr %t852
  %t853 = mul i32 121, 4
  %t854 = getelementptr i8, ptr %t610, i32 %t853
  store i32 63, ptr %t854
  %t855 = mul i32 122, 4
  %t856 = getelementptr i8, ptr %t610, i32 %t855
  store i32 110, ptr %t856
  %t857 = mul i32 123, 4
  %t858 = getelementptr i8, ptr %t610, i32 %t857
  store i32 381, ptr %t858
  %t859 = mul i32 124, 4
  %t860 = getelementptr i8, ptr %t610, i32 %t859
  store i32 264, ptr %t860
  %t861 = mul i32 125, 4
  %t862 = getelementptr i8, ptr %t610, i32 %t861
  store i32 458, ptr %t862
  %t863 = mul i32 126, 4
  %t864 = getelementptr i8, ptr %t610, i32 %t863
  store i32 237, ptr %t864
  %t865 = mul i32 127, 4
  %t866 = getelementptr i8, ptr %t610, i32 %t865
  store i32 30, ptr %t866
  %t867 = mul i32 128, 4
  %t868 = getelementptr i8, ptr %t610, i32 %t867
  store i32 406, ptr %t868
  %t869 = mul i32 129, 4
  %t870 = getelementptr i8, ptr %t610, i32 %t869
  store i32 296, ptr %t870
  %t871 = mul i32 130, 4
  %t872 = getelementptr i8, ptr %t610, i32 %t871
  store i32 210, ptr %t872
  %t873 = mul i32 131, 4
  %t874 = getelementptr i8, ptr %t610, i32 %t873
  store i32 344, ptr %t874
  %t875 = mul i32 132, 4
  %t876 = getelementptr i8, ptr %t610, i32 %t875
  store i32 449, ptr %t876
  %t877 = mul i32 133, 4
  %t878 = getelementptr i8, ptr %t610, i32 %t877
  store i32 332, ptr %t878
  %t879 = mul i32 134, 4
  %t880 = getelementptr i8, ptr %t610, i32 %t879
  store i32 92, ptr %t880
  %t881 = mul i32 135, 4
  %t882 = getelementptr i8, ptr %t610, i32 %t881
  store i32 364, ptr %t882
  %t883 = mul i32 136, 4
  %t884 = getelementptr i8, ptr %t610, i32 %t883
  store i32 215, ptr %t884
  %t885 = mul i32 137, 4
  %t886 = getelementptr i8, ptr %t610, i32 %t885
  store i32 311, ptr %t886
  %t887 = mul i32 138, 4
  %t888 = getelementptr i8, ptr %t610, i32 %t887
  store i32 237, ptr %t888
  %t889 = mul i32 139, 4
  %t890 = getelementptr i8, ptr %t610, i32 %t889
  store i32 250, ptr %t890
  %t891 = mul i32 140, 4
  %t892 = getelementptr i8, ptr %t610, i32 %t891
  store i32 415, ptr %t892
  %t893 = mul i32 141, 4
  %t894 = getelementptr i8, ptr %t610, i32 %t893
  store i32 81, ptr %t894
  %t895 = mul i32 142, 4
  %t896 = getelementptr i8, ptr %t610, i32 %t895
  store i32 389, ptr %t896
  %t897 = mul i32 143, 4
  %t898 = getelementptr i8, ptr %t610, i32 %t897
  store i32 183, ptr %t898
  %t899 = mul i32 144, 4
  %t900 = getelementptr i8, ptr %t610, i32 %t899
  store i32 151, ptr %t900
  %t901 = mul i32 145, 4
  %t902 = getelementptr i8, ptr %t610, i32 %t901
  store i32 10, ptr %t902
  %t903 = mul i32 146, 4
  %t904 = getelementptr i8, ptr %t610, i32 %t903
  store i32 350, ptr %t904
  %t905 = mul i32 147, 4
  %t906 = getelementptr i8, ptr %t610, i32 %t905
  store i32 130, ptr %t906
  %t907 = mul i32 148, 4
  %t908 = getelementptr i8, ptr %t610, i32 %t907
  store i32 93, ptr %t908
  %t909 = mul i32 149, 4
  %t910 = getelementptr i8, ptr %t610, i32 %t909
  store i32 395, ptr %t910
  %t911 = mul i32 150, 4
  %t912 = getelementptr i8, ptr %t610, i32 %t911
  store i32 416, ptr %t912
  %t913 = mul i32 151, 4
  %t914 = getelementptr i8, ptr %t610, i32 %t913
  store i32 69, ptr %t914
  %t915 = mul i32 152, 4
  %t916 = getelementptr i8, ptr %t610, i32 %t915
  store i32 330, ptr %t916
  %t917 = mul i32 153, 4
  %t918 = getelementptr i8, ptr %t610, i32 %t917
  store i32 224, ptr %t918
  %t919 = mul i32 154, 4
  %t920 = getelementptr i8, ptr %t610, i32 %t919
  store i32 383, ptr %t920
  %t921 = mul i32 155, 4
  %t922 = getelementptr i8, ptr %t610, i32 %t921
  store i32 89, ptr %t922
  %t923 = mul i32 156, 4
  %t924 = getelementptr i8, ptr %t610, i32 %t923
  store i32 333, ptr %t924
  %t925 = mul i32 157, 4
  %t926 = getelementptr i8, ptr %t610, i32 %t925
  store i32 364, ptr %t926
  %t927 = mul i32 158, 4
  %t928 = getelementptr i8, ptr %t610, i32 %t927
  store i32 227, ptr %t928
  %t929 = mul i32 159, 4
  %t930 = getelementptr i8, ptr %t610, i32 %t929
  store i32 407, ptr %t930
  %t931 = mul i32 160, 4
  %t932 = getelementptr i8, ptr %t610, i32 %t931
  store i32 119, ptr %t932
  %t933 = mul i32 161, 4
  %t934 = getelementptr i8, ptr %t610, i32 %t933
  store i32 139, ptr %t934
  %t935 = mul i32 162, 4
  %t936 = getelementptr i8, ptr %t610, i32 %t935
  store i32 2, ptr %t936
  %t937 = mul i32 163, 4
  %t938 = getelementptr i8, ptr %t610, i32 %t937
  store i32 258, ptr %t938
  %t939 = mul i32 164, 4
  %t940 = getelementptr i8, ptr %t610, i32 %t939
  store i32 41, ptr %t940
  %t941 = mul i32 165, 4
  %t942 = getelementptr i8, ptr %t610, i32 %t941
  store i32 352, ptr %t942
  %t943 = mul i32 166, 4
  %t944 = getelementptr i8, ptr %t610, i32 %t943
  store i32 291, ptr %t944
  %t945 = mul i32 167, 4
  %t946 = getelementptr i8, ptr %t610, i32 %t945
  store i32 279, ptr %t946
  %t947 = mul i32 168, 4
  %t948 = getelementptr i8, ptr %t610, i32 %t947
  store i32 269, ptr %t948
  %t949 = mul i32 169, 4
  %t950 = getelementptr i8, ptr %t610, i32 %t949
  store i32 177, ptr %t950
  %t951 = mul i32 170, 4
  %t952 = getelementptr i8, ptr %t610, i32 %t951
  store i32 407, ptr %t952
  %t953 = mul i32 171, 4
  %t954 = getelementptr i8, ptr %t610, i32 %t953
  store i32 175, ptr %t954
  %t955 = mul i32 172, 4
  %t956 = getelementptr i8, ptr %t610, i32 %t955
  store i32 372, ptr %t956
  %t957 = mul i32 173, 4
  %t958 = getelementptr i8, ptr %t610, i32 %t957
  store i32 446, ptr %t958
  %t959 = mul i32 174, 4
  %t960 = getelementptr i8, ptr %t610, i32 %t959
  store i32 167, ptr %t960
  %t961 = mul i32 175, 4
  %t962 = getelementptr i8, ptr %t610, i32 %t961
  store i32 401, ptr %t962
  %t963 = mul i32 176, 4
  %t964 = getelementptr i8, ptr %t610, i32 %t963
  store i32 115, ptr %t964
  %t965 = mul i32 177, 4
  %t966 = getelementptr i8, ptr %t610, i32 %t965
  store i32 417, ptr %t966
  %t967 = mul i32 178, 4
  %t968 = getelementptr i8, ptr %t610, i32 %t967
  store i32 425, ptr %t968
  %t969 = mul i32 179, 4
  %t970 = getelementptr i8, ptr %t610, i32 %t969
  store i32 191, ptr %t970
  %t971 = mul i32 180, 4
  %t972 = getelementptr i8, ptr %t610, i32 %t971
  store i32 357, ptr %t972
  %t973 = mul i32 181, 4
  %t974 = getelementptr i8, ptr %t610, i32 %t973
  store i32 331, ptr %t974
  %t975 = mul i32 182, 4
  %t976 = getelementptr i8, ptr %t610, i32 %t975
  store i32 150, ptr %t976
  %t977 = mul i32 183, 4
  %t978 = getelementptr i8, ptr %t610, i32 %t977
  store i32 500, ptr %t978
  %t979 = mul i32 184, 4
  %t980 = getelementptr i8, ptr %t610, i32 %t979
  store i32 175, ptr %t980
  %t981 = mul i32 185, 4
  %t982 = getelementptr i8, ptr %t610, i32 %t981
  store i32 4, ptr %t982
  %t983 = mul i32 186, 4
  %t984 = getelementptr i8, ptr %t610, i32 %t983
  store i32 230, ptr %t984
  %t985 = mul i32 187, 4
  %t986 = getelementptr i8, ptr %t610, i32 %t985
  store i32 385, ptr %t986
  %t987 = mul i32 188, 4
  %t988 = getelementptr i8, ptr %t610, i32 %t987
  store i32 66, ptr %t988
  %t989 = mul i32 189, 4
  %t990 = getelementptr i8, ptr %t610, i32 %t989
  store i32 209, ptr %t990
  %t991 = mul i32 190, 4
  %t992 = getelementptr i8, ptr %t610, i32 %t991
  store i32 419, ptr %t992
  %t993 = mul i32 191, 4
  %t994 = getelementptr i8, ptr %t610, i32 %t993
  store i32 240, ptr %t994
  %t995 = mul i32 192, 4
  %t996 = getelementptr i8, ptr %t610, i32 %t995
  store i32 359, ptr %t996
  %t997 = mul i32 193, 4
  %t998 = getelementptr i8, ptr %t610, i32 %t997
  store i32 44, ptr %t998
  %t999 = mul i32 194, 4
  %t1000 = getelementptr i8, ptr %t610, i32 %t999
  store i32 435, ptr %t1000
  %t1001 = mul i32 195, 4
  %t1002 = getelementptr i8, ptr %t610, i32 %t1001
  store i32 474, ptr %t1002
  %t1003 = mul i32 196, 4
  %t1004 = getelementptr i8, ptr %t610, i32 %t1003
  store i32 264, ptr %t1004
  %t1005 = mul i32 197, 4
  %t1006 = getelementptr i8, ptr %t610, i32 %t1005
  store i32 194, ptr %t1006
  %t1007 = mul i32 198, 4
  %t1008 = getelementptr i8, ptr %t610, i32 %t1007
  store i32 213, ptr %t1008
  %t1009 = mul i32 199, 4
  %t1010 = getelementptr i8, ptr %t610, i32 %t1009
  store i32 106, ptr %t1010
  %t1011 = mul i32 200, 4
  %t1012 = getelementptr i8, ptr %t610, i32 %t1011
  store i32 91, ptr %t1012
  %t1013 = mul i32 201, 4
  %t1014 = getelementptr i8, ptr %t610, i32 %t1013
  store i32 28, ptr %t1014
  %t1015 = mul i32 202, 4
  %t1016 = getelementptr i8, ptr %t610, i32 %t1015
  store i32 308, ptr %t1016
  %t1017 = mul i32 203, 4
  %t1018 = getelementptr i8, ptr %t610, i32 %t1017
  store i32 203, ptr %t1018
  %t1019 = mul i32 204, 4
  %t1020 = getelementptr i8, ptr %t610, i32 %t1019
  store i32 84, ptr %t1020
  %t1021 = mul i32 205, 4
  %t1022 = getelementptr i8, ptr %t610, i32 %t1021
  store i32 236, ptr %t1022
  %t1023 = mul i32 206, 4
  %t1024 = getelementptr i8, ptr %t610, i32 %t1023
  store i32 472, ptr %t1024
  %t1025 = mul i32 207, 4
  %t1026 = getelementptr i8, ptr %t610, i32 %t1025
  store i32 326, ptr %t1026
  %t1027 = mul i32 208, 4
  %t1028 = getelementptr i8, ptr %t610, i32 %t1027
  store i32 484, ptr %t1028
  %t1029 = mul i32 209, 4
  %t1030 = getelementptr i8, ptr %t610, i32 %t1029
  store i32 219, ptr %t1030
  %t1031 = mul i32 210, 4
  %t1032 = getelementptr i8, ptr %t610, i32 %t1031
  store i32 378, ptr %t1032
  %t1033 = mul i32 211, 4
  %t1034 = getelementptr i8, ptr %t610, i32 %t1033
  store i32 271, ptr %t1034
  %t1035 = mul i32 212, 4
  %t1036 = getelementptr i8, ptr %t610, i32 %t1035
  store i32 162, ptr %t1036
  %t1037 = mul i32 213, 4
  %t1038 = getelementptr i8, ptr %t610, i32 %t1037
  store i32 17, ptr %t1038
  %t1039 = mul i32 214, 4
  %t1040 = getelementptr i8, ptr %t610, i32 %t1039
  store i32 0, ptr %t1040
  %t1041 = mul i32 215, 4
  %t1042 = getelementptr i8, ptr %t610, i32 %t1041
  store i32 294, ptr %t1042
  %t1043 = mul i32 216, 4
  %t1044 = getelementptr i8, ptr %t610, i32 %t1043
  store i32 482, ptr %t1044
  %t1045 = mul i32 217, 4
  %t1046 = getelementptr i8, ptr %t610, i32 %t1045
  store i32 59, ptr %t1046
  %t1047 = mul i32 218, 4
  %t1048 = getelementptr i8, ptr %t610, i32 %t1047
  store i32 136, ptr %t1048
  %t1049 = mul i32 219, 4
  %t1050 = getelementptr i8, ptr %t610, i32 %t1049
  store i32 216, ptr %t1050
  %t1051 = mul i32 220, 4
  %t1052 = getelementptr i8, ptr %t610, i32 %t1051
  store i32 289, ptr %t1052
  %t1053 = mul i32 221, 4
  %t1054 = getelementptr i8, ptr %t610, i32 %t1053
  store i32 357, ptr %t1054
  %t1055 = mul i32 222, 4
  %t1056 = getelementptr i8, ptr %t610, i32 %t1055
  store i32 110, ptr %t1056
  %t1057 = mul i32 223, 4
  %t1058 = getelementptr i8, ptr %t610, i32 %t1057
  store i32 442, ptr %t1058
  %t1059 = mul i32 224, 4
  %t1060 = getelementptr i8, ptr %t610, i32 %t1059
  store i32 37, ptr %t1060
  %t1061 = mul i32 225, 4
  %t1062 = getelementptr i8, ptr %t610, i32 %t1061
  store i32 90, ptr %t1062
  %t1063 = mul i32 226, 4
  %t1064 = getelementptr i8, ptr %t610, i32 %t1063
  store i32 147, ptr %t1064
  %t1065 = mul i32 227, 4
  %t1066 = getelementptr i8, ptr %t610, i32 %t1065
  store i32 343, ptr %t1066
  %t1067 = mul i32 228, 4
  %t1068 = getelementptr i8, ptr %t610, i32 %t1067
  store i32 97, ptr %t1068
  %t1069 = mul i32 229, 4
  %t1070 = getelementptr i8, ptr %t610, i32 %t1069
  store i32 118, ptr %t1070
  %t1071 = mul i32 230, 4
  %t1072 = getelementptr i8, ptr %t610, i32 %t1071
  store i32 314, ptr %t1072
  %t1073 = mul i32 231, 4
  %t1074 = getelementptr i8, ptr %t610, i32 %t1073
  store i32 146, ptr %t1074
  %t1075 = mul i32 232, 4
  %t1076 = getelementptr i8, ptr %t610, i32 %t1075
  store i32 231, ptr %t1076
  %t1077 = mul i32 233, 4
  %t1078 = getelementptr i8, ptr %t610, i32 %t1077
  store i32 354, ptr %t1078
  %t1079 = mul i32 234, 4
  %t1080 = getelementptr i8, ptr %t610, i32 %t1079
  store i32 238, ptr %t1080
  %t1081 = mul i32 235, 4
  %t1082 = getelementptr i8, ptr %t610, i32 %t1081
  store i32 110, ptr %t1082
  %t1083 = mul i32 236, 4
  %t1084 = getelementptr i8, ptr %t610, i32 %t1083
  store i32 190, ptr %t1084
  %t1085 = mul i32 237, 4
  %t1086 = getelementptr i8, ptr %t610, i32 %t1085
  store i32 115, ptr %t1086
  %t1087 = mul i32 238, 4
  %t1088 = getelementptr i8, ptr %t610, i32 %t1087
  store i32 414, ptr %t1088
  %t1089 = mul i32 239, 4
  %t1090 = getelementptr i8, ptr %t610, i32 %t1089
  store i32 183, ptr %t1090
  %t1091 = mul i32 240, 4
  %t1092 = getelementptr i8, ptr %t610, i32 %t1091
  store i32 476, ptr %t1092
  %t1093 = mul i32 241, 4
  %t1094 = getelementptr i8, ptr %t610, i32 %t1093
  store i32 303, ptr %t1094
  %t1095 = mul i32 242, 4
  %t1096 = getelementptr i8, ptr %t610, i32 %t1095
  store i32 156, ptr %t1096
  %t1097 = mul i32 243, 4
  %t1098 = getelementptr i8, ptr %t610, i32 %t1097
  store i32 49, ptr %t1098
  %t1099 = mul i32 244, 4
  %t1100 = getelementptr i8, ptr %t610, i32 %t1099
  store i32 304, ptr %t1100
  %t1101 = mul i32 245, 4
  %t1102 = getelementptr i8, ptr %t610, i32 %t1101
  store i32 27, ptr %t1102
  %t1103 = mul i32 246, 4
  %t1104 = getelementptr i8, ptr %t610, i32 %t1103
  store i32 242, ptr %t1104
  %t1105 = mul i32 247, 4
  %t1106 = getelementptr i8, ptr %t610, i32 %t1105
  store i32 73, ptr %t1106
  %t1107 = mul i32 248, 4
  %t1108 = getelementptr i8, ptr %t610, i32 %t1107
  store i32 132, ptr %t1108
  %t1109 = mul i32 249, 4
  %t1110 = getelementptr i8, ptr %t610, i32 %t1109
  store i32 177, ptr %t1110
  %t1111 = mul i32 250, 4
  %t1112 = getelementptr i8, ptr %t610, i32 %t1111
  store i32 198, ptr %t1112
  %t1113 = mul i32 251, 4
  %t1114 = getelementptr i8, ptr %t610, i32 %t1113
  store i32 166, ptr %t1114
  %t1115 = mul i32 252, 4
  %t1116 = getelementptr i8, ptr %t610, i32 %t1115
  store i32 466, ptr %t1116
  %t1117 = mul i32 253, 4
  %t1118 = getelementptr i8, ptr %t610, i32 %t1117
  store i32 297, ptr %t1118
  %t1119 = mul i32 254, 4
  %t1120 = getelementptr i8, ptr %t610, i32 %t1119
  store i32 241, ptr %t1120
  %t1121 = mul i32 255, 4
  %t1122 = getelementptr i8, ptr %t610, i32 %t1121
  store i32 35, ptr %t1122
  %t1123 = mul i32 256, 4
  %t1124 = getelementptr i8, ptr %t610, i32 %t1123
  store i32 188, ptr %t1124
  %t1125 = mul i32 257, 4
  %t1126 = getelementptr i8, ptr %t610, i32 %t1125
  store i32 462, ptr %t1126
  %t1127 = mul i32 258, 4
  %t1128 = getelementptr i8, ptr %t610, i32 %t1127
  store i32 387, ptr %t1128
  %t1129 = mul i32 259, 4
  %t1130 = getelementptr i8, ptr %t610, i32 %t1129
  store i32 352, ptr %t1130
  %t1131 = mul i32 260, 4
  %t1132 = getelementptr i8, ptr %t610, i32 %t1131
  store i32 156, ptr %t1132
  %t1133 = mul i32 261, 4
  %t1134 = getelementptr i8, ptr %t610, i32 %t1133
  store i32 24, ptr %t1134
  %t1135 = mul i32 262, 4
  %t1136 = getelementptr i8, ptr %t610, i32 %t1135
  store i32 175, ptr %t1136
  %t1137 = mul i32 263, 4
  %t1138 = getelementptr i8, ptr %t610, i32 %t1137
  store i32 347, ptr %t1138
  %t1139 = mul i32 264, 4
  %t1140 = getelementptr i8, ptr %t610, i32 %t1139
  store i32 392, ptr %t1140
  %t1141 = mul i32 265, 4
  %t1142 = getelementptr i8, ptr %t610, i32 %t1141
  store i32 248, ptr %t1142
  %t1143 = mul i32 266, 4
  %t1144 = getelementptr i8, ptr %t610, i32 %t1143
  store i32 121, ptr %t1144
  %t1145 = mul i32 267, 4
  %t1146 = getelementptr i8, ptr %t610, i32 %t1145
  store i32 279, ptr %t1146
  %t1147 = mul i32 268, 4
  %t1148 = getelementptr i8, ptr %t610, i32 %t1147
  store i32 454, ptr %t1148
  %t1149 = mul i32 269, 4
  %t1150 = getelementptr i8, ptr %t610, i32 %t1149
  store i32 394, ptr %t1150
  %t1151 = mul i32 270, 4
  %t1152 = getelementptr i8, ptr %t610, i32 %t1151
  store i32 246, ptr %t1152
  %t1153 = mul i32 271, 4
  %t1154 = getelementptr i8, ptr %t610, i32 %t1153
  store i32 303, ptr %t1154
  %t1155 = mul i32 272, 4
  %t1156 = getelementptr i8, ptr %t610, i32 %t1155
  store i32 452, ptr %t1156
  %t1157 = mul i32 273, 4
  %t1158 = getelementptr i8, ptr %t610, i32 %t1157
  store i32 166, ptr %t1158
  %t1159 = mul i32 274, 4
  %t1160 = getelementptr i8, ptr %t610, i32 %t1159
  store i32 334, ptr %t1160
  %t1161 = mul i32 275, 4
  %t1162 = getelementptr i8, ptr %t610, i32 %t1161
  store i32 312, ptr %t1162
  %t1163 = mul i32 276, 4
  %t1164 = getelementptr i8, ptr %t610, i32 %t1163
  store i32 210, ptr %t1164
  %t1165 = mul i32 277, 4
  %t1166 = getelementptr i8, ptr %t610, i32 %t1165
  store i32 88, ptr %t1166
  %t1167 = mul i32 278, 4
  %t1168 = getelementptr i8, ptr %t610, i32 %t1167
  store i32 284, ptr %t1168
  %t1169 = mul i32 279, 4
  %t1170 = getelementptr i8, ptr %t610, i32 %t1169
  store i32 85, ptr %t1170
  %t1171 = mul i32 280, 4
  %t1172 = getelementptr i8, ptr %t610, i32 %t1171
  store i32 130, ptr %t1172
  %t1173 = mul i32 281, 4
  %t1174 = getelementptr i8, ptr %t610, i32 %t1173
  store i32 273, ptr %t1174
  %t1175 = mul i32 282, 4
  %t1176 = getelementptr i8, ptr %t610, i32 %t1175
  store i32 153, ptr %t1176
  %t1177 = mul i32 283, 4
  %t1178 = getelementptr i8, ptr %t610, i32 %t1177
  store i32 431, ptr %t1178
  %t1179 = mul i32 284, 4
  %t1180 = getelementptr i8, ptr %t610, i32 %t1179
  store i32 167, ptr %t1180
  %t1181 = mul i32 285, 4
  %t1182 = getelementptr i8, ptr %t610, i32 %t1181
  store i32 146, ptr %t1182
  %t1183 = mul i32 286, 4
  %t1184 = getelementptr i8, ptr %t610, i32 %t1183
  store i32 370, ptr %t1184
  %t1185 = mul i32 287, 4
  %t1186 = getelementptr i8, ptr %t610, i32 %t1185
  store i32 172, ptr %t1186
  %t1187 = mul i32 288, 4
  %t1188 = getelementptr i8, ptr %t610, i32 %t1187
  store i32 471, ptr %t1188
  %t1189 = mul i32 289, 4
  %t1190 = getelementptr i8, ptr %t610, i32 %t1189
  store i32 484, ptr %t1190
  %t1191 = mul i32 290, 4
  %t1192 = getelementptr i8, ptr %t610, i32 %t1191
  store i32 47, ptr %t1192
  %t1193 = mul i32 291, 4
  %t1194 = getelementptr i8, ptr %t610, i32 %t1193
  store i32 99, ptr %t1194
  %t1195 = mul i32 292, 4
  %t1196 = getelementptr i8, ptr %t610, i32 %t1195
  store i32 175, ptr %t1196
  %t1197 = mul i32 293, 4
  %t1198 = getelementptr i8, ptr %t610, i32 %t1197
  store i32 433, ptr %t1198
  %t1199 = mul i32 294, 4
  %t1200 = getelementptr i8, ptr %t610, i32 %t1199
  store i32 19, ptr %t1200
  %t1201 = mul i32 295, 4
  %t1202 = getelementptr i8, ptr %t610, i32 %t1201
  store i32 262, ptr %t1202
  %t1203 = mul i32 296, 4
  %t1204 = getelementptr i8, ptr %t610, i32 %t1203
  store i32 383, ptr %t1204
  %t1205 = mul i32 297, 4
  %t1206 = getelementptr i8, ptr %t610, i32 %t1205
  store i32 440, ptr %t1206
  %t1207 = mul i32 298, 4
  %t1208 = getelementptr i8, ptr %t610, i32 %t1207
  store i32 488, ptr %t1208
  %t1209 = mul i32 299, 4
  %t1210 = getelementptr i8, ptr %t610, i32 %t1209
  store i32 218, ptr %t1210
  %a0.slot1211 = alloca ptr
  %a0.owned1211 = alloca i1
  store ptr %t607, ptr %a0.slot1211
  store i1 true, ptr %a0.owned1211
  %t1212 = call ptr @malloc(i64 32)
  %t1213 = icmp ne ptr %t1212, null
  br i1 %t1213, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t1214 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1214)
  unreachable
alloc.ok2:
  store i64 6, ptr %t1212
  %t1215 = getelementptr inbounds i8, ptr %t1212, i64 8
  %t1216 = mul i32 0, 4
  %t1217 = getelementptr i8, ptr %t1215, i32 %t1216
  store i32 50, ptr %t1217
  %t1218 = mul i32 1, 4
  %t1219 = getelementptr i8, ptr %t1215, i32 %t1218
  store i32 100, ptr %t1219
  %t1220 = mul i32 2, 4
  %t1221 = getelementptr i8, ptr %t1215, i32 %t1220
  store i32 150, ptr %t1221
  %t1222 = mul i32 3, 4
  %t1223 = getelementptr i8, ptr %t1215, i32 %t1222
  store i32 200, ptr %t1223
  %t1224 = mul i32 4, 4
  %t1225 = getelementptr i8, ptr %t1215, i32 %t1224
  store i32 250, ptr %t1225
  %t1226 = mul i32 5, 4
  %t1227 = getelementptr i8, ptr %t1215, i32 %t1226
  store i32 300, ptr %t1227
  %ck_len.slot1228 = alloca ptr
  %ck_len.owned1228 = alloca i1
  store ptr %t1212, ptr %ck_len.slot1228
  store i1 true, ptr %ck_len.owned1228
  %t1229 = call ptr @malloc(i64 32)
  %t1230 = icmp ne ptr %t1229, null
  br i1 %t1230, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t1231 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1231)
  unreachable
alloc.ok3:
  store i64 6, ptr %t1229
  %t1232 = getelementptr inbounds i8, ptr %t1229, i64 8
  %t1233 = mul i32 0, 4
  %t1234 = getelementptr i8, ptr %t1232, i32 %t1233
  store i32 13, ptr %t1234
  %t1235 = mul i32 1, 4
  %t1236 = getelementptr i8, ptr %t1232, i32 %t1235
  store i32 8, ptr %t1236
  %t1237 = mul i32 2, 4
  %t1238 = getelementptr i8, ptr %t1232, i32 %t1237
  store i32 8, ptr %t1238
  %t1239 = mul i32 3, 4
  %t1240 = getelementptr i8, ptr %t1232, i32 %t1239
  store i32 2, ptr %t1240
  %t1241 = mul i32 4, 4
  %t1242 = getelementptr i8, ptr %t1232, i32 %t1241
  store i32 0, ptr %t1242
  %t1243 = mul i32 5, 4
  %t1244 = getelementptr i8, ptr %t1232, i32 %t1243
  store i32 0, ptr %t1244
  %ck_min.slot1245 = alloca ptr
  %ck_min.owned1245 = alloca i1
  store ptr %t1229, ptr %ck_min.slot1245
  store i1 true, ptr %ck_min.owned1245
  %ck.slot1246 = alloca i32
  store i32 0, ptr %ck.slot1246
  %i.slot1247 = alloca i32
  store i32 0, ptr %i.slot1247
  br label %while.cond4
while.cond4:
  %t1248 = load i32, ptr %i.slot1247
  %t1249 = icmp slt i32 %t1248, 300
  br i1 %t1249, label %while.body4, label %while.end4
while.body4:
  %t1250 = load i32, ptr %i.slot1247
  %t1251 = icmp sgt i32 %t1250, 0
  br i1 %t1251, label %and.rhs6, label %and.short6
and.short6:
  br label %and.end6
and.rhs6:
  %t1252 = load i32, ptr %i.slot1247
  %t1254 = icmp ne i32 50, 0
  br i1 %t1254, label %integer.divisor.ok7, label %integer.divisor.fail7
integer.divisor.fail7:
  %t1255 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1255)
  unreachable
integer.divisor.ok7:
  %t1256 = icmp eq i32 %t1252, -2147483648
  %t1257 = icmp eq i32 50, -1
  %t1258 = and i1 %t1256, %t1257
  %t1259 = xor i1 %t1258, true
  br i1 %t1259, label %integer.overflow.ok8, label %integer.overflow.fail8
integer.overflow.fail8:
  %t1260 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1260)
  unreachable
integer.overflow.ok8:
  %t1253 = srem i32 %t1252, 50
  %t1261 = icmp eq i32 %t1253, 0
  br label %and.rhs.join6
and.rhs.join6:
  br label %and.end6
and.end6:
  %t1262 = phi i1 [ false, %and.short6 ], [ %t1261, %and.rhs.join6 ]
  br i1 %t1262, label %if.then5, label %if.else5
if.then5:
  %t1263 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t1264 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1263)
  %t1265 = load ptr, ptr %ck_len.slot1228
  %t1266 = load i32, ptr %ck.slot1246
  %t1267 = load i64, ptr %t1265
  %t1268 = zext i32 %t1266 to i64
  %t1269 = icmp ult i64 %t1268, %t1267
  br i1 %t1269, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t1270 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1270)
  unreachable
bounds.ok10:
  %t1271 = getelementptr inbounds i8, ptr %t1265, i64 8
  %t1272 = mul i32 %t1266, 4
  %t1273 = getelementptr i8, ptr %t1271, i32 %t1272
  %t1274 = load i32, ptr %t1273
  %t1275 = icmp ne i32 %t1264, %t1274
  br i1 %t1275, label %if.then9, label %if.else9
if.then9:
  %t1276 = getelementptr inbounds { i32, [40 x i8] }, ptr @.str.7, i32 0, i32 1
  %t1277 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1277, ptr %t1276)
  %t1278 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1278)
  call i32 @putchar(i32 10)
  %t1279 = load i32, ptr %ck.slot1246
  %t1280 = add i32 10, %t1279
  %t1281 = load i1, ptr %ck_len.owned1228
  br i1 %t1281, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t1282 = load ptr, ptr %ck_len.slot1228
  %t1283 = load i64, ptr %t1282
  call void @free(ptr %t1282)
  br label %drop.local.end11
drop.local.end11:
  %t1284 = load i1, ptr %ops.owned606
  br i1 %t1284, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t1285 = load ptr, ptr %ops.slot606
  %t1286 = load i64, ptr %t1285
  call void @free(ptr %t1285)
  br label %drop.local.end12
drop.local.end12:
  %t1287 = load i1, ptr %ck_min.owned1245
  br i1 %t1287, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t1288 = load ptr, ptr %ck_min.slot1245
  %t1289 = load i64, ptr %t1288
  call void @free(ptr %t1288)
  br label %drop.local.end13
drop.local.end13:
  %t1290 = load i1, ptr %a0.owned1211
  br i1 %t1290, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t1291 = load ptr, ptr %a0.slot1211
  %t1292 = load i64, ptr %t1291
  call void @free(ptr %t1291)
  br label %drop.local.end14
drop.local.end14:
  %t1293 = load i1, ptr %s.owned1
  br i1 %t1293, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t1294 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1294)
  br label %drop.local.end15
drop.local.end15:
  ret i32 %t1280
if.else9:
  br label %if.end9
if.end9:
  %t1295 = load ptr, ptr %ck_len.slot1228
  %t1296 = load i32, ptr %ck.slot1246
  %t1297 = load i64, ptr %t1295
  %t1298 = zext i32 %t1296 to i64
  %t1299 = icmp ult i64 %t1298, %t1297
  br i1 %t1299, label %bounds.ok17, label %bounds.fail17
bounds.fail17:
  %t1300 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1300)
  unreachable
bounds.ok17:
  %t1301 = getelementptr inbounds i8, ptr %t1295, i64 8
  %t1302 = mul i32 %t1296, 4
  %t1303 = getelementptr i8, ptr %t1301, i32 %t1302
  %t1304 = load i32, ptr %t1303
  %t1305 = icmp sgt i32 %t1304, 0
  br i1 %t1305, label %and.rhs18, label %and.short18
and.short18:
  br label %and.end18
and.rhs18:
  %t1306 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t1307 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1306, i32 0)
  %t1308 = load ptr, ptr %ck_min.slot1245
  %t1309 = load i32, ptr %ck.slot1246
  %t1310 = load i64, ptr %t1308
  %t1311 = zext i32 %t1309 to i64
  %t1312 = icmp ult i64 %t1311, %t1310
  br i1 %t1312, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t1313 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1313)
  unreachable
bounds.ok19:
  %t1314 = getelementptr inbounds i8, ptr %t1308, i64 8
  %t1315 = mul i32 %t1309, 4
  %t1316 = getelementptr i8, ptr %t1314, i32 %t1315
  %t1317 = load i32, ptr %t1316
  %t1318 = icmp ne i32 %t1307, %t1317
  br label %and.rhs.join18
and.rhs.join18:
  br label %and.end18
and.end18:
  %t1319 = phi i1 [ false, %and.short18 ], [ %t1318, %and.rhs.join18 ]
  br i1 %t1319, label %if.then16, label %if.else16
if.then16:
  %t1320 = getelementptr inbounds { i32, [40 x i8] }, ptr @.str.10, i32 0, i32 1
  %t1321 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1321, ptr %t1320)
  %t1322 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1322)
  call i32 @putchar(i32 10)
  %t1323 = load i32, ptr %ck.slot1246
  %t1324 = add i32 20, %t1323
  %t1325 = load i1, ptr %ck_len.owned1228
  br i1 %t1325, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t1326 = load ptr, ptr %ck_len.slot1228
  %t1327 = load i64, ptr %t1326
  call void @free(ptr %t1326)
  br label %drop.local.end20
drop.local.end20:
  %t1328 = load i1, ptr %ops.owned606
  br i1 %t1328, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t1329 = load ptr, ptr %ops.slot606
  %t1330 = load i64, ptr %t1329
  call void @free(ptr %t1329)
  br label %drop.local.end21
drop.local.end21:
  %t1331 = load i1, ptr %ck_min.owned1245
  br i1 %t1331, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t1332 = load ptr, ptr %ck_min.slot1245
  %t1333 = load i64, ptr %t1332
  call void @free(ptr %t1332)
  br label %drop.local.end22
drop.local.end22:
  %t1334 = load i1, ptr %a0.owned1211
  br i1 %t1334, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t1335 = load ptr, ptr %a0.slot1211
  %t1336 = load i64, ptr %t1335
  call void @free(ptr %t1335)
  br label %drop.local.end23
drop.local.end23:
  %t1337 = load i1, ptr %s.owned1
  br i1 %t1337, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t1338 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1338)
  br label %drop.local.end24
drop.local.end24:
  ret i32 %t1324
if.else16:
  br label %if.end16
if.end16:
  %t1339 = load i32, ptr %ck.slot1246
  %t1340 = add i32 %t1339, 1
  store i32 %t1340, ptr %ck.slot1246
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t1341 = load ptr, ptr %ops.slot606
  %t1342 = load i32, ptr %i.slot1247
  %t1343 = load i64, ptr %t1341
  %t1344 = zext i32 %t1342 to i64
  %t1345 = icmp ult i64 %t1344, %t1343
  br i1 %t1345, label %bounds.ok25, label %bounds.fail25
bounds.fail25:
  %t1346 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1346)
  unreachable
bounds.ok25:
  %t1347 = getelementptr inbounds i8, ptr %t1341, i64 8
  %t1348 = mul i32 %t1342, 4
  %t1349 = getelementptr i8, ptr %t1347, i32 %t1348
  %t1350 = load i32, ptr %t1349
  %op.slot1351 = alloca i32
  store i32 %t1350, ptr %op.slot1351
  %t1352 = load i32, ptr %op.slot1351
  %t1353 = icmp eq i32 %t1352, 0
  br i1 %t1353, label %if.then26, label %if.else26
if.then26:
  %t1354 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t1355 = load ptr, ptr %a0.slot1211
  %t1356 = load i32, ptr %i.slot1247
  %t1357 = load i64, ptr %t1355
  %t1358 = zext i32 %t1356 to i64
  %t1359 = icmp ult i64 %t1358, %t1357
  br i1 %t1359, label %bounds.ok27, label %bounds.fail27
bounds.fail27:
  %t1360 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1360)
  unreachable
bounds.ok27:
  %t1361 = getelementptr inbounds i8, ptr %t1355, i64 8
  %t1362 = mul i32 %t1356, 4
  %t1363 = getelementptr i8, ptr %t1361, i32 %t1362
  %t1364 = load i32, ptr %t1363
  call void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1354, i32 %t1364)
  br label %if.end26
if.else26:
  %t1365 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t1366 = call i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1365)
  %got.slot1367 = alloca i32
  store i32 %t1366, ptr %got.slot1367
  %t1368 = load i32, ptr %got.slot1367
  %t1369 = load ptr, ptr %a0.slot1211
  %t1370 = load i32, ptr %i.slot1247
  %t1371 = load i64, ptr %t1369
  %t1372 = zext i32 %t1370 to i64
  %t1373 = icmp ult i64 %t1372, %t1371
  br i1 %t1373, label %bounds.ok29, label %bounds.fail29
bounds.fail29:
  %t1374 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1374)
  unreachable
bounds.ok29:
  %t1375 = getelementptr inbounds i8, ptr %t1369, i64 8
  %t1376 = mul i32 %t1370, 4
  %t1377 = getelementptr i8, ptr %t1375, i32 %t1376
  %t1378 = load i32, ptr %t1377
  %t1379 = icmp ne i32 %t1368, %t1378
  br i1 %t1379, label %if.then28, label %if.else28
if.then28:
  %t1380 = getelementptr inbounds { i32, [29 x i8] }, ptr @.str.14, i32 0, i32 1
  %t1381 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1381, ptr %t1380)
  %t1382 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1382)
  call i32 @putchar(i32 10)
  %t1383 = load i1, ptr %ck_len.owned1228
  br i1 %t1383, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t1384 = load ptr, ptr %ck_len.slot1228
  %t1385 = load i64, ptr %t1384
  call void @free(ptr %t1384)
  br label %drop.local.end30
drop.local.end30:
  %t1386 = load i1, ptr %ops.owned606
  br i1 %t1386, label %drop.local.body31, label %drop.local.end31
drop.local.body31:
  %t1387 = load ptr, ptr %ops.slot606
  %t1388 = load i64, ptr %t1387
  call void @free(ptr %t1387)
  br label %drop.local.end31
drop.local.end31:
  %t1389 = load i1, ptr %ck_min.owned1245
  br i1 %t1389, label %drop.local.body32, label %drop.local.end32
drop.local.body32:
  %t1390 = load ptr, ptr %ck_min.slot1245
  %t1391 = load i64, ptr %t1390
  call void @free(ptr %t1390)
  br label %drop.local.end32
drop.local.end32:
  %t1392 = load i1, ptr %a0.owned1211
  br i1 %t1392, label %drop.local.body33, label %drop.local.end33
drop.local.body33:
  %t1393 = load ptr, ptr %a0.slot1211
  %t1394 = load i64, ptr %t1393
  call void @free(ptr %t1393)
  br label %drop.local.end33
drop.local.end33:
  %t1395 = load i1, ptr %s.owned1
  br i1 %t1395, label %drop.local.body34, label %drop.local.end34
drop.local.body34:
  %t1396 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1396)
  br label %drop.local.end34
drop.local.end34:
  ret i32 40
if.else28:
  br label %if.end28
if.end28:
  br label %if.end26
if.end26:
  %t1397 = load i32, ptr %i.slot1247
  %t1398 = add i32 %t1397, 1
  store i32 %t1398, ptr %i.slot1247
  br label %while.cond4
while.end4:
  %t1399 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  %t1400 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1399)
  %t1401 = load ptr, ptr %ck_len.slot1228
  %t1402 = load i32, ptr %ck.slot1246
  %t1403 = load i64, ptr %t1401
  %t1404 = zext i32 %t1402 to i64
  %t1405 = icmp ult i64 %t1404, %t1403
  br i1 %t1405, label %bounds.ok36, label %bounds.fail36
bounds.fail36:
  %t1406 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1406)
  unreachable
bounds.ok36:
  %t1407 = getelementptr inbounds i8, ptr %t1401, i64 8
  %t1408 = mul i32 %t1402, 4
  %t1409 = getelementptr i8, ptr %t1407, i32 %t1408
  %t1410 = load i32, ptr %t1409
  %t1411 = icmp ne i32 %t1400, %t1410
  br i1 %t1411, label %if.then35, label %if.else35
if.then35:
  %t1412 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.16, i32 0, i32 1
  %t1413 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1413, ptr %t1412)
  call i32 @putchar(i32 10)
  %t1414 = load i1, ptr %ck_len.owned1228
  br i1 %t1414, label %drop.local.body37, label %drop.local.end37
drop.local.body37:
  %t1415 = load ptr, ptr %ck_len.slot1228
  %t1416 = load i64, ptr %t1415
  call void @free(ptr %t1415)
  br label %drop.local.end37
drop.local.end37:
  %t1417 = load i1, ptr %ops.owned606
  br i1 %t1417, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t1418 = load ptr, ptr %ops.slot606
  %t1419 = load i64, ptr %t1418
  call void @free(ptr %t1418)
  br label %drop.local.end38
drop.local.end38:
  %t1420 = load i1, ptr %ck_min.owned1245
  br i1 %t1420, label %drop.local.body39, label %drop.local.end39
drop.local.body39:
  %t1421 = load ptr, ptr %ck_min.slot1245
  %t1422 = load i64, ptr %t1421
  call void @free(ptr %t1421)
  br label %drop.local.end39
drop.local.end39:
  %t1423 = load i1, ptr %a0.owned1211
  br i1 %t1423, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t1424 = load ptr, ptr %a0.slot1211
  %t1425 = load i64, ptr %t1424
  call void @free(ptr %t1424)
  br label %drop.local.end40
drop.local.end40:
  %t1426 = load i1, ptr %s.owned1
  br i1 %t1426, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t1427 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1427)
  br label %drop.local.end41
drop.local.end41:
  ret i32 60
if.else35:
  br label %if.end35
if.end35:
  %t1428 = load i1, ptr %ck_len.owned1228
  br i1 %t1428, label %drop.local.body42, label %drop.local.end42
drop.local.body42:
  %t1429 = load ptr, ptr %ck_len.slot1228
  %t1430 = load i64, ptr %t1429
  call void @free(ptr %t1429)
  br label %drop.local.end42
drop.local.end42:
  %t1431 = load i1, ptr %ops.owned606
  br i1 %t1431, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t1432 = load ptr, ptr %ops.slot606
  %t1433 = load i64, ptr %t1432
  call void @free(ptr %t1432)
  br label %drop.local.end43
drop.local.end43:
  %t1434 = load i1, ptr %ck_min.owned1245
  br i1 %t1434, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t1435 = load ptr, ptr %ck_min.slot1245
  %t1436 = load i64, ptr %t1435
  call void @free(ptr %t1435)
  br label %drop.local.end44
drop.local.end44:
  %t1437 = load i1, ptr %a0.owned1211
  br i1 %t1437, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t1438 = load ptr, ptr %a0.slot1211
  %t1439 = load i64, ptr %t1438
  call void @free(ptr %t1438)
  br label %drop.local.end45
drop.local.end45:
  %t1440 = load i1, ptr %s.owned1
  br i1 %t1440, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t1441 = load %sequence$s.i32$tag.arr, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t1441)
  br label %drop.local.end46
drop.local.end46:
  ret i32 0
}

define i32 @run_list() {
entry:
  %t0 = call %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 0)
  %s.slot1 = alloca %sequence$s.i32$tag.list
  %s.owned1 = alloca i1
  store %sequence$s.i32$tag.list %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t2 = call ptr @malloc(i64 1208)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  store i64 300, ptr %t2
  %t5 = getelementptr inbounds i8, ptr %t2, i64 8
  %t6 = mul i32 0, 4
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  store i32 0, ptr %t7
  %t8 = mul i32 1, 4
  %t9 = getelementptr i8, ptr %t5, i32 %t8
  store i32 0, ptr %t9
  %t10 = mul i32 2, 4
  %t11 = getelementptr i8, ptr %t5, i32 %t10
  store i32 0, ptr %t11
  %t12 = mul i32 3, 4
  %t13 = getelementptr i8, ptr %t5, i32 %t12
  store i32 0, ptr %t13
  %t14 = mul i32 4, 4
  %t15 = getelementptr i8, ptr %t5, i32 %t14
  store i32 0, ptr %t15
  %t16 = mul i32 5, 4
  %t17 = getelementptr i8, ptr %t5, i32 %t16
  store i32 0, ptr %t17
  %t18 = mul i32 6, 4
  %t19 = getelementptr i8, ptr %t5, i32 %t18
  store i32 0, ptr %t19
  %t20 = mul i32 7, 4
  %t21 = getelementptr i8, ptr %t5, i32 %t20
  store i32 0, ptr %t21
  %t22 = mul i32 8, 4
  %t23 = getelementptr i8, ptr %t5, i32 %t22
  store i32 0, ptr %t23
  %t24 = mul i32 9, 4
  %t25 = getelementptr i8, ptr %t5, i32 %t24
  store i32 0, ptr %t25
  %t26 = mul i32 10, 4
  %t27 = getelementptr i8, ptr %t5, i32 %t26
  store i32 0, ptr %t27
  %t28 = mul i32 11, 4
  %t29 = getelementptr i8, ptr %t5, i32 %t28
  store i32 0, ptr %t29
  %t30 = mul i32 12, 4
  %t31 = getelementptr i8, ptr %t5, i32 %t30
  store i32 0, ptr %t31
  %t32 = mul i32 13, 4
  %t33 = getelementptr i8, ptr %t5, i32 %t32
  store i32 0, ptr %t33
  %t34 = mul i32 14, 4
  %t35 = getelementptr i8, ptr %t5, i32 %t34
  store i32 0, ptr %t35
  %t36 = mul i32 15, 4
  %t37 = getelementptr i8, ptr %t5, i32 %t36
  store i32 0, ptr %t37
  %t38 = mul i32 16, 4
  %t39 = getelementptr i8, ptr %t5, i32 %t38
  store i32 0, ptr %t39
  %t40 = mul i32 17, 4
  %t41 = getelementptr i8, ptr %t5, i32 %t40
  store i32 0, ptr %t41
  %t42 = mul i32 18, 4
  %t43 = getelementptr i8, ptr %t5, i32 %t42
  store i32 0, ptr %t43
  %t44 = mul i32 19, 4
  %t45 = getelementptr i8, ptr %t5, i32 %t44
  store i32 0, ptr %t45
  %t46 = mul i32 20, 4
  %t47 = getelementptr i8, ptr %t5, i32 %t46
  store i32 0, ptr %t47
  %t48 = mul i32 21, 4
  %t49 = getelementptr i8, ptr %t5, i32 %t48
  store i32 0, ptr %t49
  %t50 = mul i32 22, 4
  %t51 = getelementptr i8, ptr %t5, i32 %t50
  store i32 0, ptr %t51
  %t52 = mul i32 23, 4
  %t53 = getelementptr i8, ptr %t5, i32 %t52
  store i32 0, ptr %t53
  %t54 = mul i32 24, 4
  %t55 = getelementptr i8, ptr %t5, i32 %t54
  store i32 0, ptr %t55
  %t56 = mul i32 25, 4
  %t57 = getelementptr i8, ptr %t5, i32 %t56
  store i32 0, ptr %t57
  %t58 = mul i32 26, 4
  %t59 = getelementptr i8, ptr %t5, i32 %t58
  store i32 0, ptr %t59
  %t60 = mul i32 27, 4
  %t61 = getelementptr i8, ptr %t5, i32 %t60
  store i32 0, ptr %t61
  %t62 = mul i32 28, 4
  %t63 = getelementptr i8, ptr %t5, i32 %t62
  store i32 0, ptr %t63
  %t64 = mul i32 29, 4
  %t65 = getelementptr i8, ptr %t5, i32 %t64
  store i32 0, ptr %t65
  %t66 = mul i32 30, 4
  %t67 = getelementptr i8, ptr %t5, i32 %t66
  store i32 0, ptr %t67
  %t68 = mul i32 31, 4
  %t69 = getelementptr i8, ptr %t5, i32 %t68
  store i32 0, ptr %t69
  %t70 = mul i32 32, 4
  %t71 = getelementptr i8, ptr %t5, i32 %t70
  store i32 0, ptr %t71
  %t72 = mul i32 33, 4
  %t73 = getelementptr i8, ptr %t5, i32 %t72
  store i32 0, ptr %t73
  %t74 = mul i32 34, 4
  %t75 = getelementptr i8, ptr %t5, i32 %t74
  store i32 0, ptr %t75
  %t76 = mul i32 35, 4
  %t77 = getelementptr i8, ptr %t5, i32 %t76
  store i32 0, ptr %t77
  %t78 = mul i32 36, 4
  %t79 = getelementptr i8, ptr %t5, i32 %t78
  store i32 0, ptr %t79
  %t80 = mul i32 37, 4
  %t81 = getelementptr i8, ptr %t5, i32 %t80
  store i32 0, ptr %t81
  %t82 = mul i32 38, 4
  %t83 = getelementptr i8, ptr %t5, i32 %t82
  store i32 0, ptr %t83
  %t84 = mul i32 39, 4
  %t85 = getelementptr i8, ptr %t5, i32 %t84
  store i32 0, ptr %t85
  %t86 = mul i32 40, 4
  %t87 = getelementptr i8, ptr %t5, i32 %t86
  store i32 0, ptr %t87
  %t88 = mul i32 41, 4
  %t89 = getelementptr i8, ptr %t5, i32 %t88
  store i32 0, ptr %t89
  %t90 = mul i32 42, 4
  %t91 = getelementptr i8, ptr %t5, i32 %t90
  store i32 0, ptr %t91
  %t92 = mul i32 43, 4
  %t93 = getelementptr i8, ptr %t5, i32 %t92
  store i32 0, ptr %t93
  %t94 = mul i32 44, 4
  %t95 = getelementptr i8, ptr %t5, i32 %t94
  store i32 0, ptr %t95
  %t96 = mul i32 45, 4
  %t97 = getelementptr i8, ptr %t5, i32 %t96
  store i32 0, ptr %t97
  %t98 = mul i32 46, 4
  %t99 = getelementptr i8, ptr %t5, i32 %t98
  store i32 0, ptr %t99
  %t100 = mul i32 47, 4
  %t101 = getelementptr i8, ptr %t5, i32 %t100
  store i32 0, ptr %t101
  %t102 = mul i32 48, 4
  %t103 = getelementptr i8, ptr %t5, i32 %t102
  store i32 0, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 0, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 0, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 0, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 0, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 0, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 0, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 0, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 0, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 0, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 0, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 0, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 0, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 0, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 0, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 0, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 0, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 0, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 0, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 0, ptr %t141
  %t142 = mul i32 68, 4
  %t143 = getelementptr i8, ptr %t5, i32 %t142
  store i32 0, ptr %t143
  %t144 = mul i32 69, 4
  %t145 = getelementptr i8, ptr %t5, i32 %t144
  store i32 0, ptr %t145
  %t146 = mul i32 70, 4
  %t147 = getelementptr i8, ptr %t5, i32 %t146
  store i32 0, ptr %t147
  %t148 = mul i32 71, 4
  %t149 = getelementptr i8, ptr %t5, i32 %t148
  store i32 0, ptr %t149
  %t150 = mul i32 72, 4
  %t151 = getelementptr i8, ptr %t5, i32 %t150
  store i32 0, ptr %t151
  %t152 = mul i32 73, 4
  %t153 = getelementptr i8, ptr %t5, i32 %t152
  store i32 0, ptr %t153
  %t154 = mul i32 74, 4
  %t155 = getelementptr i8, ptr %t5, i32 %t154
  store i32 0, ptr %t155
  %t156 = mul i32 75, 4
  %t157 = getelementptr i8, ptr %t5, i32 %t156
  store i32 0, ptr %t157
  %t158 = mul i32 76, 4
  %t159 = getelementptr i8, ptr %t5, i32 %t158
  store i32 0, ptr %t159
  %t160 = mul i32 77, 4
  %t161 = getelementptr i8, ptr %t5, i32 %t160
  store i32 0, ptr %t161
  %t162 = mul i32 78, 4
  %t163 = getelementptr i8, ptr %t5, i32 %t162
  store i32 0, ptr %t163
  %t164 = mul i32 79, 4
  %t165 = getelementptr i8, ptr %t5, i32 %t164
  store i32 0, ptr %t165
  %t166 = mul i32 80, 4
  %t167 = getelementptr i8, ptr %t5, i32 %t166
  store i32 0, ptr %t167
  %t168 = mul i32 81, 4
  %t169 = getelementptr i8, ptr %t5, i32 %t168
  store i32 0, ptr %t169
  %t170 = mul i32 82, 4
  %t171 = getelementptr i8, ptr %t5, i32 %t170
  store i32 0, ptr %t171
  %t172 = mul i32 83, 4
  %t173 = getelementptr i8, ptr %t5, i32 %t172
  store i32 0, ptr %t173
  %t174 = mul i32 84, 4
  %t175 = getelementptr i8, ptr %t5, i32 %t174
  store i32 0, ptr %t175
  %t176 = mul i32 85, 4
  %t177 = getelementptr i8, ptr %t5, i32 %t176
  store i32 0, ptr %t177
  %t178 = mul i32 86, 4
  %t179 = getelementptr i8, ptr %t5, i32 %t178
  store i32 0, ptr %t179
  %t180 = mul i32 87, 4
  %t181 = getelementptr i8, ptr %t5, i32 %t180
  store i32 0, ptr %t181
  %t182 = mul i32 88, 4
  %t183 = getelementptr i8, ptr %t5, i32 %t182
  store i32 0, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 0, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 0, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 0, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 0, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 0, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 0, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 0, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 0, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 0, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 0, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 0, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 0, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 0, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 0, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 0, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 0, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 0, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 0, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 0, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 0, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 0, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 0, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 0, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 0, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 0, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 0, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 0, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 0, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 0, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 0, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 0, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 0, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 0, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 0, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 0, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 0, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 0, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 0, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 0, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 0, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 0, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 0, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 0, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 0, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 0, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 0, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 0, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 0, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 0, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 0, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 0, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 0, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 0, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 0, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 0, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 0, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 0, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 0, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 0, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 0, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 0, ptr %t305
  %t306 = mul i32 150, 4
  %t307 = getelementptr i8, ptr %t5, i32 %t306
  store i32 0, ptr %t307
  %t308 = mul i32 151, 4
  %t309 = getelementptr i8, ptr %t5, i32 %t308
  store i32 0, ptr %t309
  %t310 = mul i32 152, 4
  %t311 = getelementptr i8, ptr %t5, i32 %t310
  store i32 0, ptr %t311
  %t312 = mul i32 153, 4
  %t313 = getelementptr i8, ptr %t5, i32 %t312
  store i32 0, ptr %t313
  %t314 = mul i32 154, 4
  %t315 = getelementptr i8, ptr %t5, i32 %t314
  store i32 0, ptr %t315
  %t316 = mul i32 155, 4
  %t317 = getelementptr i8, ptr %t5, i32 %t316
  store i32 0, ptr %t317
  %t318 = mul i32 156, 4
  %t319 = getelementptr i8, ptr %t5, i32 %t318
  store i32 0, ptr %t319
  %t320 = mul i32 157, 4
  %t321 = getelementptr i8, ptr %t5, i32 %t320
  store i32 0, ptr %t321
  %t322 = mul i32 158, 4
  %t323 = getelementptr i8, ptr %t5, i32 %t322
  store i32 0, ptr %t323
  %t324 = mul i32 159, 4
  %t325 = getelementptr i8, ptr %t5, i32 %t324
  store i32 0, ptr %t325
  %t326 = mul i32 160, 4
  %t327 = getelementptr i8, ptr %t5, i32 %t326
  store i32 0, ptr %t327
  %t328 = mul i32 161, 4
  %t329 = getelementptr i8, ptr %t5, i32 %t328
  store i32 0, ptr %t329
  %t330 = mul i32 162, 4
  %t331 = getelementptr i8, ptr %t5, i32 %t330
  store i32 0, ptr %t331
  %t332 = mul i32 163, 4
  %t333 = getelementptr i8, ptr %t5, i32 %t332
  store i32 0, ptr %t333
  %t334 = mul i32 164, 4
  %t335 = getelementptr i8, ptr %t5, i32 %t334
  store i32 0, ptr %t335
  %t336 = mul i32 165, 4
  %t337 = getelementptr i8, ptr %t5, i32 %t336
  store i32 0, ptr %t337
  %t338 = mul i32 166, 4
  %t339 = getelementptr i8, ptr %t5, i32 %t338
  store i32 0, ptr %t339
  %t340 = mul i32 167, 4
  %t341 = getelementptr i8, ptr %t5, i32 %t340
  store i32 0, ptr %t341
  %t342 = mul i32 168, 4
  %t343 = getelementptr i8, ptr %t5, i32 %t342
  store i32 0, ptr %t343
  %t344 = mul i32 169, 4
  %t345 = getelementptr i8, ptr %t5, i32 %t344
  store i32 0, ptr %t345
  %t346 = mul i32 170, 4
  %t347 = getelementptr i8, ptr %t5, i32 %t346
  store i32 0, ptr %t347
  %t348 = mul i32 171, 4
  %t349 = getelementptr i8, ptr %t5, i32 %t348
  store i32 0, ptr %t349
  %t350 = mul i32 172, 4
  %t351 = getelementptr i8, ptr %t5, i32 %t350
  store i32 0, ptr %t351
  %t352 = mul i32 173, 4
  %t353 = getelementptr i8, ptr %t5, i32 %t352
  store i32 0, ptr %t353
  %t354 = mul i32 174, 4
  %t355 = getelementptr i8, ptr %t5, i32 %t354
  store i32 0, ptr %t355
  %t356 = mul i32 175, 4
  %t357 = getelementptr i8, ptr %t5, i32 %t356
  store i32 0, ptr %t357
  %t358 = mul i32 176, 4
  %t359 = getelementptr i8, ptr %t5, i32 %t358
  store i32 0, ptr %t359
  %t360 = mul i32 177, 4
  %t361 = getelementptr i8, ptr %t5, i32 %t360
  store i32 0, ptr %t361
  %t362 = mul i32 178, 4
  %t363 = getelementptr i8, ptr %t5, i32 %t362
  store i32 0, ptr %t363
  %t364 = mul i32 179, 4
  %t365 = getelementptr i8, ptr %t5, i32 %t364
  store i32 0, ptr %t365
  %t366 = mul i32 180, 4
  %t367 = getelementptr i8, ptr %t5, i32 %t366
  store i32 0, ptr %t367
  %t368 = mul i32 181, 4
  %t369 = getelementptr i8, ptr %t5, i32 %t368
  store i32 0, ptr %t369
  %t370 = mul i32 182, 4
  %t371 = getelementptr i8, ptr %t5, i32 %t370
  store i32 0, ptr %t371
  %t372 = mul i32 183, 4
  %t373 = getelementptr i8, ptr %t5, i32 %t372
  store i32 0, ptr %t373
  %t374 = mul i32 184, 4
  %t375 = getelementptr i8, ptr %t5, i32 %t374
  store i32 0, ptr %t375
  %t376 = mul i32 185, 4
  %t377 = getelementptr i8, ptr %t5, i32 %t376
  store i32 0, ptr %t377
  %t378 = mul i32 186, 4
  %t379 = getelementptr i8, ptr %t5, i32 %t378
  store i32 0, ptr %t379
  %t380 = mul i32 187, 4
  %t381 = getelementptr i8, ptr %t5, i32 %t380
  store i32 0, ptr %t381
  %t382 = mul i32 188, 4
  %t383 = getelementptr i8, ptr %t5, i32 %t382
  store i32 0, ptr %t383
  %t384 = mul i32 189, 4
  %t385 = getelementptr i8, ptr %t5, i32 %t384
  store i32 0, ptr %t385
  %t386 = mul i32 190, 4
  %t387 = getelementptr i8, ptr %t5, i32 %t386
  store i32 0, ptr %t387
  %t388 = mul i32 191, 4
  %t389 = getelementptr i8, ptr %t5, i32 %t388
  store i32 0, ptr %t389
  %t390 = mul i32 192, 4
  %t391 = getelementptr i8, ptr %t5, i32 %t390
  store i32 0, ptr %t391
  %t392 = mul i32 193, 4
  %t393 = getelementptr i8, ptr %t5, i32 %t392
  store i32 0, ptr %t393
  %t394 = mul i32 194, 4
  %t395 = getelementptr i8, ptr %t5, i32 %t394
  store i32 0, ptr %t395
  %t396 = mul i32 195, 4
  %t397 = getelementptr i8, ptr %t5, i32 %t396
  store i32 0, ptr %t397
  %t398 = mul i32 196, 4
  %t399 = getelementptr i8, ptr %t5, i32 %t398
  store i32 0, ptr %t399
  %t400 = mul i32 197, 4
  %t401 = getelementptr i8, ptr %t5, i32 %t400
  store i32 0, ptr %t401
  %t402 = mul i32 198, 4
  %t403 = getelementptr i8, ptr %t5, i32 %t402
  store i32 0, ptr %t403
  %t404 = mul i32 199, 4
  %t405 = getelementptr i8, ptr %t5, i32 %t404
  store i32 0, ptr %t405
  %t406 = mul i32 200, 4
  %t407 = getelementptr i8, ptr %t5, i32 %t406
  store i32 0, ptr %t407
  %t408 = mul i32 201, 4
  %t409 = getelementptr i8, ptr %t5, i32 %t408
  store i32 0, ptr %t409
  %t410 = mul i32 202, 4
  %t411 = getelementptr i8, ptr %t5, i32 %t410
  store i32 0, ptr %t411
  %t412 = mul i32 203, 4
  %t413 = getelementptr i8, ptr %t5, i32 %t412
  store i32 0, ptr %t413
  %t414 = mul i32 204, 4
  %t415 = getelementptr i8, ptr %t5, i32 %t414
  store i32 0, ptr %t415
  %t416 = mul i32 205, 4
  %t417 = getelementptr i8, ptr %t5, i32 %t416
  store i32 0, ptr %t417
  %t418 = mul i32 206, 4
  %t419 = getelementptr i8, ptr %t5, i32 %t418
  store i32 0, ptr %t419
  %t420 = mul i32 207, 4
  %t421 = getelementptr i8, ptr %t5, i32 %t420
  store i32 0, ptr %t421
  %t422 = mul i32 208, 4
  %t423 = getelementptr i8, ptr %t5, i32 %t422
  store i32 0, ptr %t423
  %t424 = mul i32 209, 4
  %t425 = getelementptr i8, ptr %t5, i32 %t424
  store i32 0, ptr %t425
  %t426 = mul i32 210, 4
  %t427 = getelementptr i8, ptr %t5, i32 %t426
  store i32 0, ptr %t427
  %t428 = mul i32 211, 4
  %t429 = getelementptr i8, ptr %t5, i32 %t428
  store i32 0, ptr %t429
  %t430 = mul i32 212, 4
  %t431 = getelementptr i8, ptr %t5, i32 %t430
  store i32 0, ptr %t431
  %t432 = mul i32 213, 4
  %t433 = getelementptr i8, ptr %t5, i32 %t432
  store i32 0, ptr %t433
  %t434 = mul i32 214, 4
  %t435 = getelementptr i8, ptr %t5, i32 %t434
  store i32 0, ptr %t435
  %t436 = mul i32 215, 4
  %t437 = getelementptr i8, ptr %t5, i32 %t436
  store i32 0, ptr %t437
  %t438 = mul i32 216, 4
  %t439 = getelementptr i8, ptr %t5, i32 %t438
  store i32 0, ptr %t439
  %t440 = mul i32 217, 4
  %t441 = getelementptr i8, ptr %t5, i32 %t440
  store i32 0, ptr %t441
  %t442 = mul i32 218, 4
  %t443 = getelementptr i8, ptr %t5, i32 %t442
  store i32 0, ptr %t443
  %t444 = mul i32 219, 4
  %t445 = getelementptr i8, ptr %t5, i32 %t444
  store i32 0, ptr %t445
  %t446 = mul i32 220, 4
  %t447 = getelementptr i8, ptr %t5, i32 %t446
  store i32 0, ptr %t447
  %t448 = mul i32 221, 4
  %t449 = getelementptr i8, ptr %t5, i32 %t448
  store i32 0, ptr %t449
  %t450 = mul i32 222, 4
  %t451 = getelementptr i8, ptr %t5, i32 %t450
  store i32 0, ptr %t451
  %t452 = mul i32 223, 4
  %t453 = getelementptr i8, ptr %t5, i32 %t452
  store i32 0, ptr %t453
  %t454 = mul i32 224, 4
  %t455 = getelementptr i8, ptr %t5, i32 %t454
  store i32 0, ptr %t455
  %t456 = mul i32 225, 4
  %t457 = getelementptr i8, ptr %t5, i32 %t456
  store i32 0, ptr %t457
  %t458 = mul i32 226, 4
  %t459 = getelementptr i8, ptr %t5, i32 %t458
  store i32 0, ptr %t459
  %t460 = mul i32 227, 4
  %t461 = getelementptr i8, ptr %t5, i32 %t460
  store i32 0, ptr %t461
  %t462 = mul i32 228, 4
  %t463 = getelementptr i8, ptr %t5, i32 %t462
  store i32 0, ptr %t463
  %t464 = mul i32 229, 4
  %t465 = getelementptr i8, ptr %t5, i32 %t464
  store i32 0, ptr %t465
  %t466 = mul i32 230, 4
  %t467 = getelementptr i8, ptr %t5, i32 %t466
  store i32 0, ptr %t467
  %t468 = mul i32 231, 4
  %t469 = getelementptr i8, ptr %t5, i32 %t468
  store i32 0, ptr %t469
  %t470 = mul i32 232, 4
  %t471 = getelementptr i8, ptr %t5, i32 %t470
  store i32 0, ptr %t471
  %t472 = mul i32 233, 4
  %t473 = getelementptr i8, ptr %t5, i32 %t472
  store i32 0, ptr %t473
  %t474 = mul i32 234, 4
  %t475 = getelementptr i8, ptr %t5, i32 %t474
  store i32 0, ptr %t475
  %t476 = mul i32 235, 4
  %t477 = getelementptr i8, ptr %t5, i32 %t476
  store i32 0, ptr %t477
  %t478 = mul i32 236, 4
  %t479 = getelementptr i8, ptr %t5, i32 %t478
  store i32 0, ptr %t479
  %t480 = mul i32 237, 4
  %t481 = getelementptr i8, ptr %t5, i32 %t480
  store i32 0, ptr %t481
  %t482 = mul i32 238, 4
  %t483 = getelementptr i8, ptr %t5, i32 %t482
  store i32 0, ptr %t483
  %t484 = mul i32 239, 4
  %t485 = getelementptr i8, ptr %t5, i32 %t484
  store i32 0, ptr %t485
  %t486 = mul i32 240, 4
  %t487 = getelementptr i8, ptr %t5, i32 %t486
  store i32 0, ptr %t487
  %t488 = mul i32 241, 4
  %t489 = getelementptr i8, ptr %t5, i32 %t488
  store i32 0, ptr %t489
  %t490 = mul i32 242, 4
  %t491 = getelementptr i8, ptr %t5, i32 %t490
  store i32 0, ptr %t491
  %t492 = mul i32 243, 4
  %t493 = getelementptr i8, ptr %t5, i32 %t492
  store i32 0, ptr %t493
  %t494 = mul i32 244, 4
  %t495 = getelementptr i8, ptr %t5, i32 %t494
  store i32 0, ptr %t495
  %t496 = mul i32 245, 4
  %t497 = getelementptr i8, ptr %t5, i32 %t496
  store i32 0, ptr %t497
  %t498 = mul i32 246, 4
  %t499 = getelementptr i8, ptr %t5, i32 %t498
  store i32 0, ptr %t499
  %t500 = mul i32 247, 4
  %t501 = getelementptr i8, ptr %t5, i32 %t500
  store i32 0, ptr %t501
  %t502 = mul i32 248, 4
  %t503 = getelementptr i8, ptr %t5, i32 %t502
  store i32 0, ptr %t503
  %t504 = mul i32 249, 4
  %t505 = getelementptr i8, ptr %t5, i32 %t504
  store i32 0, ptr %t505
  %t506 = mul i32 250, 4
  %t507 = getelementptr i8, ptr %t5, i32 %t506
  store i32 0, ptr %t507
  %t508 = mul i32 251, 4
  %t509 = getelementptr i8, ptr %t5, i32 %t508
  store i32 0, ptr %t509
  %t510 = mul i32 252, 4
  %t511 = getelementptr i8, ptr %t5, i32 %t510
  store i32 0, ptr %t511
  %t512 = mul i32 253, 4
  %t513 = getelementptr i8, ptr %t5, i32 %t512
  store i32 0, ptr %t513
  %t514 = mul i32 254, 4
  %t515 = getelementptr i8, ptr %t5, i32 %t514
  store i32 0, ptr %t515
  %t516 = mul i32 255, 4
  %t517 = getelementptr i8, ptr %t5, i32 %t516
  store i32 0, ptr %t517
  %t518 = mul i32 256, 4
  %t519 = getelementptr i8, ptr %t5, i32 %t518
  store i32 0, ptr %t519
  %t520 = mul i32 257, 4
  %t521 = getelementptr i8, ptr %t5, i32 %t520
  store i32 0, ptr %t521
  %t522 = mul i32 258, 4
  %t523 = getelementptr i8, ptr %t5, i32 %t522
  store i32 0, ptr %t523
  %t524 = mul i32 259, 4
  %t525 = getelementptr i8, ptr %t5, i32 %t524
  store i32 0, ptr %t525
  %t526 = mul i32 260, 4
  %t527 = getelementptr i8, ptr %t5, i32 %t526
  store i32 0, ptr %t527
  %t528 = mul i32 261, 4
  %t529 = getelementptr i8, ptr %t5, i32 %t528
  store i32 0, ptr %t529
  %t530 = mul i32 262, 4
  %t531 = getelementptr i8, ptr %t5, i32 %t530
  store i32 0, ptr %t531
  %t532 = mul i32 263, 4
  %t533 = getelementptr i8, ptr %t5, i32 %t532
  store i32 0, ptr %t533
  %t534 = mul i32 264, 4
  %t535 = getelementptr i8, ptr %t5, i32 %t534
  store i32 0, ptr %t535
  %t536 = mul i32 265, 4
  %t537 = getelementptr i8, ptr %t5, i32 %t536
  store i32 0, ptr %t537
  %t538 = mul i32 266, 4
  %t539 = getelementptr i8, ptr %t5, i32 %t538
  store i32 0, ptr %t539
  %t540 = mul i32 267, 4
  %t541 = getelementptr i8, ptr %t5, i32 %t540
  store i32 0, ptr %t541
  %t542 = mul i32 268, 4
  %t543 = getelementptr i8, ptr %t5, i32 %t542
  store i32 0, ptr %t543
  %t544 = mul i32 269, 4
  %t545 = getelementptr i8, ptr %t5, i32 %t544
  store i32 0, ptr %t545
  %t546 = mul i32 270, 4
  %t547 = getelementptr i8, ptr %t5, i32 %t546
  store i32 0, ptr %t547
  %t548 = mul i32 271, 4
  %t549 = getelementptr i8, ptr %t5, i32 %t548
  store i32 0, ptr %t549
  %t550 = mul i32 272, 4
  %t551 = getelementptr i8, ptr %t5, i32 %t550
  store i32 0, ptr %t551
  %t552 = mul i32 273, 4
  %t553 = getelementptr i8, ptr %t5, i32 %t552
  store i32 0, ptr %t553
  %t554 = mul i32 274, 4
  %t555 = getelementptr i8, ptr %t5, i32 %t554
  store i32 0, ptr %t555
  %t556 = mul i32 275, 4
  %t557 = getelementptr i8, ptr %t5, i32 %t556
  store i32 0, ptr %t557
  %t558 = mul i32 276, 4
  %t559 = getelementptr i8, ptr %t5, i32 %t558
  store i32 0, ptr %t559
  %t560 = mul i32 277, 4
  %t561 = getelementptr i8, ptr %t5, i32 %t560
  store i32 0, ptr %t561
  %t562 = mul i32 278, 4
  %t563 = getelementptr i8, ptr %t5, i32 %t562
  store i32 0, ptr %t563
  %t564 = mul i32 279, 4
  %t565 = getelementptr i8, ptr %t5, i32 %t564
  store i32 0, ptr %t565
  %t566 = mul i32 280, 4
  %t567 = getelementptr i8, ptr %t5, i32 %t566
  store i32 0, ptr %t567
  %t568 = mul i32 281, 4
  %t569 = getelementptr i8, ptr %t5, i32 %t568
  store i32 0, ptr %t569
  %t570 = mul i32 282, 4
  %t571 = getelementptr i8, ptr %t5, i32 %t570
  store i32 0, ptr %t571
  %t572 = mul i32 283, 4
  %t573 = getelementptr i8, ptr %t5, i32 %t572
  store i32 0, ptr %t573
  %t574 = mul i32 284, 4
  %t575 = getelementptr i8, ptr %t5, i32 %t574
  store i32 0, ptr %t575
  %t576 = mul i32 285, 4
  %t577 = getelementptr i8, ptr %t5, i32 %t576
  store i32 0, ptr %t577
  %t578 = mul i32 286, 4
  %t579 = getelementptr i8, ptr %t5, i32 %t578
  store i32 0, ptr %t579
  %t580 = mul i32 287, 4
  %t581 = getelementptr i8, ptr %t5, i32 %t580
  store i32 0, ptr %t581
  %t582 = mul i32 288, 4
  %t583 = getelementptr i8, ptr %t5, i32 %t582
  store i32 0, ptr %t583
  %t584 = mul i32 289, 4
  %t585 = getelementptr i8, ptr %t5, i32 %t584
  store i32 0, ptr %t585
  %t586 = mul i32 290, 4
  %t587 = getelementptr i8, ptr %t5, i32 %t586
  store i32 0, ptr %t587
  %t588 = mul i32 291, 4
  %t589 = getelementptr i8, ptr %t5, i32 %t588
  store i32 0, ptr %t589
  %t590 = mul i32 292, 4
  %t591 = getelementptr i8, ptr %t5, i32 %t590
  store i32 0, ptr %t591
  %t592 = mul i32 293, 4
  %t593 = getelementptr i8, ptr %t5, i32 %t592
  store i32 0, ptr %t593
  %t594 = mul i32 294, 4
  %t595 = getelementptr i8, ptr %t5, i32 %t594
  store i32 0, ptr %t595
  %t596 = mul i32 295, 4
  %t597 = getelementptr i8, ptr %t5, i32 %t596
  store i32 0, ptr %t597
  %t598 = mul i32 296, 4
  %t599 = getelementptr i8, ptr %t5, i32 %t598
  store i32 0, ptr %t599
  %t600 = mul i32 297, 4
  %t601 = getelementptr i8, ptr %t5, i32 %t600
  store i32 0, ptr %t601
  %t602 = mul i32 298, 4
  %t603 = getelementptr i8, ptr %t5, i32 %t602
  store i32 0, ptr %t603
  %t604 = mul i32 299, 4
  %t605 = getelementptr i8, ptr %t5, i32 %t604
  store i32 0, ptr %t605
  %ops.slot606 = alloca ptr
  %ops.owned606 = alloca i1
  store ptr %t2, ptr %ops.slot606
  store i1 true, ptr %ops.owned606
  %t607 = call ptr @malloc(i64 1208)
  %t608 = icmp ne ptr %t607, null
  br i1 %t608, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t609 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t609)
  unreachable
alloc.ok1:
  store i64 300, ptr %t607
  %t610 = getelementptr inbounds i8, ptr %t607, i64 8
  %t611 = mul i32 0, 4
  %t612 = getelementptr i8, ptr %t610, i32 %t611
  store i32 74, ptr %t612
  %t613 = mul i32 1, 4
  %t614 = getelementptr i8, ptr %t610, i32 %t613
  store i32 96, ptr %t614
  %t615 = mul i32 2, 4
  %t616 = getelementptr i8, ptr %t610, i32 %t615
  store i32 87, ptr %t616
  %t617 = mul i32 3, 4
  %t618 = getelementptr i8, ptr %t610, i32 %t617
  store i32 354, ptr %t618
  %t619 = mul i32 4, 4
  %t620 = getelementptr i8, ptr %t610, i32 %t619
  store i32 460, ptr %t620
  %t621 = mul i32 5, 4
  %t622 = getelementptr i8, ptr %t610, i32 %t621
  store i32 317, ptr %t622
  %t623 = mul i32 6, 4
  %t624 = getelementptr i8, ptr %t610, i32 %t623
  store i32 39, ptr %t624
  %t625 = mul i32 7, 4
  %t626 = getelementptr i8, ptr %t610, i32 %t625
  store i32 439, ptr %t626
  %t627 = mul i32 8, 4
  %t628 = getelementptr i8, ptr %t610, i32 %t627
  store i32 181, ptr %t628
  %t629 = mul i32 9, 4
  %t630 = getelementptr i8, ptr %t610, i32 %t629
  store i32 173, ptr %t630
  %t631 = mul i32 10, 4
  %t632 = getelementptr i8, ptr %t610, i32 %t631
  store i32 22, ptr %t632
  %t633 = mul i32 11, 4
  %t634 = getelementptr i8, ptr %t610, i32 %t633
  store i32 236, ptr %t634
  %t635 = mul i32 12, 4
  %t636 = getelementptr i8, ptr %t610, i32 %t635
  store i32 99, ptr %t636
  %t637 = mul i32 13, 4
  %t638 = getelementptr i8, ptr %t610, i32 %t637
  store i32 93, ptr %t638
  %t639 = mul i32 14, 4
  %t640 = getelementptr i8, ptr %t610, i32 %t639
  store i32 484, ptr %t640
  %t641 = mul i32 15, 4
  %t642 = getelementptr i8, ptr %t610, i32 %t641
  store i32 425, ptr %t642
  %t643 = mul i32 16, 4
  %t644 = getelementptr i8, ptr %t610, i32 %t643
  store i32 319, ptr %t644
  %t645 = mul i32 17, 4
  %t646 = getelementptr i8, ptr %t610, i32 %t645
  store i32 114, ptr %t646
  %t647 = mul i32 18, 4
  %t648 = getelementptr i8, ptr %t610, i32 %t647
  store i32 264, ptr %t648
  %t649 = mul i32 19, 4
  %t650 = getelementptr i8, ptr %t610, i32 %t649
  store i32 73, ptr %t650
  %t651 = mul i32 20, 4
  %t652 = getelementptr i8, ptr %t610, i32 %t651
  store i32 346, ptr %t652
  %t653 = mul i32 21, 4
  %t654 = getelementptr i8, ptr %t610, i32 %t653
  store i32 313, ptr %t654
  %t655 = mul i32 22, 4
  %t656 = getelementptr i8, ptr %t610, i32 %t655
  store i32 48, ptr %t656
  %t657 = mul i32 23, 4
  %t658 = getelementptr i8, ptr %t610, i32 %t657
  store i32 352, ptr %t658
  %t659 = mul i32 24, 4
  %t660 = getelementptr i8, ptr %t610, i32 %t659
  store i32 443, ptr %t660
  %t661 = mul i32 25, 4
  %t662 = getelementptr i8, ptr %t610, i32 %t661
  store i32 28, ptr %t662
  %t663 = mul i32 26, 4
  %t664 = getelementptr i8, ptr %t610, i32 %t663
  store i32 352, ptr %t664
  %t665 = mul i32 27, 4
  %t666 = getelementptr i8, ptr %t610, i32 %t665
  store i32 123, ptr %t666
  %t667 = mul i32 28, 4
  %t668 = getelementptr i8, ptr %t610, i32 %t667
  store i32 119, ptr %t668
  %t669 = mul i32 29, 4
  %t670 = getelementptr i8, ptr %t610, i32 %t669
  store i32 79, ptr %t670
  %t671 = mul i32 30, 4
  %t672 = getelementptr i8, ptr %t610, i32 %t671
  store i32 247, ptr %t672
  %t673 = mul i32 31, 4
  %t674 = getelementptr i8, ptr %t610, i32 %t673
  store i32 490, ptr %t674
  %t675 = mul i32 32, 4
  %t676 = getelementptr i8, ptr %t610, i32 %t675
  store i32 253, ptr %t676
  %t677 = mul i32 33, 4
  %t678 = getelementptr i8, ptr %t610, i32 %t677
  store i32 362, ptr %t678
  %t679 = mul i32 34, 4
  %t680 = getelementptr i8, ptr %t610, i32 %t679
  store i32 179, ptr %t680
  %t681 = mul i32 35, 4
  %t682 = getelementptr i8, ptr %t610, i32 %t681
  store i32 162, ptr %t682
  %t683 = mul i32 36, 4
  %t684 = getelementptr i8, ptr %t610, i32 %t683
  store i32 421, ptr %t684
  %t685 = mul i32 37, 4
  %t686 = getelementptr i8, ptr %t610, i32 %t685
  store i32 303, ptr %t686
  %t687 = mul i32 38, 4
  %t688 = getelementptr i8, ptr %t610, i32 %t687
  store i32 13, ptr %t688
  %t689 = mul i32 39, 4
  %t690 = getelementptr i8, ptr %t610, i32 %t689
  store i32 328, ptr %t690
  %t691 = mul i32 40, 4
  %t692 = getelementptr i8, ptr %t610, i32 %t691
  store i32 339, ptr %t692
  %t693 = mul i32 41, 4
  %t694 = getelementptr i8, ptr %t610, i32 %t693
  store i32 315, ptr %t694
  %t695 = mul i32 42, 4
  %t696 = getelementptr i8, ptr %t610, i32 %t695
  store i32 149, ptr %t696
  %t697 = mul i32 43, 4
  %t698 = getelementptr i8, ptr %t610, i32 %t697
  store i32 368, ptr %t698
  %t699 = mul i32 44, 4
  %t700 = getelementptr i8, ptr %t610, i32 %t699
  store i32 489, ptr %t700
  %t701 = mul i32 45, 4
  %t702 = getelementptr i8, ptr %t610, i32 %t701
  store i32 75, ptr %t702
  %t703 = mul i32 46, 4
  %t704 = getelementptr i8, ptr %t610, i32 %t703
  store i32 367, ptr %t704
  %t705 = mul i32 47, 4
  %t706 = getelementptr i8, ptr %t610, i32 %t705
  store i32 481, ptr %t706
  %t707 = mul i32 48, 4
  %t708 = getelementptr i8, ptr %t610, i32 %t707
  store i32 369, ptr %t708
  %t709 = mul i32 49, 4
  %t710 = getelementptr i8, ptr %t610, i32 %t709
  store i32 246, ptr %t710
  %t711 = mul i32 50, 4
  %t712 = getelementptr i8, ptr %t610, i32 %t711
  store i32 304, ptr %t712
  %t713 = mul i32 51, 4
  %t714 = getelementptr i8, ptr %t610, i32 %t713
  store i32 250, ptr %t714
  %t715 = mul i32 52, 4
  %t716 = getelementptr i8, ptr %t610, i32 %t715
  store i32 435, ptr %t716
  %t717 = mul i32 53, 4
  %t718 = getelementptr i8, ptr %t610, i32 %t717
  store i32 101, ptr %t718
  %t719 = mul i32 54, 4
  %t720 = getelementptr i8, ptr %t610, i32 %t719
  store i32 60, ptr %t720
  %t721 = mul i32 55, 4
  %t722 = getelementptr i8, ptr %t610, i32 %t721
  store i32 74, ptr %t722
  %t723 = mul i32 56, 4
  %t724 = getelementptr i8, ptr %t610, i32 %t723
  store i32 199, ptr %t724
  %t725 = mul i32 57, 4
  %t726 = getelementptr i8, ptr %t610, i32 %t725
  store i32 67, ptr %t726
  %t727 = mul i32 58, 4
  %t728 = getelementptr i8, ptr %t610, i32 %t727
  store i32 8, ptr %t728
  %t729 = mul i32 59, 4
  %t730 = getelementptr i8, ptr %t610, i32 %t729
  store i32 40, ptr %t730
  %t731 = mul i32 60, 4
  %t732 = getelementptr i8, ptr %t610, i32 %t731
  store i32 429, ptr %t732
  %t733 = mul i32 61, 4
  %t734 = getelementptr i8, ptr %t610, i32 %t733
  store i32 122, ptr %t734
  %t735 = mul i32 62, 4
  %t736 = getelementptr i8, ptr %t610, i32 %t735
  store i32 239, ptr %t736
  %t737 = mul i32 63, 4
  %t738 = getelementptr i8, ptr %t610, i32 %t737
  store i32 166, ptr %t738
  %t739 = mul i32 64, 4
  %t740 = getelementptr i8, ptr %t610, i32 %t739
  store i32 72, ptr %t740
  %t741 = mul i32 65, 4
  %t742 = getelementptr i8, ptr %t610, i32 %t741
  store i32 162, ptr %t742
  %t743 = mul i32 66, 4
  %t744 = getelementptr i8, ptr %t610, i32 %t743
  store i32 122, ptr %t744
  %t745 = mul i32 67, 4
  %t746 = getelementptr i8, ptr %t610, i32 %t745
  store i32 88, ptr %t746
  %t747 = mul i32 68, 4
  %t748 = getelementptr i8, ptr %t610, i32 %t747
  store i32 313, ptr %t748
  %t749 = mul i32 69, 4
  %t750 = getelementptr i8, ptr %t610, i32 %t749
  store i32 264, ptr %t750
  %t751 = mul i32 70, 4
  %t752 = getelementptr i8, ptr %t610, i32 %t751
  store i32 102, ptr %t752
  %t753 = mul i32 71, 4
  %t754 = getelementptr i8, ptr %t610, i32 %t753
  store i32 139, ptr %t754
  %t755 = mul i32 72, 4
  %t756 = getelementptr i8, ptr %t610, i32 %t755
  store i32 253, ptr %t756
  %t757 = mul i32 73, 4
  %t758 = getelementptr i8, ptr %t610, i32 %t757
  store i32 295, ptr %t758
  %t759 = mul i32 74, 4
  %t760 = getelementptr i8, ptr %t610, i32 %t759
  store i32 92, ptr %t760
  %t761 = mul i32 75, 4
  %t762 = getelementptr i8, ptr %t610, i32 %t761
  store i32 299, ptr %t762
  %t763 = mul i32 76, 4
  %t764 = getelementptr i8, ptr %t610, i32 %t763
  store i32 301, ptr %t764
  %t765 = mul i32 77, 4
  %t766 = getelementptr i8, ptr %t610, i32 %t765
  store i32 9, ptr %t766
  %t767 = mul i32 78, 4
  %t768 = getelementptr i8, ptr %t610, i32 %t767
  store i32 47, ptr %t768
  %t769 = mul i32 79, 4
  %t770 = getelementptr i8, ptr %t610, i32 %t769
  store i32 127, ptr %t770
  %t771 = mul i32 80, 4
  %t772 = getelementptr i8, ptr %t610, i32 %t771
  store i32 184, ptr %t772
  %t773 = mul i32 81, 4
  %t774 = getelementptr i8, ptr %t610, i32 %t773
  store i32 494, ptr %t774
  %t775 = mul i32 82, 4
  %t776 = getelementptr i8, ptr %t610, i32 %t775
  store i32 173, ptr %t776
  %t777 = mul i32 83, 4
  %t778 = getelementptr i8, ptr %t610, i32 %t777
  store i32 15, ptr %t778
  %t779 = mul i32 84, 4
  %t780 = getelementptr i8, ptr %t610, i32 %t779
  store i32 120, ptr %t780
  %t781 = mul i32 85, 4
  %t782 = getelementptr i8, ptr %t610, i32 %t781
  store i32 53, ptr %t782
  %t783 = mul i32 86, 4
  %t784 = getelementptr i8, ptr %t610, i32 %t783
  store i32 340, ptr %t784
  %t785 = mul i32 87, 4
  %t786 = getelementptr i8, ptr %t610, i32 %t785
  store i32 418, ptr %t786
  %t787 = mul i32 88, 4
  %t788 = getelementptr i8, ptr %t610, i32 %t787
  store i32 158, ptr %t788
  %t789 = mul i32 89, 4
  %t790 = getelementptr i8, ptr %t610, i32 %t789
  store i32 481, ptr %t790
  %t791 = mul i32 90, 4
  %t792 = getelementptr i8, ptr %t610, i32 %t791
  store i32 62, ptr %t792
  %t793 = mul i32 91, 4
  %t794 = getelementptr i8, ptr %t610, i32 %t793
  store i32 430, ptr %t794
  %t795 = mul i32 92, 4
  %t796 = getelementptr i8, ptr %t610, i32 %t795
  store i32 155, ptr %t796
  %t797 = mul i32 93, 4
  %t798 = getelementptr i8, ptr %t610, i32 %t797
  store i32 247, ptr %t798
  %t799 = mul i32 94, 4
  %t800 = getelementptr i8, ptr %t610, i32 %t799
  store i32 256, ptr %t800
  %t801 = mul i32 95, 4
  %t802 = getelementptr i8, ptr %t610, i32 %t801
  store i32 334, ptr %t802
  %t803 = mul i32 96, 4
  %t804 = getelementptr i8, ptr %t610, i32 %t803
  store i32 446, ptr %t804
  %t805 = mul i32 97, 4
  %t806 = getelementptr i8, ptr %t610, i32 %t805
  store i32 76, ptr %t806
  %t807 = mul i32 98, 4
  %t808 = getelementptr i8, ptr %t610, i32 %t807
  store i32 43, ptr %t808
  %t809 = mul i32 99, 4
  %t810 = getelementptr i8, ptr %t610, i32 %t809
  store i32 485, ptr %t810
  %t811 = mul i32 100, 4
  %t812 = getelementptr i8, ptr %t610, i32 %t811
  store i32 117, ptr %t812
  %t813 = mul i32 101, 4
  %t814 = getelementptr i8, ptr %t610, i32 %t813
  store i32 474, ptr %t814
  %t815 = mul i32 102, 4
  %t816 = getelementptr i8, ptr %t610, i32 %t815
  store i32 261, ptr %t816
  %t817 = mul i32 103, 4
  %t818 = getelementptr i8, ptr %t610, i32 %t817
  store i32 166, ptr %t818
  %t819 = mul i32 104, 4
  %t820 = getelementptr i8, ptr %t610, i32 %t819
  store i32 480, ptr %t820
  %t821 = mul i32 105, 4
  %t822 = getelementptr i8, ptr %t610, i32 %t821
  store i32 95, ptr %t822
  %t823 = mul i32 106, 4
  %t824 = getelementptr i8, ptr %t610, i32 %t823
  store i32 149, ptr %t824
  %t825 = mul i32 107, 4
  %t826 = getelementptr i8, ptr %t610, i32 %t825
  store i32 299, ptr %t826
  %t827 = mul i32 108, 4
  %t828 = getelementptr i8, ptr %t610, i32 %t827
  store i32 188, ptr %t828
  %t829 = mul i32 109, 4
  %t830 = getelementptr i8, ptr %t610, i32 %t829
  store i32 79, ptr %t830
  %t831 = mul i32 110, 4
  %t832 = getelementptr i8, ptr %t610, i32 %t831
  store i32 137, ptr %t832
  %t833 = mul i32 111, 4
  %t834 = getelementptr i8, ptr %t610, i32 %t833
  store i32 82, ptr %t834
  %t835 = mul i32 112, 4
  %t836 = getelementptr i8, ptr %t610, i32 %t835
  store i32 499, ptr %t836
  %t837 = mul i32 113, 4
  %t838 = getelementptr i8, ptr %t610, i32 %t837
  store i32 249, ptr %t838
  %t839 = mul i32 114, 4
  %t840 = getelementptr i8, ptr %t610, i32 %t839
  store i32 333, ptr %t840
  %t841 = mul i32 115, 4
  %t842 = getelementptr i8, ptr %t610, i32 %t841
  store i32 42, ptr %t842
  %t843 = mul i32 116, 4
  %t844 = getelementptr i8, ptr %t610, i32 %t843
  store i32 197, ptr %t844
  %t845 = mul i32 117, 4
  %t846 = getelementptr i8, ptr %t610, i32 %t845
  store i32 249, ptr %t846
  %t847 = mul i32 118, 4
  %t848 = getelementptr i8, ptr %t610, i32 %t847
  store i32 155, ptr %t848
  %t849 = mul i32 119, 4
  %t850 = getelementptr i8, ptr %t610, i32 %t849
  store i32 496, ptr %t850
  %t851 = mul i32 120, 4
  %t852 = getelementptr i8, ptr %t610, i32 %t851
  store i32 203, ptr %t852
  %t853 = mul i32 121, 4
  %t854 = getelementptr i8, ptr %t610, i32 %t853
  store i32 63, ptr %t854
  %t855 = mul i32 122, 4
  %t856 = getelementptr i8, ptr %t610, i32 %t855
  store i32 110, ptr %t856
  %t857 = mul i32 123, 4
  %t858 = getelementptr i8, ptr %t610, i32 %t857
  store i32 381, ptr %t858
  %t859 = mul i32 124, 4
  %t860 = getelementptr i8, ptr %t610, i32 %t859
  store i32 264, ptr %t860
  %t861 = mul i32 125, 4
  %t862 = getelementptr i8, ptr %t610, i32 %t861
  store i32 458, ptr %t862
  %t863 = mul i32 126, 4
  %t864 = getelementptr i8, ptr %t610, i32 %t863
  store i32 237, ptr %t864
  %t865 = mul i32 127, 4
  %t866 = getelementptr i8, ptr %t610, i32 %t865
  store i32 30, ptr %t866
  %t867 = mul i32 128, 4
  %t868 = getelementptr i8, ptr %t610, i32 %t867
  store i32 406, ptr %t868
  %t869 = mul i32 129, 4
  %t870 = getelementptr i8, ptr %t610, i32 %t869
  store i32 296, ptr %t870
  %t871 = mul i32 130, 4
  %t872 = getelementptr i8, ptr %t610, i32 %t871
  store i32 210, ptr %t872
  %t873 = mul i32 131, 4
  %t874 = getelementptr i8, ptr %t610, i32 %t873
  store i32 344, ptr %t874
  %t875 = mul i32 132, 4
  %t876 = getelementptr i8, ptr %t610, i32 %t875
  store i32 449, ptr %t876
  %t877 = mul i32 133, 4
  %t878 = getelementptr i8, ptr %t610, i32 %t877
  store i32 332, ptr %t878
  %t879 = mul i32 134, 4
  %t880 = getelementptr i8, ptr %t610, i32 %t879
  store i32 92, ptr %t880
  %t881 = mul i32 135, 4
  %t882 = getelementptr i8, ptr %t610, i32 %t881
  store i32 364, ptr %t882
  %t883 = mul i32 136, 4
  %t884 = getelementptr i8, ptr %t610, i32 %t883
  store i32 215, ptr %t884
  %t885 = mul i32 137, 4
  %t886 = getelementptr i8, ptr %t610, i32 %t885
  store i32 311, ptr %t886
  %t887 = mul i32 138, 4
  %t888 = getelementptr i8, ptr %t610, i32 %t887
  store i32 237, ptr %t888
  %t889 = mul i32 139, 4
  %t890 = getelementptr i8, ptr %t610, i32 %t889
  store i32 250, ptr %t890
  %t891 = mul i32 140, 4
  %t892 = getelementptr i8, ptr %t610, i32 %t891
  store i32 415, ptr %t892
  %t893 = mul i32 141, 4
  %t894 = getelementptr i8, ptr %t610, i32 %t893
  store i32 81, ptr %t894
  %t895 = mul i32 142, 4
  %t896 = getelementptr i8, ptr %t610, i32 %t895
  store i32 389, ptr %t896
  %t897 = mul i32 143, 4
  %t898 = getelementptr i8, ptr %t610, i32 %t897
  store i32 183, ptr %t898
  %t899 = mul i32 144, 4
  %t900 = getelementptr i8, ptr %t610, i32 %t899
  store i32 151, ptr %t900
  %t901 = mul i32 145, 4
  %t902 = getelementptr i8, ptr %t610, i32 %t901
  store i32 10, ptr %t902
  %t903 = mul i32 146, 4
  %t904 = getelementptr i8, ptr %t610, i32 %t903
  store i32 350, ptr %t904
  %t905 = mul i32 147, 4
  %t906 = getelementptr i8, ptr %t610, i32 %t905
  store i32 130, ptr %t906
  %t907 = mul i32 148, 4
  %t908 = getelementptr i8, ptr %t610, i32 %t907
  store i32 93, ptr %t908
  %t909 = mul i32 149, 4
  %t910 = getelementptr i8, ptr %t610, i32 %t909
  store i32 395, ptr %t910
  %t911 = mul i32 150, 4
  %t912 = getelementptr i8, ptr %t610, i32 %t911
  store i32 416, ptr %t912
  %t913 = mul i32 151, 4
  %t914 = getelementptr i8, ptr %t610, i32 %t913
  store i32 69, ptr %t914
  %t915 = mul i32 152, 4
  %t916 = getelementptr i8, ptr %t610, i32 %t915
  store i32 330, ptr %t916
  %t917 = mul i32 153, 4
  %t918 = getelementptr i8, ptr %t610, i32 %t917
  store i32 224, ptr %t918
  %t919 = mul i32 154, 4
  %t920 = getelementptr i8, ptr %t610, i32 %t919
  store i32 383, ptr %t920
  %t921 = mul i32 155, 4
  %t922 = getelementptr i8, ptr %t610, i32 %t921
  store i32 89, ptr %t922
  %t923 = mul i32 156, 4
  %t924 = getelementptr i8, ptr %t610, i32 %t923
  store i32 333, ptr %t924
  %t925 = mul i32 157, 4
  %t926 = getelementptr i8, ptr %t610, i32 %t925
  store i32 364, ptr %t926
  %t927 = mul i32 158, 4
  %t928 = getelementptr i8, ptr %t610, i32 %t927
  store i32 227, ptr %t928
  %t929 = mul i32 159, 4
  %t930 = getelementptr i8, ptr %t610, i32 %t929
  store i32 407, ptr %t930
  %t931 = mul i32 160, 4
  %t932 = getelementptr i8, ptr %t610, i32 %t931
  store i32 119, ptr %t932
  %t933 = mul i32 161, 4
  %t934 = getelementptr i8, ptr %t610, i32 %t933
  store i32 139, ptr %t934
  %t935 = mul i32 162, 4
  %t936 = getelementptr i8, ptr %t610, i32 %t935
  store i32 2, ptr %t936
  %t937 = mul i32 163, 4
  %t938 = getelementptr i8, ptr %t610, i32 %t937
  store i32 258, ptr %t938
  %t939 = mul i32 164, 4
  %t940 = getelementptr i8, ptr %t610, i32 %t939
  store i32 41, ptr %t940
  %t941 = mul i32 165, 4
  %t942 = getelementptr i8, ptr %t610, i32 %t941
  store i32 352, ptr %t942
  %t943 = mul i32 166, 4
  %t944 = getelementptr i8, ptr %t610, i32 %t943
  store i32 291, ptr %t944
  %t945 = mul i32 167, 4
  %t946 = getelementptr i8, ptr %t610, i32 %t945
  store i32 279, ptr %t946
  %t947 = mul i32 168, 4
  %t948 = getelementptr i8, ptr %t610, i32 %t947
  store i32 269, ptr %t948
  %t949 = mul i32 169, 4
  %t950 = getelementptr i8, ptr %t610, i32 %t949
  store i32 177, ptr %t950
  %t951 = mul i32 170, 4
  %t952 = getelementptr i8, ptr %t610, i32 %t951
  store i32 407, ptr %t952
  %t953 = mul i32 171, 4
  %t954 = getelementptr i8, ptr %t610, i32 %t953
  store i32 175, ptr %t954
  %t955 = mul i32 172, 4
  %t956 = getelementptr i8, ptr %t610, i32 %t955
  store i32 372, ptr %t956
  %t957 = mul i32 173, 4
  %t958 = getelementptr i8, ptr %t610, i32 %t957
  store i32 446, ptr %t958
  %t959 = mul i32 174, 4
  %t960 = getelementptr i8, ptr %t610, i32 %t959
  store i32 167, ptr %t960
  %t961 = mul i32 175, 4
  %t962 = getelementptr i8, ptr %t610, i32 %t961
  store i32 401, ptr %t962
  %t963 = mul i32 176, 4
  %t964 = getelementptr i8, ptr %t610, i32 %t963
  store i32 115, ptr %t964
  %t965 = mul i32 177, 4
  %t966 = getelementptr i8, ptr %t610, i32 %t965
  store i32 417, ptr %t966
  %t967 = mul i32 178, 4
  %t968 = getelementptr i8, ptr %t610, i32 %t967
  store i32 425, ptr %t968
  %t969 = mul i32 179, 4
  %t970 = getelementptr i8, ptr %t610, i32 %t969
  store i32 191, ptr %t970
  %t971 = mul i32 180, 4
  %t972 = getelementptr i8, ptr %t610, i32 %t971
  store i32 357, ptr %t972
  %t973 = mul i32 181, 4
  %t974 = getelementptr i8, ptr %t610, i32 %t973
  store i32 331, ptr %t974
  %t975 = mul i32 182, 4
  %t976 = getelementptr i8, ptr %t610, i32 %t975
  store i32 150, ptr %t976
  %t977 = mul i32 183, 4
  %t978 = getelementptr i8, ptr %t610, i32 %t977
  store i32 500, ptr %t978
  %t979 = mul i32 184, 4
  %t980 = getelementptr i8, ptr %t610, i32 %t979
  store i32 175, ptr %t980
  %t981 = mul i32 185, 4
  %t982 = getelementptr i8, ptr %t610, i32 %t981
  store i32 4, ptr %t982
  %t983 = mul i32 186, 4
  %t984 = getelementptr i8, ptr %t610, i32 %t983
  store i32 230, ptr %t984
  %t985 = mul i32 187, 4
  %t986 = getelementptr i8, ptr %t610, i32 %t985
  store i32 385, ptr %t986
  %t987 = mul i32 188, 4
  %t988 = getelementptr i8, ptr %t610, i32 %t987
  store i32 66, ptr %t988
  %t989 = mul i32 189, 4
  %t990 = getelementptr i8, ptr %t610, i32 %t989
  store i32 209, ptr %t990
  %t991 = mul i32 190, 4
  %t992 = getelementptr i8, ptr %t610, i32 %t991
  store i32 419, ptr %t992
  %t993 = mul i32 191, 4
  %t994 = getelementptr i8, ptr %t610, i32 %t993
  store i32 240, ptr %t994
  %t995 = mul i32 192, 4
  %t996 = getelementptr i8, ptr %t610, i32 %t995
  store i32 359, ptr %t996
  %t997 = mul i32 193, 4
  %t998 = getelementptr i8, ptr %t610, i32 %t997
  store i32 44, ptr %t998
  %t999 = mul i32 194, 4
  %t1000 = getelementptr i8, ptr %t610, i32 %t999
  store i32 435, ptr %t1000
  %t1001 = mul i32 195, 4
  %t1002 = getelementptr i8, ptr %t610, i32 %t1001
  store i32 474, ptr %t1002
  %t1003 = mul i32 196, 4
  %t1004 = getelementptr i8, ptr %t610, i32 %t1003
  store i32 264, ptr %t1004
  %t1005 = mul i32 197, 4
  %t1006 = getelementptr i8, ptr %t610, i32 %t1005
  store i32 194, ptr %t1006
  %t1007 = mul i32 198, 4
  %t1008 = getelementptr i8, ptr %t610, i32 %t1007
  store i32 213, ptr %t1008
  %t1009 = mul i32 199, 4
  %t1010 = getelementptr i8, ptr %t610, i32 %t1009
  store i32 106, ptr %t1010
  %t1011 = mul i32 200, 4
  %t1012 = getelementptr i8, ptr %t610, i32 %t1011
  store i32 91, ptr %t1012
  %t1013 = mul i32 201, 4
  %t1014 = getelementptr i8, ptr %t610, i32 %t1013
  store i32 28, ptr %t1014
  %t1015 = mul i32 202, 4
  %t1016 = getelementptr i8, ptr %t610, i32 %t1015
  store i32 308, ptr %t1016
  %t1017 = mul i32 203, 4
  %t1018 = getelementptr i8, ptr %t610, i32 %t1017
  store i32 203, ptr %t1018
  %t1019 = mul i32 204, 4
  %t1020 = getelementptr i8, ptr %t610, i32 %t1019
  store i32 84, ptr %t1020
  %t1021 = mul i32 205, 4
  %t1022 = getelementptr i8, ptr %t610, i32 %t1021
  store i32 236, ptr %t1022
  %t1023 = mul i32 206, 4
  %t1024 = getelementptr i8, ptr %t610, i32 %t1023
  store i32 472, ptr %t1024
  %t1025 = mul i32 207, 4
  %t1026 = getelementptr i8, ptr %t610, i32 %t1025
  store i32 326, ptr %t1026
  %t1027 = mul i32 208, 4
  %t1028 = getelementptr i8, ptr %t610, i32 %t1027
  store i32 484, ptr %t1028
  %t1029 = mul i32 209, 4
  %t1030 = getelementptr i8, ptr %t610, i32 %t1029
  store i32 219, ptr %t1030
  %t1031 = mul i32 210, 4
  %t1032 = getelementptr i8, ptr %t610, i32 %t1031
  store i32 378, ptr %t1032
  %t1033 = mul i32 211, 4
  %t1034 = getelementptr i8, ptr %t610, i32 %t1033
  store i32 271, ptr %t1034
  %t1035 = mul i32 212, 4
  %t1036 = getelementptr i8, ptr %t610, i32 %t1035
  store i32 162, ptr %t1036
  %t1037 = mul i32 213, 4
  %t1038 = getelementptr i8, ptr %t610, i32 %t1037
  store i32 17, ptr %t1038
  %t1039 = mul i32 214, 4
  %t1040 = getelementptr i8, ptr %t610, i32 %t1039
  store i32 0, ptr %t1040
  %t1041 = mul i32 215, 4
  %t1042 = getelementptr i8, ptr %t610, i32 %t1041
  store i32 294, ptr %t1042
  %t1043 = mul i32 216, 4
  %t1044 = getelementptr i8, ptr %t610, i32 %t1043
  store i32 482, ptr %t1044
  %t1045 = mul i32 217, 4
  %t1046 = getelementptr i8, ptr %t610, i32 %t1045
  store i32 59, ptr %t1046
  %t1047 = mul i32 218, 4
  %t1048 = getelementptr i8, ptr %t610, i32 %t1047
  store i32 136, ptr %t1048
  %t1049 = mul i32 219, 4
  %t1050 = getelementptr i8, ptr %t610, i32 %t1049
  store i32 216, ptr %t1050
  %t1051 = mul i32 220, 4
  %t1052 = getelementptr i8, ptr %t610, i32 %t1051
  store i32 289, ptr %t1052
  %t1053 = mul i32 221, 4
  %t1054 = getelementptr i8, ptr %t610, i32 %t1053
  store i32 357, ptr %t1054
  %t1055 = mul i32 222, 4
  %t1056 = getelementptr i8, ptr %t610, i32 %t1055
  store i32 110, ptr %t1056
  %t1057 = mul i32 223, 4
  %t1058 = getelementptr i8, ptr %t610, i32 %t1057
  store i32 442, ptr %t1058
  %t1059 = mul i32 224, 4
  %t1060 = getelementptr i8, ptr %t610, i32 %t1059
  store i32 37, ptr %t1060
  %t1061 = mul i32 225, 4
  %t1062 = getelementptr i8, ptr %t610, i32 %t1061
  store i32 90, ptr %t1062
  %t1063 = mul i32 226, 4
  %t1064 = getelementptr i8, ptr %t610, i32 %t1063
  store i32 147, ptr %t1064
  %t1065 = mul i32 227, 4
  %t1066 = getelementptr i8, ptr %t610, i32 %t1065
  store i32 343, ptr %t1066
  %t1067 = mul i32 228, 4
  %t1068 = getelementptr i8, ptr %t610, i32 %t1067
  store i32 97, ptr %t1068
  %t1069 = mul i32 229, 4
  %t1070 = getelementptr i8, ptr %t610, i32 %t1069
  store i32 118, ptr %t1070
  %t1071 = mul i32 230, 4
  %t1072 = getelementptr i8, ptr %t610, i32 %t1071
  store i32 314, ptr %t1072
  %t1073 = mul i32 231, 4
  %t1074 = getelementptr i8, ptr %t610, i32 %t1073
  store i32 146, ptr %t1074
  %t1075 = mul i32 232, 4
  %t1076 = getelementptr i8, ptr %t610, i32 %t1075
  store i32 231, ptr %t1076
  %t1077 = mul i32 233, 4
  %t1078 = getelementptr i8, ptr %t610, i32 %t1077
  store i32 354, ptr %t1078
  %t1079 = mul i32 234, 4
  %t1080 = getelementptr i8, ptr %t610, i32 %t1079
  store i32 238, ptr %t1080
  %t1081 = mul i32 235, 4
  %t1082 = getelementptr i8, ptr %t610, i32 %t1081
  store i32 110, ptr %t1082
  %t1083 = mul i32 236, 4
  %t1084 = getelementptr i8, ptr %t610, i32 %t1083
  store i32 190, ptr %t1084
  %t1085 = mul i32 237, 4
  %t1086 = getelementptr i8, ptr %t610, i32 %t1085
  store i32 115, ptr %t1086
  %t1087 = mul i32 238, 4
  %t1088 = getelementptr i8, ptr %t610, i32 %t1087
  store i32 414, ptr %t1088
  %t1089 = mul i32 239, 4
  %t1090 = getelementptr i8, ptr %t610, i32 %t1089
  store i32 183, ptr %t1090
  %t1091 = mul i32 240, 4
  %t1092 = getelementptr i8, ptr %t610, i32 %t1091
  store i32 476, ptr %t1092
  %t1093 = mul i32 241, 4
  %t1094 = getelementptr i8, ptr %t610, i32 %t1093
  store i32 303, ptr %t1094
  %t1095 = mul i32 242, 4
  %t1096 = getelementptr i8, ptr %t610, i32 %t1095
  store i32 156, ptr %t1096
  %t1097 = mul i32 243, 4
  %t1098 = getelementptr i8, ptr %t610, i32 %t1097
  store i32 49, ptr %t1098
  %t1099 = mul i32 244, 4
  %t1100 = getelementptr i8, ptr %t610, i32 %t1099
  store i32 304, ptr %t1100
  %t1101 = mul i32 245, 4
  %t1102 = getelementptr i8, ptr %t610, i32 %t1101
  store i32 27, ptr %t1102
  %t1103 = mul i32 246, 4
  %t1104 = getelementptr i8, ptr %t610, i32 %t1103
  store i32 242, ptr %t1104
  %t1105 = mul i32 247, 4
  %t1106 = getelementptr i8, ptr %t610, i32 %t1105
  store i32 73, ptr %t1106
  %t1107 = mul i32 248, 4
  %t1108 = getelementptr i8, ptr %t610, i32 %t1107
  store i32 132, ptr %t1108
  %t1109 = mul i32 249, 4
  %t1110 = getelementptr i8, ptr %t610, i32 %t1109
  store i32 177, ptr %t1110
  %t1111 = mul i32 250, 4
  %t1112 = getelementptr i8, ptr %t610, i32 %t1111
  store i32 198, ptr %t1112
  %t1113 = mul i32 251, 4
  %t1114 = getelementptr i8, ptr %t610, i32 %t1113
  store i32 166, ptr %t1114
  %t1115 = mul i32 252, 4
  %t1116 = getelementptr i8, ptr %t610, i32 %t1115
  store i32 466, ptr %t1116
  %t1117 = mul i32 253, 4
  %t1118 = getelementptr i8, ptr %t610, i32 %t1117
  store i32 297, ptr %t1118
  %t1119 = mul i32 254, 4
  %t1120 = getelementptr i8, ptr %t610, i32 %t1119
  store i32 241, ptr %t1120
  %t1121 = mul i32 255, 4
  %t1122 = getelementptr i8, ptr %t610, i32 %t1121
  store i32 35, ptr %t1122
  %t1123 = mul i32 256, 4
  %t1124 = getelementptr i8, ptr %t610, i32 %t1123
  store i32 188, ptr %t1124
  %t1125 = mul i32 257, 4
  %t1126 = getelementptr i8, ptr %t610, i32 %t1125
  store i32 462, ptr %t1126
  %t1127 = mul i32 258, 4
  %t1128 = getelementptr i8, ptr %t610, i32 %t1127
  store i32 387, ptr %t1128
  %t1129 = mul i32 259, 4
  %t1130 = getelementptr i8, ptr %t610, i32 %t1129
  store i32 352, ptr %t1130
  %t1131 = mul i32 260, 4
  %t1132 = getelementptr i8, ptr %t610, i32 %t1131
  store i32 156, ptr %t1132
  %t1133 = mul i32 261, 4
  %t1134 = getelementptr i8, ptr %t610, i32 %t1133
  store i32 24, ptr %t1134
  %t1135 = mul i32 262, 4
  %t1136 = getelementptr i8, ptr %t610, i32 %t1135
  store i32 175, ptr %t1136
  %t1137 = mul i32 263, 4
  %t1138 = getelementptr i8, ptr %t610, i32 %t1137
  store i32 347, ptr %t1138
  %t1139 = mul i32 264, 4
  %t1140 = getelementptr i8, ptr %t610, i32 %t1139
  store i32 392, ptr %t1140
  %t1141 = mul i32 265, 4
  %t1142 = getelementptr i8, ptr %t610, i32 %t1141
  store i32 248, ptr %t1142
  %t1143 = mul i32 266, 4
  %t1144 = getelementptr i8, ptr %t610, i32 %t1143
  store i32 121, ptr %t1144
  %t1145 = mul i32 267, 4
  %t1146 = getelementptr i8, ptr %t610, i32 %t1145
  store i32 279, ptr %t1146
  %t1147 = mul i32 268, 4
  %t1148 = getelementptr i8, ptr %t610, i32 %t1147
  store i32 454, ptr %t1148
  %t1149 = mul i32 269, 4
  %t1150 = getelementptr i8, ptr %t610, i32 %t1149
  store i32 394, ptr %t1150
  %t1151 = mul i32 270, 4
  %t1152 = getelementptr i8, ptr %t610, i32 %t1151
  store i32 246, ptr %t1152
  %t1153 = mul i32 271, 4
  %t1154 = getelementptr i8, ptr %t610, i32 %t1153
  store i32 303, ptr %t1154
  %t1155 = mul i32 272, 4
  %t1156 = getelementptr i8, ptr %t610, i32 %t1155
  store i32 452, ptr %t1156
  %t1157 = mul i32 273, 4
  %t1158 = getelementptr i8, ptr %t610, i32 %t1157
  store i32 166, ptr %t1158
  %t1159 = mul i32 274, 4
  %t1160 = getelementptr i8, ptr %t610, i32 %t1159
  store i32 334, ptr %t1160
  %t1161 = mul i32 275, 4
  %t1162 = getelementptr i8, ptr %t610, i32 %t1161
  store i32 312, ptr %t1162
  %t1163 = mul i32 276, 4
  %t1164 = getelementptr i8, ptr %t610, i32 %t1163
  store i32 210, ptr %t1164
  %t1165 = mul i32 277, 4
  %t1166 = getelementptr i8, ptr %t610, i32 %t1165
  store i32 88, ptr %t1166
  %t1167 = mul i32 278, 4
  %t1168 = getelementptr i8, ptr %t610, i32 %t1167
  store i32 284, ptr %t1168
  %t1169 = mul i32 279, 4
  %t1170 = getelementptr i8, ptr %t610, i32 %t1169
  store i32 85, ptr %t1170
  %t1171 = mul i32 280, 4
  %t1172 = getelementptr i8, ptr %t610, i32 %t1171
  store i32 130, ptr %t1172
  %t1173 = mul i32 281, 4
  %t1174 = getelementptr i8, ptr %t610, i32 %t1173
  store i32 273, ptr %t1174
  %t1175 = mul i32 282, 4
  %t1176 = getelementptr i8, ptr %t610, i32 %t1175
  store i32 153, ptr %t1176
  %t1177 = mul i32 283, 4
  %t1178 = getelementptr i8, ptr %t610, i32 %t1177
  store i32 431, ptr %t1178
  %t1179 = mul i32 284, 4
  %t1180 = getelementptr i8, ptr %t610, i32 %t1179
  store i32 167, ptr %t1180
  %t1181 = mul i32 285, 4
  %t1182 = getelementptr i8, ptr %t610, i32 %t1181
  store i32 146, ptr %t1182
  %t1183 = mul i32 286, 4
  %t1184 = getelementptr i8, ptr %t610, i32 %t1183
  store i32 370, ptr %t1184
  %t1185 = mul i32 287, 4
  %t1186 = getelementptr i8, ptr %t610, i32 %t1185
  store i32 172, ptr %t1186
  %t1187 = mul i32 288, 4
  %t1188 = getelementptr i8, ptr %t610, i32 %t1187
  store i32 471, ptr %t1188
  %t1189 = mul i32 289, 4
  %t1190 = getelementptr i8, ptr %t610, i32 %t1189
  store i32 484, ptr %t1190
  %t1191 = mul i32 290, 4
  %t1192 = getelementptr i8, ptr %t610, i32 %t1191
  store i32 47, ptr %t1192
  %t1193 = mul i32 291, 4
  %t1194 = getelementptr i8, ptr %t610, i32 %t1193
  store i32 99, ptr %t1194
  %t1195 = mul i32 292, 4
  %t1196 = getelementptr i8, ptr %t610, i32 %t1195
  store i32 175, ptr %t1196
  %t1197 = mul i32 293, 4
  %t1198 = getelementptr i8, ptr %t610, i32 %t1197
  store i32 433, ptr %t1198
  %t1199 = mul i32 294, 4
  %t1200 = getelementptr i8, ptr %t610, i32 %t1199
  store i32 19, ptr %t1200
  %t1201 = mul i32 295, 4
  %t1202 = getelementptr i8, ptr %t610, i32 %t1201
  store i32 262, ptr %t1202
  %t1203 = mul i32 296, 4
  %t1204 = getelementptr i8, ptr %t610, i32 %t1203
  store i32 383, ptr %t1204
  %t1205 = mul i32 297, 4
  %t1206 = getelementptr i8, ptr %t610, i32 %t1205
  store i32 440, ptr %t1206
  %t1207 = mul i32 298, 4
  %t1208 = getelementptr i8, ptr %t610, i32 %t1207
  store i32 488, ptr %t1208
  %t1209 = mul i32 299, 4
  %t1210 = getelementptr i8, ptr %t610, i32 %t1209
  store i32 218, ptr %t1210
  %a0.slot1211 = alloca ptr
  %a0.owned1211 = alloca i1
  store ptr %t607, ptr %a0.slot1211
  store i1 true, ptr %a0.owned1211
  %t1212 = call ptr @malloc(i64 32)
  %t1213 = icmp ne ptr %t1212, null
  br i1 %t1213, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t1214 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1214)
  unreachable
alloc.ok2:
  store i64 6, ptr %t1212
  %t1215 = getelementptr inbounds i8, ptr %t1212, i64 8
  %t1216 = mul i32 0, 4
  %t1217 = getelementptr i8, ptr %t1215, i32 %t1216
  store i32 50, ptr %t1217
  %t1218 = mul i32 1, 4
  %t1219 = getelementptr i8, ptr %t1215, i32 %t1218
  store i32 100, ptr %t1219
  %t1220 = mul i32 2, 4
  %t1221 = getelementptr i8, ptr %t1215, i32 %t1220
  store i32 150, ptr %t1221
  %t1222 = mul i32 3, 4
  %t1223 = getelementptr i8, ptr %t1215, i32 %t1222
  store i32 200, ptr %t1223
  %t1224 = mul i32 4, 4
  %t1225 = getelementptr i8, ptr %t1215, i32 %t1224
  store i32 250, ptr %t1225
  %t1226 = mul i32 5, 4
  %t1227 = getelementptr i8, ptr %t1215, i32 %t1226
  store i32 300, ptr %t1227
  %ck_len.slot1228 = alloca ptr
  %ck_len.owned1228 = alloca i1
  store ptr %t1212, ptr %ck_len.slot1228
  store i1 true, ptr %ck_len.owned1228
  %t1229 = call ptr @malloc(i64 32)
  %t1230 = icmp ne ptr %t1229, null
  br i1 %t1230, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t1231 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1231)
  unreachable
alloc.ok3:
  store i64 6, ptr %t1229
  %t1232 = getelementptr inbounds i8, ptr %t1229, i64 8
  %t1233 = mul i32 0, 4
  %t1234 = getelementptr i8, ptr %t1232, i32 %t1233
  store i32 13, ptr %t1234
  %t1235 = mul i32 1, 4
  %t1236 = getelementptr i8, ptr %t1232, i32 %t1235
  store i32 8, ptr %t1236
  %t1237 = mul i32 2, 4
  %t1238 = getelementptr i8, ptr %t1232, i32 %t1237
  store i32 8, ptr %t1238
  %t1239 = mul i32 3, 4
  %t1240 = getelementptr i8, ptr %t1232, i32 %t1239
  store i32 2, ptr %t1240
  %t1241 = mul i32 4, 4
  %t1242 = getelementptr i8, ptr %t1232, i32 %t1241
  store i32 0, ptr %t1242
  %t1243 = mul i32 5, 4
  %t1244 = getelementptr i8, ptr %t1232, i32 %t1243
  store i32 0, ptr %t1244
  %ck_min.slot1245 = alloca ptr
  %ck_min.owned1245 = alloca i1
  store ptr %t1229, ptr %ck_min.slot1245
  store i1 true, ptr %ck_min.owned1245
  %ck.slot1246 = alloca i32
  store i32 0, ptr %ck.slot1246
  %i.slot1247 = alloca i32
  store i32 0, ptr %i.slot1247
  br label %while.cond4
while.cond4:
  %t1248 = load i32, ptr %i.slot1247
  %t1249 = icmp slt i32 %t1248, 300
  br i1 %t1249, label %while.body4, label %while.end4
while.body4:
  %t1250 = load i32, ptr %i.slot1247
  %t1251 = icmp sgt i32 %t1250, 0
  br i1 %t1251, label %and.rhs6, label %and.short6
and.short6:
  br label %and.end6
and.rhs6:
  %t1252 = load i32, ptr %i.slot1247
  %t1254 = icmp ne i32 50, 0
  br i1 %t1254, label %integer.divisor.ok7, label %integer.divisor.fail7
integer.divisor.fail7:
  %t1255 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1255)
  unreachable
integer.divisor.ok7:
  %t1256 = icmp eq i32 %t1252, -2147483648
  %t1257 = icmp eq i32 50, -1
  %t1258 = and i1 %t1256, %t1257
  %t1259 = xor i1 %t1258, true
  br i1 %t1259, label %integer.overflow.ok8, label %integer.overflow.fail8
integer.overflow.fail8:
  %t1260 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1260)
  unreachable
integer.overflow.ok8:
  %t1253 = srem i32 %t1252, 50
  %t1261 = icmp eq i32 %t1253, 0
  br label %and.rhs.join6
and.rhs.join6:
  br label %and.end6
and.end6:
  %t1262 = phi i1 [ false, %and.short6 ], [ %t1261, %and.rhs.join6 ]
  br i1 %t1262, label %if.then5, label %if.else5
if.then5:
  %t1263 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t1264 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t1263)
  %t1265 = load ptr, ptr %ck_len.slot1228
  %t1266 = load i32, ptr %ck.slot1246
  %t1267 = load i64, ptr %t1265
  %t1268 = zext i32 %t1266 to i64
  %t1269 = icmp ult i64 %t1268, %t1267
  br i1 %t1269, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t1270 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.23, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1270)
  unreachable
bounds.ok10:
  %t1271 = getelementptr inbounds i8, ptr %t1265, i64 8
  %t1272 = mul i32 %t1266, 4
  %t1273 = getelementptr i8, ptr %t1271, i32 %t1272
  %t1274 = load i32, ptr %t1273
  %t1275 = icmp ne i32 %t1264, %t1274
  br i1 %t1275, label %if.then9, label %if.else9
if.then9:
  %t1276 = getelementptr inbounds { i32, [41 x i8] }, ptr @.str.24, i32 0, i32 1
  %t1277 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1277, ptr %t1276)
  %t1278 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1278)
  call i32 @putchar(i32 10)
  %t1279 = load i32, ptr %ck.slot1246
  %t1280 = add i32 110, %t1279
  %t1281 = load i1, ptr %ck_len.owned1228
  br i1 %t1281, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t1282 = load ptr, ptr %ck_len.slot1228
  %t1283 = load i64, ptr %t1282
  call void @free(ptr %t1282)
  br label %drop.local.end11
drop.local.end11:
  %t1284 = load i1, ptr %ops.owned606
  br i1 %t1284, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t1285 = load ptr, ptr %ops.slot606
  %t1286 = load i64, ptr %t1285
  call void @free(ptr %t1285)
  br label %drop.local.end12
drop.local.end12:
  %t1287 = load i1, ptr %ck_min.owned1245
  br i1 %t1287, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t1288 = load ptr, ptr %ck_min.slot1245
  %t1289 = load i64, ptr %t1288
  call void @free(ptr %t1288)
  br label %drop.local.end13
drop.local.end13:
  %t1290 = load i1, ptr %a0.owned1211
  br i1 %t1290, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t1291 = load ptr, ptr %a0.slot1211
  %t1292 = load i64, ptr %t1291
  call void @free(ptr %t1291)
  br label %drop.local.end14
drop.local.end14:
  %t1293 = load i1, ptr %s.owned1
  br i1 %t1293, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t1294 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t1294)
  br label %drop.local.end15
drop.local.end15:
  ret i32 %t1280
if.else9:
  br label %if.end9
if.end9:
  %t1295 = load ptr, ptr %ck_len.slot1228
  %t1296 = load i32, ptr %ck.slot1246
  %t1297 = load i64, ptr %t1295
  %t1298 = zext i32 %t1296 to i64
  %t1299 = icmp ult i64 %t1298, %t1297
  br i1 %t1299, label %bounds.ok17, label %bounds.fail17
bounds.fail17:
  %t1300 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.25, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1300)
  unreachable
bounds.ok17:
  %t1301 = getelementptr inbounds i8, ptr %t1295, i64 8
  %t1302 = mul i32 %t1296, 4
  %t1303 = getelementptr i8, ptr %t1301, i32 %t1302
  %t1304 = load i32, ptr %t1303
  %t1305 = icmp sgt i32 %t1304, 0
  br i1 %t1305, label %and.rhs18, label %and.short18
and.short18:
  br label %and.end18
and.rhs18:
  %t1306 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t1307 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t1306, i32 0)
  %t1308 = load ptr, ptr %ck_min.slot1245
  %t1309 = load i32, ptr %ck.slot1246
  %t1310 = load i64, ptr %t1308
  %t1311 = zext i32 %t1309 to i64
  %t1312 = icmp ult i64 %t1311, %t1310
  br i1 %t1312, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t1313 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.26, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1313)
  unreachable
bounds.ok19:
  %t1314 = getelementptr inbounds i8, ptr %t1308, i64 8
  %t1315 = mul i32 %t1309, 4
  %t1316 = getelementptr i8, ptr %t1314, i32 %t1315
  %t1317 = load i32, ptr %t1316
  %t1318 = icmp ne i32 %t1307, %t1317
  br label %and.rhs.join18
and.rhs.join18:
  br label %and.end18
and.end18:
  %t1319 = phi i1 [ false, %and.short18 ], [ %t1318, %and.rhs.join18 ]
  br i1 %t1319, label %if.then16, label %if.else16
if.then16:
  %t1320 = getelementptr inbounds { i32, [41 x i8] }, ptr @.str.27, i32 0, i32 1
  %t1321 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1321, ptr %t1320)
  %t1322 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1322)
  call i32 @putchar(i32 10)
  %t1323 = load i32, ptr %ck.slot1246
  %t1324 = add i32 120, %t1323
  %t1325 = load i1, ptr %ck_len.owned1228
  br i1 %t1325, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t1326 = load ptr, ptr %ck_len.slot1228
  %t1327 = load i64, ptr %t1326
  call void @free(ptr %t1326)
  br label %drop.local.end20
drop.local.end20:
  %t1328 = load i1, ptr %ops.owned606
  br i1 %t1328, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t1329 = load ptr, ptr %ops.slot606
  %t1330 = load i64, ptr %t1329
  call void @free(ptr %t1329)
  br label %drop.local.end21
drop.local.end21:
  %t1331 = load i1, ptr %ck_min.owned1245
  br i1 %t1331, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t1332 = load ptr, ptr %ck_min.slot1245
  %t1333 = load i64, ptr %t1332
  call void @free(ptr %t1332)
  br label %drop.local.end22
drop.local.end22:
  %t1334 = load i1, ptr %a0.owned1211
  br i1 %t1334, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t1335 = load ptr, ptr %a0.slot1211
  %t1336 = load i64, ptr %t1335
  call void @free(ptr %t1335)
  br label %drop.local.end23
drop.local.end23:
  %t1337 = load i1, ptr %s.owned1
  br i1 %t1337, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t1338 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t1338)
  br label %drop.local.end24
drop.local.end24:
  ret i32 %t1324
if.else16:
  br label %if.end16
if.end16:
  %t1339 = load i32, ptr %ck.slot1246
  %t1340 = add i32 %t1339, 1
  store i32 %t1340, ptr %ck.slot1246
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t1341 = load ptr, ptr %ops.slot606
  %t1342 = load i32, ptr %i.slot1247
  %t1343 = load i64, ptr %t1341
  %t1344 = zext i32 %t1342 to i64
  %t1345 = icmp ult i64 %t1344, %t1343
  br i1 %t1345, label %bounds.ok25, label %bounds.fail25
bounds.fail25:
  %t1346 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.28, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1346)
  unreachable
bounds.ok25:
  %t1347 = getelementptr inbounds i8, ptr %t1341, i64 8
  %t1348 = mul i32 %t1342, 4
  %t1349 = getelementptr i8, ptr %t1347, i32 %t1348
  %t1350 = load i32, ptr %t1349
  %op.slot1351 = alloca i32
  store i32 %t1350, ptr %op.slot1351
  %t1352 = load i32, ptr %op.slot1351
  %t1353 = icmp eq i32 %t1352, 0
  br i1 %t1353, label %if.then26, label %if.else26
if.then26:
  %t1354 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t1355 = load ptr, ptr %a0.slot1211
  %t1356 = load i32, ptr %i.slot1247
  %t1357 = load i64, ptr %t1355
  %t1358 = zext i32 %t1356 to i64
  %t1359 = icmp ult i64 %t1358, %t1357
  br i1 %t1359, label %bounds.ok27, label %bounds.fail27
bounds.fail27:
  %t1360 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.29, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1360)
  unreachable
bounds.ok27:
  %t1361 = getelementptr inbounds i8, ptr %t1355, i64 8
  %t1362 = mul i32 %t1356, 4
  %t1363 = getelementptr i8, ptr %t1361, i32 %t1362
  %t1364 = load i32, ptr %t1363
  call void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %t1354, i32 %t1364)
  br label %if.end26
if.else26:
  %t1365 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t1366 = call i32 @heappop$s.i32$tag.list(%sequence$s.i32$tag.list %t1365)
  %got.slot1367 = alloca i32
  store i32 %t1366, ptr %got.slot1367
  %t1368 = load i32, ptr %got.slot1367
  %t1369 = load ptr, ptr %a0.slot1211
  %t1370 = load i32, ptr %i.slot1247
  %t1371 = load i64, ptr %t1369
  %t1372 = zext i32 %t1370 to i64
  %t1373 = icmp ult i64 %t1372, %t1371
  br i1 %t1373, label %bounds.ok29, label %bounds.fail29
bounds.fail29:
  %t1374 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.30, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1374)
  unreachable
bounds.ok29:
  %t1375 = getelementptr inbounds i8, ptr %t1369, i64 8
  %t1376 = mul i32 %t1370, 4
  %t1377 = getelementptr i8, ptr %t1375, i32 %t1376
  %t1378 = load i32, ptr %t1377
  %t1379 = icmp ne i32 %t1368, %t1378
  br i1 %t1379, label %if.then28, label %if.else28
if.then28:
  %t1380 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.31, i32 0, i32 1
  %t1381 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1381, ptr %t1380)
  %t1382 = load i32, ptr %i.slot1247
  call void @noria_print_int(i32 %t1382)
  call i32 @putchar(i32 10)
  %t1383 = load i1, ptr %ck_len.owned1228
  br i1 %t1383, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t1384 = load ptr, ptr %ck_len.slot1228
  %t1385 = load i64, ptr %t1384
  call void @free(ptr %t1384)
  br label %drop.local.end30
drop.local.end30:
  %t1386 = load i1, ptr %ops.owned606
  br i1 %t1386, label %drop.local.body31, label %drop.local.end31
drop.local.body31:
  %t1387 = load ptr, ptr %ops.slot606
  %t1388 = load i64, ptr %t1387
  call void @free(ptr %t1387)
  br label %drop.local.end31
drop.local.end31:
  %t1389 = load i1, ptr %ck_min.owned1245
  br i1 %t1389, label %drop.local.body32, label %drop.local.end32
drop.local.body32:
  %t1390 = load ptr, ptr %ck_min.slot1245
  %t1391 = load i64, ptr %t1390
  call void @free(ptr %t1390)
  br label %drop.local.end32
drop.local.end32:
  %t1392 = load i1, ptr %a0.owned1211
  br i1 %t1392, label %drop.local.body33, label %drop.local.end33
drop.local.body33:
  %t1393 = load ptr, ptr %a0.slot1211
  %t1394 = load i64, ptr %t1393
  call void @free(ptr %t1393)
  br label %drop.local.end33
drop.local.end33:
  %t1395 = load i1, ptr %s.owned1
  br i1 %t1395, label %drop.local.body34, label %drop.local.end34
drop.local.body34:
  %t1396 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t1396)
  br label %drop.local.end34
drop.local.end34:
  ret i32 140
if.else28:
  br label %if.end28
if.end28:
  br label %if.end26
if.end26:
  %t1397 = load i32, ptr %i.slot1247
  %t1398 = add i32 %t1397, 1
  store i32 %t1398, ptr %i.slot1247
  br label %while.cond4
while.end4:
  %t1399 = load %sequence$s.i32$tag.list, ptr %s.slot1
  %t1400 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t1399)
  %t1401 = load ptr, ptr %ck_len.slot1228
  %t1402 = load i32, ptr %ck.slot1246
  %t1403 = load i64, ptr %t1401
  %t1404 = zext i32 %t1402 to i64
  %t1405 = icmp ult i64 %t1404, %t1403
  br i1 %t1405, label %bounds.ok36, label %bounds.fail36
bounds.fail36:
  %t1406 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1406)
  unreachable
bounds.ok36:
  %t1407 = getelementptr inbounds i8, ptr %t1401, i64 8
  %t1408 = mul i32 %t1402, 4
  %t1409 = getelementptr i8, ptr %t1407, i32 %t1408
  %t1410 = load i32, ptr %t1409
  %t1411 = icmp ne i32 %t1400, %t1410
  br i1 %t1411, label %if.then35, label %if.else35
if.then35:
  %t1412 = getelementptr inbounds { i32, [29 x i8] }, ptr @.str.33, i32 0, i32 1
  %t1413 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1413, ptr %t1412)
  call i32 @putchar(i32 10)
  %t1414 = load i1, ptr %ck_len.owned1228
  br i1 %t1414, label %drop.local.body37, label %drop.local.end37
drop.local.body37:
  %t1415 = load ptr, ptr %ck_len.slot1228
  %t1416 = load i64, ptr %t1415
  call void @free(ptr %t1415)
  br label %drop.local.end37
drop.local.end37:
  %t1417 = load i1, ptr %ops.owned606
  br i1 %t1417, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t1418 = load ptr, ptr %ops.slot606
  %t1419 = load i64, ptr %t1418
  call void @free(ptr %t1418)
  br label %drop.local.end38
drop.local.end38:
  %t1420 = load i1, ptr %ck_min.owned1245
  br i1 %t1420, label %drop.local.body39, label %drop.local.end39
drop.local.body39:
  %t1421 = load ptr, ptr %ck_min.slot1245
  %t1422 = load i64, ptr %t1421
  call void @free(ptr %t1421)
  br label %drop.local.end39
drop.local.end39:
  %t1423 = load i1, ptr %a0.owned1211
  br i1 %t1423, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t1424 = load ptr, ptr %a0.slot1211
  %t1425 = load i64, ptr %t1424
  call void @free(ptr %t1424)
  br label %drop.local.end40
drop.local.end40:
  %t1426 = load i1, ptr %s.owned1
  br i1 %t1426, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t1427 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t1427)
  br label %drop.local.end41
drop.local.end41:
  ret i32 160
if.else35:
  br label %if.end35
if.end35:
  %t1428 = load i1, ptr %ck_len.owned1228
  br i1 %t1428, label %drop.local.body42, label %drop.local.end42
drop.local.body42:
  %t1429 = load ptr, ptr %ck_len.slot1228
  %t1430 = load i64, ptr %t1429
  call void @free(ptr %t1429)
  br label %drop.local.end42
drop.local.end42:
  %t1431 = load i1, ptr %ops.owned606
  br i1 %t1431, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t1432 = load ptr, ptr %ops.slot606
  %t1433 = load i64, ptr %t1432
  call void @free(ptr %t1432)
  br label %drop.local.end43
drop.local.end43:
  %t1434 = load i1, ptr %ck_min.owned1245
  br i1 %t1434, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t1435 = load ptr, ptr %ck_min.slot1245
  %t1436 = load i64, ptr %t1435
  call void @free(ptr %t1435)
  br label %drop.local.end44
drop.local.end44:
  %t1437 = load i1, ptr %a0.owned1211
  br i1 %t1437, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t1438 = load ptr, ptr %a0.slot1211
  %t1439 = load i64, ptr %t1438
  call void @free(ptr %t1438)
  br label %drop.local.end45
drop.local.end45:
  %t1440 = load i1, ptr %s.owned1
  br i1 %t1440, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t1441 = load %sequence$s.i32$tag.list, ptr %s.slot1
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t1441)
  br label %drop.local.end46
drop.local.end46:
  ret i32 0
}

define i32 @main() {
entry:
  %t0 = call i32 @run_arr()
  %r.slot1 = alloca i32
  store i32 %t0, ptr %r.slot1
  %t2 = load i32, ptr %r.slot1
  %t3 = icmp ne i32 %t2, 0
  br i1 %t3, label %if.then0, label %if.else0
if.then0:
  %t4 = load i32, ptr %r.slot1
  ret i32 %t4
if.else0:
  br label %if.end0
if.end0:
  %t5 = call i32 @run_list()
  ret i32 %t5
}

define ptr @alloc_bytes(i32 %size.param) {
entry:
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load i32, ptr %size
  %t1 = sext i32 %t0 to i64
  %t2 = call ptr @malloc(i64 %t1)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.34, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  ret ptr %t2
}

define i32 @load_i32_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define ptr @load_ptr_at(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load ptr, ptr %t3
  ret ptr %t4
}

define i1 @ptr_eq(ptr %a.param, ptr %b.param) {
entry:
  %a = alloca ptr
  store ptr %a.param, ptr %a
  %b = alloca ptr
  store ptr %b.param, ptr %b
  %t0 = load ptr, ptr %a
  %t1 = load ptr, ptr %b
  %t2 = icmp eq ptr %t0, %t1
  ret i1 %t2
}

define ptr @realloc_bytes(ptr %p.param, i32 %size.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %size
  %t2 = sext i32 %t1 to i64
  %t3 = call ptr @realloc(ptr %t0, i64 %t2)
  %t4 = icmp ne ptr %t3, null
  br i1 %t4, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  ret ptr %t3
}

define i32 @release_bytes(ptr %p.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %t0 = load ptr, ptr %p
  call void @free(ptr %t0)
  ret i32 0
}

define i32 @store_i32_at(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

define i32 @store_ptr_at(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca ptr
  store ptr %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = mul i32 %t1, 8
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store ptr %t2, ptr %t4
  ret i32 0
}

define %sequence$s.i32$tag.arr @__noria_sequence_clone$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = call ptr @alloc_bytes(i32 16)
  %header.slot13 = alloca ptr
  store ptr %t12, ptr %header.slot13
  %t14 = load i32, ptr %cap.slot11
  %t15 = call i32 @size_of$s.i32()
  %t16 = mul i32 %t14, %t15
  %bytes.slot17 = alloca i32
  store i32 %t16, ptr %bytes.slot17
  %t18 = load i32, ptr %bytes.slot17
  %t19 = call ptr @alloc_bytes(i32 %t18)
  %data.slot20 = alloca ptr
  store ptr %t19, ptr %data.slot20
  %t21 = load ptr, ptr %header.slot13
  %t22 = load i32, ptr %len.slot5
  %t23 = call i32 @store_i32_at(ptr %t21, i32 0, i32 %t22)
  %init0.slot24 = alloca i32
  store i32 %t23, ptr %init0.slot24
  %t25 = load ptr, ptr %header.slot13
  %t26 = load i32, ptr %cap.slot11
  %t27 = call i32 @store_i32_at(ptr %t25, i32 1, i32 %t26)
  %init1.slot28 = alloca i32
  store i32 %t27, ptr %init1.slot28
  %t29 = load ptr, ptr %header.slot13
  %t30 = load ptr, ptr %data.slot20
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 1, ptr %t30)
  %init2.slot32 = alloca i32
  store i32 %t31, ptr %init2.slot32
  %t33 = load %sequence$s.i32$tag.arr, ptr %s
  %t34 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t33, ptr %t34
  %t35 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t34, i32 0, i32 0
  %t36 = load ptr, ptr %t35
  %t37 = call ptr @load_ptr_at(ptr %t36, i32 1)
  %old_data.slot38 = alloca ptr
  store ptr %t37, ptr %old_data.slot38
  %i.slot39 = alloca i32
  store i32 0, ptr %i.slot39
  br label %while.cond0
while.cond0:
  %t40 = load i32, ptr %i.slot39
  %t41 = load i32, ptr %len.slot5
  %t42 = icmp slt i32 %t40, %t41
  br i1 %t42, label %while.body0, label %while.end0
while.body0:
  %t43 = load ptr, ptr %old_data.slot38
  %t44 = load i32, ptr %i.slot39
  %t45 = call i32 @load_at$s.i32(ptr %t43, i32 %t44)
  %elem.slot46 = alloca i32
  store i32 %t45, ptr %elem.slot46
  %t47 = load ptr, ptr %data.slot20
  %t48 = load i32, ptr %i.slot39
  %t49 = load i32, ptr %elem.slot46
  %t50 = call i32 @store_at$s.i32(ptr %t47, i32 %t48, i32 %t49)
  %copy0.slot51 = alloca i32
  store i32 %t50, ptr %copy0.slot51
  %t52 = load i32, ptr %i.slot39
  %t53 = add i32 %t52, 1
  store i32 %t53, ptr %i.slot39
  br label %while.cond0
while.end0:
  %t54 = alloca %sequence$s.i32$tag.arr
  %t55 = load ptr, ptr %header.slot13
  %t56 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %sequence$s.i32$tag.arr, ptr %t54
  %t58 = load i1, ptr %s.owned
  br i1 %t58, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t59 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t59)
  br label %drop.local.end1
drop.local.end1:
  ret %sequence$s.i32$tag.arr %t57
}

define %sequence$s.i32$tag.list @__noria_sequence_clone$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call ptr @alloc_bytes(i32 20)
  %new_sentinel.slot6 = alloca ptr
  store ptr %t5, ptr %new_sentinel.slot6
  %t7 = load ptr, ptr %new_sentinel.slot6
  %t8 = load ptr, ptr %new_sentinel.slot6
  %t9 = call i32 @store_ptr_at(ptr %t7, i32 0, ptr %t8)
  %self0.slot10 = alloca i32
  store i32 %t9, ptr %self0.slot10
  %t11 = load ptr, ptr %new_sentinel.slot6
  %t12 = load ptr, ptr %new_sentinel.slot6
  %t13 = call i32 @store_ptr_at(ptr %t11, i32 1, ptr %t12)
  %self1.slot14 = alloca i32
  store i32 %t13, ptr %self1.slot14
  %t15 = load ptr, ptr %new_sentinel.slot6
  %t16 = call i32 @store_i32_at(ptr %t15, i32 4, i32 0)
  %init_len.slot17 = alloca i32
  store i32 %t16, ptr %init_len.slot17
  %t18 = call i32 @size_of$s.i32()
  %t20 = icmp ne i32 %t18, 0
  br i1 %t20, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t21 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.36, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.divisor.ok0:
  %t22 = icmp eq i32 16, -2147483648
  %t23 = icmp eq i32 %t18, -1
  %t24 = and i1 %t22, %t23
  %t25 = xor i1 %t24, true
  br i1 %t25, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t26 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  unreachable
integer.overflow.ok1:
  %t19 = sdiv i32 16, %t18
  %value_idx.slot27 = alloca i32
  store i32 %t19, ptr %value_idx.slot27
  %t28 = load ptr, ptr %sentinel.slot4
  %t29 = call ptr @load_ptr_at(ptr %t28, i32 1)
  %node.slot30 = alloca ptr
  store ptr %t29, ptr %node.slot30
  br label %while.cond2
while.cond2:
  %t31 = load ptr, ptr %node.slot30
  %t32 = load ptr, ptr %sentinel.slot4
  %t33 = call i1 @ptr_eq(ptr %t31, ptr %t32)
  %t34 = xor i1 %t33, true
  br i1 %t34, label %while.body2, label %while.end2
while.body2:
  %t35 = load ptr, ptr %node.slot30
  %t36 = load i32, ptr %value_idx.slot27
  %t37 = call i32 @load_at$s.i32(ptr %t35, i32 %t36)
  %elem.slot38 = alloca i32
  store i32 %t37, ptr %elem.slot38
  %t39 = call i32 @size_of$s.i32()
  %t40 = add i32 16, %t39
  %node_bytes.slot41 = alloca i32
  store i32 %t40, ptr %node_bytes.slot41
  %t42 = load i32, ptr %node_bytes.slot41
  %t43 = call ptr @alloc_bytes(i32 %t42)
  %new_node.slot44 = alloca ptr
  store ptr %t43, ptr %new_node.slot44
  %t45 = load ptr, ptr %new_node.slot44
  %t46 = load i32, ptr %value_idx.slot27
  %t47 = load i32, ptr %elem.slot38
  %t48 = call i32 @store_at$s.i32(ptr %t45, i32 %t46, i32 %t47)
  %store_val.slot49 = alloca i32
  store i32 %t48, ptr %store_val.slot49
  %t50 = load ptr, ptr %new_sentinel.slot6
  %t51 = call ptr @load_ptr_at(ptr %t50, i32 0)
  %last.slot52 = alloca ptr
  store ptr %t51, ptr %last.slot52
  %t53 = load ptr, ptr %new_node.slot44
  %t54 = load ptr, ptr %last.slot52
  %t55 = call i32 @store_ptr_at(ptr %t53, i32 0, ptr %t54)
  %link_prev.slot56 = alloca i32
  store i32 %t55, ptr %link_prev.slot56
  %t57 = load ptr, ptr %new_node.slot44
  %t58 = load ptr, ptr %new_sentinel.slot6
  %t59 = call i32 @store_ptr_at(ptr %t57, i32 1, ptr %t58)
  %link_next.slot60 = alloca i32
  store i32 %t59, ptr %link_next.slot60
  %t61 = load ptr, ptr %last.slot52
  %t62 = load ptr, ptr %new_node.slot44
  %t63 = call i32 @store_ptr_at(ptr %t61, i32 1, ptr %t62)
  %patch_last.slot64 = alloca i32
  store i32 %t63, ptr %patch_last.slot64
  %t65 = load ptr, ptr %new_sentinel.slot6
  %t66 = load ptr, ptr %new_node.slot44
  %t67 = call i32 @store_ptr_at(ptr %t65, i32 0, ptr %t66)
  %patch_sent.slot68 = alloca i32
  store i32 %t67, ptr %patch_sent.slot68
  %t69 = load ptr, ptr %new_sentinel.slot6
  %t70 = call i32 @load_i32_at(ptr %t69, i32 4)
  %cur_len.slot71 = alloca i32
  store i32 %t70, ptr %cur_len.slot71
  %t72 = load ptr, ptr %new_sentinel.slot6
  %t73 = load i32, ptr %cur_len.slot71
  %t74 = add i32 %t73, 1
  %t75 = call i32 @store_i32_at(ptr %t72, i32 4, i32 %t74)
  %new_len.slot76 = alloca i32
  store i32 %t75, ptr %new_len.slot76
  %t77 = load ptr, ptr %node.slot30
  %t78 = call ptr @load_ptr_at(ptr %t77, i32 1)
  store ptr %t78, ptr %node.slot30
  br label %while.cond2
while.end2:
  %t79 = alloca %sequence$s.i32$tag.list
  %t80 = load ptr, ptr %new_sentinel.slot6
  %t81 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t79, i32 0, i32 0
  store ptr %t80, ptr %t81
  %t82 = load %sequence$s.i32$tag.list, ptr %t79
  %t83 = load i1, ptr %s.owned
  br i1 %t83, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t84 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t84)
  br label %drop.local.end3
drop.local.end3:
  ret %sequence$s.i32$tag.list %t82
}

define void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 1)
  %data.slot11 = alloca ptr
  store ptr %t10, ptr %data.slot11
  %i.slot12 = alloca i32
  store i32 0, ptr %i.slot12
  br label %while.cond0
while.cond0:
  %t13 = load i32, ptr %i.slot12
  %t14 = load i32, ptr %len.slot5
  %t15 = icmp slt i32 %t13, %t14
  br i1 %t15, label %while.body0, label %while.end0
while.body0:
  %t16 = load ptr, ptr %data.slot11
  %t17 = load i32, ptr %i.slot12
  %t18 = call i32 @drop_at$s.i32(ptr %t16, i32 %t17)
  %drop0.slot19 = alloca i32
  store i32 %t18, ptr %drop0.slot19
  %t20 = load i32, ptr %i.slot12
  %t21 = add i32 %t20, 1
  store i32 %t21, ptr %i.slot12
  br label %while.cond0
while.end0:
  %t22 = load ptr, ptr %data.slot11
  %t23 = call i32 @release_bytes(ptr %t22)
  %free_data.slot24 = alloca i32
  store i32 %t23, ptr %free_data.slot24
  %t25 = load %sequence$s.i32$tag.arr, ptr %s
  %t26 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t25, ptr %t26
  %t27 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t26, i32 0, i32 0
  %t28 = load ptr, ptr %t27
  %t29 = call i32 @release_bytes(ptr %t28)
  %free_header.slot30 = alloca i32
  store i32 %t29, ptr %free_header.slot30
  %t31 = load i1, ptr %s.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t32)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.i32()
  %t7 = icmp ne i32 %t5, 0
  br i1 %t7, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t8 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.38, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  unreachable
integer.divisor.ok0:
  %t9 = icmp eq i32 16, -2147483648
  %t10 = icmp eq i32 %t5, -1
  %t11 = and i1 %t9, %t10
  %t12 = xor i1 %t11, true
  br i1 %t12, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t13 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  unreachable
integer.overflow.ok1:
  %t6 = sdiv i32 16, %t5
  %value_idx.slot14 = alloca i32
  store i32 %t6, ptr %value_idx.slot14
  %t15 = load ptr, ptr %sentinel.slot4
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 1)
  %node.slot17 = alloca ptr
  store ptr %t16, ptr %node.slot17
  br label %while.cond2
while.cond2:
  %t18 = load ptr, ptr %node.slot17
  %t19 = load ptr, ptr %sentinel.slot4
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br i1 %t21, label %while.body2, label %while.end2
while.body2:
  %t22 = load ptr, ptr %node.slot17
  %t23 = call ptr @load_ptr_at(ptr %t22, i32 1)
  %next.slot24 = alloca ptr
  store ptr %t23, ptr %next.slot24
  %t25 = load ptr, ptr %node.slot17
  %t26 = load i32, ptr %value_idx.slot14
  %t27 = call i32 @drop_at$s.i32(ptr %t25, i32 %t26)
  %drop0.slot28 = alloca i32
  store i32 %t27, ptr %drop0.slot28
  %t29 = load ptr, ptr %node.slot17
  %t30 = call i32 @release_bytes(ptr %t29)
  %free0.slot31 = alloca i32
  store i32 %t30, ptr %free0.slot31
  %t32 = load ptr, ptr %next.slot24
  store ptr %t32, ptr %node.slot17
  br label %while.cond2
while.end2:
  %t33 = load ptr, ptr %sentinel.slot4
  %t34 = call i32 @release_bytes(ptr %t33)
  %free_sent.slot35 = alloca i32
  store i32 %t34, ptr %free_sent.slot35
  %t36 = load i1, ptr %s.owned
  br i1 %t36, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t37 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t37)
  br label %drop.local.end3
drop.local.end3:
  ret void
}

define i32 @heappop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.40, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6, i32 0)
  %root.slot8 = alloca i32
  store i32 %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.i32$tag.arr, ptr %s
  %t12 = call i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t11)
  %_.slot13 = alloca i32
  store i32 %t12, ptr %_.slot13
  %t14 = load i32, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t16)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.i32$tag.arr, ptr %s
  %t18 = call i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t17)
  %last.slot19 = alloca i32
  store i32 %t18, ptr %last.slot19
  %t20 = load %sequence$s.i32$tag.arr, ptr %s
  %t21 = load i32, ptr %last.slot19
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t20, i32 0, i32 %t21)
  %t22 = load i32, ptr %len.slot2
  %t23 = sub i32 %t22, 1
  %size.slot24 = alloca i32
  store i32 %t23, ptr %size.slot24
  %i.slot25 = alloca i32
  store i32 0, ptr %i.slot25
  %done.slot26 = alloca i1
  store i1 false, ptr %done.slot26
  br label %while.cond3
while.cond3:
  %t27 = load i1, ptr %done.slot26
  %t28 = xor i1 %t27, true
  br i1 %t28, label %while.body3, label %while.end3
while.body3:
  %t29 = load i32, ptr %i.slot25
  %t30 = mul i32 2, %t29
  %t31 = add i32 %t30, 1
  %left.slot32 = alloca i32
  store i32 %t31, ptr %left.slot32
  %t33 = load i32, ptr %i.slot25
  %t34 = mul i32 2, %t33
  %t35 = add i32 %t34, 2
  %right.slot36 = alloca i32
  store i32 %t35, ptr %right.slot36
  %t37 = load i32, ptr %i.slot25
  %smallest.slot38 = alloca i32
  store i32 %t37, ptr %smallest.slot38
  %t39 = load i32, ptr %left.slot32
  %t40 = load i32, ptr %size.slot24
  %t41 = icmp slt i32 %t39, %t40
  br i1 %t41, label %if.then4, label %if.else4
if.then4:
  %t42 = load %sequence$s.i32$tag.arr, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t42, i32 %t43)
  %t45 = load %sequence$s.i32$tag.arr, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t45, i32 %t46)
  %t48 = icmp slt i32 %t44, %t47
  br i1 %t48, label %if.then5, label %if.else5
if.then5:
  %t49 = load i32, ptr %left.slot32
  store i32 %t49, ptr %smallest.slot38
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t50 = load i32, ptr %right.slot36
  %t51 = load i32, ptr %size.slot24
  %t52 = icmp slt i32 %t50, %t51
  br i1 %t52, label %if.then6, label %if.else6
if.then6:
  %t53 = load %sequence$s.i32$tag.arr, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t53, i32 %t54)
  %t56 = load %sequence$s.i32$tag.arr, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t56, i32 %t57)
  %t59 = icmp slt i32 %t55, %t58
  br i1 %t59, label %if.then7, label %if.else7
if.then7:
  %t60 = load i32, ptr %right.slot36
  store i32 %t60, ptr %smallest.slot38
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  %t61 = load i32, ptr %smallest.slot38
  %t62 = load i32, ptr %i.slot25
  %t63 = icmp eq i32 %t61, %t62
  br i1 %t63, label %if.then8, label %if.else8
if.then8:
  store i1 true, ptr %done.slot26
  br label %if.end8
if.else8:
  %t64 = load %sequence$s.i32$tag.arr, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t64, i32 %t65)
  %tmp.slot67 = alloca i32
  store i32 %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.i32$tag.arr, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t68, i32 %t69)
  %sval.slot71 = alloca i32
  store i32 %t70, ptr %sval.slot71
  %t72 = load %sequence$s.i32$tag.arr, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load i32, ptr %sval.slot71
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t72, i32 %t73, i32 %t74)
  %t75 = load %sequence$s.i32$tag.arr, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load i32, ptr %tmp.slot67
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t75, i32 %t76, i32 %t77)
  %t78 = load i32, ptr %smallest.slot38
  store i32 %t78, ptr %i.slot25
  br label %if.end8
if.end8:
  br label %while.cond3
while.end3:
  %t79 = load i32, ptr %root.slot8
  %t80 = load i1, ptr %s.owned
  br i1 %t80, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t81 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t81)
  br label %drop.local.end9
drop.local.end9:
  ret i32 %t79
}

define i32 @heappop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load i32, ptr %len.slot2
  %t4 = icmp sle i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = getelementptr inbounds { i32, [21 x i8] }, ptr @.str.41, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t6 = load %sequence$s.i32$tag.list, ptr %s
  %t7 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t6, i32 0)
  %root.slot8 = alloca i32
  store i32 %t7, ptr %root.slot8
  %t9 = load i32, ptr %len.slot2
  %t10 = icmp eq i32 %t9, 1
  br i1 %t10, label %if.then1, label %if.else1
if.then1:
  %t11 = load %sequence$s.i32$tag.list, ptr %s
  %t12 = call i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %t11)
  %_.slot13 = alloca i32
  store i32 %t12, ptr %_.slot13
  %t14 = load i32, ptr %root.slot8
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t16 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t16)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t14
if.else1:
  br label %if.end1
if.end1:
  %t17 = load %sequence$s.i32$tag.list, ptr %s
  %t18 = call i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %t17)
  %last.slot19 = alloca i32
  store i32 %t18, ptr %last.slot19
  %t20 = load %sequence$s.i32$tag.list, ptr %s
  %t21 = load i32, ptr %last.slot19
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t20, i32 0, i32 %t21)
  %t22 = load i32, ptr %len.slot2
  %t23 = sub i32 %t22, 1
  %size.slot24 = alloca i32
  store i32 %t23, ptr %size.slot24
  %i.slot25 = alloca i32
  store i32 0, ptr %i.slot25
  %done.slot26 = alloca i1
  store i1 false, ptr %done.slot26
  br label %while.cond3
while.cond3:
  %t27 = load i1, ptr %done.slot26
  %t28 = xor i1 %t27, true
  br i1 %t28, label %while.body3, label %while.end3
while.body3:
  %t29 = load i32, ptr %i.slot25
  %t30 = mul i32 2, %t29
  %t31 = add i32 %t30, 1
  %left.slot32 = alloca i32
  store i32 %t31, ptr %left.slot32
  %t33 = load i32, ptr %i.slot25
  %t34 = mul i32 2, %t33
  %t35 = add i32 %t34, 2
  %right.slot36 = alloca i32
  store i32 %t35, ptr %right.slot36
  %t37 = load i32, ptr %i.slot25
  %smallest.slot38 = alloca i32
  store i32 %t37, ptr %smallest.slot38
  %t39 = load i32, ptr %left.slot32
  %t40 = load i32, ptr %size.slot24
  %t41 = icmp slt i32 %t39, %t40
  br i1 %t41, label %if.then4, label %if.else4
if.then4:
  %t42 = load %sequence$s.i32$tag.list, ptr %s
  %t43 = load i32, ptr %left.slot32
  %t44 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t42, i32 %t43)
  %t45 = load %sequence$s.i32$tag.list, ptr %s
  %t46 = load i32, ptr %smallest.slot38
  %t47 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t45, i32 %t46)
  %t48 = icmp slt i32 %t44, %t47
  br i1 %t48, label %if.then5, label %if.else5
if.then5:
  %t49 = load i32, ptr %left.slot32
  store i32 %t49, ptr %smallest.slot38
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t50 = load i32, ptr %right.slot36
  %t51 = load i32, ptr %size.slot24
  %t52 = icmp slt i32 %t50, %t51
  br i1 %t52, label %if.then6, label %if.else6
if.then6:
  %t53 = load %sequence$s.i32$tag.list, ptr %s
  %t54 = load i32, ptr %right.slot36
  %t55 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t53, i32 %t54)
  %t56 = load %sequence$s.i32$tag.list, ptr %s
  %t57 = load i32, ptr %smallest.slot38
  %t58 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t56, i32 %t57)
  %t59 = icmp slt i32 %t55, %t58
  br i1 %t59, label %if.then7, label %if.else7
if.then7:
  %t60 = load i32, ptr %right.slot36
  store i32 %t60, ptr %smallest.slot38
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  %t61 = load i32, ptr %smallest.slot38
  %t62 = load i32, ptr %i.slot25
  %t63 = icmp eq i32 %t61, %t62
  br i1 %t63, label %if.then8, label %if.else8
if.then8:
  store i1 true, ptr %done.slot26
  br label %if.end8
if.else8:
  %t64 = load %sequence$s.i32$tag.list, ptr %s
  %t65 = load i32, ptr %i.slot25
  %t66 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t64, i32 %t65)
  %tmp.slot67 = alloca i32
  store i32 %t66, ptr %tmp.slot67
  %t68 = load %sequence$s.i32$tag.list, ptr %s
  %t69 = load i32, ptr %smallest.slot38
  %t70 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t68, i32 %t69)
  %sval.slot71 = alloca i32
  store i32 %t70, ptr %sval.slot71
  %t72 = load %sequence$s.i32$tag.list, ptr %s
  %t73 = load i32, ptr %i.slot25
  %t74 = load i32, ptr %sval.slot71
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t72, i32 %t73, i32 %t74)
  %t75 = load %sequence$s.i32$tag.list, ptr %s
  %t76 = load i32, ptr %smallest.slot38
  %t77 = load i32, ptr %tmp.slot67
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t75, i32 %t76, i32 %t77)
  %t78 = load i32, ptr %smallest.slot38
  store i32 %t78, ptr %i.slot25
  br label %if.end8
if.end8:
  br label %while.cond3
while.end3:
  %t79 = load i32, ptr %root.slot8
  %t80 = load i1, ptr %s.owned
  br i1 %t80, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t81 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t81)
  br label %drop.local.end9
drop.local.end9:
  ret i32 %t79
}

define void @heappush$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = load i32, ptr %value
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t0, i32 %t1)
  %t2 = load %sequence$s.i32$tag.arr, ptr %s
  %t3 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2)
  %t4 = sub i32 %t3, 1
  %i.slot5 = alloca i32
  store i32 %t4, ptr %i.slot5
  %done.slot6 = alloca i1
  store i1 false, ptr %done.slot6
  br label %while.cond0
while.cond0:
  %t7 = load i1, ptr %done.slot6
  %t8 = xor i1 %t7, true
  br i1 %t8, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t9 = load i32, ptr %i.slot5
  %t10 = icmp sgt i32 %t9, 0
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t11 = phi i1 [ false, %and.short1 ], [ %t10, %and.rhs.join1 ]
  br i1 %t11, label %while.body0, label %while.end0
while.body0:
  %t12 = load i32, ptr %i.slot5
  %t13 = sub i32 %t12, 1
  %t15 = icmp ne i32 2, 0
  br i1 %t15, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.42, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.43, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.i32$tag.arr, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t23, i32 %t24)
  %t26 = load %sequence$s.i32$tag.arr, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t26, i32 %t27)
  %t29 = icmp slt i32 %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.i32$tag.arr, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t30, i32 %t31)
  %tmp.slot33 = alloca i32
  store i32 %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.i32$tag.arr, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t34, i32 %t35)
  %pval.slot37 = alloca i32
  store i32 %t36, ptr %pval.slot37
  %t38 = load %sequence$s.i32$tag.arr, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load i32, ptr %pval.slot37
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t38, i32 %t39, i32 %t40)
  %t41 = load %sequence$s.i32$tag.arr, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load i32, ptr %tmp.slot33
  call void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %t41, i32 %t42, i32 %t43)
  %t44 = load i32, ptr %parent.slot22
  store i32 %t44, ptr %i.slot5
  br label %if.end4
if.else4:
  store i1 true, ptr %done.slot6
  br label %if.end4
if.end4:
  br label %while.cond0
while.end0:
  %t45 = load i1, ptr %s.owned
  br i1 %t45, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t46 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
}

define void @heappush$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = load i32, ptr %value
  call void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %t0, i32 %t1)
  %t2 = load %sequence$s.i32$tag.list, ptr %s
  %t3 = call i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %t2)
  %t4 = sub i32 %t3, 1
  %i.slot5 = alloca i32
  store i32 %t4, ptr %i.slot5
  %done.slot6 = alloca i1
  store i1 false, ptr %done.slot6
  br label %while.cond0
while.cond0:
  %t7 = load i1, ptr %done.slot6
  %t8 = xor i1 %t7, true
  br i1 %t8, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t9 = load i32, ptr %i.slot5
  %t10 = icmp sgt i32 %t9, 0
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t11 = phi i1 [ false, %and.short1 ], [ %t10, %and.rhs.join1 ]
  br i1 %t11, label %while.body0, label %while.end0
while.body0:
  %t12 = load i32, ptr %i.slot5
  %t13 = sub i32 %t12, 1
  %t15 = icmp ne i32 2, 0
  br i1 %t15, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t16 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.44, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok2:
  %t17 = icmp eq i32 %t13, -2147483648
  %t18 = icmp eq i32 2, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t21 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.45, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok3:
  %t14 = sdiv i32 %t13, 2
  %parent.slot22 = alloca i32
  store i32 %t14, ptr %parent.slot22
  %t23 = load %sequence$s.i32$tag.list, ptr %s
  %t24 = load i32, ptr %i.slot5
  %t25 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t23, i32 %t24)
  %t26 = load %sequence$s.i32$tag.list, ptr %s
  %t27 = load i32, ptr %parent.slot22
  %t28 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t26, i32 %t27)
  %t29 = icmp slt i32 %t25, %t28
  br i1 %t29, label %if.then4, label %if.else4
if.then4:
  %t30 = load %sequence$s.i32$tag.list, ptr %s
  %t31 = load i32, ptr %i.slot5
  %t32 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t30, i32 %t31)
  %tmp.slot33 = alloca i32
  store i32 %t32, ptr %tmp.slot33
  %t34 = load %sequence$s.i32$tag.list, ptr %s
  %t35 = load i32, ptr %parent.slot22
  %t36 = call i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %t34, i32 %t35)
  %pval.slot37 = alloca i32
  store i32 %t36, ptr %pval.slot37
  %t38 = load %sequence$s.i32$tag.list, ptr %s
  %t39 = load i32, ptr %i.slot5
  %t40 = load i32, ptr %pval.slot37
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t38, i32 %t39, i32 %t40)
  %t41 = load %sequence$s.i32$tag.list, ptr %s
  %t42 = load i32, ptr %parent.slot22
  %t43 = load i32, ptr %tmp.slot33
  call void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %t41, i32 %t42, i32 %t43)
  %t44 = load i32, ptr %parent.slot22
  store i32 %t44, ptr %i.slot5
  br label %if.end4
if.else4:
  store i1 true, ptr %done.slot6
  br label %if.end4
if.end4:
  br label %while.cond0
while.end0:
  %t45 = load i1, ptr %s.owned
  br i1 %t45, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t46 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t46)
  br label %drop.local.end5
drop.local.end5:
  ret void
}

define i32 @sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.46, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.arr, ptr %s
  %t14 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @load_at$s.i32(ptr %t19, i32 %t20)
  %t22 = load i1, ptr %s.owned
  br i1 %t22, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t23 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t23)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t21
}

define i32 @sequence_get$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.47, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.list, ptr %s
  %t14 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.i32()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.48, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.49, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call i32 @load_at$s.i32(ptr %t37, i32 %t38)
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t41 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t41)
  br label %drop.local.end5
drop.local.end5:
  ret i32 %t39
}

define i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define i32 @sequence_len$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %sequence$s.i32$tag.arr @sequence_new$s.i32$tag.arr(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %cap.slot0 = alloca i32
  store i32 4, ptr %cap.slot0
  %t1 = call ptr @alloc_bytes(i32 16)
  %header.slot2 = alloca ptr
  store ptr %t1, ptr %header.slot2
  %t3 = load i32, ptr %cap.slot0
  %t4 = call i32 @size_of$s.i32()
  %t5 = mul i32 %t3, %t4
  %bytes.slot6 = alloca i32
  store i32 %t5, ptr %bytes.slot6
  %t7 = load i32, ptr %bytes.slot6
  %t8 = call ptr @alloc_bytes(i32 %t7)
  %data.slot9 = alloca ptr
  store ptr %t8, ptr %data.slot9
  %t10 = load ptr, ptr %header.slot2
  %t11 = call i32 @store_i32_at(ptr %t10, i32 0, i32 0)
  %init0.slot12 = alloca i32
  store i32 %t11, ptr %init0.slot12
  %t13 = load ptr, ptr %header.slot2
  %t14 = load i32, ptr %cap.slot0
  %t15 = call i32 @store_i32_at(ptr %t13, i32 1, i32 %t14)
  %init1.slot16 = alloca i32
  store i32 %t15, ptr %init1.slot16
  %t17 = load ptr, ptr %header.slot2
  %t18 = load ptr, ptr %data.slot9
  %t19 = call i32 @store_ptr_at(ptr %t17, i32 1, ptr %t18)
  %init2.slot20 = alloca i32
  store i32 %t19, ptr %init2.slot20
  %t21 = alloca %sequence$s.i32$tag.arr
  %t22 = load ptr, ptr %header.slot2
  %t23 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t21, i32 0, i32 0
  store ptr %t22, ptr %t23
  %t24 = load %sequence$s.i32$tag.arr, ptr %t21
  ret %sequence$s.i32$tag.arr %t24
}

define %sequence$s.i32$tag.list @sequence_new$s.i32$tag.list(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call ptr @alloc_bytes(i32 20)
  %sentinel.slot1 = alloca ptr
  store ptr %t0, ptr %sentinel.slot1
  %t2 = load ptr, ptr %sentinel.slot1
  %t3 = load ptr, ptr %sentinel.slot1
  %t4 = call i32 @store_ptr_at(ptr %t2, i32 0, ptr %t3)
  %self0.slot5 = alloca i32
  store i32 %t4, ptr %self0.slot5
  %t6 = load ptr, ptr %sentinel.slot1
  %t7 = load ptr, ptr %sentinel.slot1
  %t8 = call i32 @store_ptr_at(ptr %t6, i32 1, ptr %t7)
  %self1.slot9 = alloca i32
  store i32 %t8, ptr %self1.slot9
  %t10 = load ptr, ptr %sentinel.slot1
  %t11 = call i32 @store_i32_at(ptr %t10, i32 4, i32 0)
  %init_len.slot12 = alloca i32
  store i32 %t11, ptr %init_len.slot12
  %t13 = alloca %sequence$s.i32$tag.list
  %t14 = load ptr, ptr %sentinel.slot1
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t13, i32 0, i32 0
  store ptr %t14, ptr %t15
  %t16 = load %sequence$s.i32$tag.list, ptr %t13
  ret %sequence$s.i32$tag.list %t16
}

define i32 @drop_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
}

define i32 @load_at$s.i32(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 4
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i32, ptr %t3
  ret i32 %t4
}

define i32 @sequence_pop$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %len.slot5
  %t7 = icmp sle i32 %t6, 0
  br i1 %t7, label %if.then0, label %if.else0
if.then0:
  %t8 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.50, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t8)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t9 = load %sequence$s.i32$tag.arr, ptr %s
  %t10 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t9, ptr %t10
  %t11 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t10, i32 0, i32 0
  %t12 = load ptr, ptr %t11
  %t13 = call ptr @load_ptr_at(ptr %t12, i32 1)
  %data.slot14 = alloca ptr
  store ptr %t13, ptr %data.slot14
  %t15 = load i32, ptr %len.slot5
  %t16 = sub i32 %t15, 1
  %last_index.slot17 = alloca i32
  store i32 %t16, ptr %last_index.slot17
  %t18 = load ptr, ptr %data.slot14
  %t19 = load i32, ptr %last_index.slot17
  %t20 = call i32 @load_at$s.i32(ptr %t18, i32 %t19)
  %value.slot21 = alloca i32
  store i32 %t20, ptr %value.slot21
  %t22 = load ptr, ptr %data.slot14
  %t23 = load i32, ptr %last_index.slot17
  %t24 = call i32 @drop_at$s.i32(ptr %t22, i32 %t23)
  %drop0.slot25 = alloca i32
  store i32 %t24, ptr %drop0.slot25
  %t26 = load %sequence$s.i32$tag.arr, ptr %s
  %t27 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t26, ptr %t27
  %t28 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t27, i32 0, i32 0
  %t29 = load ptr, ptr %t28
  %t30 = load i32, ptr %len.slot5
  %t31 = sub i32 %t30, 1
  %t32 = call i32 @store_i32_at(ptr %t29, i32 0, i32 %t31)
  %pop0.slot33 = alloca i32
  store i32 %t32, ptr %pop0.slot33
  %t34 = load i32, ptr %value.slot21
  %t35 = load i1, ptr %s.owned
  br i1 %t35, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t36 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t36)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t34
}

define i32 @sequence_pop$s.i32$tag.list(%sequence$s.i32$tag.list %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = load ptr, ptr %sentinel.slot4
  %t6 = call i32 @load_i32_at(ptr %t5, i32 4)
  %len.slot7 = alloca i32
  store i32 %t6, ptr %len.slot7
  %t8 = load i32, ptr %len.slot7
  %t9 = icmp sle i32 %t8, 0
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = getelementptr inbounds { i32, [30 x i8] }, ptr @.str.51, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t11 = load ptr, ptr %sentinel.slot4
  %t12 = call ptr @load_ptr_at(ptr %t11, i32 0)
  %last.slot13 = alloca ptr
  store ptr %t12, ptr %last.slot13
  %t14 = call i32 @size_of$s.i32()
  %t16 = icmp ne i32 %t14, 0
  br i1 %t16, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t17 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.52, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t17)
  unreachable
integer.divisor.ok1:
  %t18 = icmp eq i32 16, -2147483648
  %t19 = icmp eq i32 %t14, -1
  %t20 = and i1 %t18, %t19
  %t21 = xor i1 %t20, true
  br i1 %t21, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t22 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.53, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.overflow.ok2:
  %t15 = sdiv i32 16, %t14
  %value_idx.slot23 = alloca i32
  store i32 %t15, ptr %value_idx.slot23
  %t24 = load ptr, ptr %last.slot13
  %t25 = load i32, ptr %value_idx.slot23
  %t26 = call i32 @load_at$s.i32(ptr %t24, i32 %t25)
  %value.slot27 = alloca i32
  store i32 %t26, ptr %value.slot27
  %t28 = load ptr, ptr %last.slot13
  %t29 = load i32, ptr %value_idx.slot23
  %t30 = call i32 @drop_at$s.i32(ptr %t28, i32 %t29)
  %drop0.slot31 = alloca i32
  store i32 %t30, ptr %drop0.slot31
  %t32 = load ptr, ptr %last.slot13
  %t33 = call ptr @load_ptr_at(ptr %t32, i32 0)
  %prev.slot34 = alloca ptr
  store ptr %t33, ptr %prev.slot34
  %t35 = load ptr, ptr %sentinel.slot4
  %t36 = load ptr, ptr %prev.slot34
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 0, ptr %t36)
  %patch_sent.slot38 = alloca i32
  store i32 %t37, ptr %patch_sent.slot38
  %t39 = load ptr, ptr %prev.slot34
  %t40 = load ptr, ptr %sentinel.slot4
  %t41 = call i32 @store_ptr_at(ptr %t39, i32 1, ptr %t40)
  %patch_prev.slot42 = alloca i32
  store i32 %t41, ptr %patch_prev.slot42
  %t43 = load ptr, ptr %sentinel.slot4
  %t44 = load i32, ptr %len.slot7
  %t45 = sub i32 %t44, 1
  %t46 = call i32 @store_i32_at(ptr %t43, i32 4, i32 %t45)
  %dec.slot47 = alloca i32
  store i32 %t46, ptr %dec.slot47
  %t48 = load ptr, ptr %last.slot13
  %t49 = call i32 @release_bytes(ptr %t48)
  %free0.slot50 = alloca i32
  store i32 %t49, ptr %free0.slot50
  %t51 = load i32, ptr %value.slot27
  %t52 = load i1, ptr %s.owned
  br i1 %t52, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t53 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t53)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t51
}

define void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %sequence$s.i32$tag.arr, ptr %s
  %t7 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t6, ptr %t7
  %t8 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %cap.slot11 = alloca i32
  store i32 %t10, ptr %cap.slot11
  %t12 = load i32, ptr %len.slot5
  %t13 = load i32, ptr %cap.slot11
  %t14 = icmp sge i32 %t12, %t13
  br i1 %t14, label %if.then0, label %if.else0
if.then0:
  %t15 = load i32, ptr %cap.slot11
  %t16 = mul i32 %t15, 2
  %new_cap.slot17 = alloca i32
  store i32 %t16, ptr %new_cap.slot17
  %t18 = load %sequence$s.i32$tag.arr, ptr %s
  %t19 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t18, ptr %t19
  %t20 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %old_data.slot23 = alloca ptr
  store ptr %t22, ptr %old_data.slot23
  %t24 = load i32, ptr %new_cap.slot17
  %t25 = call i32 @size_of$s.i32()
  %t26 = mul i32 %t24, %t25
  %new_bytes.slot27 = alloca i32
  store i32 %t26, ptr %new_bytes.slot27
  %t28 = load ptr, ptr %old_data.slot23
  %t29 = load i32, ptr %new_bytes.slot27
  %t30 = call ptr @realloc_bytes(ptr %t28, i32 %t29)
  %new_data.slot31 = alloca ptr
  store ptr %t30, ptr %new_data.slot31
  %t32 = load %sequence$s.i32$tag.arr, ptr %s
  %t33 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t32, ptr %t33
  %t34 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t33, i32 0, i32 0
  %t35 = load ptr, ptr %t34
  %t36 = load ptr, ptr %new_data.slot31
  %t37 = call i32 @store_ptr_at(ptr %t35, i32 1, ptr %t36)
  %grow0.slot38 = alloca i32
  store i32 %t37, ptr %grow0.slot38
  %t39 = load %sequence$s.i32$tag.arr, ptr %s
  %t40 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t39, ptr %t40
  %t41 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = load i32, ptr %new_cap.slot17
  %t44 = call i32 @store_i32_at(ptr %t42, i32 1, i32 %t43)
  %grow1.slot45 = alloca i32
  store i32 %t44, ptr %grow1.slot45
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t46 = load %sequence$s.i32$tag.arr, ptr %s
  %t47 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t46, ptr %t47
  %t48 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t47, i32 0, i32 0
  %t49 = load ptr, ptr %t48
  %t50 = call ptr @load_ptr_at(ptr %t49, i32 1)
  %data.slot51 = alloca ptr
  store ptr %t50, ptr %data.slot51
  %t52 = load ptr, ptr %data.slot51
  %t53 = load i32, ptr %len.slot5
  %t54 = load i32, ptr %value
  %t55 = call i32 @store_at$s.i32(ptr %t52, i32 %t53, i32 %t54)
  %push0.slot56 = alloca i32
  store i32 %t55, ptr %push0.slot56
  %t57 = load %sequence$s.i32$tag.arr, ptr %s
  %t58 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t57, ptr %t58
  %t59 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t58, i32 0, i32 0
  %t60 = load ptr, ptr %t59
  %t61 = load i32, ptr %len.slot5
  %t62 = add i32 %t61, 1
  %t63 = call i32 @store_i32_at(ptr %t60, i32 0, i32 %t62)
  %push1.slot64 = alloca i32
  store i32 %t63, ptr %push1.slot64
  %t65 = load i1, ptr %s.owned
  br i1 %t65, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t66 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t66)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @sequence_push$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %sentinel.slot4 = alloca ptr
  store ptr %t3, ptr %sentinel.slot4
  %t5 = call i32 @size_of$s.i32()
  %t6 = add i32 16, %t5
  %node_bytes.slot7 = alloca i32
  store i32 %t6, ptr %node_bytes.slot7
  %t8 = load i32, ptr %node_bytes.slot7
  %t9 = call ptr @alloc_bytes(i32 %t8)
  %node.slot10 = alloca ptr
  store ptr %t9, ptr %node.slot10
  %t11 = call i32 @size_of$s.i32()
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t14 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.54, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok0:
  %t15 = icmp eq i32 16, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t19 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.55, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok1:
  %t12 = sdiv i32 16, %t11
  %value_idx.slot20 = alloca i32
  store i32 %t12, ptr %value_idx.slot20
  %t21 = load ptr, ptr %node.slot10
  %t22 = load i32, ptr %value_idx.slot20
  %t23 = load i32, ptr %value
  %t24 = call i32 @store_at$s.i32(ptr %t21, i32 %t22, i32 %t23)
  %store_val.slot25 = alloca i32
  store i32 %t24, ptr %store_val.slot25
  %t26 = load ptr, ptr %sentinel.slot4
  %t27 = call ptr @load_ptr_at(ptr %t26, i32 0)
  %last.slot28 = alloca ptr
  store ptr %t27, ptr %last.slot28
  %t29 = load ptr, ptr %node.slot10
  %t30 = load ptr, ptr %last.slot28
  %t31 = call i32 @store_ptr_at(ptr %t29, i32 0, ptr %t30)
  %link_prev.slot32 = alloca i32
  store i32 %t31, ptr %link_prev.slot32
  %t33 = load ptr, ptr %node.slot10
  %t34 = load ptr, ptr %sentinel.slot4
  %t35 = call i32 @store_ptr_at(ptr %t33, i32 1, ptr %t34)
  %link_next.slot36 = alloca i32
  store i32 %t35, ptr %link_next.slot36
  %t37 = load ptr, ptr %last.slot28
  %t38 = load ptr, ptr %node.slot10
  %t39 = call i32 @store_ptr_at(ptr %t37, i32 1, ptr %t38)
  %patch_last.slot40 = alloca i32
  store i32 %t39, ptr %patch_last.slot40
  %t41 = load ptr, ptr %sentinel.slot4
  %t42 = load ptr, ptr %node.slot10
  %t43 = call i32 @store_ptr_at(ptr %t41, i32 0, ptr %t42)
  %patch_sent.slot44 = alloca i32
  store i32 %t43, ptr %patch_sent.slot44
  %t45 = load ptr, ptr %sentinel.slot4
  %t46 = call i32 @load_i32_at(ptr %t45, i32 4)
  %len.slot47 = alloca i32
  store i32 %t46, ptr %len.slot47
  %t48 = load ptr, ptr %sentinel.slot4
  %t49 = load i32, ptr %len.slot47
  %t50 = add i32 %t49, 1
  %t51 = call i32 @store_i32_at(ptr %t48, i32 4, i32 %t50)
  %new_len.slot52 = alloca i32
  store i32 %t51, ptr %new_len.slot52
  %t53 = load i1, ptr %s.owned
  br i1 %t53, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t54 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t54)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define void @sequence_set$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.arr, ptr %s
  %t1 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.56, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.arr, ptr %s
  %t14 = alloca %sequence$s.i32$tag.arr
  store %sequence$s.i32$tag.arr %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.arr, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %data.slot18 = alloca ptr
  store ptr %t17, ptr %data.slot18
  %t19 = load ptr, ptr %data.slot18
  %t20 = load i32, ptr %index
  %t21 = call i32 @drop_at$s.i32(ptr %t19, i32 %t20)
  %drop0.slot22 = alloca i32
  store i32 %t21, ptr %drop0.slot22
  %t23 = load ptr, ptr %data.slot18
  %t24 = load i32, ptr %index
  %t25 = load i32, ptr %value
  %t26 = call i32 @store_at$s.i32(ptr %t23, i32 %t24, i32 %t25)
  %set0.slot27 = alloca i32
  store i32 %t26, ptr %set0.slot27
  %t28 = load i1, ptr %s.owned
  br i1 %t28, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t29 = load %sequence$s.i32$tag.arr, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t29)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define void @sequence_set$s.i32$tag.list(%sequence$s.i32$tag.list %s.param, i32 %index.param, i32 %value.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %s.param, ptr %s
  store i1 false, ptr %s.owned
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %sequence$s.i32$tag.list, ptr %s
  %t1 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t0, ptr %t1
  %t2 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 4)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load i32, ptr %index
  %t7 = icmp slt i32 %t6, 0
  br i1 %t7, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t8 = load i32, ptr %index
  %t9 = load i32, ptr %len.slot5
  %t10 = icmp sge i32 %t8, %t9
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t11 = phi i1 [ true, %or.short1 ], [ %t10, %or.rhs.join1 ]
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.57, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %sequence$s.i32$tag.list, ptr %s
  %t14 = alloca %sequence$s.i32$tag.list
  store %sequence$s.i32$tag.list %t13, ptr %t14
  %t15 = getelementptr inbounds %sequence$s.i32$tag.list, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 1)
  %node.slot18 = alloca ptr
  store ptr %t17, ptr %node.slot18
  %t19 = call i32 @size_of$s.i32()
  %t21 = icmp ne i32 %t19, 0
  br i1 %t21, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t22 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.58, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  unreachable
integer.divisor.ok2:
  %t23 = icmp eq i32 16, -2147483648
  %t24 = icmp eq i32 %t19, -1
  %t25 = and i1 %t23, %t24
  %t26 = xor i1 %t25, true
  br i1 %t26, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t27 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.59, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t27)
  unreachable
integer.overflow.ok3:
  %t20 = sdiv i32 16, %t19
  %value_idx.slot28 = alloca i32
  store i32 %t20, ptr %value_idx.slot28
  %i.slot29 = alloca i32
  store i32 0, ptr %i.slot29
  br label %while.cond4
while.cond4:
  %t30 = load i32, ptr %i.slot29
  %t31 = load i32, ptr %index
  %t32 = icmp slt i32 %t30, %t31
  br i1 %t32, label %while.body4, label %while.end4
while.body4:
  %t33 = load ptr, ptr %node.slot18
  %t34 = call ptr @load_ptr_at(ptr %t33, i32 1)
  store ptr %t34, ptr %node.slot18
  %t35 = load i32, ptr %i.slot29
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %i.slot29
  br label %while.cond4
while.end4:
  %t37 = load ptr, ptr %node.slot18
  %t38 = load i32, ptr %value_idx.slot28
  %t39 = call i32 @drop_at$s.i32(ptr %t37, i32 %t38)
  %drop0.slot40 = alloca i32
  store i32 %t39, ptr %drop0.slot40
  %t41 = load ptr, ptr %node.slot18
  %t42 = load i32, ptr %value_idx.slot28
  %t43 = load i32, ptr %value
  %t44 = call i32 @store_at$s.i32(ptr %t41, i32 %t42, i32 %t43)
  %set0.slot45 = alloca i32
  store i32 %t44, ptr %set0.slot45
  %t46 = load i1, ptr %s.owned
  br i1 %t46, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t47 = load %sequence$s.i32$tag.list, ptr %s
  call void @__noria_sequence_drop$s.i32$tag.list(%sequence$s.i32$tag.list %t47)
  br label %drop.local.end5
drop.local.end5:
  ret void
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @store_at$s.i32(ptr %p.param, i32 %index.param, i32 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i32, ptr %value
  %t3 = mul i32 %t1, 4
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store i32 %t2, ptr %t4
  ret i32 0
}

