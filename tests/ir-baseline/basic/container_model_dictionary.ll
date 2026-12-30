target triple = "arm64-apple-macosx26.0.0"
target datalayout = "e-m:o-i64:64-i128:128-n32:64-S128"
declare i32 @printf(ptr, ...)
declare i32 @putchar(i32)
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

%dictionary$s.i32$s.i32$tag.bst = type { ptr }
%dictionary$s.i32$s.i32$tag.flat_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [46 x i8] } { i32 -1, [46 x i8] c"dictionary bst checkpoint len mismatch at op \00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [44 x i8] } { i32 -1, [44 x i8] c"dictionary bst remove value mismatch at op \00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"dictionary bst lookup mismatch at op \00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [45 x i8] } { i32 -1, [45 x i8] c"dictionary bst clone polluted primary at op \00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [40 x i8] } { i32 -1, [40 x i8] c"dictionary bst clone missing key at op \00" }
@.str.23 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary bst final len mismatch\00" }
@.str.25 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.32 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"dictionary flat_map checkpoint len mismatch at op \00" }
@.str.33 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.35 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [49 x i8] } { i32 -1, [49 x i8] c"dictionary flat_map remove value mismatch at op \00" }
@.str.39 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [43 x i8] } { i32 -1, [43 x i8] c"dictionary flat_map lookup mismatch at op \00" }
@.str.42 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.44 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.45 = private unnamed_addr constant { i32, [50 x i8] } { i32 -1, [50 x i8] c"dictionary flat_map clone polluted primary at op \00" }
@.str.46 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.47 = private unnamed_addr constant { i32, [45 x i8] } { i32 -1, [45 x i8] c"dictionary flat_map clone missing key at op \00" }
@.str.48 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.49 = private unnamed_addr constant { i32, [39 x i8] } { i32 -1, [39 x i8] c"dictionary flat_map final len mismatch\00" }
@.str.50 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.51 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.52 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.53 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.54 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.55 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.56 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.57 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.58 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.59 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.60 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.61 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.62 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.63 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.64 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.65 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.66 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.67 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.68 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.69 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.70 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.71 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.72 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
define i32 @run_bst() {
entry:
  %t0 = call %dictionary$s.i32$s.i32$tag.bst @dictionary_new$s.i32$s.i32$tag.bst(i32 0, i32 0)
  %d.slot1 = alloca %dictionary$s.i32$s.i32$tag.bst
  %d.owned1 = alloca i1
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %d.slot1
  store i1 true, ptr %d.owned1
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
  store i32 2, ptr %t21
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
  store i32 2, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 2, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 2, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 2, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 2, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 2, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 2, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 2, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 2, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 2, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 2, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 2, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 2, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 2, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 2, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 2, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 2, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 2, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 2, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 2, ptr %t141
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
  store i32 4, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 4, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 4, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 4, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 1, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 2, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 2, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 4, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 1, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 0, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 1, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 0, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 4, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 1, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 2, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 0, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 4, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 3, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 2, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 2, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 3, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 0, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 1, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 4, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 3, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 0, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 1, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 2, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 2, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 3, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 1, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 1, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 0, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 3, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 0, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 1, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 1, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 3, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 1, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 1, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 2, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 2, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 0, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 0, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 3, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 0, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 4, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 1, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 1, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 0, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 4, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 1, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 1, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 2, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 2, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 1, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 0, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 2, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 1, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 0, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 2, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 3, ptr %t305
  %t306 = mul i32 150, 4
  %t307 = getelementptr i8, ptr %t5, i32 %t306
  store i32 1, ptr %t307
  %t308 = mul i32 151, 4
  %t309 = getelementptr i8, ptr %t5, i32 %t308
  store i32 1, ptr %t309
  %t310 = mul i32 152, 4
  %t311 = getelementptr i8, ptr %t5, i32 %t310
  store i32 2, ptr %t311
  %t312 = mul i32 153, 4
  %t313 = getelementptr i8, ptr %t5, i32 %t312
  store i32 1, ptr %t313
  %t314 = mul i32 154, 4
  %t315 = getelementptr i8, ptr %t5, i32 %t314
  store i32 3, ptr %t315
  %t316 = mul i32 155, 4
  %t317 = getelementptr i8, ptr %t5, i32 %t316
  store i32 2, ptr %t317
  %t318 = mul i32 156, 4
  %t319 = getelementptr i8, ptr %t5, i32 %t318
  store i32 0, ptr %t319
  %t320 = mul i32 157, 4
  %t321 = getelementptr i8, ptr %t5, i32 %t320
  store i32 2, ptr %t321
  %t322 = mul i32 158, 4
  %t323 = getelementptr i8, ptr %t5, i32 %t322
  store i32 4, ptr %t323
  %t324 = mul i32 159, 4
  %t325 = getelementptr i8, ptr %t5, i32 %t324
  store i32 3, ptr %t325
  %t326 = mul i32 160, 4
  %t327 = getelementptr i8, ptr %t5, i32 %t326
  store i32 4, ptr %t327
  %t328 = mul i32 161, 4
  %t329 = getelementptr i8, ptr %t5, i32 %t328
  store i32 0, ptr %t329
  %t330 = mul i32 162, 4
  %t331 = getelementptr i8, ptr %t5, i32 %t330
  store i32 1, ptr %t331
  %t332 = mul i32 163, 4
  %t333 = getelementptr i8, ptr %t5, i32 %t332
  store i32 0, ptr %t333
  %t334 = mul i32 164, 4
  %t335 = getelementptr i8, ptr %t5, i32 %t334
  store i32 3, ptr %t335
  %t336 = mul i32 165, 4
  %t337 = getelementptr i8, ptr %t5, i32 %t336
  store i32 4, ptr %t337
  %t338 = mul i32 166, 4
  %t339 = getelementptr i8, ptr %t5, i32 %t338
  store i32 3, ptr %t339
  %t340 = mul i32 167, 4
  %t341 = getelementptr i8, ptr %t5, i32 %t340
  store i32 2, ptr %t341
  %t342 = mul i32 168, 4
  %t343 = getelementptr i8, ptr %t5, i32 %t342
  store i32 2, ptr %t343
  %t344 = mul i32 169, 4
  %t345 = getelementptr i8, ptr %t5, i32 %t344
  store i32 4, ptr %t345
  %t346 = mul i32 170, 4
  %t347 = getelementptr i8, ptr %t5, i32 %t346
  store i32 3, ptr %t347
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
  store i32 4, ptr %t355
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
  store i32 2, ptr %t363
  %t364 = mul i32 179, 4
  %t365 = getelementptr i8, ptr %t5, i32 %t364
  store i32 4, ptr %t365
  %t366 = mul i32 180, 4
  %t367 = getelementptr i8, ptr %t5, i32 %t366
  store i32 3, ptr %t367
  %t368 = mul i32 181, 4
  %t369 = getelementptr i8, ptr %t5, i32 %t368
  store i32 4, ptr %t369
  %t370 = mul i32 182, 4
  %t371 = getelementptr i8, ptr %t5, i32 %t370
  store i32 1, ptr %t371
  %t372 = mul i32 183, 4
  %t373 = getelementptr i8, ptr %t5, i32 %t372
  store i32 2, ptr %t373
  %t374 = mul i32 184, 4
  %t375 = getelementptr i8, ptr %t5, i32 %t374
  store i32 2, ptr %t375
  %t376 = mul i32 185, 4
  %t377 = getelementptr i8, ptr %t5, i32 %t376
  store i32 3, ptr %t377
  %t378 = mul i32 186, 4
  %t379 = getelementptr i8, ptr %t5, i32 %t378
  store i32 4, ptr %t379
  %t380 = mul i32 187, 4
  %t381 = getelementptr i8, ptr %t5, i32 %t380
  store i32 4, ptr %t381
  %t382 = mul i32 188, 4
  %t383 = getelementptr i8, ptr %t5, i32 %t382
  store i32 2, ptr %t383
  %t384 = mul i32 189, 4
  %t385 = getelementptr i8, ptr %t5, i32 %t384
  store i32 4, ptr %t385
  %t386 = mul i32 190, 4
  %t387 = getelementptr i8, ptr %t5, i32 %t386
  store i32 0, ptr %t387
  %t388 = mul i32 191, 4
  %t389 = getelementptr i8, ptr %t5, i32 %t388
  store i32 1, ptr %t389
  %t390 = mul i32 192, 4
  %t391 = getelementptr i8, ptr %t5, i32 %t390
  store i32 2, ptr %t391
  %t392 = mul i32 193, 4
  %t393 = getelementptr i8, ptr %t5, i32 %t392
  store i32 3, ptr %t393
  %t394 = mul i32 194, 4
  %t395 = getelementptr i8, ptr %t5, i32 %t394
  store i32 4, ptr %t395
  %t396 = mul i32 195, 4
  %t397 = getelementptr i8, ptr %t5, i32 %t396
  store i32 0, ptr %t397
  %t398 = mul i32 196, 4
  %t399 = getelementptr i8, ptr %t5, i32 %t398
  store i32 1, ptr %t399
  %t400 = mul i32 197, 4
  %t401 = getelementptr i8, ptr %t5, i32 %t400
  store i32 2, ptr %t401
  %t402 = mul i32 198, 4
  %t403 = getelementptr i8, ptr %t5, i32 %t402
  store i32 0, ptr %t403
  %t404 = mul i32 199, 4
  %t405 = getelementptr i8, ptr %t5, i32 %t404
  store i32 4, ptr %t405
  %t406 = mul i32 200, 4
  %t407 = getelementptr i8, ptr %t5, i32 %t406
  store i32 2, ptr %t407
  %t408 = mul i32 201, 4
  %t409 = getelementptr i8, ptr %t5, i32 %t408
  store i32 1, ptr %t409
  %t410 = mul i32 202, 4
  %t411 = getelementptr i8, ptr %t5, i32 %t410
  store i32 3, ptr %t411
  %t412 = mul i32 203, 4
  %t413 = getelementptr i8, ptr %t5, i32 %t412
  store i32 0, ptr %t413
  %t414 = mul i32 204, 4
  %t415 = getelementptr i8, ptr %t5, i32 %t414
  store i32 4, ptr %t415
  %t416 = mul i32 205, 4
  %t417 = getelementptr i8, ptr %t5, i32 %t416
  store i32 3, ptr %t417
  %t418 = mul i32 206, 4
  %t419 = getelementptr i8, ptr %t5, i32 %t418
  store i32 1, ptr %t419
  %t420 = mul i32 207, 4
  %t421 = getelementptr i8, ptr %t5, i32 %t420
  store i32 1, ptr %t421
  %t422 = mul i32 208, 4
  %t423 = getelementptr i8, ptr %t5, i32 %t422
  store i32 1, ptr %t423
  %t424 = mul i32 209, 4
  %t425 = getelementptr i8, ptr %t5, i32 %t424
  store i32 3, ptr %t425
  %t426 = mul i32 210, 4
  %t427 = getelementptr i8, ptr %t5, i32 %t426
  store i32 4, ptr %t427
  %t428 = mul i32 211, 4
  %t429 = getelementptr i8, ptr %t5, i32 %t428
  store i32 2, ptr %t429
  %t430 = mul i32 212, 4
  %t431 = getelementptr i8, ptr %t5, i32 %t430
  store i32 2, ptr %t431
  %t432 = mul i32 213, 4
  %t433 = getelementptr i8, ptr %t5, i32 %t432
  store i32 1, ptr %t433
  %t434 = mul i32 214, 4
  %t435 = getelementptr i8, ptr %t5, i32 %t434
  store i32 0, ptr %t435
  %t436 = mul i32 215, 4
  %t437 = getelementptr i8, ptr %t5, i32 %t436
  store i32 3, ptr %t437
  %t438 = mul i32 216, 4
  %t439 = getelementptr i8, ptr %t5, i32 %t438
  store i32 0, ptr %t439
  %t440 = mul i32 217, 4
  %t441 = getelementptr i8, ptr %t5, i32 %t440
  store i32 0, ptr %t441
  %t442 = mul i32 218, 4
  %t443 = getelementptr i8, ptr %t5, i32 %t442
  store i32 4, ptr %t443
  %t444 = mul i32 219, 4
  %t445 = getelementptr i8, ptr %t5, i32 %t444
  store i32 2, ptr %t445
  %t446 = mul i32 220, 4
  %t447 = getelementptr i8, ptr %t5, i32 %t446
  store i32 1, ptr %t447
  %t448 = mul i32 221, 4
  %t449 = getelementptr i8, ptr %t5, i32 %t448
  store i32 3, ptr %t449
  %t450 = mul i32 222, 4
  %t451 = getelementptr i8, ptr %t5, i32 %t450
  store i32 1, ptr %t451
  %t452 = mul i32 223, 4
  %t453 = getelementptr i8, ptr %t5, i32 %t452
  store i32 3, ptr %t453
  %t454 = mul i32 224, 4
  %t455 = getelementptr i8, ptr %t5, i32 %t454
  store i32 1, ptr %t455
  %t456 = mul i32 225, 4
  %t457 = getelementptr i8, ptr %t5, i32 %t456
  store i32 0, ptr %t457
  %t458 = mul i32 226, 4
  %t459 = getelementptr i8, ptr %t5, i32 %t458
  store i32 0, ptr %t459
  %t460 = mul i32 227, 4
  %t461 = getelementptr i8, ptr %t5, i32 %t460
  store i32 4, ptr %t461
  %t462 = mul i32 228, 4
  %t463 = getelementptr i8, ptr %t5, i32 %t462
  store i32 0, ptr %t463
  %t464 = mul i32 229, 4
  %t465 = getelementptr i8, ptr %t5, i32 %t464
  store i32 3, ptr %t465
  %t466 = mul i32 230, 4
  %t467 = getelementptr i8, ptr %t5, i32 %t466
  store i32 0, ptr %t467
  %t468 = mul i32 231, 4
  %t469 = getelementptr i8, ptr %t5, i32 %t468
  store i32 3, ptr %t469
  %t470 = mul i32 232, 4
  %t471 = getelementptr i8, ptr %t5, i32 %t470
  store i32 2, ptr %t471
  %t472 = mul i32 233, 4
  %t473 = getelementptr i8, ptr %t5, i32 %t472
  store i32 4, ptr %t473
  %t474 = mul i32 234, 4
  %t475 = getelementptr i8, ptr %t5, i32 %t474
  store i32 0, ptr %t475
  %t476 = mul i32 235, 4
  %t477 = getelementptr i8, ptr %t5, i32 %t476
  store i32 2, ptr %t477
  %t478 = mul i32 236, 4
  %t479 = getelementptr i8, ptr %t5, i32 %t478
  store i32 0, ptr %t479
  %t480 = mul i32 237, 4
  %t481 = getelementptr i8, ptr %t5, i32 %t480
  store i32 2, ptr %t481
  %t482 = mul i32 238, 4
  %t483 = getelementptr i8, ptr %t5, i32 %t482
  store i32 2, ptr %t483
  %t484 = mul i32 239, 4
  %t485 = getelementptr i8, ptr %t5, i32 %t484
  store i32 4, ptr %t485
  %t486 = mul i32 240, 4
  %t487 = getelementptr i8, ptr %t5, i32 %t486
  store i32 2, ptr %t487
  %t488 = mul i32 241, 4
  %t489 = getelementptr i8, ptr %t5, i32 %t488
  store i32 2, ptr %t489
  %t490 = mul i32 242, 4
  %t491 = getelementptr i8, ptr %t5, i32 %t490
  store i32 2, ptr %t491
  %t492 = mul i32 243, 4
  %t493 = getelementptr i8, ptr %t5, i32 %t492
  store i32 3, ptr %t493
  %t494 = mul i32 244, 4
  %t495 = getelementptr i8, ptr %t5, i32 %t494
  store i32 1, ptr %t495
  %t496 = mul i32 245, 4
  %t497 = getelementptr i8, ptr %t5, i32 %t496
  store i32 3, ptr %t497
  %t498 = mul i32 246, 4
  %t499 = getelementptr i8, ptr %t5, i32 %t498
  store i32 4, ptr %t499
  %t500 = mul i32 247, 4
  %t501 = getelementptr i8, ptr %t5, i32 %t500
  store i32 4, ptr %t501
  %t502 = mul i32 248, 4
  %t503 = getelementptr i8, ptr %t5, i32 %t502
  store i32 4, ptr %t503
  %t504 = mul i32 249, 4
  %t505 = getelementptr i8, ptr %t5, i32 %t504
  store i32 2, ptr %t505
  %t506 = mul i32 250, 4
  %t507 = getelementptr i8, ptr %t5, i32 %t506
  store i32 3, ptr %t507
  %t508 = mul i32 251, 4
  %t509 = getelementptr i8, ptr %t5, i32 %t508
  store i32 3, ptr %t509
  %t510 = mul i32 252, 4
  %t511 = getelementptr i8, ptr %t5, i32 %t510
  store i32 0, ptr %t511
  %t512 = mul i32 253, 4
  %t513 = getelementptr i8, ptr %t5, i32 %t512
  store i32 2, ptr %t513
  %t514 = mul i32 254, 4
  %t515 = getelementptr i8, ptr %t5, i32 %t514
  store i32 0, ptr %t515
  %t516 = mul i32 255, 4
  %t517 = getelementptr i8, ptr %t5, i32 %t516
  store i32 4, ptr %t517
  %t518 = mul i32 256, 4
  %t519 = getelementptr i8, ptr %t5, i32 %t518
  store i32 1, ptr %t519
  %t520 = mul i32 257, 4
  %t521 = getelementptr i8, ptr %t5, i32 %t520
  store i32 0, ptr %t521
  %t522 = mul i32 258, 4
  %t523 = getelementptr i8, ptr %t5, i32 %t522
  store i32 4, ptr %t523
  %t524 = mul i32 259, 4
  %t525 = getelementptr i8, ptr %t5, i32 %t524
  store i32 4, ptr %t525
  %t526 = mul i32 260, 4
  %t527 = getelementptr i8, ptr %t5, i32 %t526
  store i32 0, ptr %t527
  %t528 = mul i32 261, 4
  %t529 = getelementptr i8, ptr %t5, i32 %t528
  store i32 2, ptr %t529
  %t530 = mul i32 262, 4
  %t531 = getelementptr i8, ptr %t5, i32 %t530
  store i32 2, ptr %t531
  %t532 = mul i32 263, 4
  %t533 = getelementptr i8, ptr %t5, i32 %t532
  store i32 2, ptr %t533
  %t534 = mul i32 264, 4
  %t535 = getelementptr i8, ptr %t5, i32 %t534
  store i32 2, ptr %t535
  %t536 = mul i32 265, 4
  %t537 = getelementptr i8, ptr %t5, i32 %t536
  store i32 0, ptr %t537
  %t538 = mul i32 266, 4
  %t539 = getelementptr i8, ptr %t5, i32 %t538
  store i32 0, ptr %t539
  %t540 = mul i32 267, 4
  %t541 = getelementptr i8, ptr %t5, i32 %t540
  store i32 4, ptr %t541
  %t542 = mul i32 268, 4
  %t543 = getelementptr i8, ptr %t5, i32 %t542
  store i32 3, ptr %t543
  %t544 = mul i32 269, 4
  %t545 = getelementptr i8, ptr %t5, i32 %t544
  store i32 2, ptr %t545
  %t546 = mul i32 270, 4
  %t547 = getelementptr i8, ptr %t5, i32 %t546
  store i32 4, ptr %t547
  %t548 = mul i32 271, 4
  %t549 = getelementptr i8, ptr %t5, i32 %t548
  store i32 4, ptr %t549
  %t550 = mul i32 272, 4
  %t551 = getelementptr i8, ptr %t5, i32 %t550
  store i32 0, ptr %t551
  %t552 = mul i32 273, 4
  %t553 = getelementptr i8, ptr %t5, i32 %t552
  store i32 1, ptr %t553
  %t554 = mul i32 274, 4
  %t555 = getelementptr i8, ptr %t5, i32 %t554
  store i32 4, ptr %t555
  %t556 = mul i32 275, 4
  %t557 = getelementptr i8, ptr %t5, i32 %t556
  store i32 3, ptr %t557
  %t558 = mul i32 276, 4
  %t559 = getelementptr i8, ptr %t5, i32 %t558
  store i32 2, ptr %t559
  %t560 = mul i32 277, 4
  %t561 = getelementptr i8, ptr %t5, i32 %t560
  store i32 4, ptr %t561
  %t562 = mul i32 278, 4
  %t563 = getelementptr i8, ptr %t5, i32 %t562
  store i32 2, ptr %t563
  %t564 = mul i32 279, 4
  %t565 = getelementptr i8, ptr %t5, i32 %t564
  store i32 4, ptr %t565
  %t566 = mul i32 280, 4
  %t567 = getelementptr i8, ptr %t5, i32 %t566
  store i32 0, ptr %t567
  %t568 = mul i32 281, 4
  %t569 = getelementptr i8, ptr %t5, i32 %t568
  store i32 1, ptr %t569
  %t570 = mul i32 282, 4
  %t571 = getelementptr i8, ptr %t5, i32 %t570
  store i32 3, ptr %t571
  %t572 = mul i32 283, 4
  %t573 = getelementptr i8, ptr %t5, i32 %t572
  store i32 3, ptr %t573
  %t574 = mul i32 284, 4
  %t575 = getelementptr i8, ptr %t5, i32 %t574
  store i32 3, ptr %t575
  %t576 = mul i32 285, 4
  %t577 = getelementptr i8, ptr %t5, i32 %t576
  store i32 3, ptr %t577
  %t578 = mul i32 286, 4
  %t579 = getelementptr i8, ptr %t5, i32 %t578
  store i32 2, ptr %t579
  %t580 = mul i32 287, 4
  %t581 = getelementptr i8, ptr %t5, i32 %t580
  store i32 2, ptr %t581
  %t582 = mul i32 288, 4
  %t583 = getelementptr i8, ptr %t5, i32 %t582
  store i32 4, ptr %t583
  %t584 = mul i32 289, 4
  %t585 = getelementptr i8, ptr %t5, i32 %t584
  store i32 3, ptr %t585
  %t586 = mul i32 290, 4
  %t587 = getelementptr i8, ptr %t5, i32 %t586
  store i32 0, ptr %t587
  %t588 = mul i32 291, 4
  %t589 = getelementptr i8, ptr %t5, i32 %t588
  store i32 1, ptr %t589
  %t590 = mul i32 292, 4
  %t591 = getelementptr i8, ptr %t5, i32 %t590
  store i32 3, ptr %t591
  %t592 = mul i32 293, 4
  %t593 = getelementptr i8, ptr %t5, i32 %t592
  store i32 1, ptr %t593
  %t594 = mul i32 294, 4
  %t595 = getelementptr i8, ptr %t5, i32 %t594
  store i32 0, ptr %t595
  %t596 = mul i32 295, 4
  %t597 = getelementptr i8, ptr %t5, i32 %t596
  store i32 4, ptr %t597
  %t598 = mul i32 296, 4
  %t599 = getelementptr i8, ptr %t5, i32 %t598
  store i32 0, ptr %t599
  %t600 = mul i32 297, 4
  %t601 = getelementptr i8, ptr %t5, i32 %t600
  store i32 1, ptr %t601
  %t602 = mul i32 298, 4
  %t603 = getelementptr i8, ptr %t5, i32 %t602
  store i32 3, ptr %t603
  %t604 = mul i32 299, 4
  %t605 = getelementptr i8, ptr %t5, i32 %t604
  store i32 2, ptr %t605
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
  store i32 4, ptr %t612
  %t613 = mul i32 1, 4
  %t614 = getelementptr i8, ptr %t610, i32 %t613
  store i32 2, ptr %t614
  %t615 = mul i32 2, 4
  %t616 = getelementptr i8, ptr %t610, i32 %t615
  store i32 6, ptr %t616
  %t617 = mul i32 3, 4
  %t618 = getelementptr i8, ptr %t610, i32 %t617
  store i32 1, ptr %t618
  %t619 = mul i32 4, 4
  %t620 = getelementptr i8, ptr %t610, i32 %t619
  store i32 3, ptr %t620
  %t621 = mul i32 5, 4
  %t622 = getelementptr i8, ptr %t610, i32 %t621
  store i32 5, ptr %t622
  %t623 = mul i32 6, 4
  %t624 = getelementptr i8, ptr %t610, i32 %t623
  store i32 7, ptr %t624
  %t625 = mul i32 7, 4
  %t626 = getelementptr i8, ptr %t610, i32 %t625
  store i32 4, ptr %t626
  %t627 = mul i32 8, 4
  %t628 = getelementptr i8, ptr %t610, i32 %t627
  store i32 100, ptr %t628
  %t629 = mul i32 9, 4
  %t630 = getelementptr i8, ptr %t610, i32 %t629
  store i32 101, ptr %t630
  %t631 = mul i32 10, 4
  %t632 = getelementptr i8, ptr %t610, i32 %t631
  store i32 102, ptr %t632
  %t633 = mul i32 11, 4
  %t634 = getelementptr i8, ptr %t610, i32 %t633
  store i32 103, ptr %t634
  %t635 = mul i32 12, 4
  %t636 = getelementptr i8, ptr %t610, i32 %t635
  store i32 104, ptr %t636
  %t637 = mul i32 13, 4
  %t638 = getelementptr i8, ptr %t610, i32 %t637
  store i32 105, ptr %t638
  %t639 = mul i32 14, 4
  %t640 = getelementptr i8, ptr %t610, i32 %t639
  store i32 106, ptr %t640
  %t641 = mul i32 15, 4
  %t642 = getelementptr i8, ptr %t610, i32 %t641
  store i32 107, ptr %t642
  %t643 = mul i32 16, 4
  %t644 = getelementptr i8, ptr %t610, i32 %t643
  store i32 108, ptr %t644
  %t645 = mul i32 17, 4
  %t646 = getelementptr i8, ptr %t610, i32 %t645
  store i32 109, ptr %t646
  %t647 = mul i32 18, 4
  %t648 = getelementptr i8, ptr %t610, i32 %t647
  store i32 110, ptr %t648
  %t649 = mul i32 19, 4
  %t650 = getelementptr i8, ptr %t610, i32 %t649
  store i32 111, ptr %t650
  %t651 = mul i32 20, 4
  %t652 = getelementptr i8, ptr %t610, i32 %t651
  store i32 112, ptr %t652
  %t653 = mul i32 21, 4
  %t654 = getelementptr i8, ptr %t610, i32 %t653
  store i32 113, ptr %t654
  %t655 = mul i32 22, 4
  %t656 = getelementptr i8, ptr %t610, i32 %t655
  store i32 114, ptr %t656
  %t657 = mul i32 23, 4
  %t658 = getelementptr i8, ptr %t610, i32 %t657
  store i32 115, ptr %t658
  %t659 = mul i32 24, 4
  %t660 = getelementptr i8, ptr %t610, i32 %t659
  store i32 116, ptr %t660
  %t661 = mul i32 25, 4
  %t662 = getelementptr i8, ptr %t610, i32 %t661
  store i32 117, ptr %t662
  %t663 = mul i32 26, 4
  %t664 = getelementptr i8, ptr %t610, i32 %t663
  store i32 118, ptr %t664
  %t665 = mul i32 27, 4
  %t666 = getelementptr i8, ptr %t610, i32 %t665
  store i32 119, ptr %t666
  %t667 = mul i32 28, 4
  %t668 = getelementptr i8, ptr %t610, i32 %t667
  store i32 120, ptr %t668
  %t669 = mul i32 29, 4
  %t670 = getelementptr i8, ptr %t610, i32 %t669
  store i32 121, ptr %t670
  %t671 = mul i32 30, 4
  %t672 = getelementptr i8, ptr %t610, i32 %t671
  store i32 122, ptr %t672
  %t673 = mul i32 31, 4
  %t674 = getelementptr i8, ptr %t610, i32 %t673
  store i32 123, ptr %t674
  %t675 = mul i32 32, 4
  %t676 = getelementptr i8, ptr %t610, i32 %t675
  store i32 124, ptr %t676
  %t677 = mul i32 33, 4
  %t678 = getelementptr i8, ptr %t610, i32 %t677
  store i32 125, ptr %t678
  %t679 = mul i32 34, 4
  %t680 = getelementptr i8, ptr %t610, i32 %t679
  store i32 126, ptr %t680
  %t681 = mul i32 35, 4
  %t682 = getelementptr i8, ptr %t610, i32 %t681
  store i32 127, ptr %t682
  %t683 = mul i32 36, 4
  %t684 = getelementptr i8, ptr %t610, i32 %t683
  store i32 128, ptr %t684
  %t685 = mul i32 37, 4
  %t686 = getelementptr i8, ptr %t610, i32 %t685
  store i32 129, ptr %t686
  %t687 = mul i32 38, 4
  %t688 = getelementptr i8, ptr %t610, i32 %t687
  store i32 130, ptr %t688
  %t689 = mul i32 39, 4
  %t690 = getelementptr i8, ptr %t610, i32 %t689
  store i32 131, ptr %t690
  %t691 = mul i32 40, 4
  %t692 = getelementptr i8, ptr %t610, i32 %t691
  store i32 132, ptr %t692
  %t693 = mul i32 41, 4
  %t694 = getelementptr i8, ptr %t610, i32 %t693
  store i32 133, ptr %t694
  %t695 = mul i32 42, 4
  %t696 = getelementptr i8, ptr %t610, i32 %t695
  store i32 134, ptr %t696
  %t697 = mul i32 43, 4
  %t698 = getelementptr i8, ptr %t610, i32 %t697
  store i32 135, ptr %t698
  %t699 = mul i32 44, 4
  %t700 = getelementptr i8, ptr %t610, i32 %t699
  store i32 136, ptr %t700
  %t701 = mul i32 45, 4
  %t702 = getelementptr i8, ptr %t610, i32 %t701
  store i32 137, ptr %t702
  %t703 = mul i32 46, 4
  %t704 = getelementptr i8, ptr %t610, i32 %t703
  store i32 138, ptr %t704
  %t705 = mul i32 47, 4
  %t706 = getelementptr i8, ptr %t610, i32 %t705
  store i32 139, ptr %t706
  %t707 = mul i32 48, 4
  %t708 = getelementptr i8, ptr %t610, i32 %t707
  store i32 100, ptr %t708
  %t709 = mul i32 49, 4
  %t710 = getelementptr i8, ptr %t610, i32 %t709
  store i32 101, ptr %t710
  %t711 = mul i32 50, 4
  %t712 = getelementptr i8, ptr %t610, i32 %t711
  store i32 102, ptr %t712
  %t713 = mul i32 51, 4
  %t714 = getelementptr i8, ptr %t610, i32 %t713
  store i32 103, ptr %t714
  %t715 = mul i32 52, 4
  %t716 = getelementptr i8, ptr %t610, i32 %t715
  store i32 104, ptr %t716
  %t717 = mul i32 53, 4
  %t718 = getelementptr i8, ptr %t610, i32 %t717
  store i32 105, ptr %t718
  %t719 = mul i32 54, 4
  %t720 = getelementptr i8, ptr %t610, i32 %t719
  store i32 106, ptr %t720
  %t721 = mul i32 55, 4
  %t722 = getelementptr i8, ptr %t610, i32 %t721
  store i32 107, ptr %t722
  %t723 = mul i32 56, 4
  %t724 = getelementptr i8, ptr %t610, i32 %t723
  store i32 108, ptr %t724
  %t725 = mul i32 57, 4
  %t726 = getelementptr i8, ptr %t610, i32 %t725
  store i32 109, ptr %t726
  %t727 = mul i32 58, 4
  %t728 = getelementptr i8, ptr %t610, i32 %t727
  store i32 110, ptr %t728
  %t729 = mul i32 59, 4
  %t730 = getelementptr i8, ptr %t610, i32 %t729
  store i32 111, ptr %t730
  %t731 = mul i32 60, 4
  %t732 = getelementptr i8, ptr %t610, i32 %t731
  store i32 112, ptr %t732
  %t733 = mul i32 61, 4
  %t734 = getelementptr i8, ptr %t610, i32 %t733
  store i32 113, ptr %t734
  %t735 = mul i32 62, 4
  %t736 = getelementptr i8, ptr %t610, i32 %t735
  store i32 114, ptr %t736
  %t737 = mul i32 63, 4
  %t738 = getelementptr i8, ptr %t610, i32 %t737
  store i32 115, ptr %t738
  %t739 = mul i32 64, 4
  %t740 = getelementptr i8, ptr %t610, i32 %t739
  store i32 116, ptr %t740
  %t741 = mul i32 65, 4
  %t742 = getelementptr i8, ptr %t610, i32 %t741
  store i32 117, ptr %t742
  %t743 = mul i32 66, 4
  %t744 = getelementptr i8, ptr %t610, i32 %t743
  store i32 118, ptr %t744
  %t745 = mul i32 67, 4
  %t746 = getelementptr i8, ptr %t610, i32 %t745
  store i32 119, ptr %t746
  %t747 = mul i32 68, 4
  %t748 = getelementptr i8, ptr %t610, i32 %t747
  store i32 100, ptr %t748
  %t749 = mul i32 69, 4
  %t750 = getelementptr i8, ptr %t610, i32 %t749
  store i32 101, ptr %t750
  %t751 = mul i32 70, 4
  %t752 = getelementptr i8, ptr %t610, i32 %t751
  store i32 102, ptr %t752
  %t753 = mul i32 71, 4
  %t754 = getelementptr i8, ptr %t610, i32 %t753
  store i32 103, ptr %t754
  %t755 = mul i32 72, 4
  %t756 = getelementptr i8, ptr %t610, i32 %t755
  store i32 104, ptr %t756
  %t757 = mul i32 73, 4
  %t758 = getelementptr i8, ptr %t610, i32 %t757
  store i32 105, ptr %t758
  %t759 = mul i32 74, 4
  %t760 = getelementptr i8, ptr %t610, i32 %t759
  store i32 106, ptr %t760
  %t761 = mul i32 75, 4
  %t762 = getelementptr i8, ptr %t610, i32 %t761
  store i32 107, ptr %t762
  %t763 = mul i32 76, 4
  %t764 = getelementptr i8, ptr %t610, i32 %t763
  store i32 108, ptr %t764
  %t765 = mul i32 77, 4
  %t766 = getelementptr i8, ptr %t610, i32 %t765
  store i32 109, ptr %t766
  %t767 = mul i32 78, 4
  %t768 = getelementptr i8, ptr %t610, i32 %t767
  store i32 110, ptr %t768
  %t769 = mul i32 79, 4
  %t770 = getelementptr i8, ptr %t610, i32 %t769
  store i32 111, ptr %t770
  %t771 = mul i32 80, 4
  %t772 = getelementptr i8, ptr %t610, i32 %t771
  store i32 112, ptr %t772
  %t773 = mul i32 81, 4
  %t774 = getelementptr i8, ptr %t610, i32 %t773
  store i32 113, ptr %t774
  %t775 = mul i32 82, 4
  %t776 = getelementptr i8, ptr %t610, i32 %t775
  store i32 114, ptr %t776
  %t777 = mul i32 83, 4
  %t778 = getelementptr i8, ptr %t610, i32 %t777
  store i32 115, ptr %t778
  %t779 = mul i32 84, 4
  %t780 = getelementptr i8, ptr %t610, i32 %t779
  store i32 116, ptr %t780
  %t781 = mul i32 85, 4
  %t782 = getelementptr i8, ptr %t610, i32 %t781
  store i32 117, ptr %t782
  %t783 = mul i32 86, 4
  %t784 = getelementptr i8, ptr %t610, i32 %t783
  store i32 118, ptr %t784
  %t785 = mul i32 87, 4
  %t786 = getelementptr i8, ptr %t610, i32 %t785
  store i32 119, ptr %t786
  %t787 = mul i32 88, 4
  %t788 = getelementptr i8, ptr %t610, i32 %t787
  store i32 172978, ptr %t788
  %t789 = mul i32 89, 4
  %t790 = getelementptr i8, ptr %t610, i32 %t789
  store i32 108071, ptr %t790
  %t791 = mul i32 90, 4
  %t792 = getelementptr i8, ptr %t610, i32 %t791
  store i32 173124, ptr %t792
  %t793 = mul i32 91, 4
  %t794 = getelementptr i8, ptr %t610, i32 %t793
  store i32 173304, ptr %t794
  %t795 = mul i32 92, 4
  %t796 = getelementptr i8, ptr %t610, i32 %t795
  store i32 100, ptr %t796
  %t797 = mul i32 93, 4
  %t798 = getelementptr i8, ptr %t610, i32 %t797
  store i32 133, ptr %t798
  %t799 = mul i32 94, 4
  %t800 = getelementptr i8, ptr %t610, i32 %t799
  store i32 107, ptr %t800
  %t801 = mul i32 95, 4
  %t802 = getelementptr i8, ptr %t610, i32 %t801
  store i32 125383, ptr %t802
  %t803 = mul i32 96, 4
  %t804 = getelementptr i8, ptr %t610, i32 %t803
  store i32 1, ptr %t804
  %t805 = mul i32 97, 4
  %t806 = getelementptr i8, ptr %t610, i32 %t805
  store i32 62, ptr %t806
  %t807 = mul i32 98, 4
  %t808 = getelementptr i8, ptr %t610, i32 %t807
  store i32 100, ptr %t808
  %t809 = mul i32 99, 4
  %t810 = getelementptr i8, ptr %t610, i32 %t809
  store i32 146, ptr %t810
  %t811 = mul i32 100, 4
  %t812 = getelementptr i8, ptr %t610, i32 %t811
  store i32 145582, ptr %t812
  %t813 = mul i32 101, 4
  %t814 = getelementptr i8, ptr %t610, i32 %t813
  store i32 112, ptr %t814
  %t815 = mul i32 102, 4
  %t816 = getelementptr i8, ptr %t610, i32 %t815
  store i32 129, ptr %t816
  %t817 = mul i32 103, 4
  %t818 = getelementptr i8, ptr %t610, i32 %t817
  store i32 152, ptr %t818
  %t819 = mul i32 104, 4
  %t820 = getelementptr i8, ptr %t610, i32 %t819
  store i32 181787, ptr %t820
  %t821 = mul i32 105, 4
  %t822 = getelementptr i8, ptr %t610, i32 %t821
  store i32 152, ptr %t822
  %t823 = mul i32 106, 4
  %t824 = getelementptr i8, ptr %t610, i32 %t823
  store i32 114, ptr %t824
  %t825 = mul i32 107, 4
  %t826 = getelementptr i8, ptr %t610, i32 %t825
  store i32 138, ptr %t826
  %t827 = mul i32 108, 4
  %t828 = getelementptr i8, ptr %t610, i32 %t827
  store i32 111, ptr %t828
  %t829 = mul i32 109, 4
  %t830 = getelementptr i8, ptr %t610, i32 %t829
  store i32 80, ptr %t830
  %t831 = mul i32 110, 4
  %t832 = getelementptr i8, ptr %t610, i32 %t831
  store i32 126, ptr %t832
  %t833 = mul i32 111, 4
  %t834 = getelementptr i8, ptr %t610, i32 %t833
  store i32 182576, ptr %t834
  %t835 = mul i32 112, 4
  %t836 = getelementptr i8, ptr %t610, i32 %t835
  store i32 128, ptr %t836
  %t837 = mul i32 113, 4
  %t838 = getelementptr i8, ptr %t610, i32 %t837
  store i32 76, ptr %t838
  %t839 = mul i32 114, 4
  %t840 = getelementptr i8, ptr %t610, i32 %t839
  store i32 106, ptr %t840
  %t841 = mul i32 115, 4
  %t842 = getelementptr i8, ptr %t610, i32 %t841
  store i32 128, ptr %t842
  %t843 = mul i32 116, 4
  %t844 = getelementptr i8, ptr %t610, i32 %t843
  store i32 121, ptr %t844
  %t845 = mul i32 117, 4
  %t846 = getelementptr i8, ptr %t610, i32 %t845
  store i32 1, ptr %t846
  %t847 = mul i32 118, 4
  %t848 = getelementptr i8, ptr %t610, i32 %t847
  store i32 2, ptr %t848
  %t849 = mul i32 119, 4
  %t850 = getelementptr i8, ptr %t610, i32 %t849
  store i32 124, ptr %t850
  %t851 = mul i32 120, 4
  %t852 = getelementptr i8, ptr %t610, i32 %t851
  store i32 178, ptr %t852
  %t853 = mul i32 121, 4
  %t854 = getelementptr i8, ptr %t610, i32 %t853
  store i32 113, ptr %t854
  %t855 = mul i32 122, 4
  %t856 = getelementptr i8, ptr %t610, i32 %t855
  store i32 59, ptr %t856
  %t857 = mul i32 123, 4
  %t858 = getelementptr i8, ptr %t610, i32 %t857
  store i32 1, ptr %t858
  %t859 = mul i32 124, 4
  %t860 = getelementptr i8, ptr %t610, i32 %t859
  store i32 118, ptr %t860
  %t861 = mul i32 125, 4
  %t862 = getelementptr i8, ptr %t610, i32 %t861
  store i32 110, ptr %t862
  %t863 = mul i32 126, 4
  %t864 = getelementptr i8, ptr %t610, i32 %t863
  store i32 139, ptr %t864
  %t865 = mul i32 127, 4
  %t866 = getelementptr i8, ptr %t610, i32 %t865
  store i32 104, ptr %t866
  %t867 = mul i32 128, 4
  %t868 = getelementptr i8, ptr %t610, i32 %t867
  store i32 115, ptr %t868
  %t869 = mul i32 129, 4
  %t870 = getelementptr i8, ptr %t610, i32 %t869
  store i32 117, ptr %t870
  %t871 = mul i32 130, 4
  %t872 = getelementptr i8, ptr %t610, i32 %t871
  store i32 51, ptr %t872
  %t873 = mul i32 131, 4
  %t874 = getelementptr i8, ptr %t610, i32 %t873
  store i32 4, ptr %t874
  %t875 = mul i32 132, 4
  %t876 = getelementptr i8, ptr %t610, i32 %t875
  store i32 139, ptr %t876
  %t877 = mul i32 133, 4
  %t878 = getelementptr i8, ptr %t610, i32 %t877
  store i32 114, ptr %t878
  %t879 = mul i32 134, 4
  %t880 = getelementptr i8, ptr %t610, i32 %t879
  store i32 126014, ptr %t880
  %t881 = mul i32 135, 4
  %t882 = getelementptr i8, ptr %t610, i32 %t881
  store i32 123, ptr %t882
  %t883 = mul i32 136, 4
  %t884 = getelementptr i8, ptr %t610, i32 %t883
  store i32 131, ptr %t884
  %t885 = mul i32 137, 4
  %t886 = getelementptr i8, ptr %t610, i32 %t885
  store i32 29, ptr %t886
  %t887 = mul i32 138, 4
  %t888 = getelementptr i8, ptr %t610, i32 %t887
  store i32 145235, ptr %t888
  %t889 = mul i32 139, 4
  %t890 = getelementptr i8, ptr %t610, i32 %t889
  store i32 111, ptr %t890
  %t891 = mul i32 140, 4
  %t892 = getelementptr i8, ptr %t610, i32 %t891
  store i32 5, ptr %t892
  %t893 = mul i32 141, 4
  %t894 = getelementptr i8, ptr %t610, i32 %t893
  store i32 4, ptr %t894
  %t895 = mul i32 142, 4
  %t896 = getelementptr i8, ptr %t610, i32 %t895
  store i32 80, ptr %t896
  %t897 = mul i32 143, 4
  %t898 = getelementptr i8, ptr %t610, i32 %t897
  store i32 124, ptr %t898
  %t899 = mul i32 144, 4
  %t900 = getelementptr i8, ptr %t610, i32 %t899
  store i32 233, ptr %t900
  %t901 = mul i32 145, 4
  %t902 = getelementptr i8, ptr %t610, i32 %t901
  store i32 29, ptr %t902
  %t903 = mul i32 146, 4
  %t904 = getelementptr i8, ptr %t610, i32 %t903
  store i32 110, ptr %t904
  %t905 = mul i32 147, 4
  %t906 = getelementptr i8, ptr %t610, i32 %t905
  store i32 78, ptr %t906
  %t907 = mul i32 148, 4
  %t908 = getelementptr i8, ptr %t610, i32 %t907
  store i32 2, ptr %t908
  %t909 = mul i32 149, 4
  %t910 = getelementptr i8, ptr %t610, i32 %t909
  store i32 109, ptr %t910
  %t911 = mul i32 150, 4
  %t912 = getelementptr i8, ptr %t610, i32 %t911
  store i32 6, ptr %t912
  %t913 = mul i32 151, 4
  %t914 = getelementptr i8, ptr %t610, i32 %t913
  store i32 1, ptr %t914
  %t915 = mul i32 152, 4
  %t916 = getelementptr i8, ptr %t610, i32 %t915
  store i32 104, ptr %t916
  %t917 = mul i32 153, 4
  %t918 = getelementptr i8, ptr %t610, i32 %t917
  store i32 110, ptr %t918
  %t919 = mul i32 154, 4
  %t920 = getelementptr i8, ptr %t610, i32 %t919
  store i32 105, ptr %t920
  %t921 = mul i32 155, 4
  %t922 = getelementptr i8, ptr %t610, i32 %t921
  store i32 103, ptr %t922
  %t923 = mul i32 156, 4
  %t924 = getelementptr i8, ptr %t610, i32 %t923
  store i32 239, ptr %t924
  %t925 = mul i32 157, 4
  %t926 = getelementptr i8, ptr %t610, i32 %t925
  store i32 114, ptr %t926
  %t927 = mul i32 158, 4
  %t928 = getelementptr i8, ptr %t610, i32 %t927
  store i32 185379, ptr %t928
  %t929 = mul i32 159, 4
  %t930 = getelementptr i8, ptr %t610, i32 %t929
  store i32 126, ptr %t930
  %t931 = mul i32 160, 4
  %t932 = getelementptr i8, ptr %t610, i32 %t931
  store i32 167867, ptr %t932
  %t933 = mul i32 161, 4
  %t934 = getelementptr i8, ptr %t610, i32 %t933
  store i32 151, ptr %t934
  %t935 = mul i32 162, 4
  %t936 = getelementptr i8, ptr %t610, i32 %t935
  store i32 125, ptr %t936
  %t937 = mul i32 163, 4
  %t938 = getelementptr i8, ptr %t610, i32 %t937
  store i32 141, ptr %t938
  %t939 = mul i32 164, 4
  %t940 = getelementptr i8, ptr %t610, i32 %t939
  store i32 139, ptr %t940
  %t941 = mul i32 165, 4
  %t942 = getelementptr i8, ptr %t610, i32 %t941
  store i32 137457, ptr %t942
  %t943 = mul i32 166, 4
  %t944 = getelementptr i8, ptr %t610, i32 %t943
  store i32 137, ptr %t944
  %t945 = mul i32 167, 4
  %t946 = getelementptr i8, ptr %t610, i32 %t945
  store i32 62, ptr %t946
  %t947 = mul i32 168, 4
  %t948 = getelementptr i8, ptr %t610, i32 %t947
  store i32 116, ptr %t948
  %t949 = mul i32 169, 4
  %t950 = getelementptr i8, ptr %t610, i32 %t949
  store i32 178636, ptr %t950
  %t951 = mul i32 170, 4
  %t952 = getelementptr i8, ptr %t610, i32 %t951
  store i32 120, ptr %t952
  %t953 = mul i32 171, 4
  %t954 = getelementptr i8, ptr %t610, i32 %t953
  store i32 41, ptr %t954
  %t955 = mul i32 172, 4
  %t956 = getelementptr i8, ptr %t610, i32 %t955
  store i32 52, ptr %t956
  %t957 = mul i32 173, 4
  %t958 = getelementptr i8, ptr %t610, i32 %t957
  store i32 168, ptr %t958
  %t959 = mul i32 174, 4
  %t960 = getelementptr i8, ptr %t610, i32 %t959
  store i32 165913, ptr %t960
  %t961 = mul i32 175, 4
  %t962 = getelementptr i8, ptr %t610, i32 %t961
  store i32 177, ptr %t962
  %t963 = mul i32 176, 4
  %t964 = getelementptr i8, ptr %t610, i32 %t963
  store i32 184, ptr %t964
  %t965 = mul i32 177, 4
  %t966 = getelementptr i8, ptr %t610, i32 %t965
  store i32 13, ptr %t966
  %t967 = mul i32 178, 4
  %t968 = getelementptr i8, ptr %t610, i32 %t967
  store i32 7, ptr %t968
  %t969 = mul i32 179, 4
  %t970 = getelementptr i8, ptr %t610, i32 %t969
  store i32 170728, ptr %t970
  %t971 = mul i32 180, 4
  %t972 = getelementptr i8, ptr %t610, i32 %t971
  store i32 168, ptr %t972
  %t973 = mul i32 181, 4
  %t974 = getelementptr i8, ptr %t610, i32 %t973
  store i32 102032, ptr %t974
  %t975 = mul i32 182, 4
  %t976 = getelementptr i8, ptr %t610, i32 %t975
  store i32 151, ptr %t976
  %t977 = mul i32 183, 4
  %t978 = getelementptr i8, ptr %t610, i32 %t977
  store i32 76, ptr %t978
  %t979 = mul i32 184, 4
  %t980 = getelementptr i8, ptr %t610, i32 %t979
  store i32 124, ptr %t980
  %t981 = mul i32 185, 4
  %t982 = getelementptr i8, ptr %t610, i32 %t981
  store i32 41, ptr %t982
  %t983 = mul i32 186, 4
  %t984 = getelementptr i8, ptr %t610, i32 %t983
  store i32 164904, ptr %t984
  %t985 = mul i32 187, 4
  %t986 = getelementptr i8, ptr %t610, i32 %t985
  store i32 165120, ptr %t986
  %t987 = mul i32 188, 4
  %t988 = getelementptr i8, ptr %t610, i32 %t987
  store i32 78, ptr %t988
  %t989 = mul i32 189, 4
  %t990 = getelementptr i8, ptr %t610, i32 %t989
  store i32 169931, ptr %t990
  %t991 = mul i32 190, 4
  %t992 = getelementptr i8, ptr %t610, i32 %t991
  store i32 10, ptr %t992
  %t993 = mul i32 191, 4
  %t994 = getelementptr i8, ptr %t610, i32 %t993
  store i32 134, ptr %t994
  %t995 = mul i32 192, 4
  %t996 = getelementptr i8, ptr %t610, i32 %t995
  store i32 134, ptr %t996
  %t997 = mul i32 193, 4
  %t998 = getelementptr i8, ptr %t610, i32 %t997
  store i32 126, ptr %t998
  %t999 = mul i32 194, 4
  %t1000 = getelementptr i8, ptr %t610, i32 %t999
  store i32 169474, ptr %t1000
  %t1001 = mul i32 195, 4
  %t1002 = getelementptr i8, ptr %t610, i32 %t1001
  store i32 38, ptr %t1002
  %t1003 = mul i32 196, 4
  %t1004 = getelementptr i8, ptr %t610, i32 %t1003
  store i32 123, ptr %t1004
  %t1005 = mul i32 197, 4
  %t1006 = getelementptr i8, ptr %t610, i32 %t1005
  store i32 101, ptr %t1006
  %t1007 = mul i32 198, 4
  %t1008 = getelementptr i8, ptr %t610, i32 %t1007
  store i32 138, ptr %t1008
  %t1009 = mul i32 199, 4
  %t1010 = getelementptr i8, ptr %t610, i32 %t1009
  store i32 137787, ptr %t1010
  %t1011 = mul i32 200, 4
  %t1012 = getelementptr i8, ptr %t610, i32 %t1011
  store i32 51, ptr %t1012
  %t1013 = mul i32 201, 4
  %t1014 = getelementptr i8, ptr %t610, i32 %t1013
  store i32 118, ptr %t1014
  %t1015 = mul i32 202, 4
  %t1016 = getelementptr i8, ptr %t610, i32 %t1015
  store i32 152, ptr %t1016
  %t1017 = mul i32 203, 4
  %t1018 = getelementptr i8, ptr %t610, i32 %t1017
  store i32 189, ptr %t1018
  %t1019 = mul i32 204, 4
  %t1020 = getelementptr i8, ptr %t610, i32 %t1019
  store i32 113699, ptr %t1020
  %t1021 = mul i32 205, 4
  %t1022 = getelementptr i8, ptr %t610, i32 %t1021
  store i32 38, ptr %t1022
  %t1023 = mul i32 206, 4
  %t1024 = getelementptr i8, ptr %t610, i32 %t1023
  store i32 136, ptr %t1024
  %t1025 = mul i32 207, 4
  %t1026 = getelementptr i8, ptr %t610, i32 %t1025
  store i32 106, ptr %t1026
  %t1027 = mul i32 208, 4
  %t1028 = getelementptr i8, ptr %t610, i32 %t1027
  store i32 135, ptr %t1028
  %t1029 = mul i32 209, 4
  %t1030 = getelementptr i8, ptr %t610, i32 %t1029
  store i32 111, ptr %t1030
  %t1031 = mul i32 210, 4
  %t1032 = getelementptr i8, ptr %t610, i32 %t1031
  store i32 159605, ptr %t1032
  %t1033 = mul i32 211, 4
  %t1034 = getelementptr i8, ptr %t610, i32 %t1033
  store i32 52, ptr %t1034
  %t1035 = mul i32 212, 4
  %t1036 = getelementptr i8, ptr %t610, i32 %t1035
  store i32 139, ptr %t1036
  %t1037 = mul i32 213, 4
  %t1038 = getelementptr i8, ptr %t610, i32 %t1037
  store i32 106, ptr %t1038
  %t1039 = mul i32 214, 4
  %t1040 = getelementptr i8, ptr %t610, i32 %t1039
  store i32 74, ptr %t1040
  %t1041 = mul i32 215, 4
  %t1042 = getelementptr i8, ptr %t610, i32 %t1041
  store i32 110, ptr %t1042
  %t1043 = mul i32 216, 4
  %t1044 = getelementptr i8, ptr %t610, i32 %t1043
  store i32 8, ptr %t1044
  %t1045 = mul i32 217, 4
  %t1046 = getelementptr i8, ptr %t610, i32 %t1045
  store i32 142, ptr %t1046
  %t1047 = mul i32 218, 4
  %t1048 = getelementptr i8, ptr %t610, i32 %t1047
  store i32 179008, ptr %t1048
  %t1049 = mul i32 219, 4
  %t1050 = getelementptr i8, ptr %t610, i32 %t1049
  store i32 106, ptr %t1050
  %t1051 = mul i32 220, 4
  %t1052 = getelementptr i8, ptr %t610, i32 %t1051
  store i32 168, ptr %t1052
  %t1053 = mul i32 221, 4
  %t1054 = getelementptr i8, ptr %t610, i32 %t1053
  store i32 41, ptr %t1054
  %t1055 = mul i32 222, 4
  %t1056 = getelementptr i8, ptr %t610, i32 %t1055
  store i32 239, ptr %t1056
  %t1057 = mul i32 223, 4
  %t1058 = getelementptr i8, ptr %t610, i32 %t1057
  store i32 41, ptr %t1058
  %t1059 = mul i32 224, 4
  %t1060 = getelementptr i8, ptr %t610, i32 %t1059
  store i32 41, ptr %t1060
  %t1061 = mul i32 225, 4
  %t1062 = getelementptr i8, ptr %t610, i32 %t1061
  store i32 84, ptr %t1062
  %t1063 = mul i32 226, 4
  %t1064 = getelementptr i8, ptr %t610, i32 %t1063
  store i32 24, ptr %t1064
  %t1065 = mul i32 227, 4
  %t1066 = getelementptr i8, ptr %t610, i32 %t1065
  store i32 184180, ptr %t1066
  %t1067 = mul i32 228, 4
  %t1068 = getelementptr i8, ptr %t610, i32 %t1067
  store i32 98, ptr %t1068
  %t1069 = mul i32 229, 4
  %t1070 = getelementptr i8, ptr %t610, i32 %t1069
  store i32 126, ptr %t1070
  %t1071 = mul i32 230, 4
  %t1072 = getelementptr i8, ptr %t610, i32 %t1071
  store i32 70, ptr %t1072
  %t1073 = mul i32 231, 4
  %t1074 = getelementptr i8, ptr %t610, i32 %t1073
  store i32 118, ptr %t1074
  %t1075 = mul i32 232, 4
  %t1076 = getelementptr i8, ptr %t610, i32 %t1075
  store i32 125, ptr %t1076
  %t1077 = mul i32 233, 4
  %t1078 = getelementptr i8, ptr %t610, i32 %t1077
  store i32 166116, ptr %t1078
  %t1079 = mul i32 234, 4
  %t1080 = getelementptr i8, ptr %t610, i32 %t1079
  store i32 11, ptr %t1080
  %t1081 = mul i32 235, 4
  %t1082 = getelementptr i8, ptr %t610, i32 %t1081
  store i32 152, ptr %t1082
  %t1083 = mul i32 236, 4
  %t1084 = getelementptr i8, ptr %t610, i32 %t1083
  store i32 62, ptr %t1084
  %t1085 = mul i32 237, 4
  %t1086 = getelementptr i8, ptr %t610, i32 %t1085
  store i32 109, ptr %t1086
  %t1087 = mul i32 238, 4
  %t1088 = getelementptr i8, ptr %t610, i32 %t1087
  store i32 127, ptr %t1088
  %t1089 = mul i32 239, 4
  %t1090 = getelementptr i8, ptr %t610, i32 %t1089
  store i32 179210, ptr %t1090
  %t1091 = mul i32 240, 4
  %t1092 = getelementptr i8, ptr %t610, i32 %t1091
  store i32 177, ptr %t1092
  %t1093 = mul i32 241, 4
  %t1094 = getelementptr i8, ptr %t610, i32 %t1093
  store i32 135, ptr %t1094
  %t1095 = mul i32 242, 4
  %t1096 = getelementptr i8, ptr %t610, i32 %t1095
  store i32 112, ptr %t1096
  %t1097 = mul i32 243, 4
  %t1098 = getelementptr i8, ptr %t610, i32 %t1097
  store i32 131, ptr %t1098
  %t1099 = mul i32 244, 4
  %t1100 = getelementptr i8, ptr %t610, i32 %t1099
  store i32 1, ptr %t1100
  %t1101 = mul i32 245, 4
  %t1102 = getelementptr i8, ptr %t610, i32 %t1101
  store i32 108, ptr %t1102
  %t1103 = mul i32 246, 4
  %t1104 = getelementptr i8, ptr %t610, i32 %t1103
  store i32 180303, ptr %t1104
  %t1105 = mul i32 247, 4
  %t1106 = getelementptr i8, ptr %t610, i32 %t1105
  store i32 161248, ptr %t1106
  %t1107 = mul i32 248, 4
  %t1108 = getelementptr i8, ptr %t610, i32 %t1107
  store i32 155096, ptr %t1108
  %t1109 = mul i32 249, 4
  %t1110 = getelementptr i8, ptr %t610, i32 %t1109
  store i32 119, ptr %t1110
  %t1111 = mul i32 250, 4
  %t1112 = getelementptr i8, ptr %t610, i32 %t1111
  store i32 122, ptr %t1112
  %t1113 = mul i32 251, 4
  %t1114 = getelementptr i8, ptr %t610, i32 %t1113
  store i32 105, ptr %t1114
  %t1115 = mul i32 252, 4
  %t1116 = getelementptr i8, ptr %t610, i32 %t1115
  store i32 195, ptr %t1116
  %t1117 = mul i32 253, 4
  %t1118 = getelementptr i8, ptr %t610, i32 %t1117
  store i32 131, ptr %t1118
  %t1119 = mul i32 254, 4
  %t1120 = getelementptr i8, ptr %t610, i32 %t1119
  store i32 225, ptr %t1120
  %t1121 = mul i32 255, 4
  %t1122 = getelementptr i8, ptr %t610, i32 %t1121
  store i32 179073, ptr %t1122
  %t1123 = mul i32 256, 4
  %t1124 = getelementptr i8, ptr %t610, i32 %t1123
  store i32 130, ptr %t1124
  %t1125 = mul i32 257, 4
  %t1126 = getelementptr i8, ptr %t610, i32 %t1125
  store i32 26, ptr %t1126
  %t1127 = mul i32 258, 4
  %t1128 = getelementptr i8, ptr %t610, i32 %t1127
  store i32 149151, ptr %t1128
  %t1129 = mul i32 259, 4
  %t1130 = getelementptr i8, ptr %t610, i32 %t1129
  store i32 123271, ptr %t1130
  %t1131 = mul i32 260, 4
  %t1132 = getelementptr i8, ptr %t610, i32 %t1131
  store i32 135, ptr %t1132
  %t1133 = mul i32 261, 4
  %t1134 = getelementptr i8, ptr %t610, i32 %t1133
  store i32 151, ptr %t1134
  %t1135 = mul i32 262, 4
  %t1136 = getelementptr i8, ptr %t610, i32 %t1135
  store i32 8, ptr %t1136
  %t1137 = mul i32 263, 4
  %t1138 = getelementptr i8, ptr %t610, i32 %t1137
  store i32 62, ptr %t1138
  %t1139 = mul i32 264, 4
  %t1140 = getelementptr i8, ptr %t610, i32 %t1139
  store i32 98, ptr %t1140
  %t1141 = mul i32 265, 4
  %t1142 = getelementptr i8, ptr %t610, i32 %t1141
  store i32 167, ptr %t1142
  %t1143 = mul i32 266, 4
  %t1144 = getelementptr i8, ptr %t610, i32 %t1143
  store i32 90, ptr %t1144
  %t1145 = mul i32 267, 4
  %t1146 = getelementptr i8, ptr %t610, i32 %t1145
  store i32 102467, ptr %t1146
  %t1147 = mul i32 268, 4
  %t1148 = getelementptr i8, ptr %t610, i32 %t1147
  store i32 118, ptr %t1148
  %t1149 = mul i32 269, 4
  %t1150 = getelementptr i8, ptr %t610, i32 %t1149
  store i32 132, ptr %t1150
  %t1151 = mul i32 270, 4
  %t1152 = getelementptr i8, ptr %t610, i32 %t1151
  store i32 123859, ptr %t1152
  %t1153 = mul i32 271, 4
  %t1154 = getelementptr i8, ptr %t610, i32 %t1153
  store i32 126342, ptr %t1154
  %t1155 = mul i32 272, 4
  %t1156 = getelementptr i8, ptr %t610, i32 %t1155
  store i32 104, ptr %t1156
  %t1157 = mul i32 273, 4
  %t1158 = getelementptr i8, ptr %t610, i32 %t1157
  store i32 168, ptr %t1158
  %t1159 = mul i32 274, 4
  %t1160 = getelementptr i8, ptr %t610, i32 %t1159
  store i32 175358, ptr %t1160
  %t1161 = mul i32 275, 4
  %t1162 = getelementptr i8, ptr %t610, i32 %t1161
  store i32 142, ptr %t1162
  %t1163 = mul i32 276, 4
  %t1164 = getelementptr i8, ptr %t610, i32 %t1163
  store i32 141, ptr %t1164
  %t1165 = mul i32 277, 4
  %t1166 = getelementptr i8, ptr %t610, i32 %t1165
  store i32 116258, ptr %t1166
  %t1167 = mul i32 278, 4
  %t1168 = getelementptr i8, ptr %t610, i32 %t1167
  store i32 100, ptr %t1168
  %t1169 = mul i32 279, 4
  %t1170 = getelementptr i8, ptr %t610, i32 %t1169
  store i32 140851, ptr %t1170
  %t1171 = mul i32 280, 4
  %t1172 = getelementptr i8, ptr %t610, i32 %t1171
  store i32 121, ptr %t1172
  %t1173 = mul i32 281, 4
  %t1174 = getelementptr i8, ptr %t610, i32 %t1173
  store i32 3, ptr %t1174
  %t1175 = mul i32 282, 4
  %t1176 = getelementptr i8, ptr %t610, i32 %t1175
  store i32 130, ptr %t1176
  %t1177 = mul i32 283, 4
  %t1178 = getelementptr i8, ptr %t610, i32 %t1177
  store i32 195, ptr %t1178
  %t1179 = mul i32 284, 4
  %t1180 = getelementptr i8, ptr %t610, i32 %t1179
  store i32 120, ptr %t1180
  %t1181 = mul i32 285, 4
  %t1182 = getelementptr i8, ptr %t610, i32 %t1181
  store i32 118, ptr %t1182
  %t1183 = mul i32 286, 4
  %t1184 = getelementptr i8, ptr %t610, i32 %t1183
  store i32 113, ptr %t1184
  %t1185 = mul i32 287, 4
  %t1186 = getelementptr i8, ptr %t610, i32 %t1185
  store i32 184, ptr %t1186
  %t1187 = mul i32 288, 4
  %t1188 = getelementptr i8, ptr %t610, i32 %t1187
  store i32 100389, ptr %t1188
  %t1189 = mul i32 289, 4
  %t1190 = getelementptr i8, ptr %t610, i32 %t1189
  store i32 189, ptr %t1190
  %t1191 = mul i32 290, 4
  %t1192 = getelementptr i8, ptr %t610, i32 %t1191
  store i32 128, ptr %t1192
  %t1193 = mul i32 291, 4
  %t1194 = getelementptr i8, ptr %t610, i32 %t1193
  store i32 121, ptr %t1194
  %t1195 = mul i32 292, 4
  %t1196 = getelementptr i8, ptr %t610, i32 %t1195
  store i32 195, ptr %t1196
  %t1197 = mul i32 293, 4
  %t1198 = getelementptr i8, ptr %t610, i32 %t1197
  store i32 1, ptr %t1198
  %t1199 = mul i32 294, 4
  %t1200 = getelementptr i8, ptr %t610, i32 %t1199
  store i32 95, ptr %t1200
  %t1201 = mul i32 295, 4
  %t1202 = getelementptr i8, ptr %t610, i32 %t1201
  store i32 113339, ptr %t1202
  %t1203 = mul i32 296, 4
  %t1204 = getelementptr i8, ptr %t610, i32 %t1203
  store i32 196, ptr %t1204
  %t1205 = mul i32 297, 4
  %t1206 = getelementptr i8, ptr %t610, i32 %t1205
  store i32 5, ptr %t1206
  %t1207 = mul i32 298, 4
  %t1208 = getelementptr i8, ptr %t610, i32 %t1207
  store i32 118, ptr %t1208
  %t1209 = mul i32 299, 4
  %t1210 = getelementptr i8, ptr %t610, i32 %t1209
  store i32 90, ptr %t1210
  %a0.slot1211 = alloca ptr
  %a0.owned1211 = alloca i1
  store ptr %t607, ptr %a0.slot1211
  store i1 true, ptr %a0.owned1211
  %t1212 = call ptr @malloc(i64 1208)
  %t1213 = icmp ne ptr %t1212, null
  br i1 %t1213, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t1214 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1214)
  unreachable
alloc.ok2:
  store i64 300, ptr %t1212
  %t1215 = getelementptr inbounds i8, ptr %t1212, i64 8
  %t1216 = mul i32 0, 4
  %t1217 = getelementptr i8, ptr %t1215, i32 %t1216
  store i32 40, ptr %t1217
  %t1218 = mul i32 1, 4
  %t1219 = getelementptr i8, ptr %t1215, i32 %t1218
  store i32 20, ptr %t1219
  %t1220 = mul i32 2, 4
  %t1221 = getelementptr i8, ptr %t1215, i32 %t1220
  store i32 60, ptr %t1221
  %t1222 = mul i32 3, 4
  %t1223 = getelementptr i8, ptr %t1215, i32 %t1222
  store i32 10, ptr %t1223
  %t1224 = mul i32 4, 4
  %t1225 = getelementptr i8, ptr %t1215, i32 %t1224
  store i32 30, ptr %t1225
  %t1226 = mul i32 5, 4
  %t1227 = getelementptr i8, ptr %t1215, i32 %t1226
  store i32 50, ptr %t1227
  %t1228 = mul i32 6, 4
  %t1229 = getelementptr i8, ptr %t1215, i32 %t1228
  store i32 70, ptr %t1229
  %t1230 = mul i32 7, 4
  %t1231 = getelementptr i8, ptr %t1215, i32 %t1230
  store i32 40, ptr %t1231
  %t1232 = mul i32 8, 4
  %t1233 = getelementptr i8, ptr %t1215, i32 %t1232
  store i32 300, ptr %t1233
  %t1234 = mul i32 9, 4
  %t1235 = getelementptr i8, ptr %t1215, i32 %t1234
  store i32 303, ptr %t1235
  %t1236 = mul i32 10, 4
  %t1237 = getelementptr i8, ptr %t1215, i32 %t1236
  store i32 306, ptr %t1237
  %t1238 = mul i32 11, 4
  %t1239 = getelementptr i8, ptr %t1215, i32 %t1238
  store i32 309, ptr %t1239
  %t1240 = mul i32 12, 4
  %t1241 = getelementptr i8, ptr %t1215, i32 %t1240
  store i32 312, ptr %t1241
  %t1242 = mul i32 13, 4
  %t1243 = getelementptr i8, ptr %t1215, i32 %t1242
  store i32 315, ptr %t1243
  %t1244 = mul i32 14, 4
  %t1245 = getelementptr i8, ptr %t1215, i32 %t1244
  store i32 318, ptr %t1245
  %t1246 = mul i32 15, 4
  %t1247 = getelementptr i8, ptr %t1215, i32 %t1246
  store i32 321, ptr %t1247
  %t1248 = mul i32 16, 4
  %t1249 = getelementptr i8, ptr %t1215, i32 %t1248
  store i32 324, ptr %t1249
  %t1250 = mul i32 17, 4
  %t1251 = getelementptr i8, ptr %t1215, i32 %t1250
  store i32 327, ptr %t1251
  %t1252 = mul i32 18, 4
  %t1253 = getelementptr i8, ptr %t1215, i32 %t1252
  store i32 330, ptr %t1253
  %t1254 = mul i32 19, 4
  %t1255 = getelementptr i8, ptr %t1215, i32 %t1254
  store i32 333, ptr %t1255
  %t1256 = mul i32 20, 4
  %t1257 = getelementptr i8, ptr %t1215, i32 %t1256
  store i32 336, ptr %t1257
  %t1258 = mul i32 21, 4
  %t1259 = getelementptr i8, ptr %t1215, i32 %t1258
  store i32 339, ptr %t1259
  %t1260 = mul i32 22, 4
  %t1261 = getelementptr i8, ptr %t1215, i32 %t1260
  store i32 342, ptr %t1261
  %t1262 = mul i32 23, 4
  %t1263 = getelementptr i8, ptr %t1215, i32 %t1262
  store i32 345, ptr %t1263
  %t1264 = mul i32 24, 4
  %t1265 = getelementptr i8, ptr %t1215, i32 %t1264
  store i32 348, ptr %t1265
  %t1266 = mul i32 25, 4
  %t1267 = getelementptr i8, ptr %t1215, i32 %t1266
  store i32 351, ptr %t1267
  %t1268 = mul i32 26, 4
  %t1269 = getelementptr i8, ptr %t1215, i32 %t1268
  store i32 354, ptr %t1269
  %t1270 = mul i32 27, 4
  %t1271 = getelementptr i8, ptr %t1215, i32 %t1270
  store i32 357, ptr %t1271
  %t1272 = mul i32 28, 4
  %t1273 = getelementptr i8, ptr %t1215, i32 %t1272
  store i32 360, ptr %t1273
  %t1274 = mul i32 29, 4
  %t1275 = getelementptr i8, ptr %t1215, i32 %t1274
  store i32 363, ptr %t1275
  %t1276 = mul i32 30, 4
  %t1277 = getelementptr i8, ptr %t1215, i32 %t1276
  store i32 366, ptr %t1277
  %t1278 = mul i32 31, 4
  %t1279 = getelementptr i8, ptr %t1215, i32 %t1278
  store i32 369, ptr %t1279
  %t1280 = mul i32 32, 4
  %t1281 = getelementptr i8, ptr %t1215, i32 %t1280
  store i32 372, ptr %t1281
  %t1282 = mul i32 33, 4
  %t1283 = getelementptr i8, ptr %t1215, i32 %t1282
  store i32 375, ptr %t1283
  %t1284 = mul i32 34, 4
  %t1285 = getelementptr i8, ptr %t1215, i32 %t1284
  store i32 378, ptr %t1285
  %t1286 = mul i32 35, 4
  %t1287 = getelementptr i8, ptr %t1215, i32 %t1286
  store i32 381, ptr %t1287
  %t1288 = mul i32 36, 4
  %t1289 = getelementptr i8, ptr %t1215, i32 %t1288
  store i32 384, ptr %t1289
  %t1290 = mul i32 37, 4
  %t1291 = getelementptr i8, ptr %t1215, i32 %t1290
  store i32 387, ptr %t1291
  %t1292 = mul i32 38, 4
  %t1293 = getelementptr i8, ptr %t1215, i32 %t1292
  store i32 390, ptr %t1293
  %t1294 = mul i32 39, 4
  %t1295 = getelementptr i8, ptr %t1215, i32 %t1294
  store i32 393, ptr %t1295
  %t1296 = mul i32 40, 4
  %t1297 = getelementptr i8, ptr %t1215, i32 %t1296
  store i32 396, ptr %t1297
  %t1298 = mul i32 41, 4
  %t1299 = getelementptr i8, ptr %t1215, i32 %t1298
  store i32 399, ptr %t1299
  %t1300 = mul i32 42, 4
  %t1301 = getelementptr i8, ptr %t1215, i32 %t1300
  store i32 402, ptr %t1301
  %t1302 = mul i32 43, 4
  %t1303 = getelementptr i8, ptr %t1215, i32 %t1302
  store i32 405, ptr %t1303
  %t1304 = mul i32 44, 4
  %t1305 = getelementptr i8, ptr %t1215, i32 %t1304
  store i32 408, ptr %t1305
  %t1306 = mul i32 45, 4
  %t1307 = getelementptr i8, ptr %t1215, i32 %t1306
  store i32 411, ptr %t1307
  %t1308 = mul i32 46, 4
  %t1309 = getelementptr i8, ptr %t1215, i32 %t1308
  store i32 414, ptr %t1309
  %t1310 = mul i32 47, 4
  %t1311 = getelementptr i8, ptr %t1215, i32 %t1310
  store i32 417, ptr %t1311
  %t1312 = mul i32 48, 4
  %t1313 = getelementptr i8, ptr %t1215, i32 %t1312
  store i32 300, ptr %t1313
  %t1314 = mul i32 49, 4
  %t1315 = getelementptr i8, ptr %t1215, i32 %t1314
  store i32 303, ptr %t1315
  %t1316 = mul i32 50, 4
  %t1317 = getelementptr i8, ptr %t1215, i32 %t1316
  store i32 306, ptr %t1317
  %t1318 = mul i32 51, 4
  %t1319 = getelementptr i8, ptr %t1215, i32 %t1318
  store i32 309, ptr %t1319
  %t1320 = mul i32 52, 4
  %t1321 = getelementptr i8, ptr %t1215, i32 %t1320
  store i32 312, ptr %t1321
  %t1322 = mul i32 53, 4
  %t1323 = getelementptr i8, ptr %t1215, i32 %t1322
  store i32 315, ptr %t1323
  %t1324 = mul i32 54, 4
  %t1325 = getelementptr i8, ptr %t1215, i32 %t1324
  store i32 318, ptr %t1325
  %t1326 = mul i32 55, 4
  %t1327 = getelementptr i8, ptr %t1215, i32 %t1326
  store i32 321, ptr %t1327
  %t1328 = mul i32 56, 4
  %t1329 = getelementptr i8, ptr %t1215, i32 %t1328
  store i32 324, ptr %t1329
  %t1330 = mul i32 57, 4
  %t1331 = getelementptr i8, ptr %t1215, i32 %t1330
  store i32 327, ptr %t1331
  %t1332 = mul i32 58, 4
  %t1333 = getelementptr i8, ptr %t1215, i32 %t1332
  store i32 330, ptr %t1333
  %t1334 = mul i32 59, 4
  %t1335 = getelementptr i8, ptr %t1215, i32 %t1334
  store i32 333, ptr %t1335
  %t1336 = mul i32 60, 4
  %t1337 = getelementptr i8, ptr %t1215, i32 %t1336
  store i32 336, ptr %t1337
  %t1338 = mul i32 61, 4
  %t1339 = getelementptr i8, ptr %t1215, i32 %t1338
  store i32 339, ptr %t1339
  %t1340 = mul i32 62, 4
  %t1341 = getelementptr i8, ptr %t1215, i32 %t1340
  store i32 342, ptr %t1341
  %t1342 = mul i32 63, 4
  %t1343 = getelementptr i8, ptr %t1215, i32 %t1342
  store i32 345, ptr %t1343
  %t1344 = mul i32 64, 4
  %t1345 = getelementptr i8, ptr %t1215, i32 %t1344
  store i32 348, ptr %t1345
  %t1346 = mul i32 65, 4
  %t1347 = getelementptr i8, ptr %t1215, i32 %t1346
  store i32 351, ptr %t1347
  %t1348 = mul i32 66, 4
  %t1349 = getelementptr i8, ptr %t1215, i32 %t1348
  store i32 354, ptr %t1349
  %t1350 = mul i32 67, 4
  %t1351 = getelementptr i8, ptr %t1215, i32 %t1350
  store i32 357, ptr %t1351
  %t1352 = mul i32 68, 4
  %t1353 = getelementptr i8, ptr %t1215, i32 %t1352
  store i32 500, ptr %t1353
  %t1354 = mul i32 69, 4
  %t1355 = getelementptr i8, ptr %t1215, i32 %t1354
  store i32 505, ptr %t1355
  %t1356 = mul i32 70, 4
  %t1357 = getelementptr i8, ptr %t1215, i32 %t1356
  store i32 510, ptr %t1357
  %t1358 = mul i32 71, 4
  %t1359 = getelementptr i8, ptr %t1215, i32 %t1358
  store i32 515, ptr %t1359
  %t1360 = mul i32 72, 4
  %t1361 = getelementptr i8, ptr %t1215, i32 %t1360
  store i32 520, ptr %t1361
  %t1362 = mul i32 73, 4
  %t1363 = getelementptr i8, ptr %t1215, i32 %t1362
  store i32 525, ptr %t1363
  %t1364 = mul i32 74, 4
  %t1365 = getelementptr i8, ptr %t1215, i32 %t1364
  store i32 530, ptr %t1365
  %t1366 = mul i32 75, 4
  %t1367 = getelementptr i8, ptr %t1215, i32 %t1366
  store i32 535, ptr %t1367
  %t1368 = mul i32 76, 4
  %t1369 = getelementptr i8, ptr %t1215, i32 %t1368
  store i32 540, ptr %t1369
  %t1370 = mul i32 77, 4
  %t1371 = getelementptr i8, ptr %t1215, i32 %t1370
  store i32 545, ptr %t1371
  %t1372 = mul i32 78, 4
  %t1373 = getelementptr i8, ptr %t1215, i32 %t1372
  store i32 550, ptr %t1373
  %t1374 = mul i32 79, 4
  %t1375 = getelementptr i8, ptr %t1215, i32 %t1374
  store i32 555, ptr %t1375
  %t1376 = mul i32 80, 4
  %t1377 = getelementptr i8, ptr %t1215, i32 %t1376
  store i32 560, ptr %t1377
  %t1378 = mul i32 81, 4
  %t1379 = getelementptr i8, ptr %t1215, i32 %t1378
  store i32 565, ptr %t1379
  %t1380 = mul i32 82, 4
  %t1381 = getelementptr i8, ptr %t1215, i32 %t1380
  store i32 570, ptr %t1381
  %t1382 = mul i32 83, 4
  %t1383 = getelementptr i8, ptr %t1215, i32 %t1382
  store i32 575, ptr %t1383
  %t1384 = mul i32 84, 4
  %t1385 = getelementptr i8, ptr %t1215, i32 %t1384
  store i32 580, ptr %t1385
  %t1386 = mul i32 85, 4
  %t1387 = getelementptr i8, ptr %t1215, i32 %t1386
  store i32 585, ptr %t1387
  %t1388 = mul i32 86, 4
  %t1389 = getelementptr i8, ptr %t1215, i32 %t1388
  store i32 590, ptr %t1389
  %t1390 = mul i32 87, 4
  %t1391 = getelementptr i8, ptr %t1215, i32 %t1390
  store i32 595, ptr %t1391
  %t1392 = mul i32 88, 4
  %t1393 = getelementptr i8, ptr %t1215, i32 %t1392
  store i32 48, ptr %t1393
  %t1394 = mul i32 89, 4
  %t1395 = getelementptr i8, ptr %t1215, i32 %t1394
  store i32 316, ptr %t1395
  %t1396 = mul i32 90, 4
  %t1397 = getelementptr i8, ptr %t1215, i32 %t1396
  store i32 460, ptr %t1397
  %t1398 = mul i32 91, 4
  %t1399 = getelementptr i8, ptr %t1215, i32 %t1398
  store i32 82, ptr %t1399
  %t1400 = mul i32 92, 4
  %t1401 = getelementptr i8, ptr %t1215, i32 %t1400
  store i32 490, ptr %t1401
  %t1402 = mul i32 93, 4
  %t1403 = getelementptr i8, ptr %t1215, i32 %t1402
  store i32 399, ptr %t1403
  %t1404 = mul i32 94, 4
  %t1405 = getelementptr i8, ptr %t1215, i32 %t1404
  store i32 535, ptr %t1405
  %t1406 = mul i32 95, 4
  %t1407 = getelementptr i8, ptr %t1215, i32 %t1406
  store i32 92, ptr %t1407
  %t1408 = mul i32 96, 4
  %t1409 = getelementptr i8, ptr %t1215, i32 %t1408
  store i32 212, ptr %t1409
  %t1410 = mul i32 97, 4
  %t1411 = getelementptr i8, ptr %t1215, i32 %t1410
  store i32 282, ptr %t1411
  %t1412 = mul i32 98, 4
  %t1413 = getelementptr i8, ptr %t1215, i32 %t1412
  store i32 347, ptr %t1413
  %t1414 = mul i32 99, 4
  %t1415 = getelementptr i8, ptr %t1215, i32 %t1414
  store i32 338, ptr %t1415
  %t1416 = mul i32 100, 4
  %t1417 = getelementptr i8, ptr %t1215, i32 %t1416
  store i32 335, ptr %t1417
  %t1418 = mul i32 101, 4
  %t1419 = getelementptr i8, ptr %t1215, i32 %t1418
  store i32 415, ptr %t1419
  %t1420 = mul i32 102, 4
  %t1421 = getelementptr i8, ptr %t1215, i32 %t1420
  store i32 387, ptr %t1421
  %t1422 = mul i32 103, 4
  %t1423 = getelementptr i8, ptr %t1215, i32 %t1422
  store i32 240, ptr %t1423
  %t1424 = mul i32 104, 4
  %t1425 = getelementptr i8, ptr %t1215, i32 %t1424
  store i32 182, ptr %t1425
  %t1426 = mul i32 105, 4
  %t1427 = getelementptr i8, ptr %t1215, i32 %t1426
  store i32 240, ptr %t1427
  %t1428 = mul i32 106, 4
  %t1429 = getelementptr i8, ptr %t1215, i32 %t1428
  store i32 570, ptr %t1429
  %t1430 = mul i32 107, 4
  %t1431 = getelementptr i8, ptr %t1215, i32 %t1430
  store i32 414, ptr %t1431
  %t1432 = mul i32 108, 4
  %t1433 = getelementptr i8, ptr %t1215, i32 %t1432
  store i32 555, ptr %t1433
  %t1434 = mul i32 109, 4
  %t1435 = getelementptr i8, ptr %t1215, i32 %t1434
  store i32 358, ptr %t1435
  %t1436 = mul i32 110, 4
  %t1437 = getelementptr i8, ptr %t1215, i32 %t1436
  store i32 252, ptr %t1437
  %t1438 = mul i32 111, 4
  %t1439 = getelementptr i8, ptr %t1215, i32 %t1438
  store i32 240, ptr %t1439
  %t1440 = mul i32 112, 4
  %t1441 = getelementptr i8, ptr %t1215, i32 %t1440
  store i32 384, ptr %t1441
  %t1442 = mul i32 113, 4
  %t1443 = getelementptr i8, ptr %t1215, i32 %t1442
  store i32 52, ptr %t1443
  %t1444 = mul i32 114, 4
  %t1445 = getelementptr i8, ptr %t1215, i32 %t1444
  store i32 113, ptr %t1445
  %t1446 = mul i32 115, 4
  %t1447 = getelementptr i8, ptr %t1215, i32 %t1446
  store i32 384, ptr %t1447
  %t1448 = mul i32 116, 4
  %t1449 = getelementptr i8, ptr %t1215, i32 %t1448
  store i32 363, ptr %t1449
  %t1450 = mul i32 117, 4
  %t1451 = getelementptr i8, ptr %t1215, i32 %t1450
  store i32 212, ptr %t1451
  %t1452 = mul i32 118, 4
  %t1453 = getelementptr i8, ptr %t1215, i32 %t1452
  store i32 225, ptr %t1453
  %t1454 = mul i32 119, 4
  %t1455 = getelementptr i8, ptr %t1215, i32 %t1454
  store i32 425, ptr %t1455
  %t1456 = mul i32 120, 4
  %t1457 = getelementptr i8, ptr %t1215, i32 %t1456
  store i32 257, ptr %t1457
  %t1458 = mul i32 121, 4
  %t1459 = getelementptr i8, ptr %t1215, i32 %t1458
  store i32 565, ptr %t1459
  %t1460 = mul i32 122, 4
  %t1461 = getelementptr i8, ptr %t1215, i32 %t1460
  store i32 380, ptr %t1461
  %t1462 = mul i32 123, 4
  %t1463 = getelementptr i8, ptr %t1215, i32 %t1462
  store i32 325, ptr %t1463
  %t1464 = mul i32 124, 4
  %t1465 = getelementptr i8, ptr %t1215, i32 %t1464
  store i32 125, ptr %t1465
  %t1466 = mul i32 125, 4
  %t1467 = getelementptr i8, ptr %t1215, i32 %t1466
  store i32 550, ptr %t1467
  %t1468 = mul i32 126, 4
  %t1469 = getelementptr i8, ptr %t1215, i32 %t1468
  store i32 178, ptr %t1469
  %t1470 = mul i32 127, 4
  %t1471 = getelementptr i8, ptr %t1215, i32 %t1470
  store i32 34, ptr %t1471
  %t1472 = mul i32 128, 4
  %t1473 = getelementptr i8, ptr %t1215, i32 %t1472
  store i32 575, ptr %t1473
  %t1474 = mul i32 129, 4
  %t1475 = getelementptr i8, ptr %t1215, i32 %t1474
  store i32 585, ptr %t1475
  %t1476 = mul i32 130, 4
  %t1477 = getelementptr i8, ptr %t1215, i32 %t1476
  store i32 2, ptr %t1477
  %t1478 = mul i32 131, 4
  %t1479 = getelementptr i8, ptr %t1215, i32 %t1478
  store i32 209, ptr %t1479
  %t1480 = mul i32 132, 4
  %t1481 = getelementptr i8, ptr %t1215, i32 %t1480
  store i32 178, ptr %t1481
  %t1482 = mul i32 133, 4
  %t1483 = getelementptr i8, ptr %t1215, i32 %t1482
  store i32 5, ptr %t1483
  %t1484 = mul i32 134, 4
  %t1485 = getelementptr i8, ptr %t1215, i32 %t1484
  store i32 35, ptr %t1485
  %t1486 = mul i32 135, 4
  %t1487 = getelementptr i8, ptr %t1215, i32 %t1486
  store i32 246, ptr %t1487
  %t1488 = mul i32 136, 4
  %t1489 = getelementptr i8, ptr %t1215, i32 %t1488
  store i32 104, ptr %t1489
  %t1490 = mul i32 137, 4
  %t1491 = getelementptr i8, ptr %t1215, i32 %t1490
  store i32 348, ptr %t1491
  %t1492 = mul i32 138, 4
  %t1493 = getelementptr i8, ptr %t1215, i32 %t1492
  store i32 60, ptr %t1493
  %t1494 = mul i32 139, 4
  %t1495 = getelementptr i8, ptr %t1215, i32 %t1494
  store i32 116, ptr %t1495
  %t1496 = mul i32 140, 4
  %t1497 = getelementptr i8, ptr %t1215, i32 %t1496
  store i32 343, ptr %t1497
  %t1498 = mul i32 141, 4
  %t1499 = getelementptr i8, ptr %t1215, i32 %t1498
  store i32 209, ptr %t1499
  %t1500 = mul i32 142, 4
  %t1501 = getelementptr i8, ptr %t1215, i32 %t1500
  store i32 358, ptr %t1501
  %t1502 = mul i32 143, 4
  %t1503 = getelementptr i8, ptr %t1215, i32 %t1502
  store i32 118, ptr %t1503
  %t1504 = mul i32 144, 4
  %t1505 = getelementptr i8, ptr %t1215, i32 %t1504
  store i32 440, ptr %t1505
  %t1506 = mul i32 145, 4
  %t1507 = getelementptr i8, ptr %t1215, i32 %t1506
  store i32 348, ptr %t1507
  %t1508 = mul i32 146, 4
  %t1509 = getelementptr i8, ptr %t1215, i32 %t1508
  store i32 267, ptr %t1509
  %t1510 = mul i32 147, 4
  %t1511 = getelementptr i8, ptr %t1215, i32 %t1510
  store i32 224, ptr %t1511
  %t1512 = mul i32 148, 4
  %t1513 = getelementptr i8, ptr %t1215, i32 %t1512
  store i32 225, ptr %t1513
  %t1514 = mul i32 149, 4
  %t1515 = getelementptr i8, ptr %t1215, i32 %t1514
  store i32 545, ptr %t1515
  %t1516 = mul i32 150, 4
  %t1517 = getelementptr i8, ptr %t1215, i32 %t1516
  store i32 53, ptr %t1517
  %t1518 = mul i32 151, 4
  %t1519 = getelementptr i8, ptr %t1215, i32 %t1518
  store i32 344, ptr %t1519
  %t1520 = mul i32 152, 4
  %t1521 = getelementptr i8, ptr %t1215, i32 %t1520
  store i32 34, ptr %t1521
  %t1522 = mul i32 153, 4
  %t1523 = getelementptr i8, ptr %t1215, i32 %t1522
  store i32 193, ptr %t1523
  %t1524 = mul i32 154, 4
  %t1525 = getelementptr i8, ptr %t1215, i32 %t1524
  store i32 525, ptr %t1525
  %t1526 = mul i32 155, 4
  %t1527 = getelementptr i8, ptr %t1215, i32 %t1526
  store i32 515, ptr %t1527
  %t1528 = mul i32 156, 4
  %t1529 = getelementptr i8, ptr %t1215, i32 %t1528
  store i32 131, ptr %t1529
  %t1530 = mul i32 157, 4
  %t1531 = getelementptr i8, ptr %t1215, i32 %t1530
  store i32 5, ptr %t1531
  %t1532 = mul i32 158, 4
  %t1533 = getelementptr i8, ptr %t1215, i32 %t1532
  store i32 56, ptr %t1533
  %t1534 = mul i32 159, 4
  %t1535 = getelementptr i8, ptr %t1215, i32 %t1534
  store i32 252, ptr %t1535
  %t1536 = mul i32 160, 4
  %t1537 = getelementptr i8, ptr %t1215, i32 %t1536
  store i32 218, ptr %t1537
  %t1538 = mul i32 161, 4
  %t1539 = getelementptr i8, ptr %t1215, i32 %t1538
  store i32 201, ptr %t1539
  %t1540 = mul i32 162, 4
  %t1541 = getelementptr i8, ptr %t1215, i32 %t1540
  store i32 479, ptr %t1541
  %t1542 = mul i32 163, 4
  %t1543 = getelementptr i8, ptr %t1215, i32 %t1542
  store i32 373, ptr %t1543
  %t1544 = mul i32 164, 4
  %t1545 = getelementptr i8, ptr %t1215, i32 %t1544
  store i32 178, ptr %t1545
  %t1546 = mul i32 165, 4
  %t1547 = getelementptr i8, ptr %t1215, i32 %t1546
  store i32 453, ptr %t1547
  %t1548 = mul i32 166, 4
  %t1549 = getelementptr i8, ptr %t1215, i32 %t1548
  store i32 411, ptr %t1549
  %t1550 = mul i32 167, 4
  %t1551 = getelementptr i8, ptr %t1215, i32 %t1550
  store i32 282, ptr %t1551
  %t1552 = mul i32 168, 4
  %t1553 = getelementptr i8, ptr %t1215, i32 %t1552
  store i32 580, ptr %t1553
  %t1554 = mul i32 169, 4
  %t1555 = getelementptr i8, ptr %t1215, i32 %t1554
  store i32 478, ptr %t1555
  %t1556 = mul i32 170, 4
  %t1557 = getelementptr i8, ptr %t1215, i32 %t1556
  store i32 360, ptr %t1557
  %t1558 = mul i32 171, 4
  %t1559 = getelementptr i8, ptr %t1215, i32 %t1558
  store i32 179, ptr %t1559
  %t1560 = mul i32 172, 4
  %t1561 = getelementptr i8, ptr %t1215, i32 %t1560
  store i32 350, ptr %t1561
  %t1562 = mul i32 173, 4
  %t1563 = getelementptr i8, ptr %t1215, i32 %t1562
  store i32 262, ptr %t1563
  %t1564 = mul i32 174, 4
  %t1565 = getelementptr i8, ptr %t1215, i32 %t1564
  store i32 323, ptr %t1565
  %t1566 = mul i32 175, 4
  %t1567 = getelementptr i8, ptr %t1215, i32 %t1566
  store i32 290, ptr %t1567
  %t1568 = mul i32 176, 4
  %t1569 = getelementptr i8, ptr %t1215, i32 %t1568
  store i32 463, ptr %t1569
  %t1570 = mul i32 177, 4
  %t1571 = getelementptr i8, ptr %t1215, i32 %t1570
  store i32 164, ptr %t1571
  %t1572 = mul i32 178, 4
  %t1573 = getelementptr i8, ptr %t1215, i32 %t1572
  store i32 70, ptr %t1573
  %t1574 = mul i32 179, 4
  %t1575 = getelementptr i8, ptr %t1215, i32 %t1574
  store i32 113, ptr %t1575
  %t1576 = mul i32 180, 4
  %t1577 = getelementptr i8, ptr %t1215, i32 %t1576
  store i32 262, ptr %t1577
  %t1578 = mul i32 181, 4
  %t1579 = getelementptr i8, ptr %t1215, i32 %t1578
  store i32 405, ptr %t1579
  %t1580 = mul i32 182, 4
  %t1581 = getelementptr i8, ptr %t1215, i32 %t1580
  store i32 490, ptr %t1581
  %t1582 = mul i32 183, 4
  %t1583 = getelementptr i8, ptr %t1215, i32 %t1582
  store i32 52, ptr %t1583
  %t1584 = mul i32 184, 4
  %t1585 = getelementptr i8, ptr %t1215, i32 %t1584
  store i32 118, ptr %t1585
  %t1586 = mul i32 185, 4
  %t1587 = getelementptr i8, ptr %t1215, i32 %t1586
  store i32 179, ptr %t1587
  %t1588 = mul i32 186, 4
  %t1589 = getelementptr i8, ptr %t1215, i32 %t1588
  store i32 103, ptr %t1589
  %t1590 = mul i32 187, 4
  %t1591 = getelementptr i8, ptr %t1215, i32 %t1590
  store i32 309, ptr %t1591
  %t1592 = mul i32 188, 4
  %t1593 = getelementptr i8, ptr %t1215, i32 %t1592
  store i32 224, ptr %t1593
  %t1594 = mul i32 189, 4
  %t1595 = getelementptr i8, ptr %t1215, i32 %t1594
  store i32 366, ptr %t1595
  %t1596 = mul i32 190, 4
  %t1597 = getelementptr i8, ptr %t1215, i32 %t1596
  store i32 264, ptr %t1597
  %t1598 = mul i32 191, 4
  %t1599 = getelementptr i8, ptr %t1215, i32 %t1598
  store i32 200, ptr %t1599
  %t1600 = mul i32 192, 4
  %t1601 = getelementptr i8, ptr %t1215, i32 %t1600
  store i32 200, ptr %t1601
  %t1602 = mul i32 193, 4
  %t1603 = getelementptr i8, ptr %t1215, i32 %t1602
  store i32 252, ptr %t1603
  %t1604 = mul i32 194, 4
  %t1605 = getelementptr i8, ptr %t1215, i32 %t1604
  store i32 498, ptr %t1605
  %t1606 = mul i32 195, 4
  %t1607 = getelementptr i8, ptr %t1215, i32 %t1606
  store i32 335, ptr %t1607
  %t1608 = mul i32 196, 4
  %t1609 = getelementptr i8, ptr %t1215, i32 %t1608
  store i32 119, ptr %t1609
  %t1610 = mul i32 197, 4
  %t1611 = getelementptr i8, ptr %t1215, i32 %t1610
  store i32 505, ptr %t1611
  %t1612 = mul i32 198, 4
  %t1613 = getelementptr i8, ptr %t1215, i32 %t1612
  store i32 490, ptr %t1613
  %t1614 = mul i32 199, 4
  %t1615 = getelementptr i8, ptr %t1215, i32 %t1614
  store i32 279, ptr %t1615
  %t1616 = mul i32 200, 4
  %t1617 = getelementptr i8, ptr %t1215, i32 %t1616
  store i32 2, ptr %t1617
  %t1618 = mul i32 201, 4
  %t1619 = getelementptr i8, ptr %t1215, i32 %t1618
  store i32 293, ptr %t1619
  %t1620 = mul i32 202, 4
  %t1621 = getelementptr i8, ptr %t1215, i32 %t1620
  store i32 240, ptr %t1621
  %t1622 = mul i32 203, 4
  %t1623 = getelementptr i8, ptr %t1215, i32 %t1622
  store i32 73, ptr %t1623
  %t1624 = mul i32 204, 4
  %t1625 = getelementptr i8, ptr %t1215, i32 %t1624
  store i32 356, ptr %t1625
  %t1626 = mul i32 205, 4
  %t1627 = getelementptr i8, ptr %t1215, i32 %t1626
  store i32 335, ptr %t1627
  %t1628 = mul i32 206, 4
  %t1629 = getelementptr i8, ptr %t1215, i32 %t1628
  store i32 323, ptr %t1629
  %t1630 = mul i32 207, 4
  %t1631 = getelementptr i8, ptr %t1215, i32 %t1630
  store i32 310, ptr %t1631
  %t1632 = mul i32 208, 4
  %t1633 = getelementptr i8, ptr %t1215, i32 %t1632
  store i32 496, ptr %t1633
  %t1634 = mul i32 209, 4
  %t1635 = getelementptr i8, ptr %t1215, i32 %t1634
  store i32 116, ptr %t1635
  %t1636 = mul i32 210, 4
  %t1637 = getelementptr i8, ptr %t1215, i32 %t1636
  store i32 244, ptr %t1637
  %t1638 = mul i32 211, 4
  %t1639 = getelementptr i8, ptr %t1215, i32 %t1638
  store i32 350, ptr %t1639
  %t1640 = mul i32 212, 4
  %t1641 = getelementptr i8, ptr %t1215, i32 %t1640
  store i32 178, ptr %t1641
  %t1642 = mul i32 213, 4
  %t1643 = getelementptr i8, ptr %t1215, i32 %t1642
  store i32 176, ptr %t1643
  %t1644 = mul i32 214, 4
  %t1645 = getelementptr i8, ptr %t1215, i32 %t1644
  store i32 237, ptr %t1645
  %t1646 = mul i32 215, 4
  %t1647 = getelementptr i8, ptr %t1215, i32 %t1646
  store i32 193, ptr %t1647
  %t1648 = mul i32 216, 4
  %t1649 = getelementptr i8, ptr %t1215, i32 %t1648
  store i32 371, ptr %t1649
  %t1650 = mul i32 217, 4
  %t1651 = getelementptr i8, ptr %t1215, i32 %t1650
  store i32 425, ptr %t1651
  %t1652 = mul i32 218, 4
  %t1653 = getelementptr i8, ptr %t1215, i32 %t1652
  store i32 466, ptr %t1653
  %t1654 = mul i32 219, 4
  %t1655 = getelementptr i8, ptr %t1215, i32 %t1654
  store i32 176, ptr %t1655
  %t1656 = mul i32 220, 4
  %t1657 = getelementptr i8, ptr %t1215, i32 %t1656
  store i32 369, ptr %t1657
  %t1658 = mul i32 221, 4
  %t1659 = getelementptr i8, ptr %t1215, i32 %t1658
  store i32 179, ptr %t1659
  %t1660 = mul i32 222, 4
  %t1661 = getelementptr i8, ptr %t1215, i32 %t1660
  store i32 187, ptr %t1661
  %t1662 = mul i32 223, 4
  %t1663 = getelementptr i8, ptr %t1215, i32 %t1662
  store i32 179, ptr %t1663
  %t1664 = mul i32 224, 4
  %t1665 = getelementptr i8, ptr %t1215, i32 %t1664
  store i32 308, ptr %t1665
  %t1666 = mul i32 225, 4
  %t1667 = getelementptr i8, ptr %t1215, i32 %t1666
  store i32 355, ptr %t1667
  %t1668 = mul i32 226, 4
  %t1669 = getelementptr i8, ptr %t1215, i32 %t1668
  store i32 174, ptr %t1669
  %t1670 = mul i32 227, 4
  %t1671 = getelementptr i8, ptr %t1215, i32 %t1670
  store i32 131, ptr %t1671
  %t1672 = mul i32 228, 4
  %t1673 = getelementptr i8, ptr %t1215, i32 %t1672
  store i32 387, ptr %t1673
  %t1674 = mul i32 229, 4
  %t1675 = getelementptr i8, ptr %t1215, i32 %t1674
  store i32 252, ptr %t1675
  %t1676 = mul i32 230, 4
  %t1677 = getelementptr i8, ptr %t1215, i32 %t1676
  store i32 397, ptr %t1677
  %t1678 = mul i32 231, 4
  %t1679 = getelementptr i8, ptr %t1215, i32 %t1678
  store i32 293, ptr %t1679
  %t1680 = mul i32 232, 4
  %t1681 = getelementptr i8, ptr %t1215, i32 %t1680
  store i32 479, ptr %t1681
  %t1682 = mul i32 233, 4
  %t1683 = getelementptr i8, ptr %t1215, i32 %t1682
  store i32 147, ptr %t1683
  %t1684 = mul i32 234, 4
  %t1685 = getelementptr i8, ptr %t1215, i32 %t1684
  store i32 196, ptr %t1685
  %t1686 = mul i32 235, 4
  %t1687 = getelementptr i8, ptr %t1215, i32 %t1686
  store i32 240, ptr %t1687
  %t1688 = mul i32 236, 4
  %t1689 = getelementptr i8, ptr %t1215, i32 %t1688
  store i32 126, ptr %t1689
  %t1690 = mul i32 237, 4
  %t1691 = getelementptr i8, ptr %t1215, i32 %t1690
  store i32 545, ptr %t1691
  %t1692 = mul i32 238, 4
  %t1693 = getelementptr i8, ptr %t1215, i32 %t1692
  store i32 381, ptr %t1693
  %t1694 = mul i32 239, 4
  %t1695 = getelementptr i8, ptr %t1215, i32 %t1694
  store i32 116, ptr %t1695
  %t1696 = mul i32 240, 4
  %t1697 = getelementptr i8, ptr %t1215, i32 %t1696
  store i32 290, ptr %t1697
  %t1698 = mul i32 241, 4
  %t1699 = getelementptr i8, ptr %t1215, i32 %t1698
  store i32 496, ptr %t1699
  %t1700 = mul i32 242, 4
  %t1701 = getelementptr i8, ptr %t1215, i32 %t1700
  store i32 415, ptr %t1701
  %t1702 = mul i32 243, 4
  %t1703 = getelementptr i8, ptr %t1215, i32 %t1702
  store i32 104, ptr %t1703
  %t1704 = mul i32 244, 4
  %t1705 = getelementptr i8, ptr %t1215, i32 %t1704
  store i32 236, ptr %t1705
  %t1706 = mul i32 245, 4
  %t1707 = getelementptr i8, ptr %t1215, i32 %t1706
  store i32 540, ptr %t1707
  %t1708 = mul i32 246, 4
  %t1709 = getelementptr i8, ptr %t1215, i32 %t1708
  store i32 297, ptr %t1709
  %t1710 = mul i32 247, 4
  %t1711 = getelementptr i8, ptr %t1215, i32 %t1710
  store i32 288, ptr %t1711
  %t1712 = mul i32 248, 4
  %t1713 = getelementptr i8, ptr %t1215, i32 %t1712
  store i32 484, ptr %t1713
  %t1714 = mul i32 249, 4
  %t1715 = getelementptr i8, ptr %t1215, i32 %t1714
  store i32 595, ptr %t1715
  %t1716 = mul i32 250, 4
  %t1717 = getelementptr i8, ptr %t1215, i32 %t1716
  store i32 366, ptr %t1717
  %t1718 = mul i32 251, 4
  %t1719 = getelementptr i8, ptr %t1215, i32 %t1718
  store i32 525, ptr %t1719
  %t1720 = mul i32 252, 4
  %t1721 = getelementptr i8, ptr %t1215, i32 %t1720
  store i32 443, ptr %t1721
  %t1722 = mul i32 253, 4
  %t1723 = getelementptr i8, ptr %t1215, i32 %t1722
  store i32 104, ptr %t1723
  %t1724 = mul i32 254, 4
  %t1725 = getelementptr i8, ptr %t1215, i32 %t1724
  store i32 149, ptr %t1725
  %t1726 = mul i32 255, 4
  %t1727 = getelementptr i8, ptr %t1215, i32 %t1726
  store i32 15, ptr %t1727
  %t1728 = mul i32 256, 4
  %t1729 = getelementptr i8, ptr %t1215, i32 %t1728
  store i32 365, ptr %t1729
  %t1730 = mul i32 257, 4
  %t1731 = getelementptr i8, ptr %t1215, i32 %t1730
  store i32 214, ptr %t1731
  %t1732 = mul i32 258, 4
  %t1733 = getelementptr i8, ptr %t1215, i32 %t1732
  store i32 213, ptr %t1733
  %t1734 = mul i32 259, 4
  %t1735 = getelementptr i8, ptr %t1215, i32 %t1734
  store i32 278, ptr %t1735
  %t1736 = mul i32 260, 4
  %t1737 = getelementptr i8, ptr %t1215, i32 %t1736
  store i32 296, ptr %t1737
  %t1738 = mul i32 261, 4
  %t1739 = getelementptr i8, ptr %t1215, i32 %t1738
  store i32 490, ptr %t1739
  %t1740 = mul i32 262, 4
  %t1741 = getelementptr i8, ptr %t1215, i32 %t1740
  store i32 371, ptr %t1741
  %t1742 = mul i32 263, 4
  %t1743 = getelementptr i8, ptr %t1215, i32 %t1742
  store i32 126, ptr %t1743
  %t1744 = mul i32 264, 4
  %t1745 = getelementptr i8, ptr %t1215, i32 %t1744
  store i32 387, ptr %t1745
  %t1746 = mul i32 265, 4
  %t1747 = getelementptr i8, ptr %t1215, i32 %t1746
  store i32 432, ptr %t1747
  %t1748 = mul i32 266, 4
  %t1749 = getelementptr i8, ptr %t1215, i32 %t1748
  store i32 229, ptr %t1749
  %t1750 = mul i32 267, 4
  %t1751 = getelementptr i8, ptr %t1215, i32 %t1750
  store i32 369, ptr %t1751
  %t1752 = mul i32 268, 4
  %t1753 = getelementptr i8, ptr %t1215, i32 %t1752
  store i32 293, ptr %t1753
  %t1754 = mul i32 269, 4
  %t1755 = getelementptr i8, ptr %t1215, i32 %t1754
  store i32 396, ptr %t1755
  %t1756 = mul i32 270, 4
  %t1757 = getelementptr i8, ptr %t1215, i32 %t1756
  store i32 187, ptr %t1757
  %t1758 = mul i32 271, 4
  %t1759 = getelementptr i8, ptr %t1215, i32 %t1758
  store i32 339, ptr %t1759
  %t1760 = mul i32 272, 4
  %t1761 = getelementptr i8, ptr %t1215, i32 %t1760
  store i32 199, ptr %t1761
  %t1762 = mul i32 273, 4
  %t1763 = getelementptr i8, ptr %t1215, i32 %t1762
  store i32 14, ptr %t1763
  %t1764 = mul i32 274, 4
  %t1765 = getelementptr i8, ptr %t1215, i32 %t1764
  store i32 229, ptr %t1765
  %t1766 = mul i32 275, 4
  %t1767 = getelementptr i8, ptr %t1215, i32 %t1766
  store i32 425, ptr %t1767
  %t1768 = mul i32 276, 4
  %t1769 = getelementptr i8, ptr %t1215, i32 %t1768
  store i32 373, ptr %t1769
  %t1770 = mul i32 277, 4
  %t1771 = getelementptr i8, ptr %t1215, i32 %t1770
  store i32 385, ptr %t1771
  %t1772 = mul i32 278, 4
  %t1773 = getelementptr i8, ptr %t1215, i32 %t1772
  store i32 347, ptr %t1773
  %t1774 = mul i32 279, 4
  %t1775 = getelementptr i8, ptr %t1215, i32 %t1774
  store i32 479, ptr %t1775
  %t1776 = mul i32 280, 4
  %t1777 = getelementptr i8, ptr %t1215, i32 %t1776
  store i32 203, ptr %t1777
  %t1778 = mul i32 281, 4
  %t1779 = getelementptr i8, ptr %t1215, i32 %t1778
  store i32 351, ptr %t1779
  %t1780 = mul i32 282, 4
  %t1781 = getelementptr i8, ptr %t1215, i32 %t1780
  store i32 365, ptr %t1781
  %t1782 = mul i32 283, 4
  %t1783 = getelementptr i8, ptr %t1215, i32 %t1782
  store i32 443, ptr %t1783
  %t1784 = mul i32 284, 4
  %t1785 = getelementptr i8, ptr %t1215, i32 %t1784
  store i32 360, ptr %t1785
  %t1786 = mul i32 285, 4
  %t1787 = getelementptr i8, ptr %t1215, i32 %t1786
  store i32 293, ptr %t1787
  %t1788 = mul i32 286, 4
  %t1789 = getelementptr i8, ptr %t1215, i32 %t1788
  store i32 565, ptr %t1789
  %t1790 = mul i32 287, 4
  %t1791 = getelementptr i8, ptr %t1215, i32 %t1790
  store i32 463, ptr %t1791
  %t1792 = mul i32 288, 4
  %t1793 = getelementptr i8, ptr %t1215, i32 %t1792
  store i32 389, ptr %t1793
  %t1794 = mul i32 289, 4
  %t1795 = getelementptr i8, ptr %t1215, i32 %t1794
  store i32 73, ptr %t1795
  %t1796 = mul i32 290, 4
  %t1797 = getelementptr i8, ptr %t1215, i32 %t1796
  store i32 68, ptr %t1797
  %t1798 = mul i32 291, 4
  %t1799 = getelementptr i8, ptr %t1215, i32 %t1798
  store i32 329, ptr %t1799
  %t1800 = mul i32 292, 4
  %t1801 = getelementptr i8, ptr %t1215, i32 %t1800
  store i32 443, ptr %t1801
  %t1802 = mul i32 293, 4
  %t1803 = getelementptr i8, ptr %t1215, i32 %t1802
  store i32 294, ptr %t1803
  %t1804 = mul i32 294, 4
  %t1805 = getelementptr i8, ptr %t1215, i32 %t1804
  store i32 348, ptr %t1805
  %t1806 = mul i32 295, 4
  %t1807 = getelementptr i8, ptr %t1215, i32 %t1806
  store i32 27, ptr %t1807
  %t1808 = mul i32 296, 4
  %t1809 = getelementptr i8, ptr %t1215, i32 %t1808
  store i32 476, ptr %t1809
  %t1810 = mul i32 297, 4
  %t1811 = getelementptr i8, ptr %t1215, i32 %t1810
  store i32 21, ptr %t1811
  %t1812 = mul i32 298, 4
  %t1813 = getelementptr i8, ptr %t1215, i32 %t1812
  store i32 293, ptr %t1813
  %t1814 = mul i32 299, 4
  %t1815 = getelementptr i8, ptr %t1215, i32 %t1814
  store i32 229, ptr %t1815
  %a1.slot1816 = alloca ptr
  %a1.owned1816 = alloca i1
  store ptr %t1212, ptr %a1.slot1816
  store i1 true, ptr %a1.owned1816
  %t1817 = call ptr @malloc(i64 32)
  %t1818 = icmp ne ptr %t1817, null
  br i1 %t1818, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t1819 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1819)
  unreachable
alloc.ok3:
  store i64 6, ptr %t1817
  %t1820 = getelementptr inbounds i8, ptr %t1817, i64 8
  %t1821 = mul i32 0, 4
  %t1822 = getelementptr i8, ptr %t1820, i32 %t1821
  store i32 44, ptr %t1822
  %t1823 = mul i32 1, 4
  %t1824 = getelementptr i8, ptr %t1820, i32 %t1823
  store i32 46, ptr %t1824
  %t1825 = mul i32 2, 4
  %t1826 = getelementptr i8, ptr %t1820, i32 %t1825
  store i32 46, ptr %t1826
  %t1827 = mul i32 3, 4
  %t1828 = getelementptr i8, ptr %t1820, i32 %t1827
  store i32 47, ptr %t1828
  %t1829 = mul i32 4, 4
  %t1830 = getelementptr i8, ptr %t1820, i32 %t1829
  store i32 45, ptr %t1830
  %t1831 = mul i32 5, 4
  %t1832 = getelementptr i8, ptr %t1820, i32 %t1831
  store i32 45, ptr %t1832
  %ck_len.slot1833 = alloca ptr
  %ck_len.owned1833 = alloca i1
  store ptr %t1817, ptr %ck_len.slot1833
  store i1 true, ptr %ck_len.owned1833
  %ck.slot1834 = alloca i32
  store i32 0, ptr %ck.slot1834
  %i.slot1835 = alloca i32
  store i32 0, ptr %i.slot1835
  br label %while.cond4
while.cond4:
  %t1836 = load i32, ptr %i.slot1835
  %t1837 = icmp slt i32 %t1836, 300
  br i1 %t1837, label %while.body4, label %while.end4
while.body4:
  %t1838 = load i32, ptr %i.slot1835
  %t1839 = icmp sgt i32 %t1838, 0
  br i1 %t1839, label %and.rhs6, label %and.short6
and.short6:
  br label %and.end6
and.rhs6:
  %t1840 = load i32, ptr %i.slot1835
  %t1842 = icmp ne i32 50, 0
  br i1 %t1842, label %integer.divisor.ok7, label %integer.divisor.fail7
integer.divisor.fail7:
  %t1843 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1843)
  unreachable
integer.divisor.ok7:
  %t1844 = icmp eq i32 %t1840, -2147483648
  %t1845 = icmp eq i32 50, -1
  %t1846 = and i1 %t1844, %t1845
  %t1847 = xor i1 %t1846, true
  br i1 %t1847, label %integer.overflow.ok8, label %integer.overflow.fail8
integer.overflow.fail8:
  %t1848 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1848)
  unreachable
integer.overflow.ok8:
  %t1841 = srem i32 %t1840, 50
  %t1849 = icmp eq i32 %t1841, 0
  br label %and.rhs.join6
and.rhs.join6:
  br label %and.end6
and.end6:
  %t1850 = phi i1 [ false, %and.short6 ], [ %t1849, %and.rhs.join6 ]
  br i1 %t1850, label %if.then5, label %if.else5
if.then5:
  %t1851 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t1852 = call i32 @dictionary_len$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1851)
  %t1853 = load ptr, ptr %ck_len.slot1833
  %t1854 = load i32, ptr %ck.slot1834
  %t1855 = load i64, ptr %t1853
  %t1856 = zext i32 %t1854 to i64
  %t1857 = icmp ult i64 %t1856, %t1855
  br i1 %t1857, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t1858 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1858)
  unreachable
bounds.ok10:
  %t1859 = getelementptr inbounds i8, ptr %t1853, i64 8
  %t1860 = mul i32 %t1854, 4
  %t1861 = getelementptr i8, ptr %t1859, i32 %t1860
  %t1862 = load i32, ptr %t1861
  %t1863 = icmp ne i32 %t1852, %t1862
  br i1 %t1863, label %if.then9, label %if.else9
if.then9:
  %t1864 = getelementptr inbounds { i32, [46 x i8] }, ptr @.str.7, i32 0, i32 1
  %t1865 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1865, ptr %t1864)
  %t1866 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1866)
  call i32 @putchar(i32 10)
  %t1867 = load i32, ptr %ck.slot1834
  %t1868 = add i32 10, %t1867
  %t1869 = load i1, ptr %ck_len.owned1833
  br i1 %t1869, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t1870 = load ptr, ptr %ck_len.slot1833
  %t1871 = load i64, ptr %t1870
  call void @free(ptr %t1870)
  br label %drop.local.end11
drop.local.end11:
  %t1872 = load i1, ptr %a0.owned1211
  br i1 %t1872, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t1873 = load ptr, ptr %a0.slot1211
  %t1874 = load i64, ptr %t1873
  call void @free(ptr %t1873)
  br label %drop.local.end12
drop.local.end12:
  %t1875 = load i1, ptr %a1.owned1816
  br i1 %t1875, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t1876 = load ptr, ptr %a1.slot1816
  %t1877 = load i64, ptr %t1876
  call void @free(ptr %t1876)
  br label %drop.local.end13
drop.local.end13:
  %t1878 = load i1, ptr %ops.owned606
  br i1 %t1878, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t1879 = load ptr, ptr %ops.slot606
  %t1880 = load i64, ptr %t1879
  call void @free(ptr %t1879)
  br label %drop.local.end14
drop.local.end14:
  %t1881 = load i1, ptr %d.owned1
  br i1 %t1881, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t1882 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1882)
  br label %drop.local.end15
drop.local.end15:
  ret i32 %t1868
if.else9:
  br label %if.end9
if.end9:
  %t1883 = load i32, ptr %ck.slot1834
  %t1884 = add i32 %t1883, 1
  store i32 %t1884, ptr %ck.slot1834
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t1885 = load ptr, ptr %ops.slot606
  %t1886 = load i32, ptr %i.slot1835
  %t1887 = load i64, ptr %t1885
  %t1888 = zext i32 %t1886 to i64
  %t1889 = icmp ult i64 %t1888, %t1887
  br i1 %t1889, label %bounds.ok16, label %bounds.fail16
bounds.fail16:
  %t1890 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1890)
  unreachable
bounds.ok16:
  %t1891 = getelementptr inbounds i8, ptr %t1885, i64 8
  %t1892 = mul i32 %t1886, 4
  %t1893 = getelementptr i8, ptr %t1891, i32 %t1892
  %t1894 = load i32, ptr %t1893
  %op.slot1895 = alloca i32
  store i32 %t1894, ptr %op.slot1895
  %t1896 = load i32, ptr %op.slot1895
  %t1897 = icmp eq i32 %t1896, 0
  br i1 %t1897, label %or.short18, label %or.rhs18
or.short18:
  br label %or.end18
or.rhs18:
  %t1898 = load i32, ptr %op.slot1895
  %t1899 = icmp eq i32 %t1898, 1
  br label %or.rhs.join18
or.rhs.join18:
  br label %or.end18
or.end18:
  %t1900 = phi i1 [ true, %or.short18 ], [ %t1899, %or.rhs.join18 ]
  br i1 %t1900, label %if.then17, label %if.else17
if.then17:
  %t1901 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t1902 = load ptr, ptr %a0.slot1211
  %t1903 = load i32, ptr %i.slot1835
  %t1904 = load i64, ptr %t1902
  %t1905 = zext i32 %t1903 to i64
  %t1906 = icmp ult i64 %t1905, %t1904
  br i1 %t1906, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t1907 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1907)
  unreachable
bounds.ok19:
  %t1908 = getelementptr inbounds i8, ptr %t1902, i64 8
  %t1909 = mul i32 %t1903, 4
  %t1910 = getelementptr i8, ptr %t1908, i32 %t1909
  %t1911 = load i32, ptr %t1910
  %t1912 = load ptr, ptr %a1.slot1816
  %t1913 = load i32, ptr %i.slot1835
  %t1914 = load i64, ptr %t1912
  %t1915 = zext i32 %t1913 to i64
  %t1916 = icmp ult i64 %t1915, %t1914
  br i1 %t1916, label %bounds.ok20, label %bounds.fail20
bounds.fail20:
  %t1917 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1917)
  unreachable
bounds.ok20:
  %t1918 = getelementptr inbounds i8, ptr %t1912, i64 8
  %t1919 = mul i32 %t1913, 4
  %t1920 = getelementptr i8, ptr %t1918, i32 %t1919
  %t1921 = load i32, ptr %t1920
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1901, i32 %t1911, i32 %t1921)
  br label %if.end17
if.else17:
  %t1922 = load i32, ptr %op.slot1895
  %t1923 = icmp eq i32 %t1922, 2
  br i1 %t1923, label %if.then21, label %if.else21
if.then21:
  %t1924 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t1925 = load ptr, ptr %a0.slot1211
  %t1926 = load i32, ptr %i.slot1835
  %t1927 = load i64, ptr %t1925
  %t1928 = zext i32 %t1926 to i64
  %t1929 = icmp ult i64 %t1928, %t1927
  br i1 %t1929, label %bounds.ok22, label %bounds.fail22
bounds.fail22:
  %t1930 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1930)
  unreachable
bounds.ok22:
  %t1931 = getelementptr inbounds i8, ptr %t1925, i64 8
  %t1932 = mul i32 %t1926, 4
  %t1933 = getelementptr i8, ptr %t1931, i32 %t1932
  %t1934 = load i32, ptr %t1933
  %t1935 = call i32 @dictionary_remove$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1924, i32 %t1934)
  %removed.slot1936 = alloca i32
  store i32 %t1935, ptr %removed.slot1936
  %t1937 = load i32, ptr %removed.slot1936
  %t1938 = load ptr, ptr %a1.slot1816
  %t1939 = load i32, ptr %i.slot1835
  %t1940 = load i64, ptr %t1938
  %t1941 = zext i32 %t1939 to i64
  %t1942 = icmp ult i64 %t1941, %t1940
  br i1 %t1942, label %bounds.ok24, label %bounds.fail24
bounds.fail24:
  %t1943 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1943)
  unreachable
bounds.ok24:
  %t1944 = getelementptr inbounds i8, ptr %t1938, i64 8
  %t1945 = mul i32 %t1939, 4
  %t1946 = getelementptr i8, ptr %t1944, i32 %t1945
  %t1947 = load i32, ptr %t1946
  %t1948 = icmp ne i32 %t1937, %t1947
  br i1 %t1948, label %if.then23, label %if.else23
if.then23:
  %t1949 = getelementptr inbounds { i32, [44 x i8] }, ptr @.str.13, i32 0, i32 1
  %t1950 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1950, ptr %t1949)
  %t1951 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1951)
  call i32 @putchar(i32 10)
  %t1952 = load i1, ptr %ck_len.owned1833
  br i1 %t1952, label %drop.local.body25, label %drop.local.end25
drop.local.body25:
  %t1953 = load ptr, ptr %ck_len.slot1833
  %t1954 = load i64, ptr %t1953
  call void @free(ptr %t1953)
  br label %drop.local.end25
drop.local.end25:
  %t1955 = load i1, ptr %a0.owned1211
  br i1 %t1955, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t1956 = load ptr, ptr %a0.slot1211
  %t1957 = load i64, ptr %t1956
  call void @free(ptr %t1956)
  br label %drop.local.end26
drop.local.end26:
  %t1958 = load i1, ptr %a1.owned1816
  br i1 %t1958, label %drop.local.body27, label %drop.local.end27
drop.local.body27:
  %t1959 = load ptr, ptr %a1.slot1816
  %t1960 = load i64, ptr %t1959
  call void @free(ptr %t1959)
  br label %drop.local.end27
drop.local.end27:
  %t1961 = load i1, ptr %ops.owned606
  br i1 %t1961, label %drop.local.body28, label %drop.local.end28
drop.local.body28:
  %t1962 = load ptr, ptr %ops.slot606
  %t1963 = load i64, ptr %t1962
  call void @free(ptr %t1962)
  br label %drop.local.end28
drop.local.end28:
  %t1964 = load i1, ptr %d.owned1
  br i1 %t1964, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t1965 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1965)
  br label %drop.local.end29
drop.local.end29:
  ret i32 30
if.else23:
  br label %if.end23
if.end23:
  br label %if.end21
if.else21:
  %t1966 = load i32, ptr %op.slot1895
  %t1967 = icmp eq i32 %t1966, 3
  br i1 %t1967, label %if.then30, label %if.else30
if.then30:
  %t1968 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t1969 = load ptr, ptr %a0.slot1211
  %t1970 = load i32, ptr %i.slot1835
  %t1971 = load i64, ptr %t1969
  %t1972 = zext i32 %t1970 to i64
  %t1973 = icmp ult i64 %t1972, %t1971
  br i1 %t1973, label %bounds.ok32, label %bounds.fail32
bounds.fail32:
  %t1974 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1974)
  unreachable
bounds.ok32:
  %t1975 = getelementptr inbounds i8, ptr %t1969, i64 8
  %t1976 = mul i32 %t1970, 4
  %t1977 = getelementptr i8, ptr %t1975, i32 %t1976
  %t1978 = load i32, ptr %t1977
  %t1979 = call i32 @dictionary_get$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t1968, i32 %t1978)
  %t1980 = load ptr, ptr %a1.slot1816
  %t1981 = load i32, ptr %i.slot1835
  %t1982 = load i64, ptr %t1980
  %t1983 = zext i32 %t1981 to i64
  %t1984 = icmp ult i64 %t1983, %t1982
  br i1 %t1984, label %bounds.ok33, label %bounds.fail33
bounds.fail33:
  %t1985 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1985)
  unreachable
bounds.ok33:
  %t1986 = getelementptr inbounds i8, ptr %t1980, i64 8
  %t1987 = mul i32 %t1981, 4
  %t1988 = getelementptr i8, ptr %t1986, i32 %t1987
  %t1989 = load i32, ptr %t1988
  %t1990 = icmp ne i32 %t1979, %t1989
  br i1 %t1990, label %if.then31, label %if.else31
if.then31:
  %t1991 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.16, i32 0, i32 1
  %t1992 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1992, ptr %t1991)
  %t1993 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1993)
  call i32 @putchar(i32 10)
  %t1994 = load i1, ptr %ck_len.owned1833
  br i1 %t1994, label %drop.local.body34, label %drop.local.end34
drop.local.body34:
  %t1995 = load ptr, ptr %ck_len.slot1833
  %t1996 = load i64, ptr %t1995
  call void @free(ptr %t1995)
  br label %drop.local.end34
drop.local.end34:
  %t1997 = load i1, ptr %a0.owned1211
  br i1 %t1997, label %drop.local.body35, label %drop.local.end35
drop.local.body35:
  %t1998 = load ptr, ptr %a0.slot1211
  %t1999 = load i64, ptr %t1998
  call void @free(ptr %t1998)
  br label %drop.local.end35
drop.local.end35:
  %t2000 = load i1, ptr %a1.owned1816
  br i1 %t2000, label %drop.local.body36, label %drop.local.end36
drop.local.body36:
  %t2001 = load ptr, ptr %a1.slot1816
  %t2002 = load i64, ptr %t2001
  call void @free(ptr %t2001)
  br label %drop.local.end36
drop.local.end36:
  %t2003 = load i1, ptr %ops.owned606
  br i1 %t2003, label %drop.local.body37, label %drop.local.end37
drop.local.body37:
  %t2004 = load ptr, ptr %ops.slot606
  %t2005 = load i64, ptr %t2004
  call void @free(ptr %t2004)
  br label %drop.local.end37
drop.local.end37:
  %t2006 = load i1, ptr %d.owned1
  br i1 %t2006, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t2007 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2007)
  br label %drop.local.end38
drop.local.end38:
  ret i32 40
if.else31:
  br label %if.end31
if.end31:
  br label %if.end30
if.else30:
  %t2008 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t2009 = call %dictionary$s.i32$s.i32$tag.bst @__noria_dictionary_clone$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2008)
  %copy.slot2010 = alloca %dictionary$s.i32$s.i32$tag.bst
  %copy.owned2010 = alloca i1
  store %dictionary$s.i32$s.i32$tag.bst %t2009, ptr %copy.slot2010
  store i1 true, ptr %copy.owned2010
  %t2011 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot2010
  %t2012 = load ptr, ptr %a0.slot1211
  %t2013 = load i32, ptr %i.slot1835
  %t2014 = load i64, ptr %t2012
  %t2015 = zext i32 %t2013 to i64
  %t2016 = icmp ult i64 %t2015, %t2014
  br i1 %t2016, label %bounds.ok39, label %bounds.fail39
bounds.fail39:
  %t2017 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2017)
  unreachable
bounds.ok39:
  %t2018 = getelementptr inbounds i8, ptr %t2012, i64 8
  %t2019 = mul i32 %t2013, 4
  %t2020 = getelementptr i8, ptr %t2018, i32 %t2019
  %t2021 = load i32, ptr %t2020
  %t2022 = load ptr, ptr %a1.slot1816
  %t2023 = load i32, ptr %i.slot1835
  %t2024 = load i64, ptr %t2022
  %t2025 = zext i32 %t2023 to i64
  %t2026 = icmp ult i64 %t2025, %t2024
  br i1 %t2026, label %bounds.ok40, label %bounds.fail40
bounds.fail40:
  %t2027 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2027)
  unreachable
bounds.ok40:
  %t2028 = getelementptr inbounds i8, ptr %t2022, i64 8
  %t2029 = mul i32 %t2023, 4
  %t2030 = getelementptr i8, ptr %t2028, i32 %t2029
  %t2031 = load i32, ptr %t2030
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2011, i32 %t2021, i32 %t2031)
  %t2032 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t2033 = load ptr, ptr %a0.slot1211
  %t2034 = load i32, ptr %i.slot1835
  %t2035 = load i64, ptr %t2033
  %t2036 = zext i32 %t2034 to i64
  %t2037 = icmp ult i64 %t2036, %t2035
  br i1 %t2037, label %bounds.ok42, label %bounds.fail42
bounds.fail42:
  %t2038 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2038)
  unreachable
bounds.ok42:
  %t2039 = getelementptr inbounds i8, ptr %t2033, i64 8
  %t2040 = mul i32 %t2034, 4
  %t2041 = getelementptr i8, ptr %t2039, i32 %t2040
  %t2042 = load i32, ptr %t2041
  %t2043 = call i1 @dictionary_contains$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2032, i32 %t2042)
  br i1 %t2043, label %if.then41, label %if.else41
if.then41:
  %t2044 = getelementptr inbounds { i32, [45 x i8] }, ptr @.str.20, i32 0, i32 1
  %t2045 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2045, ptr %t2044)
  %t2046 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t2046)
  call i32 @putchar(i32 10)
  %t2047 = load i1, ptr %copy.owned2010
  br i1 %t2047, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t2048 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2048)
  br label %drop.local.end43
drop.local.end43:
  %t2049 = load i1, ptr %ck_len.owned1833
  br i1 %t2049, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t2050 = load ptr, ptr %ck_len.slot1833
  %t2051 = load i64, ptr %t2050
  call void @free(ptr %t2050)
  br label %drop.local.end44
drop.local.end44:
  %t2052 = load i1, ptr %a0.owned1211
  br i1 %t2052, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t2053 = load ptr, ptr %a0.slot1211
  %t2054 = load i64, ptr %t2053
  call void @free(ptr %t2053)
  br label %drop.local.end45
drop.local.end45:
  %t2055 = load i1, ptr %a1.owned1816
  br i1 %t2055, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t2056 = load ptr, ptr %a1.slot1816
  %t2057 = load i64, ptr %t2056
  call void @free(ptr %t2056)
  br label %drop.local.end46
drop.local.end46:
  %t2058 = load i1, ptr %ops.owned606
  br i1 %t2058, label %drop.local.body47, label %drop.local.end47
drop.local.body47:
  %t2059 = load ptr, ptr %ops.slot606
  %t2060 = load i64, ptr %t2059
  call void @free(ptr %t2059)
  br label %drop.local.end47
drop.local.end47:
  %t2061 = load i1, ptr %d.owned1
  br i1 %t2061, label %drop.local.body48, label %drop.local.end48
drop.local.body48:
  %t2062 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2062)
  br label %drop.local.end48
drop.local.end48:
  ret i32 50
if.else41:
  br label %if.end41
if.end41:
  %t2063 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot2010
  %t2064 = load ptr, ptr %a0.slot1211
  %t2065 = load i32, ptr %i.slot1835
  %t2066 = load i64, ptr %t2064
  %t2067 = zext i32 %t2065 to i64
  %t2068 = icmp ult i64 %t2067, %t2066
  br i1 %t2068, label %bounds.ok50, label %bounds.fail50
bounds.fail50:
  %t2069 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2069)
  unreachable
bounds.ok50:
  %t2070 = getelementptr inbounds i8, ptr %t2064, i64 8
  %t2071 = mul i32 %t2065, 4
  %t2072 = getelementptr i8, ptr %t2070, i32 %t2071
  %t2073 = load i32, ptr %t2072
  %t2074 = call i1 @dictionary_contains$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2063, i32 %t2073)
  %t2075 = xor i1 %t2074, true
  br i1 %t2075, label %if.then49, label %if.else49
if.then49:
  %t2076 = getelementptr inbounds { i32, [40 x i8] }, ptr @.str.22, i32 0, i32 1
  %t2077 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2077, ptr %t2076)
  %t2078 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t2078)
  call i32 @putchar(i32 10)
  %t2079 = load i1, ptr %copy.owned2010
  br i1 %t2079, label %drop.local.body51, label %drop.local.end51
drop.local.body51:
  %t2080 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2080)
  br label %drop.local.end51
drop.local.end51:
  %t2081 = load i1, ptr %ck_len.owned1833
  br i1 %t2081, label %drop.local.body52, label %drop.local.end52
drop.local.body52:
  %t2082 = load ptr, ptr %ck_len.slot1833
  %t2083 = load i64, ptr %t2082
  call void @free(ptr %t2082)
  br label %drop.local.end52
drop.local.end52:
  %t2084 = load i1, ptr %a0.owned1211
  br i1 %t2084, label %drop.local.body53, label %drop.local.end53
drop.local.body53:
  %t2085 = load ptr, ptr %a0.slot1211
  %t2086 = load i64, ptr %t2085
  call void @free(ptr %t2085)
  br label %drop.local.end53
drop.local.end53:
  %t2087 = load i1, ptr %a1.owned1816
  br i1 %t2087, label %drop.local.body54, label %drop.local.end54
drop.local.body54:
  %t2088 = load ptr, ptr %a1.slot1816
  %t2089 = load i64, ptr %t2088
  call void @free(ptr %t2088)
  br label %drop.local.end54
drop.local.end54:
  %t2090 = load i1, ptr %ops.owned606
  br i1 %t2090, label %drop.local.body55, label %drop.local.end55
drop.local.body55:
  %t2091 = load ptr, ptr %ops.slot606
  %t2092 = load i64, ptr %t2091
  call void @free(ptr %t2091)
  br label %drop.local.end55
drop.local.end55:
  %t2093 = load i1, ptr %d.owned1
  br i1 %t2093, label %drop.local.body56, label %drop.local.end56
drop.local.body56:
  %t2094 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2094)
  br label %drop.local.end56
drop.local.end56:
  ret i32 51
if.else49:
  br label %if.end49
if.end49:
  %t2095 = load i1, ptr %copy.owned2010
  br i1 %t2095, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t2096 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2096)
  br label %drop.local.end57
drop.local.end57:
  br label %if.end30
if.end30:
  br label %if.end21
if.end21:
  br label %if.end17
if.end17:
  %t2097 = load i32, ptr %i.slot1835
  %t2098 = add i32 %t2097, 1
  store i32 %t2098, ptr %i.slot1835
  br label %while.cond4
while.end4:
  %t2099 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t2100 = call i32 @dictionary_len$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2099)
  %t2101 = load ptr, ptr %ck_len.slot1833
  %t2102 = load i32, ptr %ck.slot1834
  %t2103 = load i64, ptr %t2101
  %t2104 = zext i32 %t2102 to i64
  %t2105 = icmp ult i64 %t2104, %t2103
  br i1 %t2105, label %bounds.ok59, label %bounds.fail59
bounds.fail59:
  %t2106 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.23, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2106)
  unreachable
bounds.ok59:
  %t2107 = getelementptr inbounds i8, ptr %t2101, i64 8
  %t2108 = mul i32 %t2102, 4
  %t2109 = getelementptr i8, ptr %t2107, i32 %t2108
  %t2110 = load i32, ptr %t2109
  %t2111 = icmp ne i32 %t2100, %t2110
  br i1 %t2111, label %if.then58, label %if.else58
if.then58:
  %t2112 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.24, i32 0, i32 1
  %t2113 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2113, ptr %t2112)
  call i32 @putchar(i32 10)
  %t2114 = load i1, ptr %ck_len.owned1833
  br i1 %t2114, label %drop.local.body60, label %drop.local.end60
drop.local.body60:
  %t2115 = load ptr, ptr %ck_len.slot1833
  %t2116 = load i64, ptr %t2115
  call void @free(ptr %t2115)
  br label %drop.local.end60
drop.local.end60:
  %t2117 = load i1, ptr %a0.owned1211
  br i1 %t2117, label %drop.local.body61, label %drop.local.end61
drop.local.body61:
  %t2118 = load ptr, ptr %a0.slot1211
  %t2119 = load i64, ptr %t2118
  call void @free(ptr %t2118)
  br label %drop.local.end61
drop.local.end61:
  %t2120 = load i1, ptr %a1.owned1816
  br i1 %t2120, label %drop.local.body62, label %drop.local.end62
drop.local.body62:
  %t2121 = load ptr, ptr %a1.slot1816
  %t2122 = load i64, ptr %t2121
  call void @free(ptr %t2121)
  br label %drop.local.end62
drop.local.end62:
  %t2123 = load i1, ptr %ops.owned606
  br i1 %t2123, label %drop.local.body63, label %drop.local.end63
drop.local.body63:
  %t2124 = load ptr, ptr %ops.slot606
  %t2125 = load i64, ptr %t2124
  call void @free(ptr %t2124)
  br label %drop.local.end63
drop.local.end63:
  %t2126 = load i1, ptr %d.owned1
  br i1 %t2126, label %drop.local.body64, label %drop.local.end64
drop.local.body64:
  %t2127 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2127)
  br label %drop.local.end64
drop.local.end64:
  ret i32 60
if.else58:
  br label %if.end58
if.end58:
  %t2128 = load i1, ptr %ck_len.owned1833
  br i1 %t2128, label %drop.local.body65, label %drop.local.end65
drop.local.body65:
  %t2129 = load ptr, ptr %ck_len.slot1833
  %t2130 = load i64, ptr %t2129
  call void @free(ptr %t2129)
  br label %drop.local.end65
drop.local.end65:
  %t2131 = load i1, ptr %a0.owned1211
  br i1 %t2131, label %drop.local.body66, label %drop.local.end66
drop.local.body66:
  %t2132 = load ptr, ptr %a0.slot1211
  %t2133 = load i64, ptr %t2132
  call void @free(ptr %t2132)
  br label %drop.local.end66
drop.local.end66:
  %t2134 = load i1, ptr %a1.owned1816
  br i1 %t2134, label %drop.local.body67, label %drop.local.end67
drop.local.body67:
  %t2135 = load ptr, ptr %a1.slot1816
  %t2136 = load i64, ptr %t2135
  call void @free(ptr %t2135)
  br label %drop.local.end67
drop.local.end67:
  %t2137 = load i1, ptr %ops.owned606
  br i1 %t2137, label %drop.local.body68, label %drop.local.end68
drop.local.body68:
  %t2138 = load ptr, ptr %ops.slot606
  %t2139 = load i64, ptr %t2138
  call void @free(ptr %t2138)
  br label %drop.local.end68
drop.local.end68:
  %t2140 = load i1, ptr %d.owned1
  br i1 %t2140, label %drop.local.body69, label %drop.local.end69
drop.local.body69:
  %t2141 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2141)
  br label %drop.local.end69
drop.local.end69:
  ret i32 0
}

define i32 @run_flat_map() {
entry:
  %t0 = call %dictionary$s.i32$s.i32$tag.flat_map @dictionary_new$s.i32$s.i32$tag.flat_map(i32 0, i32 0)
  %d.slot1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %d.owned1 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %d.slot1
  store i1 true, ptr %d.owned1
  %t2 = call ptr @malloc(i64 1208)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.25, i32 0, i32 1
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
  store i32 2, ptr %t21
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
  store i32 2, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 2, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 2, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 2, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 2, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 2, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 2, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 2, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 2, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 2, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 2, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 2, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 2, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 2, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 2, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 2, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 2, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 2, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 2, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 2, ptr %t141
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
  store i32 4, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 4, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 4, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 4, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 1, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 2, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 2, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 4, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 1, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 0, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 1, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 0, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 4, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 1, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 2, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 0, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 4, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 3, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 2, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 2, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 3, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 0, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 1, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 4, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 3, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 0, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 1, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 2, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 2, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 3, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 1, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 1, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 0, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 3, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 0, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 1, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 1, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 3, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 1, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 1, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 2, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 2, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 0, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 0, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 3, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 0, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 4, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 1, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 1, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 0, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 4, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 1, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 1, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 2, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 2, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 1, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 0, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 2, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 1, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 0, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 2, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 3, ptr %t305
  %t306 = mul i32 150, 4
  %t307 = getelementptr i8, ptr %t5, i32 %t306
  store i32 1, ptr %t307
  %t308 = mul i32 151, 4
  %t309 = getelementptr i8, ptr %t5, i32 %t308
  store i32 1, ptr %t309
  %t310 = mul i32 152, 4
  %t311 = getelementptr i8, ptr %t5, i32 %t310
  store i32 2, ptr %t311
  %t312 = mul i32 153, 4
  %t313 = getelementptr i8, ptr %t5, i32 %t312
  store i32 1, ptr %t313
  %t314 = mul i32 154, 4
  %t315 = getelementptr i8, ptr %t5, i32 %t314
  store i32 3, ptr %t315
  %t316 = mul i32 155, 4
  %t317 = getelementptr i8, ptr %t5, i32 %t316
  store i32 2, ptr %t317
  %t318 = mul i32 156, 4
  %t319 = getelementptr i8, ptr %t5, i32 %t318
  store i32 0, ptr %t319
  %t320 = mul i32 157, 4
  %t321 = getelementptr i8, ptr %t5, i32 %t320
  store i32 2, ptr %t321
  %t322 = mul i32 158, 4
  %t323 = getelementptr i8, ptr %t5, i32 %t322
  store i32 4, ptr %t323
  %t324 = mul i32 159, 4
  %t325 = getelementptr i8, ptr %t5, i32 %t324
  store i32 3, ptr %t325
  %t326 = mul i32 160, 4
  %t327 = getelementptr i8, ptr %t5, i32 %t326
  store i32 4, ptr %t327
  %t328 = mul i32 161, 4
  %t329 = getelementptr i8, ptr %t5, i32 %t328
  store i32 0, ptr %t329
  %t330 = mul i32 162, 4
  %t331 = getelementptr i8, ptr %t5, i32 %t330
  store i32 1, ptr %t331
  %t332 = mul i32 163, 4
  %t333 = getelementptr i8, ptr %t5, i32 %t332
  store i32 0, ptr %t333
  %t334 = mul i32 164, 4
  %t335 = getelementptr i8, ptr %t5, i32 %t334
  store i32 3, ptr %t335
  %t336 = mul i32 165, 4
  %t337 = getelementptr i8, ptr %t5, i32 %t336
  store i32 4, ptr %t337
  %t338 = mul i32 166, 4
  %t339 = getelementptr i8, ptr %t5, i32 %t338
  store i32 3, ptr %t339
  %t340 = mul i32 167, 4
  %t341 = getelementptr i8, ptr %t5, i32 %t340
  store i32 2, ptr %t341
  %t342 = mul i32 168, 4
  %t343 = getelementptr i8, ptr %t5, i32 %t342
  store i32 2, ptr %t343
  %t344 = mul i32 169, 4
  %t345 = getelementptr i8, ptr %t5, i32 %t344
  store i32 4, ptr %t345
  %t346 = mul i32 170, 4
  %t347 = getelementptr i8, ptr %t5, i32 %t346
  store i32 3, ptr %t347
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
  store i32 4, ptr %t355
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
  store i32 2, ptr %t363
  %t364 = mul i32 179, 4
  %t365 = getelementptr i8, ptr %t5, i32 %t364
  store i32 4, ptr %t365
  %t366 = mul i32 180, 4
  %t367 = getelementptr i8, ptr %t5, i32 %t366
  store i32 3, ptr %t367
  %t368 = mul i32 181, 4
  %t369 = getelementptr i8, ptr %t5, i32 %t368
  store i32 4, ptr %t369
  %t370 = mul i32 182, 4
  %t371 = getelementptr i8, ptr %t5, i32 %t370
  store i32 1, ptr %t371
  %t372 = mul i32 183, 4
  %t373 = getelementptr i8, ptr %t5, i32 %t372
  store i32 2, ptr %t373
  %t374 = mul i32 184, 4
  %t375 = getelementptr i8, ptr %t5, i32 %t374
  store i32 2, ptr %t375
  %t376 = mul i32 185, 4
  %t377 = getelementptr i8, ptr %t5, i32 %t376
  store i32 3, ptr %t377
  %t378 = mul i32 186, 4
  %t379 = getelementptr i8, ptr %t5, i32 %t378
  store i32 4, ptr %t379
  %t380 = mul i32 187, 4
  %t381 = getelementptr i8, ptr %t5, i32 %t380
  store i32 4, ptr %t381
  %t382 = mul i32 188, 4
  %t383 = getelementptr i8, ptr %t5, i32 %t382
  store i32 2, ptr %t383
  %t384 = mul i32 189, 4
  %t385 = getelementptr i8, ptr %t5, i32 %t384
  store i32 4, ptr %t385
  %t386 = mul i32 190, 4
  %t387 = getelementptr i8, ptr %t5, i32 %t386
  store i32 0, ptr %t387
  %t388 = mul i32 191, 4
  %t389 = getelementptr i8, ptr %t5, i32 %t388
  store i32 1, ptr %t389
  %t390 = mul i32 192, 4
  %t391 = getelementptr i8, ptr %t5, i32 %t390
  store i32 2, ptr %t391
  %t392 = mul i32 193, 4
  %t393 = getelementptr i8, ptr %t5, i32 %t392
  store i32 3, ptr %t393
  %t394 = mul i32 194, 4
  %t395 = getelementptr i8, ptr %t5, i32 %t394
  store i32 4, ptr %t395
  %t396 = mul i32 195, 4
  %t397 = getelementptr i8, ptr %t5, i32 %t396
  store i32 0, ptr %t397
  %t398 = mul i32 196, 4
  %t399 = getelementptr i8, ptr %t5, i32 %t398
  store i32 1, ptr %t399
  %t400 = mul i32 197, 4
  %t401 = getelementptr i8, ptr %t5, i32 %t400
  store i32 2, ptr %t401
  %t402 = mul i32 198, 4
  %t403 = getelementptr i8, ptr %t5, i32 %t402
  store i32 0, ptr %t403
  %t404 = mul i32 199, 4
  %t405 = getelementptr i8, ptr %t5, i32 %t404
  store i32 4, ptr %t405
  %t406 = mul i32 200, 4
  %t407 = getelementptr i8, ptr %t5, i32 %t406
  store i32 2, ptr %t407
  %t408 = mul i32 201, 4
  %t409 = getelementptr i8, ptr %t5, i32 %t408
  store i32 1, ptr %t409
  %t410 = mul i32 202, 4
  %t411 = getelementptr i8, ptr %t5, i32 %t410
  store i32 3, ptr %t411
  %t412 = mul i32 203, 4
  %t413 = getelementptr i8, ptr %t5, i32 %t412
  store i32 0, ptr %t413
  %t414 = mul i32 204, 4
  %t415 = getelementptr i8, ptr %t5, i32 %t414
  store i32 4, ptr %t415
  %t416 = mul i32 205, 4
  %t417 = getelementptr i8, ptr %t5, i32 %t416
  store i32 3, ptr %t417
  %t418 = mul i32 206, 4
  %t419 = getelementptr i8, ptr %t5, i32 %t418
  store i32 1, ptr %t419
  %t420 = mul i32 207, 4
  %t421 = getelementptr i8, ptr %t5, i32 %t420
  store i32 1, ptr %t421
  %t422 = mul i32 208, 4
  %t423 = getelementptr i8, ptr %t5, i32 %t422
  store i32 1, ptr %t423
  %t424 = mul i32 209, 4
  %t425 = getelementptr i8, ptr %t5, i32 %t424
  store i32 3, ptr %t425
  %t426 = mul i32 210, 4
  %t427 = getelementptr i8, ptr %t5, i32 %t426
  store i32 4, ptr %t427
  %t428 = mul i32 211, 4
  %t429 = getelementptr i8, ptr %t5, i32 %t428
  store i32 2, ptr %t429
  %t430 = mul i32 212, 4
  %t431 = getelementptr i8, ptr %t5, i32 %t430
  store i32 2, ptr %t431
  %t432 = mul i32 213, 4
  %t433 = getelementptr i8, ptr %t5, i32 %t432
  store i32 1, ptr %t433
  %t434 = mul i32 214, 4
  %t435 = getelementptr i8, ptr %t5, i32 %t434
  store i32 0, ptr %t435
  %t436 = mul i32 215, 4
  %t437 = getelementptr i8, ptr %t5, i32 %t436
  store i32 3, ptr %t437
  %t438 = mul i32 216, 4
  %t439 = getelementptr i8, ptr %t5, i32 %t438
  store i32 0, ptr %t439
  %t440 = mul i32 217, 4
  %t441 = getelementptr i8, ptr %t5, i32 %t440
  store i32 0, ptr %t441
  %t442 = mul i32 218, 4
  %t443 = getelementptr i8, ptr %t5, i32 %t442
  store i32 4, ptr %t443
  %t444 = mul i32 219, 4
  %t445 = getelementptr i8, ptr %t5, i32 %t444
  store i32 2, ptr %t445
  %t446 = mul i32 220, 4
  %t447 = getelementptr i8, ptr %t5, i32 %t446
  store i32 1, ptr %t447
  %t448 = mul i32 221, 4
  %t449 = getelementptr i8, ptr %t5, i32 %t448
  store i32 3, ptr %t449
  %t450 = mul i32 222, 4
  %t451 = getelementptr i8, ptr %t5, i32 %t450
  store i32 1, ptr %t451
  %t452 = mul i32 223, 4
  %t453 = getelementptr i8, ptr %t5, i32 %t452
  store i32 3, ptr %t453
  %t454 = mul i32 224, 4
  %t455 = getelementptr i8, ptr %t5, i32 %t454
  store i32 1, ptr %t455
  %t456 = mul i32 225, 4
  %t457 = getelementptr i8, ptr %t5, i32 %t456
  store i32 0, ptr %t457
  %t458 = mul i32 226, 4
  %t459 = getelementptr i8, ptr %t5, i32 %t458
  store i32 0, ptr %t459
  %t460 = mul i32 227, 4
  %t461 = getelementptr i8, ptr %t5, i32 %t460
  store i32 4, ptr %t461
  %t462 = mul i32 228, 4
  %t463 = getelementptr i8, ptr %t5, i32 %t462
  store i32 0, ptr %t463
  %t464 = mul i32 229, 4
  %t465 = getelementptr i8, ptr %t5, i32 %t464
  store i32 3, ptr %t465
  %t466 = mul i32 230, 4
  %t467 = getelementptr i8, ptr %t5, i32 %t466
  store i32 0, ptr %t467
  %t468 = mul i32 231, 4
  %t469 = getelementptr i8, ptr %t5, i32 %t468
  store i32 3, ptr %t469
  %t470 = mul i32 232, 4
  %t471 = getelementptr i8, ptr %t5, i32 %t470
  store i32 2, ptr %t471
  %t472 = mul i32 233, 4
  %t473 = getelementptr i8, ptr %t5, i32 %t472
  store i32 4, ptr %t473
  %t474 = mul i32 234, 4
  %t475 = getelementptr i8, ptr %t5, i32 %t474
  store i32 0, ptr %t475
  %t476 = mul i32 235, 4
  %t477 = getelementptr i8, ptr %t5, i32 %t476
  store i32 2, ptr %t477
  %t478 = mul i32 236, 4
  %t479 = getelementptr i8, ptr %t5, i32 %t478
  store i32 0, ptr %t479
  %t480 = mul i32 237, 4
  %t481 = getelementptr i8, ptr %t5, i32 %t480
  store i32 2, ptr %t481
  %t482 = mul i32 238, 4
  %t483 = getelementptr i8, ptr %t5, i32 %t482
  store i32 2, ptr %t483
  %t484 = mul i32 239, 4
  %t485 = getelementptr i8, ptr %t5, i32 %t484
  store i32 4, ptr %t485
  %t486 = mul i32 240, 4
  %t487 = getelementptr i8, ptr %t5, i32 %t486
  store i32 2, ptr %t487
  %t488 = mul i32 241, 4
  %t489 = getelementptr i8, ptr %t5, i32 %t488
  store i32 2, ptr %t489
  %t490 = mul i32 242, 4
  %t491 = getelementptr i8, ptr %t5, i32 %t490
  store i32 2, ptr %t491
  %t492 = mul i32 243, 4
  %t493 = getelementptr i8, ptr %t5, i32 %t492
  store i32 3, ptr %t493
  %t494 = mul i32 244, 4
  %t495 = getelementptr i8, ptr %t5, i32 %t494
  store i32 1, ptr %t495
  %t496 = mul i32 245, 4
  %t497 = getelementptr i8, ptr %t5, i32 %t496
  store i32 3, ptr %t497
  %t498 = mul i32 246, 4
  %t499 = getelementptr i8, ptr %t5, i32 %t498
  store i32 4, ptr %t499
  %t500 = mul i32 247, 4
  %t501 = getelementptr i8, ptr %t5, i32 %t500
  store i32 4, ptr %t501
  %t502 = mul i32 248, 4
  %t503 = getelementptr i8, ptr %t5, i32 %t502
  store i32 4, ptr %t503
  %t504 = mul i32 249, 4
  %t505 = getelementptr i8, ptr %t5, i32 %t504
  store i32 2, ptr %t505
  %t506 = mul i32 250, 4
  %t507 = getelementptr i8, ptr %t5, i32 %t506
  store i32 3, ptr %t507
  %t508 = mul i32 251, 4
  %t509 = getelementptr i8, ptr %t5, i32 %t508
  store i32 3, ptr %t509
  %t510 = mul i32 252, 4
  %t511 = getelementptr i8, ptr %t5, i32 %t510
  store i32 0, ptr %t511
  %t512 = mul i32 253, 4
  %t513 = getelementptr i8, ptr %t5, i32 %t512
  store i32 2, ptr %t513
  %t514 = mul i32 254, 4
  %t515 = getelementptr i8, ptr %t5, i32 %t514
  store i32 0, ptr %t515
  %t516 = mul i32 255, 4
  %t517 = getelementptr i8, ptr %t5, i32 %t516
  store i32 4, ptr %t517
  %t518 = mul i32 256, 4
  %t519 = getelementptr i8, ptr %t5, i32 %t518
  store i32 1, ptr %t519
  %t520 = mul i32 257, 4
  %t521 = getelementptr i8, ptr %t5, i32 %t520
  store i32 0, ptr %t521
  %t522 = mul i32 258, 4
  %t523 = getelementptr i8, ptr %t5, i32 %t522
  store i32 4, ptr %t523
  %t524 = mul i32 259, 4
  %t525 = getelementptr i8, ptr %t5, i32 %t524
  store i32 4, ptr %t525
  %t526 = mul i32 260, 4
  %t527 = getelementptr i8, ptr %t5, i32 %t526
  store i32 0, ptr %t527
  %t528 = mul i32 261, 4
  %t529 = getelementptr i8, ptr %t5, i32 %t528
  store i32 2, ptr %t529
  %t530 = mul i32 262, 4
  %t531 = getelementptr i8, ptr %t5, i32 %t530
  store i32 2, ptr %t531
  %t532 = mul i32 263, 4
  %t533 = getelementptr i8, ptr %t5, i32 %t532
  store i32 2, ptr %t533
  %t534 = mul i32 264, 4
  %t535 = getelementptr i8, ptr %t5, i32 %t534
  store i32 2, ptr %t535
  %t536 = mul i32 265, 4
  %t537 = getelementptr i8, ptr %t5, i32 %t536
  store i32 0, ptr %t537
  %t538 = mul i32 266, 4
  %t539 = getelementptr i8, ptr %t5, i32 %t538
  store i32 0, ptr %t539
  %t540 = mul i32 267, 4
  %t541 = getelementptr i8, ptr %t5, i32 %t540
  store i32 4, ptr %t541
  %t542 = mul i32 268, 4
  %t543 = getelementptr i8, ptr %t5, i32 %t542
  store i32 3, ptr %t543
  %t544 = mul i32 269, 4
  %t545 = getelementptr i8, ptr %t5, i32 %t544
  store i32 2, ptr %t545
  %t546 = mul i32 270, 4
  %t547 = getelementptr i8, ptr %t5, i32 %t546
  store i32 4, ptr %t547
  %t548 = mul i32 271, 4
  %t549 = getelementptr i8, ptr %t5, i32 %t548
  store i32 4, ptr %t549
  %t550 = mul i32 272, 4
  %t551 = getelementptr i8, ptr %t5, i32 %t550
  store i32 0, ptr %t551
  %t552 = mul i32 273, 4
  %t553 = getelementptr i8, ptr %t5, i32 %t552
  store i32 1, ptr %t553
  %t554 = mul i32 274, 4
  %t555 = getelementptr i8, ptr %t5, i32 %t554
  store i32 4, ptr %t555
  %t556 = mul i32 275, 4
  %t557 = getelementptr i8, ptr %t5, i32 %t556
  store i32 3, ptr %t557
  %t558 = mul i32 276, 4
  %t559 = getelementptr i8, ptr %t5, i32 %t558
  store i32 2, ptr %t559
  %t560 = mul i32 277, 4
  %t561 = getelementptr i8, ptr %t5, i32 %t560
  store i32 4, ptr %t561
  %t562 = mul i32 278, 4
  %t563 = getelementptr i8, ptr %t5, i32 %t562
  store i32 2, ptr %t563
  %t564 = mul i32 279, 4
  %t565 = getelementptr i8, ptr %t5, i32 %t564
  store i32 4, ptr %t565
  %t566 = mul i32 280, 4
  %t567 = getelementptr i8, ptr %t5, i32 %t566
  store i32 0, ptr %t567
  %t568 = mul i32 281, 4
  %t569 = getelementptr i8, ptr %t5, i32 %t568
  store i32 1, ptr %t569
  %t570 = mul i32 282, 4
  %t571 = getelementptr i8, ptr %t5, i32 %t570
  store i32 3, ptr %t571
  %t572 = mul i32 283, 4
  %t573 = getelementptr i8, ptr %t5, i32 %t572
  store i32 3, ptr %t573
  %t574 = mul i32 284, 4
  %t575 = getelementptr i8, ptr %t5, i32 %t574
  store i32 3, ptr %t575
  %t576 = mul i32 285, 4
  %t577 = getelementptr i8, ptr %t5, i32 %t576
  store i32 3, ptr %t577
  %t578 = mul i32 286, 4
  %t579 = getelementptr i8, ptr %t5, i32 %t578
  store i32 2, ptr %t579
  %t580 = mul i32 287, 4
  %t581 = getelementptr i8, ptr %t5, i32 %t580
  store i32 2, ptr %t581
  %t582 = mul i32 288, 4
  %t583 = getelementptr i8, ptr %t5, i32 %t582
  store i32 4, ptr %t583
  %t584 = mul i32 289, 4
  %t585 = getelementptr i8, ptr %t5, i32 %t584
  store i32 3, ptr %t585
  %t586 = mul i32 290, 4
  %t587 = getelementptr i8, ptr %t5, i32 %t586
  store i32 0, ptr %t587
  %t588 = mul i32 291, 4
  %t589 = getelementptr i8, ptr %t5, i32 %t588
  store i32 1, ptr %t589
  %t590 = mul i32 292, 4
  %t591 = getelementptr i8, ptr %t5, i32 %t590
  store i32 3, ptr %t591
  %t592 = mul i32 293, 4
  %t593 = getelementptr i8, ptr %t5, i32 %t592
  store i32 1, ptr %t593
  %t594 = mul i32 294, 4
  %t595 = getelementptr i8, ptr %t5, i32 %t594
  store i32 0, ptr %t595
  %t596 = mul i32 295, 4
  %t597 = getelementptr i8, ptr %t5, i32 %t596
  store i32 4, ptr %t597
  %t598 = mul i32 296, 4
  %t599 = getelementptr i8, ptr %t5, i32 %t598
  store i32 0, ptr %t599
  %t600 = mul i32 297, 4
  %t601 = getelementptr i8, ptr %t5, i32 %t600
  store i32 1, ptr %t601
  %t602 = mul i32 298, 4
  %t603 = getelementptr i8, ptr %t5, i32 %t602
  store i32 3, ptr %t603
  %t604 = mul i32 299, 4
  %t605 = getelementptr i8, ptr %t5, i32 %t604
  store i32 2, ptr %t605
  %ops.slot606 = alloca ptr
  %ops.owned606 = alloca i1
  store ptr %t2, ptr %ops.slot606
  store i1 true, ptr %ops.owned606
  %t607 = call ptr @malloc(i64 1208)
  %t608 = icmp ne ptr %t607, null
  br i1 %t608, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t609 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.26, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t609)
  unreachable
alloc.ok1:
  store i64 300, ptr %t607
  %t610 = getelementptr inbounds i8, ptr %t607, i64 8
  %t611 = mul i32 0, 4
  %t612 = getelementptr i8, ptr %t610, i32 %t611
  store i32 4, ptr %t612
  %t613 = mul i32 1, 4
  %t614 = getelementptr i8, ptr %t610, i32 %t613
  store i32 2, ptr %t614
  %t615 = mul i32 2, 4
  %t616 = getelementptr i8, ptr %t610, i32 %t615
  store i32 6, ptr %t616
  %t617 = mul i32 3, 4
  %t618 = getelementptr i8, ptr %t610, i32 %t617
  store i32 1, ptr %t618
  %t619 = mul i32 4, 4
  %t620 = getelementptr i8, ptr %t610, i32 %t619
  store i32 3, ptr %t620
  %t621 = mul i32 5, 4
  %t622 = getelementptr i8, ptr %t610, i32 %t621
  store i32 5, ptr %t622
  %t623 = mul i32 6, 4
  %t624 = getelementptr i8, ptr %t610, i32 %t623
  store i32 7, ptr %t624
  %t625 = mul i32 7, 4
  %t626 = getelementptr i8, ptr %t610, i32 %t625
  store i32 4, ptr %t626
  %t627 = mul i32 8, 4
  %t628 = getelementptr i8, ptr %t610, i32 %t627
  store i32 100, ptr %t628
  %t629 = mul i32 9, 4
  %t630 = getelementptr i8, ptr %t610, i32 %t629
  store i32 101, ptr %t630
  %t631 = mul i32 10, 4
  %t632 = getelementptr i8, ptr %t610, i32 %t631
  store i32 102, ptr %t632
  %t633 = mul i32 11, 4
  %t634 = getelementptr i8, ptr %t610, i32 %t633
  store i32 103, ptr %t634
  %t635 = mul i32 12, 4
  %t636 = getelementptr i8, ptr %t610, i32 %t635
  store i32 104, ptr %t636
  %t637 = mul i32 13, 4
  %t638 = getelementptr i8, ptr %t610, i32 %t637
  store i32 105, ptr %t638
  %t639 = mul i32 14, 4
  %t640 = getelementptr i8, ptr %t610, i32 %t639
  store i32 106, ptr %t640
  %t641 = mul i32 15, 4
  %t642 = getelementptr i8, ptr %t610, i32 %t641
  store i32 107, ptr %t642
  %t643 = mul i32 16, 4
  %t644 = getelementptr i8, ptr %t610, i32 %t643
  store i32 108, ptr %t644
  %t645 = mul i32 17, 4
  %t646 = getelementptr i8, ptr %t610, i32 %t645
  store i32 109, ptr %t646
  %t647 = mul i32 18, 4
  %t648 = getelementptr i8, ptr %t610, i32 %t647
  store i32 110, ptr %t648
  %t649 = mul i32 19, 4
  %t650 = getelementptr i8, ptr %t610, i32 %t649
  store i32 111, ptr %t650
  %t651 = mul i32 20, 4
  %t652 = getelementptr i8, ptr %t610, i32 %t651
  store i32 112, ptr %t652
  %t653 = mul i32 21, 4
  %t654 = getelementptr i8, ptr %t610, i32 %t653
  store i32 113, ptr %t654
  %t655 = mul i32 22, 4
  %t656 = getelementptr i8, ptr %t610, i32 %t655
  store i32 114, ptr %t656
  %t657 = mul i32 23, 4
  %t658 = getelementptr i8, ptr %t610, i32 %t657
  store i32 115, ptr %t658
  %t659 = mul i32 24, 4
  %t660 = getelementptr i8, ptr %t610, i32 %t659
  store i32 116, ptr %t660
  %t661 = mul i32 25, 4
  %t662 = getelementptr i8, ptr %t610, i32 %t661
  store i32 117, ptr %t662
  %t663 = mul i32 26, 4
  %t664 = getelementptr i8, ptr %t610, i32 %t663
  store i32 118, ptr %t664
  %t665 = mul i32 27, 4
  %t666 = getelementptr i8, ptr %t610, i32 %t665
  store i32 119, ptr %t666
  %t667 = mul i32 28, 4
  %t668 = getelementptr i8, ptr %t610, i32 %t667
  store i32 120, ptr %t668
  %t669 = mul i32 29, 4
  %t670 = getelementptr i8, ptr %t610, i32 %t669
  store i32 121, ptr %t670
  %t671 = mul i32 30, 4
  %t672 = getelementptr i8, ptr %t610, i32 %t671
  store i32 122, ptr %t672
  %t673 = mul i32 31, 4
  %t674 = getelementptr i8, ptr %t610, i32 %t673
  store i32 123, ptr %t674
  %t675 = mul i32 32, 4
  %t676 = getelementptr i8, ptr %t610, i32 %t675
  store i32 124, ptr %t676
  %t677 = mul i32 33, 4
  %t678 = getelementptr i8, ptr %t610, i32 %t677
  store i32 125, ptr %t678
  %t679 = mul i32 34, 4
  %t680 = getelementptr i8, ptr %t610, i32 %t679
  store i32 126, ptr %t680
  %t681 = mul i32 35, 4
  %t682 = getelementptr i8, ptr %t610, i32 %t681
  store i32 127, ptr %t682
  %t683 = mul i32 36, 4
  %t684 = getelementptr i8, ptr %t610, i32 %t683
  store i32 128, ptr %t684
  %t685 = mul i32 37, 4
  %t686 = getelementptr i8, ptr %t610, i32 %t685
  store i32 129, ptr %t686
  %t687 = mul i32 38, 4
  %t688 = getelementptr i8, ptr %t610, i32 %t687
  store i32 130, ptr %t688
  %t689 = mul i32 39, 4
  %t690 = getelementptr i8, ptr %t610, i32 %t689
  store i32 131, ptr %t690
  %t691 = mul i32 40, 4
  %t692 = getelementptr i8, ptr %t610, i32 %t691
  store i32 132, ptr %t692
  %t693 = mul i32 41, 4
  %t694 = getelementptr i8, ptr %t610, i32 %t693
  store i32 133, ptr %t694
  %t695 = mul i32 42, 4
  %t696 = getelementptr i8, ptr %t610, i32 %t695
  store i32 134, ptr %t696
  %t697 = mul i32 43, 4
  %t698 = getelementptr i8, ptr %t610, i32 %t697
  store i32 135, ptr %t698
  %t699 = mul i32 44, 4
  %t700 = getelementptr i8, ptr %t610, i32 %t699
  store i32 136, ptr %t700
  %t701 = mul i32 45, 4
  %t702 = getelementptr i8, ptr %t610, i32 %t701
  store i32 137, ptr %t702
  %t703 = mul i32 46, 4
  %t704 = getelementptr i8, ptr %t610, i32 %t703
  store i32 138, ptr %t704
  %t705 = mul i32 47, 4
  %t706 = getelementptr i8, ptr %t610, i32 %t705
  store i32 139, ptr %t706
  %t707 = mul i32 48, 4
  %t708 = getelementptr i8, ptr %t610, i32 %t707
  store i32 100, ptr %t708
  %t709 = mul i32 49, 4
  %t710 = getelementptr i8, ptr %t610, i32 %t709
  store i32 101, ptr %t710
  %t711 = mul i32 50, 4
  %t712 = getelementptr i8, ptr %t610, i32 %t711
  store i32 102, ptr %t712
  %t713 = mul i32 51, 4
  %t714 = getelementptr i8, ptr %t610, i32 %t713
  store i32 103, ptr %t714
  %t715 = mul i32 52, 4
  %t716 = getelementptr i8, ptr %t610, i32 %t715
  store i32 104, ptr %t716
  %t717 = mul i32 53, 4
  %t718 = getelementptr i8, ptr %t610, i32 %t717
  store i32 105, ptr %t718
  %t719 = mul i32 54, 4
  %t720 = getelementptr i8, ptr %t610, i32 %t719
  store i32 106, ptr %t720
  %t721 = mul i32 55, 4
  %t722 = getelementptr i8, ptr %t610, i32 %t721
  store i32 107, ptr %t722
  %t723 = mul i32 56, 4
  %t724 = getelementptr i8, ptr %t610, i32 %t723
  store i32 108, ptr %t724
  %t725 = mul i32 57, 4
  %t726 = getelementptr i8, ptr %t610, i32 %t725
  store i32 109, ptr %t726
  %t727 = mul i32 58, 4
  %t728 = getelementptr i8, ptr %t610, i32 %t727
  store i32 110, ptr %t728
  %t729 = mul i32 59, 4
  %t730 = getelementptr i8, ptr %t610, i32 %t729
  store i32 111, ptr %t730
  %t731 = mul i32 60, 4
  %t732 = getelementptr i8, ptr %t610, i32 %t731
  store i32 112, ptr %t732
  %t733 = mul i32 61, 4
  %t734 = getelementptr i8, ptr %t610, i32 %t733
  store i32 113, ptr %t734
  %t735 = mul i32 62, 4
  %t736 = getelementptr i8, ptr %t610, i32 %t735
  store i32 114, ptr %t736
  %t737 = mul i32 63, 4
  %t738 = getelementptr i8, ptr %t610, i32 %t737
  store i32 115, ptr %t738
  %t739 = mul i32 64, 4
  %t740 = getelementptr i8, ptr %t610, i32 %t739
  store i32 116, ptr %t740
  %t741 = mul i32 65, 4
  %t742 = getelementptr i8, ptr %t610, i32 %t741
  store i32 117, ptr %t742
  %t743 = mul i32 66, 4
  %t744 = getelementptr i8, ptr %t610, i32 %t743
  store i32 118, ptr %t744
  %t745 = mul i32 67, 4
  %t746 = getelementptr i8, ptr %t610, i32 %t745
  store i32 119, ptr %t746
  %t747 = mul i32 68, 4
  %t748 = getelementptr i8, ptr %t610, i32 %t747
  store i32 100, ptr %t748
  %t749 = mul i32 69, 4
  %t750 = getelementptr i8, ptr %t610, i32 %t749
  store i32 101, ptr %t750
  %t751 = mul i32 70, 4
  %t752 = getelementptr i8, ptr %t610, i32 %t751
  store i32 102, ptr %t752
  %t753 = mul i32 71, 4
  %t754 = getelementptr i8, ptr %t610, i32 %t753
  store i32 103, ptr %t754
  %t755 = mul i32 72, 4
  %t756 = getelementptr i8, ptr %t610, i32 %t755
  store i32 104, ptr %t756
  %t757 = mul i32 73, 4
  %t758 = getelementptr i8, ptr %t610, i32 %t757
  store i32 105, ptr %t758
  %t759 = mul i32 74, 4
  %t760 = getelementptr i8, ptr %t610, i32 %t759
  store i32 106, ptr %t760
  %t761 = mul i32 75, 4
  %t762 = getelementptr i8, ptr %t610, i32 %t761
  store i32 107, ptr %t762
  %t763 = mul i32 76, 4
  %t764 = getelementptr i8, ptr %t610, i32 %t763
  store i32 108, ptr %t764
  %t765 = mul i32 77, 4
  %t766 = getelementptr i8, ptr %t610, i32 %t765
  store i32 109, ptr %t766
  %t767 = mul i32 78, 4
  %t768 = getelementptr i8, ptr %t610, i32 %t767
  store i32 110, ptr %t768
  %t769 = mul i32 79, 4
  %t770 = getelementptr i8, ptr %t610, i32 %t769
  store i32 111, ptr %t770
  %t771 = mul i32 80, 4
  %t772 = getelementptr i8, ptr %t610, i32 %t771
  store i32 112, ptr %t772
  %t773 = mul i32 81, 4
  %t774 = getelementptr i8, ptr %t610, i32 %t773
  store i32 113, ptr %t774
  %t775 = mul i32 82, 4
  %t776 = getelementptr i8, ptr %t610, i32 %t775
  store i32 114, ptr %t776
  %t777 = mul i32 83, 4
  %t778 = getelementptr i8, ptr %t610, i32 %t777
  store i32 115, ptr %t778
  %t779 = mul i32 84, 4
  %t780 = getelementptr i8, ptr %t610, i32 %t779
  store i32 116, ptr %t780
  %t781 = mul i32 85, 4
  %t782 = getelementptr i8, ptr %t610, i32 %t781
  store i32 117, ptr %t782
  %t783 = mul i32 86, 4
  %t784 = getelementptr i8, ptr %t610, i32 %t783
  store i32 118, ptr %t784
  %t785 = mul i32 87, 4
  %t786 = getelementptr i8, ptr %t610, i32 %t785
  store i32 119, ptr %t786
  %t787 = mul i32 88, 4
  %t788 = getelementptr i8, ptr %t610, i32 %t787
  store i32 172978, ptr %t788
  %t789 = mul i32 89, 4
  %t790 = getelementptr i8, ptr %t610, i32 %t789
  store i32 108071, ptr %t790
  %t791 = mul i32 90, 4
  %t792 = getelementptr i8, ptr %t610, i32 %t791
  store i32 173124, ptr %t792
  %t793 = mul i32 91, 4
  %t794 = getelementptr i8, ptr %t610, i32 %t793
  store i32 173304, ptr %t794
  %t795 = mul i32 92, 4
  %t796 = getelementptr i8, ptr %t610, i32 %t795
  store i32 100, ptr %t796
  %t797 = mul i32 93, 4
  %t798 = getelementptr i8, ptr %t610, i32 %t797
  store i32 133, ptr %t798
  %t799 = mul i32 94, 4
  %t800 = getelementptr i8, ptr %t610, i32 %t799
  store i32 107, ptr %t800
  %t801 = mul i32 95, 4
  %t802 = getelementptr i8, ptr %t610, i32 %t801
  store i32 125383, ptr %t802
  %t803 = mul i32 96, 4
  %t804 = getelementptr i8, ptr %t610, i32 %t803
  store i32 1, ptr %t804
  %t805 = mul i32 97, 4
  %t806 = getelementptr i8, ptr %t610, i32 %t805
  store i32 62, ptr %t806
  %t807 = mul i32 98, 4
  %t808 = getelementptr i8, ptr %t610, i32 %t807
  store i32 100, ptr %t808
  %t809 = mul i32 99, 4
  %t810 = getelementptr i8, ptr %t610, i32 %t809
  store i32 146, ptr %t810
  %t811 = mul i32 100, 4
  %t812 = getelementptr i8, ptr %t610, i32 %t811
  store i32 145582, ptr %t812
  %t813 = mul i32 101, 4
  %t814 = getelementptr i8, ptr %t610, i32 %t813
  store i32 112, ptr %t814
  %t815 = mul i32 102, 4
  %t816 = getelementptr i8, ptr %t610, i32 %t815
  store i32 129, ptr %t816
  %t817 = mul i32 103, 4
  %t818 = getelementptr i8, ptr %t610, i32 %t817
  store i32 152, ptr %t818
  %t819 = mul i32 104, 4
  %t820 = getelementptr i8, ptr %t610, i32 %t819
  store i32 181787, ptr %t820
  %t821 = mul i32 105, 4
  %t822 = getelementptr i8, ptr %t610, i32 %t821
  store i32 152, ptr %t822
  %t823 = mul i32 106, 4
  %t824 = getelementptr i8, ptr %t610, i32 %t823
  store i32 114, ptr %t824
  %t825 = mul i32 107, 4
  %t826 = getelementptr i8, ptr %t610, i32 %t825
  store i32 138, ptr %t826
  %t827 = mul i32 108, 4
  %t828 = getelementptr i8, ptr %t610, i32 %t827
  store i32 111, ptr %t828
  %t829 = mul i32 109, 4
  %t830 = getelementptr i8, ptr %t610, i32 %t829
  store i32 80, ptr %t830
  %t831 = mul i32 110, 4
  %t832 = getelementptr i8, ptr %t610, i32 %t831
  store i32 126, ptr %t832
  %t833 = mul i32 111, 4
  %t834 = getelementptr i8, ptr %t610, i32 %t833
  store i32 182576, ptr %t834
  %t835 = mul i32 112, 4
  %t836 = getelementptr i8, ptr %t610, i32 %t835
  store i32 128, ptr %t836
  %t837 = mul i32 113, 4
  %t838 = getelementptr i8, ptr %t610, i32 %t837
  store i32 76, ptr %t838
  %t839 = mul i32 114, 4
  %t840 = getelementptr i8, ptr %t610, i32 %t839
  store i32 106, ptr %t840
  %t841 = mul i32 115, 4
  %t842 = getelementptr i8, ptr %t610, i32 %t841
  store i32 128, ptr %t842
  %t843 = mul i32 116, 4
  %t844 = getelementptr i8, ptr %t610, i32 %t843
  store i32 121, ptr %t844
  %t845 = mul i32 117, 4
  %t846 = getelementptr i8, ptr %t610, i32 %t845
  store i32 1, ptr %t846
  %t847 = mul i32 118, 4
  %t848 = getelementptr i8, ptr %t610, i32 %t847
  store i32 2, ptr %t848
  %t849 = mul i32 119, 4
  %t850 = getelementptr i8, ptr %t610, i32 %t849
  store i32 124, ptr %t850
  %t851 = mul i32 120, 4
  %t852 = getelementptr i8, ptr %t610, i32 %t851
  store i32 178, ptr %t852
  %t853 = mul i32 121, 4
  %t854 = getelementptr i8, ptr %t610, i32 %t853
  store i32 113, ptr %t854
  %t855 = mul i32 122, 4
  %t856 = getelementptr i8, ptr %t610, i32 %t855
  store i32 59, ptr %t856
  %t857 = mul i32 123, 4
  %t858 = getelementptr i8, ptr %t610, i32 %t857
  store i32 1, ptr %t858
  %t859 = mul i32 124, 4
  %t860 = getelementptr i8, ptr %t610, i32 %t859
  store i32 118, ptr %t860
  %t861 = mul i32 125, 4
  %t862 = getelementptr i8, ptr %t610, i32 %t861
  store i32 110, ptr %t862
  %t863 = mul i32 126, 4
  %t864 = getelementptr i8, ptr %t610, i32 %t863
  store i32 139, ptr %t864
  %t865 = mul i32 127, 4
  %t866 = getelementptr i8, ptr %t610, i32 %t865
  store i32 104, ptr %t866
  %t867 = mul i32 128, 4
  %t868 = getelementptr i8, ptr %t610, i32 %t867
  store i32 115, ptr %t868
  %t869 = mul i32 129, 4
  %t870 = getelementptr i8, ptr %t610, i32 %t869
  store i32 117, ptr %t870
  %t871 = mul i32 130, 4
  %t872 = getelementptr i8, ptr %t610, i32 %t871
  store i32 51, ptr %t872
  %t873 = mul i32 131, 4
  %t874 = getelementptr i8, ptr %t610, i32 %t873
  store i32 4, ptr %t874
  %t875 = mul i32 132, 4
  %t876 = getelementptr i8, ptr %t610, i32 %t875
  store i32 139, ptr %t876
  %t877 = mul i32 133, 4
  %t878 = getelementptr i8, ptr %t610, i32 %t877
  store i32 114, ptr %t878
  %t879 = mul i32 134, 4
  %t880 = getelementptr i8, ptr %t610, i32 %t879
  store i32 126014, ptr %t880
  %t881 = mul i32 135, 4
  %t882 = getelementptr i8, ptr %t610, i32 %t881
  store i32 123, ptr %t882
  %t883 = mul i32 136, 4
  %t884 = getelementptr i8, ptr %t610, i32 %t883
  store i32 131, ptr %t884
  %t885 = mul i32 137, 4
  %t886 = getelementptr i8, ptr %t610, i32 %t885
  store i32 29, ptr %t886
  %t887 = mul i32 138, 4
  %t888 = getelementptr i8, ptr %t610, i32 %t887
  store i32 145235, ptr %t888
  %t889 = mul i32 139, 4
  %t890 = getelementptr i8, ptr %t610, i32 %t889
  store i32 111, ptr %t890
  %t891 = mul i32 140, 4
  %t892 = getelementptr i8, ptr %t610, i32 %t891
  store i32 5, ptr %t892
  %t893 = mul i32 141, 4
  %t894 = getelementptr i8, ptr %t610, i32 %t893
  store i32 4, ptr %t894
  %t895 = mul i32 142, 4
  %t896 = getelementptr i8, ptr %t610, i32 %t895
  store i32 80, ptr %t896
  %t897 = mul i32 143, 4
  %t898 = getelementptr i8, ptr %t610, i32 %t897
  store i32 124, ptr %t898
  %t899 = mul i32 144, 4
  %t900 = getelementptr i8, ptr %t610, i32 %t899
  store i32 233, ptr %t900
  %t901 = mul i32 145, 4
  %t902 = getelementptr i8, ptr %t610, i32 %t901
  store i32 29, ptr %t902
  %t903 = mul i32 146, 4
  %t904 = getelementptr i8, ptr %t610, i32 %t903
  store i32 110, ptr %t904
  %t905 = mul i32 147, 4
  %t906 = getelementptr i8, ptr %t610, i32 %t905
  store i32 78, ptr %t906
  %t907 = mul i32 148, 4
  %t908 = getelementptr i8, ptr %t610, i32 %t907
  store i32 2, ptr %t908
  %t909 = mul i32 149, 4
  %t910 = getelementptr i8, ptr %t610, i32 %t909
  store i32 109, ptr %t910
  %t911 = mul i32 150, 4
  %t912 = getelementptr i8, ptr %t610, i32 %t911
  store i32 6, ptr %t912
  %t913 = mul i32 151, 4
  %t914 = getelementptr i8, ptr %t610, i32 %t913
  store i32 1, ptr %t914
  %t915 = mul i32 152, 4
  %t916 = getelementptr i8, ptr %t610, i32 %t915
  store i32 104, ptr %t916
  %t917 = mul i32 153, 4
  %t918 = getelementptr i8, ptr %t610, i32 %t917
  store i32 110, ptr %t918
  %t919 = mul i32 154, 4
  %t920 = getelementptr i8, ptr %t610, i32 %t919
  store i32 105, ptr %t920
  %t921 = mul i32 155, 4
  %t922 = getelementptr i8, ptr %t610, i32 %t921
  store i32 103, ptr %t922
  %t923 = mul i32 156, 4
  %t924 = getelementptr i8, ptr %t610, i32 %t923
  store i32 239, ptr %t924
  %t925 = mul i32 157, 4
  %t926 = getelementptr i8, ptr %t610, i32 %t925
  store i32 114, ptr %t926
  %t927 = mul i32 158, 4
  %t928 = getelementptr i8, ptr %t610, i32 %t927
  store i32 185379, ptr %t928
  %t929 = mul i32 159, 4
  %t930 = getelementptr i8, ptr %t610, i32 %t929
  store i32 126, ptr %t930
  %t931 = mul i32 160, 4
  %t932 = getelementptr i8, ptr %t610, i32 %t931
  store i32 167867, ptr %t932
  %t933 = mul i32 161, 4
  %t934 = getelementptr i8, ptr %t610, i32 %t933
  store i32 151, ptr %t934
  %t935 = mul i32 162, 4
  %t936 = getelementptr i8, ptr %t610, i32 %t935
  store i32 125, ptr %t936
  %t937 = mul i32 163, 4
  %t938 = getelementptr i8, ptr %t610, i32 %t937
  store i32 141, ptr %t938
  %t939 = mul i32 164, 4
  %t940 = getelementptr i8, ptr %t610, i32 %t939
  store i32 139, ptr %t940
  %t941 = mul i32 165, 4
  %t942 = getelementptr i8, ptr %t610, i32 %t941
  store i32 137457, ptr %t942
  %t943 = mul i32 166, 4
  %t944 = getelementptr i8, ptr %t610, i32 %t943
  store i32 137, ptr %t944
  %t945 = mul i32 167, 4
  %t946 = getelementptr i8, ptr %t610, i32 %t945
  store i32 62, ptr %t946
  %t947 = mul i32 168, 4
  %t948 = getelementptr i8, ptr %t610, i32 %t947
  store i32 116, ptr %t948
  %t949 = mul i32 169, 4
  %t950 = getelementptr i8, ptr %t610, i32 %t949
  store i32 178636, ptr %t950
  %t951 = mul i32 170, 4
  %t952 = getelementptr i8, ptr %t610, i32 %t951
  store i32 120, ptr %t952
  %t953 = mul i32 171, 4
  %t954 = getelementptr i8, ptr %t610, i32 %t953
  store i32 41, ptr %t954
  %t955 = mul i32 172, 4
  %t956 = getelementptr i8, ptr %t610, i32 %t955
  store i32 52, ptr %t956
  %t957 = mul i32 173, 4
  %t958 = getelementptr i8, ptr %t610, i32 %t957
  store i32 168, ptr %t958
  %t959 = mul i32 174, 4
  %t960 = getelementptr i8, ptr %t610, i32 %t959
  store i32 165913, ptr %t960
  %t961 = mul i32 175, 4
  %t962 = getelementptr i8, ptr %t610, i32 %t961
  store i32 177, ptr %t962
  %t963 = mul i32 176, 4
  %t964 = getelementptr i8, ptr %t610, i32 %t963
  store i32 184, ptr %t964
  %t965 = mul i32 177, 4
  %t966 = getelementptr i8, ptr %t610, i32 %t965
  store i32 13, ptr %t966
  %t967 = mul i32 178, 4
  %t968 = getelementptr i8, ptr %t610, i32 %t967
  store i32 7, ptr %t968
  %t969 = mul i32 179, 4
  %t970 = getelementptr i8, ptr %t610, i32 %t969
  store i32 170728, ptr %t970
  %t971 = mul i32 180, 4
  %t972 = getelementptr i8, ptr %t610, i32 %t971
  store i32 168, ptr %t972
  %t973 = mul i32 181, 4
  %t974 = getelementptr i8, ptr %t610, i32 %t973
  store i32 102032, ptr %t974
  %t975 = mul i32 182, 4
  %t976 = getelementptr i8, ptr %t610, i32 %t975
  store i32 151, ptr %t976
  %t977 = mul i32 183, 4
  %t978 = getelementptr i8, ptr %t610, i32 %t977
  store i32 76, ptr %t978
  %t979 = mul i32 184, 4
  %t980 = getelementptr i8, ptr %t610, i32 %t979
  store i32 124, ptr %t980
  %t981 = mul i32 185, 4
  %t982 = getelementptr i8, ptr %t610, i32 %t981
  store i32 41, ptr %t982
  %t983 = mul i32 186, 4
  %t984 = getelementptr i8, ptr %t610, i32 %t983
  store i32 164904, ptr %t984
  %t985 = mul i32 187, 4
  %t986 = getelementptr i8, ptr %t610, i32 %t985
  store i32 165120, ptr %t986
  %t987 = mul i32 188, 4
  %t988 = getelementptr i8, ptr %t610, i32 %t987
  store i32 78, ptr %t988
  %t989 = mul i32 189, 4
  %t990 = getelementptr i8, ptr %t610, i32 %t989
  store i32 169931, ptr %t990
  %t991 = mul i32 190, 4
  %t992 = getelementptr i8, ptr %t610, i32 %t991
  store i32 10, ptr %t992
  %t993 = mul i32 191, 4
  %t994 = getelementptr i8, ptr %t610, i32 %t993
  store i32 134, ptr %t994
  %t995 = mul i32 192, 4
  %t996 = getelementptr i8, ptr %t610, i32 %t995
  store i32 134, ptr %t996
  %t997 = mul i32 193, 4
  %t998 = getelementptr i8, ptr %t610, i32 %t997
  store i32 126, ptr %t998
  %t999 = mul i32 194, 4
  %t1000 = getelementptr i8, ptr %t610, i32 %t999
  store i32 169474, ptr %t1000
  %t1001 = mul i32 195, 4
  %t1002 = getelementptr i8, ptr %t610, i32 %t1001
  store i32 38, ptr %t1002
  %t1003 = mul i32 196, 4
  %t1004 = getelementptr i8, ptr %t610, i32 %t1003
  store i32 123, ptr %t1004
  %t1005 = mul i32 197, 4
  %t1006 = getelementptr i8, ptr %t610, i32 %t1005
  store i32 101, ptr %t1006
  %t1007 = mul i32 198, 4
  %t1008 = getelementptr i8, ptr %t610, i32 %t1007
  store i32 138, ptr %t1008
  %t1009 = mul i32 199, 4
  %t1010 = getelementptr i8, ptr %t610, i32 %t1009
  store i32 137787, ptr %t1010
  %t1011 = mul i32 200, 4
  %t1012 = getelementptr i8, ptr %t610, i32 %t1011
  store i32 51, ptr %t1012
  %t1013 = mul i32 201, 4
  %t1014 = getelementptr i8, ptr %t610, i32 %t1013
  store i32 118, ptr %t1014
  %t1015 = mul i32 202, 4
  %t1016 = getelementptr i8, ptr %t610, i32 %t1015
  store i32 152, ptr %t1016
  %t1017 = mul i32 203, 4
  %t1018 = getelementptr i8, ptr %t610, i32 %t1017
  store i32 189, ptr %t1018
  %t1019 = mul i32 204, 4
  %t1020 = getelementptr i8, ptr %t610, i32 %t1019
  store i32 113699, ptr %t1020
  %t1021 = mul i32 205, 4
  %t1022 = getelementptr i8, ptr %t610, i32 %t1021
  store i32 38, ptr %t1022
  %t1023 = mul i32 206, 4
  %t1024 = getelementptr i8, ptr %t610, i32 %t1023
  store i32 136, ptr %t1024
  %t1025 = mul i32 207, 4
  %t1026 = getelementptr i8, ptr %t610, i32 %t1025
  store i32 106, ptr %t1026
  %t1027 = mul i32 208, 4
  %t1028 = getelementptr i8, ptr %t610, i32 %t1027
  store i32 135, ptr %t1028
  %t1029 = mul i32 209, 4
  %t1030 = getelementptr i8, ptr %t610, i32 %t1029
  store i32 111, ptr %t1030
  %t1031 = mul i32 210, 4
  %t1032 = getelementptr i8, ptr %t610, i32 %t1031
  store i32 159605, ptr %t1032
  %t1033 = mul i32 211, 4
  %t1034 = getelementptr i8, ptr %t610, i32 %t1033
  store i32 52, ptr %t1034
  %t1035 = mul i32 212, 4
  %t1036 = getelementptr i8, ptr %t610, i32 %t1035
  store i32 139, ptr %t1036
  %t1037 = mul i32 213, 4
  %t1038 = getelementptr i8, ptr %t610, i32 %t1037
  store i32 106, ptr %t1038
  %t1039 = mul i32 214, 4
  %t1040 = getelementptr i8, ptr %t610, i32 %t1039
  store i32 74, ptr %t1040
  %t1041 = mul i32 215, 4
  %t1042 = getelementptr i8, ptr %t610, i32 %t1041
  store i32 110, ptr %t1042
  %t1043 = mul i32 216, 4
  %t1044 = getelementptr i8, ptr %t610, i32 %t1043
  store i32 8, ptr %t1044
  %t1045 = mul i32 217, 4
  %t1046 = getelementptr i8, ptr %t610, i32 %t1045
  store i32 142, ptr %t1046
  %t1047 = mul i32 218, 4
  %t1048 = getelementptr i8, ptr %t610, i32 %t1047
  store i32 179008, ptr %t1048
  %t1049 = mul i32 219, 4
  %t1050 = getelementptr i8, ptr %t610, i32 %t1049
  store i32 106, ptr %t1050
  %t1051 = mul i32 220, 4
  %t1052 = getelementptr i8, ptr %t610, i32 %t1051
  store i32 168, ptr %t1052
  %t1053 = mul i32 221, 4
  %t1054 = getelementptr i8, ptr %t610, i32 %t1053
  store i32 41, ptr %t1054
  %t1055 = mul i32 222, 4
  %t1056 = getelementptr i8, ptr %t610, i32 %t1055
  store i32 239, ptr %t1056
  %t1057 = mul i32 223, 4
  %t1058 = getelementptr i8, ptr %t610, i32 %t1057
  store i32 41, ptr %t1058
  %t1059 = mul i32 224, 4
  %t1060 = getelementptr i8, ptr %t610, i32 %t1059
  store i32 41, ptr %t1060
  %t1061 = mul i32 225, 4
  %t1062 = getelementptr i8, ptr %t610, i32 %t1061
  store i32 84, ptr %t1062
  %t1063 = mul i32 226, 4
  %t1064 = getelementptr i8, ptr %t610, i32 %t1063
  store i32 24, ptr %t1064
  %t1065 = mul i32 227, 4
  %t1066 = getelementptr i8, ptr %t610, i32 %t1065
  store i32 184180, ptr %t1066
  %t1067 = mul i32 228, 4
  %t1068 = getelementptr i8, ptr %t610, i32 %t1067
  store i32 98, ptr %t1068
  %t1069 = mul i32 229, 4
  %t1070 = getelementptr i8, ptr %t610, i32 %t1069
  store i32 126, ptr %t1070
  %t1071 = mul i32 230, 4
  %t1072 = getelementptr i8, ptr %t610, i32 %t1071
  store i32 70, ptr %t1072
  %t1073 = mul i32 231, 4
  %t1074 = getelementptr i8, ptr %t610, i32 %t1073
  store i32 118, ptr %t1074
  %t1075 = mul i32 232, 4
  %t1076 = getelementptr i8, ptr %t610, i32 %t1075
  store i32 125, ptr %t1076
  %t1077 = mul i32 233, 4
  %t1078 = getelementptr i8, ptr %t610, i32 %t1077
  store i32 166116, ptr %t1078
  %t1079 = mul i32 234, 4
  %t1080 = getelementptr i8, ptr %t610, i32 %t1079
  store i32 11, ptr %t1080
  %t1081 = mul i32 235, 4
  %t1082 = getelementptr i8, ptr %t610, i32 %t1081
  store i32 152, ptr %t1082
  %t1083 = mul i32 236, 4
  %t1084 = getelementptr i8, ptr %t610, i32 %t1083
  store i32 62, ptr %t1084
  %t1085 = mul i32 237, 4
  %t1086 = getelementptr i8, ptr %t610, i32 %t1085
  store i32 109, ptr %t1086
  %t1087 = mul i32 238, 4
  %t1088 = getelementptr i8, ptr %t610, i32 %t1087
  store i32 127, ptr %t1088
  %t1089 = mul i32 239, 4
  %t1090 = getelementptr i8, ptr %t610, i32 %t1089
  store i32 179210, ptr %t1090
  %t1091 = mul i32 240, 4
  %t1092 = getelementptr i8, ptr %t610, i32 %t1091
  store i32 177, ptr %t1092
  %t1093 = mul i32 241, 4
  %t1094 = getelementptr i8, ptr %t610, i32 %t1093
  store i32 135, ptr %t1094
  %t1095 = mul i32 242, 4
  %t1096 = getelementptr i8, ptr %t610, i32 %t1095
  store i32 112, ptr %t1096
  %t1097 = mul i32 243, 4
  %t1098 = getelementptr i8, ptr %t610, i32 %t1097
  store i32 131, ptr %t1098
  %t1099 = mul i32 244, 4
  %t1100 = getelementptr i8, ptr %t610, i32 %t1099
  store i32 1, ptr %t1100
  %t1101 = mul i32 245, 4
  %t1102 = getelementptr i8, ptr %t610, i32 %t1101
  store i32 108, ptr %t1102
  %t1103 = mul i32 246, 4
  %t1104 = getelementptr i8, ptr %t610, i32 %t1103
  store i32 180303, ptr %t1104
  %t1105 = mul i32 247, 4
  %t1106 = getelementptr i8, ptr %t610, i32 %t1105
  store i32 161248, ptr %t1106
  %t1107 = mul i32 248, 4
  %t1108 = getelementptr i8, ptr %t610, i32 %t1107
  store i32 155096, ptr %t1108
  %t1109 = mul i32 249, 4
  %t1110 = getelementptr i8, ptr %t610, i32 %t1109
  store i32 119, ptr %t1110
  %t1111 = mul i32 250, 4
  %t1112 = getelementptr i8, ptr %t610, i32 %t1111
  store i32 122, ptr %t1112
  %t1113 = mul i32 251, 4
  %t1114 = getelementptr i8, ptr %t610, i32 %t1113
  store i32 105, ptr %t1114
  %t1115 = mul i32 252, 4
  %t1116 = getelementptr i8, ptr %t610, i32 %t1115
  store i32 195, ptr %t1116
  %t1117 = mul i32 253, 4
  %t1118 = getelementptr i8, ptr %t610, i32 %t1117
  store i32 131, ptr %t1118
  %t1119 = mul i32 254, 4
  %t1120 = getelementptr i8, ptr %t610, i32 %t1119
  store i32 225, ptr %t1120
  %t1121 = mul i32 255, 4
  %t1122 = getelementptr i8, ptr %t610, i32 %t1121
  store i32 179073, ptr %t1122
  %t1123 = mul i32 256, 4
  %t1124 = getelementptr i8, ptr %t610, i32 %t1123
  store i32 130, ptr %t1124
  %t1125 = mul i32 257, 4
  %t1126 = getelementptr i8, ptr %t610, i32 %t1125
  store i32 26, ptr %t1126
  %t1127 = mul i32 258, 4
  %t1128 = getelementptr i8, ptr %t610, i32 %t1127
  store i32 149151, ptr %t1128
  %t1129 = mul i32 259, 4
  %t1130 = getelementptr i8, ptr %t610, i32 %t1129
  store i32 123271, ptr %t1130
  %t1131 = mul i32 260, 4
  %t1132 = getelementptr i8, ptr %t610, i32 %t1131
  store i32 135, ptr %t1132
  %t1133 = mul i32 261, 4
  %t1134 = getelementptr i8, ptr %t610, i32 %t1133
  store i32 151, ptr %t1134
  %t1135 = mul i32 262, 4
  %t1136 = getelementptr i8, ptr %t610, i32 %t1135
  store i32 8, ptr %t1136
  %t1137 = mul i32 263, 4
  %t1138 = getelementptr i8, ptr %t610, i32 %t1137
  store i32 62, ptr %t1138
  %t1139 = mul i32 264, 4
  %t1140 = getelementptr i8, ptr %t610, i32 %t1139
  store i32 98, ptr %t1140
  %t1141 = mul i32 265, 4
  %t1142 = getelementptr i8, ptr %t610, i32 %t1141
  store i32 167, ptr %t1142
  %t1143 = mul i32 266, 4
  %t1144 = getelementptr i8, ptr %t610, i32 %t1143
  store i32 90, ptr %t1144
  %t1145 = mul i32 267, 4
  %t1146 = getelementptr i8, ptr %t610, i32 %t1145
  store i32 102467, ptr %t1146
  %t1147 = mul i32 268, 4
  %t1148 = getelementptr i8, ptr %t610, i32 %t1147
  store i32 118, ptr %t1148
  %t1149 = mul i32 269, 4
  %t1150 = getelementptr i8, ptr %t610, i32 %t1149
  store i32 132, ptr %t1150
  %t1151 = mul i32 270, 4
  %t1152 = getelementptr i8, ptr %t610, i32 %t1151
  store i32 123859, ptr %t1152
  %t1153 = mul i32 271, 4
  %t1154 = getelementptr i8, ptr %t610, i32 %t1153
  store i32 126342, ptr %t1154
  %t1155 = mul i32 272, 4
  %t1156 = getelementptr i8, ptr %t610, i32 %t1155
  store i32 104, ptr %t1156
  %t1157 = mul i32 273, 4
  %t1158 = getelementptr i8, ptr %t610, i32 %t1157
  store i32 168, ptr %t1158
  %t1159 = mul i32 274, 4
  %t1160 = getelementptr i8, ptr %t610, i32 %t1159
  store i32 175358, ptr %t1160
  %t1161 = mul i32 275, 4
  %t1162 = getelementptr i8, ptr %t610, i32 %t1161
  store i32 142, ptr %t1162
  %t1163 = mul i32 276, 4
  %t1164 = getelementptr i8, ptr %t610, i32 %t1163
  store i32 141, ptr %t1164
  %t1165 = mul i32 277, 4
  %t1166 = getelementptr i8, ptr %t610, i32 %t1165
  store i32 116258, ptr %t1166
  %t1167 = mul i32 278, 4
  %t1168 = getelementptr i8, ptr %t610, i32 %t1167
  store i32 100, ptr %t1168
  %t1169 = mul i32 279, 4
  %t1170 = getelementptr i8, ptr %t610, i32 %t1169
  store i32 140851, ptr %t1170
  %t1171 = mul i32 280, 4
  %t1172 = getelementptr i8, ptr %t610, i32 %t1171
  store i32 121, ptr %t1172
  %t1173 = mul i32 281, 4
  %t1174 = getelementptr i8, ptr %t610, i32 %t1173
  store i32 3, ptr %t1174
  %t1175 = mul i32 282, 4
  %t1176 = getelementptr i8, ptr %t610, i32 %t1175
  store i32 130, ptr %t1176
  %t1177 = mul i32 283, 4
  %t1178 = getelementptr i8, ptr %t610, i32 %t1177
  store i32 195, ptr %t1178
  %t1179 = mul i32 284, 4
  %t1180 = getelementptr i8, ptr %t610, i32 %t1179
  store i32 120, ptr %t1180
  %t1181 = mul i32 285, 4
  %t1182 = getelementptr i8, ptr %t610, i32 %t1181
  store i32 118, ptr %t1182
  %t1183 = mul i32 286, 4
  %t1184 = getelementptr i8, ptr %t610, i32 %t1183
  store i32 113, ptr %t1184
  %t1185 = mul i32 287, 4
  %t1186 = getelementptr i8, ptr %t610, i32 %t1185
  store i32 184, ptr %t1186
  %t1187 = mul i32 288, 4
  %t1188 = getelementptr i8, ptr %t610, i32 %t1187
  store i32 100389, ptr %t1188
  %t1189 = mul i32 289, 4
  %t1190 = getelementptr i8, ptr %t610, i32 %t1189
  store i32 189, ptr %t1190
  %t1191 = mul i32 290, 4
  %t1192 = getelementptr i8, ptr %t610, i32 %t1191
  store i32 128, ptr %t1192
  %t1193 = mul i32 291, 4
  %t1194 = getelementptr i8, ptr %t610, i32 %t1193
  store i32 121, ptr %t1194
  %t1195 = mul i32 292, 4
  %t1196 = getelementptr i8, ptr %t610, i32 %t1195
  store i32 195, ptr %t1196
  %t1197 = mul i32 293, 4
  %t1198 = getelementptr i8, ptr %t610, i32 %t1197
  store i32 1, ptr %t1198
  %t1199 = mul i32 294, 4
  %t1200 = getelementptr i8, ptr %t610, i32 %t1199
  store i32 95, ptr %t1200
  %t1201 = mul i32 295, 4
  %t1202 = getelementptr i8, ptr %t610, i32 %t1201
  store i32 113339, ptr %t1202
  %t1203 = mul i32 296, 4
  %t1204 = getelementptr i8, ptr %t610, i32 %t1203
  store i32 196, ptr %t1204
  %t1205 = mul i32 297, 4
  %t1206 = getelementptr i8, ptr %t610, i32 %t1205
  store i32 5, ptr %t1206
  %t1207 = mul i32 298, 4
  %t1208 = getelementptr i8, ptr %t610, i32 %t1207
  store i32 118, ptr %t1208
  %t1209 = mul i32 299, 4
  %t1210 = getelementptr i8, ptr %t610, i32 %t1209
  store i32 90, ptr %t1210
  %a0.slot1211 = alloca ptr
  %a0.owned1211 = alloca i1
  store ptr %t607, ptr %a0.slot1211
  store i1 true, ptr %a0.owned1211
  %t1212 = call ptr @malloc(i64 1208)
  %t1213 = icmp ne ptr %t1212, null
  br i1 %t1213, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t1214 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1214)
  unreachable
alloc.ok2:
  store i64 300, ptr %t1212
  %t1215 = getelementptr inbounds i8, ptr %t1212, i64 8
  %t1216 = mul i32 0, 4
  %t1217 = getelementptr i8, ptr %t1215, i32 %t1216
  store i32 40, ptr %t1217
  %t1218 = mul i32 1, 4
  %t1219 = getelementptr i8, ptr %t1215, i32 %t1218
  store i32 20, ptr %t1219
  %t1220 = mul i32 2, 4
  %t1221 = getelementptr i8, ptr %t1215, i32 %t1220
  store i32 60, ptr %t1221
  %t1222 = mul i32 3, 4
  %t1223 = getelementptr i8, ptr %t1215, i32 %t1222
  store i32 10, ptr %t1223
  %t1224 = mul i32 4, 4
  %t1225 = getelementptr i8, ptr %t1215, i32 %t1224
  store i32 30, ptr %t1225
  %t1226 = mul i32 5, 4
  %t1227 = getelementptr i8, ptr %t1215, i32 %t1226
  store i32 50, ptr %t1227
  %t1228 = mul i32 6, 4
  %t1229 = getelementptr i8, ptr %t1215, i32 %t1228
  store i32 70, ptr %t1229
  %t1230 = mul i32 7, 4
  %t1231 = getelementptr i8, ptr %t1215, i32 %t1230
  store i32 40, ptr %t1231
  %t1232 = mul i32 8, 4
  %t1233 = getelementptr i8, ptr %t1215, i32 %t1232
  store i32 300, ptr %t1233
  %t1234 = mul i32 9, 4
  %t1235 = getelementptr i8, ptr %t1215, i32 %t1234
  store i32 303, ptr %t1235
  %t1236 = mul i32 10, 4
  %t1237 = getelementptr i8, ptr %t1215, i32 %t1236
  store i32 306, ptr %t1237
  %t1238 = mul i32 11, 4
  %t1239 = getelementptr i8, ptr %t1215, i32 %t1238
  store i32 309, ptr %t1239
  %t1240 = mul i32 12, 4
  %t1241 = getelementptr i8, ptr %t1215, i32 %t1240
  store i32 312, ptr %t1241
  %t1242 = mul i32 13, 4
  %t1243 = getelementptr i8, ptr %t1215, i32 %t1242
  store i32 315, ptr %t1243
  %t1244 = mul i32 14, 4
  %t1245 = getelementptr i8, ptr %t1215, i32 %t1244
  store i32 318, ptr %t1245
  %t1246 = mul i32 15, 4
  %t1247 = getelementptr i8, ptr %t1215, i32 %t1246
  store i32 321, ptr %t1247
  %t1248 = mul i32 16, 4
  %t1249 = getelementptr i8, ptr %t1215, i32 %t1248
  store i32 324, ptr %t1249
  %t1250 = mul i32 17, 4
  %t1251 = getelementptr i8, ptr %t1215, i32 %t1250
  store i32 327, ptr %t1251
  %t1252 = mul i32 18, 4
  %t1253 = getelementptr i8, ptr %t1215, i32 %t1252
  store i32 330, ptr %t1253
  %t1254 = mul i32 19, 4
  %t1255 = getelementptr i8, ptr %t1215, i32 %t1254
  store i32 333, ptr %t1255
  %t1256 = mul i32 20, 4
  %t1257 = getelementptr i8, ptr %t1215, i32 %t1256
  store i32 336, ptr %t1257
  %t1258 = mul i32 21, 4
  %t1259 = getelementptr i8, ptr %t1215, i32 %t1258
  store i32 339, ptr %t1259
  %t1260 = mul i32 22, 4
  %t1261 = getelementptr i8, ptr %t1215, i32 %t1260
  store i32 342, ptr %t1261
  %t1262 = mul i32 23, 4
  %t1263 = getelementptr i8, ptr %t1215, i32 %t1262
  store i32 345, ptr %t1263
  %t1264 = mul i32 24, 4
  %t1265 = getelementptr i8, ptr %t1215, i32 %t1264
  store i32 348, ptr %t1265
  %t1266 = mul i32 25, 4
  %t1267 = getelementptr i8, ptr %t1215, i32 %t1266
  store i32 351, ptr %t1267
  %t1268 = mul i32 26, 4
  %t1269 = getelementptr i8, ptr %t1215, i32 %t1268
  store i32 354, ptr %t1269
  %t1270 = mul i32 27, 4
  %t1271 = getelementptr i8, ptr %t1215, i32 %t1270
  store i32 357, ptr %t1271
  %t1272 = mul i32 28, 4
  %t1273 = getelementptr i8, ptr %t1215, i32 %t1272
  store i32 360, ptr %t1273
  %t1274 = mul i32 29, 4
  %t1275 = getelementptr i8, ptr %t1215, i32 %t1274
  store i32 363, ptr %t1275
  %t1276 = mul i32 30, 4
  %t1277 = getelementptr i8, ptr %t1215, i32 %t1276
  store i32 366, ptr %t1277
  %t1278 = mul i32 31, 4
  %t1279 = getelementptr i8, ptr %t1215, i32 %t1278
  store i32 369, ptr %t1279
  %t1280 = mul i32 32, 4
  %t1281 = getelementptr i8, ptr %t1215, i32 %t1280
  store i32 372, ptr %t1281
  %t1282 = mul i32 33, 4
  %t1283 = getelementptr i8, ptr %t1215, i32 %t1282
  store i32 375, ptr %t1283
  %t1284 = mul i32 34, 4
  %t1285 = getelementptr i8, ptr %t1215, i32 %t1284
  store i32 378, ptr %t1285
  %t1286 = mul i32 35, 4
  %t1287 = getelementptr i8, ptr %t1215, i32 %t1286
  store i32 381, ptr %t1287
  %t1288 = mul i32 36, 4
  %t1289 = getelementptr i8, ptr %t1215, i32 %t1288
  store i32 384, ptr %t1289
  %t1290 = mul i32 37, 4
  %t1291 = getelementptr i8, ptr %t1215, i32 %t1290
  store i32 387, ptr %t1291
  %t1292 = mul i32 38, 4
  %t1293 = getelementptr i8, ptr %t1215, i32 %t1292
  store i32 390, ptr %t1293
  %t1294 = mul i32 39, 4
  %t1295 = getelementptr i8, ptr %t1215, i32 %t1294
  store i32 393, ptr %t1295
  %t1296 = mul i32 40, 4
  %t1297 = getelementptr i8, ptr %t1215, i32 %t1296
  store i32 396, ptr %t1297
  %t1298 = mul i32 41, 4
  %t1299 = getelementptr i8, ptr %t1215, i32 %t1298
  store i32 399, ptr %t1299
  %t1300 = mul i32 42, 4
  %t1301 = getelementptr i8, ptr %t1215, i32 %t1300
  store i32 402, ptr %t1301
  %t1302 = mul i32 43, 4
  %t1303 = getelementptr i8, ptr %t1215, i32 %t1302
  store i32 405, ptr %t1303
  %t1304 = mul i32 44, 4
  %t1305 = getelementptr i8, ptr %t1215, i32 %t1304
  store i32 408, ptr %t1305
  %t1306 = mul i32 45, 4
  %t1307 = getelementptr i8, ptr %t1215, i32 %t1306
  store i32 411, ptr %t1307
  %t1308 = mul i32 46, 4
  %t1309 = getelementptr i8, ptr %t1215, i32 %t1308
  store i32 414, ptr %t1309
  %t1310 = mul i32 47, 4
  %t1311 = getelementptr i8, ptr %t1215, i32 %t1310
  store i32 417, ptr %t1311
  %t1312 = mul i32 48, 4
  %t1313 = getelementptr i8, ptr %t1215, i32 %t1312
  store i32 300, ptr %t1313
  %t1314 = mul i32 49, 4
  %t1315 = getelementptr i8, ptr %t1215, i32 %t1314
  store i32 303, ptr %t1315
  %t1316 = mul i32 50, 4
  %t1317 = getelementptr i8, ptr %t1215, i32 %t1316
  store i32 306, ptr %t1317
  %t1318 = mul i32 51, 4
  %t1319 = getelementptr i8, ptr %t1215, i32 %t1318
  store i32 309, ptr %t1319
  %t1320 = mul i32 52, 4
  %t1321 = getelementptr i8, ptr %t1215, i32 %t1320
  store i32 312, ptr %t1321
  %t1322 = mul i32 53, 4
  %t1323 = getelementptr i8, ptr %t1215, i32 %t1322
  store i32 315, ptr %t1323
  %t1324 = mul i32 54, 4
  %t1325 = getelementptr i8, ptr %t1215, i32 %t1324
  store i32 318, ptr %t1325
  %t1326 = mul i32 55, 4
  %t1327 = getelementptr i8, ptr %t1215, i32 %t1326
  store i32 321, ptr %t1327
  %t1328 = mul i32 56, 4
  %t1329 = getelementptr i8, ptr %t1215, i32 %t1328
  store i32 324, ptr %t1329
  %t1330 = mul i32 57, 4
  %t1331 = getelementptr i8, ptr %t1215, i32 %t1330
  store i32 327, ptr %t1331
  %t1332 = mul i32 58, 4
  %t1333 = getelementptr i8, ptr %t1215, i32 %t1332
  store i32 330, ptr %t1333
  %t1334 = mul i32 59, 4
  %t1335 = getelementptr i8, ptr %t1215, i32 %t1334
  store i32 333, ptr %t1335
  %t1336 = mul i32 60, 4
  %t1337 = getelementptr i8, ptr %t1215, i32 %t1336
  store i32 336, ptr %t1337
  %t1338 = mul i32 61, 4
  %t1339 = getelementptr i8, ptr %t1215, i32 %t1338
  store i32 339, ptr %t1339
  %t1340 = mul i32 62, 4
  %t1341 = getelementptr i8, ptr %t1215, i32 %t1340
  store i32 342, ptr %t1341
  %t1342 = mul i32 63, 4
  %t1343 = getelementptr i8, ptr %t1215, i32 %t1342
  store i32 345, ptr %t1343
  %t1344 = mul i32 64, 4
  %t1345 = getelementptr i8, ptr %t1215, i32 %t1344
  store i32 348, ptr %t1345
  %t1346 = mul i32 65, 4
  %t1347 = getelementptr i8, ptr %t1215, i32 %t1346
  store i32 351, ptr %t1347
  %t1348 = mul i32 66, 4
  %t1349 = getelementptr i8, ptr %t1215, i32 %t1348
  store i32 354, ptr %t1349
  %t1350 = mul i32 67, 4
  %t1351 = getelementptr i8, ptr %t1215, i32 %t1350
  store i32 357, ptr %t1351
  %t1352 = mul i32 68, 4
  %t1353 = getelementptr i8, ptr %t1215, i32 %t1352
  store i32 500, ptr %t1353
  %t1354 = mul i32 69, 4
  %t1355 = getelementptr i8, ptr %t1215, i32 %t1354
  store i32 505, ptr %t1355
  %t1356 = mul i32 70, 4
  %t1357 = getelementptr i8, ptr %t1215, i32 %t1356
  store i32 510, ptr %t1357
  %t1358 = mul i32 71, 4
  %t1359 = getelementptr i8, ptr %t1215, i32 %t1358
  store i32 515, ptr %t1359
  %t1360 = mul i32 72, 4
  %t1361 = getelementptr i8, ptr %t1215, i32 %t1360
  store i32 520, ptr %t1361
  %t1362 = mul i32 73, 4
  %t1363 = getelementptr i8, ptr %t1215, i32 %t1362
  store i32 525, ptr %t1363
  %t1364 = mul i32 74, 4
  %t1365 = getelementptr i8, ptr %t1215, i32 %t1364
  store i32 530, ptr %t1365
  %t1366 = mul i32 75, 4
  %t1367 = getelementptr i8, ptr %t1215, i32 %t1366
  store i32 535, ptr %t1367
  %t1368 = mul i32 76, 4
  %t1369 = getelementptr i8, ptr %t1215, i32 %t1368
  store i32 540, ptr %t1369
  %t1370 = mul i32 77, 4
  %t1371 = getelementptr i8, ptr %t1215, i32 %t1370
  store i32 545, ptr %t1371
  %t1372 = mul i32 78, 4
  %t1373 = getelementptr i8, ptr %t1215, i32 %t1372
  store i32 550, ptr %t1373
  %t1374 = mul i32 79, 4
  %t1375 = getelementptr i8, ptr %t1215, i32 %t1374
  store i32 555, ptr %t1375
  %t1376 = mul i32 80, 4
  %t1377 = getelementptr i8, ptr %t1215, i32 %t1376
  store i32 560, ptr %t1377
  %t1378 = mul i32 81, 4
  %t1379 = getelementptr i8, ptr %t1215, i32 %t1378
  store i32 565, ptr %t1379
  %t1380 = mul i32 82, 4
  %t1381 = getelementptr i8, ptr %t1215, i32 %t1380
  store i32 570, ptr %t1381
  %t1382 = mul i32 83, 4
  %t1383 = getelementptr i8, ptr %t1215, i32 %t1382
  store i32 575, ptr %t1383
  %t1384 = mul i32 84, 4
  %t1385 = getelementptr i8, ptr %t1215, i32 %t1384
  store i32 580, ptr %t1385
  %t1386 = mul i32 85, 4
  %t1387 = getelementptr i8, ptr %t1215, i32 %t1386
  store i32 585, ptr %t1387
  %t1388 = mul i32 86, 4
  %t1389 = getelementptr i8, ptr %t1215, i32 %t1388
  store i32 590, ptr %t1389
  %t1390 = mul i32 87, 4
  %t1391 = getelementptr i8, ptr %t1215, i32 %t1390
  store i32 595, ptr %t1391
  %t1392 = mul i32 88, 4
  %t1393 = getelementptr i8, ptr %t1215, i32 %t1392
  store i32 48, ptr %t1393
  %t1394 = mul i32 89, 4
  %t1395 = getelementptr i8, ptr %t1215, i32 %t1394
  store i32 316, ptr %t1395
  %t1396 = mul i32 90, 4
  %t1397 = getelementptr i8, ptr %t1215, i32 %t1396
  store i32 460, ptr %t1397
  %t1398 = mul i32 91, 4
  %t1399 = getelementptr i8, ptr %t1215, i32 %t1398
  store i32 82, ptr %t1399
  %t1400 = mul i32 92, 4
  %t1401 = getelementptr i8, ptr %t1215, i32 %t1400
  store i32 490, ptr %t1401
  %t1402 = mul i32 93, 4
  %t1403 = getelementptr i8, ptr %t1215, i32 %t1402
  store i32 399, ptr %t1403
  %t1404 = mul i32 94, 4
  %t1405 = getelementptr i8, ptr %t1215, i32 %t1404
  store i32 535, ptr %t1405
  %t1406 = mul i32 95, 4
  %t1407 = getelementptr i8, ptr %t1215, i32 %t1406
  store i32 92, ptr %t1407
  %t1408 = mul i32 96, 4
  %t1409 = getelementptr i8, ptr %t1215, i32 %t1408
  store i32 212, ptr %t1409
  %t1410 = mul i32 97, 4
  %t1411 = getelementptr i8, ptr %t1215, i32 %t1410
  store i32 282, ptr %t1411
  %t1412 = mul i32 98, 4
  %t1413 = getelementptr i8, ptr %t1215, i32 %t1412
  store i32 347, ptr %t1413
  %t1414 = mul i32 99, 4
  %t1415 = getelementptr i8, ptr %t1215, i32 %t1414
  store i32 338, ptr %t1415
  %t1416 = mul i32 100, 4
  %t1417 = getelementptr i8, ptr %t1215, i32 %t1416
  store i32 335, ptr %t1417
  %t1418 = mul i32 101, 4
  %t1419 = getelementptr i8, ptr %t1215, i32 %t1418
  store i32 415, ptr %t1419
  %t1420 = mul i32 102, 4
  %t1421 = getelementptr i8, ptr %t1215, i32 %t1420
  store i32 387, ptr %t1421
  %t1422 = mul i32 103, 4
  %t1423 = getelementptr i8, ptr %t1215, i32 %t1422
  store i32 240, ptr %t1423
  %t1424 = mul i32 104, 4
  %t1425 = getelementptr i8, ptr %t1215, i32 %t1424
  store i32 182, ptr %t1425
  %t1426 = mul i32 105, 4
  %t1427 = getelementptr i8, ptr %t1215, i32 %t1426
  store i32 240, ptr %t1427
  %t1428 = mul i32 106, 4
  %t1429 = getelementptr i8, ptr %t1215, i32 %t1428
  store i32 570, ptr %t1429
  %t1430 = mul i32 107, 4
  %t1431 = getelementptr i8, ptr %t1215, i32 %t1430
  store i32 414, ptr %t1431
  %t1432 = mul i32 108, 4
  %t1433 = getelementptr i8, ptr %t1215, i32 %t1432
  store i32 555, ptr %t1433
  %t1434 = mul i32 109, 4
  %t1435 = getelementptr i8, ptr %t1215, i32 %t1434
  store i32 358, ptr %t1435
  %t1436 = mul i32 110, 4
  %t1437 = getelementptr i8, ptr %t1215, i32 %t1436
  store i32 252, ptr %t1437
  %t1438 = mul i32 111, 4
  %t1439 = getelementptr i8, ptr %t1215, i32 %t1438
  store i32 240, ptr %t1439
  %t1440 = mul i32 112, 4
  %t1441 = getelementptr i8, ptr %t1215, i32 %t1440
  store i32 384, ptr %t1441
  %t1442 = mul i32 113, 4
  %t1443 = getelementptr i8, ptr %t1215, i32 %t1442
  store i32 52, ptr %t1443
  %t1444 = mul i32 114, 4
  %t1445 = getelementptr i8, ptr %t1215, i32 %t1444
  store i32 113, ptr %t1445
  %t1446 = mul i32 115, 4
  %t1447 = getelementptr i8, ptr %t1215, i32 %t1446
  store i32 384, ptr %t1447
  %t1448 = mul i32 116, 4
  %t1449 = getelementptr i8, ptr %t1215, i32 %t1448
  store i32 363, ptr %t1449
  %t1450 = mul i32 117, 4
  %t1451 = getelementptr i8, ptr %t1215, i32 %t1450
  store i32 212, ptr %t1451
  %t1452 = mul i32 118, 4
  %t1453 = getelementptr i8, ptr %t1215, i32 %t1452
  store i32 225, ptr %t1453
  %t1454 = mul i32 119, 4
  %t1455 = getelementptr i8, ptr %t1215, i32 %t1454
  store i32 425, ptr %t1455
  %t1456 = mul i32 120, 4
  %t1457 = getelementptr i8, ptr %t1215, i32 %t1456
  store i32 257, ptr %t1457
  %t1458 = mul i32 121, 4
  %t1459 = getelementptr i8, ptr %t1215, i32 %t1458
  store i32 565, ptr %t1459
  %t1460 = mul i32 122, 4
  %t1461 = getelementptr i8, ptr %t1215, i32 %t1460
  store i32 380, ptr %t1461
  %t1462 = mul i32 123, 4
  %t1463 = getelementptr i8, ptr %t1215, i32 %t1462
  store i32 325, ptr %t1463
  %t1464 = mul i32 124, 4
  %t1465 = getelementptr i8, ptr %t1215, i32 %t1464
  store i32 125, ptr %t1465
  %t1466 = mul i32 125, 4
  %t1467 = getelementptr i8, ptr %t1215, i32 %t1466
  store i32 550, ptr %t1467
  %t1468 = mul i32 126, 4
  %t1469 = getelementptr i8, ptr %t1215, i32 %t1468
  store i32 178, ptr %t1469
  %t1470 = mul i32 127, 4
  %t1471 = getelementptr i8, ptr %t1215, i32 %t1470
  store i32 34, ptr %t1471
  %t1472 = mul i32 128, 4
  %t1473 = getelementptr i8, ptr %t1215, i32 %t1472
  store i32 575, ptr %t1473
  %t1474 = mul i32 129, 4
  %t1475 = getelementptr i8, ptr %t1215, i32 %t1474
  store i32 585, ptr %t1475
  %t1476 = mul i32 130, 4
  %t1477 = getelementptr i8, ptr %t1215, i32 %t1476
  store i32 2, ptr %t1477
  %t1478 = mul i32 131, 4
  %t1479 = getelementptr i8, ptr %t1215, i32 %t1478
  store i32 209, ptr %t1479
  %t1480 = mul i32 132, 4
  %t1481 = getelementptr i8, ptr %t1215, i32 %t1480
  store i32 178, ptr %t1481
  %t1482 = mul i32 133, 4
  %t1483 = getelementptr i8, ptr %t1215, i32 %t1482
  store i32 5, ptr %t1483
  %t1484 = mul i32 134, 4
  %t1485 = getelementptr i8, ptr %t1215, i32 %t1484
  store i32 35, ptr %t1485
  %t1486 = mul i32 135, 4
  %t1487 = getelementptr i8, ptr %t1215, i32 %t1486
  store i32 246, ptr %t1487
  %t1488 = mul i32 136, 4
  %t1489 = getelementptr i8, ptr %t1215, i32 %t1488
  store i32 104, ptr %t1489
  %t1490 = mul i32 137, 4
  %t1491 = getelementptr i8, ptr %t1215, i32 %t1490
  store i32 348, ptr %t1491
  %t1492 = mul i32 138, 4
  %t1493 = getelementptr i8, ptr %t1215, i32 %t1492
  store i32 60, ptr %t1493
  %t1494 = mul i32 139, 4
  %t1495 = getelementptr i8, ptr %t1215, i32 %t1494
  store i32 116, ptr %t1495
  %t1496 = mul i32 140, 4
  %t1497 = getelementptr i8, ptr %t1215, i32 %t1496
  store i32 343, ptr %t1497
  %t1498 = mul i32 141, 4
  %t1499 = getelementptr i8, ptr %t1215, i32 %t1498
  store i32 209, ptr %t1499
  %t1500 = mul i32 142, 4
  %t1501 = getelementptr i8, ptr %t1215, i32 %t1500
  store i32 358, ptr %t1501
  %t1502 = mul i32 143, 4
  %t1503 = getelementptr i8, ptr %t1215, i32 %t1502
  store i32 118, ptr %t1503
  %t1504 = mul i32 144, 4
  %t1505 = getelementptr i8, ptr %t1215, i32 %t1504
  store i32 440, ptr %t1505
  %t1506 = mul i32 145, 4
  %t1507 = getelementptr i8, ptr %t1215, i32 %t1506
  store i32 348, ptr %t1507
  %t1508 = mul i32 146, 4
  %t1509 = getelementptr i8, ptr %t1215, i32 %t1508
  store i32 267, ptr %t1509
  %t1510 = mul i32 147, 4
  %t1511 = getelementptr i8, ptr %t1215, i32 %t1510
  store i32 224, ptr %t1511
  %t1512 = mul i32 148, 4
  %t1513 = getelementptr i8, ptr %t1215, i32 %t1512
  store i32 225, ptr %t1513
  %t1514 = mul i32 149, 4
  %t1515 = getelementptr i8, ptr %t1215, i32 %t1514
  store i32 545, ptr %t1515
  %t1516 = mul i32 150, 4
  %t1517 = getelementptr i8, ptr %t1215, i32 %t1516
  store i32 53, ptr %t1517
  %t1518 = mul i32 151, 4
  %t1519 = getelementptr i8, ptr %t1215, i32 %t1518
  store i32 344, ptr %t1519
  %t1520 = mul i32 152, 4
  %t1521 = getelementptr i8, ptr %t1215, i32 %t1520
  store i32 34, ptr %t1521
  %t1522 = mul i32 153, 4
  %t1523 = getelementptr i8, ptr %t1215, i32 %t1522
  store i32 193, ptr %t1523
  %t1524 = mul i32 154, 4
  %t1525 = getelementptr i8, ptr %t1215, i32 %t1524
  store i32 525, ptr %t1525
  %t1526 = mul i32 155, 4
  %t1527 = getelementptr i8, ptr %t1215, i32 %t1526
  store i32 515, ptr %t1527
  %t1528 = mul i32 156, 4
  %t1529 = getelementptr i8, ptr %t1215, i32 %t1528
  store i32 131, ptr %t1529
  %t1530 = mul i32 157, 4
  %t1531 = getelementptr i8, ptr %t1215, i32 %t1530
  store i32 5, ptr %t1531
  %t1532 = mul i32 158, 4
  %t1533 = getelementptr i8, ptr %t1215, i32 %t1532
  store i32 56, ptr %t1533
  %t1534 = mul i32 159, 4
  %t1535 = getelementptr i8, ptr %t1215, i32 %t1534
  store i32 252, ptr %t1535
  %t1536 = mul i32 160, 4
  %t1537 = getelementptr i8, ptr %t1215, i32 %t1536
  store i32 218, ptr %t1537
  %t1538 = mul i32 161, 4
  %t1539 = getelementptr i8, ptr %t1215, i32 %t1538
  store i32 201, ptr %t1539
  %t1540 = mul i32 162, 4
  %t1541 = getelementptr i8, ptr %t1215, i32 %t1540
  store i32 479, ptr %t1541
  %t1542 = mul i32 163, 4
  %t1543 = getelementptr i8, ptr %t1215, i32 %t1542
  store i32 373, ptr %t1543
  %t1544 = mul i32 164, 4
  %t1545 = getelementptr i8, ptr %t1215, i32 %t1544
  store i32 178, ptr %t1545
  %t1546 = mul i32 165, 4
  %t1547 = getelementptr i8, ptr %t1215, i32 %t1546
  store i32 453, ptr %t1547
  %t1548 = mul i32 166, 4
  %t1549 = getelementptr i8, ptr %t1215, i32 %t1548
  store i32 411, ptr %t1549
  %t1550 = mul i32 167, 4
  %t1551 = getelementptr i8, ptr %t1215, i32 %t1550
  store i32 282, ptr %t1551
  %t1552 = mul i32 168, 4
  %t1553 = getelementptr i8, ptr %t1215, i32 %t1552
  store i32 580, ptr %t1553
  %t1554 = mul i32 169, 4
  %t1555 = getelementptr i8, ptr %t1215, i32 %t1554
  store i32 478, ptr %t1555
  %t1556 = mul i32 170, 4
  %t1557 = getelementptr i8, ptr %t1215, i32 %t1556
  store i32 360, ptr %t1557
  %t1558 = mul i32 171, 4
  %t1559 = getelementptr i8, ptr %t1215, i32 %t1558
  store i32 179, ptr %t1559
  %t1560 = mul i32 172, 4
  %t1561 = getelementptr i8, ptr %t1215, i32 %t1560
  store i32 350, ptr %t1561
  %t1562 = mul i32 173, 4
  %t1563 = getelementptr i8, ptr %t1215, i32 %t1562
  store i32 262, ptr %t1563
  %t1564 = mul i32 174, 4
  %t1565 = getelementptr i8, ptr %t1215, i32 %t1564
  store i32 323, ptr %t1565
  %t1566 = mul i32 175, 4
  %t1567 = getelementptr i8, ptr %t1215, i32 %t1566
  store i32 290, ptr %t1567
  %t1568 = mul i32 176, 4
  %t1569 = getelementptr i8, ptr %t1215, i32 %t1568
  store i32 463, ptr %t1569
  %t1570 = mul i32 177, 4
  %t1571 = getelementptr i8, ptr %t1215, i32 %t1570
  store i32 164, ptr %t1571
  %t1572 = mul i32 178, 4
  %t1573 = getelementptr i8, ptr %t1215, i32 %t1572
  store i32 70, ptr %t1573
  %t1574 = mul i32 179, 4
  %t1575 = getelementptr i8, ptr %t1215, i32 %t1574
  store i32 113, ptr %t1575
  %t1576 = mul i32 180, 4
  %t1577 = getelementptr i8, ptr %t1215, i32 %t1576
  store i32 262, ptr %t1577
  %t1578 = mul i32 181, 4
  %t1579 = getelementptr i8, ptr %t1215, i32 %t1578
  store i32 405, ptr %t1579
  %t1580 = mul i32 182, 4
  %t1581 = getelementptr i8, ptr %t1215, i32 %t1580
  store i32 490, ptr %t1581
  %t1582 = mul i32 183, 4
  %t1583 = getelementptr i8, ptr %t1215, i32 %t1582
  store i32 52, ptr %t1583
  %t1584 = mul i32 184, 4
  %t1585 = getelementptr i8, ptr %t1215, i32 %t1584
  store i32 118, ptr %t1585
  %t1586 = mul i32 185, 4
  %t1587 = getelementptr i8, ptr %t1215, i32 %t1586
  store i32 179, ptr %t1587
  %t1588 = mul i32 186, 4
  %t1589 = getelementptr i8, ptr %t1215, i32 %t1588
  store i32 103, ptr %t1589
  %t1590 = mul i32 187, 4
  %t1591 = getelementptr i8, ptr %t1215, i32 %t1590
  store i32 309, ptr %t1591
  %t1592 = mul i32 188, 4
  %t1593 = getelementptr i8, ptr %t1215, i32 %t1592
  store i32 224, ptr %t1593
  %t1594 = mul i32 189, 4
  %t1595 = getelementptr i8, ptr %t1215, i32 %t1594
  store i32 366, ptr %t1595
  %t1596 = mul i32 190, 4
  %t1597 = getelementptr i8, ptr %t1215, i32 %t1596
  store i32 264, ptr %t1597
  %t1598 = mul i32 191, 4
  %t1599 = getelementptr i8, ptr %t1215, i32 %t1598
  store i32 200, ptr %t1599
  %t1600 = mul i32 192, 4
  %t1601 = getelementptr i8, ptr %t1215, i32 %t1600
  store i32 200, ptr %t1601
  %t1602 = mul i32 193, 4
  %t1603 = getelementptr i8, ptr %t1215, i32 %t1602
  store i32 252, ptr %t1603
  %t1604 = mul i32 194, 4
  %t1605 = getelementptr i8, ptr %t1215, i32 %t1604
  store i32 498, ptr %t1605
  %t1606 = mul i32 195, 4
  %t1607 = getelementptr i8, ptr %t1215, i32 %t1606
  store i32 335, ptr %t1607
  %t1608 = mul i32 196, 4
  %t1609 = getelementptr i8, ptr %t1215, i32 %t1608
  store i32 119, ptr %t1609
  %t1610 = mul i32 197, 4
  %t1611 = getelementptr i8, ptr %t1215, i32 %t1610
  store i32 505, ptr %t1611
  %t1612 = mul i32 198, 4
  %t1613 = getelementptr i8, ptr %t1215, i32 %t1612
  store i32 490, ptr %t1613
  %t1614 = mul i32 199, 4
  %t1615 = getelementptr i8, ptr %t1215, i32 %t1614
  store i32 279, ptr %t1615
  %t1616 = mul i32 200, 4
  %t1617 = getelementptr i8, ptr %t1215, i32 %t1616
  store i32 2, ptr %t1617
  %t1618 = mul i32 201, 4
  %t1619 = getelementptr i8, ptr %t1215, i32 %t1618
  store i32 293, ptr %t1619
  %t1620 = mul i32 202, 4
  %t1621 = getelementptr i8, ptr %t1215, i32 %t1620
  store i32 240, ptr %t1621
  %t1622 = mul i32 203, 4
  %t1623 = getelementptr i8, ptr %t1215, i32 %t1622
  store i32 73, ptr %t1623
  %t1624 = mul i32 204, 4
  %t1625 = getelementptr i8, ptr %t1215, i32 %t1624
  store i32 356, ptr %t1625
  %t1626 = mul i32 205, 4
  %t1627 = getelementptr i8, ptr %t1215, i32 %t1626
  store i32 335, ptr %t1627
  %t1628 = mul i32 206, 4
  %t1629 = getelementptr i8, ptr %t1215, i32 %t1628
  store i32 323, ptr %t1629
  %t1630 = mul i32 207, 4
  %t1631 = getelementptr i8, ptr %t1215, i32 %t1630
  store i32 310, ptr %t1631
  %t1632 = mul i32 208, 4
  %t1633 = getelementptr i8, ptr %t1215, i32 %t1632
  store i32 496, ptr %t1633
  %t1634 = mul i32 209, 4
  %t1635 = getelementptr i8, ptr %t1215, i32 %t1634
  store i32 116, ptr %t1635
  %t1636 = mul i32 210, 4
  %t1637 = getelementptr i8, ptr %t1215, i32 %t1636
  store i32 244, ptr %t1637
  %t1638 = mul i32 211, 4
  %t1639 = getelementptr i8, ptr %t1215, i32 %t1638
  store i32 350, ptr %t1639
  %t1640 = mul i32 212, 4
  %t1641 = getelementptr i8, ptr %t1215, i32 %t1640
  store i32 178, ptr %t1641
  %t1642 = mul i32 213, 4
  %t1643 = getelementptr i8, ptr %t1215, i32 %t1642
  store i32 176, ptr %t1643
  %t1644 = mul i32 214, 4
  %t1645 = getelementptr i8, ptr %t1215, i32 %t1644
  store i32 237, ptr %t1645
  %t1646 = mul i32 215, 4
  %t1647 = getelementptr i8, ptr %t1215, i32 %t1646
  store i32 193, ptr %t1647
  %t1648 = mul i32 216, 4
  %t1649 = getelementptr i8, ptr %t1215, i32 %t1648
  store i32 371, ptr %t1649
  %t1650 = mul i32 217, 4
  %t1651 = getelementptr i8, ptr %t1215, i32 %t1650
  store i32 425, ptr %t1651
  %t1652 = mul i32 218, 4
  %t1653 = getelementptr i8, ptr %t1215, i32 %t1652
  store i32 466, ptr %t1653
  %t1654 = mul i32 219, 4
  %t1655 = getelementptr i8, ptr %t1215, i32 %t1654
  store i32 176, ptr %t1655
  %t1656 = mul i32 220, 4
  %t1657 = getelementptr i8, ptr %t1215, i32 %t1656
  store i32 369, ptr %t1657
  %t1658 = mul i32 221, 4
  %t1659 = getelementptr i8, ptr %t1215, i32 %t1658
  store i32 179, ptr %t1659
  %t1660 = mul i32 222, 4
  %t1661 = getelementptr i8, ptr %t1215, i32 %t1660
  store i32 187, ptr %t1661
  %t1662 = mul i32 223, 4
  %t1663 = getelementptr i8, ptr %t1215, i32 %t1662
  store i32 179, ptr %t1663
  %t1664 = mul i32 224, 4
  %t1665 = getelementptr i8, ptr %t1215, i32 %t1664
  store i32 308, ptr %t1665
  %t1666 = mul i32 225, 4
  %t1667 = getelementptr i8, ptr %t1215, i32 %t1666
  store i32 355, ptr %t1667
  %t1668 = mul i32 226, 4
  %t1669 = getelementptr i8, ptr %t1215, i32 %t1668
  store i32 174, ptr %t1669
  %t1670 = mul i32 227, 4
  %t1671 = getelementptr i8, ptr %t1215, i32 %t1670
  store i32 131, ptr %t1671
  %t1672 = mul i32 228, 4
  %t1673 = getelementptr i8, ptr %t1215, i32 %t1672
  store i32 387, ptr %t1673
  %t1674 = mul i32 229, 4
  %t1675 = getelementptr i8, ptr %t1215, i32 %t1674
  store i32 252, ptr %t1675
  %t1676 = mul i32 230, 4
  %t1677 = getelementptr i8, ptr %t1215, i32 %t1676
  store i32 397, ptr %t1677
  %t1678 = mul i32 231, 4
  %t1679 = getelementptr i8, ptr %t1215, i32 %t1678
  store i32 293, ptr %t1679
  %t1680 = mul i32 232, 4
  %t1681 = getelementptr i8, ptr %t1215, i32 %t1680
  store i32 479, ptr %t1681
  %t1682 = mul i32 233, 4
  %t1683 = getelementptr i8, ptr %t1215, i32 %t1682
  store i32 147, ptr %t1683
  %t1684 = mul i32 234, 4
  %t1685 = getelementptr i8, ptr %t1215, i32 %t1684
  store i32 196, ptr %t1685
  %t1686 = mul i32 235, 4
  %t1687 = getelementptr i8, ptr %t1215, i32 %t1686
  store i32 240, ptr %t1687
  %t1688 = mul i32 236, 4
  %t1689 = getelementptr i8, ptr %t1215, i32 %t1688
  store i32 126, ptr %t1689
  %t1690 = mul i32 237, 4
  %t1691 = getelementptr i8, ptr %t1215, i32 %t1690
  store i32 545, ptr %t1691
  %t1692 = mul i32 238, 4
  %t1693 = getelementptr i8, ptr %t1215, i32 %t1692
  store i32 381, ptr %t1693
  %t1694 = mul i32 239, 4
  %t1695 = getelementptr i8, ptr %t1215, i32 %t1694
  store i32 116, ptr %t1695
  %t1696 = mul i32 240, 4
  %t1697 = getelementptr i8, ptr %t1215, i32 %t1696
  store i32 290, ptr %t1697
  %t1698 = mul i32 241, 4
  %t1699 = getelementptr i8, ptr %t1215, i32 %t1698
  store i32 496, ptr %t1699
  %t1700 = mul i32 242, 4
  %t1701 = getelementptr i8, ptr %t1215, i32 %t1700
  store i32 415, ptr %t1701
  %t1702 = mul i32 243, 4
  %t1703 = getelementptr i8, ptr %t1215, i32 %t1702
  store i32 104, ptr %t1703
  %t1704 = mul i32 244, 4
  %t1705 = getelementptr i8, ptr %t1215, i32 %t1704
  store i32 236, ptr %t1705
  %t1706 = mul i32 245, 4
  %t1707 = getelementptr i8, ptr %t1215, i32 %t1706
  store i32 540, ptr %t1707
  %t1708 = mul i32 246, 4
  %t1709 = getelementptr i8, ptr %t1215, i32 %t1708
  store i32 297, ptr %t1709
  %t1710 = mul i32 247, 4
  %t1711 = getelementptr i8, ptr %t1215, i32 %t1710
  store i32 288, ptr %t1711
  %t1712 = mul i32 248, 4
  %t1713 = getelementptr i8, ptr %t1215, i32 %t1712
  store i32 484, ptr %t1713
  %t1714 = mul i32 249, 4
  %t1715 = getelementptr i8, ptr %t1215, i32 %t1714
  store i32 595, ptr %t1715
  %t1716 = mul i32 250, 4
  %t1717 = getelementptr i8, ptr %t1215, i32 %t1716
  store i32 366, ptr %t1717
  %t1718 = mul i32 251, 4
  %t1719 = getelementptr i8, ptr %t1215, i32 %t1718
  store i32 525, ptr %t1719
  %t1720 = mul i32 252, 4
  %t1721 = getelementptr i8, ptr %t1215, i32 %t1720
  store i32 443, ptr %t1721
  %t1722 = mul i32 253, 4
  %t1723 = getelementptr i8, ptr %t1215, i32 %t1722
  store i32 104, ptr %t1723
  %t1724 = mul i32 254, 4
  %t1725 = getelementptr i8, ptr %t1215, i32 %t1724
  store i32 149, ptr %t1725
  %t1726 = mul i32 255, 4
  %t1727 = getelementptr i8, ptr %t1215, i32 %t1726
  store i32 15, ptr %t1727
  %t1728 = mul i32 256, 4
  %t1729 = getelementptr i8, ptr %t1215, i32 %t1728
  store i32 365, ptr %t1729
  %t1730 = mul i32 257, 4
  %t1731 = getelementptr i8, ptr %t1215, i32 %t1730
  store i32 214, ptr %t1731
  %t1732 = mul i32 258, 4
  %t1733 = getelementptr i8, ptr %t1215, i32 %t1732
  store i32 213, ptr %t1733
  %t1734 = mul i32 259, 4
  %t1735 = getelementptr i8, ptr %t1215, i32 %t1734
  store i32 278, ptr %t1735
  %t1736 = mul i32 260, 4
  %t1737 = getelementptr i8, ptr %t1215, i32 %t1736
  store i32 296, ptr %t1737
  %t1738 = mul i32 261, 4
  %t1739 = getelementptr i8, ptr %t1215, i32 %t1738
  store i32 490, ptr %t1739
  %t1740 = mul i32 262, 4
  %t1741 = getelementptr i8, ptr %t1215, i32 %t1740
  store i32 371, ptr %t1741
  %t1742 = mul i32 263, 4
  %t1743 = getelementptr i8, ptr %t1215, i32 %t1742
  store i32 126, ptr %t1743
  %t1744 = mul i32 264, 4
  %t1745 = getelementptr i8, ptr %t1215, i32 %t1744
  store i32 387, ptr %t1745
  %t1746 = mul i32 265, 4
  %t1747 = getelementptr i8, ptr %t1215, i32 %t1746
  store i32 432, ptr %t1747
  %t1748 = mul i32 266, 4
  %t1749 = getelementptr i8, ptr %t1215, i32 %t1748
  store i32 229, ptr %t1749
  %t1750 = mul i32 267, 4
  %t1751 = getelementptr i8, ptr %t1215, i32 %t1750
  store i32 369, ptr %t1751
  %t1752 = mul i32 268, 4
  %t1753 = getelementptr i8, ptr %t1215, i32 %t1752
  store i32 293, ptr %t1753
  %t1754 = mul i32 269, 4
  %t1755 = getelementptr i8, ptr %t1215, i32 %t1754
  store i32 396, ptr %t1755
  %t1756 = mul i32 270, 4
  %t1757 = getelementptr i8, ptr %t1215, i32 %t1756
  store i32 187, ptr %t1757
  %t1758 = mul i32 271, 4
  %t1759 = getelementptr i8, ptr %t1215, i32 %t1758
  store i32 339, ptr %t1759
  %t1760 = mul i32 272, 4
  %t1761 = getelementptr i8, ptr %t1215, i32 %t1760
  store i32 199, ptr %t1761
  %t1762 = mul i32 273, 4
  %t1763 = getelementptr i8, ptr %t1215, i32 %t1762
  store i32 14, ptr %t1763
  %t1764 = mul i32 274, 4
  %t1765 = getelementptr i8, ptr %t1215, i32 %t1764
  store i32 229, ptr %t1765
  %t1766 = mul i32 275, 4
  %t1767 = getelementptr i8, ptr %t1215, i32 %t1766
  store i32 425, ptr %t1767
  %t1768 = mul i32 276, 4
  %t1769 = getelementptr i8, ptr %t1215, i32 %t1768
  store i32 373, ptr %t1769
  %t1770 = mul i32 277, 4
  %t1771 = getelementptr i8, ptr %t1215, i32 %t1770
  store i32 385, ptr %t1771
  %t1772 = mul i32 278, 4
  %t1773 = getelementptr i8, ptr %t1215, i32 %t1772
  store i32 347, ptr %t1773
  %t1774 = mul i32 279, 4
  %t1775 = getelementptr i8, ptr %t1215, i32 %t1774
  store i32 479, ptr %t1775
  %t1776 = mul i32 280, 4
  %t1777 = getelementptr i8, ptr %t1215, i32 %t1776
  store i32 203, ptr %t1777
  %t1778 = mul i32 281, 4
  %t1779 = getelementptr i8, ptr %t1215, i32 %t1778
  store i32 351, ptr %t1779
  %t1780 = mul i32 282, 4
  %t1781 = getelementptr i8, ptr %t1215, i32 %t1780
  store i32 365, ptr %t1781
  %t1782 = mul i32 283, 4
  %t1783 = getelementptr i8, ptr %t1215, i32 %t1782
  store i32 443, ptr %t1783
  %t1784 = mul i32 284, 4
  %t1785 = getelementptr i8, ptr %t1215, i32 %t1784
  store i32 360, ptr %t1785
  %t1786 = mul i32 285, 4
  %t1787 = getelementptr i8, ptr %t1215, i32 %t1786
  store i32 293, ptr %t1787
  %t1788 = mul i32 286, 4
  %t1789 = getelementptr i8, ptr %t1215, i32 %t1788
  store i32 565, ptr %t1789
  %t1790 = mul i32 287, 4
  %t1791 = getelementptr i8, ptr %t1215, i32 %t1790
  store i32 463, ptr %t1791
  %t1792 = mul i32 288, 4
  %t1793 = getelementptr i8, ptr %t1215, i32 %t1792
  store i32 389, ptr %t1793
  %t1794 = mul i32 289, 4
  %t1795 = getelementptr i8, ptr %t1215, i32 %t1794
  store i32 73, ptr %t1795
  %t1796 = mul i32 290, 4
  %t1797 = getelementptr i8, ptr %t1215, i32 %t1796
  store i32 68, ptr %t1797
  %t1798 = mul i32 291, 4
  %t1799 = getelementptr i8, ptr %t1215, i32 %t1798
  store i32 329, ptr %t1799
  %t1800 = mul i32 292, 4
  %t1801 = getelementptr i8, ptr %t1215, i32 %t1800
  store i32 443, ptr %t1801
  %t1802 = mul i32 293, 4
  %t1803 = getelementptr i8, ptr %t1215, i32 %t1802
  store i32 294, ptr %t1803
  %t1804 = mul i32 294, 4
  %t1805 = getelementptr i8, ptr %t1215, i32 %t1804
  store i32 348, ptr %t1805
  %t1806 = mul i32 295, 4
  %t1807 = getelementptr i8, ptr %t1215, i32 %t1806
  store i32 27, ptr %t1807
  %t1808 = mul i32 296, 4
  %t1809 = getelementptr i8, ptr %t1215, i32 %t1808
  store i32 476, ptr %t1809
  %t1810 = mul i32 297, 4
  %t1811 = getelementptr i8, ptr %t1215, i32 %t1810
  store i32 21, ptr %t1811
  %t1812 = mul i32 298, 4
  %t1813 = getelementptr i8, ptr %t1215, i32 %t1812
  store i32 293, ptr %t1813
  %t1814 = mul i32 299, 4
  %t1815 = getelementptr i8, ptr %t1215, i32 %t1814
  store i32 229, ptr %t1815
  %a1.slot1816 = alloca ptr
  %a1.owned1816 = alloca i1
  store ptr %t1212, ptr %a1.slot1816
  store i1 true, ptr %a1.owned1816
  %t1817 = call ptr @malloc(i64 32)
  %t1818 = icmp ne ptr %t1817, null
  br i1 %t1818, label %alloc.ok3, label %alloc.fail3
alloc.fail3:
  %t1819 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.28, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1819)
  unreachable
alloc.ok3:
  store i64 6, ptr %t1817
  %t1820 = getelementptr inbounds i8, ptr %t1817, i64 8
  %t1821 = mul i32 0, 4
  %t1822 = getelementptr i8, ptr %t1820, i32 %t1821
  store i32 44, ptr %t1822
  %t1823 = mul i32 1, 4
  %t1824 = getelementptr i8, ptr %t1820, i32 %t1823
  store i32 46, ptr %t1824
  %t1825 = mul i32 2, 4
  %t1826 = getelementptr i8, ptr %t1820, i32 %t1825
  store i32 46, ptr %t1826
  %t1827 = mul i32 3, 4
  %t1828 = getelementptr i8, ptr %t1820, i32 %t1827
  store i32 47, ptr %t1828
  %t1829 = mul i32 4, 4
  %t1830 = getelementptr i8, ptr %t1820, i32 %t1829
  store i32 45, ptr %t1830
  %t1831 = mul i32 5, 4
  %t1832 = getelementptr i8, ptr %t1820, i32 %t1831
  store i32 45, ptr %t1832
  %ck_len.slot1833 = alloca ptr
  %ck_len.owned1833 = alloca i1
  store ptr %t1817, ptr %ck_len.slot1833
  store i1 true, ptr %ck_len.owned1833
  %ck.slot1834 = alloca i32
  store i32 0, ptr %ck.slot1834
  %i.slot1835 = alloca i32
  store i32 0, ptr %i.slot1835
  br label %while.cond4
while.cond4:
  %t1836 = load i32, ptr %i.slot1835
  %t1837 = icmp slt i32 %t1836, 300
  br i1 %t1837, label %while.body4, label %while.end4
while.body4:
  %t1838 = load i32, ptr %i.slot1835
  %t1839 = icmp sgt i32 %t1838, 0
  br i1 %t1839, label %and.rhs6, label %and.short6
and.short6:
  br label %and.end6
and.rhs6:
  %t1840 = load i32, ptr %i.slot1835
  %t1842 = icmp ne i32 50, 0
  br i1 %t1842, label %integer.divisor.ok7, label %integer.divisor.fail7
integer.divisor.fail7:
  %t1843 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.29, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1843)
  unreachable
integer.divisor.ok7:
  %t1844 = icmp eq i32 %t1840, -2147483648
  %t1845 = icmp eq i32 50, -1
  %t1846 = and i1 %t1844, %t1845
  %t1847 = xor i1 %t1846, true
  br i1 %t1847, label %integer.overflow.ok8, label %integer.overflow.fail8
integer.overflow.fail8:
  %t1848 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.30, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1848)
  unreachable
integer.overflow.ok8:
  %t1841 = srem i32 %t1840, 50
  %t1849 = icmp eq i32 %t1841, 0
  br label %and.rhs.join6
and.rhs.join6:
  br label %and.end6
and.end6:
  %t1850 = phi i1 [ false, %and.short6 ], [ %t1849, %and.rhs.join6 ]
  br i1 %t1850, label %if.then5, label %if.else5
if.then5:
  %t1851 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t1852 = call i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1851)
  %t1853 = load ptr, ptr %ck_len.slot1833
  %t1854 = load i32, ptr %ck.slot1834
  %t1855 = load i64, ptr %t1853
  %t1856 = zext i32 %t1854 to i64
  %t1857 = icmp ult i64 %t1856, %t1855
  br i1 %t1857, label %bounds.ok10, label %bounds.fail10
bounds.fail10:
  %t1858 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.31, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1858)
  unreachable
bounds.ok10:
  %t1859 = getelementptr inbounds i8, ptr %t1853, i64 8
  %t1860 = mul i32 %t1854, 4
  %t1861 = getelementptr i8, ptr %t1859, i32 %t1860
  %t1862 = load i32, ptr %t1861
  %t1863 = icmp ne i32 %t1852, %t1862
  br i1 %t1863, label %if.then9, label %if.else9
if.then9:
  %t1864 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.32, i32 0, i32 1
  %t1865 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1865, ptr %t1864)
  %t1866 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1866)
  call i32 @putchar(i32 10)
  %t1867 = load i32, ptr %ck.slot1834
  %t1868 = add i32 110, %t1867
  %t1869 = load i1, ptr %ck_len.owned1833
  br i1 %t1869, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t1870 = load ptr, ptr %ck_len.slot1833
  %t1871 = load i64, ptr %t1870
  call void @free(ptr %t1870)
  br label %drop.local.end11
drop.local.end11:
  %t1872 = load i1, ptr %a0.owned1211
  br i1 %t1872, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t1873 = load ptr, ptr %a0.slot1211
  %t1874 = load i64, ptr %t1873
  call void @free(ptr %t1873)
  br label %drop.local.end12
drop.local.end12:
  %t1875 = load i1, ptr %a1.owned1816
  br i1 %t1875, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t1876 = load ptr, ptr %a1.slot1816
  %t1877 = load i64, ptr %t1876
  call void @free(ptr %t1876)
  br label %drop.local.end13
drop.local.end13:
  %t1878 = load i1, ptr %ops.owned606
  br i1 %t1878, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t1879 = load ptr, ptr %ops.slot606
  %t1880 = load i64, ptr %t1879
  call void @free(ptr %t1879)
  br label %drop.local.end14
drop.local.end14:
  %t1881 = load i1, ptr %d.owned1
  br i1 %t1881, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t1882 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1882)
  br label %drop.local.end15
drop.local.end15:
  ret i32 %t1868
if.else9:
  br label %if.end9
if.end9:
  %t1883 = load i32, ptr %ck.slot1834
  %t1884 = add i32 %t1883, 1
  store i32 %t1884, ptr %ck.slot1834
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t1885 = load ptr, ptr %ops.slot606
  %t1886 = load i32, ptr %i.slot1835
  %t1887 = load i64, ptr %t1885
  %t1888 = zext i32 %t1886 to i64
  %t1889 = icmp ult i64 %t1888, %t1887
  br i1 %t1889, label %bounds.ok16, label %bounds.fail16
bounds.fail16:
  %t1890 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.33, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1890)
  unreachable
bounds.ok16:
  %t1891 = getelementptr inbounds i8, ptr %t1885, i64 8
  %t1892 = mul i32 %t1886, 4
  %t1893 = getelementptr i8, ptr %t1891, i32 %t1892
  %t1894 = load i32, ptr %t1893
  %op.slot1895 = alloca i32
  store i32 %t1894, ptr %op.slot1895
  %t1896 = load i32, ptr %op.slot1895
  %t1897 = icmp eq i32 %t1896, 0
  br i1 %t1897, label %or.short18, label %or.rhs18
or.short18:
  br label %or.end18
or.rhs18:
  %t1898 = load i32, ptr %op.slot1895
  %t1899 = icmp eq i32 %t1898, 1
  br label %or.rhs.join18
or.rhs.join18:
  br label %or.end18
or.end18:
  %t1900 = phi i1 [ true, %or.short18 ], [ %t1899, %or.rhs.join18 ]
  br i1 %t1900, label %if.then17, label %if.else17
if.then17:
  %t1901 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t1902 = load ptr, ptr %a0.slot1211
  %t1903 = load i32, ptr %i.slot1835
  %t1904 = load i64, ptr %t1902
  %t1905 = zext i32 %t1903 to i64
  %t1906 = icmp ult i64 %t1905, %t1904
  br i1 %t1906, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t1907 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.34, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1907)
  unreachable
bounds.ok19:
  %t1908 = getelementptr inbounds i8, ptr %t1902, i64 8
  %t1909 = mul i32 %t1903, 4
  %t1910 = getelementptr i8, ptr %t1908, i32 %t1909
  %t1911 = load i32, ptr %t1910
  %t1912 = load ptr, ptr %a1.slot1816
  %t1913 = load i32, ptr %i.slot1835
  %t1914 = load i64, ptr %t1912
  %t1915 = zext i32 %t1913 to i64
  %t1916 = icmp ult i64 %t1915, %t1914
  br i1 %t1916, label %bounds.ok20, label %bounds.fail20
bounds.fail20:
  %t1917 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1917)
  unreachable
bounds.ok20:
  %t1918 = getelementptr inbounds i8, ptr %t1912, i64 8
  %t1919 = mul i32 %t1913, 4
  %t1920 = getelementptr i8, ptr %t1918, i32 %t1919
  %t1921 = load i32, ptr %t1920
  call void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1901, i32 %t1911, i32 %t1921)
  br label %if.end17
if.else17:
  %t1922 = load i32, ptr %op.slot1895
  %t1923 = icmp eq i32 %t1922, 2
  br i1 %t1923, label %if.then21, label %if.else21
if.then21:
  %t1924 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t1925 = load ptr, ptr %a0.slot1211
  %t1926 = load i32, ptr %i.slot1835
  %t1927 = load i64, ptr %t1925
  %t1928 = zext i32 %t1926 to i64
  %t1929 = icmp ult i64 %t1928, %t1927
  br i1 %t1929, label %bounds.ok22, label %bounds.fail22
bounds.fail22:
  %t1930 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.36, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1930)
  unreachable
bounds.ok22:
  %t1931 = getelementptr inbounds i8, ptr %t1925, i64 8
  %t1932 = mul i32 %t1926, 4
  %t1933 = getelementptr i8, ptr %t1931, i32 %t1932
  %t1934 = load i32, ptr %t1933
  %t1935 = call i32 @dictionary_remove$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1924, i32 %t1934)
  %removed.slot1936 = alloca i32
  store i32 %t1935, ptr %removed.slot1936
  %t1937 = load i32, ptr %removed.slot1936
  %t1938 = load ptr, ptr %a1.slot1816
  %t1939 = load i32, ptr %i.slot1835
  %t1940 = load i64, ptr %t1938
  %t1941 = zext i32 %t1939 to i64
  %t1942 = icmp ult i64 %t1941, %t1940
  br i1 %t1942, label %bounds.ok24, label %bounds.fail24
bounds.fail24:
  %t1943 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1943)
  unreachable
bounds.ok24:
  %t1944 = getelementptr inbounds i8, ptr %t1938, i64 8
  %t1945 = mul i32 %t1939, 4
  %t1946 = getelementptr i8, ptr %t1944, i32 %t1945
  %t1947 = load i32, ptr %t1946
  %t1948 = icmp ne i32 %t1937, %t1947
  br i1 %t1948, label %if.then23, label %if.else23
if.then23:
  %t1949 = getelementptr inbounds { i32, [49 x i8] }, ptr @.str.38, i32 0, i32 1
  %t1950 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1950, ptr %t1949)
  %t1951 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1951)
  call i32 @putchar(i32 10)
  %t1952 = load i1, ptr %ck_len.owned1833
  br i1 %t1952, label %drop.local.body25, label %drop.local.end25
drop.local.body25:
  %t1953 = load ptr, ptr %ck_len.slot1833
  %t1954 = load i64, ptr %t1953
  call void @free(ptr %t1953)
  br label %drop.local.end25
drop.local.end25:
  %t1955 = load i1, ptr %a0.owned1211
  br i1 %t1955, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t1956 = load ptr, ptr %a0.slot1211
  %t1957 = load i64, ptr %t1956
  call void @free(ptr %t1956)
  br label %drop.local.end26
drop.local.end26:
  %t1958 = load i1, ptr %a1.owned1816
  br i1 %t1958, label %drop.local.body27, label %drop.local.end27
drop.local.body27:
  %t1959 = load ptr, ptr %a1.slot1816
  %t1960 = load i64, ptr %t1959
  call void @free(ptr %t1959)
  br label %drop.local.end27
drop.local.end27:
  %t1961 = load i1, ptr %ops.owned606
  br i1 %t1961, label %drop.local.body28, label %drop.local.end28
drop.local.body28:
  %t1962 = load ptr, ptr %ops.slot606
  %t1963 = load i64, ptr %t1962
  call void @free(ptr %t1962)
  br label %drop.local.end28
drop.local.end28:
  %t1964 = load i1, ptr %d.owned1
  br i1 %t1964, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t1965 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1965)
  br label %drop.local.end29
drop.local.end29:
  ret i32 130
if.else23:
  br label %if.end23
if.end23:
  br label %if.end21
if.else21:
  %t1966 = load i32, ptr %op.slot1895
  %t1967 = icmp eq i32 %t1966, 3
  br i1 %t1967, label %if.then30, label %if.else30
if.then30:
  %t1968 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t1969 = load ptr, ptr %a0.slot1211
  %t1970 = load i32, ptr %i.slot1835
  %t1971 = load i64, ptr %t1969
  %t1972 = zext i32 %t1970 to i64
  %t1973 = icmp ult i64 %t1972, %t1971
  br i1 %t1973, label %bounds.ok32, label %bounds.fail32
bounds.fail32:
  %t1974 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1974)
  unreachable
bounds.ok32:
  %t1975 = getelementptr inbounds i8, ptr %t1969, i64 8
  %t1976 = mul i32 %t1970, 4
  %t1977 = getelementptr i8, ptr %t1975, i32 %t1976
  %t1978 = load i32, ptr %t1977
  %t1979 = call i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t1968, i32 %t1978)
  %t1980 = load ptr, ptr %a1.slot1816
  %t1981 = load i32, ptr %i.slot1835
  %t1982 = load i64, ptr %t1980
  %t1983 = zext i32 %t1981 to i64
  %t1984 = icmp ult i64 %t1983, %t1982
  br i1 %t1984, label %bounds.ok33, label %bounds.fail33
bounds.fail33:
  %t1985 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.40, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1985)
  unreachable
bounds.ok33:
  %t1986 = getelementptr inbounds i8, ptr %t1980, i64 8
  %t1987 = mul i32 %t1981, 4
  %t1988 = getelementptr i8, ptr %t1986, i32 %t1987
  %t1989 = load i32, ptr %t1988
  %t1990 = icmp ne i32 %t1979, %t1989
  br i1 %t1990, label %if.then31, label %if.else31
if.then31:
  %t1991 = getelementptr inbounds { i32, [43 x i8] }, ptr @.str.41, i32 0, i32 1
  %t1992 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t1992, ptr %t1991)
  %t1993 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t1993)
  call i32 @putchar(i32 10)
  %t1994 = load i1, ptr %ck_len.owned1833
  br i1 %t1994, label %drop.local.body34, label %drop.local.end34
drop.local.body34:
  %t1995 = load ptr, ptr %ck_len.slot1833
  %t1996 = load i64, ptr %t1995
  call void @free(ptr %t1995)
  br label %drop.local.end34
drop.local.end34:
  %t1997 = load i1, ptr %a0.owned1211
  br i1 %t1997, label %drop.local.body35, label %drop.local.end35
drop.local.body35:
  %t1998 = load ptr, ptr %a0.slot1211
  %t1999 = load i64, ptr %t1998
  call void @free(ptr %t1998)
  br label %drop.local.end35
drop.local.end35:
  %t2000 = load i1, ptr %a1.owned1816
  br i1 %t2000, label %drop.local.body36, label %drop.local.end36
drop.local.body36:
  %t2001 = load ptr, ptr %a1.slot1816
  %t2002 = load i64, ptr %t2001
  call void @free(ptr %t2001)
  br label %drop.local.end36
drop.local.end36:
  %t2003 = load i1, ptr %ops.owned606
  br i1 %t2003, label %drop.local.body37, label %drop.local.end37
drop.local.body37:
  %t2004 = load ptr, ptr %ops.slot606
  %t2005 = load i64, ptr %t2004
  call void @free(ptr %t2004)
  br label %drop.local.end37
drop.local.end37:
  %t2006 = load i1, ptr %d.owned1
  br i1 %t2006, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t2007 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2007)
  br label %drop.local.end38
drop.local.end38:
  ret i32 140
if.else31:
  br label %if.end31
if.end31:
  br label %if.end30
if.else30:
  %t2008 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2009 = call %dictionary$s.i32$s.i32$tag.flat_map @__noria_dictionary_clone$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2008)
  %copy.slot2010 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %copy.owned2010 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t2009, ptr %copy.slot2010
  store i1 true, ptr %copy.owned2010
  %t2011 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot2010
  %t2012 = load ptr, ptr %a0.slot1211
  %t2013 = load i32, ptr %i.slot1835
  %t2014 = load i64, ptr %t2012
  %t2015 = zext i32 %t2013 to i64
  %t2016 = icmp ult i64 %t2015, %t2014
  br i1 %t2016, label %bounds.ok39, label %bounds.fail39
bounds.fail39:
  %t2017 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.42, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2017)
  unreachable
bounds.ok39:
  %t2018 = getelementptr inbounds i8, ptr %t2012, i64 8
  %t2019 = mul i32 %t2013, 4
  %t2020 = getelementptr i8, ptr %t2018, i32 %t2019
  %t2021 = load i32, ptr %t2020
  %t2022 = load ptr, ptr %a1.slot1816
  %t2023 = load i32, ptr %i.slot1835
  %t2024 = load i64, ptr %t2022
  %t2025 = zext i32 %t2023 to i64
  %t2026 = icmp ult i64 %t2025, %t2024
  br i1 %t2026, label %bounds.ok40, label %bounds.fail40
bounds.fail40:
  %t2027 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.43, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2027)
  unreachable
bounds.ok40:
  %t2028 = getelementptr inbounds i8, ptr %t2022, i64 8
  %t2029 = mul i32 %t2023, 4
  %t2030 = getelementptr i8, ptr %t2028, i32 %t2029
  %t2031 = load i32, ptr %t2030
  call void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2011, i32 %t2021, i32 %t2031)
  %t2032 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2033 = load ptr, ptr %a0.slot1211
  %t2034 = load i32, ptr %i.slot1835
  %t2035 = load i64, ptr %t2033
  %t2036 = zext i32 %t2034 to i64
  %t2037 = icmp ult i64 %t2036, %t2035
  br i1 %t2037, label %bounds.ok42, label %bounds.fail42
bounds.fail42:
  %t2038 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.44, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2038)
  unreachable
bounds.ok42:
  %t2039 = getelementptr inbounds i8, ptr %t2033, i64 8
  %t2040 = mul i32 %t2034, 4
  %t2041 = getelementptr i8, ptr %t2039, i32 %t2040
  %t2042 = load i32, ptr %t2041
  %t2043 = call i1 @dictionary_contains$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2032, i32 %t2042)
  br i1 %t2043, label %if.then41, label %if.else41
if.then41:
  %t2044 = getelementptr inbounds { i32, [50 x i8] }, ptr @.str.45, i32 0, i32 1
  %t2045 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2045, ptr %t2044)
  %t2046 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t2046)
  call i32 @putchar(i32 10)
  %t2047 = load i1, ptr %copy.owned2010
  br i1 %t2047, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t2048 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2048)
  br label %drop.local.end43
drop.local.end43:
  %t2049 = load i1, ptr %ck_len.owned1833
  br i1 %t2049, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t2050 = load ptr, ptr %ck_len.slot1833
  %t2051 = load i64, ptr %t2050
  call void @free(ptr %t2050)
  br label %drop.local.end44
drop.local.end44:
  %t2052 = load i1, ptr %a0.owned1211
  br i1 %t2052, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t2053 = load ptr, ptr %a0.slot1211
  %t2054 = load i64, ptr %t2053
  call void @free(ptr %t2053)
  br label %drop.local.end45
drop.local.end45:
  %t2055 = load i1, ptr %a1.owned1816
  br i1 %t2055, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t2056 = load ptr, ptr %a1.slot1816
  %t2057 = load i64, ptr %t2056
  call void @free(ptr %t2056)
  br label %drop.local.end46
drop.local.end46:
  %t2058 = load i1, ptr %ops.owned606
  br i1 %t2058, label %drop.local.body47, label %drop.local.end47
drop.local.body47:
  %t2059 = load ptr, ptr %ops.slot606
  %t2060 = load i64, ptr %t2059
  call void @free(ptr %t2059)
  br label %drop.local.end47
drop.local.end47:
  %t2061 = load i1, ptr %d.owned1
  br i1 %t2061, label %drop.local.body48, label %drop.local.end48
drop.local.body48:
  %t2062 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2062)
  br label %drop.local.end48
drop.local.end48:
  ret i32 150
if.else41:
  br label %if.end41
if.end41:
  %t2063 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot2010
  %t2064 = load ptr, ptr %a0.slot1211
  %t2065 = load i32, ptr %i.slot1835
  %t2066 = load i64, ptr %t2064
  %t2067 = zext i32 %t2065 to i64
  %t2068 = icmp ult i64 %t2067, %t2066
  br i1 %t2068, label %bounds.ok50, label %bounds.fail50
bounds.fail50:
  %t2069 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.46, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2069)
  unreachable
bounds.ok50:
  %t2070 = getelementptr inbounds i8, ptr %t2064, i64 8
  %t2071 = mul i32 %t2065, 4
  %t2072 = getelementptr i8, ptr %t2070, i32 %t2071
  %t2073 = load i32, ptr %t2072
  %t2074 = call i1 @dictionary_contains$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2063, i32 %t2073)
  %t2075 = xor i1 %t2074, true
  br i1 %t2075, label %if.then49, label %if.else49
if.then49:
  %t2076 = getelementptr inbounds { i32, [45 x i8] }, ptr @.str.47, i32 0, i32 1
  %t2077 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2077, ptr %t2076)
  %t2078 = load i32, ptr %i.slot1835
  call void @noria_print_int(i32 %t2078)
  call i32 @putchar(i32 10)
  %t2079 = load i1, ptr %copy.owned2010
  br i1 %t2079, label %drop.local.body51, label %drop.local.end51
drop.local.body51:
  %t2080 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2080)
  br label %drop.local.end51
drop.local.end51:
  %t2081 = load i1, ptr %ck_len.owned1833
  br i1 %t2081, label %drop.local.body52, label %drop.local.end52
drop.local.body52:
  %t2082 = load ptr, ptr %ck_len.slot1833
  %t2083 = load i64, ptr %t2082
  call void @free(ptr %t2082)
  br label %drop.local.end52
drop.local.end52:
  %t2084 = load i1, ptr %a0.owned1211
  br i1 %t2084, label %drop.local.body53, label %drop.local.end53
drop.local.body53:
  %t2085 = load ptr, ptr %a0.slot1211
  %t2086 = load i64, ptr %t2085
  call void @free(ptr %t2085)
  br label %drop.local.end53
drop.local.end53:
  %t2087 = load i1, ptr %a1.owned1816
  br i1 %t2087, label %drop.local.body54, label %drop.local.end54
drop.local.body54:
  %t2088 = load ptr, ptr %a1.slot1816
  %t2089 = load i64, ptr %t2088
  call void @free(ptr %t2088)
  br label %drop.local.end54
drop.local.end54:
  %t2090 = load i1, ptr %ops.owned606
  br i1 %t2090, label %drop.local.body55, label %drop.local.end55
drop.local.body55:
  %t2091 = load ptr, ptr %ops.slot606
  %t2092 = load i64, ptr %t2091
  call void @free(ptr %t2091)
  br label %drop.local.end55
drop.local.end55:
  %t2093 = load i1, ptr %d.owned1
  br i1 %t2093, label %drop.local.body56, label %drop.local.end56
drop.local.body56:
  %t2094 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2094)
  br label %drop.local.end56
drop.local.end56:
  ret i32 151
if.else49:
  br label %if.end49
if.end49:
  %t2095 = load i1, ptr %copy.owned2010
  br i1 %t2095, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t2096 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot2010
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2096)
  br label %drop.local.end57
drop.local.end57:
  br label %if.end30
if.end30:
  br label %if.end21
if.end21:
  br label %if.end17
if.end17:
  %t2097 = load i32, ptr %i.slot1835
  %t2098 = add i32 %t2097, 1
  store i32 %t2098, ptr %i.slot1835
  br label %while.cond4
while.end4:
  %t2099 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2100 = call i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2099)
  %t2101 = load ptr, ptr %ck_len.slot1833
  %t2102 = load i32, ptr %ck.slot1834
  %t2103 = load i64, ptr %t2101
  %t2104 = zext i32 %t2102 to i64
  %t2105 = icmp ult i64 %t2104, %t2103
  br i1 %t2105, label %bounds.ok59, label %bounds.fail59
bounds.fail59:
  %t2106 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.48, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2106)
  unreachable
bounds.ok59:
  %t2107 = getelementptr inbounds i8, ptr %t2101, i64 8
  %t2108 = mul i32 %t2102, 4
  %t2109 = getelementptr i8, ptr %t2107, i32 %t2108
  %t2110 = load i32, ptr %t2109
  %t2111 = icmp ne i32 %t2100, %t2110
  br i1 %t2111, label %if.then58, label %if.else58
if.then58:
  %t2112 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.49, i32 0, i32 1
  %t2113 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2113, ptr %t2112)
  call i32 @putchar(i32 10)
  %t2114 = load i1, ptr %ck_len.owned1833
  br i1 %t2114, label %drop.local.body60, label %drop.local.end60
drop.local.body60:
  %t2115 = load ptr, ptr %ck_len.slot1833
  %t2116 = load i64, ptr %t2115
  call void @free(ptr %t2115)
  br label %drop.local.end60
drop.local.end60:
  %t2117 = load i1, ptr %a0.owned1211
  br i1 %t2117, label %drop.local.body61, label %drop.local.end61
drop.local.body61:
  %t2118 = load ptr, ptr %a0.slot1211
  %t2119 = load i64, ptr %t2118
  call void @free(ptr %t2118)
  br label %drop.local.end61
drop.local.end61:
  %t2120 = load i1, ptr %a1.owned1816
  br i1 %t2120, label %drop.local.body62, label %drop.local.end62
drop.local.body62:
  %t2121 = load ptr, ptr %a1.slot1816
  %t2122 = load i64, ptr %t2121
  call void @free(ptr %t2121)
  br label %drop.local.end62
drop.local.end62:
  %t2123 = load i1, ptr %ops.owned606
  br i1 %t2123, label %drop.local.body63, label %drop.local.end63
drop.local.body63:
  %t2124 = load ptr, ptr %ops.slot606
  %t2125 = load i64, ptr %t2124
  call void @free(ptr %t2124)
  br label %drop.local.end63
drop.local.end63:
  %t2126 = load i1, ptr %d.owned1
  br i1 %t2126, label %drop.local.body64, label %drop.local.end64
drop.local.body64:
  %t2127 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2127)
  br label %drop.local.end64
drop.local.end64:
  ret i32 160
if.else58:
  br label %if.end58
if.end58:
  %t2128 = load i1, ptr %ck_len.owned1833
  br i1 %t2128, label %drop.local.body65, label %drop.local.end65
drop.local.body65:
  %t2129 = load ptr, ptr %ck_len.slot1833
  %t2130 = load i64, ptr %t2129
  call void @free(ptr %t2129)
  br label %drop.local.end65
drop.local.end65:
  %t2131 = load i1, ptr %a0.owned1211
  br i1 %t2131, label %drop.local.body66, label %drop.local.end66
drop.local.body66:
  %t2132 = load ptr, ptr %a0.slot1211
  %t2133 = load i64, ptr %t2132
  call void @free(ptr %t2132)
  br label %drop.local.end66
drop.local.end66:
  %t2134 = load i1, ptr %a1.owned1816
  br i1 %t2134, label %drop.local.body67, label %drop.local.end67
drop.local.body67:
  %t2135 = load ptr, ptr %a1.slot1816
  %t2136 = load i64, ptr %t2135
  call void @free(ptr %t2135)
  br label %drop.local.end67
drop.local.end67:
  %t2137 = load i1, ptr %ops.owned606
  br i1 %t2137, label %drop.local.body68, label %drop.local.end68
drop.local.body68:
  %t2138 = load ptr, ptr %ops.slot606
  %t2139 = load i64, ptr %t2138
  call void @free(ptr %t2138)
  br label %drop.local.end68
drop.local.end68:
  %t2140 = load i1, ptr %d.owned1
  br i1 %t2140, label %drop.local.body69, label %drop.local.end69
drop.local.body69:
  %t2141 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2141)
  br label %drop.local.end69
drop.local.end69:
  ret i32 0
}

define i32 @main() {
entry:
  %t0 = call i32 @run_bst()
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
  %t5 = call i32 @run_flat_map()
  ret i32 %t5
}

define ptr @bst_min_node(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 0)
  %left.slot2 = alloca ptr
  store ptr %t1, ptr %left.slot2
  %t3 = load ptr, ptr %left.slot2
  %t4 = call ptr @null_ptr()
  %t5 = call i1 @ptr_eq(ptr %t3, ptr %t4)
  br i1 %t5, label %if.then0, label %if.else0
if.then0:
  %t6 = load ptr, ptr %node
  ret ptr %t6
if.else0:
  br label %if.end0
if.end0:
  %t7 = load ptr, ptr %left.slot2
  %t8 = call ptr @bst_min_node(ptr %t7)
  ret ptr %t8
}

define i32 @key_offset() {
entry:
  ret i32 16
}

define i32 @node_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define i32 @align_up(i32 %value.param, i32 %alignment.param) {
entry:
  %value = alloca i32
  store i32 %value.param, ptr %value
  %alignment = alloca i32
  store i32 %alignment.param, ptr %alignment
  %t0 = load i32, ptr %value
  %t1 = load i32, ptr %alignment
  %t2 = add i32 %t0, %t1
  %t3 = sub i32 %t2, 1
  %t4 = load i32, ptr %alignment
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.50, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.51, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = sdiv i32 %t3, %t4
  %t13 = load i32, ptr %alignment
  %t14 = mul i32 %t5, %t13
  ret i32 %t14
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.52, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  ret ptr %t2
}

define ptr @byte_offset(ptr %p.param, i32 %bytes.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %bytes = alloca i32
  store i32 %bytes.param, ptr %bytes
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %bytes
  %t2 = getelementptr i8, ptr %t0, i32 %t1
  ret ptr %t2
}

define i32 @field_alignment(i32 %size.param) {
entry:
  %size = alloca i32
  store i32 %size.param, ptr %size
  %t0 = load i32, ptr %size
  %t1 = icmp slt i32 %t0, 8
  br i1 %t1, label %if.then0, label %if.else0
if.then0:
  ret i32 8
if.else0:
  br label %if.end0
if.end0:
  %t2 = load i32, ptr %size
  ret i32 %t2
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

define ptr @null_ptr() {
entry:
  %t0 = inttoptr i64 0 to ptr
  ret ptr %t0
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

define i32 @release_bytes(ptr %p.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %t0 = load ptr, ptr %p
  call void @free(ptr %t0)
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

define ptr @chain_alloc_buckets(i32 %bucket_count.param) {
entry:
  %bucket_count = alloca i32
  store i32 %bucket_count.param, ptr %bucket_count
  %t0 = load i32, ptr %bucket_count
  %t1 = mul i32 %t0, 8
  %t2 = call ptr @alloc_bytes(i32 %t1)
  %buckets.slot3 = alloca ptr
  store ptr %t2, ptr %buckets.slot3
  %bucket.slot4 = alloca i32
  store i32 0, ptr %bucket.slot4
  %ignored.slot5 = alloca i32
  store i32 0, ptr %ignored.slot5
  br label %while.cond0
while.cond0:
  %t6 = load i32, ptr %bucket.slot4
  %t7 = load i32, ptr %bucket_count
  %t8 = icmp slt i32 %t6, %t7
  br i1 %t8, label %while.body0, label %while.end0
while.body0:
  %t9 = load ptr, ptr %buckets.slot3
  %t10 = load i32, ptr %bucket.slot4
  %t11 = call ptr @null_ptr()
  %t12 = call i32 @store_ptr_at(ptr %t9, i32 %t10, ptr %t11)
  store i32 %t12, ptr %ignored.slot5
  %t13 = load i32, ptr %bucket.slot4
  %t14 = add i32 %t13, 1
  store i32 %t14, ptr %bucket.slot4
  br label %while.cond0
while.end0:
  %t15 = load ptr, ptr %buckets.slot3
  ret ptr %t15
}

define ptr @chain_bucket_head(ptr %header.param, i32 %hash.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %t0 = load ptr, ptr %header
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 2)
  %t2 = load i32, ptr %hash
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.53, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.54, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = srem i32 %t2, %t4
  %t13 = call ptr @load_ptr_at(ptr %t1, i32 %t5)
  ret ptr %t13
}

define i32 @chain_initial_buckets() {
entry:
  ret i32 8
}

define ptr @chain_new_header(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load ptr, ptr %header.slot1
  %t3 = call i32 @store_i32_at(ptr %t2, i32 0, i32 0)
  %init_len.slot4 = alloca i32
  store i32 %t3, ptr %init_len.slot4
  %t5 = load ptr, ptr %header.slot1
  %t6 = load i32, ptr %key_size
  %t7 = call i32 @store_i32_at(ptr %t5, i32 1, i32 %t6)
  %init_key_size.slot8 = alloca i32
  store i32 %t7, ptr %init_key_size.slot8
  %t9 = load ptr, ptr %header.slot1
  %t10 = load i32, ptr %val_size
  %t11 = call i32 @store_i32_at(ptr %t9, i32 2, i32 %t10)
  %init_val_size.slot12 = alloca i32
  store i32 %t11, ptr %init_val_size.slot12
  %t13 = load ptr, ptr %header.slot1
  %t14 = call i32 @chain_initial_buckets()
  %t15 = call i32 @store_i32_at(ptr %t13, i32 3, i32 %t14)
  %init_count.slot16 = alloca i32
  store i32 %t15, ptr %init_count.slot16
  %t17 = load ptr, ptr %header.slot1
  %t18 = call i32 @chain_initial_buckets()
  %t19 = call ptr @chain_alloc_buckets(i32 %t18)
  %t20 = call i32 @store_ptr_at(ptr %t17, i32 2, ptr %t19)
  %init_buckets.slot21 = alloca i32
  store i32 %t20, ptr %init_buckets.slot21
  %t22 = load ptr, ptr %header.slot1
  ret ptr %t22
}

define i32 @chain_node_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @chain_node_value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @chain_node_hash(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call i32 @load_i32_at(ptr %t0, i32 2)
  ret i32 %t1
}

define i32 @chain_node_key_offset() {
entry:
  ret i32 16
}

define ptr @chain_node_next(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 0)
  ret ptr %t1
}

define i32 @chain_node_value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @chain_node_key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define i32 @chain_rehash(ptr %header.param, i32 %new_count.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %new_count = alloca i32
  store i32 %new_count.param, ptr %new_count
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 3)
  %old_count.slot2 = alloca i32
  store i32 %t1, ptr %old_count.slot2
  %t3 = load ptr, ptr %header
  %t4 = call ptr @load_ptr_at(ptr %t3, i32 2)
  %old_buckets.slot5 = alloca ptr
  store ptr %t4, ptr %old_buckets.slot5
  %t6 = load i32, ptr %new_count
  %t7 = call ptr @chain_alloc_buckets(i32 %t6)
  %new_buckets.slot8 = alloca ptr
  store ptr %t7, ptr %new_buckets.slot8
  %bucket.slot9 = alloca i32
  store i32 0, ptr %bucket.slot9
  %target.slot10 = alloca i32
  store i32 0, ptr %target.slot10
  %t11 = call ptr @null_ptr()
  %node.slot12 = alloca ptr
  store ptr %t11, ptr %node.slot12
  %t13 = call ptr @null_ptr()
  %next.slot14 = alloca ptr
  store ptr %t13, ptr %next.slot14
  %ignored.slot15 = alloca i32
  store i32 0, ptr %ignored.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i32, ptr %bucket.slot9
  %t17 = load i32, ptr %old_count.slot2
  %t18 = icmp slt i32 %t16, %t17
  br i1 %t18, label %while.body0, label %while.end0
while.body0:
  %t19 = load ptr, ptr %old_buckets.slot5
  %t20 = load i32, ptr %bucket.slot9
  %t21 = call ptr @load_ptr_at(ptr %t19, i32 %t20)
  store ptr %t21, ptr %node.slot12
  br label %while.cond1
while.cond1:
  %t22 = load ptr, ptr %node.slot12
  %t23 = call ptr @null_ptr()
  %t24 = call i1 @ptr_eq(ptr %t22, ptr %t23)
  %t25 = xor i1 %t24, true
  br i1 %t25, label %while.body1, label %while.end1
while.body1:
  %t26 = load ptr, ptr %node.slot12
  %t27 = call ptr @chain_node_next(ptr %t26)
  store ptr %t27, ptr %next.slot14
  %t28 = load ptr, ptr %node.slot12
  %t29 = call i32 @chain_node_hash(ptr %t28)
  %t30 = load i32, ptr %new_count
  %t32 = icmp ne i32 %t30, 0
  br i1 %t32, label %integer.divisor.ok2, label %integer.divisor.fail2
integer.divisor.fail2:
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.55, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
integer.divisor.ok2:
  %t34 = icmp eq i32 %t29, -2147483648
  %t35 = icmp eq i32 %t30, -1
  %t36 = and i1 %t34, %t35
  %t37 = xor i1 %t36, true
  br i1 %t37, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t38 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.56, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t38)
  unreachable
integer.overflow.ok3:
  %t31 = srem i32 %t29, %t30
  store i32 %t31, ptr %target.slot10
  %t39 = load ptr, ptr %node.slot12
  %t40 = load ptr, ptr %new_buckets.slot8
  %t41 = load i32, ptr %target.slot10
  %t42 = call ptr @load_ptr_at(ptr %t40, i32 %t41)
  %t43 = call i32 @store_ptr_at(ptr %t39, i32 0, ptr %t42)
  store i32 %t43, ptr %ignored.slot15
  %t44 = load ptr, ptr %new_buckets.slot8
  %t45 = load i32, ptr %target.slot10
  %t46 = load ptr, ptr %node.slot12
  %t47 = call i32 @store_ptr_at(ptr %t44, i32 %t45, ptr %t46)
  store i32 %t47, ptr %ignored.slot15
  %t48 = load ptr, ptr %next.slot14
  store ptr %t48, ptr %node.slot12
  br label %while.cond1
while.end1:
  %t49 = load i32, ptr %bucket.slot9
  %t50 = add i32 %t49, 1
  store i32 %t50, ptr %bucket.slot9
  br label %while.cond0
while.end0:
  %t51 = load ptr, ptr %old_buckets.slot5
  %t52 = call i32 @release_bytes(ptr %t51)
  store i32 %t52, ptr %ignored.slot15
  %t53 = load ptr, ptr %header
  %t54 = load ptr, ptr %new_buckets.slot8
  %t55 = call i32 @store_ptr_at(ptr %t53, i32 2, ptr %t54)
  store i32 %t55, ptr %ignored.slot15
  %t56 = load ptr, ptr %header
  %t57 = load i32, ptr %new_count
  %t58 = call i32 @store_i32_at(ptr %t56, i32 3, i32 %t57)
  ret i32 %t58
}

define i32 @chain_set_bucket_head(ptr %header.param, i32 %hash.param, ptr %node.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %header
  %t1 = call ptr @load_ptr_at(ptr %t0, i32 2)
  %t2 = load i32, ptr %hash
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %t6 = icmp ne i32 %t4, 0
  br i1 %t6, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.57, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.58, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  unreachable
integer.overflow.ok1:
  %t5 = srem i32 %t2, %t4
  %t13 = load ptr, ptr %node
  %t14 = call i32 @store_ptr_at(ptr %t1, i32 %t5, ptr %t13)
  ret i32 %t14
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

define i32 @flat_map_init_table(ptr %table.param, i32 %cap.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_empty()
  %t11 = call i32 @set_slot_status(ptr %t9, i32 %t10)
  %init.slot12 = alloca i32
  store i32 %t11, ptr %init.slot12
  %t13 = load i32, ptr %i.slot0
  %t14 = add i32 %t13, 1
  store i32 %t14, ptr %i.slot0
  br label %while.cond0
while.end0:
  ret i32 0
}

define i32 @set_slot_status(ptr %slot.param, i32 %status.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %status = alloca i32
  store i32 %status.param, ptr %status
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %status
  %t2 = call i32 @store_i32_at(ptr %t0, i32 0, i32 %t1)
  ret i32 %t2
}

define ptr @slot_at(ptr %table.param, i32 %slot_index.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %slot_index = alloca i32
  store i32 %slot_index.param, ptr %slot_index
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load i32, ptr %slot_index
  %t1 = load i32, ptr %stride
  %t2 = mul i32 %t0, %t1
  %bytes.slot3 = alloca i32
  store i32 %t2, ptr %bytes.slot3
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %bytes.slot3
  %t6 = call ptr @byte_offset(ptr %t4, i32 %t5)
  ret ptr %t6
}

define i32 @slot_bytes(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @slot_value_offset(i32 %t0, i32 %t1)
  %t3 = load i32, ptr %val_size
  %t4 = add i32 %t2, %t3
  %t5 = call i32 @align_up(i32 %t4, i32 8)
  ret i32 %t5
}

define i32 @slot_empty() {
entry:
  ret i32 0
}

define i32 @slot_key_offset() {
entry:
  ret i32 8
}

define i32 @slot_occupied() {
entry:
  ret i32 1
}

define i32 @slot_status(ptr %slot.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @load_i32_at(ptr %t0, i32 0)
  ret i32 %t1
}

define i32 @slot_tombstone() {
entry:
  ret i32 2
}

define i32 @slot_value_offset(i32 %key_size.param, i32 %val_size.param) {
entry:
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = call i32 @slot_key_offset()
  %t1 = load i32, ptr %key_size
  %t2 = add i32 %t0, %t1
  %t3 = load i32, ptr %val_size
  %t4 = call i32 @field_alignment(i32 %t3)
  %t5 = call i32 @align_up(i32 %t2, i32 %t4)
  ret i32 %t5
}

define %dictionary$s.i32$s.i32$tag.bst @__noria_dictionary_clone$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %key_size.slot11 = alloca i32
  store i32 %t10, ptr %key_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 2)
  %val_size.slot17 = alloca i32
  store i32 %t16, ptr %val_size.slot17
  %t18 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t19 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %root.slot23 = alloca ptr
  store ptr %t22, ptr %root.slot23
  %t24 = call ptr @alloc_bytes(i32 32)
  %header.slot25 = alloca ptr
  store ptr %t24, ptr %header.slot25
  %t26 = load ptr, ptr %header.slot25
  %t27 = call i32 @store_i32_at(ptr %t26, i32 0, i32 0)
  %init_len.slot28 = alloca i32
  store i32 %t27, ptr %init_len.slot28
  %t29 = load ptr, ptr %header.slot25
  %t30 = load i32, ptr %key_size.slot11
  %t31 = call i32 @store_i32_at(ptr %t29, i32 1, i32 %t30)
  %init_key_size.slot32 = alloca i32
  store i32 %t31, ptr %init_key_size.slot32
  %t33 = load ptr, ptr %header.slot25
  %t34 = load i32, ptr %val_size.slot17
  %t35 = call i32 @store_i32_at(ptr %t33, i32 2, i32 %t34)
  %init_val_size.slot36 = alloca i32
  store i32 %t35, ptr %init_val_size.slot36
  %t37 = load ptr, ptr %header.slot25
  %t38 = call ptr @null_ptr()
  %t39 = call i32 @store_ptr_at(ptr %t37, i32 2, ptr %t38)
  %init_root.slot40 = alloca i32
  store i32 %t39, ptr %init_root.slot40
  %t41 = load ptr, ptr %root.slot23
  %t42 = load i32, ptr %key_size.slot11
  %t43 = load i32, ptr %val_size.slot17
  %t44 = call ptr @bst_clone_node$s.i32$s.i32(ptr %t41, i32 %t42, i32 %t43)
  %new_root.slot45 = alloca ptr
  store ptr %t44, ptr %new_root.slot45
  %t46 = load ptr, ptr %header.slot25
  %t47 = load ptr, ptr %new_root.slot45
  %t48 = call i32 @store_ptr_at(ptr %t46, i32 2, ptr %t47)
  %patch_root.slot49 = alloca i32
  store i32 %t48, ptr %patch_root.slot49
  %t50 = load ptr, ptr %header.slot25
  %t51 = load i32, ptr %len.slot5
  %t52 = call i32 @store_i32_at(ptr %t50, i32 0, i32 %t51)
  %patch_len.slot53 = alloca i32
  store i32 %t52, ptr %patch_len.slot53
  %t54 = alloca %dictionary$s.i32$s.i32$tag.bst
  %t55 = load ptr, ptr %header.slot25
  %t56 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %dictionary$s.i32$s.i32$tag.bst, ptr %t54
  %t58 = load i1, ptr %d.owned
  br i1 %t58, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t59 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t59)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.i32$s.i32$tag.bst %t57
}

define %dictionary$s.i32$s.i32$tag.flat_map @__noria_dictionary_clone$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = call ptr @alloc_bytes(i32 32)
  %header.slot29 = alloca ptr
  store ptr %t28, ptr %header.slot29
  %t30 = load ptr, ptr %header.slot29
  %t31 = call i32 @store_i32_at(ptr %t30, i32 0, i32 0)
  %init_len.slot32 = alloca i32
  store i32 %t31, ptr %init_len.slot32
  %t33 = load ptr, ptr %header.slot29
  %t34 = load i32, ptr %key_size.slot5
  %t35 = call i32 @store_i32_at(ptr %t33, i32 1, i32 %t34)
  %init_key_size.slot36 = alloca i32
  store i32 %t35, ptr %init_key_size.slot36
  %t37 = load ptr, ptr %header.slot29
  %t38 = load i32, ptr %val_size.slot11
  %t39 = call i32 @store_i32_at(ptr %t37, i32 2, i32 %t38)
  %init_val_size.slot40 = alloca i32
  store i32 %t39, ptr %init_val_size.slot40
  %init_cap.slot41 = alloca i32
  store i32 8, ptr %init_cap.slot41
  %t42 = load ptr, ptr %header.slot29
  %t43 = load i32, ptr %init_cap.slot41
  %t44 = call i32 @store_i32_at(ptr %t42, i32 3, i32 %t43)
  %init_cap_store.slot45 = alloca i32
  store i32 %t44, ptr %init_cap_store.slot45
  %t46 = load i32, ptr %init_cap.slot41
  %t47 = load i32, ptr %stride.slot27
  %t48 = mul i32 %t46, %t47
  %table_bytes.slot49 = alloca i32
  store i32 %t48, ptr %table_bytes.slot49
  %t50 = load i32, ptr %table_bytes.slot49
  %t51 = call ptr @alloc_bytes(i32 %t50)
  %new_table.slot52 = alloca ptr
  store ptr %t51, ptr %new_table.slot52
  %t53 = load ptr, ptr %new_table.slot52
  %t54 = load i32, ptr %init_cap.slot41
  %t55 = load i32, ptr %stride.slot27
  %t56 = call i32 @flat_map_init_table(ptr %t53, i32 %t54, i32 %t55)
  %init_table.slot57 = alloca i32
  store i32 %t56, ptr %init_table.slot57
  %t58 = load ptr, ptr %header.slot29
  %t59 = load ptr, ptr %new_table.slot52
  %t60 = call i32 @store_ptr_at(ptr %t58, i32 2, ptr %t59)
  %init_table_ptr.slot61 = alloca i32
  store i32 %t60, ptr %init_table_ptr.slot61
  %t62 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %t62
  %result.slot66 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %result.owned66 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t65, ptr %result.slot66
  store i1 true, ptr %result.owned66
  %i.slot67 = alloca i32
  store i32 0, ptr %i.slot67
  br label %while.cond0
while.cond0:
  %t68 = load i32, ptr %i.slot67
  %t69 = load i32, ptr %cap.slot17
  %t70 = icmp slt i32 %t68, %t69
  br i1 %t70, label %while.body0, label %while.end0
while.body0:
  %t71 = load ptr, ptr %table.slot23
  %t72 = load i32, ptr %i.slot67
  %t73 = load i32, ptr %stride.slot27
  %t74 = call ptr @slot_at(ptr %t71, i32 %t72, i32 %t73)
  %slot.slot75 = alloca ptr
  store ptr %t74, ptr %slot.slot75
  %t76 = load ptr, ptr %slot.slot75
  %t77 = call i32 @slot_status(ptr %t76)
  %t78 = call i32 @slot_occupied()
  %t79 = icmp eq i32 %t77, %t78
  br i1 %t79, label %if.then1, label %if.else1
if.then1:
  %t80 = load ptr, ptr %slot.slot75
  %t81 = load i32, ptr %key_size.slot5
  %t82 = call i32 @slot_key$s.i32(ptr %t80, i32 %t81)
  %key.slot83 = alloca i32
  store i32 %t82, ptr %key.slot83
  %t84 = load ptr, ptr %slot.slot75
  %t85 = load i32, ptr %key_size.slot5
  %t86 = load i32, ptr %val_size.slot11
  %t87 = call i32 @slot_value$s.i32(ptr %t84, i32 %t85, i32 %t86)
  %value.slot88 = alloca i32
  store i32 %t87, ptr %value.slot88
  %t89 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %result.slot66
  %t90 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t89, ptr %t90
  %t91 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t90, i32 0, i32 0
  %t92 = load ptr, ptr %t91
  %t93 = load i32, ptr %key.slot83
  %t94 = load i32, ptr %value.slot88
  %t95 = call i1 @flat_map_insert_slot$s.i32$s.i32(ptr %t92, i32 %t93, i32 %t94)
  %had_key.slot96 = alloca i1
  store i1 %t95, ptr %had_key.slot96
  %t97 = load i1, ptr %had_key.slot96
  %t98 = xor i1 %t97, true
  br i1 %t98, label %if.then2, label %if.else2
if.then2:
  %t99 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %result.slot66
  %t100 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = call i32 @load_i32_at(ptr %t102, i32 0)
  %cur_len.slot104 = alloca i32
  store i32 %t103, ptr %cur_len.slot104
  %t105 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %result.slot66
  %t106 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t105, ptr %t106
  %t107 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t106, i32 0, i32 0
  %t108 = load ptr, ptr %t107
  %t109 = load i32, ptr %cur_len.slot104
  %t110 = add i32 %t109, 1
  %t111 = call i32 @store_i32_at(ptr %t108, i32 0, i32 %t110)
  %inc.slot112 = alloca i32
  store i32 %t111, ptr %inc.slot112
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t113 = load i32, ptr %i.slot67
  %t114 = add i32 %t113, 1
  store i32 %t114, ptr %i.slot67
  br label %while.cond0
while.end0:
  %t115 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %result.slot66
  %t116 = load i1, ptr %result.owned66
  %return.result3 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  br i1 %t116, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %result.owned66
  store %dictionary$s.i32$s.i32$tag.flat_map %t115, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t117 = call %dictionary$s.i32$s.i32$tag.flat_map @__noria_dictionary_clone$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t115)
  store %dictionary$s.i32$s.i32$tag.flat_map %t117, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t118 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %return.result3
  %t119 = load i1, ptr %result.owned66
  br i1 %t119, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t120 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %result.slot66
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t120)
  br label %drop.local.end4
drop.local.end4:
  %t121 = load i1, ptr %d.owned
  br i1 %t121, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t122 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t122)
  br label %drop.local.end5
drop.local.end5:
  ret %dictionary$s.i32$s.i32$tag.flat_map %t118
}

define void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key_size.slot5
  %t20 = load i32, ptr %val_size.slot11
  %t21 = call i32 @bst_drop_node$s.i32$s.i32(ptr %t18, i32 %t19, i32 %t20)
  %drop_tree.slot22 = alloca i32
  store i32 %t21, ptr %drop_tree.slot22
  %t23 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t24 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t23, ptr %t24
  %t25 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t24, i32 0, i32 0
  %t26 = load ptr, ptr %t25
  %t27 = call i32 @release_bytes(ptr %t26)
  %free_header.slot28 = alloca i32
  store i32 %t27, ptr %free_header.slot28
  %t29 = load i1, ptr %d.owned
  br i1 %t29, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t30 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t30)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 2)
  %table.slot23 = alloca ptr
  store ptr %t22, ptr %table.slot23
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = load ptr, ptr %table.slot23
  %t29 = load i32, ptr %cap.slot17
  %t30 = load i32, ptr %key_size.slot5
  %t31 = load i32, ptr %val_size.slot11
  %t32 = load i32, ptr %stride.slot27
  %t33 = call i32 @flat_map_drop_table$s.i32$s.i32(ptr %t28, i32 %t29, i32 %t30, i32 %t31, i32 %t32)
  %drop_table.slot34 = alloca i32
  store i32 %t33, ptr %drop_table.slot34
  %t35 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t36 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t35, ptr %t36
  %t37 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t36, i32 0, i32 0
  %t38 = load ptr, ptr %t37
  %t39 = call i32 @release_bytes(ptr %t38)
  %free_header.slot40 = alloca i32
  store i32 %t39, ptr %free_header.slot40
  %t41 = load i1, ptr %d.owned
  br i1 %t41, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t42 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t42)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define i1 @dictionary_contains$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %root.slot11 = alloca ptr
  store ptr %t10, ptr %root.slot11
  %t12 = load ptr, ptr %root.slot11
  %t13 = load i32, ptr %key
  %t14 = load i32, ptr %key_size.slot5
  %t15 = call i1 @bst_contains_node$s.i32$s.i32(ptr %t12, i32 %t13, i32 %t14)
  %t16 = load i1, ptr %d.owned
  br i1 %t16, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t17 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t17)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t15
}

define i1 @dictionary_contains$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = call i1 @flat_map_contains$s.i32(ptr %t3, i32 %t4)
  %t6 = load i1, ptr %d.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t7)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t5
}

define i32 @dictionary_get$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key
  %t20 = load i32, ptr %key_size.slot5
  %t21 = call ptr @bst_find_node$s.i32$s.i32(ptr %t18, i32 %t19, i32 %t20)
  %node.slot22 = alloca ptr
  store ptr %t21, ptr %node.slot22
  %t23 = load ptr, ptr %node.slot22
  %t24 = call ptr @null_ptr()
  %t25 = call i1 @ptr_eq(ptr %t23, ptr %t24)
  br i1 %t25, label %if.then0, label %if.else0
if.then0:
  %t26 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.59, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t27 = load ptr, ptr %node.slot22
  %t28 = load i32, ptr %key_size.slot5
  %t29 = load i32, ptr %val_size.slot11
  %t30 = call i32 @bst_load_value$s.i32(ptr %t27, i32 %t28, i32 %t29)
  %t31 = load i1, ptr %d.owned
  br i1 %t31, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t32 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t32)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t30
}

define i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load i32, ptr %key
  %t17 = call ptr @flat_map_get_slot$s.i32(ptr %t15, i32 %t16)
  %slot.slot18 = alloca ptr
  store ptr %t17, ptr %slot.slot18
  %t19 = load ptr, ptr %slot.slot18
  %t20 = call ptr @null_ptr()
  %t21 = call i1 @ptr_eq(ptr %t19, ptr %t20)
  br i1 %t21, label %if.then0, label %if.else0
if.then0:
  %t22 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.60, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t22)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t23 = load ptr, ptr %slot.slot18
  %t24 = load i32, ptr %key_size.slot5
  %t25 = load i32, ptr %val_size.slot11
  %t26 = call i32 @flat_map_get_value$s.i32(ptr %t23, i32 %t24, i32 %t25)
  %t27 = load i1, ptr %d.owned
  br i1 %t27, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t28 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t28)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t26
}

define void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param, i32 %key.param, i32 %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key
  %t20 = load i32, ptr %key_size.slot5
  %t21 = call i1 @bst_contains_node$s.i32$s.i32(ptr %t18, i32 %t19, i32 %t20)
  %had_key.slot22 = alloca i1
  store i1 %t21, ptr %had_key.slot22
  %t23 = load ptr, ptr %root.slot17
  %t24 = load i32, ptr %key
  %t25 = load i32, ptr %value
  %t26 = load i32, ptr %key_size.slot5
  %t27 = load i32, ptr %val_size.slot11
  %t28 = call ptr @bst_insert_node$s.i32$s.i32(ptr %t23, i32 %t24, i32 %t25, i32 %t26, i32 %t27)
  %new_root.slot29 = alloca ptr
  store ptr %t28, ptr %new_root.slot29
  %t30 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t31 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t30, ptr %t31
  %t32 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t31, i32 0, i32 0
  %t33 = load ptr, ptr %t32
  %t34 = load ptr, ptr %new_root.slot29
  %t35 = call i32 @store_ptr_at(ptr %t33, i32 2, ptr %t34)
  %patch.slot36 = alloca i32
  store i32 %t35, ptr %patch.slot36
  %t37 = load i1, ptr %had_key.slot22
  %t38 = xor i1 %t37, true
  br i1 %t38, label %if.then0, label %if.else0
if.then0:
  %t39 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t40 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t39, ptr %t40
  %t41 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = call i32 @load_i32_at(ptr %t42, i32 0)
  %len.slot44 = alloca i32
  store i32 %t43, ptr %len.slot44
  %t45 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t46 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t45, ptr %t46
  %t47 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t46, i32 0, i32 0
  %t48 = load ptr, ptr %t47
  %t49 = load i32, ptr %len.slot44
  %t50 = add i32 %t49, 1
  %t51 = call i32 @store_i32_at(ptr %t48, i32 0, i32 %t50)
  %inc.slot52 = alloca i32
  store i32 %t51, ptr %inc.slot52
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t53 = load i1, ptr %d.owned
  br i1 %t53, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t54 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t54)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param, i32 %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load i32, ptr %value
  %t6 = call i1 @flat_map_insert_slot$s.i32$s.i32(ptr %t3, i32 %t4, i32 %t5)
  %had_key.slot7 = alloca i1
  store i1 %t6, ptr %had_key.slot7
  %t8 = load i1, ptr %had_key.slot7
  %t9 = xor i1 %t8, true
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t11 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t10, ptr %t11
  %t12 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t11, i32 0, i32 0
  %t13 = load ptr, ptr %t12
  %t14 = call i32 @load_i32_at(ptr %t13, i32 0)
  %len.slot15 = alloca i32
  store i32 %t14, ptr %len.slot15
  %t16 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t17 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t16, ptr %t17
  %t18 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t17, i32 0, i32 0
  %t19 = load ptr, ptr %t18
  %t20 = load i32, ptr %len.slot15
  %t21 = add i32 %t20, 1
  %t22 = call i32 @store_i32_at(ptr %t19, i32 0, i32 %t21)
  %inc.slot23 = alloca i32
  store i32 %t22, ptr %inc.slot23
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t24 = load i1, ptr %d.owned
  br i1 %t24, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t25 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t25)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define i32 @dictionary_len$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %d.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %d.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %dictionary$s.i32$s.i32$tag.bst @dictionary_new$s.i32$s.i32$tag.bst(i32 %ksample.param, i32 %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample = alloca i32
  store i32 %vsample.param, ptr %vsample
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load ptr, ptr %header.slot1
  %t3 = call i32 @store_i32_at(ptr %t2, i32 0, i32 0)
  %init_len.slot4 = alloca i32
  store i32 %t3, ptr %init_len.slot4
  %t5 = load i32, ptr %ksample
  %t6 = call i32 @type_size$s.i32(i32 %t5)
  %k_size.slot7 = alloca i32
  store i32 %t6, ptr %k_size.slot7
  %t8 = load i32, ptr %vsample
  %t9 = call i32 @type_size$s.i32(i32 %t8)
  %v_size.slot10 = alloca i32
  store i32 %t9, ptr %v_size.slot10
  %t11 = load ptr, ptr %header.slot1
  %t12 = load i32, ptr %k_size.slot7
  %t13 = call i32 @store_i32_at(ptr %t11, i32 1, i32 %t12)
  %init_key_size.slot14 = alloca i32
  store i32 %t13, ptr %init_key_size.slot14
  %t15 = load ptr, ptr %header.slot1
  %t16 = load i32, ptr %v_size.slot10
  %t17 = call i32 @store_i32_at(ptr %t15, i32 2, i32 %t16)
  %init_val_size.slot18 = alloca i32
  store i32 %t17, ptr %init_val_size.slot18
  %t19 = load ptr, ptr %header.slot1
  %t20 = call ptr @null_ptr()
  %t21 = call i32 @store_ptr_at(ptr %t19, i32 2, ptr %t20)
  %init_root.slot22 = alloca i32
  store i32 %t21, ptr %init_root.slot22
  %t23 = alloca %dictionary$s.i32$s.i32$tag.bst
  %t24 = load ptr, ptr %header.slot1
  %t25 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t23, i32 0, i32 0
  store ptr %t24, ptr %t25
  %t26 = load %dictionary$s.i32$s.i32$tag.bst, ptr %t23
  ret %dictionary$s.i32$s.i32$tag.bst %t26
}

define %dictionary$s.i32$s.i32$tag.flat_map @dictionary_new$s.i32$s.i32$tag.flat_map(i32 %ksample.param, i32 %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample = alloca i32
  store i32 %vsample.param, ptr %vsample
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load i32, ptr %ksample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = load i32, ptr %vsample
  %t6 = call i32 @type_size$s.i32(i32 %t5)
  %v_size.slot7 = alloca i32
  store i32 %t6, ptr %v_size.slot7
  %t8 = load ptr, ptr %header.slot1
  %t9 = call i32 @store_i32_at(ptr %t8, i32 0, i32 0)
  %init_len.slot10 = alloca i32
  store i32 %t9, ptr %init_len.slot10
  %t11 = load ptr, ptr %header.slot1
  %t12 = load i32, ptr %k_size.slot4
  %t13 = call i32 @store_i32_at(ptr %t11, i32 1, i32 %t12)
  %init_key_size.slot14 = alloca i32
  store i32 %t13, ptr %init_key_size.slot14
  %t15 = load ptr, ptr %header.slot1
  %t16 = load i32, ptr %v_size.slot7
  %t17 = call i32 @store_i32_at(ptr %t15, i32 2, i32 %t16)
  %init_val_size.slot18 = alloca i32
  store i32 %t17, ptr %init_val_size.slot18
  %init_cap.slot19 = alloca i32
  store i32 8, ptr %init_cap.slot19
  %t20 = load ptr, ptr %header.slot1
  %t21 = load i32, ptr %init_cap.slot19
  %t22 = call i32 @store_i32_at(ptr %t20, i32 3, i32 %t21)
  %init_cap_store.slot23 = alloca i32
  store i32 %t22, ptr %init_cap_store.slot23
  %t24 = load i32, ptr %k_size.slot4
  %t25 = load i32, ptr %v_size.slot7
  %t26 = call i32 @slot_bytes(i32 %t24, i32 %t25)
  %stride.slot27 = alloca i32
  store i32 %t26, ptr %stride.slot27
  %t28 = load i32, ptr %init_cap.slot19
  %t29 = load i32, ptr %stride.slot27
  %t30 = mul i32 %t28, %t29
  %table_bytes.slot31 = alloca i32
  store i32 %t30, ptr %table_bytes.slot31
  %t32 = load i32, ptr %table_bytes.slot31
  %t33 = call ptr @alloc_bytes(i32 %t32)
  %table.slot34 = alloca ptr
  store ptr %t33, ptr %table.slot34
  %t35 = load ptr, ptr %table.slot34
  %t36 = load i32, ptr %init_cap.slot19
  %t37 = load i32, ptr %stride.slot27
  %t38 = call i32 @flat_map_init_table(ptr %t35, i32 %t36, i32 %t37)
  %init_table.slot39 = alloca i32
  store i32 %t38, ptr %init_table.slot39
  %t40 = load ptr, ptr %header.slot1
  %t41 = load ptr, ptr %table.slot34
  %t42 = call i32 @store_ptr_at(ptr %t40, i32 2, ptr %t41)
  %init_table_ptr.slot43 = alloca i32
  store i32 %t42, ptr %init_table_ptr.slot43
  %t44 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %t45 = load ptr, ptr %header.slot1
  %t46 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t44, i32 0, i32 0
  store ptr %t45, ptr %t46
  %t47 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %t44
  ret %dictionary$s.i32$s.i32$tag.flat_map %t47
}

define i32 @dictionary_remove$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key
  %t20 = load i32, ptr %key_size.slot5
  %t21 = call ptr @bst_find_node$s.i32$s.i32(ptr %t18, i32 %t19, i32 %t20)
  %node.slot22 = alloca ptr
  store ptr %t21, ptr %node.slot22
  %t23 = load ptr, ptr %node.slot22
  %t24 = call ptr @null_ptr()
  %t25 = call i1 @ptr_eq(ptr %t23, ptr %t24)
  br i1 %t25, label %if.then0, label %if.else0
if.then0:
  %t26 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.61, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t27 = load ptr, ptr %node.slot22
  %t28 = load i32, ptr %key_size.slot5
  %t29 = load i32, ptr %val_size.slot11
  %t30 = call i32 @bst_load_value$s.i32(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca i32
  store i32 %t30, ptr %value.slot31
  %t32 = load ptr, ptr %root.slot17
  %t33 = load i32, ptr %key
  %t34 = load i32, ptr %key_size.slot5
  %t35 = load i32, ptr %val_size.slot11
  %t36 = call ptr @bst_remove_node$s.i32$s.i32(ptr %t32, i32 %t33, i32 %t34, i32 %t35)
  %new_root.slot37 = alloca ptr
  store ptr %t36, ptr %new_root.slot37
  %t38 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t39 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t38, ptr %t39
  %t40 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t39, i32 0, i32 0
  %t41 = load ptr, ptr %t40
  %t42 = load ptr, ptr %new_root.slot37
  %t43 = call i32 @store_ptr_at(ptr %t41, i32 2, ptr %t42)
  %patch.slot44 = alloca i32
  store i32 %t43, ptr %patch.slot44
  %t45 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t46 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t45, ptr %t46
  %t47 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t46, i32 0, i32 0
  %t48 = load ptr, ptr %t47
  %t49 = call i32 @load_i32_at(ptr %t48, i32 0)
  %len.slot50 = alloca i32
  store i32 %t49, ptr %len.slot50
  %t51 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  %t52 = alloca %dictionary$s.i32$s.i32$tag.bst
  store %dictionary$s.i32$s.i32$tag.bst %t51, ptr %t52
  %t53 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.bst, ptr %t52, i32 0, i32 0
  %t54 = load ptr, ptr %t53
  %t55 = load i32, ptr %len.slot50
  %t56 = sub i32 %t55, 1
  %t57 = call i32 @store_i32_at(ptr %t54, i32 0, i32 %t56)
  %dec.slot58 = alloca i32
  store i32 %t57, ptr %dec.slot58
  %t59 = load i32, ptr %value.slot31
  %t60 = load i1, ptr %d.owned
  br i1 %t60, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t61 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t61)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t59
}

define i32 @dictionary_remove$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = call i32 @flat_map_remove$s.i32$s.i32(ptr %t3, i32 %t4)
  %t6 = load i1, ptr %d.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t7)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t5
}

define ptr @bst_clone_node$s.i32$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t3 = call ptr @null_ptr()
  ret ptr %t3
if.else0:
  br label %if.end0
if.end0:
  %t4 = load ptr, ptr %node
  %t5 = call i32 @bst_load_key$s.i32(ptr %t4)
  %key.slot6 = alloca i32
  store i32 %t5, ptr %key.slot6
  %t7 = load ptr, ptr %node
  %t8 = load i32, ptr %key_size
  %t9 = load i32, ptr %val_size
  %t10 = call i32 @bst_load_value$s.i32(ptr %t7, i32 %t8, i32 %t9)
  %value.slot11 = alloca i32
  store i32 %t10, ptr %value.slot11
  %t12 = load i32, ptr %key.slot6
  %t13 = load i32, ptr %value.slot11
  %t14 = load i32, ptr %key_size
  %t15 = load i32, ptr %val_size
  %t16 = call ptr @bst_new_node$s.i32$s.i32(i32 %t12, i32 %t13, i32 %t14, i32 %t15)
  %new_node.slot17 = alloca ptr
  store ptr %t16, ptr %new_node.slot17
  %t18 = load ptr, ptr %node
  %t19 = call ptr @load_ptr_at(ptr %t18, i32 0)
  %left.slot20 = alloca ptr
  store ptr %t19, ptr %left.slot20
  %t21 = load ptr, ptr %node
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %right.slot23 = alloca ptr
  store ptr %t22, ptr %right.slot23
  %t24 = load ptr, ptr %left.slot20
  %t25 = load i32, ptr %key_size
  %t26 = load i32, ptr %val_size
  %t27 = call ptr @bst_clone_node$s.i32$s.i32(ptr %t24, i32 %t25, i32 %t26)
  %new_left.slot28 = alloca ptr
  store ptr %t27, ptr %new_left.slot28
  %t29 = load ptr, ptr %right.slot23
  %t30 = load i32, ptr %key_size
  %t31 = load i32, ptr %val_size
  %t32 = call ptr @bst_clone_node$s.i32$s.i32(ptr %t29, i32 %t30, i32 %t31)
  %new_right.slot33 = alloca ptr
  store ptr %t32, ptr %new_right.slot33
  %t34 = load ptr, ptr %new_node.slot17
  %t35 = load ptr, ptr %new_left.slot28
  %t36 = call i32 @store_ptr_at(ptr %t34, i32 0, ptr %t35)
  %patch_left.slot37 = alloca i32
  store i32 %t36, ptr %patch_left.slot37
  %t38 = load ptr, ptr %new_node.slot17
  %t39 = load ptr, ptr %new_right.slot33
  %t40 = call i32 @store_ptr_at(ptr %t38, i32 1, ptr %t39)
  %patch_right.slot41 = alloca i32
  store i32 %t40, ptr %patch_right.slot41
  %t42 = load ptr, ptr %new_node.slot17
  ret ptr %t42
}

define i1 @bst_contains_node$s.i32$s.i32(ptr %node.param, i32 %key.param, i32 %key_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  ret i1 false
if.else0:
  br label %if.end0
if.end0:
  %t3 = load ptr, ptr %node
  %t4 = call i32 @bst_load_key$s.i32(ptr %t3)
  %node_key.slot5 = alloca i32
  store i32 %t4, ptr %node_key.slot5
  %t6 = load i32, ptr %key
  %t7 = load i32, ptr %node_key.slot5
  %t8 = icmp eq i32 %t6, %t7
  br i1 %t8, label %if.then1, label %if.else1
if.then1:
  ret i1 true
if.else1:
  br label %if.end1
if.end1:
  %t9 = load i32, ptr %key
  %t10 = load i32, ptr %node_key.slot5
  %t11 = icmp slt i32 %t9, %t10
  br i1 %t11, label %if.then2, label %if.else2
if.then2:
  %t12 = load ptr, ptr %node
  %t13 = call ptr @load_ptr_at(ptr %t12, i32 0)
  %left.slot14 = alloca ptr
  store ptr %t13, ptr %left.slot14
  %t15 = load ptr, ptr %left.slot14
  %t16 = load i32, ptr %key
  %t17 = load i32, ptr %key_size
  %t18 = call i1 @bst_contains_node$s.i32$s.i32(ptr %t15, i32 %t16, i32 %t17)
  ret i1 %t18
if.else2:
  br label %if.end2
if.end2:
  %t19 = load ptr, ptr %node
  %t20 = call ptr @load_ptr_at(ptr %t19, i32 1)
  %right.slot21 = alloca ptr
  store ptr %t20, ptr %right.slot21
  %t22 = load ptr, ptr %right.slot21
  %t23 = load i32, ptr %key
  %t24 = load i32, ptr %key_size
  %t25 = call i1 @bst_contains_node$s.i32$s.i32(ptr %t22, i32 %t23, i32 %t24)
  ret i1 %t25
}

define i32 @bst_drop_node$s.i32$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  ret i32 0
if.else0:
  br label %if.end0
if.end0:
  %t3 = load ptr, ptr %node
  %t4 = call ptr @load_ptr_at(ptr %t3, i32 0)
  %left.slot5 = alloca ptr
  store ptr %t4, ptr %left.slot5
  %t6 = load ptr, ptr %node
  %t7 = call ptr @load_ptr_at(ptr %t6, i32 1)
  %right.slot8 = alloca ptr
  store ptr %t7, ptr %right.slot8
  %t9 = load ptr, ptr %left.slot5
  %t10 = load i32, ptr %key_size
  %t11 = load i32, ptr %val_size
  %t12 = call i32 @bst_drop_node$s.i32$s.i32(ptr %t9, i32 %t10, i32 %t11)
  %drop_left.slot13 = alloca i32
  store i32 %t12, ptr %drop_left.slot13
  %t14 = load ptr, ptr %right.slot8
  %t15 = load i32, ptr %key_size
  %t16 = load i32, ptr %val_size
  %t17 = call i32 @bst_drop_node$s.i32$s.i32(ptr %t14, i32 %t15, i32 %t16)
  %drop_right.slot18 = alloca i32
  store i32 %t17, ptr %drop_right.slot18
  %t19 = load ptr, ptr %node
  %t20 = call i32 @bst_load_key$s.i32(ptr %t19)
  %key.slot21 = alloca i32
  store i32 %t20, ptr %key.slot21
  %t22 = load ptr, ptr %node
  %t23 = call i32 @key_offset()
  %t24 = call ptr @byte_offset(ptr %t22, i32 %t23)
  %key_ptr.slot25 = alloca ptr
  store ptr %t24, ptr %key_ptr.slot25
  %t26 = load ptr, ptr %key_ptr.slot25
  %t27 = load i32, ptr %key.slot21
  %t28 = call i32 @drop_witness$s.i32(ptr %t26, i32 0, i32 %t27)
  %drop_key.slot29 = alloca i32
  store i32 %t28, ptr %drop_key.slot29
  %t30 = load ptr, ptr %node
  %t31 = load i32, ptr %key_size
  %t32 = load i32, ptr %val_size
  %t33 = call i32 @bst_load_value$s.i32(ptr %t30, i32 %t31, i32 %t32)
  %value.slot34 = alloca i32
  store i32 %t33, ptr %value.slot34
  %t35 = load ptr, ptr %node
  %t36 = load i32, ptr %key_size
  %t37 = load i32, ptr %val_size
  %t38 = call i32 @value_offset(i32 %t36, i32 %t37)
  %t39 = call ptr @byte_offset(ptr %t35, i32 %t38)
  %val_ptr.slot40 = alloca ptr
  store ptr %t39, ptr %val_ptr.slot40
  %t41 = load ptr, ptr %val_ptr.slot40
  %t42 = load i32, ptr %value.slot34
  %t43 = call i32 @drop_witness$s.i32(ptr %t41, i32 0, i32 %t42)
  %drop_val.slot44 = alloca i32
  store i32 %t43, ptr %drop_val.slot44
  %t45 = load ptr, ptr %node
  %t46 = call i32 @release_bytes(ptr %t45)
  %free0.slot47 = alloca i32
  store i32 %t46, ptr %free0.slot47
  ret i32 0
}

define ptr @bst_find_node$s.i32$s.i32(ptr %node.param, i32 %key.param, i32 %key_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t3 = call ptr @null_ptr()
  ret ptr %t3
if.else0:
  br label %if.end0
if.end0:
  %t4 = load ptr, ptr %node
  %t5 = call i32 @bst_load_key$s.i32(ptr %t4)
  %node_key.slot6 = alloca i32
  store i32 %t5, ptr %node_key.slot6
  %t7 = load i32, ptr %key
  %t8 = load i32, ptr %node_key.slot6
  %t9 = icmp eq i32 %t7, %t8
  br i1 %t9, label %if.then1, label %if.else1
if.then1:
  %t10 = load ptr, ptr %node
  ret ptr %t10
if.else1:
  br label %if.end1
if.end1:
  %t11 = load i32, ptr %key
  %t12 = load i32, ptr %node_key.slot6
  %t13 = icmp slt i32 %t11, %t12
  br i1 %t13, label %if.then2, label %if.else2
if.then2:
  %t14 = load ptr, ptr %node
  %t15 = call ptr @load_ptr_at(ptr %t14, i32 0)
  %left.slot16 = alloca ptr
  store ptr %t15, ptr %left.slot16
  %t17 = load ptr, ptr %left.slot16
  %t18 = load i32, ptr %key
  %t19 = load i32, ptr %key_size
  %t20 = call ptr @bst_find_node$s.i32$s.i32(ptr %t17, i32 %t18, i32 %t19)
  ret ptr %t20
if.else2:
  br label %if.end2
if.end2:
  %t21 = load ptr, ptr %node
  %t22 = call ptr @load_ptr_at(ptr %t21, i32 1)
  %right.slot23 = alloca ptr
  store ptr %t22, ptr %right.slot23
  %t24 = load ptr, ptr %right.slot23
  %t25 = load i32, ptr %key
  %t26 = load i32, ptr %key_size
  %t27 = call ptr @bst_find_node$s.i32$s.i32(ptr %t24, i32 %t25, i32 %t26)
  ret ptr %t27
}

define ptr @bst_insert_node$s.i32$s.i32(ptr %node.param, i32 %key.param, i32 %value.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t3 = load i32, ptr %key
  %t4 = load i32, ptr %value
  %t5 = load i32, ptr %key_size
  %t6 = load i32, ptr %val_size
  %t7 = call ptr @bst_new_node$s.i32$s.i32(i32 %t3, i32 %t4, i32 %t5, i32 %t6)
  ret ptr %t7
if.else0:
  br label %if.end0
if.end0:
  %t8 = load ptr, ptr %node
  %t9 = call i32 @bst_load_key$s.i32(ptr %t8)
  %node_key.slot10 = alloca i32
  store i32 %t9, ptr %node_key.slot10
  %t11 = load i32, ptr %key
  %t12 = load i32, ptr %node_key.slot10
  %t13 = icmp eq i32 %t11, %t12
  br i1 %t13, label %if.then1, label %if.else1
if.then1:
  %t14 = load ptr, ptr %node
  %t15 = load i32, ptr %key_size
  %t16 = load i32, ptr %val_size
  %t17 = call i32 @bst_load_value$s.i32(ptr %t14, i32 %t15, i32 %t16)
  %old_value.slot18 = alloca i32
  store i32 %t17, ptr %old_value.slot18
  %t19 = load ptr, ptr %node
  %t20 = load i32, ptr %key_size
  %t21 = load i32, ptr %val_size
  %t22 = call i32 @value_offset(i32 %t20, i32 %t21)
  %t23 = call ptr @byte_offset(ptr %t19, i32 %t22)
  %val_ptr.slot24 = alloca ptr
  store ptr %t23, ptr %val_ptr.slot24
  %t25 = load ptr, ptr %val_ptr.slot24
  %t26 = load i32, ptr %old_value.slot18
  %t27 = call i32 @drop_witness$s.i32(ptr %t25, i32 0, i32 %t26)
  %drop_val.slot28 = alloca i32
  store i32 %t27, ptr %drop_val.slot28
  %t29 = load ptr, ptr %node
  %t30 = load i32, ptr %key_size
  %t31 = load i32, ptr %val_size
  %t32 = load i32, ptr %value
  %t33 = call i32 @bst_store_value$s.i32(ptr %t29, i32 %t30, i32 %t31, i32 %t32)
  %upsert.slot34 = alloca i32
  store i32 %t33, ptr %upsert.slot34
  %t35 = load ptr, ptr %node
  ret ptr %t35
if.else1:
  br label %if.end1
if.end1:
  %t36 = load i32, ptr %key
  %t37 = load i32, ptr %node_key.slot10
  %t38 = icmp slt i32 %t36, %t37
  br i1 %t38, label %if.then2, label %if.else2
if.then2:
  %t39 = load ptr, ptr %node
  %t40 = call ptr @load_ptr_at(ptr %t39, i32 0)
  %left.slot41 = alloca ptr
  store ptr %t40, ptr %left.slot41
  %t42 = load ptr, ptr %left.slot41
  %t43 = load i32, ptr %key
  %t44 = load i32, ptr %value
  %t45 = load i32, ptr %key_size
  %t46 = load i32, ptr %val_size
  %t47 = call ptr @bst_insert_node$s.i32$s.i32(ptr %t42, i32 %t43, i32 %t44, i32 %t45, i32 %t46)
  %new_left.slot48 = alloca ptr
  store ptr %t47, ptr %new_left.slot48
  %t49 = load ptr, ptr %node
  %t50 = load ptr, ptr %new_left.slot48
  %t51 = call i32 @store_ptr_at(ptr %t49, i32 0, ptr %t50)
  %patch.slot52 = alloca i32
  store i32 %t51, ptr %patch.slot52
  %t53 = load ptr, ptr %node
  ret ptr %t53
if.else2:
  br label %if.end2
if.end2:
  %t54 = load ptr, ptr %node
  %t55 = call ptr @load_ptr_at(ptr %t54, i32 1)
  %right.slot56 = alloca ptr
  store ptr %t55, ptr %right.slot56
  %t57 = load ptr, ptr %right.slot56
  %t58 = load i32, ptr %key
  %t59 = load i32, ptr %value
  %t60 = load i32, ptr %key_size
  %t61 = load i32, ptr %val_size
  %t62 = call ptr @bst_insert_node$s.i32$s.i32(ptr %t57, i32 %t58, i32 %t59, i32 %t60, i32 %t61)
  %new_right.slot63 = alloca ptr
  store ptr %t62, ptr %new_right.slot63
  %t64 = load ptr, ptr %node
  %t65 = load ptr, ptr %new_right.slot63
  %t66 = call i32 @store_ptr_at(ptr %t64, i32 1, ptr %t65)
  %patch.slot67 = alloca i32
  store i32 %t66, ptr %patch.slot67
  %t68 = load ptr, ptr %node
  ret ptr %t68
}

define i32 @bst_load_value$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = call i32 @load_at$s.i32(ptr %t4, i32 0)
  ret i32 %t5
}

define ptr @bst_remove_node$s.i32$s.i32(ptr %node.param, i32 %key.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call ptr @null_ptr()
  %t2 = call i1 @ptr_eq(ptr %t0, ptr %t1)
  br i1 %t2, label %if.then0, label %if.else0
if.then0:
  %t3 = call ptr @null_ptr()
  ret ptr %t3
if.else0:
  br label %if.end0
if.end0:
  %t4 = load ptr, ptr %node
  %t5 = call i32 @bst_load_key$s.i32(ptr %t4)
  %node_key.slot6 = alloca i32
  store i32 %t5, ptr %node_key.slot6
  %t7 = load i32, ptr %key
  %t8 = load i32, ptr %node_key.slot6
  %t9 = icmp slt i32 %t7, %t8
  br i1 %t9, label %if.then1, label %if.else1
if.then1:
  %t10 = load ptr, ptr %node
  %t11 = call ptr @load_ptr_at(ptr %t10, i32 0)
  %left.slot12 = alloca ptr
  store ptr %t11, ptr %left.slot12
  %t13 = load ptr, ptr %left.slot12
  %t14 = load i32, ptr %key
  %t15 = load i32, ptr %key_size
  %t16 = load i32, ptr %val_size
  %t17 = call ptr @bst_remove_node$s.i32$s.i32(ptr %t13, i32 %t14, i32 %t15, i32 %t16)
  %new_left.slot18 = alloca ptr
  store ptr %t17, ptr %new_left.slot18
  %t19 = load ptr, ptr %node
  %t20 = load ptr, ptr %new_left.slot18
  %t21 = call i32 @store_ptr_at(ptr %t19, i32 0, ptr %t20)
  %patch.slot22 = alloca i32
  store i32 %t21, ptr %patch.slot22
  %t23 = load ptr, ptr %node
  ret ptr %t23
if.else1:
  br label %if.end1
if.end1:
  %t24 = load i32, ptr %key
  %t25 = load i32, ptr %node_key.slot6
  %t26 = icmp sgt i32 %t24, %t25
  br i1 %t26, label %if.then2, label %if.else2
if.then2:
  %t27 = load ptr, ptr %node
  %t28 = call ptr @load_ptr_at(ptr %t27, i32 1)
  %right.slot29 = alloca ptr
  store ptr %t28, ptr %right.slot29
  %t30 = load ptr, ptr %right.slot29
  %t31 = load i32, ptr %key
  %t32 = load i32, ptr %key_size
  %t33 = load i32, ptr %val_size
  %t34 = call ptr @bst_remove_node$s.i32$s.i32(ptr %t30, i32 %t31, i32 %t32, i32 %t33)
  %new_right.slot35 = alloca ptr
  store ptr %t34, ptr %new_right.slot35
  %t36 = load ptr, ptr %node
  %t37 = load ptr, ptr %new_right.slot35
  %t38 = call i32 @store_ptr_at(ptr %t36, i32 1, ptr %t37)
  %patch.slot39 = alloca i32
  store i32 %t38, ptr %patch.slot39
  %t40 = load ptr, ptr %node
  ret ptr %t40
if.else2:
  br label %if.end2
if.end2:
  %t41 = load ptr, ptr %node
  %t42 = call ptr @load_ptr_at(ptr %t41, i32 0)
  %left.slot43 = alloca ptr
  store ptr %t42, ptr %left.slot43
  %t44 = load ptr, ptr %node
  %t45 = call ptr @load_ptr_at(ptr %t44, i32 1)
  %right.slot46 = alloca ptr
  store ptr %t45, ptr %right.slot46
  %t47 = load ptr, ptr %left.slot43
  %t48 = call ptr @null_ptr()
  %t49 = call i1 @ptr_eq(ptr %t47, ptr %t48)
  br i1 %t49, label %if.then3, label %if.else3
if.then3:
  %t50 = load ptr, ptr %node
  %t51 = call i32 @key_offset()
  %t52 = call ptr @byte_offset(ptr %t50, i32 %t51)
  %key_ptr.slot53 = alloca ptr
  store ptr %t52, ptr %key_ptr.slot53
  %t54 = load ptr, ptr %key_ptr.slot53
  %t55 = load i32, ptr %node_key.slot6
  %t56 = call i32 @drop_witness$s.i32(ptr %t54, i32 0, i32 %t55)
  %drop_key.slot57 = alloca i32
  store i32 %t56, ptr %drop_key.slot57
  %t58 = load ptr, ptr %node
  %t59 = load i32, ptr %key_size
  %t60 = load i32, ptr %val_size
  %t61 = call i32 @bst_load_value$s.i32(ptr %t58, i32 %t59, i32 %t60)
  %leaf_value.slot62 = alloca i32
  store i32 %t61, ptr %leaf_value.slot62
  %t63 = load ptr, ptr %node
  %t64 = load i32, ptr %key_size
  %t65 = load i32, ptr %val_size
  %t66 = call i32 @value_offset(i32 %t64, i32 %t65)
  %t67 = call ptr @byte_offset(ptr %t63, i32 %t66)
  %val_ptr.slot68 = alloca ptr
  store ptr %t67, ptr %val_ptr.slot68
  %t69 = load ptr, ptr %val_ptr.slot68
  %t70 = load i32, ptr %leaf_value.slot62
  %t71 = call i32 @drop_witness$s.i32(ptr %t69, i32 0, i32 %t70)
  %drop_val.slot72 = alloca i32
  store i32 %t71, ptr %drop_val.slot72
  %t73 = load ptr, ptr %node
  %t74 = call i32 @release_bytes(ptr %t73)
  %free0.slot75 = alloca i32
  store i32 %t74, ptr %free0.slot75
  %t76 = load ptr, ptr %right.slot46
  ret ptr %t76
if.else3:
  br label %if.end3
if.end3:
  %t77 = load ptr, ptr %right.slot46
  %t78 = call ptr @null_ptr()
  %t79 = call i1 @ptr_eq(ptr %t77, ptr %t78)
  br i1 %t79, label %if.then4, label %if.else4
if.then4:
  %t80 = load ptr, ptr %node
  %t81 = call i32 @key_offset()
  %t82 = call ptr @byte_offset(ptr %t80, i32 %t81)
  %key_ptr_r.slot83 = alloca ptr
  store ptr %t82, ptr %key_ptr_r.slot83
  %t84 = load ptr, ptr %key_ptr_r.slot83
  %t85 = load i32, ptr %node_key.slot6
  %t86 = call i32 @drop_witness$s.i32(ptr %t84, i32 0, i32 %t85)
  %drop_key_r.slot87 = alloca i32
  store i32 %t86, ptr %drop_key_r.slot87
  %t88 = load ptr, ptr %node
  %t89 = load i32, ptr %key_size
  %t90 = load i32, ptr %val_size
  %t91 = call i32 @bst_load_value$s.i32(ptr %t88, i32 %t89, i32 %t90)
  %one_child_value.slot92 = alloca i32
  store i32 %t91, ptr %one_child_value.slot92
  %t93 = load ptr, ptr %node
  %t94 = load i32, ptr %key_size
  %t95 = load i32, ptr %val_size
  %t96 = call i32 @value_offset(i32 %t94, i32 %t95)
  %t97 = call ptr @byte_offset(ptr %t93, i32 %t96)
  %val_ptr_r.slot98 = alloca ptr
  store ptr %t97, ptr %val_ptr_r.slot98
  %t99 = load ptr, ptr %val_ptr_r.slot98
  %t100 = load i32, ptr %one_child_value.slot92
  %t101 = call i32 @drop_witness$s.i32(ptr %t99, i32 0, i32 %t100)
  %drop_val_r.slot102 = alloca i32
  store i32 %t101, ptr %drop_val_r.slot102
  %t103 = load ptr, ptr %node
  %t104 = call i32 @release_bytes(ptr %t103)
  %free1.slot105 = alloca i32
  store i32 %t104, ptr %free1.slot105
  %t106 = load ptr, ptr %left.slot43
  ret ptr %t106
if.else4:
  br label %if.end4
if.end4:
  %t107 = load ptr, ptr %right.slot46
  %t108 = call ptr @bst_min_node(ptr %t107)
  %successor.slot109 = alloca ptr
  store ptr %t108, ptr %successor.slot109
  %t110 = load ptr, ptr %successor.slot109
  %t111 = call i32 @bst_load_key$s.i32(ptr %t110)
  %succ_key.slot112 = alloca i32
  store i32 %t111, ptr %succ_key.slot112
  %t113 = load ptr, ptr %successor.slot109
  %t114 = load i32, ptr %key_size
  %t115 = load i32, ptr %val_size
  %t116 = call i32 @bst_load_value$s.i32(ptr %t113, i32 %t114, i32 %t115)
  %succ_val.slot117 = alloca i32
  store i32 %t116, ptr %succ_val.slot117
  %t118 = load ptr, ptr %node
  %t119 = call i32 @key_offset()
  %t120 = call ptr @byte_offset(ptr %t118, i32 %t119)
  %key_ptr_s.slot121 = alloca ptr
  store ptr %t120, ptr %key_ptr_s.slot121
  %t122 = load ptr, ptr %key_ptr_s.slot121
  %t123 = load i32, ptr %node_key.slot6
  %t124 = call i32 @drop_witness$s.i32(ptr %t122, i32 0, i32 %t123)
  %drop_key_s.slot125 = alloca i32
  store i32 %t124, ptr %drop_key_s.slot125
  %t126 = load ptr, ptr %node
  %t127 = load i32, ptr %key_size
  %t128 = load i32, ptr %val_size
  %t129 = call i32 @bst_load_value$s.i32(ptr %t126, i32 %t127, i32 %t128)
  %replaced_value.slot130 = alloca i32
  store i32 %t129, ptr %replaced_value.slot130
  %t131 = load ptr, ptr %node
  %t132 = load i32, ptr %key_size
  %t133 = load i32, ptr %val_size
  %t134 = call i32 @value_offset(i32 %t132, i32 %t133)
  %t135 = call ptr @byte_offset(ptr %t131, i32 %t134)
  %val_ptr_s.slot136 = alloca ptr
  store ptr %t135, ptr %val_ptr_s.slot136
  %t137 = load ptr, ptr %val_ptr_s.slot136
  %t138 = load i32, ptr %replaced_value.slot130
  %t139 = call i32 @drop_witness$s.i32(ptr %t137, i32 0, i32 %t138)
  %drop_val_s.slot140 = alloca i32
  store i32 %t139, ptr %drop_val_s.slot140
  %t141 = load ptr, ptr %node
  %t142 = load i32, ptr %succ_key.slot112
  %t143 = call i32 @bst_store_key$s.i32(ptr %t141, i32 %t142)
  %copy_key.slot144 = alloca i32
  store i32 %t143, ptr %copy_key.slot144
  %t145 = load ptr, ptr %node
  %t146 = load i32, ptr %key_size
  %t147 = load i32, ptr %val_size
  %t148 = load i32, ptr %succ_val.slot117
  %t149 = call i32 @bst_store_value$s.i32(ptr %t145, i32 %t146, i32 %t147, i32 %t148)
  %copy_val.slot150 = alloca i32
  store i32 %t149, ptr %copy_val.slot150
  %t151 = load ptr, ptr %right.slot46
  %t152 = load i32, ptr %succ_key.slot112
  %t153 = load i32, ptr %key_size
  %t154 = load i32, ptr %val_size
  %t155 = call ptr @bst_remove_node$s.i32$s.i32(ptr %t151, i32 %t152, i32 %t153, i32 %t154)
  %new_right.slot156 = alloca ptr
  store ptr %t155, ptr %new_right.slot156
  %t157 = load ptr, ptr %node
  %t158 = load ptr, ptr %new_right.slot156
  %t159 = call i32 @store_ptr_at(ptr %t157, i32 1, ptr %t158)
  %patch.slot160 = alloca i32
  store i32 %t159, ptr %patch.slot160
  %t161 = load ptr, ptr %node
  ret ptr %t161
}

define i1 @flat_map_contains$s.i32(ptr %header.param, i32 %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load ptr, ptr %header
  %t7 = call ptr @load_ptr_at(ptr %t6, i32 2)
  %table.slot8 = alloca ptr
  store ptr %t7, ptr %table.slot8
  %t9 = load i32, ptr %key_size.slot2
  %t10 = load ptr, ptr %header
  %t11 = call i32 @load_i32_at(ptr %t10, i32 2)
  %t12 = call i32 @slot_bytes(i32 %t9, i32 %t11)
  %stride.slot13 = alloca i32
  store i32 %t12, ptr %stride.slot13
  %t14 = load ptr, ptr %table.slot8
  %t15 = load i32, ptr %cap.slot5
  %t16 = load i32, ptr %key
  %t17 = load i32, ptr %key_size.slot2
  %t18 = load i32, ptr %stride.slot13
  %t19 = call ptr @flat_map_find_slot$s.i32(ptr %t14, i32 %t15, i32 %t16, i32 %t17, i32 %t18)
  %slot.slot20 = alloca ptr
  store ptr %t19, ptr %slot.slot20
  %t21 = load ptr, ptr %slot.slot20
  %t22 = call ptr @null_ptr()
  %t23 = call i1 @ptr_eq(ptr %t21, ptr %t22)
  %t24 = xor i1 %t23, true
  ret i1 %t24
}

define i32 @flat_map_drop_table$s.i32$s.i32(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %val_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %i.slot0 = alloca i32
  store i32 0, ptr %i.slot0
  br label %while.cond0
while.cond0:
  %t1 = load i32, ptr %i.slot0
  %t2 = load i32, ptr %cap
  %t3 = icmp slt i32 %t1, %t2
  br i1 %t3, label %while.body0, label %while.end0
while.body0:
  %t4 = load ptr, ptr %table
  %t5 = load i32, ptr %i.slot0
  %t6 = load i32, ptr %stride
  %t7 = call ptr @slot_at(ptr %t4, i32 %t5, i32 %t6)
  %slot.slot8 = alloca ptr
  store ptr %t7, ptr %slot.slot8
  %t9 = load ptr, ptr %slot.slot8
  %t10 = call i32 @slot_status(ptr %t9)
  %st.slot11 = alloca i32
  store i32 %t10, ptr %st.slot11
  %t12 = load i32, ptr %st.slot11
  %t13 = call i32 @slot_occupied()
  %t14 = icmp eq i32 %t12, %t13
  br i1 %t14, label %if.then1, label %if.else1
if.then1:
  %t15 = load ptr, ptr %slot.slot8
  %t16 = load i32, ptr %key_size
  %t17 = call i32 @slot_key$s.i32(ptr %t15, i32 %t16)
  %key.slot18 = alloca i32
  store i32 %t17, ptr %key.slot18
  %t19 = load ptr, ptr %slot.slot8
  %t20 = call i32 @slot_key_offset()
  %t21 = call ptr @byte_offset(ptr %t19, i32 %t20)
  %key_ptr.slot22 = alloca ptr
  store ptr %t21, ptr %key_ptr.slot22
  %t23 = load ptr, ptr %key_ptr.slot22
  %t24 = load i32, ptr %key.slot18
  %t25 = call i32 @drop_witness$s.i32(ptr %t23, i32 0, i32 %t24)
  %drop_key.slot26 = alloca i32
  store i32 %t25, ptr %drop_key.slot26
  %t27 = load ptr, ptr %slot.slot8
  %t28 = load i32, ptr %key_size
  %t29 = load i32, ptr %val_size
  %t30 = call i32 @slot_value$s.i32(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca i32
  store i32 %t30, ptr %value.slot31
  %t32 = load ptr, ptr %slot.slot8
  %t33 = load i32, ptr %key_size
  %t34 = load i32, ptr %val_size
  %t35 = call i32 @slot_value_offset(i32 %t33, i32 %t34)
  %t36 = call ptr @byte_offset(ptr %t32, i32 %t35)
  %val_ptr.slot37 = alloca ptr
  store ptr %t36, ptr %val_ptr.slot37
  %t38 = load ptr, ptr %val_ptr.slot37
  %t39 = load i32, ptr %value.slot31
  %t40 = call i32 @drop_witness$s.i32(ptr %t38, i32 0, i32 %t39)
  %drop_val.slot41 = alloca i32
  store i32 %t40, ptr %drop_val.slot41
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t42 = load i32, ptr %i.slot0
  %t43 = add i32 %t42, 1
  store i32 %t43, ptr %i.slot0
  br label %while.cond0
while.end0:
  %t44 = load ptr, ptr %table
  %t45 = call i32 @release_bytes(ptr %t44)
  %free0.slot46 = alloca i32
  store i32 %t45, ptr %free0.slot46
  ret i32 0
}

define ptr @flat_map_get_slot$s.i32(ptr %header.param, i32 %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load ptr, ptr %header
  %t7 = call ptr @load_ptr_at(ptr %t6, i32 2)
  %table.slot8 = alloca ptr
  store ptr %t7, ptr %table.slot8
  %t9 = load i32, ptr %key_size.slot2
  %t10 = load ptr, ptr %header
  %t11 = call i32 @load_i32_at(ptr %t10, i32 2)
  %t12 = call i32 @slot_bytes(i32 %t9, i32 %t11)
  %stride.slot13 = alloca i32
  store i32 %t12, ptr %stride.slot13
  %t14 = load ptr, ptr %table.slot8
  %t15 = load i32, ptr %cap.slot5
  %t16 = load i32, ptr %key
  %t17 = load i32, ptr %key_size.slot2
  %t18 = load i32, ptr %stride.slot13
  %t19 = call ptr @flat_map_find_slot$s.i32(ptr %t14, i32 %t15, i32 %t16, i32 %t17, i32 %t18)
  ret ptr %t19
}

define i32 @flat_map_get_value$s.i32(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value$s.i32(ptr %t0, i32 %t1, i32 %t2)
  ret i32 %t3
}

define i1 @flat_map_insert_slot$s.i32$s.i32(ptr %header.param, i32 %key.param, i32 %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load i32, ptr %key_size.slot2
  %t7 = load i32, ptr %val_size.slot5
  %t8 = call i32 @slot_bytes(i32 %t6, i32 %t7)
  %stride.slot9 = alloca i32
  store i32 %t8, ptr %stride.slot9
  %t10 = load ptr, ptr %header
  %t11 = call i32 @flat_map_maybe_grow$s.i32$s.i32(ptr %t10)
  %pregrow.slot12 = alloca i32
  store i32 %t11, ptr %pregrow.slot12
  %t13 = load ptr, ptr %header
  %t14 = call i32 @load_i32_at(ptr %t13, i32 3)
  %cap2.slot15 = alloca i32
  store i32 %t14, ptr %cap2.slot15
  %t16 = load ptr, ptr %header
  %t17 = call ptr @load_ptr_at(ptr %t16, i32 2)
  %table2.slot18 = alloca ptr
  store ptr %t17, ptr %table2.slot18
  %t19 = load ptr, ptr %table2.slot18
  %t20 = load i32, ptr %cap2.slot15
  %t21 = load i32, ptr %key
  %t22 = load i32, ptr %key_size.slot2
  %t23 = load i32, ptr %stride.slot9
  %t24 = call ptr @flat_map_find_insert_slot$s.i32(ptr %t19, i32 %t20, i32 %t21, i32 %t22, i32 %t23)
  %slot.slot25 = alloca ptr
  store ptr %t24, ptr %slot.slot25
  %t26 = load ptr, ptr %slot.slot25
  %t27 = call ptr @null_ptr()
  %t28 = call i1 @ptr_eq(ptr %t26, ptr %t27)
  br i1 %t28, label %if.then0, label %if.else0
if.then0:
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.62, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t29)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t30 = load ptr, ptr %slot.slot25
  %t31 = call i32 @slot_status(ptr %t30)
  %st.slot32 = alloca i32
  store i32 %t31, ptr %st.slot32
  %t33 = load i32, ptr %st.slot32
  %t34 = call i32 @slot_occupied()
  %t35 = icmp eq i32 %t33, %t34
  %had_key.slot36 = alloca i1
  store i1 %t35, ptr %had_key.slot36
  %t37 = load i1, ptr %had_key.slot36
  br i1 %t37, label %if.then1, label %if.else1
if.then1:
  %t38 = load ptr, ptr %slot.slot25
  %t39 = load i32, ptr %key_size.slot2
  %t40 = call i32 @slot_key$s.i32(ptr %t38, i32 %t39)
  %old_key.slot41 = alloca i32
  store i32 %t40, ptr %old_key.slot41
  %t42 = load ptr, ptr %slot.slot25
  %t43 = call i32 @slot_key_offset()
  %t44 = call ptr @byte_offset(ptr %t42, i32 %t43)
  %key_ptr.slot45 = alloca ptr
  store ptr %t44, ptr %key_ptr.slot45
  %t46 = load ptr, ptr %key_ptr.slot45
  %t47 = load i32, ptr %old_key.slot41
  %t48 = call i32 @drop_witness$s.i32(ptr %t46, i32 0, i32 %t47)
  %drop_key.slot49 = alloca i32
  store i32 %t48, ptr %drop_key.slot49
  %t50 = load ptr, ptr %slot.slot25
  %t51 = load i32, ptr %key_size.slot2
  %t52 = load i32, ptr %val_size.slot5
  %t53 = call i32 @slot_value$s.i32(ptr %t50, i32 %t51, i32 %t52)
  %old_value.slot54 = alloca i32
  store i32 %t53, ptr %old_value.slot54
  %t55 = load ptr, ptr %slot.slot25
  %t56 = load i32, ptr %key_size.slot2
  %t57 = load i32, ptr %val_size.slot5
  %t58 = call i32 @slot_value_offset(i32 %t56, i32 %t57)
  %t59 = call ptr @byte_offset(ptr %t55, i32 %t58)
  %val_ptr.slot60 = alloca ptr
  store ptr %t59, ptr %val_ptr.slot60
  %t61 = load ptr, ptr %val_ptr.slot60
  %t62 = load i32, ptr %old_value.slot54
  %t63 = call i32 @drop_witness$s.i32(ptr %t61, i32 0, i32 %t62)
  %drop_val.slot64 = alloca i32
  store i32 %t63, ptr %drop_val.slot64
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t65 = load ptr, ptr %slot.slot25
  %t66 = call i32 @slot_occupied()
  %t67 = call i32 @set_slot_status(ptr %t65, i32 %t66)
  %mark.slot68 = alloca i32
  store i32 %t67, ptr %mark.slot68
  %t69 = load ptr, ptr %slot.slot25
  %t70 = load i32, ptr %key_size.slot2
  %t71 = load i32, ptr %key
  %t72 = call i32 @set_slot_key$s.i32(ptr %t69, i32 %t70, i32 %t71)
  %sk.slot73 = alloca i32
  store i32 %t72, ptr %sk.slot73
  %t74 = load ptr, ptr %slot.slot25
  %t75 = load i32, ptr %key_size.slot2
  %t76 = load i32, ptr %val_size.slot5
  %t77 = load i32, ptr %value
  %t78 = call i32 @set_slot_value$s.i32(ptr %t74, i32 %t75, i32 %t76, i32 %t77)
  %sv.slot79 = alloca i32
  store i32 %t78, ptr %sv.slot79
  %t80 = load i1, ptr %had_key.slot36
  ret i1 %t80
}

define i32 @flat_map_remove$s.i32$s.i32(ptr %header.param, i32 %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %header
  %t7 = load i32, ptr %key
  %t8 = call ptr @flat_map_get_slot$s.i32(ptr %t6, i32 %t7)
  %slot.slot9 = alloca ptr
  store ptr %t8, ptr %slot.slot9
  %t10 = load ptr, ptr %slot.slot9
  %t11 = call ptr @null_ptr()
  %t12 = call i1 @ptr_eq(ptr %t10, ptr %t11)
  br i1 %t12, label %if.then0, label %if.else0
if.then0:
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.63, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t14 = load ptr, ptr %slot.slot9
  %t15 = load i32, ptr %key_size.slot2
  %t16 = load i32, ptr %val_size.slot5
  %t17 = call i32 @slot_value$s.i32(ptr %t14, i32 %t15, i32 %t16)
  %value.slot18 = alloca i32
  store i32 %t17, ptr %value.slot18
  %t19 = load ptr, ptr %slot.slot9
  %t20 = load i32, ptr %key_size.slot2
  %t21 = call i32 @slot_key$s.i32(ptr %t19, i32 %t20)
  %old_key.slot22 = alloca i32
  store i32 %t21, ptr %old_key.slot22
  %t23 = load ptr, ptr %slot.slot9
  %t24 = call i32 @slot_key_offset()
  %t25 = call ptr @byte_offset(ptr %t23, i32 %t24)
  %key_ptr.slot26 = alloca ptr
  store ptr %t25, ptr %key_ptr.slot26
  %t27 = load ptr, ptr %key_ptr.slot26
  %t28 = load i32, ptr %old_key.slot22
  %t29 = call i32 @drop_witness$s.i32(ptr %t27, i32 0, i32 %t28)
  %drop_key.slot30 = alloca i32
  store i32 %t29, ptr %drop_key.slot30
  %t31 = load ptr, ptr %slot.slot9
  %t32 = load i32, ptr %key_size.slot2
  %t33 = load i32, ptr %val_size.slot5
  %t34 = call i32 @slot_value_offset(i32 %t32, i32 %t33)
  %t35 = call ptr @byte_offset(ptr %t31, i32 %t34)
  %val_ptr.slot36 = alloca ptr
  store ptr %t35, ptr %val_ptr.slot36
  %t37 = load ptr, ptr %val_ptr.slot36
  %t38 = load i32, ptr %value.slot18
  %t39 = call i32 @drop_witness$s.i32(ptr %t37, i32 0, i32 %t38)
  %drop_val.slot40 = alloca i32
  store i32 %t39, ptr %drop_val.slot40
  %t41 = load ptr, ptr %slot.slot9
  %t42 = call i32 @slot_tombstone()
  %t43 = call i32 @set_slot_status(ptr %t41, i32 %t42)
  %mark.slot44 = alloca i32
  store i32 %t43, ptr %mark.slot44
  %t45 = load ptr, ptr %header
  %t46 = call i32 @load_i32_at(ptr %t45, i32 0)
  %len.slot47 = alloca i32
  store i32 %t46, ptr %len.slot47
  %t48 = load ptr, ptr %header
  %t49 = load i32, ptr %len.slot47
  %t50 = sub i32 %t49, 1
  %t51 = call i32 @store_i32_at(ptr %t48, i32 0, i32 %t50)
  %dec.slot52 = alloca i32
  store i32 %t51, ptr %dec.slot52
  %t53 = load i32, ptr %value.slot18
  ret i32 %t53
}

define i32 @slot_key$s.i32(ptr %slot.param, i32 %key_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @slot_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call i32 @load_at$s.i32(ptr %t2, i32 0)
  ret i32 %t3
}

define i32 @slot_value$s.i32(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = call i32 @load_at$s.i32(ptr %t4, i32 0)
  ret i32 %t5
}

define i32 @type_size$s.i32(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.i32()
  ret i32 %t0
}

define i32 @bst_load_key$s.i32(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call i32 @key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call i32 @load_at$s.i32(ptr %t2, i32 0)
  ret i32 %t3
}

define ptr @bst_new_node$s.i32$s.i32(i32 %key.param, i32 %value.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load i32, ptr %key_size
  %t1 = load i32, ptr %val_size
  %t2 = call i32 @node_bytes(i32 %t0, i32 %t1)
  %t3 = call ptr @alloc_bytes(i32 %t2)
  %node.slot4 = alloca ptr
  store ptr %t3, ptr %node.slot4
  %t5 = load ptr, ptr %node.slot4
  %t6 = call ptr @null_ptr()
  %t7 = call i32 @store_ptr_at(ptr %t5, i32 0, ptr %t6)
  %left0.slot8 = alloca i32
  store i32 %t7, ptr %left0.slot8
  %t9 = load ptr, ptr %node.slot4
  %t10 = call ptr @null_ptr()
  %t11 = call i32 @store_ptr_at(ptr %t9, i32 1, ptr %t10)
  %right0.slot12 = alloca i32
  store i32 %t11, ptr %right0.slot12
  %t13 = load ptr, ptr %node.slot4
  %t14 = call i32 @key_offset()
  %t15 = call ptr @byte_offset(ptr %t13, i32 %t14)
  %t16 = load i32, ptr %key
  %t17 = call i32 @store_at$s.i32(ptr %t15, i32 0, i32 %t16)
  %key0.slot18 = alloca i32
  store i32 %t17, ptr %key0.slot18
  %t19 = load ptr, ptr %node.slot4
  %t20 = load i32, ptr %key_size
  %t21 = load i32, ptr %val_size
  %t22 = call i32 @value_offset(i32 %t20, i32 %t21)
  %t23 = call ptr @byte_offset(ptr %t19, i32 %t22)
  %t24 = load i32, ptr %value
  %t25 = call i32 @store_at$s.i32(ptr %t23, i32 0, i32 %t24)
  %val0.slot26 = alloca i32
  store i32 %t25, ptr %val0.slot26
  %t27 = load ptr, ptr %node.slot4
  ret ptr %t27
}

define i32 @bst_store_key$s.i32(ptr %node.param, i32 %key.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load ptr, ptr %node
  %t1 = call i32 @key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = load i32, ptr %key
  %t4 = call i32 @store_at$s.i32(ptr %t2, i32 0, i32 %t3)
  ret i32 %t4
}

define i32 @bst_store_value$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param, i32 %value.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %node
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load i32, ptr %value
  %t6 = call i32 @store_at$s.i32(ptr %t4, i32 0, i32 %t5)
  ret i32 %t6
}

define i32 @drop_witness$s.i32(ptr %p.param, i32 %index.param, i32 %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness = alloca i32
  store i32 %witness.param, ptr %witness
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.i32(ptr %t0, i32 %t1)
  ret i32 %t2
}

define ptr @flat_map_find_insert_slot$s.i32(ptr %table.param, i32 %cap.param, i32 %key.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key = alloca i32
  store i32 %key.param, ptr %key
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load i32, ptr %key
  %t1 = load i32, ptr %cap
  %t2 = call i32 @probe_index$s.i32(i32 %t0, i32 %t1)
  %start.slot3 = alloca i32
  store i32 %t2, ptr %start.slot3
  %i.slot4 = alloca i32
  store i32 0, ptr %i.slot4
  %t5 = call ptr @null_ptr()
  %tomb.slot6 = alloca ptr
  store ptr %t5, ptr %tomb.slot6
  br label %while.cond0
while.cond0:
  %t7 = load i32, ptr %i.slot4
  %t8 = load i32, ptr %cap
  %t9 = icmp slt i32 %t7, %t8
  br i1 %t9, label %while.body0, label %while.end0
while.body0:
  %t10 = load i32, ptr %start.slot3
  %t11 = load i32, ptr %i.slot4
  %t12 = add i32 %t10, %t11
  %t13 = load i32, ptr %cap
  %t15 = icmp ne i32 %t13, 0
  br i1 %t15, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t16 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.64, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok1:
  %t17 = icmp eq i32 %t12, -2147483648
  %t18 = icmp eq i32 %t13, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t21 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.65, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t21)
  unreachable
integer.overflow.ok2:
  %t14 = srem i32 %t12, %t13
  %idx.slot22 = alloca i32
  store i32 %t14, ptr %idx.slot22
  %t23 = load ptr, ptr %table
  %t24 = load i32, ptr %idx.slot22
  %t25 = load i32, ptr %stride
  %t26 = call ptr @slot_at(ptr %t23, i32 %t24, i32 %t25)
  %slot.slot27 = alloca ptr
  store ptr %t26, ptr %slot.slot27
  %t28 = load ptr, ptr %slot.slot27
  %t29 = call i32 @slot_status(ptr %t28)
  %st.slot30 = alloca i32
  store i32 %t29, ptr %st.slot30
  %t31 = load i32, ptr %st.slot30
  %t32 = call i32 @slot_empty()
  %t33 = icmp eq i32 %t31, %t32
  br i1 %t33, label %if.then3, label %if.else3
if.then3:
  %t34 = load ptr, ptr %tomb.slot6
  %t35 = call ptr @null_ptr()
  %t36 = call i1 @ptr_eq(ptr %t34, ptr %t35)
  %t37 = xor i1 %t36, true
  br i1 %t37, label %if.then4, label %if.else4
if.then4:
  %t38 = load ptr, ptr %tomb.slot6
  ret ptr %t38
if.else4:
  br label %if.end4
if.end4:
  %t39 = load ptr, ptr %slot.slot27
  ret ptr %t39
if.else3:
  br label %if.end3
if.end3:
  %t40 = load i32, ptr %st.slot30
  %t41 = call i32 @slot_tombstone()
  %t42 = icmp eq i32 %t40, %t41
  br i1 %t42, label %if.then5, label %if.else5
if.then5:
  %t43 = load ptr, ptr %tomb.slot6
  %t44 = call ptr @null_ptr()
  %t45 = call i1 @ptr_eq(ptr %t43, ptr %t44)
  br i1 %t45, label %if.then6, label %if.else6
if.then6:
  %t46 = load ptr, ptr %slot.slot27
  store ptr %t46, ptr %tomb.slot6
  br label %if.end6
if.else6:
  br label %if.end6
if.end6:
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t47 = load i32, ptr %st.slot30
  %t48 = call i32 @slot_occupied()
  %t49 = icmp eq i32 %t47, %t48
  br i1 %t49, label %if.then7, label %if.else7
if.then7:
  %t50 = load ptr, ptr %slot.slot27
  %t51 = load i32, ptr %key_size
  %t52 = call i32 @slot_key$s.i32(ptr %t50, i32 %t51)
  %sk.slot53 = alloca i32
  store i32 %t52, ptr %sk.slot53
  %t54 = load i32, ptr %sk.slot53
  %t55 = load i32, ptr %key
  %t56 = icmp eq i32 %t54, %t55
  br i1 %t56, label %if.then8, label %if.else8
if.then8:
  %t57 = load ptr, ptr %slot.slot27
  ret ptr %t57
if.else8:
  br label %if.end8
if.end8:
  br label %if.end7
if.else7:
  br label %if.end7
if.end7:
  %t58 = load i32, ptr %i.slot4
  %t59 = add i32 %t58, 1
  store i32 %t59, ptr %i.slot4
  br label %while.cond0
while.end0:
  %t60 = load ptr, ptr %tomb.slot6
  %t61 = call ptr @null_ptr()
  %t62 = call i1 @ptr_eq(ptr %t60, ptr %t61)
  %t63 = xor i1 %t62, true
  br i1 %t63, label %if.then9, label %if.else9
if.then9:
  %t64 = load ptr, ptr %tomb.slot6
  ret ptr %t64
if.else9:
  br label %if.end9
if.end9:
  %t65 = call ptr @null_ptr()
  ret ptr %t65
}

define ptr @flat_map_find_slot$s.i32(ptr %table.param, i32 %cap.param, i32 %key.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key = alloca i32
  store i32 %key.param, ptr %key
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %stride = alloca i32
  store i32 %stride.param, ptr %stride
  %t0 = load i32, ptr %key
  %t1 = load i32, ptr %cap
  %t2 = call i32 @probe_index$s.i32(i32 %t0, i32 %t1)
  %start.slot3 = alloca i32
  store i32 %t2, ptr %start.slot3
  %i.slot4 = alloca i32
  store i32 0, ptr %i.slot4
  br label %while.cond0
while.cond0:
  %t5 = load i32, ptr %i.slot4
  %t6 = load i32, ptr %cap
  %t7 = icmp slt i32 %t5, %t6
  br i1 %t7, label %while.body0, label %while.end0
while.body0:
  %t8 = load i32, ptr %start.slot3
  %t9 = load i32, ptr %i.slot4
  %t10 = add i32 %t8, %t9
  %t11 = load i32, ptr %cap
  %t13 = icmp ne i32 %t11, 0
  br i1 %t13, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.66, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok1:
  %t15 = icmp eq i32 %t10, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t19 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.67, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t19)
  unreachable
integer.overflow.ok2:
  %t12 = srem i32 %t10, %t11
  %idx.slot20 = alloca i32
  store i32 %t12, ptr %idx.slot20
  %t21 = load ptr, ptr %table
  %t22 = load i32, ptr %idx.slot20
  %t23 = load i32, ptr %stride
  %t24 = call ptr @slot_at(ptr %t21, i32 %t22, i32 %t23)
  %slot.slot25 = alloca ptr
  store ptr %t24, ptr %slot.slot25
  %t26 = load ptr, ptr %slot.slot25
  %t27 = call i32 @slot_status(ptr %t26)
  %st.slot28 = alloca i32
  store i32 %t27, ptr %st.slot28
  %t29 = load i32, ptr %st.slot28
  %t30 = call i32 @slot_empty()
  %t31 = icmp eq i32 %t29, %t30
  br i1 %t31, label %if.then3, label %if.else3
if.then3:
  %t32 = call ptr @null_ptr()
  ret ptr %t32
if.else3:
  br label %if.end3
if.end3:
  %t33 = load i32, ptr %st.slot28
  %t34 = call i32 @slot_occupied()
  %t35 = icmp eq i32 %t33, %t34
  br i1 %t35, label %if.then4, label %if.else4
if.then4:
  %t36 = load ptr, ptr %slot.slot25
  %t37 = load i32, ptr %key_size
  %t38 = call i32 @slot_key$s.i32(ptr %t36, i32 %t37)
  %sk.slot39 = alloca i32
  store i32 %t38, ptr %sk.slot39
  %t40 = load i32, ptr %sk.slot39
  %t41 = load i32, ptr %key
  %t42 = icmp eq i32 %t40, %t41
  br i1 %t42, label %if.then5, label %if.else5
if.then5:
  %t43 = load ptr, ptr %slot.slot25
  ret ptr %t43
if.else5:
  br label %if.end5
if.end5:
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t44 = load i32, ptr %i.slot4
  %t45 = add i32 %t44, 1
  store i32 %t45, ptr %i.slot4
  br label %while.cond0
while.end0:
  %t46 = call ptr @null_ptr()
  ret ptr %t46
}

define i32 @flat_map_maybe_grow$s.i32$s.i32(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 0)
  %len.slot2 = alloca i32
  store i32 %t1, ptr %len.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 3)
  %cap.slot5 = alloca i32
  store i32 %t4, ptr %cap.slot5
  %t6 = load i32, ptr %cap.slot5
  %t7 = mul i32 %t6, 3
  %t9 = icmp ne i32 4, 0
  br i1 %t9, label %integer.divisor.ok0, label %integer.divisor.fail0
integer.divisor.fail0:
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.68, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.69, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
integer.overflow.ok1:
  %t8 = sdiv i32 %t7, 4
  %threshold.slot16 = alloca i32
  store i32 %t8, ptr %threshold.slot16
  %t17 = load i32, ptr %len.slot2
  %t18 = load i32, ptr %threshold.slot16
  %t19 = icmp sge i32 %t17, %t18
  br i1 %t19, label %if.then2, label %if.else2
if.then2:
  %t20 = load i32, ptr %cap.slot5
  %t21 = mul i32 %t20, 2
  %new_cap.slot22 = alloca i32
  store i32 %t21, ptr %new_cap.slot22
  %t23 = load ptr, ptr %header
  %t24 = load i32, ptr %new_cap.slot22
  %t25 = call i32 @flat_map_rehash$s.i32$s.i32(ptr %t23, i32 %t24)
  %grow.slot26 = alloca i32
  store i32 %t25, ptr %grow.slot26
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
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

define i32 @set_slot_key$s.i32(ptr %slot.param, i32 %key_size.param, i32 %key.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load ptr, ptr %slot
  %t1 = call i32 @slot_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = load i32, ptr %key
  %t4 = call i32 @store_at$s.i32(ptr %t2, i32 0, i32 %t3)
  ret i32 %t4
}

define i32 @set_slot_value$s.i32(ptr %slot.param, i32 %key_size.param, i32 %val_size.param, i32 %value.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load i32, ptr %value
  %t6 = call i32 @store_at$s.i32(ptr %t4, i32 0, i32 %t5)
  ret i32 %t6
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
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

define i32 @flat_map_rehash$s.i32$s.i32(ptr %header.param, i32 %new_cap.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %new_cap = alloca i32
  store i32 %new_cap.param, ptr %new_cap
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %header
  %t7 = call i32 @load_i32_at(ptr %t6, i32 3)
  %old_cap.slot8 = alloca i32
  store i32 %t7, ptr %old_cap.slot8
  %t9 = load ptr, ptr %header
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %old_table.slot11 = alloca ptr
  store ptr %t10, ptr %old_table.slot11
  %t12 = load i32, ptr %key_size.slot2
  %t13 = load i32, ptr %val_size.slot5
  %t14 = call i32 @slot_bytes(i32 %t12, i32 %t13)
  %stride.slot15 = alloca i32
  store i32 %t14, ptr %stride.slot15
  %t16 = load i32, ptr %new_cap
  %t17 = load i32, ptr %stride.slot15
  %t18 = mul i32 %t16, %t17
  %new_bytes.slot19 = alloca i32
  store i32 %t18, ptr %new_bytes.slot19
  %t20 = load i32, ptr %new_bytes.slot19
  %t21 = call ptr @alloc_bytes(i32 %t20)
  %new_table.slot22 = alloca ptr
  store ptr %t21, ptr %new_table.slot22
  %t23 = load ptr, ptr %new_table.slot22
  %t24 = load i32, ptr %new_cap
  %t25 = load i32, ptr %stride.slot15
  %t26 = call i32 @flat_map_init_table(ptr %t23, i32 %t24, i32 %t25)
  %init0.slot27 = alloca i32
  store i32 %t26, ptr %init0.slot27
  %i.slot28 = alloca i32
  store i32 0, ptr %i.slot28
  br label %while.cond0
while.cond0:
  %t29 = load i32, ptr %i.slot28
  %t30 = load i32, ptr %old_cap.slot8
  %t31 = icmp slt i32 %t29, %t30
  br i1 %t31, label %while.body0, label %while.end0
while.body0:
  %t32 = load ptr, ptr %old_table.slot11
  %t33 = load i32, ptr %i.slot28
  %t34 = load i32, ptr %stride.slot15
  %t35 = call ptr @slot_at(ptr %t32, i32 %t33, i32 %t34)
  %old_slot.slot36 = alloca ptr
  store ptr %t35, ptr %old_slot.slot36
  %t37 = load ptr, ptr %old_slot.slot36
  %t38 = call i32 @slot_status(ptr %t37)
  %st.slot39 = alloca i32
  store i32 %t38, ptr %st.slot39
  %t40 = load i32, ptr %st.slot39
  %t41 = call i32 @slot_occupied()
  %t42 = icmp eq i32 %t40, %t41
  br i1 %t42, label %if.then1, label %if.else1
if.then1:
  %t43 = load ptr, ptr %old_slot.slot36
  %t44 = load i32, ptr %key_size.slot2
  %t45 = call i32 @slot_key$s.i32(ptr %t43, i32 %t44)
  %key.slot46 = alloca i32
  store i32 %t45, ptr %key.slot46
  %t47 = load ptr, ptr %old_slot.slot36
  %t48 = load i32, ptr %key_size.slot2
  %t49 = load i32, ptr %val_size.slot5
  %t50 = call i32 @slot_value$s.i32(ptr %t47, i32 %t48, i32 %t49)
  %value.slot51 = alloca i32
  store i32 %t50, ptr %value.slot51
  %t52 = load ptr, ptr %new_table.slot22
  %t53 = load i32, ptr %new_cap
  %t54 = load i32, ptr %key.slot46
  %t55 = load i32, ptr %key_size.slot2
  %t56 = load i32, ptr %stride.slot15
  %t57 = call ptr @flat_map_find_insert_slot$s.i32(ptr %t52, i32 %t53, i32 %t54, i32 %t55, i32 %t56)
  %target.slot58 = alloca ptr
  store ptr %t57, ptr %target.slot58
  %t59 = load ptr, ptr %target.slot58
  %t60 = call ptr @null_ptr()
  %t61 = call i1 @ptr_eq(ptr %t59, ptr %t60)
  br i1 %t61, label %if.then2, label %if.else2
if.then2:
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.70, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t62)
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t63 = load ptr, ptr %target.slot58
  %t64 = call i32 @slot_occupied()
  %t65 = call i32 @set_slot_status(ptr %t63, i32 %t64)
  %mark.slot66 = alloca i32
  store i32 %t65, ptr %mark.slot66
  %t67 = load ptr, ptr %target.slot58
  %t68 = load i32, ptr %key_size.slot2
  %t69 = load i32, ptr %key.slot46
  %t70 = call i32 @set_slot_key$s.i32(ptr %t67, i32 %t68, i32 %t69)
  %sk.slot71 = alloca i32
  store i32 %t70, ptr %sk.slot71
  %t72 = load ptr, ptr %target.slot58
  %t73 = load i32, ptr %key_size.slot2
  %t74 = load i32, ptr %val_size.slot5
  %t75 = load i32, ptr %value.slot51
  %t76 = call i32 @set_slot_value$s.i32(ptr %t72, i32 %t73, i32 %t74, i32 %t75)
  %sv.slot77 = alloca i32
  store i32 %t76, ptr %sv.slot77
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t78 = load i32, ptr %i.slot28
  %t79 = add i32 %t78, 1
  store i32 %t79, ptr %i.slot28
  br label %while.cond0
while.end0:
  %t80 = load ptr, ptr %old_table.slot11
  %t81 = load i32, ptr %old_cap.slot8
  %t82 = load i32, ptr %key_size.slot2
  %t83 = load i32, ptr %val_size.slot5
  %t84 = load i32, ptr %stride.slot15
  %t85 = call i32 @flat_map_drop_table$s.i32$s.i32(ptr %t80, i32 %t81, i32 %t82, i32 %t83, i32 %t84)
  %free0.slot86 = alloca i32
  store i32 %t85, ptr %free0.slot86
  %t87 = load ptr, ptr %header
  %t88 = load ptr, ptr %new_table.slot22
  %t89 = call i32 @store_ptr_at(ptr %t87, i32 2, ptr %t88)
  %patch_table.slot90 = alloca i32
  store i32 %t89, ptr %patch_table.slot90
  %t91 = load ptr, ptr %header
  %t92 = load i32, ptr %new_cap
  %t93 = call i32 @store_i32_at(ptr %t91, i32 3, i32 %t92)
  %patch_cap.slot94 = alloca i32
  store i32 %t93, ptr %patch_cap.slot94
  ret i32 0
}

define i32 @probe_index$s.i32(i32 %key.param, i32 %cap.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %t0 = load i32, ptr %key
  %t1 = call i32 @hash_of$s.i32(i32 %t0)
  %h.slot2 = alloca i32
  store i32 %t1, ptr %h.slot2
  %t3 = load i32, ptr %h.slot2
  %t4 = icmp slt i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = load i32, ptr %h.slot2
  %t6 = sub i32 0, %t5
  store i32 %t6, ptr %h.slot2
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t7 = load i32, ptr %h.slot2
  %t8 = load i32, ptr %cap
  %t10 = icmp ne i32 %t8, 0
  br i1 %t10, label %integer.divisor.ok1, label %integer.divisor.fail1
integer.divisor.fail1:
  %t11 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.71, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.divisor.ok1:
  %t12 = icmp eq i32 %t7, -2147483648
  %t13 = icmp eq i32 %t8, -1
  %t14 = and i1 %t12, %t13
  %t15 = xor i1 %t14, true
  br i1 %t15, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t16 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.72, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.overflow.ok2:
  %t9 = srem i32 %t7, %t8
  ret i32 %t9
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

define i32 @hash_of$s.i32(i32 %key.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load i32, ptr %key
  %t2 = mul i32 %t0, 2654435761
  %t3 = and i32 %t2, 2147483647
  ret i32 %t3
}

