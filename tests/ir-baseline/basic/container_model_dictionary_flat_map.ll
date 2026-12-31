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

%dictionary$s.i32$s.i32$tag.flat_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [45 x i8] } { i32 -1, [45 x i8] c"dictionary flat_map fill len mismatch at op \00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"dictionary flat_map checkpoint len mismatch at op \00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [49 x i8] } { i32 -1, [49 x i8] c"dictionary flat_map remove value mismatch at op \00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [43 x i8] } { i32 -1, [43 x i8] c"dictionary flat_map lookup mismatch at op \00" }
@.str.24 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.25 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [47 x i8] } { i32 -1, [47 x i8] c"dictionary flat_map found an absent key at op \00" }
@.str.27 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [50 x i8] } { i32 -1, [50 x i8] c"dictionary flat_map clone polluted primary at op \00" }
@.str.32 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.33 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [49 x i8] } { i32 -1, [49 x i8] c"dictionary flat_map clone lost its update at op \00" }
@.str.35 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [39 x i8] } { i32 -1, [39 x i8] c"dictionary flat_map final len mismatch\00" }
@.str.37 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.39 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"dictionary flat_map final value mismatch at entry \00" }
@.str.42 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.44 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.45 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..31)\0A\00" }
@.str.46 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.47 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.48 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.49 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_update: key not found\0A\00" }
@.str.50 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.51 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.52 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.53 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.54 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.55 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.56 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.57 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.58 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
define i32 @main() {
entry:
  %t0 = call %dictionary$s.i32$s.i32$tag.flat_map @dictionary_new$s.i32$s.i32$tag.flat_map(i32 0, i32 0)
  %d.slot1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %d.owned1 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %d.slot1
  store i1 true, ptr %d.owned1
  %t2 = call ptr @malloc(i64 608)
  %t3 = icmp ne ptr %t2, null
  br i1 %t3, label %alloc.ok0, label %alloc.fail0
alloc.fail0:
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
alloc.ok0:
  store i64 150, ptr %t2
  %t5 = getelementptr inbounds i8, ptr %t2, i64 8
  %t6 = mul i32 0, 4
  %t7 = getelementptr i8, ptr %t5, i32 %t6
  store i32 217, ptr %t7
  %t8 = mul i32 1, 4
  %t9 = getelementptr i8, ptr %t5, i32 %t8
  store i32 121, ptr %t9
  %t10 = mul i32 2, 4
  %t11 = getelementptr i8, ptr %t5, i32 %t10
  store i32 18, ptr %t11
  %t12 = mul i32 3, 4
  %t13 = getelementptr i8, ptr %t5, i32 %t12
  store i32 360, ptr %t13
  %t14 = mul i32 4, 4
  %t15 = getelementptr i8, ptr %t5, i32 %t14
  store i32 196, ptr %t15
  %t16 = mul i32 5, 4
  %t17 = getelementptr i8, ptr %t5, i32 %t16
  store i32 245, ptr %t17
  %t18 = mul i32 6, 4
  %t19 = getelementptr i8, ptr %t5, i32 %t18
  store i32 381, ptr %t19
  %t20 = mul i32 7, 4
  %t21 = getelementptr i8, ptr %t5, i32 %t20
  store i32 206, ptr %t21
  %t22 = mul i32 8, 4
  %t23 = getelementptr i8, ptr %t5, i32 %t22
  store i32 347, ptr %t23
  %t24 = mul i32 9, 4
  %t25 = getelementptr i8, ptr %t5, i32 %t24
  store i32 109, ptr %t25
  %t26 = mul i32 10, 4
  %t27 = getelementptr i8, ptr %t5, i32 %t26
  store i32 168, ptr %t27
  %t28 = mul i32 11, 4
  %t29 = getelementptr i8, ptr %t5, i32 %t28
  store i32 147, ptr %t29
  %t30 = mul i32 12, 4
  %t31 = getelementptr i8, ptr %t5, i32 %t30
  store i32 220, ptr %t31
  %t32 = mul i32 13, 4
  %t33 = getelementptr i8, ptr %t5, i32 %t32
  store i32 133, ptr %t33
  %t34 = mul i32 14, 4
  %t35 = getelementptr i8, ptr %t5, i32 %t34
  store i32 93, ptr %t35
  %t36 = mul i32 15, 4
  %t37 = getelementptr i8, ptr %t5, i32 %t36
  store i32 351, ptr %t37
  %t38 = mul i32 16, 4
  %t39 = getelementptr i8, ptr %t5, i32 %t38
  store i32 313, ptr %t39
  %t40 = mul i32 17, 4
  %t41 = getelementptr i8, ptr %t5, i32 %t40
  store i32 36, ptr %t41
  %t42 = mul i32 18, 4
  %t43 = getelementptr i8, ptr %t5, i32 %t42
  store i32 105, ptr %t43
  %t44 = mul i32 19, 4
  %t45 = getelementptr i8, ptr %t5, i32 %t44
  store i32 140, ptr %t45
  %t46 = mul i32 20, 4
  %t47 = getelementptr i8, ptr %t5, i32 %t46
  store i32 128, ptr %t47
  %t48 = mul i32 21, 4
  %t49 = getelementptr i8, ptr %t5, i32 %t48
  store i32 365, ptr %t49
  %t50 = mul i32 22, 4
  %t51 = getelementptr i8, ptr %t5, i32 %t50
  store i32 243, ptr %t51
  %t52 = mul i32 23, 4
  %t53 = getelementptr i8, ptr %t5, i32 %t52
  store i32 222, ptr %t53
  %t54 = mul i32 24, 4
  %t55 = getelementptr i8, ptr %t5, i32 %t54
  store i32 185, ptr %t55
  %t56 = mul i32 25, 4
  %t57 = getelementptr i8, ptr %t5, i32 %t56
  store i32 327, ptr %t57
  %t58 = mul i32 26, 4
  %t59 = getelementptr i8, ptr %t5, i32 %t58
  store i32 384, ptr %t59
  %t60 = mul i32 27, 4
  %t61 = getelementptr i8, ptr %t5, i32 %t60
  store i32 171, ptr %t61
  %t62 = mul i32 28, 4
  %t63 = getelementptr i8, ptr %t5, i32 %t62
  store i32 196, ptr %t63
  %t64 = mul i32 29, 4
  %t65 = getelementptr i8, ptr %t5, i32 %t64
  store i32 312, ptr %t65
  %t66 = mul i32 30, 4
  %t67 = getelementptr i8, ptr %t5, i32 %t66
  store i32 50, ptr %t67
  %t68 = mul i32 31, 4
  %t69 = getelementptr i8, ptr %t5, i32 %t68
  store i32 195, ptr %t69
  %t70 = mul i32 32, 4
  %t71 = getelementptr i8, ptr %t5, i32 %t70
  store i32 68, ptr %t71
  %t72 = mul i32 33, 4
  %t73 = getelementptr i8, ptr %t5, i32 %t72
  store i32 98, ptr %t73
  %t74 = mul i32 34, 4
  %t75 = getelementptr i8, ptr %t5, i32 %t74
  store i32 24, ptr %t75
  %t76 = mul i32 35, 4
  %t77 = getelementptr i8, ptr %t5, i32 %t76
  store i32 9, ptr %t77
  %t78 = mul i32 36, 4
  %t79 = getelementptr i8, ptr %t5, i32 %t78
  store i32 17, ptr %t79
  %t80 = mul i32 37, 4
  %t81 = getelementptr i8, ptr %t5, i32 %t80
  store i32 326, ptr %t81
  %t82 = mul i32 38, 4
  %t83 = getelementptr i8, ptr %t5, i32 %t82
  store i32 161, ptr %t83
  %t84 = mul i32 39, 4
  %t85 = getelementptr i8, ptr %t5, i32 %t84
  store i32 102, ptr %t85
  %t86 = mul i32 40, 4
  %t87 = getelementptr i8, ptr %t5, i32 %t86
  store i32 379, ptr %t87
  %t88 = mul i32 41, 4
  %t89 = getelementptr i8, ptr %t5, i32 %t88
  store i32 204, ptr %t89
  %t90 = mul i32 42, 4
  %t91 = getelementptr i8, ptr %t5, i32 %t90
  store i32 394, ptr %t91
  %t92 = mul i32 43, 4
  %t93 = getelementptr i8, ptr %t5, i32 %t92
  store i32 37, ptr %t93
  %t94 = mul i32 44, 4
  %t95 = getelementptr i8, ptr %t5, i32 %t94
  store i32 164, ptr %t95
  %t96 = mul i32 45, 4
  %t97 = getelementptr i8, ptr %t5, i32 %t96
  store i32 85, ptr %t97
  %t98 = mul i32 46, 4
  %t99 = getelementptr i8, ptr %t5, i32 %t98
  store i32 12, ptr %t99
  %t100 = mul i32 47, 4
  %t101 = getelementptr i8, ptr %t5, i32 %t100
  store i32 200, ptr %t101
  %t102 = mul i32 48, 4
  %t103 = getelementptr i8, ptr %t5, i32 %t102
  store i32 230, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 91, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 279, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 146, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 244, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 148, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 367, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 211, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 331, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 297, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 313, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 13, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 343, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 154, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 278, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 73, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 314, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 215, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 13, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 107, ptr %t141
  %t142 = mul i32 68, 4
  %t143 = getelementptr i8, ptr %t5, i32 %t142
  store i32 320, ptr %t143
  %t144 = mul i32 69, 4
  %t145 = getelementptr i8, ptr %t5, i32 %t144
  store i32 85, ptr %t145
  %t146 = mul i32 70, 4
  %t147 = getelementptr i8, ptr %t5, i32 %t146
  store i32 352, ptr %t147
  %t148 = mul i32 71, 4
  %t149 = getelementptr i8, ptr %t5, i32 %t148
  store i32 364, ptr %t149
  %t150 = mul i32 72, 4
  %t151 = getelementptr i8, ptr %t5, i32 %t150
  store i32 215, ptr %t151
  %t152 = mul i32 73, 4
  %t153 = getelementptr i8, ptr %t5, i32 %t152
  store i32 230, ptr %t153
  %t154 = mul i32 74, 4
  %t155 = getelementptr i8, ptr %t5, i32 %t154
  store i32 98, ptr %t155
  %t156 = mul i32 75, 4
  %t157 = getelementptr i8, ptr %t5, i32 %t156
  store i32 36, ptr %t157
  %t158 = mul i32 76, 4
  %t159 = getelementptr i8, ptr %t5, i32 %t158
  store i32 193, ptr %t159
  %t160 = mul i32 77, 4
  %t161 = getelementptr i8, ptr %t5, i32 %t160
  store i32 361, ptr %t161
  %t162 = mul i32 78, 4
  %t163 = getelementptr i8, ptr %t5, i32 %t162
  store i32 332, ptr %t163
  %t164 = mul i32 79, 4
  %t165 = getelementptr i8, ptr %t5, i32 %t164
  store i32 174, ptr %t165
  %t166 = mul i32 80, 4
  %t167 = getelementptr i8, ptr %t5, i32 %t166
  store i32 387, ptr %t167
  %t168 = mul i32 81, 4
  %t169 = getelementptr i8, ptr %t5, i32 %t168
  store i32 393, ptr %t169
  %t170 = mul i32 82, 4
  %t171 = getelementptr i8, ptr %t5, i32 %t170
  store i32 33, ptr %t171
  %t172 = mul i32 83, 4
  %t173 = getelementptr i8, ptr %t5, i32 %t172
  store i32 137, ptr %t173
  %t174 = mul i32 84, 4
  %t175 = getelementptr i8, ptr %t5, i32 %t174
  store i32 54, ptr %t175
  %t176 = mul i32 85, 4
  %t177 = getelementptr i8, ptr %t5, i32 %t176
  store i32 296, ptr %t177
  %t178 = mul i32 86, 4
  %t179 = getelementptr i8, ptr %t5, i32 %t178
  store i32 104, ptr %t179
  %t180 = mul i32 87, 4
  %t181 = getelementptr i8, ptr %t5, i32 %t180
  store i32 44, ptr %t181
  %t182 = mul i32 88, 4
  %t183 = getelementptr i8, ptr %t5, i32 %t182
  store i32 101, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 298, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 21, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 222, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 200, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 198, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 375, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 130, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 303, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 16, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 186, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 368, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 172, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 226, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 328, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 189, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 356, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 264, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 342, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 27, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 163, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 193, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 85, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 112, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 104, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 94, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 124, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 200, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 166, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 173, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 3, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 93, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 223, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 161, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 324, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 143, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 288, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 232, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 221, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 360, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 166, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 157, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 252, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 123, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 44, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 122, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 137, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 104, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 336, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 37, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 238, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 129, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 203, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 34, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 217, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 163, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 360, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 5, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 379, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 259, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 367, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 255, ptr %t305
  %fill_keys.slot306 = alloca ptr
  %fill_keys.owned306 = alloca i1
  store ptr %t2, ptr %fill_keys.slot306
  store i1 true, ptr %fill_keys.owned306
  %t307 = call ptr @malloc(i64 608)
  %t308 = icmp ne ptr %t307, null
  br i1 %t308, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t309 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.1, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t309)
  unreachable
alloc.ok1:
  store i64 150, ptr %t307
  %t310 = getelementptr inbounds i8, ptr %t307, i64 8
  %t311 = mul i32 0, 4
  %t312 = getelementptr i8, ptr %t310, i32 %t311
  store i32 226, ptr %t312
  %t313 = mul i32 1, 4
  %t314 = getelementptr i8, ptr %t310, i32 %t313
  store i32 437, ptr %t314
  %t315 = mul i32 2, 4
  %t316 = getelementptr i8, ptr %t310, i32 %t315
  store i32 62, ptr %t316
  %t317 = mul i32 3, 4
  %t318 = getelementptr i8, ptr %t310, i32 %t317
  store i32 336, ptr %t318
  %t319 = mul i32 4, 4
  %t320 = getelementptr i8, ptr %t310, i32 %t319
  store i32 186, ptr %t320
  %t321 = mul i32 5, 4
  %t322 = getelementptr i8, ptr %t310, i32 %t321
  store i32 437, ptr %t322
  %t323 = mul i32 6, 4
  %t324 = getelementptr i8, ptr %t310, i32 %t323
  store i32 125, ptr %t324
  %t325 = mul i32 7, 4
  %t326 = getelementptr i8, ptr %t310, i32 %t325
  store i32 104, ptr %t326
  %t327 = mul i32 8, 4
  %t328 = getelementptr i8, ptr %t310, i32 %t327
  store i32 433, ptr %t328
  %t329 = mul i32 9, 4
  %t330 = getelementptr i8, ptr %t310, i32 %t329
  store i32 191, ptr %t330
  %t331 = mul i32 10, 4
  %t332 = getelementptr i8, ptr %t310, i32 %t331
  store i32 387, ptr %t332
  %t333 = mul i32 11, 4
  %t334 = getelementptr i8, ptr %t310, i32 %t333
  store i32 447, ptr %t334
  %t335 = mul i32 12, 4
  %t336 = getelementptr i8, ptr %t310, i32 %t335
  store i32 311, ptr %t336
  %t337 = mul i32 13, 4
  %t338 = getelementptr i8, ptr %t310, i32 %t337
  store i32 250, ptr %t338
  %t339 = mul i32 14, 4
  %t340 = getelementptr i8, ptr %t310, i32 %t339
  store i32 161, ptr %t340
  %t341 = mul i32 15, 4
  %t342 = getelementptr i8, ptr %t310, i32 %t341
  store i32 158, ptr %t342
  %t343 = mul i32 16, 4
  %t344 = getelementptr i8, ptr %t310, i32 %t343
  store i32 499, ptr %t344
  %t345 = mul i32 17, 4
  %t346 = getelementptr i8, ptr %t310, i32 %t345
  store i32 161, ptr %t346
  %t347 = mul i32 18, 4
  %t348 = getelementptr i8, ptr %t310, i32 %t347
  store i32 318, ptr %t348
  %t349 = mul i32 19, 4
  %t350 = getelementptr i8, ptr %t310, i32 %t349
  store i32 3, ptr %t350
  %t351 = mul i32 20, 4
  %t352 = getelementptr i8, ptr %t310, i32 %t351
  store i32 90, ptr %t352
  %t353 = mul i32 21, 4
  %t354 = getelementptr i8, ptr %t310, i32 %t353
  store i32 119, ptr %t354
  %t355 = mul i32 22, 4
  %t356 = getelementptr i8, ptr %t310, i32 %t355
  store i32 258, ptr %t356
  %t357 = mul i32 23, 4
  %t358 = getelementptr i8, ptr %t310, i32 %t357
  store i32 384, ptr %t358
  %t359 = mul i32 24, 4
  %t360 = getelementptr i8, ptr %t310, i32 %t359
  store i32 263, ptr %t360
  %t361 = mul i32 25, 4
  %t362 = getelementptr i8, ptr %t310, i32 %t361
  store i32 427, ptr %t362
  %t363 = mul i32 26, 4
  %t364 = getelementptr i8, ptr %t310, i32 %t363
  store i32 69, ptr %t364
  %t365 = mul i32 27, 4
  %t366 = getelementptr i8, ptr %t310, i32 %t365
  store i32 436, ptr %t366
  %t367 = mul i32 28, 4
  %t368 = getelementptr i8, ptr %t310, i32 %t367
  store i32 117, ptr %t368
  %t369 = mul i32 29, 4
  %t370 = getelementptr i8, ptr %t310, i32 %t369
  store i32 470, ptr %t370
  %t371 = mul i32 30, 4
  %t372 = getelementptr i8, ptr %t310, i32 %t371
  store i32 310, ptr %t372
  %t373 = mul i32 31, 4
  %t374 = getelementptr i8, ptr %t310, i32 %t373
  store i32 26, ptr %t374
  %t375 = mul i32 32, 4
  %t376 = getelementptr i8, ptr %t310, i32 %t375
  store i32 226, ptr %t376
  %t377 = mul i32 33, 4
  %t378 = getelementptr i8, ptr %t310, i32 %t377
  store i32 13, ptr %t378
  %t379 = mul i32 34, 4
  %t380 = getelementptr i8, ptr %t310, i32 %t379
  store i32 497, ptr %t380
  %t381 = mul i32 35, 4
  %t382 = getelementptr i8, ptr %t310, i32 %t381
  store i32 173, ptr %t382
  %t383 = mul i32 36, 4
  %t384 = getelementptr i8, ptr %t310, i32 %t383
  store i32 234, ptr %t384
  %t385 = mul i32 37, 4
  %t386 = getelementptr i8, ptr %t310, i32 %t385
  store i32 423, ptr %t386
  %t387 = mul i32 38, 4
  %t388 = getelementptr i8, ptr %t310, i32 %t387
  store i32 181, ptr %t388
  %t389 = mul i32 39, 4
  %t390 = getelementptr i8, ptr %t310, i32 %t389
  store i32 309, ptr %t390
  %t391 = mul i32 40, 4
  %t392 = getelementptr i8, ptr %t310, i32 %t391
  store i32 233, ptr %t392
  %t393 = mul i32 41, 4
  %t394 = getelementptr i8, ptr %t310, i32 %t393
  store i32 325, ptr %t394
  %t395 = mul i32 42, 4
  %t396 = getelementptr i8, ptr %t310, i32 %t395
  store i32 267, ptr %t396
  %t397 = mul i32 43, 4
  %t398 = getelementptr i8, ptr %t310, i32 %t397
  store i32 50, ptr %t398
  %t399 = mul i32 44, 4
  %t400 = getelementptr i8, ptr %t310, i32 %t399
  store i32 189, ptr %t400
  %t401 = mul i32 45, 4
  %t402 = getelementptr i8, ptr %t310, i32 %t401
  store i32 137, ptr %t402
  %t403 = mul i32 46, 4
  %t404 = getelementptr i8, ptr %t310, i32 %t403
  store i32 384, ptr %t404
  %t405 = mul i32 47, 4
  %t406 = getelementptr i8, ptr %t310, i32 %t405
  store i32 285, ptr %t406
  %t407 = mul i32 48, 4
  %t408 = getelementptr i8, ptr %t310, i32 %t407
  store i32 117, ptr %t408
  %t409 = mul i32 49, 4
  %t410 = getelementptr i8, ptr %t310, i32 %t409
  store i32 23, ptr %t410
  %t411 = mul i32 50, 4
  %t412 = getelementptr i8, ptr %t310, i32 %t411
  store i32 10, ptr %t412
  %t413 = mul i32 51, 4
  %t414 = getelementptr i8, ptr %t310, i32 %t413
  store i32 216, ptr %t414
  %t415 = mul i32 52, 4
  %t416 = getelementptr i8, ptr %t310, i32 %t415
  store i32 308, ptr %t416
  %t417 = mul i32 53, 4
  %t418 = getelementptr i8, ptr %t310, i32 %t417
  store i32 261, ptr %t418
  %t419 = mul i32 54, 4
  %t420 = getelementptr i8, ptr %t310, i32 %t419
  store i32 199, ptr %t420
  %t421 = mul i32 55, 4
  %t422 = getelementptr i8, ptr %t310, i32 %t421
  store i32 285, ptr %t422
  %t423 = mul i32 56, 4
  %t424 = getelementptr i8, ptr %t310, i32 %t423
  store i32 343, ptr %t424
  %t425 = mul i32 57, 4
  %t426 = getelementptr i8, ptr %t310, i32 %t425
  store i32 470, ptr %t426
  %t427 = mul i32 58, 4
  %t428 = getelementptr i8, ptr %t310, i32 %t427
  store i32 476, ptr %t428
  %t429 = mul i32 59, 4
  %t430 = getelementptr i8, ptr %t310, i32 %t429
  store i32 29, ptr %t430
  %t431 = mul i32 60, 4
  %t432 = getelementptr i8, ptr %t310, i32 %t431
  store i32 121, ptr %t432
  %t433 = mul i32 61, 4
  %t434 = getelementptr i8, ptr %t310, i32 %t433
  store i32 327, ptr %t434
  %t435 = mul i32 62, 4
  %t436 = getelementptr i8, ptr %t310, i32 %t435
  store i32 384, ptr %t436
  %t437 = mul i32 63, 4
  %t438 = getelementptr i8, ptr %t310, i32 %t437
  store i32 312, ptr %t438
  %t439 = mul i32 64, 4
  %t440 = getelementptr i8, ptr %t310, i32 %t439
  store i32 182, ptr %t440
  %t441 = mul i32 65, 4
  %t442 = getelementptr i8, ptr %t310, i32 %t441
  store i32 96, ptr %t442
  %t443 = mul i32 66, 4
  %t444 = getelementptr i8, ptr %t310, i32 %t443
  store i32 193, ptr %t444
  %t445 = mul i32 67, 4
  %t446 = getelementptr i8, ptr %t310, i32 %t445
  store i32 485, ptr %t446
  %t447 = mul i32 68, 4
  %t448 = getelementptr i8, ptr %t310, i32 %t447
  store i32 50, ptr %t448
  %t449 = mul i32 69, 4
  %t450 = getelementptr i8, ptr %t310, i32 %t449
  store i32 142, ptr %t450
  %t451 = mul i32 70, 4
  %t452 = getelementptr i8, ptr %t310, i32 %t451
  store i32 277, ptr %t452
  %t453 = mul i32 71, 4
  %t454 = getelementptr i8, ptr %t310, i32 %t453
  store i32 445, ptr %t454
  %t455 = mul i32 72, 4
  %t456 = getelementptr i8, ptr %t310, i32 %t455
  store i32 359, ptr %t456
  %t457 = mul i32 73, 4
  %t458 = getelementptr i8, ptr %t310, i32 %t457
  store i32 320, ptr %t458
  %t459 = mul i32 74, 4
  %t460 = getelementptr i8, ptr %t310, i32 %t459
  store i32 119, ptr %t460
  %t461 = mul i32 75, 4
  %t462 = getelementptr i8, ptr %t310, i32 %t461
  store i32 92, ptr %t462
  %t463 = mul i32 76, 4
  %t464 = getelementptr i8, ptr %t310, i32 %t463
  store i32 35, ptr %t464
  %t465 = mul i32 77, 4
  %t466 = getelementptr i8, ptr %t310, i32 %t465
  store i32 227, ptr %t466
  %t467 = mul i32 78, 4
  %t468 = getelementptr i8, ptr %t310, i32 %t467
  store i32 493, ptr %t468
  %t469 = mul i32 79, 4
  %t470 = getelementptr i8, ptr %t310, i32 %t469
  store i32 234, ptr %t470
  %t471 = mul i32 80, 4
  %t472 = getelementptr i8, ptr %t310, i32 %t471
  store i32 211, ptr %t472
  %t473 = mul i32 81, 4
  %t474 = getelementptr i8, ptr %t310, i32 %t473
  store i32 464, ptr %t474
  %t475 = mul i32 82, 4
  %t476 = getelementptr i8, ptr %t310, i32 %t475
  store i32 299, ptr %t476
  %t477 = mul i32 83, 4
  %t478 = getelementptr i8, ptr %t310, i32 %t477
  store i32 312, ptr %t478
  %t479 = mul i32 84, 4
  %t480 = getelementptr i8, ptr %t310, i32 %t479
  store i32 234, ptr %t480
  %t481 = mul i32 85, 4
  %t482 = getelementptr i8, ptr %t310, i32 %t481
  store i32 189, ptr %t482
  %t483 = mul i32 86, 4
  %t484 = getelementptr i8, ptr %t310, i32 %t483
  store i32 47, ptr %t484
  %t485 = mul i32 87, 4
  %t486 = getelementptr i8, ptr %t310, i32 %t485
  store i32 134, ptr %t486
  %t487 = mul i32 88, 4
  %t488 = getelementptr i8, ptr %t310, i32 %t487
  store i32 356, ptr %t488
  %t489 = mul i32 89, 4
  %t490 = getelementptr i8, ptr %t310, i32 %t489
  store i32 161, ptr %t490
  %t491 = mul i32 90, 4
  %t492 = getelementptr i8, ptr %t310, i32 %t491
  store i32 22, ptr %t492
  %t493 = mul i32 91, 4
  %t494 = getelementptr i8, ptr %t310, i32 %t493
  store i32 433, ptr %t494
  %t495 = mul i32 92, 4
  %t496 = getelementptr i8, ptr %t310, i32 %t495
  store i32 108, ptr %t496
  %t497 = mul i32 93, 4
  %t498 = getelementptr i8, ptr %t310, i32 %t497
  store i32 141, ptr %t498
  %t499 = mul i32 94, 4
  %t500 = getelementptr i8, ptr %t310, i32 %t499
  store i32 46, ptr %t500
  %t501 = mul i32 95, 4
  %t502 = getelementptr i8, ptr %t310, i32 %t501
  store i32 385, ptr %t502
  %t503 = mul i32 96, 4
  %t504 = getelementptr i8, ptr %t310, i32 %t503
  store i32 303, ptr %t504
  %t505 = mul i32 97, 4
  %t506 = getelementptr i8, ptr %t310, i32 %t505
  store i32 239, ptr %t506
  %t507 = mul i32 98, 4
  %t508 = getelementptr i8, ptr %t310, i32 %t507
  store i32 483, ptr %t508
  %t509 = mul i32 99, 4
  %t510 = getelementptr i8, ptr %t310, i32 %t509
  store i32 499, ptr %t510
  %t511 = mul i32 100, 4
  %t512 = getelementptr i8, ptr %t310, i32 %t511
  store i32 165, ptr %t512
  %t513 = mul i32 101, 4
  %t514 = getelementptr i8, ptr %t310, i32 %t513
  store i32 118, ptr %t514
  %t515 = mul i32 102, 4
  %t516 = getelementptr i8, ptr %t310, i32 %t515
  store i32 311, ptr %t516
  %t517 = mul i32 103, 4
  %t518 = getelementptr i8, ptr %t310, i32 %t517
  store i32 435, ptr %t518
  %t519 = mul i32 104, 4
  %t520 = getelementptr i8, ptr %t310, i32 %t519
  store i32 182, ptr %t520
  %t521 = mul i32 105, 4
  %t522 = getelementptr i8, ptr %t310, i32 %t521
  store i32 147, ptr %t522
  %t523 = mul i32 106, 4
  %t524 = getelementptr i8, ptr %t310, i32 %t523
  store i32 424, ptr %t524
  %t525 = mul i32 107, 4
  %t526 = getelementptr i8, ptr %t310, i32 %t525
  store i32 218, ptr %t526
  %t527 = mul i32 108, 4
  %t528 = getelementptr i8, ptr %t310, i32 %t527
  store i32 50, ptr %t528
  %t529 = mul i32 109, 4
  %t530 = getelementptr i8, ptr %t310, i32 %t529
  store i32 460, ptr %t530
  %t531 = mul i32 110, 4
  %t532 = getelementptr i8, ptr %t310, i32 %t531
  store i32 49, ptr %t532
  %t533 = mul i32 111, 4
  %t534 = getelementptr i8, ptr %t310, i32 %t533
  store i32 339, ptr %t534
  %t535 = mul i32 112, 4
  %t536 = getelementptr i8, ptr %t310, i32 %t535
  store i32 330, ptr %t536
  %t537 = mul i32 113, 4
  %t538 = getelementptr i8, ptr %t310, i32 %t537
  store i32 363, ptr %t538
  %t539 = mul i32 114, 4
  %t540 = getelementptr i8, ptr %t310, i32 %t539
  store i32 313, ptr %t540
  %t541 = mul i32 115, 4
  %t542 = getelementptr i8, ptr %t310, i32 %t541
  store i32 333, ptr %t542
  %t543 = mul i32 116, 4
  %t544 = getelementptr i8, ptr %t310, i32 %t543
  store i32 212, ptr %t544
  %t545 = mul i32 117, 4
  %t546 = getelementptr i8, ptr %t310, i32 %t545
  store i32 240, ptr %t546
  %t547 = mul i32 118, 4
  %t548 = getelementptr i8, ptr %t310, i32 %t547
  store i32 14, ptr %t548
  %t549 = mul i32 119, 4
  %t550 = getelementptr i8, ptr %t310, i32 %t549
  store i32 168, ptr %t550
  %t551 = mul i32 120, 4
  %t552 = getelementptr i8, ptr %t310, i32 %t551
  store i32 488, ptr %t552
  %t553 = mul i32 121, 4
  %t554 = getelementptr i8, ptr %t310, i32 %t553
  store i32 279, ptr %t554
  %t555 = mul i32 122, 4
  %t556 = getelementptr i8, ptr %t310, i32 %t555
  store i32 483, ptr %t556
  %t557 = mul i32 123, 4
  %t558 = getelementptr i8, ptr %t310, i32 %t557
  store i32 90, ptr %t558
  %t559 = mul i32 124, 4
  %t560 = getelementptr i8, ptr %t310, i32 %t559
  store i32 99, ptr %t560
  %t561 = mul i32 125, 4
  %t562 = getelementptr i8, ptr %t310, i32 %t561
  store i32 166, ptr %t562
  %t563 = mul i32 126, 4
  %t564 = getelementptr i8, ptr %t310, i32 %t563
  store i32 159, ptr %t564
  %t565 = mul i32 127, 4
  %t566 = getelementptr i8, ptr %t310, i32 %t565
  store i32 399, ptr %t566
  %t567 = mul i32 128, 4
  %t568 = getelementptr i8, ptr %t310, i32 %t567
  store i32 445, ptr %t568
  %t569 = mul i32 129, 4
  %t570 = getelementptr i8, ptr %t310, i32 %t569
  store i32 136, ptr %t570
  %t571 = mul i32 130, 4
  %t572 = getelementptr i8, ptr %t310, i32 %t571
  store i32 294, ptr %t572
  %t573 = mul i32 131, 4
  %t574 = getelementptr i8, ptr %t310, i32 %t573
  store i32 70, ptr %t574
  %t575 = mul i32 132, 4
  %t576 = getelementptr i8, ptr %t310, i32 %t575
  store i32 256, ptr %t576
  %t577 = mul i32 133, 4
  %t578 = getelementptr i8, ptr %t310, i32 %t577
  store i32 473, ptr %t578
  %t579 = mul i32 134, 4
  %t580 = getelementptr i8, ptr %t310, i32 %t579
  store i32 294, ptr %t580
  %t581 = mul i32 135, 4
  %t582 = getelementptr i8, ptr %t310, i32 %t581
  store i32 350, ptr %t582
  %t583 = mul i32 136, 4
  %t584 = getelementptr i8, ptr %t310, i32 %t583
  store i32 195, ptr %t584
  %t585 = mul i32 137, 4
  %t586 = getelementptr i8, ptr %t310, i32 %t585
  store i32 405, ptr %t586
  %t587 = mul i32 138, 4
  %t588 = getelementptr i8, ptr %t310, i32 %t587
  store i32 273, ptr %t588
  %t589 = mul i32 139, 4
  %t590 = getelementptr i8, ptr %t310, i32 %t589
  store i32 172, ptr %t590
  %t591 = mul i32 140, 4
  %t592 = getelementptr i8, ptr %t310, i32 %t591
  store i32 47, ptr %t592
  %t593 = mul i32 141, 4
  %t594 = getelementptr i8, ptr %t310, i32 %t593
  store i32 360, ptr %t594
  %t595 = mul i32 142, 4
  %t596 = getelementptr i8, ptr %t310, i32 %t595
  store i32 222, ptr %t596
  %t597 = mul i32 143, 4
  %t598 = getelementptr i8, ptr %t310, i32 %t597
  store i32 73, ptr %t598
  %t599 = mul i32 144, 4
  %t600 = getelementptr i8, ptr %t310, i32 %t599
  store i32 101, ptr %t600
  %t601 = mul i32 145, 4
  %t602 = getelementptr i8, ptr %t310, i32 %t601
  store i32 208, ptr %t602
  %t603 = mul i32 146, 4
  %t604 = getelementptr i8, ptr %t310, i32 %t603
  store i32 309, ptr %t604
  %t605 = mul i32 147, 4
  %t606 = getelementptr i8, ptr %t310, i32 %t605
  store i32 448, ptr %t606
  %t607 = mul i32 148, 4
  %t608 = getelementptr i8, ptr %t310, i32 %t607
  store i32 233, ptr %t608
  %t609 = mul i32 149, 4
  %t610 = getelementptr i8, ptr %t310, i32 %t609
  store i32 349, ptr %t610
  %fill_values.slot611 = alloca ptr
  %fill_values.owned611 = alloca i1
  store ptr %t307, ptr %fill_values.slot611
  store i1 true, ptr %fill_values.owned611
  %t612 = call ptr @malloc(i64 608)
  %t613 = icmp ne ptr %t612, null
  br i1 %t613, label %alloc.ok2, label %alloc.fail2
alloc.fail2:
  %t614 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t614)
  unreachable
alloc.ok2:
  store i64 150, ptr %t612
  %t615 = getelementptr inbounds i8, ptr %t612, i64 8
  %t616 = mul i32 0, 4
  %t617 = getelementptr i8, ptr %t615, i32 %t616
  store i32 1, ptr %t617
  %t618 = mul i32 1, 4
  %t619 = getelementptr i8, ptr %t615, i32 %t618
  store i32 2, ptr %t619
  %t620 = mul i32 2, 4
  %t621 = getelementptr i8, ptr %t615, i32 %t620
  store i32 3, ptr %t621
  %t622 = mul i32 3, 4
  %t623 = getelementptr i8, ptr %t615, i32 %t622
  store i32 4, ptr %t623
  %t624 = mul i32 4, 4
  %t625 = getelementptr i8, ptr %t615, i32 %t624
  store i32 5, ptr %t625
  %t626 = mul i32 5, 4
  %t627 = getelementptr i8, ptr %t615, i32 %t626
  store i32 6, ptr %t627
  %t628 = mul i32 6, 4
  %t629 = getelementptr i8, ptr %t615, i32 %t628
  store i32 7, ptr %t629
  %t630 = mul i32 7, 4
  %t631 = getelementptr i8, ptr %t615, i32 %t630
  store i32 8, ptr %t631
  %t632 = mul i32 8, 4
  %t633 = getelementptr i8, ptr %t615, i32 %t632
  store i32 9, ptr %t633
  %t634 = mul i32 9, 4
  %t635 = getelementptr i8, ptr %t615, i32 %t634
  store i32 10, ptr %t635
  %t636 = mul i32 10, 4
  %t637 = getelementptr i8, ptr %t615, i32 %t636
  store i32 11, ptr %t637
  %t638 = mul i32 11, 4
  %t639 = getelementptr i8, ptr %t615, i32 %t638
  store i32 12, ptr %t639
  %t640 = mul i32 12, 4
  %t641 = getelementptr i8, ptr %t615, i32 %t640
  store i32 13, ptr %t641
  %t642 = mul i32 13, 4
  %t643 = getelementptr i8, ptr %t615, i32 %t642
  store i32 14, ptr %t643
  %t644 = mul i32 14, 4
  %t645 = getelementptr i8, ptr %t615, i32 %t644
  store i32 15, ptr %t645
  %t646 = mul i32 15, 4
  %t647 = getelementptr i8, ptr %t615, i32 %t646
  store i32 16, ptr %t647
  %t648 = mul i32 16, 4
  %t649 = getelementptr i8, ptr %t615, i32 %t648
  store i32 17, ptr %t649
  %t650 = mul i32 17, 4
  %t651 = getelementptr i8, ptr %t615, i32 %t650
  store i32 18, ptr %t651
  %t652 = mul i32 18, 4
  %t653 = getelementptr i8, ptr %t615, i32 %t652
  store i32 19, ptr %t653
  %t654 = mul i32 19, 4
  %t655 = getelementptr i8, ptr %t615, i32 %t654
  store i32 20, ptr %t655
  %t656 = mul i32 20, 4
  %t657 = getelementptr i8, ptr %t615, i32 %t656
  store i32 21, ptr %t657
  %t658 = mul i32 21, 4
  %t659 = getelementptr i8, ptr %t615, i32 %t658
  store i32 22, ptr %t659
  %t660 = mul i32 22, 4
  %t661 = getelementptr i8, ptr %t615, i32 %t660
  store i32 23, ptr %t661
  %t662 = mul i32 23, 4
  %t663 = getelementptr i8, ptr %t615, i32 %t662
  store i32 24, ptr %t663
  %t664 = mul i32 24, 4
  %t665 = getelementptr i8, ptr %t615, i32 %t664
  store i32 25, ptr %t665
  %t666 = mul i32 25, 4
  %t667 = getelementptr i8, ptr %t615, i32 %t666
  store i32 26, ptr %t667
  %t668 = mul i32 26, 4
  %t669 = getelementptr i8, ptr %t615, i32 %t668
  store i32 27, ptr %t669
  %t670 = mul i32 27, 4
  %t671 = getelementptr i8, ptr %t615, i32 %t670
  store i32 28, ptr %t671
  %t672 = mul i32 28, 4
  %t673 = getelementptr i8, ptr %t615, i32 %t672
  store i32 28, ptr %t673
  %t674 = mul i32 29, 4
  %t675 = getelementptr i8, ptr %t615, i32 %t674
  store i32 29, ptr %t675
  %t676 = mul i32 30, 4
  %t677 = getelementptr i8, ptr %t615, i32 %t676
  store i32 30, ptr %t677
  %t678 = mul i32 31, 4
  %t679 = getelementptr i8, ptr %t615, i32 %t678
  store i32 31, ptr %t679
  %t680 = mul i32 32, 4
  %t681 = getelementptr i8, ptr %t615, i32 %t680
  store i32 32, ptr %t681
  %t682 = mul i32 33, 4
  %t683 = getelementptr i8, ptr %t615, i32 %t682
  store i32 33, ptr %t683
  %t684 = mul i32 34, 4
  %t685 = getelementptr i8, ptr %t615, i32 %t684
  store i32 34, ptr %t685
  %t686 = mul i32 35, 4
  %t687 = getelementptr i8, ptr %t615, i32 %t686
  store i32 35, ptr %t687
  %t688 = mul i32 36, 4
  %t689 = getelementptr i8, ptr %t615, i32 %t688
  store i32 36, ptr %t689
  %t690 = mul i32 37, 4
  %t691 = getelementptr i8, ptr %t615, i32 %t690
  store i32 37, ptr %t691
  %t692 = mul i32 38, 4
  %t693 = getelementptr i8, ptr %t615, i32 %t692
  store i32 38, ptr %t693
  %t694 = mul i32 39, 4
  %t695 = getelementptr i8, ptr %t615, i32 %t694
  store i32 39, ptr %t695
  %t696 = mul i32 40, 4
  %t697 = getelementptr i8, ptr %t615, i32 %t696
  store i32 40, ptr %t697
  %t698 = mul i32 41, 4
  %t699 = getelementptr i8, ptr %t615, i32 %t698
  store i32 41, ptr %t699
  %t700 = mul i32 42, 4
  %t701 = getelementptr i8, ptr %t615, i32 %t700
  store i32 42, ptr %t701
  %t702 = mul i32 43, 4
  %t703 = getelementptr i8, ptr %t615, i32 %t702
  store i32 43, ptr %t703
  %t704 = mul i32 44, 4
  %t705 = getelementptr i8, ptr %t615, i32 %t704
  store i32 44, ptr %t705
  %t706 = mul i32 45, 4
  %t707 = getelementptr i8, ptr %t615, i32 %t706
  store i32 45, ptr %t707
  %t708 = mul i32 46, 4
  %t709 = getelementptr i8, ptr %t615, i32 %t708
  store i32 46, ptr %t709
  %t710 = mul i32 47, 4
  %t711 = getelementptr i8, ptr %t615, i32 %t710
  store i32 47, ptr %t711
  %t712 = mul i32 48, 4
  %t713 = getelementptr i8, ptr %t615, i32 %t712
  store i32 48, ptr %t713
  %t714 = mul i32 49, 4
  %t715 = getelementptr i8, ptr %t615, i32 %t714
  store i32 49, ptr %t715
  %t716 = mul i32 50, 4
  %t717 = getelementptr i8, ptr %t615, i32 %t716
  store i32 50, ptr %t717
  %t718 = mul i32 51, 4
  %t719 = getelementptr i8, ptr %t615, i32 %t718
  store i32 51, ptr %t719
  %t720 = mul i32 52, 4
  %t721 = getelementptr i8, ptr %t615, i32 %t720
  store i32 52, ptr %t721
  %t722 = mul i32 53, 4
  %t723 = getelementptr i8, ptr %t615, i32 %t722
  store i32 53, ptr %t723
  %t724 = mul i32 54, 4
  %t725 = getelementptr i8, ptr %t615, i32 %t724
  store i32 54, ptr %t725
  %t726 = mul i32 55, 4
  %t727 = getelementptr i8, ptr %t615, i32 %t726
  store i32 55, ptr %t727
  %t728 = mul i32 56, 4
  %t729 = getelementptr i8, ptr %t615, i32 %t728
  store i32 56, ptr %t729
  %t730 = mul i32 57, 4
  %t731 = getelementptr i8, ptr %t615, i32 %t730
  store i32 57, ptr %t731
  %t732 = mul i32 58, 4
  %t733 = getelementptr i8, ptr %t615, i32 %t732
  store i32 57, ptr %t733
  %t734 = mul i32 59, 4
  %t735 = getelementptr i8, ptr %t615, i32 %t734
  store i32 58, ptr %t735
  %t736 = mul i32 60, 4
  %t737 = getelementptr i8, ptr %t615, i32 %t736
  store i32 59, ptr %t737
  %t738 = mul i32 61, 4
  %t739 = getelementptr i8, ptr %t615, i32 %t738
  store i32 60, ptr %t739
  %t740 = mul i32 62, 4
  %t741 = getelementptr i8, ptr %t615, i32 %t740
  store i32 61, ptr %t741
  %t742 = mul i32 63, 4
  %t743 = getelementptr i8, ptr %t615, i32 %t742
  store i32 62, ptr %t743
  %t744 = mul i32 64, 4
  %t745 = getelementptr i8, ptr %t615, i32 %t744
  store i32 63, ptr %t745
  %t746 = mul i32 65, 4
  %t747 = getelementptr i8, ptr %t615, i32 %t746
  store i32 64, ptr %t747
  %t748 = mul i32 66, 4
  %t749 = getelementptr i8, ptr %t615, i32 %t748
  store i32 64, ptr %t749
  %t750 = mul i32 67, 4
  %t751 = getelementptr i8, ptr %t615, i32 %t750
  store i32 65, ptr %t751
  %t752 = mul i32 68, 4
  %t753 = getelementptr i8, ptr %t615, i32 %t752
  store i32 66, ptr %t753
  %t754 = mul i32 69, 4
  %t755 = getelementptr i8, ptr %t615, i32 %t754
  store i32 66, ptr %t755
  %t756 = mul i32 70, 4
  %t757 = getelementptr i8, ptr %t615, i32 %t756
  store i32 67, ptr %t757
  %t758 = mul i32 71, 4
  %t759 = getelementptr i8, ptr %t615, i32 %t758
  store i32 68, ptr %t759
  %t760 = mul i32 72, 4
  %t761 = getelementptr i8, ptr %t615, i32 %t760
  store i32 68, ptr %t761
  %t762 = mul i32 73, 4
  %t763 = getelementptr i8, ptr %t615, i32 %t762
  store i32 68, ptr %t763
  %t764 = mul i32 74, 4
  %t765 = getelementptr i8, ptr %t615, i32 %t764
  store i32 68, ptr %t765
  %t766 = mul i32 75, 4
  %t767 = getelementptr i8, ptr %t615, i32 %t766
  store i32 68, ptr %t767
  %t768 = mul i32 76, 4
  %t769 = getelementptr i8, ptr %t615, i32 %t768
  store i32 69, ptr %t769
  %t770 = mul i32 77, 4
  %t771 = getelementptr i8, ptr %t615, i32 %t770
  store i32 70, ptr %t771
  %t772 = mul i32 78, 4
  %t773 = getelementptr i8, ptr %t615, i32 %t772
  store i32 71, ptr %t773
  %t774 = mul i32 79, 4
  %t775 = getelementptr i8, ptr %t615, i32 %t774
  store i32 72, ptr %t775
  %t776 = mul i32 80, 4
  %t777 = getelementptr i8, ptr %t615, i32 %t776
  store i32 73, ptr %t777
  %t778 = mul i32 81, 4
  %t779 = getelementptr i8, ptr %t615, i32 %t778
  store i32 74, ptr %t779
  %t780 = mul i32 82, 4
  %t781 = getelementptr i8, ptr %t615, i32 %t780
  store i32 75, ptr %t781
  %t782 = mul i32 83, 4
  %t783 = getelementptr i8, ptr %t615, i32 %t782
  store i32 76, ptr %t783
  %t784 = mul i32 84, 4
  %t785 = getelementptr i8, ptr %t615, i32 %t784
  store i32 77, ptr %t785
  %t786 = mul i32 85, 4
  %t787 = getelementptr i8, ptr %t615, i32 %t786
  store i32 78, ptr %t787
  %t788 = mul i32 86, 4
  %t789 = getelementptr i8, ptr %t615, i32 %t788
  store i32 79, ptr %t789
  %t790 = mul i32 87, 4
  %t791 = getelementptr i8, ptr %t615, i32 %t790
  store i32 80, ptr %t791
  %t792 = mul i32 88, 4
  %t793 = getelementptr i8, ptr %t615, i32 %t792
  store i32 81, ptr %t793
  %t794 = mul i32 89, 4
  %t795 = getelementptr i8, ptr %t615, i32 %t794
  store i32 82, ptr %t795
  %t796 = mul i32 90, 4
  %t797 = getelementptr i8, ptr %t615, i32 %t796
  store i32 83, ptr %t797
  %t798 = mul i32 91, 4
  %t799 = getelementptr i8, ptr %t615, i32 %t798
  store i32 83, ptr %t799
  %t800 = mul i32 92, 4
  %t801 = getelementptr i8, ptr %t615, i32 %t800
  store i32 83, ptr %t801
  %t802 = mul i32 93, 4
  %t803 = getelementptr i8, ptr %t615, i32 %t802
  store i32 84, ptr %t803
  %t804 = mul i32 94, 4
  %t805 = getelementptr i8, ptr %t615, i32 %t804
  store i32 85, ptr %t805
  %t806 = mul i32 95, 4
  %t807 = getelementptr i8, ptr %t615, i32 %t806
  store i32 86, ptr %t807
  %t808 = mul i32 96, 4
  %t809 = getelementptr i8, ptr %t615, i32 %t808
  store i32 87, ptr %t809
  %t810 = mul i32 97, 4
  %t811 = getelementptr i8, ptr %t615, i32 %t810
  store i32 88, ptr %t811
  %t812 = mul i32 98, 4
  %t813 = getelementptr i8, ptr %t615, i32 %t812
  store i32 89, ptr %t813
  %t814 = mul i32 99, 4
  %t815 = getelementptr i8, ptr %t615, i32 %t814
  store i32 90, ptr %t815
  %t816 = mul i32 100, 4
  %t817 = getelementptr i8, ptr %t615, i32 %t816
  store i32 91, ptr %t817
  %t818 = mul i32 101, 4
  %t819 = getelementptr i8, ptr %t615, i32 %t818
  store i32 92, ptr %t819
  %t820 = mul i32 102, 4
  %t821 = getelementptr i8, ptr %t615, i32 %t820
  store i32 93, ptr %t821
  %t822 = mul i32 103, 4
  %t823 = getelementptr i8, ptr %t615, i32 %t822
  store i32 94, ptr %t823
  %t824 = mul i32 104, 4
  %t825 = getelementptr i8, ptr %t615, i32 %t824
  store i32 95, ptr %t825
  %t826 = mul i32 105, 4
  %t827 = getelementptr i8, ptr %t615, i32 %t826
  store i32 96, ptr %t827
  %t828 = mul i32 106, 4
  %t829 = getelementptr i8, ptr %t615, i32 %t828
  store i32 97, ptr %t829
  %t830 = mul i32 107, 4
  %t831 = getelementptr i8, ptr %t615, i32 %t830
  store i32 98, ptr %t831
  %t832 = mul i32 108, 4
  %t833 = getelementptr i8, ptr %t615, i32 %t832
  store i32 99, ptr %t833
  %t834 = mul i32 109, 4
  %t835 = getelementptr i8, ptr %t615, i32 %t834
  store i32 99, ptr %t835
  %t836 = mul i32 110, 4
  %t837 = getelementptr i8, ptr %t615, i32 %t836
  store i32 99, ptr %t837
  %t838 = mul i32 111, 4
  %t839 = getelementptr i8, ptr %t615, i32 %t838
  store i32 100, ptr %t839
  %t840 = mul i32 112, 4
  %t841 = getelementptr i8, ptr %t615, i32 %t840
  store i32 100, ptr %t841
  %t842 = mul i32 113, 4
  %t843 = getelementptr i8, ptr %t615, i32 %t842
  store i32 101, ptr %t843
  %t844 = mul i32 114, 4
  %t845 = getelementptr i8, ptr %t615, i32 %t844
  store i32 102, ptr %t845
  %t846 = mul i32 115, 4
  %t847 = getelementptr i8, ptr %t615, i32 %t846
  store i32 102, ptr %t847
  %t848 = mul i32 116, 4
  %t849 = getelementptr i8, ptr %t615, i32 %t848
  store i32 103, ptr %t849
  %t850 = mul i32 117, 4
  %t851 = getelementptr i8, ptr %t615, i32 %t850
  store i32 104, ptr %t851
  %t852 = mul i32 118, 4
  %t853 = getelementptr i8, ptr %t615, i32 %t852
  store i32 105, ptr %t853
  %t854 = mul i32 119, 4
  %t855 = getelementptr i8, ptr %t615, i32 %t854
  store i32 105, ptr %t855
  %t856 = mul i32 120, 4
  %t857 = getelementptr i8, ptr %t615, i32 %t856
  store i32 106, ptr %t857
  %t858 = mul i32 121, 4
  %t859 = getelementptr i8, ptr %t615, i32 %t858
  store i32 106, ptr %t859
  %t860 = mul i32 122, 4
  %t861 = getelementptr i8, ptr %t615, i32 %t860
  store i32 107, ptr %t861
  %t862 = mul i32 123, 4
  %t863 = getelementptr i8, ptr %t615, i32 %t862
  store i32 108, ptr %t863
  %t864 = mul i32 124, 4
  %t865 = getelementptr i8, ptr %t615, i32 %t864
  store i32 109, ptr %t865
  %t866 = mul i32 125, 4
  %t867 = getelementptr i8, ptr %t615, i32 %t866
  store i32 110, ptr %t867
  %t868 = mul i32 126, 4
  %t869 = getelementptr i8, ptr %t615, i32 %t868
  store i32 111, ptr %t869
  %t870 = mul i32 127, 4
  %t871 = getelementptr i8, ptr %t615, i32 %t870
  store i32 111, ptr %t871
  %t872 = mul i32 128, 4
  %t873 = getelementptr i8, ptr %t615, i32 %t872
  store i32 111, ptr %t873
  %t874 = mul i32 129, 4
  %t875 = getelementptr i8, ptr %t615, i32 %t874
  store i32 112, ptr %t875
  %t876 = mul i32 130, 4
  %t877 = getelementptr i8, ptr %t615, i32 %t876
  store i32 113, ptr %t877
  %t878 = mul i32 131, 4
  %t879 = getelementptr i8, ptr %t615, i32 %t878
  store i32 114, ptr %t879
  %t880 = mul i32 132, 4
  %t881 = getelementptr i8, ptr %t615, i32 %t880
  store i32 114, ptr %t881
  %t882 = mul i32 133, 4
  %t883 = getelementptr i8, ptr %t615, i32 %t882
  store i32 115, ptr %t883
  %t884 = mul i32 134, 4
  %t885 = getelementptr i8, ptr %t615, i32 %t884
  store i32 115, ptr %t885
  %t886 = mul i32 135, 4
  %t887 = getelementptr i8, ptr %t615, i32 %t886
  store i32 115, ptr %t887
  %t888 = mul i32 136, 4
  %t889 = getelementptr i8, ptr %t615, i32 %t888
  store i32 116, ptr %t889
  %t890 = mul i32 137, 4
  %t891 = getelementptr i8, ptr %t615, i32 %t890
  store i32 116, ptr %t891
  %t892 = mul i32 138, 4
  %t893 = getelementptr i8, ptr %t615, i32 %t892
  store i32 117, ptr %t893
  %t894 = mul i32 139, 4
  %t895 = getelementptr i8, ptr %t615, i32 %t894
  store i32 118, ptr %t895
  %t896 = mul i32 140, 4
  %t897 = getelementptr i8, ptr %t615, i32 %t896
  store i32 119, ptr %t897
  %t898 = mul i32 141, 4
  %t899 = getelementptr i8, ptr %t615, i32 %t898
  store i32 120, ptr %t899
  %t900 = mul i32 142, 4
  %t901 = getelementptr i8, ptr %t615, i32 %t900
  store i32 120, ptr %t901
  %t902 = mul i32 143, 4
  %t903 = getelementptr i8, ptr %t615, i32 %t902
  store i32 120, ptr %t903
  %t904 = mul i32 144, 4
  %t905 = getelementptr i8, ptr %t615, i32 %t904
  store i32 120, ptr %t905
  %t906 = mul i32 145, 4
  %t907 = getelementptr i8, ptr %t615, i32 %t906
  store i32 121, ptr %t907
  %t908 = mul i32 146, 4
  %t909 = getelementptr i8, ptr %t615, i32 %t908
  store i32 121, ptr %t909
  %t910 = mul i32 147, 4
  %t911 = getelementptr i8, ptr %t615, i32 %t910
  store i32 122, ptr %t911
  %t912 = mul i32 148, 4
  %t913 = getelementptr i8, ptr %t615, i32 %t912
  store i32 122, ptr %t913
  %t914 = mul i32 149, 4
  %t915 = getelementptr i8, ptr %t615, i32 %t914
  store i32 123, ptr %t915
  %fill_len.slot916 = alloca ptr
  %fill_len.owned916 = alloca i1
  store ptr %t612, ptr %fill_len.slot916
  store i1 true, ptr %fill_len.owned916
  %i.slot917 = alloca i32
  store i32 0, ptr %i.slot917
  br label %while.cond3
while.cond3:
  %t918 = load i32, ptr %i.slot917
  %t919 = icmp slt i32 %t918, 150
  br i1 %t919, label %while.body3, label %while.end3
while.body3:
  %t920 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t921 = load ptr, ptr %fill_keys.slot306
  %t922 = load i32, ptr %i.slot917
  %t923 = load i64, ptr %t921
  %t924 = zext i32 %t922 to i64
  %t925 = icmp ult i64 %t924, %t923
  br i1 %t925, label %bounds.ok4, label %bounds.fail4
bounds.fail4:
  %t926 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t926)
  unreachable
bounds.ok4:
  %t927 = getelementptr inbounds i8, ptr %t921, i64 8
  %t928 = mul i32 %t922, 4
  %t929 = getelementptr i8, ptr %t927, i32 %t928
  %t930 = load i32, ptr %t929
  %t931 = load ptr, ptr %fill_values.slot611
  %t932 = load i32, ptr %i.slot917
  %t933 = load i64, ptr %t931
  %t934 = zext i32 %t932 to i64
  %t935 = icmp ult i64 %t934, %t933
  br i1 %t935, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t936 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t936)
  unreachable
bounds.ok5:
  %t937 = getelementptr inbounds i8, ptr %t931, i64 8
  %t938 = mul i32 %t932, 4
  %t939 = getelementptr i8, ptr %t937, i32 %t938
  %t940 = load i32, ptr %t939
  call void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t920, i32 %t930, i32 %t940)
  %t941 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t942 = call i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t941)
  %t943 = load ptr, ptr %fill_len.slot916
  %t944 = load i32, ptr %i.slot917
  %t945 = load i64, ptr %t943
  %t946 = zext i32 %t944 to i64
  %t947 = icmp ult i64 %t946, %t945
  br i1 %t947, label %bounds.ok7, label %bounds.fail7
bounds.fail7:
  %t948 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t948)
  unreachable
bounds.ok7:
  %t949 = getelementptr inbounds i8, ptr %t943, i64 8
  %t950 = mul i32 %t944, 4
  %t951 = getelementptr i8, ptr %t949, i32 %t950
  %t952 = load i32, ptr %t951
  %t953 = icmp ne i32 %t942, %t952
  br i1 %t953, label %if.then6, label %if.else6
if.then6:
  %t954 = getelementptr inbounds { i32, [45 x i8] }, ptr @.str.6, i32 0, i32 1
  %t955 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t955, ptr %t954)
  %t956 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t956)
  call i32 @putchar(i32 10)
  %t957 = load i1, ptr %fill_len.owned916
  br i1 %t957, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t958 = load ptr, ptr %fill_len.slot916
  %t959 = load i64, ptr %t958
  call void @free(ptr %t958)
  br label %drop.local.end8
drop.local.end8:
  %t960 = load i1, ptr %fill_values.owned611
  br i1 %t960, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t961 = load ptr, ptr %fill_values.slot611
  %t962 = load i64, ptr %t961
  call void @free(ptr %t961)
  br label %drop.local.end9
drop.local.end9:
  %t963 = load i1, ptr %fill_keys.owned306
  br i1 %t963, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t964 = load ptr, ptr %fill_keys.slot306
  %t965 = load i64, ptr %t964
  call void @free(ptr %t964)
  br label %drop.local.end10
drop.local.end10:
  %t966 = load i1, ptr %d.owned1
  br i1 %t966, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t967 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t967)
  br label %drop.local.end11
drop.local.end11:
  ret i32 110
if.else6:
  br label %if.end6
if.end6:
  %t968 = load i32, ptr %i.slot917
  %t969 = add i32 %t968, 1
  store i32 %t969, ptr %i.slot917
  br label %while.cond3
while.end3:
  %t970 = call ptr @malloc(i64 1208)
  %t971 = icmp ne ptr %t970, null
  br i1 %t971, label %alloc.ok12, label %alloc.fail12
alloc.fail12:
  %t972 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t972)
  unreachable
alloc.ok12:
  store i64 300, ptr %t970
  %t973 = getelementptr inbounds i8, ptr %t970, i64 8
  %t974 = mul i32 0, 4
  %t975 = getelementptr i8, ptr %t973, i32 %t974
  store i32 3, ptr %t975
  %t976 = mul i32 1, 4
  %t977 = getelementptr i8, ptr %t973, i32 %t976
  store i32 2, ptr %t977
  %t978 = mul i32 2, 4
  %t979 = getelementptr i8, ptr %t973, i32 %t978
  store i32 0, ptr %t979
  %t980 = mul i32 3, 4
  %t981 = getelementptr i8, ptr %t973, i32 %t980
  store i32 2, ptr %t981
  %t982 = mul i32 4, 4
  %t983 = getelementptr i8, ptr %t973, i32 %t982
  store i32 0, ptr %t983
  %t984 = mul i32 5, 4
  %t985 = getelementptr i8, ptr %t973, i32 %t984
  store i32 0, ptr %t985
  %t986 = mul i32 6, 4
  %t987 = getelementptr i8, ptr %t973, i32 %t986
  store i32 0, ptr %t987
  %t988 = mul i32 7, 4
  %t989 = getelementptr i8, ptr %t973, i32 %t988
  store i32 0, ptr %t989
  %t990 = mul i32 8, 4
  %t991 = getelementptr i8, ptr %t973, i32 %t990
  store i32 3, ptr %t991
  %t992 = mul i32 9, 4
  %t993 = getelementptr i8, ptr %t973, i32 %t992
  store i32 1, ptr %t993
  %t994 = mul i32 10, 4
  %t995 = getelementptr i8, ptr %t973, i32 %t994
  store i32 1, ptr %t995
  %t996 = mul i32 11, 4
  %t997 = getelementptr i8, ptr %t973, i32 %t996
  store i32 2, ptr %t997
  %t998 = mul i32 12, 4
  %t999 = getelementptr i8, ptr %t973, i32 %t998
  store i32 4, ptr %t999
  %t1000 = mul i32 13, 4
  %t1001 = getelementptr i8, ptr %t973, i32 %t1000
  store i32 3, ptr %t1001
  %t1002 = mul i32 14, 4
  %t1003 = getelementptr i8, ptr %t973, i32 %t1002
  store i32 1, ptr %t1003
  %t1004 = mul i32 15, 4
  %t1005 = getelementptr i8, ptr %t973, i32 %t1004
  store i32 4, ptr %t1005
  %t1006 = mul i32 16, 4
  %t1007 = getelementptr i8, ptr %t973, i32 %t1006
  store i32 4, ptr %t1007
  %t1008 = mul i32 17, 4
  %t1009 = getelementptr i8, ptr %t973, i32 %t1008
  store i32 4, ptr %t1009
  %t1010 = mul i32 18, 4
  %t1011 = getelementptr i8, ptr %t973, i32 %t1010
  store i32 4, ptr %t1011
  %t1012 = mul i32 19, 4
  %t1013 = getelementptr i8, ptr %t973, i32 %t1012
  store i32 2, ptr %t1013
  %t1014 = mul i32 20, 4
  %t1015 = getelementptr i8, ptr %t973, i32 %t1014
  store i32 1, ptr %t1015
  %t1016 = mul i32 21, 4
  %t1017 = getelementptr i8, ptr %t973, i32 %t1016
  store i32 4, ptr %t1017
  %t1018 = mul i32 22, 4
  %t1019 = getelementptr i8, ptr %t973, i32 %t1018
  store i32 0, ptr %t1019
  %t1020 = mul i32 23, 4
  %t1021 = getelementptr i8, ptr %t973, i32 %t1020
  store i32 3, ptr %t1021
  %t1022 = mul i32 24, 4
  %t1023 = getelementptr i8, ptr %t973, i32 %t1022
  store i32 3, ptr %t1023
  %t1024 = mul i32 25, 4
  %t1025 = getelementptr i8, ptr %t973, i32 %t1024
  store i32 2, ptr %t1025
  %t1026 = mul i32 26, 4
  %t1027 = getelementptr i8, ptr %t973, i32 %t1026
  store i32 0, ptr %t1027
  %t1028 = mul i32 27, 4
  %t1029 = getelementptr i8, ptr %t973, i32 %t1028
  store i32 0, ptr %t1029
  %t1030 = mul i32 28, 4
  %t1031 = getelementptr i8, ptr %t973, i32 %t1030
  store i32 2, ptr %t1031
  %t1032 = mul i32 29, 4
  %t1033 = getelementptr i8, ptr %t973, i32 %t1032
  store i32 2, ptr %t1033
  %t1034 = mul i32 30, 4
  %t1035 = getelementptr i8, ptr %t973, i32 %t1034
  store i32 1, ptr %t1035
  %t1036 = mul i32 31, 4
  %t1037 = getelementptr i8, ptr %t973, i32 %t1036
  store i32 1, ptr %t1037
  %t1038 = mul i32 32, 4
  %t1039 = getelementptr i8, ptr %t973, i32 %t1038
  store i32 1, ptr %t1039
  %t1040 = mul i32 33, 4
  %t1041 = getelementptr i8, ptr %t973, i32 %t1040
  store i32 0, ptr %t1041
  %t1042 = mul i32 34, 4
  %t1043 = getelementptr i8, ptr %t973, i32 %t1042
  store i32 2, ptr %t1043
  %t1044 = mul i32 35, 4
  %t1045 = getelementptr i8, ptr %t973, i32 %t1044
  store i32 4, ptr %t1045
  %t1046 = mul i32 36, 4
  %t1047 = getelementptr i8, ptr %t973, i32 %t1046
  store i32 3, ptr %t1047
  %t1048 = mul i32 37, 4
  %t1049 = getelementptr i8, ptr %t973, i32 %t1048
  store i32 3, ptr %t1049
  %t1050 = mul i32 38, 4
  %t1051 = getelementptr i8, ptr %t973, i32 %t1050
  store i32 3, ptr %t1051
  %t1052 = mul i32 39, 4
  %t1053 = getelementptr i8, ptr %t973, i32 %t1052
  store i32 2, ptr %t1053
  %t1054 = mul i32 40, 4
  %t1055 = getelementptr i8, ptr %t973, i32 %t1054
  store i32 2, ptr %t1055
  %t1056 = mul i32 41, 4
  %t1057 = getelementptr i8, ptr %t973, i32 %t1056
  store i32 0, ptr %t1057
  %t1058 = mul i32 42, 4
  %t1059 = getelementptr i8, ptr %t973, i32 %t1058
  store i32 1, ptr %t1059
  %t1060 = mul i32 43, 4
  %t1061 = getelementptr i8, ptr %t973, i32 %t1060
  store i32 0, ptr %t1061
  %t1062 = mul i32 44, 4
  %t1063 = getelementptr i8, ptr %t973, i32 %t1062
  store i32 1, ptr %t1063
  %t1064 = mul i32 45, 4
  %t1065 = getelementptr i8, ptr %t973, i32 %t1064
  store i32 1, ptr %t1065
  %t1066 = mul i32 46, 4
  %t1067 = getelementptr i8, ptr %t973, i32 %t1066
  store i32 2, ptr %t1067
  %t1068 = mul i32 47, 4
  %t1069 = getelementptr i8, ptr %t973, i32 %t1068
  store i32 0, ptr %t1069
  %t1070 = mul i32 48, 4
  %t1071 = getelementptr i8, ptr %t973, i32 %t1070
  store i32 4, ptr %t1071
  %t1072 = mul i32 49, 4
  %t1073 = getelementptr i8, ptr %t973, i32 %t1072
  store i32 1, ptr %t1073
  %t1074 = mul i32 50, 4
  %t1075 = getelementptr i8, ptr %t973, i32 %t1074
  store i32 1, ptr %t1075
  %t1076 = mul i32 51, 4
  %t1077 = getelementptr i8, ptr %t973, i32 %t1076
  store i32 4, ptr %t1077
  %t1078 = mul i32 52, 4
  %t1079 = getelementptr i8, ptr %t973, i32 %t1078
  store i32 4, ptr %t1079
  %t1080 = mul i32 53, 4
  %t1081 = getelementptr i8, ptr %t973, i32 %t1080
  store i32 2, ptr %t1081
  %t1082 = mul i32 54, 4
  %t1083 = getelementptr i8, ptr %t973, i32 %t1082
  store i32 1, ptr %t1083
  %t1084 = mul i32 55, 4
  %t1085 = getelementptr i8, ptr %t973, i32 %t1084
  store i32 2, ptr %t1085
  %t1086 = mul i32 56, 4
  %t1087 = getelementptr i8, ptr %t973, i32 %t1086
  store i32 3, ptr %t1087
  %t1088 = mul i32 57, 4
  %t1089 = getelementptr i8, ptr %t973, i32 %t1088
  store i32 1, ptr %t1089
  %t1090 = mul i32 58, 4
  %t1091 = getelementptr i8, ptr %t973, i32 %t1090
  store i32 3, ptr %t1091
  %t1092 = mul i32 59, 4
  %t1093 = getelementptr i8, ptr %t973, i32 %t1092
  store i32 3, ptr %t1093
  %t1094 = mul i32 60, 4
  %t1095 = getelementptr i8, ptr %t973, i32 %t1094
  store i32 2, ptr %t1095
  %t1096 = mul i32 61, 4
  %t1097 = getelementptr i8, ptr %t973, i32 %t1096
  store i32 1, ptr %t1097
  %t1098 = mul i32 62, 4
  %t1099 = getelementptr i8, ptr %t973, i32 %t1098
  store i32 2, ptr %t1099
  %t1100 = mul i32 63, 4
  %t1101 = getelementptr i8, ptr %t973, i32 %t1100
  store i32 1, ptr %t1101
  %t1102 = mul i32 64, 4
  %t1103 = getelementptr i8, ptr %t973, i32 %t1102
  store i32 2, ptr %t1103
  %t1104 = mul i32 65, 4
  %t1105 = getelementptr i8, ptr %t973, i32 %t1104
  store i32 4, ptr %t1105
  %t1106 = mul i32 66, 4
  %t1107 = getelementptr i8, ptr %t973, i32 %t1106
  store i32 4, ptr %t1107
  %t1108 = mul i32 67, 4
  %t1109 = getelementptr i8, ptr %t973, i32 %t1108
  store i32 4, ptr %t1109
  %t1110 = mul i32 68, 4
  %t1111 = getelementptr i8, ptr %t973, i32 %t1110
  store i32 2, ptr %t1111
  %t1112 = mul i32 69, 4
  %t1113 = getelementptr i8, ptr %t973, i32 %t1112
  store i32 3, ptr %t1113
  %t1114 = mul i32 70, 4
  %t1115 = getelementptr i8, ptr %t973, i32 %t1114
  store i32 4, ptr %t1115
  %t1116 = mul i32 71, 4
  %t1117 = getelementptr i8, ptr %t973, i32 %t1116
  store i32 4, ptr %t1117
  %t1118 = mul i32 72, 4
  %t1119 = getelementptr i8, ptr %t973, i32 %t1118
  store i32 0, ptr %t1119
  %t1120 = mul i32 73, 4
  %t1121 = getelementptr i8, ptr %t973, i32 %t1120
  store i32 3, ptr %t1121
  %t1122 = mul i32 74, 4
  %t1123 = getelementptr i8, ptr %t973, i32 %t1122
  store i32 0, ptr %t1123
  %t1124 = mul i32 75, 4
  %t1125 = getelementptr i8, ptr %t973, i32 %t1124
  store i32 3, ptr %t1125
  %t1126 = mul i32 76, 4
  %t1127 = getelementptr i8, ptr %t973, i32 %t1126
  store i32 4, ptr %t1127
  %t1128 = mul i32 77, 4
  %t1129 = getelementptr i8, ptr %t973, i32 %t1128
  store i32 3, ptr %t1129
  %t1130 = mul i32 78, 4
  %t1131 = getelementptr i8, ptr %t973, i32 %t1130
  store i32 4, ptr %t1131
  %t1132 = mul i32 79, 4
  %t1133 = getelementptr i8, ptr %t973, i32 %t1132
  store i32 3, ptr %t1133
  %t1134 = mul i32 80, 4
  %t1135 = getelementptr i8, ptr %t973, i32 %t1134
  store i32 2, ptr %t1135
  %t1136 = mul i32 81, 4
  %t1137 = getelementptr i8, ptr %t973, i32 %t1136
  store i32 1, ptr %t1137
  %t1138 = mul i32 82, 4
  %t1139 = getelementptr i8, ptr %t973, i32 %t1138
  store i32 1, ptr %t1139
  %t1140 = mul i32 83, 4
  %t1141 = getelementptr i8, ptr %t973, i32 %t1140
  store i32 3, ptr %t1141
  %t1142 = mul i32 84, 4
  %t1143 = getelementptr i8, ptr %t973, i32 %t1142
  store i32 4, ptr %t1143
  %t1144 = mul i32 85, 4
  %t1145 = getelementptr i8, ptr %t973, i32 %t1144
  store i32 2, ptr %t1145
  %t1146 = mul i32 86, 4
  %t1147 = getelementptr i8, ptr %t973, i32 %t1146
  store i32 1, ptr %t1147
  %t1148 = mul i32 87, 4
  %t1149 = getelementptr i8, ptr %t973, i32 %t1148
  store i32 1, ptr %t1149
  %t1150 = mul i32 88, 4
  %t1151 = getelementptr i8, ptr %t973, i32 %t1150
  store i32 2, ptr %t1151
  %t1152 = mul i32 89, 4
  %t1153 = getelementptr i8, ptr %t973, i32 %t1152
  store i32 3, ptr %t1153
  %t1154 = mul i32 90, 4
  %t1155 = getelementptr i8, ptr %t973, i32 %t1154
  store i32 3, ptr %t1155
  %t1156 = mul i32 91, 4
  %t1157 = getelementptr i8, ptr %t973, i32 %t1156
  store i32 3, ptr %t1157
  %t1158 = mul i32 92, 4
  %t1159 = getelementptr i8, ptr %t973, i32 %t1158
  store i32 2, ptr %t1159
  %t1160 = mul i32 93, 4
  %t1161 = getelementptr i8, ptr %t973, i32 %t1160
  store i32 4, ptr %t1161
  %t1162 = mul i32 94, 4
  %t1163 = getelementptr i8, ptr %t973, i32 %t1162
  store i32 0, ptr %t1163
  %t1164 = mul i32 95, 4
  %t1165 = getelementptr i8, ptr %t973, i32 %t1164
  store i32 3, ptr %t1165
  %t1166 = mul i32 96, 4
  %t1167 = getelementptr i8, ptr %t973, i32 %t1166
  store i32 0, ptr %t1167
  %t1168 = mul i32 97, 4
  %t1169 = getelementptr i8, ptr %t973, i32 %t1168
  store i32 1, ptr %t1169
  %t1170 = mul i32 98, 4
  %t1171 = getelementptr i8, ptr %t973, i32 %t1170
  store i32 0, ptr %t1171
  %t1172 = mul i32 99, 4
  %t1173 = getelementptr i8, ptr %t973, i32 %t1172
  store i32 3, ptr %t1173
  %t1174 = mul i32 100, 4
  %t1175 = getelementptr i8, ptr %t973, i32 %t1174
  store i32 4, ptr %t1175
  %t1176 = mul i32 101, 4
  %t1177 = getelementptr i8, ptr %t973, i32 %t1176
  store i32 4, ptr %t1177
  %t1178 = mul i32 102, 4
  %t1179 = getelementptr i8, ptr %t973, i32 %t1178
  store i32 0, ptr %t1179
  %t1180 = mul i32 103, 4
  %t1181 = getelementptr i8, ptr %t973, i32 %t1180
  store i32 0, ptr %t1181
  %t1182 = mul i32 104, 4
  %t1183 = getelementptr i8, ptr %t973, i32 %t1182
  store i32 1, ptr %t1183
  %t1184 = mul i32 105, 4
  %t1185 = getelementptr i8, ptr %t973, i32 %t1184
  store i32 4, ptr %t1185
  %t1186 = mul i32 106, 4
  %t1187 = getelementptr i8, ptr %t973, i32 %t1186
  store i32 2, ptr %t1187
  %t1188 = mul i32 107, 4
  %t1189 = getelementptr i8, ptr %t973, i32 %t1188
  store i32 2, ptr %t1189
  %t1190 = mul i32 108, 4
  %t1191 = getelementptr i8, ptr %t973, i32 %t1190
  store i32 1, ptr %t1191
  %t1192 = mul i32 109, 4
  %t1193 = getelementptr i8, ptr %t973, i32 %t1192
  store i32 0, ptr %t1193
  %t1194 = mul i32 110, 4
  %t1195 = getelementptr i8, ptr %t973, i32 %t1194
  store i32 2, ptr %t1195
  %t1196 = mul i32 111, 4
  %t1197 = getelementptr i8, ptr %t973, i32 %t1196
  store i32 2, ptr %t1197
  %t1198 = mul i32 112, 4
  %t1199 = getelementptr i8, ptr %t973, i32 %t1198
  store i32 4, ptr %t1199
  %t1200 = mul i32 113, 4
  %t1201 = getelementptr i8, ptr %t973, i32 %t1200
  store i32 2, ptr %t1201
  %t1202 = mul i32 114, 4
  %t1203 = getelementptr i8, ptr %t973, i32 %t1202
  store i32 4, ptr %t1203
  %t1204 = mul i32 115, 4
  %t1205 = getelementptr i8, ptr %t973, i32 %t1204
  store i32 3, ptr %t1205
  %t1206 = mul i32 116, 4
  %t1207 = getelementptr i8, ptr %t973, i32 %t1206
  store i32 0, ptr %t1207
  %t1208 = mul i32 117, 4
  %t1209 = getelementptr i8, ptr %t973, i32 %t1208
  store i32 1, ptr %t1209
  %t1210 = mul i32 118, 4
  %t1211 = getelementptr i8, ptr %t973, i32 %t1210
  store i32 4, ptr %t1211
  %t1212 = mul i32 119, 4
  %t1213 = getelementptr i8, ptr %t973, i32 %t1212
  store i32 4, ptr %t1213
  %t1214 = mul i32 120, 4
  %t1215 = getelementptr i8, ptr %t973, i32 %t1214
  store i32 1, ptr %t1215
  %t1216 = mul i32 121, 4
  %t1217 = getelementptr i8, ptr %t973, i32 %t1216
  store i32 4, ptr %t1217
  %t1218 = mul i32 122, 4
  %t1219 = getelementptr i8, ptr %t973, i32 %t1218
  store i32 3, ptr %t1219
  %t1220 = mul i32 123, 4
  %t1221 = getelementptr i8, ptr %t973, i32 %t1220
  store i32 0, ptr %t1221
  %t1222 = mul i32 124, 4
  %t1223 = getelementptr i8, ptr %t973, i32 %t1222
  store i32 3, ptr %t1223
  %t1224 = mul i32 125, 4
  %t1225 = getelementptr i8, ptr %t973, i32 %t1224
  store i32 3, ptr %t1225
  %t1226 = mul i32 126, 4
  %t1227 = getelementptr i8, ptr %t973, i32 %t1226
  store i32 4, ptr %t1227
  %t1228 = mul i32 127, 4
  %t1229 = getelementptr i8, ptr %t973, i32 %t1228
  store i32 1, ptr %t1229
  %t1230 = mul i32 128, 4
  %t1231 = getelementptr i8, ptr %t973, i32 %t1230
  store i32 0, ptr %t1231
  %t1232 = mul i32 129, 4
  %t1233 = getelementptr i8, ptr %t973, i32 %t1232
  store i32 3, ptr %t1233
  %t1234 = mul i32 130, 4
  %t1235 = getelementptr i8, ptr %t973, i32 %t1234
  store i32 0, ptr %t1235
  %t1236 = mul i32 131, 4
  %t1237 = getelementptr i8, ptr %t973, i32 %t1236
  store i32 1, ptr %t1237
  %t1238 = mul i32 132, 4
  %t1239 = getelementptr i8, ptr %t973, i32 %t1238
  store i32 2, ptr %t1239
  %t1240 = mul i32 133, 4
  %t1241 = getelementptr i8, ptr %t973, i32 %t1240
  store i32 1, ptr %t1241
  %t1242 = mul i32 134, 4
  %t1243 = getelementptr i8, ptr %t973, i32 %t1242
  store i32 0, ptr %t1243
  %t1244 = mul i32 135, 4
  %t1245 = getelementptr i8, ptr %t973, i32 %t1244
  store i32 3, ptr %t1245
  %t1246 = mul i32 136, 4
  %t1247 = getelementptr i8, ptr %t973, i32 %t1246
  store i32 1, ptr %t1247
  %t1248 = mul i32 137, 4
  %t1249 = getelementptr i8, ptr %t973, i32 %t1248
  store i32 1, ptr %t1249
  %t1250 = mul i32 138, 4
  %t1251 = getelementptr i8, ptr %t973, i32 %t1250
  store i32 2, ptr %t1251
  %t1252 = mul i32 139, 4
  %t1253 = getelementptr i8, ptr %t973, i32 %t1252
  store i32 2, ptr %t1253
  %t1254 = mul i32 140, 4
  %t1255 = getelementptr i8, ptr %t973, i32 %t1254
  store i32 0, ptr %t1255
  %t1256 = mul i32 141, 4
  %t1257 = getelementptr i8, ptr %t973, i32 %t1256
  store i32 1, ptr %t1257
  %t1258 = mul i32 142, 4
  %t1259 = getelementptr i8, ptr %t973, i32 %t1258
  store i32 4, ptr %t1259
  %t1260 = mul i32 143, 4
  %t1261 = getelementptr i8, ptr %t973, i32 %t1260
  store i32 4, ptr %t1261
  %t1262 = mul i32 144, 4
  %t1263 = getelementptr i8, ptr %t973, i32 %t1262
  store i32 0, ptr %t1263
  %t1264 = mul i32 145, 4
  %t1265 = getelementptr i8, ptr %t973, i32 %t1264
  store i32 3, ptr %t1265
  %t1266 = mul i32 146, 4
  %t1267 = getelementptr i8, ptr %t973, i32 %t1266
  store i32 3, ptr %t1267
  %t1268 = mul i32 147, 4
  %t1269 = getelementptr i8, ptr %t973, i32 %t1268
  store i32 3, ptr %t1269
  %t1270 = mul i32 148, 4
  %t1271 = getelementptr i8, ptr %t973, i32 %t1270
  store i32 4, ptr %t1271
  %t1272 = mul i32 149, 4
  %t1273 = getelementptr i8, ptr %t973, i32 %t1272
  store i32 4, ptr %t1273
  %t1274 = mul i32 150, 4
  %t1275 = getelementptr i8, ptr %t973, i32 %t1274
  store i32 1, ptr %t1275
  %t1276 = mul i32 151, 4
  %t1277 = getelementptr i8, ptr %t973, i32 %t1276
  store i32 3, ptr %t1277
  %t1278 = mul i32 152, 4
  %t1279 = getelementptr i8, ptr %t973, i32 %t1278
  store i32 4, ptr %t1279
  %t1280 = mul i32 153, 4
  %t1281 = getelementptr i8, ptr %t973, i32 %t1280
  store i32 4, ptr %t1281
  %t1282 = mul i32 154, 4
  %t1283 = getelementptr i8, ptr %t973, i32 %t1282
  store i32 3, ptr %t1283
  %t1284 = mul i32 155, 4
  %t1285 = getelementptr i8, ptr %t973, i32 %t1284
  store i32 0, ptr %t1285
  %t1286 = mul i32 156, 4
  %t1287 = getelementptr i8, ptr %t973, i32 %t1286
  store i32 0, ptr %t1287
  %t1288 = mul i32 157, 4
  %t1289 = getelementptr i8, ptr %t973, i32 %t1288
  store i32 4, ptr %t1289
  %t1290 = mul i32 158, 4
  %t1291 = getelementptr i8, ptr %t973, i32 %t1290
  store i32 1, ptr %t1291
  %t1292 = mul i32 159, 4
  %t1293 = getelementptr i8, ptr %t973, i32 %t1292
  store i32 0, ptr %t1293
  %t1294 = mul i32 160, 4
  %t1295 = getelementptr i8, ptr %t973, i32 %t1294
  store i32 1, ptr %t1295
  %t1296 = mul i32 161, 4
  %t1297 = getelementptr i8, ptr %t973, i32 %t1296
  store i32 0, ptr %t1297
  %t1298 = mul i32 162, 4
  %t1299 = getelementptr i8, ptr %t973, i32 %t1298
  store i32 1, ptr %t1299
  %t1300 = mul i32 163, 4
  %t1301 = getelementptr i8, ptr %t973, i32 %t1300
  store i32 4, ptr %t1301
  %t1302 = mul i32 164, 4
  %t1303 = getelementptr i8, ptr %t973, i32 %t1302
  store i32 1, ptr %t1303
  %t1304 = mul i32 165, 4
  %t1305 = getelementptr i8, ptr %t973, i32 %t1304
  store i32 4, ptr %t1305
  %t1306 = mul i32 166, 4
  %t1307 = getelementptr i8, ptr %t973, i32 %t1306
  store i32 1, ptr %t1307
  %t1308 = mul i32 167, 4
  %t1309 = getelementptr i8, ptr %t973, i32 %t1308
  store i32 2, ptr %t1309
  %t1310 = mul i32 168, 4
  %t1311 = getelementptr i8, ptr %t973, i32 %t1310
  store i32 1, ptr %t1311
  %t1312 = mul i32 169, 4
  %t1313 = getelementptr i8, ptr %t973, i32 %t1312
  store i32 4, ptr %t1313
  %t1314 = mul i32 170, 4
  %t1315 = getelementptr i8, ptr %t973, i32 %t1314
  store i32 0, ptr %t1315
  %t1316 = mul i32 171, 4
  %t1317 = getelementptr i8, ptr %t973, i32 %t1316
  store i32 3, ptr %t1317
  %t1318 = mul i32 172, 4
  %t1319 = getelementptr i8, ptr %t973, i32 %t1318
  store i32 0, ptr %t1319
  %t1320 = mul i32 173, 4
  %t1321 = getelementptr i8, ptr %t973, i32 %t1320
  store i32 4, ptr %t1321
  %t1322 = mul i32 174, 4
  %t1323 = getelementptr i8, ptr %t973, i32 %t1322
  store i32 4, ptr %t1323
  %t1324 = mul i32 175, 4
  %t1325 = getelementptr i8, ptr %t973, i32 %t1324
  store i32 1, ptr %t1325
  %t1326 = mul i32 176, 4
  %t1327 = getelementptr i8, ptr %t973, i32 %t1326
  store i32 4, ptr %t1327
  %t1328 = mul i32 177, 4
  %t1329 = getelementptr i8, ptr %t973, i32 %t1328
  store i32 0, ptr %t1329
  %t1330 = mul i32 178, 4
  %t1331 = getelementptr i8, ptr %t973, i32 %t1330
  store i32 0, ptr %t1331
  %t1332 = mul i32 179, 4
  %t1333 = getelementptr i8, ptr %t973, i32 %t1332
  store i32 1, ptr %t1333
  %t1334 = mul i32 180, 4
  %t1335 = getelementptr i8, ptr %t973, i32 %t1334
  store i32 2, ptr %t1335
  %t1336 = mul i32 181, 4
  %t1337 = getelementptr i8, ptr %t973, i32 %t1336
  store i32 2, ptr %t1337
  %t1338 = mul i32 182, 4
  %t1339 = getelementptr i8, ptr %t973, i32 %t1338
  store i32 1, ptr %t1339
  %t1340 = mul i32 183, 4
  %t1341 = getelementptr i8, ptr %t973, i32 %t1340
  store i32 0, ptr %t1341
  %t1342 = mul i32 184, 4
  %t1343 = getelementptr i8, ptr %t973, i32 %t1342
  store i32 1, ptr %t1343
  %t1344 = mul i32 185, 4
  %t1345 = getelementptr i8, ptr %t973, i32 %t1344
  store i32 2, ptr %t1345
  %t1346 = mul i32 186, 4
  %t1347 = getelementptr i8, ptr %t973, i32 %t1346
  store i32 3, ptr %t1347
  %t1348 = mul i32 187, 4
  %t1349 = getelementptr i8, ptr %t973, i32 %t1348
  store i32 2, ptr %t1349
  %t1350 = mul i32 188, 4
  %t1351 = getelementptr i8, ptr %t973, i32 %t1350
  store i32 0, ptr %t1351
  %t1352 = mul i32 189, 4
  %t1353 = getelementptr i8, ptr %t973, i32 %t1352
  store i32 3, ptr %t1353
  %t1354 = mul i32 190, 4
  %t1355 = getelementptr i8, ptr %t973, i32 %t1354
  store i32 0, ptr %t1355
  %t1356 = mul i32 191, 4
  %t1357 = getelementptr i8, ptr %t973, i32 %t1356
  store i32 3, ptr %t1357
  %t1358 = mul i32 192, 4
  %t1359 = getelementptr i8, ptr %t973, i32 %t1358
  store i32 3, ptr %t1359
  %t1360 = mul i32 193, 4
  %t1361 = getelementptr i8, ptr %t973, i32 %t1360
  store i32 3, ptr %t1361
  %t1362 = mul i32 194, 4
  %t1363 = getelementptr i8, ptr %t973, i32 %t1362
  store i32 4, ptr %t1363
  %t1364 = mul i32 195, 4
  %t1365 = getelementptr i8, ptr %t973, i32 %t1364
  store i32 3, ptr %t1365
  %t1366 = mul i32 196, 4
  %t1367 = getelementptr i8, ptr %t973, i32 %t1366
  store i32 0, ptr %t1367
  %t1368 = mul i32 197, 4
  %t1369 = getelementptr i8, ptr %t973, i32 %t1368
  store i32 1, ptr %t1369
  %t1370 = mul i32 198, 4
  %t1371 = getelementptr i8, ptr %t973, i32 %t1370
  store i32 3, ptr %t1371
  %t1372 = mul i32 199, 4
  %t1373 = getelementptr i8, ptr %t973, i32 %t1372
  store i32 3, ptr %t1373
  %t1374 = mul i32 200, 4
  %t1375 = getelementptr i8, ptr %t973, i32 %t1374
  store i32 2, ptr %t1375
  %t1376 = mul i32 201, 4
  %t1377 = getelementptr i8, ptr %t973, i32 %t1376
  store i32 3, ptr %t1377
  %t1378 = mul i32 202, 4
  %t1379 = getelementptr i8, ptr %t973, i32 %t1378
  store i32 2, ptr %t1379
  %t1380 = mul i32 203, 4
  %t1381 = getelementptr i8, ptr %t973, i32 %t1380
  store i32 0, ptr %t1381
  %t1382 = mul i32 204, 4
  %t1383 = getelementptr i8, ptr %t973, i32 %t1382
  store i32 1, ptr %t1383
  %t1384 = mul i32 205, 4
  %t1385 = getelementptr i8, ptr %t973, i32 %t1384
  store i32 3, ptr %t1385
  %t1386 = mul i32 206, 4
  %t1387 = getelementptr i8, ptr %t973, i32 %t1386
  store i32 2, ptr %t1387
  %t1388 = mul i32 207, 4
  %t1389 = getelementptr i8, ptr %t973, i32 %t1388
  store i32 1, ptr %t1389
  %t1390 = mul i32 208, 4
  %t1391 = getelementptr i8, ptr %t973, i32 %t1390
  store i32 4, ptr %t1391
  %t1392 = mul i32 209, 4
  %t1393 = getelementptr i8, ptr %t973, i32 %t1392
  store i32 2, ptr %t1393
  %t1394 = mul i32 210, 4
  %t1395 = getelementptr i8, ptr %t973, i32 %t1394
  store i32 3, ptr %t1395
  %t1396 = mul i32 211, 4
  %t1397 = getelementptr i8, ptr %t973, i32 %t1396
  store i32 0, ptr %t1397
  %t1398 = mul i32 212, 4
  %t1399 = getelementptr i8, ptr %t973, i32 %t1398
  store i32 0, ptr %t1399
  %t1400 = mul i32 213, 4
  %t1401 = getelementptr i8, ptr %t973, i32 %t1400
  store i32 4, ptr %t1401
  %t1402 = mul i32 214, 4
  %t1403 = getelementptr i8, ptr %t973, i32 %t1402
  store i32 2, ptr %t1403
  %t1404 = mul i32 215, 4
  %t1405 = getelementptr i8, ptr %t973, i32 %t1404
  store i32 4, ptr %t1405
  %t1406 = mul i32 216, 4
  %t1407 = getelementptr i8, ptr %t973, i32 %t1406
  store i32 3, ptr %t1407
  %t1408 = mul i32 217, 4
  %t1409 = getelementptr i8, ptr %t973, i32 %t1408
  store i32 2, ptr %t1409
  %t1410 = mul i32 218, 4
  %t1411 = getelementptr i8, ptr %t973, i32 %t1410
  store i32 0, ptr %t1411
  %t1412 = mul i32 219, 4
  %t1413 = getelementptr i8, ptr %t973, i32 %t1412
  store i32 0, ptr %t1413
  %t1414 = mul i32 220, 4
  %t1415 = getelementptr i8, ptr %t973, i32 %t1414
  store i32 4, ptr %t1415
  %t1416 = mul i32 221, 4
  %t1417 = getelementptr i8, ptr %t973, i32 %t1416
  store i32 3, ptr %t1417
  %t1418 = mul i32 222, 4
  %t1419 = getelementptr i8, ptr %t973, i32 %t1418
  store i32 3, ptr %t1419
  %t1420 = mul i32 223, 4
  %t1421 = getelementptr i8, ptr %t973, i32 %t1420
  store i32 0, ptr %t1421
  %t1422 = mul i32 224, 4
  %t1423 = getelementptr i8, ptr %t973, i32 %t1422
  store i32 2, ptr %t1423
  %t1424 = mul i32 225, 4
  %t1425 = getelementptr i8, ptr %t973, i32 %t1424
  store i32 0, ptr %t1425
  %t1426 = mul i32 226, 4
  %t1427 = getelementptr i8, ptr %t973, i32 %t1426
  store i32 2, ptr %t1427
  %t1428 = mul i32 227, 4
  %t1429 = getelementptr i8, ptr %t973, i32 %t1428
  store i32 1, ptr %t1429
  %t1430 = mul i32 228, 4
  %t1431 = getelementptr i8, ptr %t973, i32 %t1430
  store i32 0, ptr %t1431
  %t1432 = mul i32 229, 4
  %t1433 = getelementptr i8, ptr %t973, i32 %t1432
  store i32 2, ptr %t1433
  %t1434 = mul i32 230, 4
  %t1435 = getelementptr i8, ptr %t973, i32 %t1434
  store i32 0, ptr %t1435
  %t1436 = mul i32 231, 4
  %t1437 = getelementptr i8, ptr %t973, i32 %t1436
  store i32 4, ptr %t1437
  %t1438 = mul i32 232, 4
  %t1439 = getelementptr i8, ptr %t973, i32 %t1438
  store i32 2, ptr %t1439
  %t1440 = mul i32 233, 4
  %t1441 = getelementptr i8, ptr %t973, i32 %t1440
  store i32 2, ptr %t1441
  %t1442 = mul i32 234, 4
  %t1443 = getelementptr i8, ptr %t973, i32 %t1442
  store i32 2, ptr %t1443
  %t1444 = mul i32 235, 4
  %t1445 = getelementptr i8, ptr %t973, i32 %t1444
  store i32 1, ptr %t1445
  %t1446 = mul i32 236, 4
  %t1447 = getelementptr i8, ptr %t973, i32 %t1446
  store i32 1, ptr %t1447
  %t1448 = mul i32 237, 4
  %t1449 = getelementptr i8, ptr %t973, i32 %t1448
  store i32 2, ptr %t1449
  %t1450 = mul i32 238, 4
  %t1451 = getelementptr i8, ptr %t973, i32 %t1450
  store i32 1, ptr %t1451
  %t1452 = mul i32 239, 4
  %t1453 = getelementptr i8, ptr %t973, i32 %t1452
  store i32 2, ptr %t1453
  %t1454 = mul i32 240, 4
  %t1455 = getelementptr i8, ptr %t973, i32 %t1454
  store i32 2, ptr %t1455
  %t1456 = mul i32 241, 4
  %t1457 = getelementptr i8, ptr %t973, i32 %t1456
  store i32 0, ptr %t1457
  %t1458 = mul i32 242, 4
  %t1459 = getelementptr i8, ptr %t973, i32 %t1458
  store i32 3, ptr %t1459
  %t1460 = mul i32 243, 4
  %t1461 = getelementptr i8, ptr %t973, i32 %t1460
  store i32 3, ptr %t1461
  %t1462 = mul i32 244, 4
  %t1463 = getelementptr i8, ptr %t973, i32 %t1462
  store i32 1, ptr %t1463
  %t1464 = mul i32 245, 4
  %t1465 = getelementptr i8, ptr %t973, i32 %t1464
  store i32 3, ptr %t1465
  %t1466 = mul i32 246, 4
  %t1467 = getelementptr i8, ptr %t973, i32 %t1466
  store i32 2, ptr %t1467
  %t1468 = mul i32 247, 4
  %t1469 = getelementptr i8, ptr %t973, i32 %t1468
  store i32 2, ptr %t1469
  %t1470 = mul i32 248, 4
  %t1471 = getelementptr i8, ptr %t973, i32 %t1470
  store i32 3, ptr %t1471
  %t1472 = mul i32 249, 4
  %t1473 = getelementptr i8, ptr %t973, i32 %t1472
  store i32 2, ptr %t1473
  %t1474 = mul i32 250, 4
  %t1475 = getelementptr i8, ptr %t973, i32 %t1474
  store i32 4, ptr %t1475
  %t1476 = mul i32 251, 4
  %t1477 = getelementptr i8, ptr %t973, i32 %t1476
  store i32 1, ptr %t1477
  %t1478 = mul i32 252, 4
  %t1479 = getelementptr i8, ptr %t973, i32 %t1478
  store i32 2, ptr %t1479
  %t1480 = mul i32 253, 4
  %t1481 = getelementptr i8, ptr %t973, i32 %t1480
  store i32 0, ptr %t1481
  %t1482 = mul i32 254, 4
  %t1483 = getelementptr i8, ptr %t973, i32 %t1482
  store i32 2, ptr %t1483
  %t1484 = mul i32 255, 4
  %t1485 = getelementptr i8, ptr %t973, i32 %t1484
  store i32 2, ptr %t1485
  %t1486 = mul i32 256, 4
  %t1487 = getelementptr i8, ptr %t973, i32 %t1486
  store i32 4, ptr %t1487
  %t1488 = mul i32 257, 4
  %t1489 = getelementptr i8, ptr %t973, i32 %t1488
  store i32 1, ptr %t1489
  %t1490 = mul i32 258, 4
  %t1491 = getelementptr i8, ptr %t973, i32 %t1490
  store i32 3, ptr %t1491
  %t1492 = mul i32 259, 4
  %t1493 = getelementptr i8, ptr %t973, i32 %t1492
  store i32 3, ptr %t1493
  %t1494 = mul i32 260, 4
  %t1495 = getelementptr i8, ptr %t973, i32 %t1494
  store i32 4, ptr %t1495
  %t1496 = mul i32 261, 4
  %t1497 = getelementptr i8, ptr %t973, i32 %t1496
  store i32 2, ptr %t1497
  %t1498 = mul i32 262, 4
  %t1499 = getelementptr i8, ptr %t973, i32 %t1498
  store i32 1, ptr %t1499
  %t1500 = mul i32 263, 4
  %t1501 = getelementptr i8, ptr %t973, i32 %t1500
  store i32 4, ptr %t1501
  %t1502 = mul i32 264, 4
  %t1503 = getelementptr i8, ptr %t973, i32 %t1502
  store i32 2, ptr %t1503
  %t1504 = mul i32 265, 4
  %t1505 = getelementptr i8, ptr %t973, i32 %t1504
  store i32 2, ptr %t1505
  %t1506 = mul i32 266, 4
  %t1507 = getelementptr i8, ptr %t973, i32 %t1506
  store i32 3, ptr %t1507
  %t1508 = mul i32 267, 4
  %t1509 = getelementptr i8, ptr %t973, i32 %t1508
  store i32 1, ptr %t1509
  %t1510 = mul i32 268, 4
  %t1511 = getelementptr i8, ptr %t973, i32 %t1510
  store i32 0, ptr %t1511
  %t1512 = mul i32 269, 4
  %t1513 = getelementptr i8, ptr %t973, i32 %t1512
  store i32 4, ptr %t1513
  %t1514 = mul i32 270, 4
  %t1515 = getelementptr i8, ptr %t973, i32 %t1514
  store i32 0, ptr %t1515
  %t1516 = mul i32 271, 4
  %t1517 = getelementptr i8, ptr %t973, i32 %t1516
  store i32 3, ptr %t1517
  %t1518 = mul i32 272, 4
  %t1519 = getelementptr i8, ptr %t973, i32 %t1518
  store i32 3, ptr %t1519
  %t1520 = mul i32 273, 4
  %t1521 = getelementptr i8, ptr %t973, i32 %t1520
  store i32 0, ptr %t1521
  %t1522 = mul i32 274, 4
  %t1523 = getelementptr i8, ptr %t973, i32 %t1522
  store i32 4, ptr %t1523
  %t1524 = mul i32 275, 4
  %t1525 = getelementptr i8, ptr %t973, i32 %t1524
  store i32 0, ptr %t1525
  %t1526 = mul i32 276, 4
  %t1527 = getelementptr i8, ptr %t973, i32 %t1526
  store i32 2, ptr %t1527
  %t1528 = mul i32 277, 4
  %t1529 = getelementptr i8, ptr %t973, i32 %t1528
  store i32 3, ptr %t1529
  %t1530 = mul i32 278, 4
  %t1531 = getelementptr i8, ptr %t973, i32 %t1530
  store i32 2, ptr %t1531
  %t1532 = mul i32 279, 4
  %t1533 = getelementptr i8, ptr %t973, i32 %t1532
  store i32 2, ptr %t1533
  %t1534 = mul i32 280, 4
  %t1535 = getelementptr i8, ptr %t973, i32 %t1534
  store i32 1, ptr %t1535
  %t1536 = mul i32 281, 4
  %t1537 = getelementptr i8, ptr %t973, i32 %t1536
  store i32 2, ptr %t1537
  %t1538 = mul i32 282, 4
  %t1539 = getelementptr i8, ptr %t973, i32 %t1538
  store i32 2, ptr %t1539
  %t1540 = mul i32 283, 4
  %t1541 = getelementptr i8, ptr %t973, i32 %t1540
  store i32 2, ptr %t1541
  %t1542 = mul i32 284, 4
  %t1543 = getelementptr i8, ptr %t973, i32 %t1542
  store i32 3, ptr %t1543
  %t1544 = mul i32 285, 4
  %t1545 = getelementptr i8, ptr %t973, i32 %t1544
  store i32 2, ptr %t1545
  %t1546 = mul i32 286, 4
  %t1547 = getelementptr i8, ptr %t973, i32 %t1546
  store i32 0, ptr %t1547
  %t1548 = mul i32 287, 4
  %t1549 = getelementptr i8, ptr %t973, i32 %t1548
  store i32 3, ptr %t1549
  %t1550 = mul i32 288, 4
  %t1551 = getelementptr i8, ptr %t973, i32 %t1550
  store i32 2, ptr %t1551
  %t1552 = mul i32 289, 4
  %t1553 = getelementptr i8, ptr %t973, i32 %t1552
  store i32 3, ptr %t1553
  %t1554 = mul i32 290, 4
  %t1555 = getelementptr i8, ptr %t973, i32 %t1554
  store i32 4, ptr %t1555
  %t1556 = mul i32 291, 4
  %t1557 = getelementptr i8, ptr %t973, i32 %t1556
  store i32 0, ptr %t1557
  %t1558 = mul i32 292, 4
  %t1559 = getelementptr i8, ptr %t973, i32 %t1558
  store i32 1, ptr %t1559
  %t1560 = mul i32 293, 4
  %t1561 = getelementptr i8, ptr %t973, i32 %t1560
  store i32 3, ptr %t1561
  %t1562 = mul i32 294, 4
  %t1563 = getelementptr i8, ptr %t973, i32 %t1562
  store i32 4, ptr %t1563
  %t1564 = mul i32 295, 4
  %t1565 = getelementptr i8, ptr %t973, i32 %t1564
  store i32 4, ptr %t1565
  %t1566 = mul i32 296, 4
  %t1567 = getelementptr i8, ptr %t973, i32 %t1566
  store i32 4, ptr %t1567
  %t1568 = mul i32 297, 4
  %t1569 = getelementptr i8, ptr %t973, i32 %t1568
  store i32 3, ptr %t1569
  %t1570 = mul i32 298, 4
  %t1571 = getelementptr i8, ptr %t973, i32 %t1570
  store i32 3, ptr %t1571
  %t1572 = mul i32 299, 4
  %t1573 = getelementptr i8, ptr %t973, i32 %t1572
  store i32 3, ptr %t1573
  %ops.slot1574 = alloca ptr
  %ops.owned1574 = alloca i1
  store ptr %t970, ptr %ops.slot1574
  store i1 true, ptr %ops.owned1574
  %t1575 = call ptr @malloc(i64 1208)
  %t1576 = icmp ne ptr %t1575, null
  br i1 %t1576, label %alloc.ok13, label %alloc.fail13
alloc.fail13:
  %t1577 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1577)
  unreachable
alloc.ok13:
  store i64 300, ptr %t1575
  %t1578 = getelementptr inbounds i8, ptr %t1575, i64 8
  %t1579 = mul i32 0, 4
  %t1580 = getelementptr i8, ptr %t1578, i32 %t1579
  store i32 1578, ptr %t1580
  %t1581 = mul i32 1, 4
  %t1582 = getelementptr i8, ptr %t1578, i32 %t1581
  store i32 37, ptr %t1582
  %t1583 = mul i32 2, 4
  %t1584 = getelementptr i8, ptr %t1578, i32 %t1583
  store i32 195, ptr %t1584
  %t1585 = mul i32 3, 4
  %t1586 = getelementptr i8, ptr %t1578, i32 %t1585
  store i32 37, ptr %t1586
  %t1587 = mul i32 4, 4
  %t1588 = getelementptr i8, ptr %t1578, i32 %t1587
  store i32 200, ptr %t1588
  %t1589 = mul i32 5, 4
  %t1590 = getelementptr i8, ptr %t1578, i32 %t1589
  store i32 157, ptr %t1590
  %t1591 = mul i32 6, 4
  %t1592 = getelementptr i8, ptr %t1578, i32 %t1591
  store i32 243, ptr %t1592
  %t1593 = mul i32 7, 4
  %t1594 = getelementptr i8, ptr %t1578, i32 %t1593
  store i32 244, ptr %t1594
  %t1595 = mul i32 8, 4
  %t1596 = getelementptr i8, ptr %t1578, i32 %t1595
  store i32 1802, ptr %t1596
  %t1597 = mul i32 9, 4
  %t1598 = getelementptr i8, ptr %t1578, i32 %t1597
  store i32 163, ptr %t1598
  %t1599 = mul i32 10, 4
  %t1600 = getelementptr i8, ptr %t1578, i32 %t1599
  store i32 104, ptr %t1600
  %t1601 = mul i32 11, 4
  %t1602 = getelementptr i8, ptr %t1578, i32 %t1601
  store i32 174, ptr %t1602
  %t1603 = mul i32 12, 4
  %t1604 = getelementptr i8, ptr %t1578, i32 %t1603
  store i32 232, ptr %t1604
  %t1605 = mul i32 13, 4
  %t1606 = getelementptr i8, ptr %t1578, i32 %t1605
  store i32 1885, ptr %t1606
  %t1607 = mul i32 14, 4
  %t1608 = getelementptr i8, ptr %t1578, i32 %t1607
  store i32 12, ptr %t1608
  %t1609 = mul i32 15, 4
  %t1610 = getelementptr i8, ptr %t1578, i32 %t1609
  store i32 220, ptr %t1610
  %t1611 = mul i32 16, 4
  %t1612 = getelementptr i8, ptr %t1578, i32 %t1611
  store i32 123, ptr %t1612
  %t1613 = mul i32 17, 4
  %t1614 = getelementptr i8, ptr %t1578, i32 %t1613
  store i32 279, ptr %t1614
  %t1615 = mul i32 18, 4
  %t1616 = getelementptr i8, ptr %t1578, i32 %t1615
  store i32 105, ptr %t1616
  %t1617 = mul i32 19, 4
  %t1618 = getelementptr i8, ptr %t1578, i32 %t1617
  store i32 220, ptr %t1618
  %t1619 = mul i32 20, 4
  %t1620 = getelementptr i8, ptr %t1578, i32 %t1619
  store i32 215, ptr %t1620
  %t1621 = mul i32 21, 4
  %t1622 = getelementptr i8, ptr %t1578, i32 %t1621
  store i32 264, ptr %t1622
  %t1623 = mul i32 22, 4
  %t1624 = getelementptr i8, ptr %t1578, i32 %t1623
  store i32 91, ptr %t1624
  %t1625 = mul i32 23, 4
  %t1626 = getelementptr i8, ptr %t1578, i32 %t1625
  store i32 104, ptr %t1626
  %t1627 = mul i32 24, 4
  %t1628 = getelementptr i8, ptr %t1578, i32 %t1627
  store i32 104, ptr %t1628
  %t1629 = mul i32 25, 4
  %t1630 = getelementptr i8, ptr %t1578, i32 %t1629
  store i32 312, ptr %t1630
  %t1631 = mul i32 26, 4
  %t1632 = getelementptr i8, ptr %t1578, i32 %t1631
  store i32 147, ptr %t1632
  %t1633 = mul i32 27, 4
  %t1634 = getelementptr i8, ptr %t1578, i32 %t1633
  store i32 394, ptr %t1634
  %t1635 = mul i32 28, 4
  %t1636 = getelementptr i8, ptr %t1578, i32 %t1635
  store i32 379, ptr %t1636
  %t1637 = mul i32 29, 4
  %t1638 = getelementptr i8, ptr %t1578, i32 %t1637
  store i32 387, ptr %t1638
  %t1639 = mul i32 30, 4
  %t1640 = getelementptr i8, ptr %t1578, i32 %t1639
  store i32 146, ptr %t1640
  %t1641 = mul i32 31, 4
  %t1642 = getelementptr i8, ptr %t1578, i32 %t1641
  store i32 73, ptr %t1642
  %t1643 = mul i32 32, 4
  %t1644 = getelementptr i8, ptr %t1578, i32 %t1643
  store i32 171, ptr %t1644
  %t1645 = mul i32 33, 4
  %t1646 = getelementptr i8, ptr %t1578, i32 %t1645
  store i32 332, ptr %t1646
  %t1647 = mul i32 34, 4
  %t1648 = getelementptr i8, ptr %t1578, i32 %t1647
  store i32 124, ptr %t1648
  %t1649 = mul i32 35, 4
  %t1650 = getelementptr i8, ptr %t1578, i32 %t1649
  store i32 303, ptr %t1650
  %t1651 = mul i32 36, 4
  %t1652 = getelementptr i8, ptr %t1578, i32 %t1651
  store i32 1541, ptr %t1652
  %t1653 = mul i32 37, 4
  %t1654 = getelementptr i8, ptr %t1578, i32 %t1653
  store i32 1151, ptr %t1654
  %t1655 = mul i32 38, 4
  %t1656 = getelementptr i8, ptr %t1578, i32 %t1655
  store i32 1040, ptr %t1656
  %t1657 = mul i32 39, 4
  %t1658 = getelementptr i8, ptr %t1578, i32 %t1657
  store i32 129, ptr %t1658
  %t1659 = mul i32 40, 4
  %t1660 = getelementptr i8, ptr %t1578, i32 %t1659
  store i32 217, ptr %t1660
  %t1661 = mul i32 41, 4
  %t1662 = getelementptr i8, ptr %t1578, i32 %t1661
  store i32 375, ptr %t1662
  %t1663 = mul i32 42, 4
  %t1664 = getelementptr i8, ptr %t1578, i32 %t1663
  store i32 343, ptr %t1664
  %t1665 = mul i32 43, 4
  %t1666 = getelementptr i8, ptr %t1578, i32 %t1665
  store i32 137, ptr %t1666
  %t1667 = mul i32 44, 4
  %t1668 = getelementptr i8, ptr %t1578, i32 %t1667
  store i32 365, ptr %t1668
  %t1669 = mul i32 45, 4
  %t1670 = getelementptr i8, ptr %t1578, i32 %t1669
  store i32 168, ptr %t1670
  %t1671 = mul i32 46, 4
  %t1672 = getelementptr i8, ptr %t1578, i32 %t1671
  store i32 107, ptr %t1672
  %t1673 = mul i32 47, 4
  %t1674 = getelementptr i8, ptr %t1578, i32 %t1673
  store i32 303, ptr %t1674
  %t1675 = mul i32 48, 4
  %t1676 = getelementptr i8, ptr %t1578, i32 %t1675
  store i32 105, ptr %t1676
  %t1677 = mul i32 49, 4
  %t1678 = getelementptr i8, ptr %t1578, i32 %t1677
  store i32 36, ptr %t1678
  %t1679 = mul i32 50, 4
  %t1680 = getelementptr i8, ptr %t1578, i32 %t1679
  store i32 161, ptr %t1680
  %t1681 = mul i32 51, 4
  %t1682 = getelementptr i8, ptr %t1578, i32 %t1681
  store i32 101, ptr %t1682
  %t1683 = mul i32 52, 4
  %t1684 = getelementptr i8, ptr %t1578, i32 %t1683
  store i32 352, ptr %t1684
  %t1685 = mul i32 53, 4
  %t1686 = getelementptr i8, ptr %t1578, i32 %t1685
  store i32 328, ptr %t1686
  %t1687 = mul i32 54, 4
  %t1688 = getelementptr i8, ptr %t1578, i32 %t1687
  store i32 124, ptr %t1688
  %t1689 = mul i32 55, 4
  %t1690 = getelementptr i8, ptr %t1578, i32 %t1689
  store i32 85, ptr %t1690
  %t1691 = mul i32 56, 4
  %t1692 = getelementptr i8, ptr %t1578, i32 %t1691
  store i32 163, ptr %t1692
  %t1693 = mul i32 57, 4
  %t1694 = getelementptr i8, ptr %t1578, i32 %t1693
  store i32 121, ptr %t1694
  %t1695 = mul i32 58, 4
  %t1696 = getelementptr i8, ptr %t1578, i32 %t1695
  store i32 161, ptr %t1696
  %t1697 = mul i32 59, 4
  %t1698 = getelementptr i8, ptr %t1578, i32 %t1697
  store i32 161, ptr %t1698
  %t1699 = mul i32 60, 4
  %t1700 = getelementptr i8, ptr %t1578, i32 %t1699
  store i32 332, ptr %t1700
  %t1701 = mul i32 61, 4
  %t1702 = getelementptr i8, ptr %t1578, i32 %t1701
  store i32 379, ptr %t1702
  %t1703 = mul i32 62, 4
  %t1704 = getelementptr i8, ptr %t1578, i32 %t1703
  store i32 137, ptr %t1704
  %t1705 = mul i32 63, 4
  %t1706 = getelementptr i8, ptr %t1578, i32 %t1705
  store i32 327, ptr %t1706
  %t1707 = mul i32 64, 4
  %t1708 = getelementptr i8, ptr %t1578, i32 %t1707
  store i32 130, ptr %t1708
  %t1709 = mul i32 65, 4
  %t1710 = getelementptr i8, ptr %t1578, i32 %t1709
  store i32 361, ptr %t1710
  %t1711 = mul i32 66, 4
  %t1712 = getelementptr i8, ptr %t1578, i32 %t1711
  store i32 107, ptr %t1712
  %t1713 = mul i32 67, 4
  %t1714 = getelementptr i8, ptr %t1578, i32 %t1713
  store i32 331, ptr %t1714
  %t1715 = mul i32 68, 4
  %t1716 = getelementptr i8, ptr %t1578, i32 %t1715
  store i32 16, ptr %t1716
  %t1717 = mul i32 69, 4
  %t1718 = getelementptr i8, ptr %t1578, i32 %t1717
  store i32 343, ptr %t1718
  %t1719 = mul i32 70, 4
  %t1720 = getelementptr i8, ptr %t1578, i32 %t1719
  store i32 331, ptr %t1720
  %t1721 = mul i32 71, 4
  %t1722 = getelementptr i8, ptr %t1578, i32 %t1721
  store i32 128, ptr %t1722
  %t1723 = mul i32 72, 4
  %t1724 = getelementptr i8, ptr %t1578, i32 %t1723
  store i32 157, ptr %t1724
  %t1725 = mul i32 73, 4
  %t1726 = getelementptr i8, ptr %t1578, i32 %t1725
  store i32 1081, ptr %t1726
  %t1727 = mul i32 74, 4
  %t1728 = getelementptr i8, ptr %t1578, i32 %t1727
  store i32 347, ptr %t1728
  %t1729 = mul i32 75, 4
  %t1730 = getelementptr i8, ptr %t1578, i32 %t1729
  store i32 104, ptr %t1730
  %t1731 = mul i32 76, 4
  %t1732 = getelementptr i8, ptr %t1578, i32 %t1731
  store i32 356, ptr %t1732
  %t1733 = mul i32 77, 4
  %t1734 = getelementptr i8, ptr %t1578, i32 %t1733
  store i32 327, ptr %t1734
  %t1735 = mul i32 78, 4
  %t1736 = getelementptr i8, ptr %t1578, i32 %t1735
  store i32 44, ptr %t1736
  %t1737 = mul i32 79, 4
  %t1738 = getelementptr i8, ptr %t1578, i32 %t1737
  store i32 121, ptr %t1738
  %t1739 = mul i32 80, 4
  %t1740 = getelementptr i8, ptr %t1578, i32 %t1739
  store i32 3, ptr %t1740
  %t1741 = mul i32 81, 4
  %t1742 = getelementptr i8, ptr %t1578, i32 %t1741
  store i32 226, ptr %t1742
  %t1743 = mul i32 82, 4
  %t1744 = getelementptr i8, ptr %t1578, i32 %t1743
  store i32 33, ptr %t1744
  %t1745 = mul i32 83, 4
  %t1746 = getelementptr i8, ptr %t1578, i32 %t1745
  store i32 343, ptr %t1746
  %t1747 = mul i32 84, 4
  %t1748 = getelementptr i8, ptr %t1578, i32 %t1747
  store i32 195, ptr %t1748
  %t1749 = mul i32 85, 4
  %t1750 = getelementptr i8, ptr %t1578, i32 %t1749
  store i32 200, ptr %t1750
  %t1751 = mul i32 86, 4
  %t1752 = getelementptr i8, ptr %t1578, i32 %t1751
  store i32 279, ptr %t1752
  %t1753 = mul i32 87, 4
  %t1754 = getelementptr i8, ptr %t1578, i32 %t1753
  store i32 91, ptr %t1754
  %t1755 = mul i32 88, 4
  %t1756 = getelementptr i8, ptr %t1578, i32 %t1755
  store i32 296, ptr %t1756
  %t1757 = mul i32 89, 4
  %t1758 = getelementptr i8, ptr %t1578, i32 %t1757
  store i32 121, ptr %t1758
  %t1759 = mul i32 90, 4
  %t1760 = getelementptr i8, ptr %t1578, i32 %t1759
  store i32 73, ptr %t1760
  %t1761 = mul i32 91, 4
  %t1762 = getelementptr i8, ptr %t1578, i32 %t1761
  store i32 121, ptr %t1762
  %t1763 = mul i32 92, 4
  %t1764 = getelementptr i8, ptr %t1578, i32 %t1763
  store i32 367, ptr %t1764
  %t1765 = mul i32 93, 4
  %t1766 = getelementptr i8, ptr %t1578, i32 %t1765
  store i32 368, ptr %t1766
  %t1767 = mul i32 94, 4
  %t1768 = getelementptr i8, ptr %t1578, i32 %t1767
  store i32 102, ptr %t1768
  %t1769 = mul i32 95, 4
  %t1770 = getelementptr i8, ptr %t1578, i32 %t1769
  store i32 1767, ptr %t1770
  %t1771 = mul i32 96, 4
  %t1772 = getelementptr i8, ptr %t1578, i32 %t1771
  store i32 200, ptr %t1772
  %t1773 = mul i32 97, 4
  %t1774 = getelementptr i8, ptr %t1578, i32 %t1773
  store i32 5, ptr %t1774
  %t1775 = mul i32 98, 4
  %t1776 = getelementptr i8, ptr %t1578, i32 %t1775
  store i32 94, ptr %t1776
  %t1777 = mul i32 99, 4
  %t1778 = getelementptr i8, ptr %t1578, i32 %t1777
  store i32 1021, ptr %t1778
  %t1779 = mul i32 100, 4
  %t1780 = getelementptr i8, ptr %t1578, i32 %t1779
  store i32 195, ptr %t1780
  %t1781 = mul i32 101, 4
  %t1782 = getelementptr i8, ptr %t1578, i32 %t1781
  store i32 166, ptr %t1782
  %t1783 = mul i32 102, 4
  %t1784 = getelementptr i8, ptr %t1578, i32 %t1783
  store i32 148, ptr %t1784
  %t1785 = mul i32 103, 4
  %t1786 = getelementptr i8, ptr %t1578, i32 %t1785
  store i32 232, ptr %t1786
  %t1787 = mul i32 104, 4
  %t1788 = getelementptr i8, ptr %t1578, i32 %t1787
  store i32 259, ptr %t1788
  %t1789 = mul i32 105, 4
  %t1790 = getelementptr i8, ptr %t1578, i32 %t1789
  store i32 211, ptr %t1790
  %t1791 = mul i32 106, 4
  %t1792 = getelementptr i8, ptr %t1578, i32 %t1791
  store i32 360, ptr %t1792
  %t1793 = mul i32 107, 4
  %t1794 = getelementptr i8, ptr %t1578, i32 %t1793
  store i32 93, ptr %t1794
  %t1795 = mul i32 108, 4
  %t1796 = getelementptr i8, ptr %t1578, i32 %t1795
  store i32 185, ptr %t1796
  %t1797 = mul i32 109, 4
  %t1798 = getelementptr i8, ptr %t1578, i32 %t1797
  store i32 172, ptr %t1798
  %t1799 = mul i32 110, 4
  %t1800 = getelementptr i8, ptr %t1578, i32 %t1799
  store i32 37, ptr %t1800
  %t1801 = mul i32 111, 4
  %t1802 = getelementptr i8, ptr %t1578, i32 %t1801
  store i32 238, ptr %t1802
  %t1803 = mul i32 112, 4
  %t1804 = getelementptr i8, ptr %t1578, i32 %t1803
  store i32 326, ptr %t1804
  %t1805 = mul i32 113, 4
  %t1806 = getelementptr i8, ptr %t1578, i32 %t1805
  store i32 148, ptr %t1806
  %t1807 = mul i32 114, 4
  %t1808 = getelementptr i8, ptr %t1578, i32 %t1807
  store i32 320, ptr %t1808
  %t1809 = mul i32 115, 4
  %t1810 = getelementptr i8, ptr %t1578, i32 %t1809
  store i32 215, ptr %t1810
  %t1811 = mul i32 116, 4
  %t1812 = getelementptr i8, ptr %t1578, i32 %t1811
  store i32 222, ptr %t1812
  %t1813 = mul i32 117, 4
  %t1814 = getelementptr i8, ptr %t1578, i32 %t1813
  store i32 193, ptr %t1814
  %t1815 = mul i32 118, 4
  %t1816 = getelementptr i8, ptr %t1578, i32 %t1815
  store i32 27, ptr %t1816
  %t1817 = mul i32 119, 4
  %t1818 = getelementptr i8, ptr %t1578, i32 %t1817
  store i32 303, ptr %t1818
  %t1819 = mul i32 120, 4
  %t1820 = getelementptr i8, ptr %t1578, i32 %t1819
  store i32 278, ptr %t1820
  %t1821 = mul i32 121, 4
  %t1822 = getelementptr i8, ptr %t1578, i32 %t1821
  store i32 93, ptr %t1822
  %t1823 = mul i32 122, 4
  %t1824 = getelementptr i8, ptr %t1578, i32 %t1823
  store i32 1708, ptr %t1824
  %t1825 = mul i32 123, 4
  %t1826 = getelementptr i8, ptr %t1578, i32 %t1825
  store i32 173, ptr %t1826
  %t1827 = mul i32 124, 4
  %t1828 = getelementptr i8, ptr %t1578, i32 %t1827
  store i32 226, ptr %t1828
  %t1829 = mul i32 125, 4
  %t1830 = getelementptr i8, ptr %t1578, i32 %t1829
  store i32 104, ptr %t1830
  %t1831 = mul i32 126, 4
  %t1832 = getelementptr i8, ptr %t1578, i32 %t1831
  store i32 211, ptr %t1832
  %t1833 = mul i32 127, 4
  %t1834 = getelementptr i8, ptr %t1578, i32 %t1833
  store i32 326, ptr %t1834
  %t1835 = mul i32 128, 4
  %t1836 = getelementptr i8, ptr %t1578, i32 %t1835
  store i32 68, ptr %t1836
  %t1837 = mul i32 129, 4
  %t1838 = getelementptr i8, ptr %t1578, i32 %t1837
  store i32 1017, ptr %t1838
  %t1839 = mul i32 130, 4
  %t1840 = getelementptr i8, ptr %t1578, i32 %t1839
  store i32 364, ptr %t1840
  %t1841 = mul i32 131, 4
  %t1842 = getelementptr i8, ptr %t1578, i32 %t1841
  store i32 34, ptr %t1842
  %t1843 = mul i32 132, 4
  %t1844 = getelementptr i8, ptr %t1578, i32 %t1843
  store i32 375, ptr %t1844
  %t1845 = mul i32 133, 4
  %t1846 = getelementptr i8, ptr %t1578, i32 %t1845
  store i32 147, ptr %t1846
  %t1847 = mul i32 134, 4
  %t1848 = getelementptr i8, ptr %t1578, i32 %t1847
  store i32 204, ptr %t1848
  %t1849 = mul i32 135, 4
  %t1850 = getelementptr i8, ptr %t1578, i32 %t1849
  store i32 1257, ptr %t1850
  %t1851 = mul i32 136, 4
  %t1852 = getelementptr i8, ptr %t1578, i32 %t1851
  store i32 133, ptr %t1852
  %t1853 = mul i32 137, 4
  %t1854 = getelementptr i8, ptr %t1578, i32 %t1853
  store i32 107, ptr %t1854
  %t1855 = mul i32 138, 4
  %t1856 = getelementptr i8, ptr %t1578, i32 %t1855
  store i32 252, ptr %t1856
  %t1857 = mul i32 139, 4
  %t1858 = getelementptr i8, ptr %t1578, i32 %t1857
  store i32 198, ptr %t1858
  %t1859 = mul i32 140, 4
  %t1860 = getelementptr i8, ptr %t1578, i32 %t1859
  store i32 232, ptr %t1860
  %t1861 = mul i32 141, 4
  %t1862 = getelementptr i8, ptr %t1578, i32 %t1861
  store i32 102, ptr %t1862
  %t1863 = mul i32 142, 4
  %t1864 = getelementptr i8, ptr %t1578, i32 %t1863
  store i32 27, ptr %t1864
  %t1865 = mul i32 143, 4
  %t1866 = getelementptr i8, ptr %t1578, i32 %t1865
  store i32 303, ptr %t1866
  %t1867 = mul i32 144, 4
  %t1868 = getelementptr i8, ptr %t1578, i32 %t1867
  store i32 85, ptr %t1868
  %t1869 = mul i32 145, 4
  %t1870 = getelementptr i8, ptr %t1578, i32 %t1869
  store i32 1375, ptr %t1870
  %t1871 = mul i32 146, 4
  %t1872 = getelementptr i8, ptr %t1578, i32 %t1871
  store i32 1904, ptr %t1872
  %t1873 = mul i32 147, 4
  %t1874 = getelementptr i8, ptr %t1578, i32 %t1873
  store i32 1324, ptr %t1874
  %t1875 = mul i32 148, 4
  %t1876 = getelementptr i8, ptr %t1578, i32 %t1875
  store i32 288, ptr %t1876
  %t1877 = mul i32 149, 4
  %t1878 = getelementptr i8, ptr %t1578, i32 %t1877
  store i32 360, ptr %t1878
  %t1879 = mul i32 150, 4
  %t1880 = getelementptr i8, ptr %t1578, i32 %t1879
  store i32 313, ptr %t1880
  %t1881 = mul i32 151, 4
  %t1882 = getelementptr i8, ptr %t1578, i32 %t1881
  store i32 1962, ptr %t1882
  %t1883 = mul i32 152, 4
  %t1884 = getelementptr i8, ptr %t1578, i32 %t1883
  store i32 186, ptr %t1884
  %t1885 = mul i32 153, 4
  %t1886 = getelementptr i8, ptr %t1578, i32 %t1885
  store i32 44, ptr %t1886
  %t1887 = mul i32 154, 4
  %t1888 = getelementptr i8, ptr %t1578, i32 %t1887
  store i32 1764, ptr %t1888
  %t1889 = mul i32 155, 4
  %t1890 = getelementptr i8, ptr %t1578, i32 %t1889
  store i32 342, ptr %t1890
  %t1891 = mul i32 156, 4
  %t1892 = getelementptr i8, ptr %t1578, i32 %t1891
  store i32 303, ptr %t1892
  %t1893 = mul i32 157, 4
  %t1894 = getelementptr i8, ptr %t1578, i32 %t1893
  store i32 101, ptr %t1894
  %t1895 = mul i32 158, 4
  %t1896 = getelementptr i8, ptr %t1578, i32 %t1895
  store i32 342, ptr %t1896
  %t1897 = mul i32 159, 4
  %t1898 = getelementptr i8, ptr %t1578, i32 %t1897
  store i32 98, ptr %t1898
  %t1899 = mul i32 160, 4
  %t1900 = getelementptr i8, ptr %t1578, i32 %t1899
  store i32 17, ptr %t1900
  %t1901 = mul i32 161, 4
  %t1902 = getelementptr i8, ptr %t1578, i32 %t1901
  store i32 13, ptr %t1902
  %t1903 = mul i32 162, 4
  %t1904 = getelementptr i8, ptr %t1578, i32 %t1903
  store i32 94, ptr %t1904
  %t1905 = mul i32 163, 4
  %t1906 = getelementptr i8, ptr %t1578, i32 %t1905
  store i32 360, ptr %t1906
  %t1907 = mul i32 164, 4
  %t1908 = getelementptr i8, ptr %t1578, i32 %t1907
  store i32 44, ptr %t1908
  %t1909 = mul i32 165, 4
  %t1910 = getelementptr i8, ptr %t1578, i32 %t1909
  store i32 50, ptr %t1910
  %t1911 = mul i32 166, 4
  %t1912 = getelementptr i8, ptr %t1578, i32 %t1911
  store i32 98, ptr %t1912
  %t1913 = mul i32 167, 4
  %t1914 = getelementptr i8, ptr %t1578, i32 %t1913
  store i32 238, ptr %t1914
  %t1915 = mul i32 168, 4
  %t1916 = getelementptr i8, ptr %t1578, i32 %t1915
  store i32 368, ptr %t1916
  %t1917 = mul i32 169, 4
  %t1918 = getelementptr i8, ptr %t1578, i32 %t1917
  store i32 356, ptr %t1918
  %t1919 = mul i32 170, 4
  %t1920 = getelementptr i8, ptr %t1578, i32 %t1919
  store i32 164, ptr %t1920
  %t1921 = mul i32 171, 4
  %t1922 = getelementptr i8, ptr %t1578, i32 %t1921
  store i32 215, ptr %t1922
  %t1923 = mul i32 172, 4
  %t1924 = getelementptr i8, ptr %t1578, i32 %t1923
  store i32 122, ptr %t1924
  %t1925 = mul i32 173, 4
  %t1926 = getelementptr i8, ptr %t1578, i32 %t1925
  store i32 288, ptr %t1926
  %t1927 = mul i32 174, 4
  %t1928 = getelementptr i8, ptr %t1578, i32 %t1927
  store i32 50, ptr %t1928
  %t1929 = mul i32 175, 4
  %t1930 = getelementptr i8, ptr %t1578, i32 %t1929
  store i32 123, ptr %t1930
  %t1931 = mul i32 176, 4
  %t1932 = getelementptr i8, ptr %t1578, i32 %t1931
  store i32 172, ptr %t1932
  %t1933 = mul i32 177, 4
  %t1934 = getelementptr i8, ptr %t1578, i32 %t1933
  store i32 128, ptr %t1934
  %t1935 = mul i32 178, 4
  %t1936 = getelementptr i8, ptr %t1578, i32 %t1935
  store i32 393, ptr %t1936
  %t1937 = mul i32 179, 4
  %t1938 = getelementptr i8, ptr %t1578, i32 %t1937
  store i32 264, ptr %t1938
  %t1939 = mul i32 180, 4
  %t1940 = getelementptr i8, ptr %t1578, i32 %t1939
  store i32 384, ptr %t1940
  %t1941 = mul i32 181, 4
  %t1942 = getelementptr i8, ptr %t1578, i32 %t1941
  store i32 172, ptr %t1942
  %t1943 = mul i32 182, 4
  %t1944 = getelementptr i8, ptr %t1578, i32 %t1943
  store i32 16, ptr %t1944
  %t1945 = mul i32 183, 4
  %t1946 = getelementptr i8, ptr %t1578, i32 %t1945
  store i32 93, ptr %t1946
  %t1947 = mul i32 184, 4
  %t1948 = getelementptr i8, ptr %t1578, i32 %t1947
  store i32 324, ptr %t1948
  %t1949 = mul i32 185, 4
  %t1950 = getelementptr i8, ptr %t1578, i32 %t1949
  store i32 54, ptr %t1950
  %t1951 = mul i32 186, 4
  %t1952 = getelementptr i8, ptr %t1578, i32 %t1951
  store i32 107, ptr %t1952
  %t1953 = mul i32 187, 4
  %t1954 = getelementptr i8, ptr %t1578, i32 %t1953
  store i32 288, ptr %t1954
  %t1955 = mul i32 188, 4
  %t1956 = getelementptr i8, ptr %t1578, i32 %t1955
  store i32 232, ptr %t1956
  %t1957 = mul i32 189, 4
  %t1958 = getelementptr i8, ptr %t1578, i32 %t1957
  store i32 1862, ptr %t1958
  %t1959 = mul i32 190, 4
  %t1960 = getelementptr i8, ptr %t1578, i32 %t1959
  store i32 223, ptr %t1960
  %t1961 = mul i32 191, 4
  %t1962 = getelementptr i8, ptr %t1578, i32 %t1961
  store i32 147, ptr %t1962
  %t1963 = mul i32 192, 4
  %t1964 = getelementptr i8, ptr %t1578, i32 %t1963
  store i32 264, ptr %t1964
  %t1965 = mul i32 193, 4
  %t1966 = getelementptr i8, ptr %t1578, i32 %t1965
  store i32 147, ptr %t1966
  %t1967 = mul i32 194, 4
  %t1968 = getelementptr i8, ptr %t1578, i32 %t1967
  store i32 198, ptr %t1968
  %t1969 = mul i32 195, 4
  %t1970 = getelementptr i8, ptr %t1578, i32 %t1969
  store i32 91, ptr %t1970
  %t1971 = mul i32 196, 4
  %t1972 = getelementptr i8, ptr %t1578, i32 %t1971
  store i32 206, ptr %t1972
  %t1973 = mul i32 197, 4
  %t1974 = getelementptr i8, ptr %t1578, i32 %t1973
  store i32 288, ptr %t1974
  %t1975 = mul i32 198, 4
  %t1976 = getelementptr i8, ptr %t1578, i32 %t1975
  store i32 1325, ptr %t1976
  %t1977 = mul i32 199, 4
  %t1978 = getelementptr i8, ptr %t1578, i32 %t1977
  store i32 1448, ptr %t1978
  %t1979 = mul i32 200, 4
  %t1980 = getelementptr i8, ptr %t1578, i32 %t1979
  store i32 198, ptr %t1980
  %t1981 = mul i32 201, 4
  %t1982 = getelementptr i8, ptr %t1578, i32 %t1981
  store i32 1729, ptr %t1982
  %t1983 = mul i32 202, 4
  %t1984 = getelementptr i8, ptr %t1578, i32 %t1983
  store i32 105, ptr %t1984
  %t1985 = mul i32 203, 4
  %t1986 = getelementptr i8, ptr %t1578, i32 %t1985
  store i32 128, ptr %t1986
  %t1987 = mul i32 204, 4
  %t1988 = getelementptr i8, ptr %t1578, i32 %t1987
  store i32 244, ptr %t1988
  %t1989 = mul i32 205, 4
  %t1990 = getelementptr i8, ptr %t1578, i32 %t1989
  store i32 147, ptr %t1990
  %t1991 = mul i32 206, 4
  %t1992 = getelementptr i8, ptr %t1578, i32 %t1991
  store i32 172, ptr %t1992
  %t1993 = mul i32 207, 4
  %t1994 = getelementptr i8, ptr %t1578, i32 %t1993
  store i32 331, ptr %t1994
  %t1995 = mul i32 208, 4
  %t1996 = getelementptr i8, ptr %t1578, i32 %t1995
  store i32 384, ptr %t1996
  %t1997 = mul i32 209, 4
  %t1998 = getelementptr i8, ptr %t1578, i32 %t1997
  store i32 384, ptr %t1998
  %t1999 = mul i32 210, 4
  %t2000 = getelementptr i8, ptr %t1578, i32 %t1999
  store i32 104, ptr %t2000
  %t2001 = mul i32 211, 4
  %t2002 = getelementptr i8, ptr %t1578, i32 %t2001
  store i32 129, ptr %t2002
  %t2003 = mul i32 212, 4
  %t2004 = getelementptr i8, ptr %t1578, i32 %t2003
  store i32 130, ptr %t2004
  %t2005 = mul i32 213, 4
  %t2006 = getelementptr i8, ptr %t1578, i32 %t2005
  store i32 243, ptr %t2006
  %t2007 = mul i32 214, 4
  %t2008 = getelementptr i8, ptr %t1578, i32 %t2007
  store i32 143, ptr %t2008
  %t2009 = mul i32 215, 4
  %t2010 = getelementptr i8, ptr %t1578, i32 %t2009
  store i32 384, ptr %t2010
  %t2011 = mul i32 216, 4
  %t2012 = getelementptr i8, ptr %t1578, i32 %t2011
  store i32 107, ptr %t2012
  %t2013 = mul i32 217, 4
  %t2014 = getelementptr i8, ptr %t1578, i32 %t2013
  store i32 18, ptr %t2014
  %t2015 = mul i32 218, 4
  %t2016 = getelementptr i8, ptr %t1578, i32 %t2015
  store i32 50, ptr %t2016
  %t2017 = mul i32 219, 4
  %t2018 = getelementptr i8, ptr %t1578, i32 %t2017
  store i32 198, ptr %t2018
  %t2019 = mul i32 220, 4
  %t2020 = getelementptr i8, ptr %t1578, i32 %t2019
  store i32 200, ptr %t2020
  %t2021 = mul i32 221, 4
  %t2022 = getelementptr i8, ptr %t1578, i32 %t2021
  store i32 264, ptr %t2022
  %t2023 = mul i32 222, 4
  %t2024 = getelementptr i8, ptr %t1578, i32 %t2023
  store i32 133, ptr %t2024
  %t2025 = mul i32 223, 4
  %t2026 = getelementptr i8, ptr %t1578, i32 %t2025
  store i32 50, ptr %t2026
  %t2027 = mul i32 224, 4
  %t2028 = getelementptr i8, ptr %t1578, i32 %t2027
  store i32 296, ptr %t2028
  %t2029 = mul i32 225, 4
  %t2030 = getelementptr i8, ptr %t1578, i32 %t2029
  store i32 154, ptr %t2030
  %t2031 = mul i32 226, 4
  %t2032 = getelementptr i8, ptr %t1578, i32 %t2031
  store i32 164, ptr %t2032
  %t2033 = mul i32 227, 4
  %t2034 = getelementptr i8, ptr %t1578, i32 %t2033
  store i32 189, ptr %t2034
  %t2035 = mul i32 228, 4
  %t2036 = getelementptr i8, ptr %t1578, i32 %t2035
  store i32 203, ptr %t2036
  %t2037 = mul i32 229, 4
  %t2038 = getelementptr i8, ptr %t1578, i32 %t2037
  store i32 387, ptr %t2038
  %t2039 = mul i32 230, 4
  %t2040 = getelementptr i8, ptr %t1578, i32 %t2039
  store i32 164, ptr %t2040
  %t2041 = mul i32 231, 4
  %t2042 = getelementptr i8, ptr %t1578, i32 %t2041
  store i32 85, ptr %t2042
  %t2043 = mul i32 232, 4
  %t2044 = getelementptr i8, ptr %t1578, i32 %t2043
  store i32 332, ptr %t2044
  %t2045 = mul i32 233, 4
  %t2046 = getelementptr i8, ptr %t1578, i32 %t2045
  store i32 367, ptr %t2046
  %t2047 = mul i32 234, 4
  %t2048 = getelementptr i8, ptr %t1578, i32 %t2047
  store i32 143, ptr %t2048
  %t2049 = mul i32 235, 4
  %t2050 = getelementptr i8, ptr %t1578, i32 %t2049
  store i32 130, ptr %t2050
  %t2051 = mul i32 236, 4
  %t2052 = getelementptr i8, ptr %t1578, i32 %t2051
  store i32 394, ptr %t2052
  %t2053 = mul i32 237, 4
  %t2054 = getelementptr i8, ptr %t1578, i32 %t2053
  store i32 166, ptr %t2054
  %t2055 = mul i32 238, 4
  %t2056 = getelementptr i8, ptr %t1578, i32 %t2055
  store i32 211, ptr %t2056
  %t2057 = mul i32 239, 4
  %t2058 = getelementptr i8, ptr %t1578, i32 %t2057
  store i32 54, ptr %t2058
  %t2059 = mul i32 240, 4
  %t2060 = getelementptr i8, ptr %t1578, i32 %t2059
  store i32 21, ptr %t2060
  %t2061 = mul i32 241, 4
  %t2062 = getelementptr i8, ptr %t1578, i32 %t2061
  store i32 255, ptr %t2062
  %t2063 = mul i32 242, 4
  %t2064 = getelementptr i8, ptr %t1578, i32 %t2063
  store i32 1253, ptr %t2064
  %t2065 = mul i32 243, 4
  %t2066 = getelementptr i8, ptr %t1578, i32 %t2065
  store i32 1616, ptr %t2066
  %t2067 = mul i32 244, 4
  %t2068 = getelementptr i8, ptr %t1578, i32 %t2067
  store i32 128, ptr %t2068
  %t2069 = mul i32 245, 4
  %t2070 = getelementptr i8, ptr %t1578, i32 %t2069
  store i32 1259, ptr %t2070
  %t2071 = mul i32 246, 4
  %t2072 = getelementptr i8, ptr %t1578, i32 %t2071
  store i32 18, ptr %t2072
  %t2073 = mul i32 247, 4
  %t2074 = getelementptr i8, ptr %t1578, i32 %t2073
  store i32 347, ptr %t2074
  %t2075 = mul i32 248, 4
  %t2076 = getelementptr i8, ptr %t1578, i32 %t2075
  store i32 1425, ptr %t2076
  %t2077 = mul i32 249, 4
  %t2078 = getelementptr i8, ptr %t1578, i32 %t2077
  store i32 255, ptr %t2078
  %t2079 = mul i32 250, 4
  %t2080 = getelementptr i8, ptr %t1578, i32 %t2079
  store i32 352, ptr %t2080
  %t2081 = mul i32 251, 4
  %t2082 = getelementptr i8, ptr %t1578, i32 %t2081
  store i32 137, ptr %t2082
  %t2083 = mul i32 252, 4
  %t2084 = getelementptr i8, ptr %t1578, i32 %t2083
  store i32 352, ptr %t2084
  %t2085 = mul i32 253, 4
  %t2086 = getelementptr i8, ptr %t1578, i32 %t2085
  store i32 206, ptr %t2086
  %t2087 = mul i32 254, 4
  %t2088 = getelementptr i8, ptr %t1578, i32 %t2087
  store i32 204, ptr %t2088
  %t2089 = mul i32 255, 4
  %t2090 = getelementptr i8, ptr %t1578, i32 %t2089
  store i32 166, ptr %t2090
  %t2091 = mul i32 256, 4
  %t2092 = getelementptr i8, ptr %t1578, i32 %t2091
  store i32 54, ptr %t2092
  %t2093 = mul i32 257, 4
  %t2094 = getelementptr i8, ptr %t1578, i32 %t2093
  store i32 24, ptr %t2094
  %t2095 = mul i32 258, 4
  %t2096 = getelementptr i8, ptr %t1578, i32 %t2095
  store i32 104, ptr %t2096
  %t2097 = mul i32 259, 4
  %t2098 = getelementptr i8, ptr %t1578, i32 %t2097
  store i32 33, ptr %t2098
  %t2099 = mul i32 260, 4
  %t2100 = getelementptr i8, ptr %t1578, i32 %t2099
  store i32 196, ptr %t2100
  %t2101 = mul i32 261, 4
  %t2102 = getelementptr i8, ptr %t1578, i32 %t2101
  store i32 220, ptr %t2102
  %t2103 = mul i32 262, 4
  %t2104 = getelementptr i8, ptr %t1578, i32 %t2103
  store i32 112, ptr %t2104
  %t2105 = mul i32 263, 4
  %t2106 = getelementptr i8, ptr %t1578, i32 %t2105
  store i32 303, ptr %t2106
  %t2107 = mul i32 264, 4
  %t2108 = getelementptr i8, ptr %t1578, i32 %t2107
  store i32 198, ptr %t2108
  %t2109 = mul i32 265, 4
  %t2110 = getelementptr i8, ptr %t1578, i32 %t2109
  store i32 367, ptr %t2110
  %t2111 = mul i32 266, 4
  %t2112 = getelementptr i8, ptr %t1578, i32 %t2111
  store i32 226, ptr %t2112
  %t2113 = mul i32 267, 4
  %t2114 = getelementptr i8, ptr %t1578, i32 %t2113
  store i32 196, ptr %t2114
  %t2115 = mul i32 268, 4
  %t2116 = getelementptr i8, ptr %t1578, i32 %t2115
  store i32 243, ptr %t2116
  %t2117 = mul i32 269, 4
  %t2118 = getelementptr i8, ptr %t1578, i32 %t2117
  store i32 243, ptr %t2118
  %t2119 = mul i32 270, 4
  %t2120 = getelementptr i8, ptr %t1578, i32 %t2119
  store i32 223, ptr %t2120
  %t2121 = mul i32 271, 4
  %t2122 = getelementptr i8, ptr %t1578, i32 %t2121
  store i32 147, ptr %t2122
  %t2123 = mul i32 272, 4
  %t2124 = getelementptr i8, ptr %t1578, i32 %t2123
  store i32 121, ptr %t2124
  %t2125 = mul i32 273, 4
  %t2126 = getelementptr i8, ptr %t1578, i32 %t2125
  store i32 252, ptr %t2126
  %t2127 = mul i32 274, 4
  %t2128 = getelementptr i8, ptr %t1578, i32 %t2127
  store i32 352, ptr %t2128
  %t2129 = mul i32 275, 4
  %t2130 = getelementptr i8, ptr %t1578, i32 %t2129
  store i32 164, ptr %t2130
  %t2131 = mul i32 276, 4
  %t2132 = getelementptr i8, ptr %t1578, i32 %t2131
  store i32 198, ptr %t2132
  %t2133 = mul i32 277, 4
  %t2134 = getelementptr i8, ptr %t1578, i32 %t2133
  store i32 394, ptr %t2134
  %t2135 = mul i32 278, 4
  %t2136 = getelementptr i8, ptr %t1578, i32 %t2135
  store i32 347, ptr %t2136
  %t2137 = mul i32 279, 4
  %t2138 = getelementptr i8, ptr %t1578, i32 %t2137
  store i32 101, ptr %t2138
  %t2139 = mul i32 280, 4
  %t2140 = getelementptr i8, ptr %t1578, i32 %t2139
  store i32 154, ptr %t2140
  %t2141 = mul i32 281, 4
  %t2142 = getelementptr i8, ptr %t1578, i32 %t2141
  store i32 93, ptr %t2142
  %t2143 = mul i32 282, 4
  %t2144 = getelementptr i8, ptr %t1578, i32 %t2143
  store i32 3, ptr %t2144
  %t2145 = mul i32 283, 4
  %t2146 = getelementptr i8, ptr %t1578, i32 %t2145
  store i32 352, ptr %t2146
  %t2147 = mul i32 284, 4
  %t2148 = getelementptr i8, ptr %t1578, i32 %t2147
  store i32 196, ptr %t2148
  %t2149 = mul i32 285, 4
  %t2150 = getelementptr i8, ptr %t1578, i32 %t2149
  store i32 356, ptr %t2150
  %t2151 = mul i32 286, 4
  %t2152 = getelementptr i8, ptr %t1578, i32 %t2151
  store i32 352, ptr %t2152
  %t2153 = mul i32 287, 4
  %t2154 = getelementptr i8, ptr %t1578, i32 %t2153
  store i32 1244, ptr %t2154
  %t2155 = mul i32 288, 4
  %t2156 = getelementptr i8, ptr %t1578, i32 %t2155
  store i32 122, ptr %t2156
  %t2157 = mul i32 289, 4
  %t2158 = getelementptr i8, ptr %t1578, i32 %t2157
  store i32 1033, ptr %t2158
  %t2159 = mul i32 290, 4
  %t2160 = getelementptr i8, ptr %t1578, i32 %t2159
  store i32 381, ptr %t2160
  %t2161 = mul i32 291, 4
  %t2162 = getelementptr i8, ptr %t1578, i32 %t2161
  store i32 230, ptr %t2162
  %t2163 = mul i32 292, 4
  %t2164 = getelementptr i8, ptr %t1578, i32 %t2163
  store i32 303, ptr %t2164
  %t2165 = mul i32 293, 4
  %t2166 = getelementptr i8, ptr %t1578, i32 %t2165
  store i32 313, ptr %t2166
  %t2167 = mul i32 294, 4
  %t2168 = getelementptr i8, ptr %t1578, i32 %t2167
  store i32 174, ptr %t2168
  %t2169 = mul i32 295, 4
  %t2170 = getelementptr i8, ptr %t1578, i32 %t2169
  store i32 314, ptr %t2170
  %t2171 = mul i32 296, 4
  %t2172 = getelementptr i8, ptr %t1578, i32 %t2171
  store i32 298, ptr %t2172
  %t2173 = mul i32 297, 4
  %t2174 = getelementptr i8, ptr %t1578, i32 %t2173
  store i32 104, ptr %t2174
  %t2175 = mul i32 298, 4
  %t2176 = getelementptr i8, ptr %t1578, i32 %t2175
  store i32 196, ptr %t2176
  %t2177 = mul i32 299, 4
  %t2178 = getelementptr i8, ptr %t1578, i32 %t2177
  store i32 128, ptr %t2178
  %a0.slot2179 = alloca ptr
  %a0.owned2179 = alloca i1
  store ptr %t1575, ptr %a0.slot2179
  store i1 true, ptr %a0.owned2179
  %t2180 = call ptr @malloc(i64 1208)
  %t2181 = icmp ne ptr %t2180, null
  br i1 %t2181, label %alloc.ok14, label %alloc.fail14
alloc.fail14:
  %t2182 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2182)
  unreachable
alloc.ok14:
  store i64 300, ptr %t2180
  %t2183 = getelementptr inbounds i8, ptr %t2180, i64 8
  %t2184 = mul i32 0, 4
  %t2185 = getelementptr i8, ptr %t2183, i32 %t2184
  store i32 0, ptr %t2185
  %t2186 = mul i32 1, 4
  %t2187 = getelementptr i8, ptr %t2183, i32 %t2186
  store i32 405, ptr %t2187
  %t2188 = mul i32 2, 4
  %t2189 = getelementptr i8, ptr %t2183, i32 %t2188
  store i32 227, ptr %t2189
  %t2190 = mul i32 3, 4
  %t2191 = getelementptr i8, ptr %t2183, i32 %t2190
  store i32 405, ptr %t2191
  %t2192 = mul i32 4, 4
  %t2193 = getelementptr i8, ptr %t2183, i32 %t2192
  store i32 209, ptr %t2193
  %t2194 = mul i32 5, 4
  %t2195 = getelementptr i8, ptr %t2183, i32 %t2194
  store i32 240, ptr %t2195
  %t2196 = mul i32 6, 4
  %t2197 = getelementptr i8, ptr %t2183, i32 %t2196
  store i32 158, ptr %t2197
  %t2198 = mul i32 7, 4
  %t2199 = getelementptr i8, ptr %t2183, i32 %t2198
  store i32 55, ptr %t2199
  %t2200 = mul i32 8, 4
  %t2201 = getelementptr i8, ptr %t2183, i32 %t2200
  store i32 0, ptr %t2201
  %t2202 = mul i32 9, 4
  %t2203 = getelementptr i8, ptr %t2183, i32 %t2202
  store i32 73, ptr %t2203
  %t2204 = mul i32 10, 4
  %t2205 = getelementptr i8, ptr %t2183, i32 %t2204
  store i32 350, ptr %t2205
  %t2206 = mul i32 11, 4
  %t2207 = getelementptr i8, ptr %t2183, i32 %t2206
  store i32 234, ptr %t2207
  %t2208 = mul i32 12, 4
  %t2209 = getelementptr i8, ptr %t2183, i32 %t2208
  store i32 166, ptr %t2209
  %t2210 = mul i32 13, 4
  %t2211 = getelementptr i8, ptr %t2183, i32 %t2210
  store i32 0, ptr %t2211
  %t2212 = mul i32 14, 4
  %t2213 = getelementptr i8, ptr %t2183, i32 %t2212
  store i32 384, ptr %t2213
  %t2214 = mul i32 15, 4
  %t2215 = getelementptr i8, ptr %t2183, i32 %t2214
  store i32 311, ptr %t2215
  %t2216 = mul i32 16, 4
  %t2217 = getelementptr i8, ptr %t2183, i32 %t2216
  store i32 70, ptr %t2217
  %t2218 = mul i32 17, 4
  %t2219 = getelementptr i8, ptr %t2183, i32 %t2218
  store i32 10, ptr %t2219
  %t2220 = mul i32 18, 4
  %t2221 = getelementptr i8, ptr %t2183, i32 %t2220
  store i32 318, ptr %t2221
  %t2222 = mul i32 19, 4
  %t2223 = getelementptr i8, ptr %t2183, i32 %t2222
  store i32 311, ptr %t2223
  %t2224 = mul i32 20, 4
  %t2225 = getelementptr i8, ptr %t2183, i32 %t2224
  store i32 359, ptr %t2225
  %t2226 = mul i32 21, 4
  %t2227 = getelementptr i8, ptr %t2183, i32 %t2226
  store i32 147, ptr %t2227
  %t2228 = mul i32 22, 4
  %t2229 = getelementptr i8, ptr %t2183, i32 %t2228
  store i32 134, ptr %t2229
  %t2230 = mul i32 23, 4
  %t2231 = getelementptr i8, ptr %t2183, i32 %t2230
  store i32 0, ptr %t2231
  %t2232 = mul i32 24, 4
  %t2233 = getelementptr i8, ptr %t2183, i32 %t2232
  store i32 0, ptr %t2233
  %t2234 = mul i32 25, 4
  %t2235 = getelementptr i8, ptr %t2183, i32 %t2234
  store i32 470, ptr %t2235
  %t2236 = mul i32 26, 4
  %t2237 = getelementptr i8, ptr %t2183, i32 %t2236
  store i32 90, ptr %t2237
  %t2238 = mul i32 27, 4
  %t2239 = getelementptr i8, ptr %t2183, i32 %t2238
  store i32 36, ptr %t2239
  %t2240 = mul i32 28, 4
  %t2241 = getelementptr i8, ptr %t2183, i32 %t2240
  store i32 309, ptr %t2241
  %t2242 = mul i32 29, 4
  %t2243 = getelementptr i8, ptr %t2183, i32 %t2242
  store i32 211, ptr %t2243
  %t2244 = mul i32 30, 4
  %t2245 = getelementptr i8, ptr %t2183, i32 %t2244
  store i32 216, ptr %t2245
  %t2246 = mul i32 31, 4
  %t2247 = getelementptr i8, ptr %t2183, i32 %t2246
  store i32 312, ptr %t2247
  %t2248 = mul i32 32, 4
  %t2249 = getelementptr i8, ptr %t2183, i32 %t2248
  store i32 436, ptr %t2249
  %t2250 = mul i32 33, 4
  %t2251 = getelementptr i8, ptr %t2183, i32 %t2250
  store i32 340, ptr %t2251
  %t2252 = mul i32 34, 4
  %t2253 = getelementptr i8, ptr %t2183, i32 %t2252
  store i32 313, ptr %t2253
  %t2254 = mul i32 35, 4
  %t2255 = getelementptr i8, ptr %t2183, i32 %t2254
  store i32 303, ptr %t2255
  %t2256 = mul i32 36, 4
  %t2257 = getelementptr i8, ptr %t2183, i32 %t2256
  store i32 0, ptr %t2257
  %t2258 = mul i32 37, 4
  %t2259 = getelementptr i8, ptr %t2183, i32 %t2258
  store i32 0, ptr %t2259
  %t2260 = mul i32 38, 4
  %t2261 = getelementptr i8, ptr %t2183, i32 %t2260
  store i32 0, ptr %t2261
  %t2262 = mul i32 39, 4
  %t2263 = getelementptr i8, ptr %t2183, i32 %t2262
  store i32 172, ptr %t2263
  %t2264 = mul i32 40, 4
  %t2265 = getelementptr i8, ptr %t2183, i32 %t2264
  store i32 222, ptr %t2265
  %t2266 = mul i32 41, 4
  %t2267 = getelementptr i8, ptr %t2183, i32 %t2266
  store i32 233, ptr %t2267
  %t2268 = mul i32 42, 4
  %t2269 = getelementptr i8, ptr %t2183, i32 %t2268
  store i32 121, ptr %t2269
  %t2270 = mul i32 43, 4
  %t2271 = getelementptr i8, ptr %t2183, i32 %t2270
  store i32 235, ptr %t2271
  %t2272 = mul i32 44, 4
  %t2273 = getelementptr i8, ptr %t2183, i32 %t2272
  store i32 119, ptr %t2273
  %t2274 = mul i32 45, 4
  %t2275 = getelementptr i8, ptr %t2183, i32 %t2274
  store i32 387, ptr %t2275
  %t2276 = mul i32 46, 4
  %t2277 = getelementptr i8, ptr %t2183, i32 %t2276
  store i32 485, ptr %t2277
  %t2278 = mul i32 47, 4
  %t2279 = getelementptr i8, ptr %t2183, i32 %t2278
  store i32 379, ptr %t2279
  %t2280 = mul i32 48, 4
  %t2281 = getelementptr i8, ptr %t2183, i32 %t2280
  store i32 318, ptr %t2281
  %t2282 = mul i32 49, 4
  %t2283 = getelementptr i8, ptr %t2183, i32 %t2282
  store i32 92, ptr %t2283
  %t2284 = mul i32 50, 4
  %t2285 = getelementptr i8, ptr %t2183, i32 %t2284
  store i32 279, ptr %t2285
  %t2286 = mul i32 51, 4
  %t2287 = getelementptr i8, ptr %t2183, i32 %t2286
  store i32 356, ptr %t2287
  %t2288 = mul i32 52, 4
  %t2289 = getelementptr i8, ptr %t2183, i32 %t2288
  store i32 277, ptr %t2289
  %t2290 = mul i32 53, 4
  %t2291 = getelementptr i8, ptr %t2183, i32 %t2290
  store i32 311, ptr %t2291
  %t2292 = mul i32 54, 4
  %t2293 = getelementptr i8, ptr %t2183, i32 %t2292
  store i32 313, ptr %t2293
  %t2294 = mul i32 55, 4
  %t2295 = getelementptr i8, ptr %t2183, i32 %t2294
  store i32 49, ptr %t2295
  %t2296 = mul i32 56, 4
  %t2297 = getelementptr i8, ptr %t2183, i32 %t2296
  store i32 0, ptr %t2297
  %t2298 = mul i32 57, 4
  %t2299 = getelementptr i8, ptr %t2183, i32 %t2298
  store i32 437, ptr %t2299
  %t2300 = mul i32 58, 4
  %t2301 = getelementptr i8, ptr %t2183, i32 %t2300
  store i32 0, ptr %t2301
  %t2302 = mul i32 59, 4
  %t2303 = getelementptr i8, ptr %t2183, i32 %t2302
  store i32 0, ptr %t2303
  %t2304 = mul i32 60, 4
  %t2305 = getelementptr i8, ptr %t2183, i32 %t2304
  store i32 340, ptr %t2305
  %t2306 = mul i32 61, 4
  %t2307 = getelementptr i8, ptr %t2183, i32 %t2306
  store i32 309, ptr %t2307
  %t2308 = mul i32 62, 4
  %t2309 = getelementptr i8, ptr %t2183, i32 %t2308
  store i32 235, ptr %t2309
  %t2310 = mul i32 63, 4
  %t2311 = getelementptr i8, ptr %t2183, i32 %t2310
  store i32 427, ptr %t2311
  %t2312 = mul i32 64, 4
  %t2313 = getelementptr i8, ptr %t2183, i32 %t2312
  store i32 385, ptr %t2313
  %t2314 = mul i32 65, 4
  %t2315 = getelementptr i8, ptr %t2183, i32 %t2314
  store i32 227, ptr %t2315
  %t2316 = mul i32 66, 4
  %t2317 = getelementptr i8, ptr %t2183, i32 %t2316
  store i32 485, ptr %t2317
  %t2318 = mul i32 67, 4
  %t2319 = getelementptr i8, ptr %t2183, i32 %t2318
  store i32 343, ptr %t2319
  %t2320 = mul i32 68, 4
  %t2321 = getelementptr i8, ptr %t2183, i32 %t2320
  store i32 239, ptr %t2321
  %t2322 = mul i32 69, 4
  %t2323 = getelementptr i8, ptr %t2183, i32 %t2322
  store i32 0, ptr %t2323
  %t2324 = mul i32 70, 4
  %t2325 = getelementptr i8, ptr %t2183, i32 %t2324
  store i32 343, ptr %t2325
  %t2326 = mul i32 71, 4
  %t2327 = getelementptr i8, ptr %t2183, i32 %t2326
  store i32 90, ptr %t2327
  %t2328 = mul i32 72, 4
  %t2329 = getelementptr i8, ptr %t2183, i32 %t2328
  store i32 279, ptr %t2329
  %t2330 = mul i32 73, 4
  %t2331 = getelementptr i8, ptr %t2183, i32 %t2330
  store i32 0, ptr %t2331
  %t2332 = mul i32 74, 4
  %t2333 = getelementptr i8, ptr %t2183, i32 %t2332
  store i32 324, ptr %t2333
  %t2334 = mul i32 75, 4
  %t2335 = getelementptr i8, ptr %t2183, i32 %t2334
  store i32 0, ptr %t2335
  %t2336 = mul i32 76, 4
  %t2337 = getelementptr i8, ptr %t2183, i32 %t2336
  store i32 182, ptr %t2337
  %t2338 = mul i32 77, 4
  %t2339 = getelementptr i8, ptr %t2183, i32 %t2338
  store i32 0, ptr %t2339
  %t2340 = mul i32 78, 4
  %t2341 = getelementptr i8, ptr %t2183, i32 %t2340
  store i32 256, ptr %t2341
  %t2342 = mul i32 79, 4
  %t2343 = getelementptr i8, ptr %t2183, i32 %t2342
  store i32 0, ptr %t2343
  %t2344 = mul i32 80, 4
  %t2345 = getelementptr i8, ptr %t2183, i32 %t2344
  store i32 14, ptr %t2345
  %t2346 = mul i32 81, 4
  %t2347 = getelementptr i8, ptr %t2183, i32 %t2346
  store i32 118, ptr %t2347
  %t2348 = mul i32 82, 4
  %t2349 = getelementptr i8, ptr %t2183, i32 %t2348
  store i32 299, ptr %t2349
  %t2350 = mul i32 83, 4
  %t2351 = getelementptr i8, ptr %t2183, i32 %t2350
  store i32 0, ptr %t2351
  %t2352 = mul i32 84, 4
  %t2353 = getelementptr i8, ptr %t2183, i32 %t2352
  store i32 227, ptr %t2353
  %t2354 = mul i32 85, 4
  %t2355 = getelementptr i8, ptr %t2183, i32 %t2354
  store i32 209, ptr %t2355
  %t2356 = mul i32 86, 4
  %t2357 = getelementptr i8, ptr %t2183, i32 %t2356
  store i32 10, ptr %t2357
  %t2358 = mul i32 87, 4
  %t2359 = getelementptr i8, ptr %t2183, i32 %t2358
  store i32 134, ptr %t2359
  %t2360 = mul i32 88, 4
  %t2361 = getelementptr i8, ptr %t2183, i32 %t2360
  store i32 189, ptr %t2361
  %t2362 = mul i32 89, 4
  %t2363 = getelementptr i8, ptr %t2183, i32 %t2362
  store i32 0, ptr %t2363
  %t2364 = mul i32 90, 4
  %t2365 = getelementptr i8, ptr %t2183, i32 %t2364
  store i32 0, ptr %t2365
  %t2366 = mul i32 91, 4
  %t2367 = getelementptr i8, ptr %t2183, i32 %t2366
  store i32 0, ptr %t2367
  %t2368 = mul i32 92, 4
  %t2369 = getelementptr i8, ptr %t2183, i32 %t2368
  store i32 233, ptr %t2369
  %t2370 = mul i32 93, 4
  %t2371 = getelementptr i8, ptr %t2183, i32 %t2370
  store i32 499, ptr %t2371
  %t2372 = mul i32 94, 4
  %t2373 = getelementptr i8, ptr %t2183, i32 %t2372
  store i32 33, ptr %t2373
  %t2374 = mul i32 95, 4
  %t2375 = getelementptr i8, ptr %t2183, i32 %t2374
  store i32 0, ptr %t2375
  %t2376 = mul i32 96, 4
  %t2377 = getelementptr i8, ptr %t2183, i32 %t2376
  store i32 11, ptr %t2377
  %t2378 = mul i32 97, 4
  %t2379 = getelementptr i8, ptr %t2183, i32 %t2378
  store i32 208, ptr %t2379
  %t2380 = mul i32 98, 4
  %t2381 = getelementptr i8, ptr %t2183, i32 %t2380
  store i32 388, ptr %t2381
  %t2382 = mul i32 99, 4
  %t2383 = getelementptr i8, ptr %t2183, i32 %t2382
  store i32 0, ptr %t2383
  %t2384 = mul i32 100, 4
  %t2385 = getelementptr i8, ptr %t2183, i32 %t2384
  store i32 227, ptr %t2385
  %t2386 = mul i32 101, 4
  %t2387 = getelementptr i8, ptr %t2183, i32 %t2386
  store i32 445, ptr %t2387
  %t2388 = mul i32 102, 4
  %t2389 = getelementptr i8, ptr %t2183, i32 %t2388
  store i32 266, ptr %t2389
  %t2390 = mul i32 103, 4
  %t2391 = getelementptr i8, ptr %t2183, i32 %t2390
  store i32 496, ptr %t2391
  %t2392 = mul i32 104, 4
  %t2393 = getelementptr i8, ptr %t2183, i32 %t2392
  store i32 448, ptr %t2393
  %t2394 = mul i32 105, 4
  %t2395 = getelementptr i8, ptr %t2183, i32 %t2394
  store i32 285, ptr %t2395
  %t2396 = mul i32 106, 4
  %t2397 = getelementptr i8, ptr %t2183, i32 %t2396
  store i32 101, ptr %t2397
  %t2398 = mul i32 107, 4
  %t2399 = getelementptr i8, ptr %t2183, i32 %t2398
  store i32 168, ptr %t2399
  %t2400 = mul i32 108, 4
  %t2401 = getelementptr i8, ptr %t2183, i32 %t2400
  store i32 263, ptr %t2401
  %t2402 = mul i32 109, 4
  %t2403 = getelementptr i8, ptr %t2183, i32 %t2402
  store i32 366, ptr %t2403
  %t2404 = mul i32 110, 4
  %t2405 = getelementptr i8, ptr %t2183, i32 %t2404
  store i32 405, ptr %t2405
  %t2406 = mul i32 111, 4
  %t2407 = getelementptr i8, ptr %t2183, i32 %t2406
  store i32 273, ptr %t2407
  %t2408 = mul i32 112, 4
  %t2409 = getelementptr i8, ptr %t2183, i32 %t2408
  store i32 423, ptr %t2409
  %t2410 = mul i32 113, 4
  %t2411 = getelementptr i8, ptr %t2183, i32 %t2410
  store i32 266, ptr %t2411
  %t2412 = mul i32 114, 4
  %t2413 = getelementptr i8, ptr %t2183, i32 %t2412
  store i32 50, ptr %t2413
  %t2414 = mul i32 115, 4
  %t2415 = getelementptr i8, ptr %t2183, i32 %t2414
  store i32 0, ptr %t2415
  %t2416 = mul i32 116, 4
  %t2417 = getelementptr i8, ptr %t2183, i32 %t2416
  store i32 87, ptr %t2417
  %t2418 = mul i32 117, 4
  %t2419 = getelementptr i8, ptr %t2183, i32 %t2418
  store i32 460, ptr %t2419
  %t2420 = mul i32 118, 4
  %t2421 = getelementptr i8, ptr %t2183, i32 %t2420
  store i32 218, ptr %t2421
  %t2422 = mul i32 119, 4
  %t2423 = getelementptr i8, ptr %t2183, i32 %t2422
  store i32 379, ptr %t2423
  %t2424 = mul i32 120, 4
  %t2425 = getelementptr i8, ptr %t2183, i32 %t2424
  store i32 384, ptr %t2425
  %t2426 = mul i32 121, 4
  %t2427 = getelementptr i8, ptr %t2183, i32 %t2426
  store i32 168, ptr %t2427
  %t2428 = mul i32 122, 4
  %t2429 = getelementptr i8, ptr %t2183, i32 %t2428
  store i32 0, ptr %t2429
  %t2430 = mul i32 123, 4
  %t2431 = getelementptr i8, ptr %t2183, i32 %t2430
  store i32 285, ptr %t2431
  %t2432 = mul i32 124, 4
  %t2433 = getelementptr i8, ptr %t2183, i32 %t2432
  store i32 0, ptr %t2433
  %t2434 = mul i32 125, 4
  %t2435 = getelementptr i8, ptr %t2183, i32 %t2434
  store i32 0, ptr %t2435
  %t2436 = mul i32 126, 4
  %t2437 = getelementptr i8, ptr %t2183, i32 %t2436
  store i32 285, ptr %t2437
  %t2438 = mul i32 127, 4
  %t2439 = getelementptr i8, ptr %t2183, i32 %t2438
  store i32 423, ptr %t2439
  %t2440 = mul i32 128, 4
  %t2441 = getelementptr i8, ptr %t2183, i32 %t2440
  store i32 453, ptr %t2441
  %t2442 = mul i32 129, 4
  %t2443 = getelementptr i8, ptr %t2183, i32 %t2442
  store i32 0, ptr %t2443
  %t2444 = mul i32 130, 4
  %t2445 = getelementptr i8, ptr %t2183, i32 %t2444
  store i32 343, ptr %t2445
  %t2446 = mul i32 131, 4
  %t2447 = getelementptr i8, ptr %t2183, i32 %t2446
  store i32 360, ptr %t2447
  %t2448 = mul i32 132, 4
  %t2449 = getelementptr i8, ptr %t2183, i32 %t2448
  store i32 233, ptr %t2449
  %t2450 = mul i32 133, 4
  %t2451 = getelementptr i8, ptr %t2183, i32 %t2450
  store i32 90, ptr %t2451
  %t2452 = mul i32 134, 4
  %t2453 = getelementptr i8, ptr %t2183, i32 %t2452
  store i32 118, ptr %t2453
  %t2454 = mul i32 135, 4
  %t2455 = getelementptr i8, ptr %t2183, i32 %t2454
  store i32 0, ptr %t2455
  %t2456 = mul i32 136, 4
  %t2457 = getelementptr i8, ptr %t2183, i32 %t2456
  store i32 250, ptr %t2457
  %t2458 = mul i32 137, 4
  %t2459 = getelementptr i8, ptr %t2183, i32 %t2458
  store i32 485, ptr %t2459
  %t2460 = mul i32 138, 4
  %t2461 = getelementptr i8, ptr %t2183, i32 %t2460
  store i32 294, ptr %t2461
  %t2462 = mul i32 139, 4
  %t2463 = getelementptr i8, ptr %t2183, i32 %t2462
  store i32 141, ptr %t2463
  %t2464 = mul i32 140, 4
  %t2465 = getelementptr i8, ptr %t2183, i32 %t2464
  store i32 459, ptr %t2465
  %t2466 = mul i32 141, 4
  %t2467 = getelementptr i8, ptr %t2183, i32 %t2466
  store i32 33, ptr %t2467
  %t2468 = mul i32 142, 4
  %t2469 = getelementptr i8, ptr %t2183, i32 %t2468
  store i32 218, ptr %t2469
  %t2470 = mul i32 143, 4
  %t2471 = getelementptr i8, ptr %t2183, i32 %t2470
  store i32 379, ptr %t2471
  %t2472 = mul i32 144, 4
  %t2473 = getelementptr i8, ptr %t2183, i32 %t2472
  store i32 296, ptr %t2473
  %t2474 = mul i32 145, 4
  %t2475 = getelementptr i8, ptr %t2183, i32 %t2474
  store i32 0, ptr %t2475
  %t2476 = mul i32 146, 4
  %t2477 = getelementptr i8, ptr %t2183, i32 %t2476
  store i32 0, ptr %t2477
  %t2478 = mul i32 147, 4
  %t2479 = getelementptr i8, ptr %t2183, i32 %t2478
  store i32 0, ptr %t2479
  %t2480 = mul i32 148, 4
  %t2481 = getelementptr i8, ptr %t2183, i32 %t2480
  store i32 99, ptr %t2481
  %t2482 = mul i32 149, 4
  %t2483 = getelementptr i8, ptr %t2183, i32 %t2482
  store i32 101, ptr %t2483
  %t2484 = mul i32 150, 4
  %t2485 = getelementptr i8, ptr %t2183, i32 %t2484
  store i32 476, ptr %t2485
  %t2486 = mul i32 151, 4
  %t2487 = getelementptr i8, ptr %t2183, i32 %t2486
  store i32 0, ptr %t2487
  %t2488 = mul i32 152, 4
  %t2489 = getelementptr i8, ptr %t2183, i32 %t2488
  store i32 483, ptr %t2489
  %t2490 = mul i32 153, 4
  %t2491 = getelementptr i8, ptr %t2183, i32 %t2490
  store i32 256, ptr %t2491
  %t2492 = mul i32 154, 4
  %t2493 = getelementptr i8, ptr %t2183, i32 %t2492
  store i32 0, ptr %t2493
  %t2494 = mul i32 155, 4
  %t2495 = getelementptr i8, ptr %t2183, i32 %t2494
  store i32 313, ptr %t2495
  %t2496 = mul i32 156, 4
  %t2497 = getelementptr i8, ptr %t2183, i32 %t2496
  store i32 12, ptr %t2497
  %t2498 = mul i32 157, 4
  %t2499 = getelementptr i8, ptr %t2183, i32 %t2498
  store i32 356, ptr %t2499
  %t2500 = mul i32 158, 4
  %t2501 = getelementptr i8, ptr %t2183, i32 %t2500
  store i32 313, ptr %t2501
  %t2502 = mul i32 159, 4
  %t2503 = getelementptr i8, ptr %t2183, i32 %t2502
  store i32 342, ptr %t2503
  %t2504 = mul i32 160, 4
  %t2505 = getelementptr i8, ptr %t2183, i32 %t2504
  store i32 234, ptr %t2505
  %t2506 = mul i32 161, 4
  %t2507 = getelementptr i8, ptr %t2183, i32 %t2506
  store i32 477, ptr %t2507
  %t2508 = mul i32 162, 4
  %t2509 = getelementptr i8, ptr %t2183, i32 %t2508
  store i32 388, ptr %t2509
  %t2510 = mul i32 163, 4
  %t2511 = getelementptr i8, ptr %t2183, i32 %t2510
  store i32 101, ptr %t2511
  %t2512 = mul i32 164, 4
  %t2513 = getelementptr i8, ptr %t2183, i32 %t2512
  store i32 256, ptr %t2513
  %t2514 = mul i32 165, 4
  %t2515 = getelementptr i8, ptr %t2183, i32 %t2514
  store i32 310, ptr %t2515
  %t2516 = mul i32 166, 4
  %t2517 = getelementptr i8, ptr %t2183, i32 %t2516
  store i32 342, ptr %t2517
  %t2518 = mul i32 167, 4
  %t2519 = getelementptr i8, ptr %t2183, i32 %t2518
  store i32 273, ptr %t2519
  %t2520 = mul i32 168, 4
  %t2521 = getelementptr i8, ptr %t2183, i32 %t2520
  store i32 499, ptr %t2521
  %t2522 = mul i32 169, 4
  %t2523 = getelementptr i8, ptr %t2183, i32 %t2522
  store i32 182, ptr %t2523
  %t2524 = mul i32 170, 4
  %t2525 = getelementptr i8, ptr %t2183, i32 %t2524
  store i32 66, ptr %t2525
  %t2526 = mul i32 171, 4
  %t2527 = getelementptr i8, ptr %t2183, i32 %t2526
  store i32 0, ptr %t2527
  %t2528 = mul i32 172, 4
  %t2529 = getelementptr i8, ptr %t2183, i32 %t2528
  store i32 492, ptr %t2529
  %t2530 = mul i32 173, 4
  %t2531 = getelementptr i8, ptr %t2183, i32 %t2530
  store i32 99, ptr %t2531
  %t2532 = mul i32 174, 4
  %t2533 = getelementptr i8, ptr %t2183, i32 %t2532
  store i32 310, ptr %t2533
  %t2534 = mul i32 175, 4
  %t2535 = getelementptr i8, ptr %t2183, i32 %t2534
  store i32 70, ptr %t2535
  %t2536 = mul i32 176, 4
  %t2537 = getelementptr i8, ptr %t2183, i32 %t2536
  store i32 366, ptr %t2537
  %t2538 = mul i32 177, 4
  %t2539 = getelementptr i8, ptr %t2183, i32 %t2538
  store i32 396, ptr %t2539
  %t2540 = mul i32 178, 4
  %t2541 = getelementptr i8, ptr %t2183, i32 %t2540
  store i32 454, ptr %t2541
  %t2542 = mul i32 179, 4
  %t2543 = getelementptr i8, ptr %t2183, i32 %t2542
  store i32 147, ptr %t2543
  %t2544 = mul i32 180, 4
  %t2545 = getelementptr i8, ptr %t2183, i32 %t2544
  store i32 69, ptr %t2545
  %t2546 = mul i32 181, 4
  %t2547 = getelementptr i8, ptr %t2183, i32 %t2546
  store i32 366, ptr %t2547
  %t2548 = mul i32 182, 4
  %t2549 = getelementptr i8, ptr %t2183, i32 %t2548
  store i32 239, ptr %t2549
  %t2550 = mul i32 183, 4
  %t2551 = getelementptr i8, ptr %t2183, i32 %t2550
  store i32 277, ptr %t2551
  %t2552 = mul i32 184, 4
  %t2553 = getelementptr i8, ptr %t2183, i32 %t2552
  store i32 483, ptr %t2553
  %t2554 = mul i32 185, 4
  %t2555 = getelementptr i8, ptr %t2183, i32 %t2554
  store i32 234, ptr %t2555
  %t2556 = mul i32 186, 4
  %t2557 = getelementptr i8, ptr %t2183, i32 %t2556
  store i32 0, ptr %t2557
  %t2558 = mul i32 187, 4
  %t2559 = getelementptr i8, ptr %t2183, i32 %t2558
  store i32 99, ptr %t2559
  %t2560 = mul i32 188, 4
  %t2561 = getelementptr i8, ptr %t2183, i32 %t2560
  store i32 481, ptr %t2561
  %t2562 = mul i32 189, 4
  %t2563 = getelementptr i8, ptr %t2183, i32 %t2562
  store i32 0, ptr %t2563
  %t2564 = mul i32 190, 4
  %t2565 = getelementptr i8, ptr %t2183, i32 %t2564
  store i32 495, ptr %t2565
  %t2566 = mul i32 191, 4
  %t2567 = getelementptr i8, ptr %t2183, i32 %t2566
  store i32 0, ptr %t2567
  %t2568 = mul i32 192, 4
  %t2569 = getelementptr i8, ptr %t2183, i32 %t2568
  store i32 0, ptr %t2569
  %t2570 = mul i32 193, 4
  %t2571 = getelementptr i8, ptr %t2183, i32 %t2570
  store i32 0, ptr %t2571
  %t2572 = mul i32 194, 4
  %t2573 = getelementptr i8, ptr %t2183, i32 %t2572
  store i32 141, ptr %t2573
  %t2574 = mul i32 195, 4
  %t2575 = getelementptr i8, ptr %t2183, i32 %t2574
  store i32 0, ptr %t2575
  %t2576 = mul i32 196, 4
  %t2577 = getelementptr i8, ptr %t2183, i32 %t2576
  store i32 497, ptr %t2577
  %t2578 = mul i32 197, 4
  %t2579 = getelementptr i8, ptr %t2183, i32 %t2578
  store i32 99, ptr %t2579
  %t2580 = mul i32 198, 4
  %t2581 = getelementptr i8, ptr %t2183, i32 %t2580
  store i32 0, ptr %t2581
  %t2582 = mul i32 199, 4
  %t2583 = getelementptr i8, ptr %t2183, i32 %t2582
  store i32 0, ptr %t2583
  %t2584 = mul i32 200, 4
  %t2585 = getelementptr i8, ptr %t2183, i32 %t2584
  store i32 141, ptr %t2585
  %t2586 = mul i32 201, 4
  %t2587 = getelementptr i8, ptr %t2183, i32 %t2586
  store i32 0, ptr %t2587
  %t2588 = mul i32 202, 4
  %t2589 = getelementptr i8, ptr %t2183, i32 %t2588
  store i32 318, ptr %t2589
  %t2590 = mul i32 203, 4
  %t2591 = getelementptr i8, ptr %t2183, i32 %t2590
  store i32 294, ptr %t2591
  %t2592 = mul i32 204, 4
  %t2593 = getelementptr i8, ptr %t2183, i32 %t2592
  store i32 55, ptr %t2593
  %t2594 = mul i32 205, 4
  %t2595 = getelementptr i8, ptr %t2183, i32 %t2594
  store i32 0, ptr %t2595
  %t2596 = mul i32 206, 4
  %t2597 = getelementptr i8, ptr %t2183, i32 %t2596
  store i32 366, ptr %t2597
  %t2598 = mul i32 207, 4
  %t2599 = getelementptr i8, ptr %t2183, i32 %t2598
  store i32 343, ptr %t2599
  %t2600 = mul i32 208, 4
  %t2601 = getelementptr i8, ptr %t2183, i32 %t2600
  store i32 69, ptr %t2601
  %t2602 = mul i32 209, 4
  %t2603 = getelementptr i8, ptr %t2183, i32 %t2602
  store i32 69, ptr %t2603
  %t2604 = mul i32 210, 4
  %t2605 = getelementptr i8, ptr %t2183, i32 %t2604
  store i32 0, ptr %t2605
  %t2606 = mul i32 211, 4
  %t2607 = getelementptr i8, ptr %t2183, i32 %t2606
  store i32 278, ptr %t2607
  %t2608 = mul i32 212, 4
  %t2609 = getelementptr i8, ptr %t2183, i32 %t2608
  store i32 439, ptr %t2609
  %t2610 = mul i32 213, 4
  %t2611 = getelementptr i8, ptr %t2183, i32 %t2610
  store i32 158, ptr %t2611
  %t2612 = mul i32 214, 4
  %t2613 = getelementptr i8, ptr %t2183, i32 %t2612
  store i32 90, ptr %t2613
  %t2614 = mul i32 215, 4
  %t2615 = getelementptr i8, ptr %t2183, i32 %t2614
  store i32 69, ptr %t2615
  %t2616 = mul i32 216, 4
  %t2617 = getelementptr i8, ptr %t2183, i32 %t2616
  store i32 0, ptr %t2617
  %t2618 = mul i32 217, 4
  %t2619 = getelementptr i8, ptr %t2183, i32 %t2618
  store i32 62, ptr %t2619
  %t2620 = mul i32 218, 4
  %t2621 = getelementptr i8, ptr %t2183, i32 %t2620
  store i32 116, ptr %t2621
  %t2622 = mul i32 219, 4
  %t2623 = getelementptr i8, ptr %t2183, i32 %t2622
  store i32 120, ptr %t2623
  %t2624 = mul i32 220, 4
  %t2625 = getelementptr i8, ptr %t2183, i32 %t2624
  store i32 11, ptr %t2625
  %t2626 = mul i32 221, 4
  %t2627 = getelementptr i8, ptr %t2183, i32 %t2626
  store i32 0, ptr %t2627
  %t2628 = mul i32 222, 4
  %t2629 = getelementptr i8, ptr %t2183, i32 %t2628
  store i32 0, ptr %t2629
  %t2630 = mul i32 223, 4
  %t2631 = getelementptr i8, ptr %t2183, i32 %t2630
  store i32 314, ptr %t2631
  %t2632 = mul i32 224, 4
  %t2633 = getelementptr i8, ptr %t2183, i32 %t2632
  store i32 189, ptr %t2633
  %t2634 = mul i32 225, 4
  %t2635 = getelementptr i8, ptr %t2183, i32 %t2634
  store i32 18, ptr %t2635
  %t2636 = mul i32 226, 4
  %t2637 = getelementptr i8, ptr %t2183, i32 %t2636
  store i32 66, ptr %t2637
  %t2638 = mul i32 227, 4
  %t2639 = getelementptr i8, ptr %t2183, i32 %t2638
  store i32 435, ptr %t2639
  %t2640 = mul i32 228, 4
  %t2641 = getelementptr i8, ptr %t2183, i32 %t2640
  store i32 124, ptr %t2641
  %t2642 = mul i32 229, 4
  %t2643 = getelementptr i8, ptr %t2183, i32 %t2642
  store i32 211, ptr %t2643
  %t2644 = mul i32 230, 4
  %t2645 = getelementptr i8, ptr %t2183, i32 %t2644
  store i32 175, ptr %t2645
  %t2646 = mul i32 231, 4
  %t2647 = getelementptr i8, ptr %t2183, i32 %t2646
  store i32 296, ptr %t2647
  %t2648 = mul i32 232, 4
  %t2649 = getelementptr i8, ptr %t2183, i32 %t2648
  store i32 340, ptr %t2649
  %t2650 = mul i32 233, 4
  %t2651 = getelementptr i8, ptr %t2183, i32 %t2650
  store i32 233, ptr %t2651
  %t2652 = mul i32 234, 4
  %t2653 = getelementptr i8, ptr %t2183, i32 %t2652
  store i32 90, ptr %t2653
  %t2654 = mul i32 235, 4
  %t2655 = getelementptr i8, ptr %t2183, i32 %t2654
  store i32 439, ptr %t2655
  %t2656 = mul i32 236, 4
  %t2657 = getelementptr i8, ptr %t2183, i32 %t2656
  store i32 36, ptr %t2657
  %t2658 = mul i32 237, 4
  %t2659 = getelementptr i8, ptr %t2183, i32 %t2658
  store i32 445, ptr %t2659
  %t2660 = mul i32 238, 4
  %t2661 = getelementptr i8, ptr %t2183, i32 %t2660
  store i32 285, ptr %t2661
  %t2662 = mul i32 239, 4
  %t2663 = getelementptr i8, ptr %t2183, i32 %t2662
  store i32 234, ptr %t2663
  %t2664 = mul i32 240, 4
  %t2665 = getelementptr i8, ptr %t2183, i32 %t2664
  store i32 22, ptr %t2665
  %t2666 = mul i32 241, 4
  %t2667 = getelementptr i8, ptr %t2183, i32 %t2666
  store i32 86, ptr %t2667
  %t2668 = mul i32 242, 4
  %t2669 = getelementptr i8, ptr %t2183, i32 %t2668
  store i32 0, ptr %t2669
  %t2670 = mul i32 243, 4
  %t2671 = getelementptr i8, ptr %t2183, i32 %t2670
  store i32 0, ptr %t2671
  %t2672 = mul i32 244, 4
  %t2673 = getelementptr i8, ptr %t2183, i32 %t2672
  store i32 294, ptr %t2673
  %t2674 = mul i32 245, 4
  %t2675 = getelementptr i8, ptr %t2183, i32 %t2674
  store i32 0, ptr %t2675
  %t2676 = mul i32 246, 4
  %t2677 = getelementptr i8, ptr %t2183, i32 %t2676
  store i32 62, ptr %t2677
  %t2678 = mul i32 247, 4
  %t2679 = getelementptr i8, ptr %t2183, i32 %t2678
  store i32 324, ptr %t2679
  %t2680 = mul i32 248, 4
  %t2681 = getelementptr i8, ptr %t2183, i32 %t2680
  store i32 0, ptr %t2681
  %t2682 = mul i32 249, 4
  %t2683 = getelementptr i8, ptr %t2183, i32 %t2682
  store i32 86, ptr %t2683
  %t2684 = mul i32 250, 4
  %t2685 = getelementptr i8, ptr %t2183, i32 %t2684
  store i32 277, ptr %t2685
  %t2686 = mul i32 251, 4
  %t2687 = getelementptr i8, ptr %t2183, i32 %t2686
  store i32 235, ptr %t2687
  %t2688 = mul i32 252, 4
  %t2689 = getelementptr i8, ptr %t2183, i32 %t2688
  store i32 277, ptr %t2689
  %t2690 = mul i32 253, 4
  %t2691 = getelementptr i8, ptr %t2183, i32 %t2690
  store i32 34, ptr %t2691
  %t2692 = mul i32 254, 4
  %t2693 = getelementptr i8, ptr %t2183, i32 %t2692
  store i32 118, ptr %t2693
  %t2694 = mul i32 255, 4
  %t2695 = getelementptr i8, ptr %t2183, i32 %t2694
  store i32 445, ptr %t2695
  %t2696 = mul i32 256, 4
  %t2697 = getelementptr i8, ptr %t2183, i32 %t2696
  store i32 234, ptr %t2697
  %t2698 = mul i32 257, 4
  %t2699 = getelementptr i8, ptr %t2183, i32 %t2698
  store i32 497, ptr %t2699
  %t2700 = mul i32 258, 4
  %t2701 = getelementptr i8, ptr %t2183, i32 %t2700
  store i32 0, ptr %t2701
  %t2702 = mul i32 259, 4
  %t2703 = getelementptr i8, ptr %t2183, i32 %t2702
  store i32 0, ptr %t2703
  %t2704 = mul i32 260, 4
  %t2705 = getelementptr i8, ptr %t2183, i32 %t2704
  store i32 117, ptr %t2705
  %t2706 = mul i32 261, 4
  %t2707 = getelementptr i8, ptr %t2183, i32 %t2706
  store i32 311, ptr %t2707
  %t2708 = mul i32 262, 4
  %t2709 = getelementptr i8, ptr %t2183, i32 %t2708
  store i32 339, ptr %t2709
  %t2710 = mul i32 263, 4
  %t2711 = getelementptr i8, ptr %t2183, i32 %t2710
  store i32 12, ptr %t2711
  %t2712 = mul i32 264, 4
  %t2713 = getelementptr i8, ptr %t2183, i32 %t2712
  store i32 120, ptr %t2713
  %t2714 = mul i32 265, 4
  %t2715 = getelementptr i8, ptr %t2183, i32 %t2714
  store i32 233, ptr %t2715
  %t2716 = mul i32 266, 4
  %t2717 = getelementptr i8, ptr %t2183, i32 %t2716
  store i32 0, ptr %t2717
  %t2718 = mul i32 267, 4
  %t2719 = getelementptr i8, ptr %t2183, i32 %t2718
  store i32 117, ptr %t2719
  %t2720 = mul i32 268, 4
  %t2721 = getelementptr i8, ptr %t2183, i32 %t2720
  store i32 389, ptr %t2721
  %t2722 = mul i32 269, 4
  %t2723 = getelementptr i8, ptr %t2183, i32 %t2722
  store i32 389, ptr %t2723
  %t2724 = mul i32 270, 4
  %t2725 = getelementptr i8, ptr %t2183, i32 %t2724
  store i32 200, ptr %t2725
  %t2726 = mul i32 271, 4
  %t2727 = getelementptr i8, ptr %t2183, i32 %t2726
  store i32 0, ptr %t2727
  %t2728 = mul i32 272, 4
  %t2729 = getelementptr i8, ptr %t2183, i32 %t2728
  store i32 0, ptr %t2729
  %t2730 = mul i32 273, 4
  %t2731 = getelementptr i8, ptr %t2183, i32 %t2730
  store i32 349, ptr %t2731
  %t2732 = mul i32 274, 4
  %t2733 = getelementptr i8, ptr %t2183, i32 %t2732
  store i32 277, ptr %t2733
  %t2734 = mul i32 275, 4
  %t2735 = getelementptr i8, ptr %t2183, i32 %t2734
  store i32 10, ptr %t2735
  %t2736 = mul i32 276, 4
  %t2737 = getelementptr i8, ptr %t2183, i32 %t2736
  store i32 120, ptr %t2737
  %t2738 = mul i32 277, 4
  %t2739 = getelementptr i8, ptr %t2183, i32 %t2738
  store i32 0, ptr %t2739
  %t2740 = mul i32 278, 4
  %t2741 = getelementptr i8, ptr %t2183, i32 %t2740
  store i32 324, ptr %t2741
  %t2742 = mul i32 279, 4
  %t2743 = getelementptr i8, ptr %t2183, i32 %t2742
  store i32 356, ptr %t2743
  %t2744 = mul i32 280, 4
  %t2745 = getelementptr i8, ptr %t2183, i32 %t2744
  store i32 18, ptr %t2745
  %t2746 = mul i32 281, 4
  %t2747 = getelementptr i8, ptr %t2183, i32 %t2746
  store i32 277, ptr %t2747
  %t2748 = mul i32 282, 4
  %t2749 = getelementptr i8, ptr %t2183, i32 %t2748
  store i32 14, ptr %t2749
  %t2750 = mul i32 283, 4
  %t2751 = getelementptr i8, ptr %t2183, i32 %t2750
  store i32 277, ptr %t2751
  %t2752 = mul i32 284, 4
  %t2753 = getelementptr i8, ptr %t2183, i32 %t2752
  store i32 0, ptr %t2753
  %t2754 = mul i32 285, 4
  %t2755 = getelementptr i8, ptr %t2183, i32 %t2754
  store i32 182, ptr %t2755
  %t2756 = mul i32 286, 4
  %t2757 = getelementptr i8, ptr %t2183, i32 %t2756
  store i32 113, ptr %t2757
  %t2758 = mul i32 287, 4
  %t2759 = getelementptr i8, ptr %t2183, i32 %t2758
  store i32 0, ptr %t2759
  %t2760 = mul i32 288, 4
  %t2761 = getelementptr i8, ptr %t2183, i32 %t2760
  store i32 492, ptr %t2761
  %t2762 = mul i32 289, 4
  %t2763 = getelementptr i8, ptr %t2183, i32 %t2762
  store i32 0, ptr %t2763
  %t2764 = mul i32 290, 4
  %t2765 = getelementptr i8, ptr %t2183, i32 %t2764
  store i32 125, ptr %t2765
  %t2766 = mul i32 291, 4
  %t2767 = getelementptr i8, ptr %t2183, i32 %t2766
  store i32 296, ptr %t2767
  %t2768 = mul i32 292, 4
  %t2769 = getelementptr i8, ptr %t2183, i32 %t2768
  store i32 12, ptr %t2769
  %t2770 = mul i32 293, 4
  %t2771 = getelementptr i8, ptr %t2183, i32 %t2770
  store i32 0, ptr %t2771
  %t2772 = mul i32 294, 4
  %t2773 = getelementptr i8, ptr %t2183, i32 %t2772
  store i32 234, ptr %t2773
  %t2774 = mul i32 295, 4
  %t2775 = getelementptr i8, ptr %t2183, i32 %t2774
  store i32 182, ptr %t2775
  %t2776 = mul i32 296, 4
  %t2777 = getelementptr i8, ptr %t2183, i32 %t2776
  store i32 161, ptr %t2777
  %t2778 = mul i32 297, 4
  %t2779 = getelementptr i8, ptr %t2183, i32 %t2778
  store i32 0, ptr %t2779
  %t2780 = mul i32 298, 4
  %t2781 = getelementptr i8, ptr %t2183, i32 %t2780
  store i32 0, ptr %t2781
  %t2782 = mul i32 299, 4
  %t2783 = getelementptr i8, ptr %t2183, i32 %t2782
  store i32 0, ptr %t2783
  %a1.slot2784 = alloca ptr
  %a1.owned2784 = alloca i1
  store ptr %t2180, ptr %a1.slot2784
  store i1 true, ptr %a1.owned2784
  %t2785 = call ptr @malloc(i64 32)
  %t2786 = icmp ne ptr %t2785, null
  br i1 %t2786, label %alloc.ok15, label %alloc.fail15
alloc.fail15:
  %t2787 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2787)
  unreachable
alloc.ok15:
  store i64 6, ptr %t2785
  %t2788 = getelementptr inbounds i8, ptr %t2785, i64 8
  %t2789 = mul i32 0, 4
  %t2790 = getelementptr i8, ptr %t2788, i32 %t2789
  store i32 112, ptr %t2790
  %t2791 = mul i32 1, 4
  %t2792 = getelementptr i8, ptr %t2788, i32 %t2791
  store i32 102, ptr %t2792
  %t2793 = mul i32 2, 4
  %t2794 = getelementptr i8, ptr %t2788, i32 %t2793
  store i32 92, ptr %t2794
  %t2795 = mul i32 3, 4
  %t2796 = getelementptr i8, ptr %t2788, i32 %t2795
  store i32 80, ptr %t2796
  %t2797 = mul i32 4, 4
  %t2798 = getelementptr i8, ptr %t2788, i32 %t2797
  store i32 73, ptr %t2798
  %t2799 = mul i32 5, 4
  %t2800 = getelementptr i8, ptr %t2788, i32 %t2799
  store i32 67, ptr %t2800
  %ck_len.slot2801 = alloca ptr
  %ck_len.owned2801 = alloca i1
  store ptr %t2785, ptr %ck_len.slot2801
  store i1 true, ptr %ck_len.owned2801
  %ck.slot2802 = alloca i32
  store i32 0, ptr %ck.slot2802
  store i32 0, ptr %i.slot917
  br label %while.cond16
while.cond16:
  %t2803 = load i32, ptr %i.slot917
  %t2804 = icmp slt i32 %t2803, 300
  br i1 %t2804, label %while.body16, label %while.end16
while.body16:
  %t2805 = load i32, ptr %i.slot917
  %t2806 = icmp sgt i32 %t2805, 0
  br i1 %t2806, label %and.rhs18, label %and.short18
and.short18:
  br label %and.end18
and.rhs18:
  %t2807 = load i32, ptr %i.slot917
  %t2809 = icmp ne i32 50, 0
  br i1 %t2809, label %integer.divisor.ok19, label %integer.divisor.fail19
integer.divisor.fail19:
  %t2810 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2810)
  unreachable
integer.divisor.ok19:
  %t2811 = icmp eq i32 %t2807, -2147483648
  %t2812 = icmp eq i32 50, -1
  %t2813 = and i1 %t2811, %t2812
  %t2814 = xor i1 %t2813, true
  br i1 %t2814, label %integer.overflow.ok20, label %integer.overflow.fail20
integer.overflow.fail20:
  %t2815 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2815)
  unreachable
integer.overflow.ok20:
  %t2808 = srem i32 %t2807, 50
  %t2816 = icmp eq i32 %t2808, 0
  br label %and.rhs.join18
and.rhs.join18:
  br label %and.end18
and.end18:
  %t2817 = phi i1 [ false, %and.short18 ], [ %t2816, %and.rhs.join18 ]
  br i1 %t2817, label %if.then17, label %if.else17
if.then17:
  %t2818 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2819 = call i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2818)
  %t2820 = load ptr, ptr %ck_len.slot2801
  %t2821 = load i32, ptr %ck.slot2802
  %t2822 = load i64, ptr %t2820
  %t2823 = zext i32 %t2821 to i64
  %t2824 = icmp ult i64 %t2823, %t2822
  br i1 %t2824, label %bounds.ok22, label %bounds.fail22
bounds.fail22:
  %t2825 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2825)
  unreachable
bounds.ok22:
  %t2826 = getelementptr inbounds i8, ptr %t2820, i64 8
  %t2827 = mul i32 %t2821, 4
  %t2828 = getelementptr i8, ptr %t2826, i32 %t2827
  %t2829 = load i32, ptr %t2828
  %t2830 = icmp ne i32 %t2819, %t2829
  br i1 %t2830, label %if.then21, label %if.else21
if.then21:
  %t2831 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.14, i32 0, i32 1
  %t2832 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2832, ptr %t2831)
  %t2833 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t2833)
  call i32 @putchar(i32 10)
  %t2834 = load i32, ptr %ck.slot2802
  %t2835 = add i32 111, %t2834
  %t2836 = load i1, ptr %ck_len.owned2801
  br i1 %t2836, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t2837 = load ptr, ptr %ck_len.slot2801
  %t2838 = load i64, ptr %t2837
  call void @free(ptr %t2837)
  br label %drop.local.end23
drop.local.end23:
  %t2839 = load i1, ptr %a0.owned2179
  br i1 %t2839, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t2840 = load ptr, ptr %a0.slot2179
  %t2841 = load i64, ptr %t2840
  call void @free(ptr %t2840)
  br label %drop.local.end24
drop.local.end24:
  %t2842 = load i1, ptr %ops.owned1574
  br i1 %t2842, label %drop.local.body25, label %drop.local.end25
drop.local.body25:
  %t2843 = load ptr, ptr %ops.slot1574
  %t2844 = load i64, ptr %t2843
  call void @free(ptr %t2843)
  br label %drop.local.end25
drop.local.end25:
  %t2845 = load i1, ptr %fill_len.owned916
  br i1 %t2845, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t2846 = load ptr, ptr %fill_len.slot916
  %t2847 = load i64, ptr %t2846
  call void @free(ptr %t2846)
  br label %drop.local.end26
drop.local.end26:
  %t2848 = load i1, ptr %a1.owned2784
  br i1 %t2848, label %drop.local.body27, label %drop.local.end27
drop.local.body27:
  %t2849 = load ptr, ptr %a1.slot2784
  %t2850 = load i64, ptr %t2849
  call void @free(ptr %t2849)
  br label %drop.local.end27
drop.local.end27:
  %t2851 = load i1, ptr %fill_values.owned611
  br i1 %t2851, label %drop.local.body28, label %drop.local.end28
drop.local.body28:
  %t2852 = load ptr, ptr %fill_values.slot611
  %t2853 = load i64, ptr %t2852
  call void @free(ptr %t2852)
  br label %drop.local.end28
drop.local.end28:
  %t2854 = load i1, ptr %fill_keys.owned306
  br i1 %t2854, label %drop.local.body29, label %drop.local.end29
drop.local.body29:
  %t2855 = load ptr, ptr %fill_keys.slot306
  %t2856 = load i64, ptr %t2855
  call void @free(ptr %t2855)
  br label %drop.local.end29
drop.local.end29:
  %t2857 = load i1, ptr %d.owned1
  br i1 %t2857, label %drop.local.body30, label %drop.local.end30
drop.local.body30:
  %t2858 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2858)
  br label %drop.local.end30
drop.local.end30:
  ret i32 %t2835
if.else21:
  br label %if.end21
if.end21:
  %t2859 = load i32, ptr %ck.slot2802
  %t2860 = add i32 %t2859, 1
  store i32 %t2860, ptr %ck.slot2802
  br label %if.end17
if.else17:
  br label %if.end17
if.end17:
  %t2861 = load ptr, ptr %ops.slot1574
  %t2862 = load i32, ptr %i.slot917
  %t2863 = load i64, ptr %t2861
  %t2864 = zext i32 %t2862 to i64
  %t2865 = icmp ult i64 %t2864, %t2863
  br i1 %t2865, label %bounds.ok31, label %bounds.fail31
bounds.fail31:
  %t2866 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2866)
  unreachable
bounds.ok31:
  %t2867 = getelementptr inbounds i8, ptr %t2861, i64 8
  %t2868 = mul i32 %t2862, 4
  %t2869 = getelementptr i8, ptr %t2867, i32 %t2868
  %t2870 = load i32, ptr %t2869
  %op.slot2871 = alloca i32
  store i32 %t2870, ptr %op.slot2871
  %t2872 = load i32, ptr %op.slot2871
  %t2873 = icmp eq i32 %t2872, 0
  br i1 %t2873, label %if.then32, label %if.else32
if.then32:
  %t2874 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2875 = load ptr, ptr %a0.slot2179
  %t2876 = load i32, ptr %i.slot917
  %t2877 = load i64, ptr %t2875
  %t2878 = zext i32 %t2876 to i64
  %t2879 = icmp ult i64 %t2878, %t2877
  br i1 %t2879, label %bounds.ok33, label %bounds.fail33
bounds.fail33:
  %t2880 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2880)
  unreachable
bounds.ok33:
  %t2881 = getelementptr inbounds i8, ptr %t2875, i64 8
  %t2882 = mul i32 %t2876, 4
  %t2883 = getelementptr i8, ptr %t2881, i32 %t2882
  %t2884 = load i32, ptr %t2883
  %t2885 = load ptr, ptr %a1.slot2784
  %t2886 = load i32, ptr %i.slot917
  %t2887 = load i64, ptr %t2885
  %t2888 = zext i32 %t2886 to i64
  %t2889 = icmp ult i64 %t2888, %t2887
  br i1 %t2889, label %bounds.ok34, label %bounds.fail34
bounds.fail34:
  %t2890 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.17, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2890)
  unreachable
bounds.ok34:
  %t2891 = getelementptr inbounds i8, ptr %t2885, i64 8
  %t2892 = mul i32 %t2886, 4
  %t2893 = getelementptr i8, ptr %t2891, i32 %t2892
  %t2894 = load i32, ptr %t2893
  call void @dictionary_update$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2874, i32 %t2884, i32 %t2894)
  br label %if.end32
if.else32:
  %t2895 = load i32, ptr %op.slot2871
  %t2896 = icmp eq i32 %t2895, 1
  br i1 %t2896, label %if.then35, label %if.else35
if.then35:
  %t2897 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2898 = load ptr, ptr %a0.slot2179
  %t2899 = load i32, ptr %i.slot917
  %t2900 = load i64, ptr %t2898
  %t2901 = zext i32 %t2899 to i64
  %t2902 = icmp ult i64 %t2901, %t2900
  br i1 %t2902, label %bounds.ok36, label %bounds.fail36
bounds.fail36:
  %t2903 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2903)
  unreachable
bounds.ok36:
  %t2904 = getelementptr inbounds i8, ptr %t2898, i64 8
  %t2905 = mul i32 %t2899, 4
  %t2906 = getelementptr i8, ptr %t2904, i32 %t2905
  %t2907 = load i32, ptr %t2906
  %t2908 = call i32 @dictionary_remove$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2897, i32 %t2907)
  %removed.slot2909 = alloca i32
  store i32 %t2908, ptr %removed.slot2909
  %t2910 = load i32, ptr %removed.slot2909
  %t2911 = load ptr, ptr %a1.slot2784
  %t2912 = load i32, ptr %i.slot917
  %t2913 = load i64, ptr %t2911
  %t2914 = zext i32 %t2912 to i64
  %t2915 = icmp ult i64 %t2914, %t2913
  br i1 %t2915, label %bounds.ok38, label %bounds.fail38
bounds.fail38:
  %t2916 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.19, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2916)
  unreachable
bounds.ok38:
  %t2917 = getelementptr inbounds i8, ptr %t2911, i64 8
  %t2918 = mul i32 %t2912, 4
  %t2919 = getelementptr i8, ptr %t2917, i32 %t2918
  %t2920 = load i32, ptr %t2919
  %t2921 = icmp ne i32 %t2910, %t2920
  br i1 %t2921, label %if.then37, label %if.else37
if.then37:
  %t2922 = getelementptr inbounds { i32, [49 x i8] }, ptr @.str.20, i32 0, i32 1
  %t2923 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2923, ptr %t2922)
  %t2924 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t2924)
  call i32 @putchar(i32 10)
  %t2925 = load i1, ptr %ck_len.owned2801
  br i1 %t2925, label %drop.local.body39, label %drop.local.end39
drop.local.body39:
  %t2926 = load ptr, ptr %ck_len.slot2801
  %t2927 = load i64, ptr %t2926
  call void @free(ptr %t2926)
  br label %drop.local.end39
drop.local.end39:
  %t2928 = load i1, ptr %a0.owned2179
  br i1 %t2928, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t2929 = load ptr, ptr %a0.slot2179
  %t2930 = load i64, ptr %t2929
  call void @free(ptr %t2929)
  br label %drop.local.end40
drop.local.end40:
  %t2931 = load i1, ptr %ops.owned1574
  br i1 %t2931, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t2932 = load ptr, ptr %ops.slot1574
  %t2933 = load i64, ptr %t2932
  call void @free(ptr %t2932)
  br label %drop.local.end41
drop.local.end41:
  %t2934 = load i1, ptr %fill_len.owned916
  br i1 %t2934, label %drop.local.body42, label %drop.local.end42
drop.local.body42:
  %t2935 = load ptr, ptr %fill_len.slot916
  %t2936 = load i64, ptr %t2935
  call void @free(ptr %t2935)
  br label %drop.local.end42
drop.local.end42:
  %t2937 = load i1, ptr %a1.owned2784
  br i1 %t2937, label %drop.local.body43, label %drop.local.end43
drop.local.body43:
  %t2938 = load ptr, ptr %a1.slot2784
  %t2939 = load i64, ptr %t2938
  call void @free(ptr %t2938)
  br label %drop.local.end43
drop.local.end43:
  %t2940 = load i1, ptr %fill_values.owned611
  br i1 %t2940, label %drop.local.body44, label %drop.local.end44
drop.local.body44:
  %t2941 = load ptr, ptr %fill_values.slot611
  %t2942 = load i64, ptr %t2941
  call void @free(ptr %t2941)
  br label %drop.local.end44
drop.local.end44:
  %t2943 = load i1, ptr %fill_keys.owned306
  br i1 %t2943, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t2944 = load ptr, ptr %fill_keys.slot306
  %t2945 = load i64, ptr %t2944
  call void @free(ptr %t2944)
  br label %drop.local.end45
drop.local.end45:
  %t2946 = load i1, ptr %d.owned1
  br i1 %t2946, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t2947 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2947)
  br label %drop.local.end46
drop.local.end46:
  ret i32 130
if.else37:
  br label %if.end37
if.end37:
  br label %if.end35
if.else35:
  %t2948 = load i32, ptr %op.slot2871
  %t2949 = icmp eq i32 %t2948, 2
  br i1 %t2949, label %if.then47, label %if.else47
if.then47:
  %t2950 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t2951 = load ptr, ptr %a0.slot2179
  %t2952 = load i32, ptr %i.slot917
  %t2953 = load i64, ptr %t2951
  %t2954 = zext i32 %t2952 to i64
  %t2955 = icmp ult i64 %t2954, %t2953
  br i1 %t2955, label %bounds.ok49, label %bounds.fail49
bounds.fail49:
  %t2956 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2956)
  unreachable
bounds.ok49:
  %t2957 = getelementptr inbounds i8, ptr %t2951, i64 8
  %t2958 = mul i32 %t2952, 4
  %t2959 = getelementptr i8, ptr %t2957, i32 %t2958
  %t2960 = load i32, ptr %t2959
  %t2961 = call i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2950, i32 %t2960)
  %t2962 = load ptr, ptr %a1.slot2784
  %t2963 = load i32, ptr %i.slot917
  %t2964 = load i64, ptr %t2962
  %t2965 = zext i32 %t2963 to i64
  %t2966 = icmp ult i64 %t2965, %t2964
  br i1 %t2966, label %bounds.ok50, label %bounds.fail50
bounds.fail50:
  %t2967 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2967)
  unreachable
bounds.ok50:
  %t2968 = getelementptr inbounds i8, ptr %t2962, i64 8
  %t2969 = mul i32 %t2963, 4
  %t2970 = getelementptr i8, ptr %t2968, i32 %t2969
  %t2971 = load i32, ptr %t2970
  %t2972 = icmp ne i32 %t2961, %t2971
  br i1 %t2972, label %if.then48, label %if.else48
if.then48:
  %t2973 = getelementptr inbounds { i32, [43 x i8] }, ptr @.str.23, i32 0, i32 1
  %t2974 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2974, ptr %t2973)
  %t2975 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t2975)
  call i32 @putchar(i32 10)
  %t2976 = load i1, ptr %ck_len.owned2801
  br i1 %t2976, label %drop.local.body51, label %drop.local.end51
drop.local.body51:
  %t2977 = load ptr, ptr %ck_len.slot2801
  %t2978 = load i64, ptr %t2977
  call void @free(ptr %t2977)
  br label %drop.local.end51
drop.local.end51:
  %t2979 = load i1, ptr %a0.owned2179
  br i1 %t2979, label %drop.local.body52, label %drop.local.end52
drop.local.body52:
  %t2980 = load ptr, ptr %a0.slot2179
  %t2981 = load i64, ptr %t2980
  call void @free(ptr %t2980)
  br label %drop.local.end52
drop.local.end52:
  %t2982 = load i1, ptr %ops.owned1574
  br i1 %t2982, label %drop.local.body53, label %drop.local.end53
drop.local.body53:
  %t2983 = load ptr, ptr %ops.slot1574
  %t2984 = load i64, ptr %t2983
  call void @free(ptr %t2983)
  br label %drop.local.end53
drop.local.end53:
  %t2985 = load i1, ptr %fill_len.owned916
  br i1 %t2985, label %drop.local.body54, label %drop.local.end54
drop.local.body54:
  %t2986 = load ptr, ptr %fill_len.slot916
  %t2987 = load i64, ptr %t2986
  call void @free(ptr %t2986)
  br label %drop.local.end54
drop.local.end54:
  %t2988 = load i1, ptr %a1.owned2784
  br i1 %t2988, label %drop.local.body55, label %drop.local.end55
drop.local.body55:
  %t2989 = load ptr, ptr %a1.slot2784
  %t2990 = load i64, ptr %t2989
  call void @free(ptr %t2989)
  br label %drop.local.end55
drop.local.end55:
  %t2991 = load i1, ptr %fill_values.owned611
  br i1 %t2991, label %drop.local.body56, label %drop.local.end56
drop.local.body56:
  %t2992 = load ptr, ptr %fill_values.slot611
  %t2993 = load i64, ptr %t2992
  call void @free(ptr %t2992)
  br label %drop.local.end56
drop.local.end56:
  %t2994 = load i1, ptr %fill_keys.owned306
  br i1 %t2994, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t2995 = load ptr, ptr %fill_keys.slot306
  %t2996 = load i64, ptr %t2995
  call void @free(ptr %t2995)
  br label %drop.local.end57
drop.local.end57:
  %t2997 = load i1, ptr %d.owned1
  br i1 %t2997, label %drop.local.body58, label %drop.local.end58
drop.local.body58:
  %t2998 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2998)
  br label %drop.local.end58
drop.local.end58:
  ret i32 140
if.else48:
  br label %if.end48
if.end48:
  br label %if.end47
if.else47:
  %t2999 = load i32, ptr %op.slot2871
  %t3000 = icmp eq i32 %t2999, 3
  br i1 %t3000, label %if.then59, label %if.else59
if.then59:
  %t3001 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3002 = load ptr, ptr %a0.slot2179
  %t3003 = load i32, ptr %i.slot917
  %t3004 = load i64, ptr %t3002
  %t3005 = zext i32 %t3003 to i64
  %t3006 = icmp ult i64 %t3005, %t3004
  br i1 %t3006, label %bounds.ok61, label %bounds.fail61
bounds.fail61:
  %t3007 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.24, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3007)
  unreachable
bounds.ok61:
  %t3008 = getelementptr inbounds i8, ptr %t3002, i64 8
  %t3009 = mul i32 %t3003, 4
  %t3010 = getelementptr i8, ptr %t3008, i32 %t3009
  %t3011 = load i32, ptr %t3010
  %t3012 = call i1 @dictionary_contains$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3001, i32 %t3011)
  br i1 %t3012, label %or.short62, label %or.rhs62
or.short62:
  br label %or.end62
or.rhs62:
  %t3013 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3014 = load ptr, ptr %a0.slot2179
  %t3015 = load i32, ptr %i.slot917
  %t3016 = load i64, ptr %t3014
  %t3017 = zext i32 %t3015 to i64
  %t3018 = icmp ult i64 %t3017, %t3016
  br i1 %t3018, label %bounds.ok63, label %bounds.fail63
bounds.fail63:
  %t3019 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.25, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3019)
  unreachable
bounds.ok63:
  %t3020 = getelementptr inbounds i8, ptr %t3014, i64 8
  %t3021 = mul i32 %t3015, 4
  %t3022 = getelementptr i8, ptr %t3020, i32 %t3021
  %t3023 = load i32, ptr %t3022
  %t3024 = call i32 @dictionary_get_or$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3013, i32 %t3023, i32 -1)
  %t3025 = icmp ne i32 %t3024, -1
  br label %or.rhs.join62
or.rhs.join62:
  br label %or.end62
or.end62:
  %t3026 = phi i1 [ true, %or.short62 ], [ %t3025, %or.rhs.join62 ]
  br i1 %t3026, label %if.then60, label %if.else60
if.then60:
  %t3027 = getelementptr inbounds { i32, [47 x i8] }, ptr @.str.26, i32 0, i32 1
  %t3028 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3028, ptr %t3027)
  %t3029 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t3029)
  call i32 @putchar(i32 10)
  %t3030 = load i1, ptr %ck_len.owned2801
  br i1 %t3030, label %drop.local.body64, label %drop.local.end64
drop.local.body64:
  %t3031 = load ptr, ptr %ck_len.slot2801
  %t3032 = load i64, ptr %t3031
  call void @free(ptr %t3031)
  br label %drop.local.end64
drop.local.end64:
  %t3033 = load i1, ptr %a0.owned2179
  br i1 %t3033, label %drop.local.body65, label %drop.local.end65
drop.local.body65:
  %t3034 = load ptr, ptr %a0.slot2179
  %t3035 = load i64, ptr %t3034
  call void @free(ptr %t3034)
  br label %drop.local.end65
drop.local.end65:
  %t3036 = load i1, ptr %ops.owned1574
  br i1 %t3036, label %drop.local.body66, label %drop.local.end66
drop.local.body66:
  %t3037 = load ptr, ptr %ops.slot1574
  %t3038 = load i64, ptr %t3037
  call void @free(ptr %t3037)
  br label %drop.local.end66
drop.local.end66:
  %t3039 = load i1, ptr %fill_len.owned916
  br i1 %t3039, label %drop.local.body67, label %drop.local.end67
drop.local.body67:
  %t3040 = load ptr, ptr %fill_len.slot916
  %t3041 = load i64, ptr %t3040
  call void @free(ptr %t3040)
  br label %drop.local.end67
drop.local.end67:
  %t3042 = load i1, ptr %a1.owned2784
  br i1 %t3042, label %drop.local.body68, label %drop.local.end68
drop.local.body68:
  %t3043 = load ptr, ptr %a1.slot2784
  %t3044 = load i64, ptr %t3043
  call void @free(ptr %t3043)
  br label %drop.local.end68
drop.local.end68:
  %t3045 = load i1, ptr %fill_values.owned611
  br i1 %t3045, label %drop.local.body69, label %drop.local.end69
drop.local.body69:
  %t3046 = load ptr, ptr %fill_values.slot611
  %t3047 = load i64, ptr %t3046
  call void @free(ptr %t3046)
  br label %drop.local.end69
drop.local.end69:
  %t3048 = load i1, ptr %fill_keys.owned306
  br i1 %t3048, label %drop.local.body70, label %drop.local.end70
drop.local.body70:
  %t3049 = load ptr, ptr %fill_keys.slot306
  %t3050 = load i64, ptr %t3049
  call void @free(ptr %t3049)
  br label %drop.local.end70
drop.local.end70:
  %t3051 = load i1, ptr %d.owned1
  br i1 %t3051, label %drop.local.body71, label %drop.local.end71
drop.local.body71:
  %t3052 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3052)
  br label %drop.local.end71
drop.local.end71:
  ret i32 141
if.else60:
  br label %if.end60
if.end60:
  br label %if.end59
if.else59:
  %t3053 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3054 = call %dictionary$s.i32$s.i32$tag.flat_map @__noria_dictionary_clone$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3053)
  %copy.slot3055 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %copy.owned3055 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t3054, ptr %copy.slot3055
  store i1 true, ptr %copy.owned3055
  %t3056 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot3055
  %t3057 = load ptr, ptr %a0.slot2179
  %t3058 = load i32, ptr %i.slot917
  %t3059 = load i64, ptr %t3057
  %t3060 = zext i32 %t3058 to i64
  %t3061 = icmp ult i64 %t3060, %t3059
  br i1 %t3061, label %bounds.ok72, label %bounds.fail72
bounds.fail72:
  %t3062 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.27, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3062)
  unreachable
bounds.ok72:
  %t3063 = getelementptr inbounds i8, ptr %t3057, i64 8
  %t3064 = mul i32 %t3058, 4
  %t3065 = getelementptr i8, ptr %t3063, i32 %t3064
  %t3066 = load i32, ptr %t3065
  %t3067 = load ptr, ptr %a1.slot2784
  %t3068 = load i32, ptr %i.slot917
  %t3069 = load i64, ptr %t3067
  %t3070 = zext i32 %t3068 to i64
  %t3071 = icmp ult i64 %t3070, %t3069
  br i1 %t3071, label %bounds.ok73, label %bounds.fail73
bounds.fail73:
  %t3072 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.28, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3072)
  unreachable
bounds.ok73:
  %t3073 = getelementptr inbounds i8, ptr %t3067, i64 8
  %t3074 = mul i32 %t3068, 4
  %t3075 = getelementptr i8, ptr %t3073, i32 %t3074
  %t3076 = load i32, ptr %t3075
  %t3077 = add i32 %t3076, 1
  call void @dictionary_update$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3056, i32 %t3066, i32 %t3077)
  %t3078 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3079 = load ptr, ptr %a0.slot2179
  %t3080 = load i32, ptr %i.slot917
  %t3081 = load i64, ptr %t3079
  %t3082 = zext i32 %t3080 to i64
  %t3083 = icmp ult i64 %t3082, %t3081
  br i1 %t3083, label %bounds.ok75, label %bounds.fail75
bounds.fail75:
  %t3084 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.29, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3084)
  unreachable
bounds.ok75:
  %t3085 = getelementptr inbounds i8, ptr %t3079, i64 8
  %t3086 = mul i32 %t3080, 4
  %t3087 = getelementptr i8, ptr %t3085, i32 %t3086
  %t3088 = load i32, ptr %t3087
  %t3089 = call i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3078, i32 %t3088)
  %t3090 = load ptr, ptr %a1.slot2784
  %t3091 = load i32, ptr %i.slot917
  %t3092 = load i64, ptr %t3090
  %t3093 = zext i32 %t3091 to i64
  %t3094 = icmp ult i64 %t3093, %t3092
  br i1 %t3094, label %bounds.ok76, label %bounds.fail76
bounds.fail76:
  %t3095 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.30, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3095)
  unreachable
bounds.ok76:
  %t3096 = getelementptr inbounds i8, ptr %t3090, i64 8
  %t3097 = mul i32 %t3091, 4
  %t3098 = getelementptr i8, ptr %t3096, i32 %t3097
  %t3099 = load i32, ptr %t3098
  %t3100 = icmp ne i32 %t3089, %t3099
  br i1 %t3100, label %if.then74, label %if.else74
if.then74:
  %t3101 = getelementptr inbounds { i32, [50 x i8] }, ptr @.str.31, i32 0, i32 1
  %t3102 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3102, ptr %t3101)
  %t3103 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t3103)
  call i32 @putchar(i32 10)
  %t3104 = load i1, ptr %copy.owned3055
  br i1 %t3104, label %drop.local.body77, label %drop.local.end77
drop.local.body77:
  %t3105 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot3055
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3105)
  br label %drop.local.end77
drop.local.end77:
  %t3106 = load i1, ptr %ck_len.owned2801
  br i1 %t3106, label %drop.local.body78, label %drop.local.end78
drop.local.body78:
  %t3107 = load ptr, ptr %ck_len.slot2801
  %t3108 = load i64, ptr %t3107
  call void @free(ptr %t3107)
  br label %drop.local.end78
drop.local.end78:
  %t3109 = load i1, ptr %a0.owned2179
  br i1 %t3109, label %drop.local.body79, label %drop.local.end79
drop.local.body79:
  %t3110 = load ptr, ptr %a0.slot2179
  %t3111 = load i64, ptr %t3110
  call void @free(ptr %t3110)
  br label %drop.local.end79
drop.local.end79:
  %t3112 = load i1, ptr %ops.owned1574
  br i1 %t3112, label %drop.local.body80, label %drop.local.end80
drop.local.body80:
  %t3113 = load ptr, ptr %ops.slot1574
  %t3114 = load i64, ptr %t3113
  call void @free(ptr %t3113)
  br label %drop.local.end80
drop.local.end80:
  %t3115 = load i1, ptr %fill_len.owned916
  br i1 %t3115, label %drop.local.body81, label %drop.local.end81
drop.local.body81:
  %t3116 = load ptr, ptr %fill_len.slot916
  %t3117 = load i64, ptr %t3116
  call void @free(ptr %t3116)
  br label %drop.local.end81
drop.local.end81:
  %t3118 = load i1, ptr %a1.owned2784
  br i1 %t3118, label %drop.local.body82, label %drop.local.end82
drop.local.body82:
  %t3119 = load ptr, ptr %a1.slot2784
  %t3120 = load i64, ptr %t3119
  call void @free(ptr %t3119)
  br label %drop.local.end82
drop.local.end82:
  %t3121 = load i1, ptr %fill_values.owned611
  br i1 %t3121, label %drop.local.body83, label %drop.local.end83
drop.local.body83:
  %t3122 = load ptr, ptr %fill_values.slot611
  %t3123 = load i64, ptr %t3122
  call void @free(ptr %t3122)
  br label %drop.local.end83
drop.local.end83:
  %t3124 = load i1, ptr %fill_keys.owned306
  br i1 %t3124, label %drop.local.body84, label %drop.local.end84
drop.local.body84:
  %t3125 = load ptr, ptr %fill_keys.slot306
  %t3126 = load i64, ptr %t3125
  call void @free(ptr %t3125)
  br label %drop.local.end84
drop.local.end84:
  %t3127 = load i1, ptr %d.owned1
  br i1 %t3127, label %drop.local.body85, label %drop.local.end85
drop.local.body85:
  %t3128 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3128)
  br label %drop.local.end85
drop.local.end85:
  ret i32 150
if.else74:
  br label %if.end74
if.end74:
  %t3129 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot3055
  %t3130 = load ptr, ptr %a0.slot2179
  %t3131 = load i32, ptr %i.slot917
  %t3132 = load i64, ptr %t3130
  %t3133 = zext i32 %t3131 to i64
  %t3134 = icmp ult i64 %t3133, %t3132
  br i1 %t3134, label %bounds.ok87, label %bounds.fail87
bounds.fail87:
  %t3135 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3135)
  unreachable
bounds.ok87:
  %t3136 = getelementptr inbounds i8, ptr %t3130, i64 8
  %t3137 = mul i32 %t3131, 4
  %t3138 = getelementptr i8, ptr %t3136, i32 %t3137
  %t3139 = load i32, ptr %t3138
  %t3140 = call i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3129, i32 %t3139)
  %t3141 = load ptr, ptr %a1.slot2784
  %t3142 = load i32, ptr %i.slot917
  %t3143 = load i64, ptr %t3141
  %t3144 = zext i32 %t3142 to i64
  %t3145 = icmp ult i64 %t3144, %t3143
  br i1 %t3145, label %bounds.ok88, label %bounds.fail88
bounds.fail88:
  %t3146 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.33, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3146)
  unreachable
bounds.ok88:
  %t3147 = getelementptr inbounds i8, ptr %t3141, i64 8
  %t3148 = mul i32 %t3142, 4
  %t3149 = getelementptr i8, ptr %t3147, i32 %t3148
  %t3150 = load i32, ptr %t3149
  %t3151 = add i32 %t3150, 1
  %t3152 = icmp ne i32 %t3140, %t3151
  br i1 %t3152, label %if.then86, label %if.else86
if.then86:
  %t3153 = getelementptr inbounds { i32, [49 x i8] }, ptr @.str.34, i32 0, i32 1
  %t3154 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3154, ptr %t3153)
  %t3155 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t3155)
  call i32 @putchar(i32 10)
  %t3156 = load i1, ptr %copy.owned3055
  br i1 %t3156, label %drop.local.body89, label %drop.local.end89
drop.local.body89:
  %t3157 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot3055
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3157)
  br label %drop.local.end89
drop.local.end89:
  %t3158 = load i1, ptr %ck_len.owned2801
  br i1 %t3158, label %drop.local.body90, label %drop.local.end90
drop.local.body90:
  %t3159 = load ptr, ptr %ck_len.slot2801
  %t3160 = load i64, ptr %t3159
  call void @free(ptr %t3159)
  br label %drop.local.end90
drop.local.end90:
  %t3161 = load i1, ptr %a0.owned2179
  br i1 %t3161, label %drop.local.body91, label %drop.local.end91
drop.local.body91:
  %t3162 = load ptr, ptr %a0.slot2179
  %t3163 = load i64, ptr %t3162
  call void @free(ptr %t3162)
  br label %drop.local.end91
drop.local.end91:
  %t3164 = load i1, ptr %ops.owned1574
  br i1 %t3164, label %drop.local.body92, label %drop.local.end92
drop.local.body92:
  %t3165 = load ptr, ptr %ops.slot1574
  %t3166 = load i64, ptr %t3165
  call void @free(ptr %t3165)
  br label %drop.local.end92
drop.local.end92:
  %t3167 = load i1, ptr %fill_len.owned916
  br i1 %t3167, label %drop.local.body93, label %drop.local.end93
drop.local.body93:
  %t3168 = load ptr, ptr %fill_len.slot916
  %t3169 = load i64, ptr %t3168
  call void @free(ptr %t3168)
  br label %drop.local.end93
drop.local.end93:
  %t3170 = load i1, ptr %a1.owned2784
  br i1 %t3170, label %drop.local.body94, label %drop.local.end94
drop.local.body94:
  %t3171 = load ptr, ptr %a1.slot2784
  %t3172 = load i64, ptr %t3171
  call void @free(ptr %t3171)
  br label %drop.local.end94
drop.local.end94:
  %t3173 = load i1, ptr %fill_values.owned611
  br i1 %t3173, label %drop.local.body95, label %drop.local.end95
drop.local.body95:
  %t3174 = load ptr, ptr %fill_values.slot611
  %t3175 = load i64, ptr %t3174
  call void @free(ptr %t3174)
  br label %drop.local.end95
drop.local.end95:
  %t3176 = load i1, ptr %fill_keys.owned306
  br i1 %t3176, label %drop.local.body96, label %drop.local.end96
drop.local.body96:
  %t3177 = load ptr, ptr %fill_keys.slot306
  %t3178 = load i64, ptr %t3177
  call void @free(ptr %t3177)
  br label %drop.local.end96
drop.local.end96:
  %t3179 = load i1, ptr %d.owned1
  br i1 %t3179, label %drop.local.body97, label %drop.local.end97
drop.local.body97:
  %t3180 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3180)
  br label %drop.local.end97
drop.local.end97:
  ret i32 151
if.else86:
  br label %if.end86
if.end86:
  %t3181 = load i1, ptr %copy.owned3055
  br i1 %t3181, label %drop.local.body98, label %drop.local.end98
drop.local.body98:
  %t3182 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %copy.slot3055
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3182)
  br label %drop.local.end98
drop.local.end98:
  br label %if.end59
if.end59:
  br label %if.end47
if.end47:
  br label %if.end35
if.end35:
  br label %if.end32
if.end32:
  %t3183 = load i32, ptr %i.slot917
  %t3184 = add i32 %t3183, 1
  store i32 %t3184, ptr %i.slot917
  br label %while.cond16
while.end16:
  %t3185 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3186 = call i32 @dictionary_len$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3185)
  %t3187 = load ptr, ptr %ck_len.slot2801
  %t3188 = load i32, ptr %ck.slot2802
  %t3189 = load i64, ptr %t3187
  %t3190 = zext i32 %t3188 to i64
  %t3191 = icmp ult i64 %t3190, %t3189
  br i1 %t3191, label %bounds.ok100, label %bounds.fail100
bounds.fail100:
  %t3192 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3192)
  unreachable
bounds.ok100:
  %t3193 = getelementptr inbounds i8, ptr %t3187, i64 8
  %t3194 = mul i32 %t3188, 4
  %t3195 = getelementptr i8, ptr %t3193, i32 %t3194
  %t3196 = load i32, ptr %t3195
  %t3197 = icmp ne i32 %t3186, %t3196
  br i1 %t3197, label %if.then99, label %if.else99
if.then99:
  %t3198 = getelementptr inbounds { i32, [39 x i8] }, ptr @.str.36, i32 0, i32 1
  %t3199 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3199, ptr %t3198)
  call i32 @putchar(i32 10)
  %t3200 = load i1, ptr %ck_len.owned2801
  br i1 %t3200, label %drop.local.body101, label %drop.local.end101
drop.local.body101:
  %t3201 = load ptr, ptr %ck_len.slot2801
  %t3202 = load i64, ptr %t3201
  call void @free(ptr %t3201)
  br label %drop.local.end101
drop.local.end101:
  %t3203 = load i1, ptr %a0.owned2179
  br i1 %t3203, label %drop.local.body102, label %drop.local.end102
drop.local.body102:
  %t3204 = load ptr, ptr %a0.slot2179
  %t3205 = load i64, ptr %t3204
  call void @free(ptr %t3204)
  br label %drop.local.end102
drop.local.end102:
  %t3206 = load i1, ptr %ops.owned1574
  br i1 %t3206, label %drop.local.body103, label %drop.local.end103
drop.local.body103:
  %t3207 = load ptr, ptr %ops.slot1574
  %t3208 = load i64, ptr %t3207
  call void @free(ptr %t3207)
  br label %drop.local.end103
drop.local.end103:
  %t3209 = load i1, ptr %fill_len.owned916
  br i1 %t3209, label %drop.local.body104, label %drop.local.end104
drop.local.body104:
  %t3210 = load ptr, ptr %fill_len.slot916
  %t3211 = load i64, ptr %t3210
  call void @free(ptr %t3210)
  br label %drop.local.end104
drop.local.end104:
  %t3212 = load i1, ptr %a1.owned2784
  br i1 %t3212, label %drop.local.body105, label %drop.local.end105
drop.local.body105:
  %t3213 = load ptr, ptr %a1.slot2784
  %t3214 = load i64, ptr %t3213
  call void @free(ptr %t3213)
  br label %drop.local.end105
drop.local.end105:
  %t3215 = load i1, ptr %fill_values.owned611
  br i1 %t3215, label %drop.local.body106, label %drop.local.end106
drop.local.body106:
  %t3216 = load ptr, ptr %fill_values.slot611
  %t3217 = load i64, ptr %t3216
  call void @free(ptr %t3216)
  br label %drop.local.end106
drop.local.end106:
  %t3218 = load i1, ptr %fill_keys.owned306
  br i1 %t3218, label %drop.local.body107, label %drop.local.end107
drop.local.body107:
  %t3219 = load ptr, ptr %fill_keys.slot306
  %t3220 = load i64, ptr %t3219
  call void @free(ptr %t3219)
  br label %drop.local.end107
drop.local.end107:
  %t3221 = load i1, ptr %d.owned1
  br i1 %t3221, label %drop.local.body108, label %drop.local.end108
drop.local.body108:
  %t3222 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3222)
  br label %drop.local.end108
drop.local.end108:
  ret i32 160
if.else99:
  br label %if.end99
if.end99:
  %t3223 = call ptr @malloc(i64 276)
  %t3224 = icmp ne ptr %t3223, null
  br i1 %t3224, label %alloc.ok109, label %alloc.fail109
alloc.fail109:
  %t3225 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3225)
  unreachable
alloc.ok109:
  store i64 67, ptr %t3223
  %t3226 = getelementptr inbounds i8, ptr %t3223, i64 8
  %t3227 = mul i32 0, 4
  %t3228 = getelementptr i8, ptr %t3226, i32 %t3227
  store i32 3, ptr %t3228
  %t3229 = mul i32 1, 4
  %t3230 = getelementptr i8, ptr %t3226, i32 %t3229
  store i32 9, ptr %t3230
  %t3231 = mul i32 2, 4
  %t3232 = getelementptr i8, ptr %t3226, i32 %t3231
  store i32 13, ptr %t3232
  %t3233 = mul i32 3, 4
  %t3234 = getelementptr i8, ptr %t3226, i32 %t3233
  store i32 18, ptr %t3234
  %t3235 = mul i32 4, 4
  %t3236 = getelementptr i8, ptr %t3226, i32 %t3235
  store i32 21, ptr %t3236
  %t3237 = mul i32 5, 4
  %t3238 = getelementptr i8, ptr %t3226, i32 %t3237
  store i32 27, ptr %t3238
  %t3239 = mul i32 6, 4
  %t3240 = getelementptr i8, ptr %t3226, i32 %t3239
  store i32 37, ptr %t3240
  %t3241 = mul i32 7, 4
  %t3242 = getelementptr i8, ptr %t3226, i32 %t3241
  store i32 50, ptr %t3242
  %t3243 = mul i32 8, 4
  %t3244 = getelementptr i8, ptr %t3226, i32 %t3243
  store i32 54, ptr %t3244
  %t3245 = mul i32 9, 4
  %t3246 = getelementptr i8, ptr %t3226, i32 %t3245
  store i32 68, ptr %t3246
  %t3247 = mul i32 10, 4
  %t3248 = getelementptr i8, ptr %t3226, i32 %t3247
  store i32 85, ptr %t3248
  %t3249 = mul i32 11, 4
  %t3250 = getelementptr i8, ptr %t3226, i32 %t3249
  store i32 93, ptr %t3250
  %t3251 = mul i32 12, 4
  %t3252 = getelementptr i8, ptr %t3226, i32 %t3251
  store i32 101, ptr %t3252
  %t3253 = mul i32 13, 4
  %t3254 = getelementptr i8, ptr %t3226, i32 %t3253
  store i32 105, ptr %t3254
  %t3255 = mul i32 14, 4
  %t3256 = getelementptr i8, ptr %t3226, i32 %t3255
  store i32 109, ptr %t3256
  %t3257 = mul i32 15, 4
  %t3258 = getelementptr i8, ptr %t3226, i32 %t3257
  store i32 122, ptr %t3258
  %t3259 = mul i32 16, 4
  %t3260 = getelementptr i8, ptr %t3226, i32 %t3259
  store i32 129, ptr %t3260
  %t3261 = mul i32 17, 4
  %t3262 = getelementptr i8, ptr %t3226, i32 %t3261
  store i32 140, ptr %t3262
  %t3263 = mul i32 18, 4
  %t3264 = getelementptr i8, ptr %t3226, i32 %t3263
  store i32 143, ptr %t3264
  %t3265 = mul i32 19, 4
  %t3266 = getelementptr i8, ptr %t3226, i32 %t3265
  store i32 148, ptr %t3266
  %t3267 = mul i32 20, 4
  %t3268 = getelementptr i8, ptr %t3226, i32 %t3267
  store i32 157, ptr %t3268
  %t3269 = mul i32 21, 4
  %t3270 = getelementptr i8, ptr %t3226, i32 %t3269
  store i32 164, ptr %t3270
  %t3271 = mul i32 22, 4
  %t3272 = getelementptr i8, ptr %t3226, i32 %t3271
  store i32 166, ptr %t3272
  %t3273 = mul i32 23, 4
  %t3274 = getelementptr i8, ptr %t3226, i32 %t3273
  store i32 172, ptr %t3274
  %t3275 = mul i32 24, 4
  %t3276 = getelementptr i8, ptr %t3226, i32 %t3275
  store i32 173, ptr %t3276
  %t3277 = mul i32 25, 4
  %t3278 = getelementptr i8, ptr %t3226, i32 %t3277
  store i32 174, ptr %t3278
  %t3279 = mul i32 26, 4
  %t3280 = getelementptr i8, ptr %t3226, i32 %t3279
  store i32 186, ptr %t3280
  %t3281 = mul i32 27, 4
  %t3282 = getelementptr i8, ptr %t3226, i32 %t3281
  store i32 195, ptr %t3282
  %t3283 = mul i32 28, 4
  %t3284 = getelementptr i8, ptr %t3226, i32 %t3283
  store i32 198, ptr %t3284
  %t3285 = mul i32 29, 4
  %t3286 = getelementptr i8, ptr %t3226, i32 %t3285
  store i32 200, ptr %t3286
  %t3287 = mul i32 30, 4
  %t3288 = getelementptr i8, ptr %t3226, i32 %t3287
  store i32 203, ptr %t3288
  %t3289 = mul i32 31, 4
  %t3290 = getelementptr i8, ptr %t3226, i32 %t3289
  store i32 204, ptr %t3290
  %t3291 = mul i32 32, 4
  %t3292 = getelementptr i8, ptr %t3226, i32 %t3291
  store i32 206, ptr %t3292
  %t3293 = mul i32 33, 4
  %t3294 = getelementptr i8, ptr %t3226, i32 %t3293
  store i32 217, ptr %t3294
  %t3295 = mul i32 34, 4
  %t3296 = getelementptr i8, ptr %t3226, i32 %t3295
  store i32 220, ptr %t3296
  %t3297 = mul i32 35, 4
  %t3298 = getelementptr i8, ptr %t3226, i32 %t3297
  store i32 221, ptr %t3298
  %t3299 = mul i32 36, 4
  %t3300 = getelementptr i8, ptr %t3226, i32 %t3299
  store i32 222, ptr %t3300
  %t3301 = mul i32 37, 4
  %t3302 = getelementptr i8, ptr %t3226, i32 %t3301
  store i32 223, ptr %t3302
  %t3303 = mul i32 38, 4
  %t3304 = getelementptr i8, ptr %t3226, i32 %t3303
  store i32 230, ptr %t3304
  %t3305 = mul i32 39, 4
  %t3306 = getelementptr i8, ptr %t3226, i32 %t3305
  store i32 232, ptr %t3306
  %t3307 = mul i32 40, 4
  %t3308 = getelementptr i8, ptr %t3226, i32 %t3307
  store i32 238, ptr %t3308
  %t3309 = mul i32 41, 4
  %t3310 = getelementptr i8, ptr %t3226, i32 %t3309
  store i32 243, ptr %t3310
  %t3311 = mul i32 42, 4
  %t3312 = getelementptr i8, ptr %t3226, i32 %t3311
  store i32 245, ptr %t3312
  %t3313 = mul i32 43, 4
  %t3314 = getelementptr i8, ptr %t3226, i32 %t3313
  store i32 252, ptr %t3314
  %t3315 = mul i32 44, 4
  %t3316 = getelementptr i8, ptr %t3226, i32 %t3315
  store i32 255, ptr %t3316
  %t3317 = mul i32 45, 4
  %t3318 = getelementptr i8, ptr %t3226, i32 %t3317
  store i32 296, ptr %t3318
  %t3319 = mul i32 46, 4
  %t3320 = getelementptr i8, ptr %t3226, i32 %t3319
  store i32 297, ptr %t3320
  %t3321 = mul i32 47, 4
  %t3322 = getelementptr i8, ptr %t3226, i32 %t3321
  store i32 298, ptr %t3322
  %t3323 = mul i32 48, 4
  %t3324 = getelementptr i8, ptr %t3226, i32 %t3323
  store i32 312, ptr %t3324
  %t3325 = mul i32 49, 4
  %t3326 = getelementptr i8, ptr %t3226, i32 %t3325
  store i32 314, ptr %t3326
  %t3327 = mul i32 50, 4
  %t3328 = getelementptr i8, ptr %t3226, i32 %t3327
  store i32 320, ptr %t3328
  %t3329 = mul i32 51, 4
  %t3330 = getelementptr i8, ptr %t3226, i32 %t3329
  store i32 328, ptr %t3330
  %t3331 = mul i32 52, 4
  %t3332 = getelementptr i8, ptr %t3226, i32 %t3331
  store i32 332, ptr %t3332
  %t3333 = mul i32 53, 4
  %t3334 = getelementptr i8, ptr %t3226, i32 %t3333
  store i32 336, ptr %t3334
  %t3335 = mul i32 54, 4
  %t3336 = getelementptr i8, ptr %t3226, i32 %t3335
  store i32 347, ptr %t3336
  %t3337 = mul i32 55, 4
  %t3338 = getelementptr i8, ptr %t3226, i32 %t3337
  store i32 351, ptr %t3338
  %t3339 = mul i32 56, 4
  %t3340 = getelementptr i8, ptr %t3226, i32 %t3339
  store i32 352, ptr %t3340
  %t3341 = mul i32 57, 4
  %t3342 = getelementptr i8, ptr %t3226, i32 %t3341
  store i32 356, ptr %t3342
  %t3343 = mul i32 58, 4
  %t3344 = getelementptr i8, ptr %t3226, i32 %t3343
  store i32 360, ptr %t3344
  %t3345 = mul i32 59, 4
  %t3346 = getelementptr i8, ptr %t3226, i32 %t3345
  store i32 361, ptr %t3346
  %t3347 = mul i32 60, 4
  %t3348 = getelementptr i8, ptr %t3226, i32 %t3347
  store i32 364, ptr %t3348
  %t3349 = mul i32 61, 4
  %t3350 = getelementptr i8, ptr %t3226, i32 %t3349
  store i32 367, ptr %t3350
  %t3351 = mul i32 62, 4
  %t3352 = getelementptr i8, ptr %t3226, i32 %t3351
  store i32 375, ptr %t3352
  %t3353 = mul i32 63, 4
  %t3354 = getelementptr i8, ptr %t3226, i32 %t3353
  store i32 381, ptr %t3354
  %t3355 = mul i32 64, 4
  %t3356 = getelementptr i8, ptr %t3226, i32 %t3355
  store i32 384, ptr %t3356
  %t3357 = mul i32 65, 4
  %t3358 = getelementptr i8, ptr %t3226, i32 %t3357
  store i32 387, ptr %t3358
  %t3359 = mul i32 66, 4
  %t3360 = getelementptr i8, ptr %t3226, i32 %t3359
  store i32 393, ptr %t3360
  %final_keys.slot3361 = alloca ptr
  %final_keys.owned3361 = alloca i1
  store ptr %t3223, ptr %final_keys.slot3361
  store i1 true, ptr %final_keys.owned3361
  %t3362 = call ptr @malloc(i64 276)
  %t3363 = icmp ne ptr %t3362, null
  br i1 %t3363, label %alloc.ok110, label %alloc.fail110
alloc.fail110:
  %t3364 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.38, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3364)
  unreachable
alloc.ok110:
  store i64 67, ptr %t3362
  %t3365 = getelementptr inbounds i8, ptr %t3362, i64 8
  %t3366 = mul i32 0, 4
  %t3367 = getelementptr i8, ptr %t3365, i32 %t3366
  store i32 14, ptr %t3367
  %t3368 = mul i32 1, 4
  %t3369 = getelementptr i8, ptr %t3365, i32 %t3368
  store i32 173, ptr %t3369
  %t3370 = mul i32 2, 4
  %t3371 = getelementptr i8, ptr %t3365, i32 %t3370
  store i32 477, ptr %t3371
  %t3372 = mul i32 3, 4
  %t3373 = getelementptr i8, ptr %t3365, i32 %t3372
  store i32 62, ptr %t3373
  %t3374 = mul i32 4, 4
  %t3375 = getelementptr i8, ptr %t3365, i32 %t3374
  store i32 22, ptr %t3375
  %t3376 = mul i32 5, 4
  %t3377 = getelementptr i8, ptr %t3365, i32 %t3376
  store i32 218, ptr %t3377
  %t3378 = mul i32 6, 4
  %t3379 = getelementptr i8, ptr %t3365, i32 %t3378
  store i32 405, ptr %t3379
  %t3380 = mul i32 7, 4
  %t3381 = getelementptr i8, ptr %t3365, i32 %t3380
  store i32 314, ptr %t3381
  %t3382 = mul i32 8, 4
  %t3383 = getelementptr i8, ptr %t3365, i32 %t3382
  store i32 234, ptr %t3383
  %t3384 = mul i32 9, 4
  %t3385 = getelementptr i8, ptr %t3365, i32 %t3384
  store i32 453, ptr %t3385
  %t3386 = mul i32 10, 4
  %t3387 = getelementptr i8, ptr %t3365, i32 %t3386
  store i32 296, ptr %t3387
  %t3388 = mul i32 11, 4
  %t3389 = getelementptr i8, ptr %t3365, i32 %t3388
  store i32 277, ptr %t3389
  %t3390 = mul i32 12, 4
  %t3391 = getelementptr i8, ptr %t3365, i32 %t3390
  store i32 356, ptr %t3391
  %t3392 = mul i32 13, 4
  %t3393 = getelementptr i8, ptr %t3365, i32 %t3392
  store i32 318, ptr %t3393
  %t3394 = mul i32 14, 4
  %t3395 = getelementptr i8, ptr %t3365, i32 %t3394
  store i32 191, ptr %t3395
  %t3396 = mul i32 15, 4
  %t3397 = getelementptr i8, ptr %t3365, i32 %t3396
  store i32 492, ptr %t3397
  %t3398 = mul i32 16, 4
  %t3399 = getelementptr i8, ptr %t3365, i32 %t3398
  store i32 278, ptr %t3399
  %t3400 = mul i32 17, 4
  %t3401 = getelementptr i8, ptr %t3365, i32 %t3400
  store i32 3, ptr %t3401
  %t3402 = mul i32 18, 4
  %t3403 = getelementptr i8, ptr %t3365, i32 %t3402
  store i32 90, ptr %t3403
  %t3404 = mul i32 19, 4
  %t3405 = getelementptr i8, ptr %t3365, i32 %t3404
  store i32 266, ptr %t3405
  %t3406 = mul i32 20, 4
  %t3407 = getelementptr i8, ptr %t3365, i32 %t3406
  store i32 279, ptr %t3407
  %t3408 = mul i32 21, 4
  %t3409 = getelementptr i8, ptr %t3365, i32 %t3408
  store i32 10, ptr %t3409
  %t3410 = mul i32 22, 4
  %t3411 = getelementptr i8, ptr %t3365, i32 %t3410
  store i32 445, ptr %t3411
  %t3412 = mul i32 23, 4
  %t3413 = getelementptr i8, ptr %t3365, i32 %t3412
  store i32 366, ptr %t3413
  %t3414 = mul i32 24, 4
  %t3415 = getelementptr i8, ptr %t3365, i32 %t3414
  store i32 285, ptr %t3415
  %t3416 = mul i32 25, 4
  %t3417 = getelementptr i8, ptr %t3365, i32 %t3416
  store i32 234, ptr %t3417
  %t3418 = mul i32 26, 4
  %t3419 = getelementptr i8, ptr %t3365, i32 %t3418
  store i32 483, ptr %t3419
  %t3420 = mul i32 27, 4
  %t3421 = getelementptr i8, ptr %t3365, i32 %t3420
  store i32 227, ptr %t3421
  %t3422 = mul i32 28, 4
  %t3423 = getelementptr i8, ptr %t3365, i32 %t3422
  store i32 120, ptr %t3423
  %t3424 = mul i32 29, 4
  %t3425 = getelementptr i8, ptr %t3365, i32 %t3424
  store i32 11, ptr %t3425
  %t3426 = mul i32 30, 4
  %t3427 = getelementptr i8, ptr %t3365, i32 %t3426
  store i32 124, ptr %t3427
  %t3428 = mul i32 31, 4
  %t3429 = getelementptr i8, ptr %t3365, i32 %t3428
  store i32 118, ptr %t3429
  %t3430 = mul i32 32, 4
  %t3431 = getelementptr i8, ptr %t3365, i32 %t3430
  store i32 34, ptr %t3431
  %t3432 = mul i32 33, 4
  %t3433 = getelementptr i8, ptr %t3365, i32 %t3432
  store i32 222, ptr %t3433
  %t3434 = mul i32 34, 4
  %t3435 = getelementptr i8, ptr %t3365, i32 %t3434
  store i32 311, ptr %t3435
  %t3436 = mul i32 35, 4
  %t3437 = getelementptr i8, ptr %t3365, i32 %t3436
  store i32 159, ptr %t3437
  %t3438 = mul i32 36, 4
  %t3439 = getelementptr i8, ptr %t3365, i32 %t3438
  store i32 87, ptr %t3439
  %t3440 = mul i32 37, 4
  %t3441 = getelementptr i8, ptr %t3365, i32 %t3440
  store i32 200, ptr %t3441
  %t3442 = mul i32 38, 4
  %t3443 = getelementptr i8, ptr %t3365, i32 %t3442
  store i32 296, ptr %t3443
  %t3444 = mul i32 39, 4
  %t3445 = getelementptr i8, ptr %t3365, i32 %t3444
  store i32 481, ptr %t3445
  %t3446 = mul i32 40, 4
  %t3447 = getelementptr i8, ptr %t3365, i32 %t3446
  store i32 273, ptr %t3447
  %t3448 = mul i32 41, 4
  %t3449 = getelementptr i8, ptr %t3365, i32 %t3448
  store i32 389, ptr %t3449
  %t3450 = mul i32 42, 4
  %t3451 = getelementptr i8, ptr %t3365, i32 %t3450
  store i32 437, ptr %t3451
  %t3452 = mul i32 43, 4
  %t3453 = getelementptr i8, ptr %t3365, i32 %t3452
  store i32 349, ptr %t3453
  %t3454 = mul i32 44, 4
  %t3455 = getelementptr i8, ptr %t3365, i32 %t3454
  store i32 86, ptr %t3455
  %t3456 = mul i32 45, 4
  %t3457 = getelementptr i8, ptr %t3365, i32 %t3456
  store i32 189, ptr %t3457
  %t3458 = mul i32 46, 4
  %t3459 = getelementptr i8, ptr %t3365, i32 %t3458
  store i32 470, ptr %t3459
  %t3460 = mul i32 47, 4
  %t3461 = getelementptr i8, ptr %t3365, i32 %t3460
  store i32 161, ptr %t3461
  %t3462 = mul i32 48, 4
  %t3463 = getelementptr i8, ptr %t3365, i32 %t3462
  store i32 470, ptr %t3463
  %t3464 = mul i32 49, 4
  %t3465 = getelementptr i8, ptr %t3365, i32 %t3464
  store i32 182, ptr %t3465
  %t3466 = mul i32 50, 4
  %t3467 = getelementptr i8, ptr %t3365, i32 %t3466
  store i32 50, ptr %t3467
  %t3468 = mul i32 51, 4
  %t3469 = getelementptr i8, ptr %t3365, i32 %t3468
  store i32 311, ptr %t3469
  %t3470 = mul i32 52, 4
  %t3471 = getelementptr i8, ptr %t3365, i32 %t3470
  store i32 340, ptr %t3471
  %t3472 = mul i32 53, 4
  %t3473 = getelementptr i8, ptr %t3365, i32 %t3472
  store i32 195, ptr %t3473
  %t3474 = mul i32 54, 4
  %t3475 = getelementptr i8, ptr %t3365, i32 %t3474
  store i32 324, ptr %t3475
  %t3476 = mul i32 55, 4
  %t3477 = getelementptr i8, ptr %t3365, i32 %t3476
  store i32 158, ptr %t3477
  %t3478 = mul i32 56, 4
  %t3479 = getelementptr i8, ptr %t3365, i32 %t3478
  store i32 113, ptr %t3479
  %t3480 = mul i32 57, 4
  %t3481 = getelementptr i8, ptr %t3365, i32 %t3480
  store i32 182, ptr %t3481
  %t3482 = mul i32 58, 4
  %t3483 = getelementptr i8, ptr %t3365, i32 %t3482
  store i32 101, ptr %t3483
  %t3484 = mul i32 59, 4
  %t3485 = getelementptr i8, ptr %t3365, i32 %t3484
  store i32 227, ptr %t3485
  %t3486 = mul i32 60, 4
  %t3487 = getelementptr i8, ptr %t3365, i32 %t3486
  store i32 343, ptr %t3487
  %t3488 = mul i32 61, 4
  %t3489 = getelementptr i8, ptr %t3365, i32 %t3488
  store i32 233, ptr %t3489
  %t3490 = mul i32 62, 4
  %t3491 = getelementptr i8, ptr %t3365, i32 %t3490
  store i32 233, ptr %t3491
  %t3492 = mul i32 63, 4
  %t3493 = getelementptr i8, ptr %t3365, i32 %t3492
  store i32 125, ptr %t3493
  %t3494 = mul i32 64, 4
  %t3495 = getelementptr i8, ptr %t3365, i32 %t3494
  store i32 69, ptr %t3495
  %t3496 = mul i32 65, 4
  %t3497 = getelementptr i8, ptr %t3365, i32 %t3496
  store i32 211, ptr %t3497
  %t3498 = mul i32 66, 4
  %t3499 = getelementptr i8, ptr %t3365, i32 %t3498
  store i32 454, ptr %t3499
  %final_values.slot3500 = alloca ptr
  %final_values.owned3500 = alloca i1
  store ptr %t3362, ptr %final_values.slot3500
  store i1 true, ptr %final_values.owned3500
  store i32 0, ptr %i.slot917
  br label %while.cond111
while.cond111:
  %t3501 = load i32, ptr %i.slot917
  %t3502 = icmp slt i32 %t3501, 67
  br i1 %t3502, label %while.body111, label %while.end111
while.body111:
  %t3503 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  %t3504 = load ptr, ptr %final_keys.slot3361
  %t3505 = load i32, ptr %i.slot917
  %t3506 = load i64, ptr %t3504
  %t3507 = zext i32 %t3505 to i64
  %t3508 = icmp ult i64 %t3507, %t3506
  br i1 %t3508, label %bounds.ok113, label %bounds.fail113
bounds.fail113:
  %t3509 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3509)
  unreachable
bounds.ok113:
  %t3510 = getelementptr inbounds i8, ptr %t3504, i64 8
  %t3511 = mul i32 %t3505, 4
  %t3512 = getelementptr i8, ptr %t3510, i32 %t3511
  %t3513 = load i32, ptr %t3512
  %t3514 = call i32 @dictionary_get$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3503, i32 %t3513)
  %t3515 = load ptr, ptr %final_values.slot3500
  %t3516 = load i32, ptr %i.slot917
  %t3517 = load i64, ptr %t3515
  %t3518 = zext i32 %t3516 to i64
  %t3519 = icmp ult i64 %t3518, %t3517
  br i1 %t3519, label %bounds.ok114, label %bounds.fail114
bounds.fail114:
  %t3520 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.40, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t3520)
  unreachable
bounds.ok114:
  %t3521 = getelementptr inbounds i8, ptr %t3515, i64 8
  %t3522 = mul i32 %t3516, 4
  %t3523 = getelementptr i8, ptr %t3521, i32 %t3522
  %t3524 = load i32, ptr %t3523
  %t3525 = icmp ne i32 %t3514, %t3524
  br i1 %t3525, label %if.then112, label %if.else112
if.then112:
  %t3526 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.41, i32 0, i32 1
  %t3527 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t3527, ptr %t3526)
  %t3528 = load i32, ptr %i.slot917
  call void @noria_print_int(i32 %t3528)
  call i32 @putchar(i32 10)
  %t3529 = load i1, ptr %final_values.owned3500
  br i1 %t3529, label %drop.local.body115, label %drop.local.end115
drop.local.body115:
  %t3530 = load ptr, ptr %final_values.slot3500
  %t3531 = load i64, ptr %t3530
  call void @free(ptr %t3530)
  br label %drop.local.end115
drop.local.end115:
  %t3532 = load i1, ptr %final_keys.owned3361
  br i1 %t3532, label %drop.local.body116, label %drop.local.end116
drop.local.body116:
  %t3533 = load ptr, ptr %final_keys.slot3361
  %t3534 = load i64, ptr %t3533
  call void @free(ptr %t3533)
  br label %drop.local.end116
drop.local.end116:
  %t3535 = load i1, ptr %ck_len.owned2801
  br i1 %t3535, label %drop.local.body117, label %drop.local.end117
drop.local.body117:
  %t3536 = load ptr, ptr %ck_len.slot2801
  %t3537 = load i64, ptr %t3536
  call void @free(ptr %t3536)
  br label %drop.local.end117
drop.local.end117:
  %t3538 = load i1, ptr %a0.owned2179
  br i1 %t3538, label %drop.local.body118, label %drop.local.end118
drop.local.body118:
  %t3539 = load ptr, ptr %a0.slot2179
  %t3540 = load i64, ptr %t3539
  call void @free(ptr %t3539)
  br label %drop.local.end118
drop.local.end118:
  %t3541 = load i1, ptr %ops.owned1574
  br i1 %t3541, label %drop.local.body119, label %drop.local.end119
drop.local.body119:
  %t3542 = load ptr, ptr %ops.slot1574
  %t3543 = load i64, ptr %t3542
  call void @free(ptr %t3542)
  br label %drop.local.end119
drop.local.end119:
  %t3544 = load i1, ptr %fill_len.owned916
  br i1 %t3544, label %drop.local.body120, label %drop.local.end120
drop.local.body120:
  %t3545 = load ptr, ptr %fill_len.slot916
  %t3546 = load i64, ptr %t3545
  call void @free(ptr %t3545)
  br label %drop.local.end120
drop.local.end120:
  %t3547 = load i1, ptr %a1.owned2784
  br i1 %t3547, label %drop.local.body121, label %drop.local.end121
drop.local.body121:
  %t3548 = load ptr, ptr %a1.slot2784
  %t3549 = load i64, ptr %t3548
  call void @free(ptr %t3548)
  br label %drop.local.end121
drop.local.end121:
  %t3550 = load i1, ptr %fill_values.owned611
  br i1 %t3550, label %drop.local.body122, label %drop.local.end122
drop.local.body122:
  %t3551 = load ptr, ptr %fill_values.slot611
  %t3552 = load i64, ptr %t3551
  call void @free(ptr %t3551)
  br label %drop.local.end122
drop.local.end122:
  %t3553 = load i1, ptr %fill_keys.owned306
  br i1 %t3553, label %drop.local.body123, label %drop.local.end123
drop.local.body123:
  %t3554 = load ptr, ptr %fill_keys.slot306
  %t3555 = load i64, ptr %t3554
  call void @free(ptr %t3554)
  br label %drop.local.end123
drop.local.end123:
  %t3556 = load i1, ptr %d.owned1
  br i1 %t3556, label %drop.local.body124, label %drop.local.end124
drop.local.body124:
  %t3557 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3557)
  br label %drop.local.end124
drop.local.end124:
  ret i32 161
if.else112:
  br label %if.end112
if.end112:
  %t3558 = load i32, ptr %i.slot917
  %t3559 = add i32 %t3558, 1
  store i32 %t3559, ptr %i.slot917
  br label %while.cond111
while.end111:
  %t3560 = load i1, ptr %final_values.owned3500
  br i1 %t3560, label %drop.local.body125, label %drop.local.end125
drop.local.body125:
  %t3561 = load ptr, ptr %final_values.slot3500
  %t3562 = load i64, ptr %t3561
  call void @free(ptr %t3561)
  br label %drop.local.end125
drop.local.end125:
  %t3563 = load i1, ptr %final_keys.owned3361
  br i1 %t3563, label %drop.local.body126, label %drop.local.end126
drop.local.body126:
  %t3564 = load ptr, ptr %final_keys.slot3361
  %t3565 = load i64, ptr %t3564
  call void @free(ptr %t3564)
  br label %drop.local.end126
drop.local.end126:
  %t3566 = load i1, ptr %ck_len.owned2801
  br i1 %t3566, label %drop.local.body127, label %drop.local.end127
drop.local.body127:
  %t3567 = load ptr, ptr %ck_len.slot2801
  %t3568 = load i64, ptr %t3567
  call void @free(ptr %t3567)
  br label %drop.local.end127
drop.local.end127:
  %t3569 = load i1, ptr %a0.owned2179
  br i1 %t3569, label %drop.local.body128, label %drop.local.end128
drop.local.body128:
  %t3570 = load ptr, ptr %a0.slot2179
  %t3571 = load i64, ptr %t3570
  call void @free(ptr %t3570)
  br label %drop.local.end128
drop.local.end128:
  %t3572 = load i1, ptr %ops.owned1574
  br i1 %t3572, label %drop.local.body129, label %drop.local.end129
drop.local.body129:
  %t3573 = load ptr, ptr %ops.slot1574
  %t3574 = load i64, ptr %t3573
  call void @free(ptr %t3573)
  br label %drop.local.end129
drop.local.end129:
  %t3575 = load i1, ptr %fill_len.owned916
  br i1 %t3575, label %drop.local.body130, label %drop.local.end130
drop.local.body130:
  %t3576 = load ptr, ptr %fill_len.slot916
  %t3577 = load i64, ptr %t3576
  call void @free(ptr %t3576)
  br label %drop.local.end130
drop.local.end130:
  %t3578 = load i1, ptr %a1.owned2784
  br i1 %t3578, label %drop.local.body131, label %drop.local.end131
drop.local.body131:
  %t3579 = load ptr, ptr %a1.slot2784
  %t3580 = load i64, ptr %t3579
  call void @free(ptr %t3579)
  br label %drop.local.end131
drop.local.end131:
  %t3581 = load i1, ptr %fill_values.owned611
  br i1 %t3581, label %drop.local.body132, label %drop.local.end132
drop.local.body132:
  %t3582 = load ptr, ptr %fill_values.slot611
  %t3583 = load i64, ptr %t3582
  call void @free(ptr %t3582)
  br label %drop.local.end132
drop.local.end132:
  %t3584 = load i1, ptr %fill_keys.owned306
  br i1 %t3584, label %drop.local.body133, label %drop.local.end133
drop.local.body133:
  %t3585 = load ptr, ptr %fill_keys.slot306
  %t3586 = load i64, ptr %t3585
  call void @free(ptr %t3585)
  br label %drop.local.end133
drop.local.end133:
  %t3587 = load i1, ptr %d.owned1
  br i1 %t3587, label %drop.local.body134, label %drop.local.end134
drop.local.body134:
  %t3588 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3588)
  br label %drop.local.end134
drop.local.end134:
  ret i32 0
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.42, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.43, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.44, i32 0, i32 1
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
  %t5 = call i32 @chain_bucket_index(i32 %t2, i32 %t4)
  %t6 = call ptr @load_ptr_at(ptr %t1, i32 %t5)
  ret ptr %t6
}

define i32 @chain_bucket_index(i32 %hash.param, i32 %bucket_count.param) {
entry:
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %bucket_count = alloca i32
  store i32 %bucket_count.param, ptr %bucket_count
  %t0 = load i32, ptr %hash
  %t1 = load i32, ptr %hash
  %t3 = icmp ult i32 16, 32
  br i1 %t3, label %integer.shift.ok0, label %integer.shift.fail0
integer.shift.fail0:
  %t4 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.45, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t4)
  unreachable
integer.shift.ok0:
  %t2 = ashr i32 %t1, 16
  %t5 = xor i32 %t0, %t2
  %t6 = load i32, ptr %bucket_count
  %t7 = sub i32 %t6, 1
  %t8 = and i32 %t5, %t7
  ret i32 %t8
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
  %t31 = call i32 @chain_bucket_index(i32 %t29, i32 %t30)
  store i32 %t31, ptr %target.slot10
  %t32 = load ptr, ptr %node.slot12
  %t33 = load ptr, ptr %new_buckets.slot8
  %t34 = load i32, ptr %target.slot10
  %t35 = call ptr @load_ptr_at(ptr %t33, i32 %t34)
  %t36 = call i32 @store_ptr_at(ptr %t32, i32 0, ptr %t35)
  store i32 %t36, ptr %ignored.slot15
  %t37 = load ptr, ptr %new_buckets.slot8
  %t38 = load i32, ptr %target.slot10
  %t39 = load ptr, ptr %node.slot12
  %t40 = call i32 @store_ptr_at(ptr %t37, i32 %t38, ptr %t39)
  store i32 %t40, ptr %ignored.slot15
  %t41 = load ptr, ptr %next.slot14
  store ptr %t41, ptr %node.slot12
  br label %while.cond1
while.end1:
  %t42 = load i32, ptr %bucket.slot9
  %t43 = add i32 %t42, 1
  store i32 %t43, ptr %bucket.slot9
  br label %while.cond0
while.end0:
  %t44 = load ptr, ptr %old_buckets.slot5
  %t45 = call i32 @release_bytes(ptr %t44)
  store i32 %t45, ptr %ignored.slot15
  %t46 = load ptr, ptr %header
  %t47 = load ptr, ptr %new_buckets.slot8
  %t48 = call i32 @store_ptr_at(ptr %t46, i32 2, ptr %t47)
  store i32 %t48, ptr %ignored.slot15
  %t49 = load ptr, ptr %header
  %t50 = load i32, ptr %new_count
  %t51 = call i32 @store_i32_at(ptr %t49, i32 3, i32 %t50)
  ret i32 %t51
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
  %t5 = call i32 @chain_bucket_index(i32 %t2, i32 %t4)
  %t6 = load ptr, ptr %node
  %t7 = call i32 @store_ptr_at(ptr %t1, i32 %t5, ptr %t6)
  ret i32 %t7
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
  %t22 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.46, i32 0, i32 1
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

define i32 @dictionary_get_or$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param, i32 %default.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.flat_map
  store %dictionary$s.i32$s.i32$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %default = alloca i32
  store i32 %default.param, ptr %default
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
  %t22 = load i32, ptr %default
  %t23 = load i1, ptr %d.owned
  br i1 %t23, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t24 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t24)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t22
if.else0:
  br label %if.end0
if.end0:
  %t25 = load ptr, ptr %slot.slot18
  %t26 = load i32, ptr %key_size.slot5
  %t27 = load i32, ptr %val_size.slot11
  %t28 = call i32 @flat_map_get_value$s.i32(ptr %t25, i32 %t26, i32 %t27)
  %t29 = load i1, ptr %d.owned
  br i1 %t29, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t30 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t30)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t28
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

define void @dictionary_update$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %d.param, i32 %key.param, i32 %value.param) {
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
  %t6 = call i32 @flat_map_update$s.i32$s.i32(ptr %t3, i32 %t4, i32 %t5)
  %updated.slot7 = alloca i32
  store i32 %t6, ptr %updated.slot7
  %t8 = load i1, ptr %d.owned
  br i1 %t8, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t9 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t9)
  br label %drop.local.end0
drop.local.end0:
  ret void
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
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.47, i32 0, i32 1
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.48, i32 0, i32 1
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

define i32 @flat_map_update$s.i32$s.i32(ptr %header.param, i32 %key.param, i32 %value.param) {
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.49, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t14 = load ptr, ptr %slot.slot9
  %t15 = load i32, ptr %key_size.slot2
  %t16 = load i32, ptr %val_size.slot5
  %t17 = call i32 @slot_value$s.i32(ptr %t14, i32 %t15, i32 %t16)
  %old_value.slot18 = alloca i32
  store i32 %t17, ptr %old_value.slot18
  %t19 = load ptr, ptr %slot.slot9
  %t20 = load i32, ptr %key_size.slot2
  %t21 = load i32, ptr %val_size.slot5
  %t22 = call i32 @slot_value_offset(i32 %t20, i32 %t21)
  %t23 = call ptr @byte_offset(ptr %t19, i32 %t22)
  %val_ptr.slot24 = alloca ptr
  store ptr %t23, ptr %val_ptr.slot24
  %t25 = load ptr, ptr %val_ptr.slot24
  %t26 = load i32, ptr %old_value.slot18
  %t27 = call i32 @drop_witness$s.i32(ptr %t25, i32 0, i32 %t26)
  %drop_val.slot28 = alloca i32
  store i32 %t27, ptr %drop_val.slot28
  %t29 = load ptr, ptr %slot.slot9
  %t30 = load i32, ptr %key_size.slot2
  %t31 = load i32, ptr %val_size.slot5
  %t32 = load i32, ptr %value
  %t33 = call i32 @set_slot_value$s.i32(ptr %t29, i32 %t30, i32 %t31, i32 %t32)
  ret i32 %t33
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
  %t16 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.50, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok1:
  %t17 = icmp eq i32 %t12, -2147483648
  %t18 = icmp eq i32 %t13, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t21 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.51, i32 0, i32 1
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
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.52, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok1:
  %t15 = icmp eq i32 %t10, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t19 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.53, i32 0, i32 1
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
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.54, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.55, i32 0, i32 1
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
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.56, i32 0, i32 1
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
  %t11 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.57, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.divisor.ok1:
  %t12 = icmp eq i32 %t7, -2147483648
  %t13 = icmp eq i32 %t8, -1
  %t14 = and i1 %t12, %t13
  %t15 = xor i1 %t14, true
  br i1 %t15, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t16 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.58, i32 0, i32 1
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

