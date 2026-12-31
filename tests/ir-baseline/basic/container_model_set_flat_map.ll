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

%set$s.i32$tag.flat_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [38 x i8] } { i32 -1, [38 x i8] c"set flat_set fill len mismatch at op \00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [44 x i8] } { i32 -1, [44 x i8] c"set flat_set checkpoint len mismatch at op \00" }
@.str.13 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [40 x i8] } { i32 -1, [40 x i8] c"set flat_set unexpected contains at op \00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [37 x i8] } { i32 -1, [37 x i8] c"set flat_set missing contains at op \00" }
@.str.20 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [43 x i8] } { i32 -1, [43 x i8] c"set flat_set clone polluted primary at op \00" }
@.str.24 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.25 = private unnamed_addr constant { i32, [40 x i8] } { i32 -1, [40 x i8] c"set flat_set clone length failed at op \00" }
@.str.26 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"array index out of bounds\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [32 x i8] } { i32 -1, [32 x i8] c"set flat_set final len mismatch\00" }
@.str.28 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..31)\0A\00" }
@.str.32 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"set_remove: key not found\0A\00" }
@.str.33 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.34 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.35 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.36 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.37 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.38 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.39 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.40 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.41 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.42 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.43 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
define i32 @main() {
entry:
  %t0 = call %set$s.i32$tag.flat_map @set_new$s.i32$tag.flat_map(i32 0)
  %s.slot1 = alloca %set$s.i32$tag.flat_map
  %s.owned1 = alloca i1
  store %set$s.i32$tag.flat_map %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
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
  store i32 191, ptr %t7
  %t8 = mul i32 1, 4
  %t9 = getelementptr i8, ptr %t5, i32 %t8
  store i32 35, ptr %t9
  %t10 = mul i32 2, 4
  %t11 = getelementptr i8, ptr %t5, i32 %t10
  store i32 239, ptr %t11
  %t12 = mul i32 3, 4
  %t13 = getelementptr i8, ptr %t5, i32 %t12
  store i32 139, ptr %t13
  %t14 = mul i32 4, 4
  %t15 = getelementptr i8, ptr %t5, i32 %t14
  store i32 264, ptr %t15
  %t16 = mul i32 5, 4
  %t17 = getelementptr i8, ptr %t5, i32 %t16
  store i32 312, ptr %t17
  %t18 = mul i32 6, 4
  %t19 = getelementptr i8, ptr %t5, i32 %t18
  store i32 33, ptr %t19
  %t20 = mul i32 7, 4
  %t21 = getelementptr i8, ptr %t5, i32 %t20
  store i32 129, ptr %t21
  %t22 = mul i32 8, 4
  %t23 = getelementptr i8, ptr %t5, i32 %t22
  store i32 392, ptr %t23
  %t24 = mul i32 9, 4
  %t25 = getelementptr i8, ptr %t5, i32 %t24
  store i32 149, ptr %t25
  %t26 = mul i32 10, 4
  %t27 = getelementptr i8, ptr %t5, i32 %t26
  store i32 173, ptr %t27
  %t28 = mul i32 11, 4
  %t29 = getelementptr i8, ptr %t5, i32 %t28
  store i32 294, ptr %t29
  %t30 = mul i32 12, 4
  %t31 = getelementptr i8, ptr %t5, i32 %t30
  store i32 385, ptr %t31
  %t32 = mul i32 13, 4
  %t33 = getelementptr i8, ptr %t5, i32 %t32
  store i32 240, ptr %t33
  %t34 = mul i32 14, 4
  %t35 = getelementptr i8, ptr %t5, i32 %t34
  store i32 47, ptr %t35
  %t36 = mul i32 15, 4
  %t37 = getelementptr i8, ptr %t5, i32 %t36
  store i32 140, ptr %t37
  %t38 = mul i32 16, 4
  %t39 = getelementptr i8, ptr %t5, i32 %t38
  store i32 300, ptr %t39
  %t40 = mul i32 17, 4
  %t41 = getelementptr i8, ptr %t5, i32 %t40
  store i32 12, ptr %t41
  %t42 = mul i32 18, 4
  %t43 = getelementptr i8, ptr %t5, i32 %t42
  store i32 310, ptr %t43
  %t44 = mul i32 19, 4
  %t45 = getelementptr i8, ptr %t5, i32 %t44
  store i32 39, ptr %t45
  %t46 = mul i32 20, 4
  %t47 = getelementptr i8, ptr %t5, i32 %t46
  store i32 326, ptr %t47
  %t48 = mul i32 21, 4
  %t49 = getelementptr i8, ptr %t5, i32 %t48
  store i32 33, ptr %t49
  %t50 = mul i32 22, 4
  %t51 = getelementptr i8, ptr %t5, i32 %t50
  store i32 364, ptr %t51
  %t52 = mul i32 23, 4
  %t53 = getelementptr i8, ptr %t5, i32 %t52
  store i32 303, ptr %t53
  %t54 = mul i32 24, 4
  %t55 = getelementptr i8, ptr %t5, i32 %t54
  store i32 188, ptr %t55
  %t56 = mul i32 25, 4
  %t57 = getelementptr i8, ptr %t5, i32 %t56
  store i32 146, ptr %t57
  %t58 = mul i32 26, 4
  %t59 = getelementptr i8, ptr %t5, i32 %t58
  store i32 147, ptr %t59
  %t60 = mul i32 27, 4
  %t61 = getelementptr i8, ptr %t5, i32 %t60
  store i32 283, ptr %t61
  %t62 = mul i32 28, 4
  %t63 = getelementptr i8, ptr %t5, i32 %t62
  store i32 78, ptr %t63
  %t64 = mul i32 29, 4
  %t65 = getelementptr i8, ptr %t5, i32 %t64
  store i32 17, ptr %t65
  %t66 = mul i32 30, 4
  %t67 = getelementptr i8, ptr %t5, i32 %t66
  store i32 232, ptr %t67
  %t68 = mul i32 31, 4
  %t69 = getelementptr i8, ptr %t5, i32 %t68
  store i32 323, ptr %t69
  %t70 = mul i32 32, 4
  %t71 = getelementptr i8, ptr %t5, i32 %t70
  store i32 105, ptr %t71
  %t72 = mul i32 33, 4
  %t73 = getelementptr i8, ptr %t5, i32 %t72
  store i32 86, ptr %t73
  %t74 = mul i32 34, 4
  %t75 = getelementptr i8, ptr %t5, i32 %t74
  store i32 297, ptr %t75
  %t76 = mul i32 35, 4
  %t77 = getelementptr i8, ptr %t5, i32 %t76
  store i32 379, ptr %t77
  %t78 = mul i32 36, 4
  %t79 = getelementptr i8, ptr %t5, i32 %t78
  store i32 271, ptr %t79
  %t80 = mul i32 37, 4
  %t81 = getelementptr i8, ptr %t5, i32 %t80
  store i32 243, ptr %t81
  %t82 = mul i32 38, 4
  %t83 = getelementptr i8, ptr %t5, i32 %t82
  store i32 388, ptr %t83
  %t84 = mul i32 39, 4
  %t85 = getelementptr i8, ptr %t5, i32 %t84
  store i32 65, ptr %t85
  %t86 = mul i32 40, 4
  %t87 = getelementptr i8, ptr %t5, i32 %t86
  store i32 263, ptr %t87
  %t88 = mul i32 41, 4
  %t89 = getelementptr i8, ptr %t5, i32 %t88
  store i32 47, ptr %t89
  %t90 = mul i32 42, 4
  %t91 = getelementptr i8, ptr %t5, i32 %t90
  store i32 11, ptr %t91
  %t92 = mul i32 43, 4
  %t93 = getelementptr i8, ptr %t5, i32 %t92
  store i32 277, ptr %t93
  %t94 = mul i32 44, 4
  %t95 = getelementptr i8, ptr %t5, i32 %t94
  store i32 302, ptr %t95
  %t96 = mul i32 45, 4
  %t97 = getelementptr i8, ptr %t5, i32 %t96
  store i32 326, ptr %t97
  %t98 = mul i32 46, 4
  %t99 = getelementptr i8, ptr %t5, i32 %t98
  store i32 200, ptr %t99
  %t100 = mul i32 47, 4
  %t101 = getelementptr i8, ptr %t5, i32 %t100
  store i32 187, ptr %t101
  %t102 = mul i32 48, 4
  %t103 = getelementptr i8, ptr %t5, i32 %t102
  store i32 370, ptr %t103
  %t104 = mul i32 49, 4
  %t105 = getelementptr i8, ptr %t5, i32 %t104
  store i32 392, ptr %t105
  %t106 = mul i32 50, 4
  %t107 = getelementptr i8, ptr %t5, i32 %t106
  store i32 172, ptr %t107
  %t108 = mul i32 51, 4
  %t109 = getelementptr i8, ptr %t5, i32 %t108
  store i32 183, ptr %t109
  %t110 = mul i32 52, 4
  %t111 = getelementptr i8, ptr %t5, i32 %t110
  store i32 77, ptr %t111
  %t112 = mul i32 53, 4
  %t113 = getelementptr i8, ptr %t5, i32 %t112
  store i32 145, ptr %t113
  %t114 = mul i32 54, 4
  %t115 = getelementptr i8, ptr %t5, i32 %t114
  store i32 279, ptr %t115
  %t116 = mul i32 55, 4
  %t117 = getelementptr i8, ptr %t5, i32 %t116
  store i32 353, ptr %t117
  %t118 = mul i32 56, 4
  %t119 = getelementptr i8, ptr %t5, i32 %t118
  store i32 208, ptr %t119
  %t120 = mul i32 57, 4
  %t121 = getelementptr i8, ptr %t5, i32 %t120
  store i32 102, ptr %t121
  %t122 = mul i32 58, 4
  %t123 = getelementptr i8, ptr %t5, i32 %t122
  store i32 95, ptr %t123
  %t124 = mul i32 59, 4
  %t125 = getelementptr i8, ptr %t5, i32 %t124
  store i32 97, ptr %t125
  %t126 = mul i32 60, 4
  %t127 = getelementptr i8, ptr %t5, i32 %t126
  store i32 300, ptr %t127
  %t128 = mul i32 61, 4
  %t129 = getelementptr i8, ptr %t5, i32 %t128
  store i32 384, ptr %t129
  %t130 = mul i32 62, 4
  %t131 = getelementptr i8, ptr %t5, i32 %t130
  store i32 250, ptr %t131
  %t132 = mul i32 63, 4
  %t133 = getelementptr i8, ptr %t5, i32 %t132
  store i32 21, ptr %t133
  %t134 = mul i32 64, 4
  %t135 = getelementptr i8, ptr %t5, i32 %t134
  store i32 70, ptr %t135
  %t136 = mul i32 65, 4
  %t137 = getelementptr i8, ptr %t5, i32 %t136
  store i32 372, ptr %t137
  %t138 = mul i32 66, 4
  %t139 = getelementptr i8, ptr %t5, i32 %t138
  store i32 58, ptr %t139
  %t140 = mul i32 67, 4
  %t141 = getelementptr i8, ptr %t5, i32 %t140
  store i32 357, ptr %t141
  %t142 = mul i32 68, 4
  %t143 = getelementptr i8, ptr %t5, i32 %t142
  store i32 67, ptr %t143
  %t144 = mul i32 69, 4
  %t145 = getelementptr i8, ptr %t5, i32 %t144
  store i32 142, ptr %t145
  %t146 = mul i32 70, 4
  %t147 = getelementptr i8, ptr %t5, i32 %t146
  store i32 280, ptr %t147
  %t148 = mul i32 71, 4
  %t149 = getelementptr i8, ptr %t5, i32 %t148
  store i32 56, ptr %t149
  %t150 = mul i32 72, 4
  %t151 = getelementptr i8, ptr %t5, i32 %t150
  store i32 252, ptr %t151
  %t152 = mul i32 73, 4
  %t153 = getelementptr i8, ptr %t5, i32 %t152
  store i32 355, ptr %t153
  %t154 = mul i32 74, 4
  %t155 = getelementptr i8, ptr %t5, i32 %t154
  store i32 298, ptr %t155
  %t156 = mul i32 75, 4
  %t157 = getelementptr i8, ptr %t5, i32 %t156
  store i32 310, ptr %t157
  %t158 = mul i32 76, 4
  %t159 = getelementptr i8, ptr %t5, i32 %t158
  store i32 373, ptr %t159
  %t160 = mul i32 77, 4
  %t161 = getelementptr i8, ptr %t5, i32 %t160
  store i32 218, ptr %t161
  %t162 = mul i32 78, 4
  %t163 = getelementptr i8, ptr %t5, i32 %t162
  store i32 352, ptr %t163
  %t164 = mul i32 79, 4
  %t165 = getelementptr i8, ptr %t5, i32 %t164
  store i32 27, ptr %t165
  %t166 = mul i32 80, 4
  %t167 = getelementptr i8, ptr %t5, i32 %t166
  store i32 260, ptr %t167
  %t168 = mul i32 81, 4
  %t169 = getelementptr i8, ptr %t5, i32 %t168
  store i32 2, ptr %t169
  %t170 = mul i32 82, 4
  %t171 = getelementptr i8, ptr %t5, i32 %t170
  store i32 233, ptr %t171
  %t172 = mul i32 83, 4
  %t173 = getelementptr i8, ptr %t5, i32 %t172
  store i32 68, ptr %t173
  %t174 = mul i32 84, 4
  %t175 = getelementptr i8, ptr %t5, i32 %t174
  store i32 184, ptr %t175
  %t176 = mul i32 85, 4
  %t177 = getelementptr i8, ptr %t5, i32 %t176
  store i32 292, ptr %t177
  %t178 = mul i32 86, 4
  %t179 = getelementptr i8, ptr %t5, i32 %t178
  store i32 271, ptr %t179
  %t180 = mul i32 87, 4
  %t181 = getelementptr i8, ptr %t5, i32 %t180
  store i32 230, ptr %t181
  %t182 = mul i32 88, 4
  %t183 = getelementptr i8, ptr %t5, i32 %t182
  store i32 208, ptr %t183
  %t184 = mul i32 89, 4
  %t185 = getelementptr i8, ptr %t5, i32 %t184
  store i32 45, ptr %t185
  %t186 = mul i32 90, 4
  %t187 = getelementptr i8, ptr %t5, i32 %t186
  store i32 20, ptr %t187
  %t188 = mul i32 91, 4
  %t189 = getelementptr i8, ptr %t5, i32 %t188
  store i32 64, ptr %t189
  %t190 = mul i32 92, 4
  %t191 = getelementptr i8, ptr %t5, i32 %t190
  store i32 244, ptr %t191
  %t192 = mul i32 93, 4
  %t193 = getelementptr i8, ptr %t5, i32 %t192
  store i32 105, ptr %t193
  %t194 = mul i32 94, 4
  %t195 = getelementptr i8, ptr %t5, i32 %t194
  store i32 151, ptr %t195
  %t196 = mul i32 95, 4
  %t197 = getelementptr i8, ptr %t5, i32 %t196
  store i32 88, ptr %t197
  %t198 = mul i32 96, 4
  %t199 = getelementptr i8, ptr %t5, i32 %t198
  store i32 288, ptr %t199
  %t200 = mul i32 97, 4
  %t201 = getelementptr i8, ptr %t5, i32 %t200
  store i32 361, ptr %t201
  %t202 = mul i32 98, 4
  %t203 = getelementptr i8, ptr %t5, i32 %t202
  store i32 77, ptr %t203
  %t204 = mul i32 99, 4
  %t205 = getelementptr i8, ptr %t5, i32 %t204
  store i32 10, ptr %t205
  %t206 = mul i32 100, 4
  %t207 = getelementptr i8, ptr %t5, i32 %t206
  store i32 105, ptr %t207
  %t208 = mul i32 101, 4
  %t209 = getelementptr i8, ptr %t5, i32 %t208
  store i32 149, ptr %t209
  %t210 = mul i32 102, 4
  %t211 = getelementptr i8, ptr %t5, i32 %t210
  store i32 320, ptr %t211
  %t212 = mul i32 103, 4
  %t213 = getelementptr i8, ptr %t5, i32 %t212
  store i32 329, ptr %t213
  %t214 = mul i32 104, 4
  %t215 = getelementptr i8, ptr %t5, i32 %t214
  store i32 354, ptr %t215
  %t216 = mul i32 105, 4
  %t217 = getelementptr i8, ptr %t5, i32 %t216
  store i32 365, ptr %t217
  %t218 = mul i32 106, 4
  %t219 = getelementptr i8, ptr %t5, i32 %t218
  store i32 354, ptr %t219
  %t220 = mul i32 107, 4
  %t221 = getelementptr i8, ptr %t5, i32 %t220
  store i32 247, ptr %t221
  %t222 = mul i32 108, 4
  %t223 = getelementptr i8, ptr %t5, i32 %t222
  store i32 229, ptr %t223
  %t224 = mul i32 109, 4
  %t225 = getelementptr i8, ptr %t5, i32 %t224
  store i32 121, ptr %t225
  %t226 = mul i32 110, 4
  %t227 = getelementptr i8, ptr %t5, i32 %t226
  store i32 394, ptr %t227
  %t228 = mul i32 111, 4
  %t229 = getelementptr i8, ptr %t5, i32 %t228
  store i32 301, ptr %t229
  %t230 = mul i32 112, 4
  %t231 = getelementptr i8, ptr %t5, i32 %t230
  store i32 132, ptr %t231
  %t232 = mul i32 113, 4
  %t233 = getelementptr i8, ptr %t5, i32 %t232
  store i32 227, ptr %t233
  %t234 = mul i32 114, 4
  %t235 = getelementptr i8, ptr %t5, i32 %t234
  store i32 46, ptr %t235
  %t236 = mul i32 115, 4
  %t237 = getelementptr i8, ptr %t5, i32 %t236
  store i32 313, ptr %t237
  %t238 = mul i32 116, 4
  %t239 = getelementptr i8, ptr %t5, i32 %t238
  store i32 303, ptr %t239
  %t240 = mul i32 117, 4
  %t241 = getelementptr i8, ptr %t5, i32 %t240
  store i32 389, ptr %t241
  %t242 = mul i32 118, 4
  %t243 = getelementptr i8, ptr %t5, i32 %t242
  store i32 31, ptr %t243
  %t244 = mul i32 119, 4
  %t245 = getelementptr i8, ptr %t5, i32 %t244
  store i32 196, ptr %t245
  %t246 = mul i32 120, 4
  %t247 = getelementptr i8, ptr %t5, i32 %t246
  store i32 270, ptr %t247
  %t248 = mul i32 121, 4
  %t249 = getelementptr i8, ptr %t5, i32 %t248
  store i32 254, ptr %t249
  %t250 = mul i32 122, 4
  %t251 = getelementptr i8, ptr %t5, i32 %t250
  store i32 8, ptr %t251
  %t252 = mul i32 123, 4
  %t253 = getelementptr i8, ptr %t5, i32 %t252
  store i32 82, ptr %t253
  %t254 = mul i32 124, 4
  %t255 = getelementptr i8, ptr %t5, i32 %t254
  store i32 111, ptr %t255
  %t256 = mul i32 125, 4
  %t257 = getelementptr i8, ptr %t5, i32 %t256
  store i32 163, ptr %t257
  %t258 = mul i32 126, 4
  %t259 = getelementptr i8, ptr %t5, i32 %t258
  store i32 273, ptr %t259
  %t260 = mul i32 127, 4
  %t261 = getelementptr i8, ptr %t5, i32 %t260
  store i32 161, ptr %t261
  %t262 = mul i32 128, 4
  %t263 = getelementptr i8, ptr %t5, i32 %t262
  store i32 78, ptr %t263
  %t264 = mul i32 129, 4
  %t265 = getelementptr i8, ptr %t5, i32 %t264
  store i32 329, ptr %t265
  %t266 = mul i32 130, 4
  %t267 = getelementptr i8, ptr %t5, i32 %t266
  store i32 181, ptr %t267
  %t268 = mul i32 131, 4
  %t269 = getelementptr i8, ptr %t5, i32 %t268
  store i32 274, ptr %t269
  %t270 = mul i32 132, 4
  %t271 = getelementptr i8, ptr %t5, i32 %t270
  store i32 374, ptr %t271
  %t272 = mul i32 133, 4
  %t273 = getelementptr i8, ptr %t5, i32 %t272
  store i32 136, ptr %t273
  %t274 = mul i32 134, 4
  %t275 = getelementptr i8, ptr %t5, i32 %t274
  store i32 263, ptr %t275
  %t276 = mul i32 135, 4
  %t277 = getelementptr i8, ptr %t5, i32 %t276
  store i32 14, ptr %t277
  %t278 = mul i32 136, 4
  %t279 = getelementptr i8, ptr %t5, i32 %t278
  store i32 46, ptr %t279
  %t280 = mul i32 137, 4
  %t281 = getelementptr i8, ptr %t5, i32 %t280
  store i32 213, ptr %t281
  %t282 = mul i32 138, 4
  %t283 = getelementptr i8, ptr %t5, i32 %t282
  store i32 230, ptr %t283
  %t284 = mul i32 139, 4
  %t285 = getelementptr i8, ptr %t5, i32 %t284
  store i32 249, ptr %t285
  %t286 = mul i32 140, 4
  %t287 = getelementptr i8, ptr %t5, i32 %t286
  store i32 276, ptr %t287
  %t288 = mul i32 141, 4
  %t289 = getelementptr i8, ptr %t5, i32 %t288
  store i32 337, ptr %t289
  %t290 = mul i32 142, 4
  %t291 = getelementptr i8, ptr %t5, i32 %t290
  store i32 18, ptr %t291
  %t292 = mul i32 143, 4
  %t293 = getelementptr i8, ptr %t5, i32 %t292
  store i32 334, ptr %t293
  %t294 = mul i32 144, 4
  %t295 = getelementptr i8, ptr %t5, i32 %t294
  store i32 176, ptr %t295
  %t296 = mul i32 145, 4
  %t297 = getelementptr i8, ptr %t5, i32 %t296
  store i32 161, ptr %t297
  %t298 = mul i32 146, 4
  %t299 = getelementptr i8, ptr %t5, i32 %t298
  store i32 332, ptr %t299
  %t300 = mul i32 147, 4
  %t301 = getelementptr i8, ptr %t5, i32 %t300
  store i32 239, ptr %t301
  %t302 = mul i32 148, 4
  %t303 = getelementptr i8, ptr %t5, i32 %t302
  store i32 27, ptr %t303
  %t304 = mul i32 149, 4
  %t305 = getelementptr i8, ptr %t5, i32 %t304
  store i32 83, ptr %t305
  %fill_values.slot306 = alloca ptr
  %fill_values.owned306 = alloca i1
  store ptr %t2, ptr %fill_values.slot306
  store i1 true, ptr %fill_values.owned306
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
  store i32 1, ptr %t312
  %t313 = mul i32 1, 4
  %t314 = getelementptr i8, ptr %t310, i32 %t313
  store i32 2, ptr %t314
  %t315 = mul i32 2, 4
  %t316 = getelementptr i8, ptr %t310, i32 %t315
  store i32 3, ptr %t316
  %t317 = mul i32 3, 4
  %t318 = getelementptr i8, ptr %t310, i32 %t317
  store i32 4, ptr %t318
  %t319 = mul i32 4, 4
  %t320 = getelementptr i8, ptr %t310, i32 %t319
  store i32 5, ptr %t320
  %t321 = mul i32 5, 4
  %t322 = getelementptr i8, ptr %t310, i32 %t321
  store i32 6, ptr %t322
  %t323 = mul i32 6, 4
  %t324 = getelementptr i8, ptr %t310, i32 %t323
  store i32 7, ptr %t324
  %t325 = mul i32 7, 4
  %t326 = getelementptr i8, ptr %t310, i32 %t325
  store i32 8, ptr %t326
  %t327 = mul i32 8, 4
  %t328 = getelementptr i8, ptr %t310, i32 %t327
  store i32 9, ptr %t328
  %t329 = mul i32 9, 4
  %t330 = getelementptr i8, ptr %t310, i32 %t329
  store i32 10, ptr %t330
  %t331 = mul i32 10, 4
  %t332 = getelementptr i8, ptr %t310, i32 %t331
  store i32 11, ptr %t332
  %t333 = mul i32 11, 4
  %t334 = getelementptr i8, ptr %t310, i32 %t333
  store i32 12, ptr %t334
  %t335 = mul i32 12, 4
  %t336 = getelementptr i8, ptr %t310, i32 %t335
  store i32 13, ptr %t336
  %t337 = mul i32 13, 4
  %t338 = getelementptr i8, ptr %t310, i32 %t337
  store i32 14, ptr %t338
  %t339 = mul i32 14, 4
  %t340 = getelementptr i8, ptr %t310, i32 %t339
  store i32 15, ptr %t340
  %t341 = mul i32 15, 4
  %t342 = getelementptr i8, ptr %t310, i32 %t341
  store i32 16, ptr %t342
  %t343 = mul i32 16, 4
  %t344 = getelementptr i8, ptr %t310, i32 %t343
  store i32 17, ptr %t344
  %t345 = mul i32 17, 4
  %t346 = getelementptr i8, ptr %t310, i32 %t345
  store i32 18, ptr %t346
  %t347 = mul i32 18, 4
  %t348 = getelementptr i8, ptr %t310, i32 %t347
  store i32 19, ptr %t348
  %t349 = mul i32 19, 4
  %t350 = getelementptr i8, ptr %t310, i32 %t349
  store i32 20, ptr %t350
  %t351 = mul i32 20, 4
  %t352 = getelementptr i8, ptr %t310, i32 %t351
  store i32 21, ptr %t352
  %t353 = mul i32 21, 4
  %t354 = getelementptr i8, ptr %t310, i32 %t353
  store i32 21, ptr %t354
  %t355 = mul i32 22, 4
  %t356 = getelementptr i8, ptr %t310, i32 %t355
  store i32 22, ptr %t356
  %t357 = mul i32 23, 4
  %t358 = getelementptr i8, ptr %t310, i32 %t357
  store i32 23, ptr %t358
  %t359 = mul i32 24, 4
  %t360 = getelementptr i8, ptr %t310, i32 %t359
  store i32 24, ptr %t360
  %t361 = mul i32 25, 4
  %t362 = getelementptr i8, ptr %t310, i32 %t361
  store i32 25, ptr %t362
  %t363 = mul i32 26, 4
  %t364 = getelementptr i8, ptr %t310, i32 %t363
  store i32 26, ptr %t364
  %t365 = mul i32 27, 4
  %t366 = getelementptr i8, ptr %t310, i32 %t365
  store i32 27, ptr %t366
  %t367 = mul i32 28, 4
  %t368 = getelementptr i8, ptr %t310, i32 %t367
  store i32 28, ptr %t368
  %t369 = mul i32 29, 4
  %t370 = getelementptr i8, ptr %t310, i32 %t369
  store i32 29, ptr %t370
  %t371 = mul i32 30, 4
  %t372 = getelementptr i8, ptr %t310, i32 %t371
  store i32 30, ptr %t372
  %t373 = mul i32 31, 4
  %t374 = getelementptr i8, ptr %t310, i32 %t373
  store i32 31, ptr %t374
  %t375 = mul i32 32, 4
  %t376 = getelementptr i8, ptr %t310, i32 %t375
  store i32 32, ptr %t376
  %t377 = mul i32 33, 4
  %t378 = getelementptr i8, ptr %t310, i32 %t377
  store i32 33, ptr %t378
  %t379 = mul i32 34, 4
  %t380 = getelementptr i8, ptr %t310, i32 %t379
  store i32 34, ptr %t380
  %t381 = mul i32 35, 4
  %t382 = getelementptr i8, ptr %t310, i32 %t381
  store i32 35, ptr %t382
  %t383 = mul i32 36, 4
  %t384 = getelementptr i8, ptr %t310, i32 %t383
  store i32 36, ptr %t384
  %t385 = mul i32 37, 4
  %t386 = getelementptr i8, ptr %t310, i32 %t385
  store i32 37, ptr %t386
  %t387 = mul i32 38, 4
  %t388 = getelementptr i8, ptr %t310, i32 %t387
  store i32 38, ptr %t388
  %t389 = mul i32 39, 4
  %t390 = getelementptr i8, ptr %t310, i32 %t389
  store i32 39, ptr %t390
  %t391 = mul i32 40, 4
  %t392 = getelementptr i8, ptr %t310, i32 %t391
  store i32 40, ptr %t392
  %t393 = mul i32 41, 4
  %t394 = getelementptr i8, ptr %t310, i32 %t393
  store i32 40, ptr %t394
  %t395 = mul i32 42, 4
  %t396 = getelementptr i8, ptr %t310, i32 %t395
  store i32 41, ptr %t396
  %t397 = mul i32 43, 4
  %t398 = getelementptr i8, ptr %t310, i32 %t397
  store i32 42, ptr %t398
  %t399 = mul i32 44, 4
  %t400 = getelementptr i8, ptr %t310, i32 %t399
  store i32 43, ptr %t400
  %t401 = mul i32 45, 4
  %t402 = getelementptr i8, ptr %t310, i32 %t401
  store i32 43, ptr %t402
  %t403 = mul i32 46, 4
  %t404 = getelementptr i8, ptr %t310, i32 %t403
  store i32 44, ptr %t404
  %t405 = mul i32 47, 4
  %t406 = getelementptr i8, ptr %t310, i32 %t405
  store i32 45, ptr %t406
  %t407 = mul i32 48, 4
  %t408 = getelementptr i8, ptr %t310, i32 %t407
  store i32 46, ptr %t408
  %t409 = mul i32 49, 4
  %t410 = getelementptr i8, ptr %t310, i32 %t409
  store i32 46, ptr %t410
  %t411 = mul i32 50, 4
  %t412 = getelementptr i8, ptr %t310, i32 %t411
  store i32 47, ptr %t412
  %t413 = mul i32 51, 4
  %t414 = getelementptr i8, ptr %t310, i32 %t413
  store i32 48, ptr %t414
  %t415 = mul i32 52, 4
  %t416 = getelementptr i8, ptr %t310, i32 %t415
  store i32 49, ptr %t416
  %t417 = mul i32 53, 4
  %t418 = getelementptr i8, ptr %t310, i32 %t417
  store i32 50, ptr %t418
  %t419 = mul i32 54, 4
  %t420 = getelementptr i8, ptr %t310, i32 %t419
  store i32 51, ptr %t420
  %t421 = mul i32 55, 4
  %t422 = getelementptr i8, ptr %t310, i32 %t421
  store i32 52, ptr %t422
  %t423 = mul i32 56, 4
  %t424 = getelementptr i8, ptr %t310, i32 %t423
  store i32 53, ptr %t424
  %t425 = mul i32 57, 4
  %t426 = getelementptr i8, ptr %t310, i32 %t425
  store i32 54, ptr %t426
  %t427 = mul i32 58, 4
  %t428 = getelementptr i8, ptr %t310, i32 %t427
  store i32 55, ptr %t428
  %t429 = mul i32 59, 4
  %t430 = getelementptr i8, ptr %t310, i32 %t429
  store i32 56, ptr %t430
  %t431 = mul i32 60, 4
  %t432 = getelementptr i8, ptr %t310, i32 %t431
  store i32 56, ptr %t432
  %t433 = mul i32 61, 4
  %t434 = getelementptr i8, ptr %t310, i32 %t433
  store i32 57, ptr %t434
  %t435 = mul i32 62, 4
  %t436 = getelementptr i8, ptr %t310, i32 %t435
  store i32 58, ptr %t436
  %t437 = mul i32 63, 4
  %t438 = getelementptr i8, ptr %t310, i32 %t437
  store i32 59, ptr %t438
  %t439 = mul i32 64, 4
  %t440 = getelementptr i8, ptr %t310, i32 %t439
  store i32 60, ptr %t440
  %t441 = mul i32 65, 4
  %t442 = getelementptr i8, ptr %t310, i32 %t441
  store i32 61, ptr %t442
  %t443 = mul i32 66, 4
  %t444 = getelementptr i8, ptr %t310, i32 %t443
  store i32 62, ptr %t444
  %t445 = mul i32 67, 4
  %t446 = getelementptr i8, ptr %t310, i32 %t445
  store i32 63, ptr %t446
  %t447 = mul i32 68, 4
  %t448 = getelementptr i8, ptr %t310, i32 %t447
  store i32 64, ptr %t448
  %t449 = mul i32 69, 4
  %t450 = getelementptr i8, ptr %t310, i32 %t449
  store i32 65, ptr %t450
  %t451 = mul i32 70, 4
  %t452 = getelementptr i8, ptr %t310, i32 %t451
  store i32 66, ptr %t452
  %t453 = mul i32 71, 4
  %t454 = getelementptr i8, ptr %t310, i32 %t453
  store i32 67, ptr %t454
  %t455 = mul i32 72, 4
  %t456 = getelementptr i8, ptr %t310, i32 %t455
  store i32 68, ptr %t456
  %t457 = mul i32 73, 4
  %t458 = getelementptr i8, ptr %t310, i32 %t457
  store i32 69, ptr %t458
  %t459 = mul i32 74, 4
  %t460 = getelementptr i8, ptr %t310, i32 %t459
  store i32 70, ptr %t460
  %t461 = mul i32 75, 4
  %t462 = getelementptr i8, ptr %t310, i32 %t461
  store i32 70, ptr %t462
  %t463 = mul i32 76, 4
  %t464 = getelementptr i8, ptr %t310, i32 %t463
  store i32 71, ptr %t464
  %t465 = mul i32 77, 4
  %t466 = getelementptr i8, ptr %t310, i32 %t465
  store i32 72, ptr %t466
  %t467 = mul i32 78, 4
  %t468 = getelementptr i8, ptr %t310, i32 %t467
  store i32 73, ptr %t468
  %t469 = mul i32 79, 4
  %t470 = getelementptr i8, ptr %t310, i32 %t469
  store i32 74, ptr %t470
  %t471 = mul i32 80, 4
  %t472 = getelementptr i8, ptr %t310, i32 %t471
  store i32 75, ptr %t472
  %t473 = mul i32 81, 4
  %t474 = getelementptr i8, ptr %t310, i32 %t473
  store i32 76, ptr %t474
  %t475 = mul i32 82, 4
  %t476 = getelementptr i8, ptr %t310, i32 %t475
  store i32 77, ptr %t476
  %t477 = mul i32 83, 4
  %t478 = getelementptr i8, ptr %t310, i32 %t477
  store i32 78, ptr %t478
  %t479 = mul i32 84, 4
  %t480 = getelementptr i8, ptr %t310, i32 %t479
  store i32 79, ptr %t480
  %t481 = mul i32 85, 4
  %t482 = getelementptr i8, ptr %t310, i32 %t481
  store i32 80, ptr %t482
  %t483 = mul i32 86, 4
  %t484 = getelementptr i8, ptr %t310, i32 %t483
  store i32 80, ptr %t484
  %t485 = mul i32 87, 4
  %t486 = getelementptr i8, ptr %t310, i32 %t485
  store i32 81, ptr %t486
  %t487 = mul i32 88, 4
  %t488 = getelementptr i8, ptr %t310, i32 %t487
  store i32 81, ptr %t488
  %t489 = mul i32 89, 4
  %t490 = getelementptr i8, ptr %t310, i32 %t489
  store i32 82, ptr %t490
  %t491 = mul i32 90, 4
  %t492 = getelementptr i8, ptr %t310, i32 %t491
  store i32 83, ptr %t492
  %t493 = mul i32 91, 4
  %t494 = getelementptr i8, ptr %t310, i32 %t493
  store i32 84, ptr %t494
  %t495 = mul i32 92, 4
  %t496 = getelementptr i8, ptr %t310, i32 %t495
  store i32 85, ptr %t496
  %t497 = mul i32 93, 4
  %t498 = getelementptr i8, ptr %t310, i32 %t497
  store i32 85, ptr %t498
  %t499 = mul i32 94, 4
  %t500 = getelementptr i8, ptr %t310, i32 %t499
  store i32 86, ptr %t500
  %t501 = mul i32 95, 4
  %t502 = getelementptr i8, ptr %t310, i32 %t501
  store i32 87, ptr %t502
  %t503 = mul i32 96, 4
  %t504 = getelementptr i8, ptr %t310, i32 %t503
  store i32 88, ptr %t504
  %t505 = mul i32 97, 4
  %t506 = getelementptr i8, ptr %t310, i32 %t505
  store i32 89, ptr %t506
  %t507 = mul i32 98, 4
  %t508 = getelementptr i8, ptr %t310, i32 %t507
  store i32 89, ptr %t508
  %t509 = mul i32 99, 4
  %t510 = getelementptr i8, ptr %t310, i32 %t509
  store i32 90, ptr %t510
  %t511 = mul i32 100, 4
  %t512 = getelementptr i8, ptr %t310, i32 %t511
  store i32 90, ptr %t512
  %t513 = mul i32 101, 4
  %t514 = getelementptr i8, ptr %t310, i32 %t513
  store i32 90, ptr %t514
  %t515 = mul i32 102, 4
  %t516 = getelementptr i8, ptr %t310, i32 %t515
  store i32 91, ptr %t516
  %t517 = mul i32 103, 4
  %t518 = getelementptr i8, ptr %t310, i32 %t517
  store i32 92, ptr %t518
  %t519 = mul i32 104, 4
  %t520 = getelementptr i8, ptr %t310, i32 %t519
  store i32 93, ptr %t520
  %t521 = mul i32 105, 4
  %t522 = getelementptr i8, ptr %t310, i32 %t521
  store i32 94, ptr %t522
  %t523 = mul i32 106, 4
  %t524 = getelementptr i8, ptr %t310, i32 %t523
  store i32 94, ptr %t524
  %t525 = mul i32 107, 4
  %t526 = getelementptr i8, ptr %t310, i32 %t525
  store i32 95, ptr %t526
  %t527 = mul i32 108, 4
  %t528 = getelementptr i8, ptr %t310, i32 %t527
  store i32 96, ptr %t528
  %t529 = mul i32 109, 4
  %t530 = getelementptr i8, ptr %t310, i32 %t529
  store i32 97, ptr %t530
  %t531 = mul i32 110, 4
  %t532 = getelementptr i8, ptr %t310, i32 %t531
  store i32 98, ptr %t532
  %t533 = mul i32 111, 4
  %t534 = getelementptr i8, ptr %t310, i32 %t533
  store i32 99, ptr %t534
  %t535 = mul i32 112, 4
  %t536 = getelementptr i8, ptr %t310, i32 %t535
  store i32 100, ptr %t536
  %t537 = mul i32 113, 4
  %t538 = getelementptr i8, ptr %t310, i32 %t537
  store i32 101, ptr %t538
  %t539 = mul i32 114, 4
  %t540 = getelementptr i8, ptr %t310, i32 %t539
  store i32 102, ptr %t540
  %t541 = mul i32 115, 4
  %t542 = getelementptr i8, ptr %t310, i32 %t541
  store i32 103, ptr %t542
  %t543 = mul i32 116, 4
  %t544 = getelementptr i8, ptr %t310, i32 %t543
  store i32 103, ptr %t544
  %t545 = mul i32 117, 4
  %t546 = getelementptr i8, ptr %t310, i32 %t545
  store i32 104, ptr %t546
  %t547 = mul i32 118, 4
  %t548 = getelementptr i8, ptr %t310, i32 %t547
  store i32 105, ptr %t548
  %t549 = mul i32 119, 4
  %t550 = getelementptr i8, ptr %t310, i32 %t549
  store i32 106, ptr %t550
  %t551 = mul i32 120, 4
  %t552 = getelementptr i8, ptr %t310, i32 %t551
  store i32 107, ptr %t552
  %t553 = mul i32 121, 4
  %t554 = getelementptr i8, ptr %t310, i32 %t553
  store i32 108, ptr %t554
  %t555 = mul i32 122, 4
  %t556 = getelementptr i8, ptr %t310, i32 %t555
  store i32 109, ptr %t556
  %t557 = mul i32 123, 4
  %t558 = getelementptr i8, ptr %t310, i32 %t557
  store i32 110, ptr %t558
  %t559 = mul i32 124, 4
  %t560 = getelementptr i8, ptr %t310, i32 %t559
  store i32 111, ptr %t560
  %t561 = mul i32 125, 4
  %t562 = getelementptr i8, ptr %t310, i32 %t561
  store i32 112, ptr %t562
  %t563 = mul i32 126, 4
  %t564 = getelementptr i8, ptr %t310, i32 %t563
  store i32 113, ptr %t564
  %t565 = mul i32 127, 4
  %t566 = getelementptr i8, ptr %t310, i32 %t565
  store i32 114, ptr %t566
  %t567 = mul i32 128, 4
  %t568 = getelementptr i8, ptr %t310, i32 %t567
  store i32 114, ptr %t568
  %t569 = mul i32 129, 4
  %t570 = getelementptr i8, ptr %t310, i32 %t569
  store i32 114, ptr %t570
  %t571 = mul i32 130, 4
  %t572 = getelementptr i8, ptr %t310, i32 %t571
  store i32 115, ptr %t572
  %t573 = mul i32 131, 4
  %t574 = getelementptr i8, ptr %t310, i32 %t573
  store i32 116, ptr %t574
  %t575 = mul i32 132, 4
  %t576 = getelementptr i8, ptr %t310, i32 %t575
  store i32 117, ptr %t576
  %t577 = mul i32 133, 4
  %t578 = getelementptr i8, ptr %t310, i32 %t577
  store i32 118, ptr %t578
  %t579 = mul i32 134, 4
  %t580 = getelementptr i8, ptr %t310, i32 %t579
  store i32 118, ptr %t580
  %t581 = mul i32 135, 4
  %t582 = getelementptr i8, ptr %t310, i32 %t581
  store i32 119, ptr %t582
  %t583 = mul i32 136, 4
  %t584 = getelementptr i8, ptr %t310, i32 %t583
  store i32 119, ptr %t584
  %t585 = mul i32 137, 4
  %t586 = getelementptr i8, ptr %t310, i32 %t585
  store i32 120, ptr %t586
  %t587 = mul i32 138, 4
  %t588 = getelementptr i8, ptr %t310, i32 %t587
  store i32 120, ptr %t588
  %t589 = mul i32 139, 4
  %t590 = getelementptr i8, ptr %t310, i32 %t589
  store i32 121, ptr %t590
  %t591 = mul i32 140, 4
  %t592 = getelementptr i8, ptr %t310, i32 %t591
  store i32 122, ptr %t592
  %t593 = mul i32 141, 4
  %t594 = getelementptr i8, ptr %t310, i32 %t593
  store i32 123, ptr %t594
  %t595 = mul i32 142, 4
  %t596 = getelementptr i8, ptr %t310, i32 %t595
  store i32 124, ptr %t596
  %t597 = mul i32 143, 4
  %t598 = getelementptr i8, ptr %t310, i32 %t597
  store i32 125, ptr %t598
  %t599 = mul i32 144, 4
  %t600 = getelementptr i8, ptr %t310, i32 %t599
  store i32 126, ptr %t600
  %t601 = mul i32 145, 4
  %t602 = getelementptr i8, ptr %t310, i32 %t601
  store i32 126, ptr %t602
  %t603 = mul i32 146, 4
  %t604 = getelementptr i8, ptr %t310, i32 %t603
  store i32 127, ptr %t604
  %t605 = mul i32 147, 4
  %t606 = getelementptr i8, ptr %t310, i32 %t605
  store i32 127, ptr %t606
  %t607 = mul i32 148, 4
  %t608 = getelementptr i8, ptr %t310, i32 %t607
  store i32 127, ptr %t608
  %t609 = mul i32 149, 4
  %t610 = getelementptr i8, ptr %t310, i32 %t609
  store i32 128, ptr %t610
  %fill_len.slot611 = alloca ptr
  %fill_len.owned611 = alloca i1
  store ptr %t307, ptr %fill_len.slot611
  store i1 true, ptr %fill_len.owned611
  %i.slot612 = alloca i32
  store i32 0, ptr %i.slot612
  br label %while.cond2
while.cond2:
  %t613 = load i32, ptr %i.slot612
  %t614 = icmp slt i32 %t613, 150
  br i1 %t614, label %while.body2, label %while.end2
while.body2:
  %t615 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t616 = load ptr, ptr %fill_values.slot306
  %t617 = load i32, ptr %i.slot612
  %t618 = load i64, ptr %t616
  %t619 = zext i32 %t617 to i64
  %t620 = icmp ult i64 %t619, %t618
  br i1 %t620, label %bounds.ok3, label %bounds.fail3
bounds.fail3:
  %t621 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t621)
  unreachable
bounds.ok3:
  %t622 = getelementptr inbounds i8, ptr %t616, i64 8
  %t623 = mul i32 %t617, 4
  %t624 = getelementptr i8, ptr %t622, i32 %t623
  %t625 = load i32, ptr %t624
  call void @set_insert$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t615, i32 %t625)
  %t626 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t627 = call i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t626)
  %t628 = load ptr, ptr %fill_len.slot611
  %t629 = load i32, ptr %i.slot612
  %t630 = load i64, ptr %t628
  %t631 = zext i32 %t629 to i64
  %t632 = icmp ult i64 %t631, %t630
  br i1 %t632, label %bounds.ok5, label %bounds.fail5
bounds.fail5:
  %t633 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t633)
  unreachable
bounds.ok5:
  %t634 = getelementptr inbounds i8, ptr %t628, i64 8
  %t635 = mul i32 %t629, 4
  %t636 = getelementptr i8, ptr %t634, i32 %t635
  %t637 = load i32, ptr %t636
  %t638 = icmp ne i32 %t627, %t637
  br i1 %t638, label %if.then4, label %if.else4
if.then4:
  %t639 = getelementptr inbounds { i32, [38 x i8] }, ptr @.str.4, i32 0, i32 1
  %t640 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t640, ptr %t639)
  %t641 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t641)
  call i32 @putchar(i32 10)
  %t642 = load i1, ptr %fill_len.owned611
  br i1 %t642, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t643 = load ptr, ptr %fill_len.slot611
  %t644 = load i64, ptr %t643
  call void @free(ptr %t643)
  br label %drop.local.end6
drop.local.end6:
  %t645 = load i1, ptr %fill_values.owned306
  br i1 %t645, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t646 = load ptr, ptr %fill_values.slot306
  %t647 = load i64, ptr %t646
  call void @free(ptr %t646)
  br label %drop.local.end7
drop.local.end7:
  %t648 = load i1, ptr %s.owned1
  br i1 %t648, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t649 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t649)
  br label %drop.local.end8
drop.local.end8:
  ret i32 110
if.else4:
  br label %if.end4
if.end4:
  %t650 = load i32, ptr %i.slot612
  %t651 = add i32 %t650, 1
  store i32 %t651, ptr %i.slot612
  br label %while.cond2
while.end2:
  %t652 = call ptr @malloc(i64 1208)
  %t653 = icmp ne ptr %t652, null
  br i1 %t653, label %alloc.ok9, label %alloc.fail9
alloc.fail9:
  %t654 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t654)
  unreachable
alloc.ok9:
  store i64 300, ptr %t652
  %t655 = getelementptr inbounds i8, ptr %t652, i64 8
  %t656 = mul i32 0, 4
  %t657 = getelementptr i8, ptr %t655, i32 %t656
  store i32 0, ptr %t657
  %t658 = mul i32 1, 4
  %t659 = getelementptr i8, ptr %t655, i32 %t658
  store i32 2, ptr %t659
  %t660 = mul i32 2, 4
  %t661 = getelementptr i8, ptr %t655, i32 %t660
  store i32 0, ptr %t661
  %t662 = mul i32 3, 4
  %t663 = getelementptr i8, ptr %t655, i32 %t662
  store i32 2, ptr %t663
  %t664 = mul i32 4, 4
  %t665 = getelementptr i8, ptr %t655, i32 %t664
  store i32 1, ptr %t665
  %t666 = mul i32 5, 4
  %t667 = getelementptr i8, ptr %t655, i32 %t666
  store i32 0, ptr %t667
  %t668 = mul i32 6, 4
  %t669 = getelementptr i8, ptr %t655, i32 %t668
  store i32 0, ptr %t669
  %t670 = mul i32 7, 4
  %t671 = getelementptr i8, ptr %t655, i32 %t670
  store i32 2, ptr %t671
  %t672 = mul i32 8, 4
  %t673 = getelementptr i8, ptr %t655, i32 %t672
  store i32 2, ptr %t673
  %t674 = mul i32 9, 4
  %t675 = getelementptr i8, ptr %t655, i32 %t674
  store i32 1, ptr %t675
  %t676 = mul i32 10, 4
  %t677 = getelementptr i8, ptr %t655, i32 %t676
  store i32 0, ptr %t677
  %t678 = mul i32 11, 4
  %t679 = getelementptr i8, ptr %t655, i32 %t678
  store i32 1, ptr %t679
  %t680 = mul i32 12, 4
  %t681 = getelementptr i8, ptr %t655, i32 %t680
  store i32 1, ptr %t681
  %t682 = mul i32 13, 4
  %t683 = getelementptr i8, ptr %t655, i32 %t682
  store i32 0, ptr %t683
  %t684 = mul i32 14, 4
  %t685 = getelementptr i8, ptr %t655, i32 %t684
  store i32 2, ptr %t685
  %t686 = mul i32 15, 4
  %t687 = getelementptr i8, ptr %t655, i32 %t686
  store i32 2, ptr %t687
  %t688 = mul i32 16, 4
  %t689 = getelementptr i8, ptr %t655, i32 %t688
  store i32 2, ptr %t689
  %t690 = mul i32 17, 4
  %t691 = getelementptr i8, ptr %t655, i32 %t690
  store i32 1, ptr %t691
  %t692 = mul i32 18, 4
  %t693 = getelementptr i8, ptr %t655, i32 %t692
  store i32 0, ptr %t693
  %t694 = mul i32 19, 4
  %t695 = getelementptr i8, ptr %t655, i32 %t694
  store i32 1, ptr %t695
  %t696 = mul i32 20, 4
  %t697 = getelementptr i8, ptr %t655, i32 %t696
  store i32 0, ptr %t697
  %t698 = mul i32 21, 4
  %t699 = getelementptr i8, ptr %t655, i32 %t698
  store i32 2, ptr %t699
  %t700 = mul i32 22, 4
  %t701 = getelementptr i8, ptr %t655, i32 %t700
  store i32 1, ptr %t701
  %t702 = mul i32 23, 4
  %t703 = getelementptr i8, ptr %t655, i32 %t702
  store i32 0, ptr %t703
  %t704 = mul i32 24, 4
  %t705 = getelementptr i8, ptr %t655, i32 %t704
  store i32 1, ptr %t705
  %t706 = mul i32 25, 4
  %t707 = getelementptr i8, ptr %t655, i32 %t706
  store i32 0, ptr %t707
  %t708 = mul i32 26, 4
  %t709 = getelementptr i8, ptr %t655, i32 %t708
  store i32 1, ptr %t709
  %t710 = mul i32 27, 4
  %t711 = getelementptr i8, ptr %t655, i32 %t710
  store i32 1, ptr %t711
  %t712 = mul i32 28, 4
  %t713 = getelementptr i8, ptr %t655, i32 %t712
  store i32 2, ptr %t713
  %t714 = mul i32 29, 4
  %t715 = getelementptr i8, ptr %t655, i32 %t714
  store i32 0, ptr %t715
  %t716 = mul i32 30, 4
  %t717 = getelementptr i8, ptr %t655, i32 %t716
  store i32 2, ptr %t717
  %t718 = mul i32 31, 4
  %t719 = getelementptr i8, ptr %t655, i32 %t718
  store i32 0, ptr %t719
  %t720 = mul i32 32, 4
  %t721 = getelementptr i8, ptr %t655, i32 %t720
  store i32 0, ptr %t721
  %t722 = mul i32 33, 4
  %t723 = getelementptr i8, ptr %t655, i32 %t722
  store i32 0, ptr %t723
  %t724 = mul i32 34, 4
  %t725 = getelementptr i8, ptr %t655, i32 %t724
  store i32 1, ptr %t725
  %t726 = mul i32 35, 4
  %t727 = getelementptr i8, ptr %t655, i32 %t726
  store i32 1, ptr %t727
  %t728 = mul i32 36, 4
  %t729 = getelementptr i8, ptr %t655, i32 %t728
  store i32 0, ptr %t729
  %t730 = mul i32 37, 4
  %t731 = getelementptr i8, ptr %t655, i32 %t730
  store i32 0, ptr %t731
  %t732 = mul i32 38, 4
  %t733 = getelementptr i8, ptr %t655, i32 %t732
  store i32 0, ptr %t733
  %t734 = mul i32 39, 4
  %t735 = getelementptr i8, ptr %t655, i32 %t734
  store i32 0, ptr %t735
  %t736 = mul i32 40, 4
  %t737 = getelementptr i8, ptr %t655, i32 %t736
  store i32 1, ptr %t737
  %t738 = mul i32 41, 4
  %t739 = getelementptr i8, ptr %t655, i32 %t738
  store i32 1, ptr %t739
  %t740 = mul i32 42, 4
  %t741 = getelementptr i8, ptr %t655, i32 %t740
  store i32 1, ptr %t741
  %t742 = mul i32 43, 4
  %t743 = getelementptr i8, ptr %t655, i32 %t742
  store i32 0, ptr %t743
  %t744 = mul i32 44, 4
  %t745 = getelementptr i8, ptr %t655, i32 %t744
  store i32 0, ptr %t745
  %t746 = mul i32 45, 4
  %t747 = getelementptr i8, ptr %t655, i32 %t746
  store i32 0, ptr %t747
  %t748 = mul i32 46, 4
  %t749 = getelementptr i8, ptr %t655, i32 %t748
  store i32 2, ptr %t749
  %t750 = mul i32 47, 4
  %t751 = getelementptr i8, ptr %t655, i32 %t750
  store i32 0, ptr %t751
  %t752 = mul i32 48, 4
  %t753 = getelementptr i8, ptr %t655, i32 %t752
  store i32 0, ptr %t753
  %t754 = mul i32 49, 4
  %t755 = getelementptr i8, ptr %t655, i32 %t754
  store i32 2, ptr %t755
  %t756 = mul i32 50, 4
  %t757 = getelementptr i8, ptr %t655, i32 %t756
  store i32 2, ptr %t757
  %t758 = mul i32 51, 4
  %t759 = getelementptr i8, ptr %t655, i32 %t758
  store i32 0, ptr %t759
  %t760 = mul i32 52, 4
  %t761 = getelementptr i8, ptr %t655, i32 %t760
  store i32 0, ptr %t761
  %t762 = mul i32 53, 4
  %t763 = getelementptr i8, ptr %t655, i32 %t762
  store i32 1, ptr %t763
  %t764 = mul i32 54, 4
  %t765 = getelementptr i8, ptr %t655, i32 %t764
  store i32 0, ptr %t765
  %t766 = mul i32 55, 4
  %t767 = getelementptr i8, ptr %t655, i32 %t766
  store i32 1, ptr %t767
  %t768 = mul i32 56, 4
  %t769 = getelementptr i8, ptr %t655, i32 %t768
  store i32 0, ptr %t769
  %t770 = mul i32 57, 4
  %t771 = getelementptr i8, ptr %t655, i32 %t770
  store i32 0, ptr %t771
  %t772 = mul i32 58, 4
  %t773 = getelementptr i8, ptr %t655, i32 %t772
  store i32 1, ptr %t773
  %t774 = mul i32 59, 4
  %t775 = getelementptr i8, ptr %t655, i32 %t774
  store i32 2, ptr %t775
  %t776 = mul i32 60, 4
  %t777 = getelementptr i8, ptr %t655, i32 %t776
  store i32 1, ptr %t777
  %t778 = mul i32 61, 4
  %t779 = getelementptr i8, ptr %t655, i32 %t778
  store i32 2, ptr %t779
  %t780 = mul i32 62, 4
  %t781 = getelementptr i8, ptr %t655, i32 %t780
  store i32 1, ptr %t781
  %t782 = mul i32 63, 4
  %t783 = getelementptr i8, ptr %t655, i32 %t782
  store i32 0, ptr %t783
  %t784 = mul i32 64, 4
  %t785 = getelementptr i8, ptr %t655, i32 %t784
  store i32 1, ptr %t785
  %t786 = mul i32 65, 4
  %t787 = getelementptr i8, ptr %t655, i32 %t786
  store i32 1, ptr %t787
  %t788 = mul i32 66, 4
  %t789 = getelementptr i8, ptr %t655, i32 %t788
  store i32 0, ptr %t789
  %t790 = mul i32 67, 4
  %t791 = getelementptr i8, ptr %t655, i32 %t790
  store i32 1, ptr %t791
  %t792 = mul i32 68, 4
  %t793 = getelementptr i8, ptr %t655, i32 %t792
  store i32 2, ptr %t793
  %t794 = mul i32 69, 4
  %t795 = getelementptr i8, ptr %t655, i32 %t794
  store i32 1, ptr %t795
  %t796 = mul i32 70, 4
  %t797 = getelementptr i8, ptr %t655, i32 %t796
  store i32 1, ptr %t797
  %t798 = mul i32 71, 4
  %t799 = getelementptr i8, ptr %t655, i32 %t798
  store i32 1, ptr %t799
  %t800 = mul i32 72, 4
  %t801 = getelementptr i8, ptr %t655, i32 %t800
  store i32 0, ptr %t801
  %t802 = mul i32 73, 4
  %t803 = getelementptr i8, ptr %t655, i32 %t802
  store i32 2, ptr %t803
  %t804 = mul i32 74, 4
  %t805 = getelementptr i8, ptr %t655, i32 %t804
  store i32 2, ptr %t805
  %t806 = mul i32 75, 4
  %t807 = getelementptr i8, ptr %t655, i32 %t806
  store i32 0, ptr %t807
  %t808 = mul i32 76, 4
  %t809 = getelementptr i8, ptr %t655, i32 %t808
  store i32 2, ptr %t809
  %t810 = mul i32 77, 4
  %t811 = getelementptr i8, ptr %t655, i32 %t810
  store i32 2, ptr %t811
  %t812 = mul i32 78, 4
  %t813 = getelementptr i8, ptr %t655, i32 %t812
  store i32 2, ptr %t813
  %t814 = mul i32 79, 4
  %t815 = getelementptr i8, ptr %t655, i32 %t814
  store i32 1, ptr %t815
  %t816 = mul i32 80, 4
  %t817 = getelementptr i8, ptr %t655, i32 %t816
  store i32 0, ptr %t817
  %t818 = mul i32 81, 4
  %t819 = getelementptr i8, ptr %t655, i32 %t818
  store i32 1, ptr %t819
  %t820 = mul i32 82, 4
  %t821 = getelementptr i8, ptr %t655, i32 %t820
  store i32 0, ptr %t821
  %t822 = mul i32 83, 4
  %t823 = getelementptr i8, ptr %t655, i32 %t822
  store i32 2, ptr %t823
  %t824 = mul i32 84, 4
  %t825 = getelementptr i8, ptr %t655, i32 %t824
  store i32 0, ptr %t825
  %t826 = mul i32 85, 4
  %t827 = getelementptr i8, ptr %t655, i32 %t826
  store i32 0, ptr %t827
  %t828 = mul i32 86, 4
  %t829 = getelementptr i8, ptr %t655, i32 %t828
  store i32 0, ptr %t829
  %t830 = mul i32 87, 4
  %t831 = getelementptr i8, ptr %t655, i32 %t830
  store i32 1, ptr %t831
  %t832 = mul i32 88, 4
  %t833 = getelementptr i8, ptr %t655, i32 %t832
  store i32 1, ptr %t833
  %t834 = mul i32 89, 4
  %t835 = getelementptr i8, ptr %t655, i32 %t834
  store i32 2, ptr %t835
  %t836 = mul i32 90, 4
  %t837 = getelementptr i8, ptr %t655, i32 %t836
  store i32 1, ptr %t837
  %t838 = mul i32 91, 4
  %t839 = getelementptr i8, ptr %t655, i32 %t838
  store i32 1, ptr %t839
  %t840 = mul i32 92, 4
  %t841 = getelementptr i8, ptr %t655, i32 %t840
  store i32 0, ptr %t841
  %t842 = mul i32 93, 4
  %t843 = getelementptr i8, ptr %t655, i32 %t842
  store i32 2, ptr %t843
  %t844 = mul i32 94, 4
  %t845 = getelementptr i8, ptr %t655, i32 %t844
  store i32 2, ptr %t845
  %t846 = mul i32 95, 4
  %t847 = getelementptr i8, ptr %t655, i32 %t846
  store i32 0, ptr %t847
  %t848 = mul i32 96, 4
  %t849 = getelementptr i8, ptr %t655, i32 %t848
  store i32 0, ptr %t849
  %t850 = mul i32 97, 4
  %t851 = getelementptr i8, ptr %t655, i32 %t850
  store i32 0, ptr %t851
  %t852 = mul i32 98, 4
  %t853 = getelementptr i8, ptr %t655, i32 %t852
  store i32 0, ptr %t853
  %t854 = mul i32 99, 4
  %t855 = getelementptr i8, ptr %t655, i32 %t854
  store i32 2, ptr %t855
  %t856 = mul i32 100, 4
  %t857 = getelementptr i8, ptr %t655, i32 %t856
  store i32 0, ptr %t857
  %t858 = mul i32 101, 4
  %t859 = getelementptr i8, ptr %t655, i32 %t858
  store i32 2, ptr %t859
  %t860 = mul i32 102, 4
  %t861 = getelementptr i8, ptr %t655, i32 %t860
  store i32 2, ptr %t861
  %t862 = mul i32 103, 4
  %t863 = getelementptr i8, ptr %t655, i32 %t862
  store i32 2, ptr %t863
  %t864 = mul i32 104, 4
  %t865 = getelementptr i8, ptr %t655, i32 %t864
  store i32 0, ptr %t865
  %t866 = mul i32 105, 4
  %t867 = getelementptr i8, ptr %t655, i32 %t866
  store i32 2, ptr %t867
  %t868 = mul i32 106, 4
  %t869 = getelementptr i8, ptr %t655, i32 %t868
  store i32 2, ptr %t869
  %t870 = mul i32 107, 4
  %t871 = getelementptr i8, ptr %t655, i32 %t870
  store i32 1, ptr %t871
  %t872 = mul i32 108, 4
  %t873 = getelementptr i8, ptr %t655, i32 %t872
  store i32 0, ptr %t873
  %t874 = mul i32 109, 4
  %t875 = getelementptr i8, ptr %t655, i32 %t874
  store i32 2, ptr %t875
  %t876 = mul i32 110, 4
  %t877 = getelementptr i8, ptr %t655, i32 %t876
  store i32 1, ptr %t877
  %t878 = mul i32 111, 4
  %t879 = getelementptr i8, ptr %t655, i32 %t878
  store i32 0, ptr %t879
  %t880 = mul i32 112, 4
  %t881 = getelementptr i8, ptr %t655, i32 %t880
  store i32 0, ptr %t881
  %t882 = mul i32 113, 4
  %t883 = getelementptr i8, ptr %t655, i32 %t882
  store i32 2, ptr %t883
  %t884 = mul i32 114, 4
  %t885 = getelementptr i8, ptr %t655, i32 %t884
  store i32 2, ptr %t885
  %t886 = mul i32 115, 4
  %t887 = getelementptr i8, ptr %t655, i32 %t886
  store i32 0, ptr %t887
  %t888 = mul i32 116, 4
  %t889 = getelementptr i8, ptr %t655, i32 %t888
  store i32 1, ptr %t889
  %t890 = mul i32 117, 4
  %t891 = getelementptr i8, ptr %t655, i32 %t890
  store i32 2, ptr %t891
  %t892 = mul i32 118, 4
  %t893 = getelementptr i8, ptr %t655, i32 %t892
  store i32 0, ptr %t893
  %t894 = mul i32 119, 4
  %t895 = getelementptr i8, ptr %t655, i32 %t894
  store i32 1, ptr %t895
  %t896 = mul i32 120, 4
  %t897 = getelementptr i8, ptr %t655, i32 %t896
  store i32 0, ptr %t897
  %t898 = mul i32 121, 4
  %t899 = getelementptr i8, ptr %t655, i32 %t898
  store i32 1, ptr %t899
  %t900 = mul i32 122, 4
  %t901 = getelementptr i8, ptr %t655, i32 %t900
  store i32 0, ptr %t901
  %t902 = mul i32 123, 4
  %t903 = getelementptr i8, ptr %t655, i32 %t902
  store i32 0, ptr %t903
  %t904 = mul i32 124, 4
  %t905 = getelementptr i8, ptr %t655, i32 %t904
  store i32 1, ptr %t905
  %t906 = mul i32 125, 4
  %t907 = getelementptr i8, ptr %t655, i32 %t906
  store i32 1, ptr %t907
  %t908 = mul i32 126, 4
  %t909 = getelementptr i8, ptr %t655, i32 %t908
  store i32 2, ptr %t909
  %t910 = mul i32 127, 4
  %t911 = getelementptr i8, ptr %t655, i32 %t910
  store i32 0, ptr %t911
  %t912 = mul i32 128, 4
  %t913 = getelementptr i8, ptr %t655, i32 %t912
  store i32 1, ptr %t913
  %t914 = mul i32 129, 4
  %t915 = getelementptr i8, ptr %t655, i32 %t914
  store i32 0, ptr %t915
  %t916 = mul i32 130, 4
  %t917 = getelementptr i8, ptr %t655, i32 %t916
  store i32 1, ptr %t917
  %t918 = mul i32 131, 4
  %t919 = getelementptr i8, ptr %t655, i32 %t918
  store i32 0, ptr %t919
  %t920 = mul i32 132, 4
  %t921 = getelementptr i8, ptr %t655, i32 %t920
  store i32 1, ptr %t921
  %t922 = mul i32 133, 4
  %t923 = getelementptr i8, ptr %t655, i32 %t922
  store i32 0, ptr %t923
  %t924 = mul i32 134, 4
  %t925 = getelementptr i8, ptr %t655, i32 %t924
  store i32 2, ptr %t925
  %t926 = mul i32 135, 4
  %t927 = getelementptr i8, ptr %t655, i32 %t926
  store i32 1, ptr %t927
  %t928 = mul i32 136, 4
  %t929 = getelementptr i8, ptr %t655, i32 %t928
  store i32 0, ptr %t929
  %t930 = mul i32 137, 4
  %t931 = getelementptr i8, ptr %t655, i32 %t930
  store i32 0, ptr %t931
  %t932 = mul i32 138, 4
  %t933 = getelementptr i8, ptr %t655, i32 %t932
  store i32 1, ptr %t933
  %t934 = mul i32 139, 4
  %t935 = getelementptr i8, ptr %t655, i32 %t934
  store i32 2, ptr %t935
  %t936 = mul i32 140, 4
  %t937 = getelementptr i8, ptr %t655, i32 %t936
  store i32 0, ptr %t937
  %t938 = mul i32 141, 4
  %t939 = getelementptr i8, ptr %t655, i32 %t938
  store i32 2, ptr %t939
  %t940 = mul i32 142, 4
  %t941 = getelementptr i8, ptr %t655, i32 %t940
  store i32 0, ptr %t941
  %t942 = mul i32 143, 4
  %t943 = getelementptr i8, ptr %t655, i32 %t942
  store i32 2, ptr %t943
  %t944 = mul i32 144, 4
  %t945 = getelementptr i8, ptr %t655, i32 %t944
  store i32 0, ptr %t945
  %t946 = mul i32 145, 4
  %t947 = getelementptr i8, ptr %t655, i32 %t946
  store i32 0, ptr %t947
  %t948 = mul i32 146, 4
  %t949 = getelementptr i8, ptr %t655, i32 %t948
  store i32 1, ptr %t949
  %t950 = mul i32 147, 4
  %t951 = getelementptr i8, ptr %t655, i32 %t950
  store i32 2, ptr %t951
  %t952 = mul i32 148, 4
  %t953 = getelementptr i8, ptr %t655, i32 %t952
  store i32 1, ptr %t953
  %t954 = mul i32 149, 4
  %t955 = getelementptr i8, ptr %t655, i32 %t954
  store i32 1, ptr %t955
  %t956 = mul i32 150, 4
  %t957 = getelementptr i8, ptr %t655, i32 %t956
  store i32 1, ptr %t957
  %t958 = mul i32 151, 4
  %t959 = getelementptr i8, ptr %t655, i32 %t958
  store i32 0, ptr %t959
  %t960 = mul i32 152, 4
  %t961 = getelementptr i8, ptr %t655, i32 %t960
  store i32 1, ptr %t961
  %t962 = mul i32 153, 4
  %t963 = getelementptr i8, ptr %t655, i32 %t962
  store i32 0, ptr %t963
  %t964 = mul i32 154, 4
  %t965 = getelementptr i8, ptr %t655, i32 %t964
  store i32 1, ptr %t965
  %t966 = mul i32 155, 4
  %t967 = getelementptr i8, ptr %t655, i32 %t966
  store i32 0, ptr %t967
  %t968 = mul i32 156, 4
  %t969 = getelementptr i8, ptr %t655, i32 %t968
  store i32 1, ptr %t969
  %t970 = mul i32 157, 4
  %t971 = getelementptr i8, ptr %t655, i32 %t970
  store i32 2, ptr %t971
  %t972 = mul i32 158, 4
  %t973 = getelementptr i8, ptr %t655, i32 %t972
  store i32 2, ptr %t973
  %t974 = mul i32 159, 4
  %t975 = getelementptr i8, ptr %t655, i32 %t974
  store i32 0, ptr %t975
  %t976 = mul i32 160, 4
  %t977 = getelementptr i8, ptr %t655, i32 %t976
  store i32 1, ptr %t977
  %t978 = mul i32 161, 4
  %t979 = getelementptr i8, ptr %t655, i32 %t978
  store i32 0, ptr %t979
  %t980 = mul i32 162, 4
  %t981 = getelementptr i8, ptr %t655, i32 %t980
  store i32 2, ptr %t981
  %t982 = mul i32 163, 4
  %t983 = getelementptr i8, ptr %t655, i32 %t982
  store i32 0, ptr %t983
  %t984 = mul i32 164, 4
  %t985 = getelementptr i8, ptr %t655, i32 %t984
  store i32 1, ptr %t985
  %t986 = mul i32 165, 4
  %t987 = getelementptr i8, ptr %t655, i32 %t986
  store i32 0, ptr %t987
  %t988 = mul i32 166, 4
  %t989 = getelementptr i8, ptr %t655, i32 %t988
  store i32 2, ptr %t989
  %t990 = mul i32 167, 4
  %t991 = getelementptr i8, ptr %t655, i32 %t990
  store i32 2, ptr %t991
  %t992 = mul i32 168, 4
  %t993 = getelementptr i8, ptr %t655, i32 %t992
  store i32 0, ptr %t993
  %t994 = mul i32 169, 4
  %t995 = getelementptr i8, ptr %t655, i32 %t994
  store i32 1, ptr %t995
  %t996 = mul i32 170, 4
  %t997 = getelementptr i8, ptr %t655, i32 %t996
  store i32 0, ptr %t997
  %t998 = mul i32 171, 4
  %t999 = getelementptr i8, ptr %t655, i32 %t998
  store i32 1, ptr %t999
  %t1000 = mul i32 172, 4
  %t1001 = getelementptr i8, ptr %t655, i32 %t1000
  store i32 0, ptr %t1001
  %t1002 = mul i32 173, 4
  %t1003 = getelementptr i8, ptr %t655, i32 %t1002
  store i32 1, ptr %t1003
  %t1004 = mul i32 174, 4
  %t1005 = getelementptr i8, ptr %t655, i32 %t1004
  store i32 2, ptr %t1005
  %t1006 = mul i32 175, 4
  %t1007 = getelementptr i8, ptr %t655, i32 %t1006
  store i32 1, ptr %t1007
  %t1008 = mul i32 176, 4
  %t1009 = getelementptr i8, ptr %t655, i32 %t1008
  store i32 1, ptr %t1009
  %t1010 = mul i32 177, 4
  %t1011 = getelementptr i8, ptr %t655, i32 %t1010
  store i32 0, ptr %t1011
  %t1012 = mul i32 178, 4
  %t1013 = getelementptr i8, ptr %t655, i32 %t1012
  store i32 1, ptr %t1013
  %t1014 = mul i32 179, 4
  %t1015 = getelementptr i8, ptr %t655, i32 %t1014
  store i32 0, ptr %t1015
  %t1016 = mul i32 180, 4
  %t1017 = getelementptr i8, ptr %t655, i32 %t1016
  store i32 1, ptr %t1017
  %t1018 = mul i32 181, 4
  %t1019 = getelementptr i8, ptr %t655, i32 %t1018
  store i32 2, ptr %t1019
  %t1020 = mul i32 182, 4
  %t1021 = getelementptr i8, ptr %t655, i32 %t1020
  store i32 2, ptr %t1021
  %t1022 = mul i32 183, 4
  %t1023 = getelementptr i8, ptr %t655, i32 %t1022
  store i32 0, ptr %t1023
  %t1024 = mul i32 184, 4
  %t1025 = getelementptr i8, ptr %t655, i32 %t1024
  store i32 2, ptr %t1025
  %t1026 = mul i32 185, 4
  %t1027 = getelementptr i8, ptr %t655, i32 %t1026
  store i32 0, ptr %t1027
  %t1028 = mul i32 186, 4
  %t1029 = getelementptr i8, ptr %t655, i32 %t1028
  store i32 2, ptr %t1029
  %t1030 = mul i32 187, 4
  %t1031 = getelementptr i8, ptr %t655, i32 %t1030
  store i32 1, ptr %t1031
  %t1032 = mul i32 188, 4
  %t1033 = getelementptr i8, ptr %t655, i32 %t1032
  store i32 1, ptr %t1033
  %t1034 = mul i32 189, 4
  %t1035 = getelementptr i8, ptr %t655, i32 %t1034
  store i32 2, ptr %t1035
  %t1036 = mul i32 190, 4
  %t1037 = getelementptr i8, ptr %t655, i32 %t1036
  store i32 2, ptr %t1037
  %t1038 = mul i32 191, 4
  %t1039 = getelementptr i8, ptr %t655, i32 %t1038
  store i32 2, ptr %t1039
  %t1040 = mul i32 192, 4
  %t1041 = getelementptr i8, ptr %t655, i32 %t1040
  store i32 2, ptr %t1041
  %t1042 = mul i32 193, 4
  %t1043 = getelementptr i8, ptr %t655, i32 %t1042
  store i32 0, ptr %t1043
  %t1044 = mul i32 194, 4
  %t1045 = getelementptr i8, ptr %t655, i32 %t1044
  store i32 0, ptr %t1045
  %t1046 = mul i32 195, 4
  %t1047 = getelementptr i8, ptr %t655, i32 %t1046
  store i32 1, ptr %t1047
  %t1048 = mul i32 196, 4
  %t1049 = getelementptr i8, ptr %t655, i32 %t1048
  store i32 1, ptr %t1049
  %t1050 = mul i32 197, 4
  %t1051 = getelementptr i8, ptr %t655, i32 %t1050
  store i32 0, ptr %t1051
  %t1052 = mul i32 198, 4
  %t1053 = getelementptr i8, ptr %t655, i32 %t1052
  store i32 1, ptr %t1053
  %t1054 = mul i32 199, 4
  %t1055 = getelementptr i8, ptr %t655, i32 %t1054
  store i32 2, ptr %t1055
  %t1056 = mul i32 200, 4
  %t1057 = getelementptr i8, ptr %t655, i32 %t1056
  store i32 0, ptr %t1057
  %t1058 = mul i32 201, 4
  %t1059 = getelementptr i8, ptr %t655, i32 %t1058
  store i32 0, ptr %t1059
  %t1060 = mul i32 202, 4
  %t1061 = getelementptr i8, ptr %t655, i32 %t1060
  store i32 2, ptr %t1061
  %t1062 = mul i32 203, 4
  %t1063 = getelementptr i8, ptr %t655, i32 %t1062
  store i32 0, ptr %t1063
  %t1064 = mul i32 204, 4
  %t1065 = getelementptr i8, ptr %t655, i32 %t1064
  store i32 2, ptr %t1065
  %t1066 = mul i32 205, 4
  %t1067 = getelementptr i8, ptr %t655, i32 %t1066
  store i32 2, ptr %t1067
  %t1068 = mul i32 206, 4
  %t1069 = getelementptr i8, ptr %t655, i32 %t1068
  store i32 2, ptr %t1069
  %t1070 = mul i32 207, 4
  %t1071 = getelementptr i8, ptr %t655, i32 %t1070
  store i32 1, ptr %t1071
  %t1072 = mul i32 208, 4
  %t1073 = getelementptr i8, ptr %t655, i32 %t1072
  store i32 2, ptr %t1073
  %t1074 = mul i32 209, 4
  %t1075 = getelementptr i8, ptr %t655, i32 %t1074
  store i32 0, ptr %t1075
  %t1076 = mul i32 210, 4
  %t1077 = getelementptr i8, ptr %t655, i32 %t1076
  store i32 2, ptr %t1077
  %t1078 = mul i32 211, 4
  %t1079 = getelementptr i8, ptr %t655, i32 %t1078
  store i32 1, ptr %t1079
  %t1080 = mul i32 212, 4
  %t1081 = getelementptr i8, ptr %t655, i32 %t1080
  store i32 0, ptr %t1081
  %t1082 = mul i32 213, 4
  %t1083 = getelementptr i8, ptr %t655, i32 %t1082
  store i32 0, ptr %t1083
  %t1084 = mul i32 214, 4
  %t1085 = getelementptr i8, ptr %t655, i32 %t1084
  store i32 0, ptr %t1085
  %t1086 = mul i32 215, 4
  %t1087 = getelementptr i8, ptr %t655, i32 %t1086
  store i32 2, ptr %t1087
  %t1088 = mul i32 216, 4
  %t1089 = getelementptr i8, ptr %t655, i32 %t1088
  store i32 2, ptr %t1089
  %t1090 = mul i32 217, 4
  %t1091 = getelementptr i8, ptr %t655, i32 %t1090
  store i32 2, ptr %t1091
  %t1092 = mul i32 218, 4
  %t1093 = getelementptr i8, ptr %t655, i32 %t1092
  store i32 0, ptr %t1093
  %t1094 = mul i32 219, 4
  %t1095 = getelementptr i8, ptr %t655, i32 %t1094
  store i32 1, ptr %t1095
  %t1096 = mul i32 220, 4
  %t1097 = getelementptr i8, ptr %t655, i32 %t1096
  store i32 0, ptr %t1097
  %t1098 = mul i32 221, 4
  %t1099 = getelementptr i8, ptr %t655, i32 %t1098
  store i32 2, ptr %t1099
  %t1100 = mul i32 222, 4
  %t1101 = getelementptr i8, ptr %t655, i32 %t1100
  store i32 1, ptr %t1101
  %t1102 = mul i32 223, 4
  %t1103 = getelementptr i8, ptr %t655, i32 %t1102
  store i32 2, ptr %t1103
  %t1104 = mul i32 224, 4
  %t1105 = getelementptr i8, ptr %t655, i32 %t1104
  store i32 0, ptr %t1105
  %t1106 = mul i32 225, 4
  %t1107 = getelementptr i8, ptr %t655, i32 %t1106
  store i32 2, ptr %t1107
  %t1108 = mul i32 226, 4
  %t1109 = getelementptr i8, ptr %t655, i32 %t1108
  store i32 1, ptr %t1109
  %t1110 = mul i32 227, 4
  %t1111 = getelementptr i8, ptr %t655, i32 %t1110
  store i32 1, ptr %t1111
  %t1112 = mul i32 228, 4
  %t1113 = getelementptr i8, ptr %t655, i32 %t1112
  store i32 0, ptr %t1113
  %t1114 = mul i32 229, 4
  %t1115 = getelementptr i8, ptr %t655, i32 %t1114
  store i32 0, ptr %t1115
  %t1116 = mul i32 230, 4
  %t1117 = getelementptr i8, ptr %t655, i32 %t1116
  store i32 0, ptr %t1117
  %t1118 = mul i32 231, 4
  %t1119 = getelementptr i8, ptr %t655, i32 %t1118
  store i32 1, ptr %t1119
  %t1120 = mul i32 232, 4
  %t1121 = getelementptr i8, ptr %t655, i32 %t1120
  store i32 2, ptr %t1121
  %t1122 = mul i32 233, 4
  %t1123 = getelementptr i8, ptr %t655, i32 %t1122
  store i32 0, ptr %t1123
  %t1124 = mul i32 234, 4
  %t1125 = getelementptr i8, ptr %t655, i32 %t1124
  store i32 2, ptr %t1125
  %t1126 = mul i32 235, 4
  %t1127 = getelementptr i8, ptr %t655, i32 %t1126
  store i32 2, ptr %t1127
  %t1128 = mul i32 236, 4
  %t1129 = getelementptr i8, ptr %t655, i32 %t1128
  store i32 2, ptr %t1129
  %t1130 = mul i32 237, 4
  %t1131 = getelementptr i8, ptr %t655, i32 %t1130
  store i32 0, ptr %t1131
  %t1132 = mul i32 238, 4
  %t1133 = getelementptr i8, ptr %t655, i32 %t1132
  store i32 1, ptr %t1133
  %t1134 = mul i32 239, 4
  %t1135 = getelementptr i8, ptr %t655, i32 %t1134
  store i32 1, ptr %t1135
  %t1136 = mul i32 240, 4
  %t1137 = getelementptr i8, ptr %t655, i32 %t1136
  store i32 2, ptr %t1137
  %t1138 = mul i32 241, 4
  %t1139 = getelementptr i8, ptr %t655, i32 %t1138
  store i32 1, ptr %t1139
  %t1140 = mul i32 242, 4
  %t1141 = getelementptr i8, ptr %t655, i32 %t1140
  store i32 0, ptr %t1141
  %t1142 = mul i32 243, 4
  %t1143 = getelementptr i8, ptr %t655, i32 %t1142
  store i32 2, ptr %t1143
  %t1144 = mul i32 244, 4
  %t1145 = getelementptr i8, ptr %t655, i32 %t1144
  store i32 0, ptr %t1145
  %t1146 = mul i32 245, 4
  %t1147 = getelementptr i8, ptr %t655, i32 %t1146
  store i32 2, ptr %t1147
  %t1148 = mul i32 246, 4
  %t1149 = getelementptr i8, ptr %t655, i32 %t1148
  store i32 1, ptr %t1149
  %t1150 = mul i32 247, 4
  %t1151 = getelementptr i8, ptr %t655, i32 %t1150
  store i32 2, ptr %t1151
  %t1152 = mul i32 248, 4
  %t1153 = getelementptr i8, ptr %t655, i32 %t1152
  store i32 1, ptr %t1153
  %t1154 = mul i32 249, 4
  %t1155 = getelementptr i8, ptr %t655, i32 %t1154
  store i32 1, ptr %t1155
  %t1156 = mul i32 250, 4
  %t1157 = getelementptr i8, ptr %t655, i32 %t1156
  store i32 1, ptr %t1157
  %t1158 = mul i32 251, 4
  %t1159 = getelementptr i8, ptr %t655, i32 %t1158
  store i32 2, ptr %t1159
  %t1160 = mul i32 252, 4
  %t1161 = getelementptr i8, ptr %t655, i32 %t1160
  store i32 1, ptr %t1161
  %t1162 = mul i32 253, 4
  %t1163 = getelementptr i8, ptr %t655, i32 %t1162
  store i32 2, ptr %t1163
  %t1164 = mul i32 254, 4
  %t1165 = getelementptr i8, ptr %t655, i32 %t1164
  store i32 2, ptr %t1165
  %t1166 = mul i32 255, 4
  %t1167 = getelementptr i8, ptr %t655, i32 %t1166
  store i32 0, ptr %t1167
  %t1168 = mul i32 256, 4
  %t1169 = getelementptr i8, ptr %t655, i32 %t1168
  store i32 2, ptr %t1169
  %t1170 = mul i32 257, 4
  %t1171 = getelementptr i8, ptr %t655, i32 %t1170
  store i32 1, ptr %t1171
  %t1172 = mul i32 258, 4
  %t1173 = getelementptr i8, ptr %t655, i32 %t1172
  store i32 2, ptr %t1173
  %t1174 = mul i32 259, 4
  %t1175 = getelementptr i8, ptr %t655, i32 %t1174
  store i32 1, ptr %t1175
  %t1176 = mul i32 260, 4
  %t1177 = getelementptr i8, ptr %t655, i32 %t1176
  store i32 0, ptr %t1177
  %t1178 = mul i32 261, 4
  %t1179 = getelementptr i8, ptr %t655, i32 %t1178
  store i32 0, ptr %t1179
  %t1180 = mul i32 262, 4
  %t1181 = getelementptr i8, ptr %t655, i32 %t1180
  store i32 0, ptr %t1181
  %t1182 = mul i32 263, 4
  %t1183 = getelementptr i8, ptr %t655, i32 %t1182
  store i32 2, ptr %t1183
  %t1184 = mul i32 264, 4
  %t1185 = getelementptr i8, ptr %t655, i32 %t1184
  store i32 2, ptr %t1185
  %t1186 = mul i32 265, 4
  %t1187 = getelementptr i8, ptr %t655, i32 %t1186
  store i32 0, ptr %t1187
  %t1188 = mul i32 266, 4
  %t1189 = getelementptr i8, ptr %t655, i32 %t1188
  store i32 0, ptr %t1189
  %t1190 = mul i32 267, 4
  %t1191 = getelementptr i8, ptr %t655, i32 %t1190
  store i32 2, ptr %t1191
  %t1192 = mul i32 268, 4
  %t1193 = getelementptr i8, ptr %t655, i32 %t1192
  store i32 0, ptr %t1193
  %t1194 = mul i32 269, 4
  %t1195 = getelementptr i8, ptr %t655, i32 %t1194
  store i32 1, ptr %t1195
  %t1196 = mul i32 270, 4
  %t1197 = getelementptr i8, ptr %t655, i32 %t1196
  store i32 0, ptr %t1197
  %t1198 = mul i32 271, 4
  %t1199 = getelementptr i8, ptr %t655, i32 %t1198
  store i32 2, ptr %t1199
  %t1200 = mul i32 272, 4
  %t1201 = getelementptr i8, ptr %t655, i32 %t1200
  store i32 0, ptr %t1201
  %t1202 = mul i32 273, 4
  %t1203 = getelementptr i8, ptr %t655, i32 %t1202
  store i32 1, ptr %t1203
  %t1204 = mul i32 274, 4
  %t1205 = getelementptr i8, ptr %t655, i32 %t1204
  store i32 0, ptr %t1205
  %t1206 = mul i32 275, 4
  %t1207 = getelementptr i8, ptr %t655, i32 %t1206
  store i32 1, ptr %t1207
  %t1208 = mul i32 276, 4
  %t1209 = getelementptr i8, ptr %t655, i32 %t1208
  store i32 0, ptr %t1209
  %t1210 = mul i32 277, 4
  %t1211 = getelementptr i8, ptr %t655, i32 %t1210
  store i32 0, ptr %t1211
  %t1212 = mul i32 278, 4
  %t1213 = getelementptr i8, ptr %t655, i32 %t1212
  store i32 1, ptr %t1213
  %t1214 = mul i32 279, 4
  %t1215 = getelementptr i8, ptr %t655, i32 %t1214
  store i32 1, ptr %t1215
  %t1216 = mul i32 280, 4
  %t1217 = getelementptr i8, ptr %t655, i32 %t1216
  store i32 1, ptr %t1217
  %t1218 = mul i32 281, 4
  %t1219 = getelementptr i8, ptr %t655, i32 %t1218
  store i32 1, ptr %t1219
  %t1220 = mul i32 282, 4
  %t1221 = getelementptr i8, ptr %t655, i32 %t1220
  store i32 1, ptr %t1221
  %t1222 = mul i32 283, 4
  %t1223 = getelementptr i8, ptr %t655, i32 %t1222
  store i32 0, ptr %t1223
  %t1224 = mul i32 284, 4
  %t1225 = getelementptr i8, ptr %t655, i32 %t1224
  store i32 2, ptr %t1225
  %t1226 = mul i32 285, 4
  %t1227 = getelementptr i8, ptr %t655, i32 %t1226
  store i32 2, ptr %t1227
  %t1228 = mul i32 286, 4
  %t1229 = getelementptr i8, ptr %t655, i32 %t1228
  store i32 1, ptr %t1229
  %t1230 = mul i32 287, 4
  %t1231 = getelementptr i8, ptr %t655, i32 %t1230
  store i32 0, ptr %t1231
  %t1232 = mul i32 288, 4
  %t1233 = getelementptr i8, ptr %t655, i32 %t1232
  store i32 0, ptr %t1233
  %t1234 = mul i32 289, 4
  %t1235 = getelementptr i8, ptr %t655, i32 %t1234
  store i32 0, ptr %t1235
  %t1236 = mul i32 290, 4
  %t1237 = getelementptr i8, ptr %t655, i32 %t1236
  store i32 1, ptr %t1237
  %t1238 = mul i32 291, 4
  %t1239 = getelementptr i8, ptr %t655, i32 %t1238
  store i32 0, ptr %t1239
  %t1240 = mul i32 292, 4
  %t1241 = getelementptr i8, ptr %t655, i32 %t1240
  store i32 0, ptr %t1241
  %t1242 = mul i32 293, 4
  %t1243 = getelementptr i8, ptr %t655, i32 %t1242
  store i32 2, ptr %t1243
  %t1244 = mul i32 294, 4
  %t1245 = getelementptr i8, ptr %t655, i32 %t1244
  store i32 1, ptr %t1245
  %t1246 = mul i32 295, 4
  %t1247 = getelementptr i8, ptr %t655, i32 %t1246
  store i32 1, ptr %t1247
  %t1248 = mul i32 296, 4
  %t1249 = getelementptr i8, ptr %t655, i32 %t1248
  store i32 2, ptr %t1249
  %t1250 = mul i32 297, 4
  %t1251 = getelementptr i8, ptr %t655, i32 %t1250
  store i32 1, ptr %t1251
  %t1252 = mul i32 298, 4
  %t1253 = getelementptr i8, ptr %t655, i32 %t1252
  store i32 0, ptr %t1253
  %t1254 = mul i32 299, 4
  %t1255 = getelementptr i8, ptr %t655, i32 %t1254
  store i32 0, ptr %t1255
  %ops.slot1256 = alloca ptr
  %ops.owned1256 = alloca i1
  store ptr %t652, ptr %ops.slot1256
  store i1 true, ptr %ops.owned1256
  %t1257 = call ptr @malloc(i64 1208)
  %t1258 = icmp ne ptr %t1257, null
  br i1 %t1258, label %alloc.ok10, label %alloc.fail10
alloc.fail10:
  %t1259 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1259)
  unreachable
alloc.ok10:
  store i64 300, ptr %t1257
  %t1260 = getelementptr inbounds i8, ptr %t1257, i64 8
  %t1261 = mul i32 0, 4
  %t1262 = getelementptr i8, ptr %t1260, i32 %t1261
  store i32 213, ptr %t1262
  %t1263 = mul i32 1, 4
  %t1264 = getelementptr i8, ptr %t1260, i32 %t1263
  store i32 373, ptr %t1264
  %t1265 = mul i32 2, 4
  %t1266 = getelementptr i8, ptr %t1260, i32 %t1265
  store i32 82, ptr %t1266
  %t1267 = mul i32 3, 4
  %t1268 = getelementptr i8, ptr %t1260, i32 %t1267
  store i32 249, ptr %t1268
  %t1269 = mul i32 4, 4
  %t1270 = getelementptr i8, ptr %t1260, i32 %t1269
  store i32 301, ptr %t1270
  %t1271 = mul i32 5, 4
  %t1272 = getelementptr i8, ptr %t1260, i32 %t1271
  store i32 187, ptr %t1272
  %t1273 = mul i32 6, 4
  %t1274 = getelementptr i8, ptr %t1260, i32 %t1273
  store i32 252, ptr %t1274
  %t1275 = mul i32 7, 4
  %t1276 = getelementptr i8, ptr %t1260, i32 %t1275
  store i32 364, ptr %t1276
  %t1277 = mul i32 8, 4
  %t1278 = getelementptr i8, ptr %t1260, i32 %t1277
  store i32 233, ptr %t1278
  %t1279 = mul i32 9, 4
  %t1280 = getelementptr i8, ptr %t1260, i32 %t1279
  store i32 82, ptr %t1280
  %t1281 = mul i32 10, 4
  %t1282 = getelementptr i8, ptr %t1260, i32 %t1281
  store i32 373, ptr %t1282
  %t1283 = mul i32 11, 4
  %t1284 = getelementptr i8, ptr %t1260, i32 %t1283
  store i32 187, ptr %t1284
  %t1285 = mul i32 12, 4
  %t1286 = getelementptr i8, ptr %t1260, i32 %t1285
  store i32 252, ptr %t1286
  %t1287 = mul i32 13, 4
  %t1288 = getelementptr i8, ptr %t1260, i32 %t1287
  store i32 379, ptr %t1288
  %t1289 = mul i32 14, 4
  %t1290 = getelementptr i8, ptr %t1260, i32 %t1289
  store i32 273, ptr %t1290
  %t1291 = mul i32 15, 4
  %t1292 = getelementptr i8, ptr %t1260, i32 %t1291
  store i32 279, ptr %t1292
  %t1293 = mul i32 16, 4
  %t1294 = getelementptr i8, ptr %t1260, i32 %t1293
  store i32 227, ptr %t1294
  %t1295 = mul i32 17, 4
  %t1296 = getelementptr i8, ptr %t1260, i32 %t1295
  store i32 252, ptr %t1296
  %t1297 = mul i32 18, 4
  %t1298 = getelementptr i8, ptr %t1260, i32 %t1297
  store i32 161, ptr %t1298
  %t1299 = mul i32 19, 4
  %t1300 = getelementptr i8, ptr %t1260, i32 %t1299
  store i32 373, ptr %t1300
  %t1301 = mul i32 20, 4
  %t1302 = getelementptr i8, ptr %t1260, i32 %t1301
  store i32 88, ptr %t1302
  %t1303 = mul i32 21, 4
  %t1304 = getelementptr i8, ptr %t1260, i32 %t1303
  store i32 77, ptr %t1304
  %t1305 = mul i32 22, 4
  %t1306 = getelementptr i8, ptr %t1260, i32 %t1305
  store i32 379, ptr %t1306
  %t1307 = mul i32 23, 4
  %t1308 = getelementptr i8, ptr %t1260, i32 %t1307
  store i32 313, ptr %t1308
  %t1309 = mul i32 24, 4
  %t1310 = getelementptr i8, ptr %t1260, i32 %t1309
  store i32 313, ptr %t1310
  %t1311 = mul i32 25, 4
  %t1312 = getelementptr i8, ptr %t1260, i32 %t1311
  store i32 320, ptr %t1312
  %t1313 = mul i32 26, 4
  %t1314 = getelementptr i8, ptr %t1260, i32 %t1313
  store i32 320, ptr %t1314
  %t1315 = mul i32 27, 4
  %t1316 = getelementptr i8, ptr %t1260, i32 %t1315
  store i32 252, ptr %t1316
  %t1317 = mul i32 28, 4
  %t1318 = getelementptr i8, ptr %t1260, i32 %t1317
  store i32 11, ptr %t1318
  %t1319 = mul i32 29, 4
  %t1320 = getelementptr i8, ptr %t1260, i32 %t1319
  store i32 21, ptr %t1320
  %t1321 = mul i32 30, 4
  %t1322 = getelementptr i8, ptr %t1260, i32 %t1321
  store i32 388, ptr %t1322
  %t1323 = mul i32 31, 4
  %t1324 = getelementptr i8, ptr %t1260, i32 %t1323
  store i32 394, ptr %t1324
  %t1325 = mul i32 32, 4
  %t1326 = getelementptr i8, ptr %t1260, i32 %t1325
  store i32 200, ptr %t1326
  %t1327 = mul i32 33, 4
  %t1328 = getelementptr i8, ptr %t1260, i32 %t1327
  store i32 105, ptr %t1328
  %t1329 = mul i32 34, 4
  %t1330 = getelementptr i8, ptr %t1260, i32 %t1329
  store i32 320, ptr %t1330
  %t1331 = mul i32 35, 4
  %t1332 = getelementptr i8, ptr %t1260, i32 %t1331
  store i32 88, ptr %t1332
  %t1333 = mul i32 36, 4
  %t1334 = getelementptr i8, ptr %t1260, i32 %t1333
  store i32 260, ptr %t1334
  %t1335 = mul i32 37, 4
  %t1336 = getelementptr i8, ptr %t1260, i32 %t1335
  store i32 244, ptr %t1336
  %t1337 = mul i32 38, 4
  %t1338 = getelementptr i8, ptr %t1260, i32 %t1337
  store i32 288, ptr %t1338
  %t1339 = mul i32 39, 4
  %t1340 = getelementptr i8, ptr %t1260, i32 %t1339
  store i32 151, ptr %t1340
  %t1341 = mul i32 40, 4
  %t1342 = getelementptr i8, ptr %t1260, i32 %t1341
  store i32 82, ptr %t1342
  %t1343 = mul i32 41, 4
  %t1344 = getelementptr i8, ptr %t1260, i32 %t1343
  store i32 320, ptr %t1344
  %t1345 = mul i32 42, 4
  %t1346 = getelementptr i8, ptr %t1260, i32 %t1345
  store i32 252, ptr %t1346
  %t1347 = mul i32 43, 4
  %t1348 = getelementptr i8, ptr %t1260, i32 %t1347
  store i32 372, ptr %t1348
  %t1349 = mul i32 44, 4
  %t1350 = getelementptr i8, ptr %t1260, i32 %t1349
  store i32 292, ptr %t1350
  %t1351 = mul i32 45, 4
  %t1352 = getelementptr i8, ptr %t1260, i32 %t1351
  store i32 302, ptr %t1352
  %t1353 = mul i32 46, 4
  %t1354 = getelementptr i8, ptr %t1260, i32 %t1353
  store i32 56, ptr %t1354
  %t1355 = mul i32 47, 4
  %t1356 = getelementptr i8, ptr %t1260, i32 %t1355
  store i32 31, ptr %t1356
  %t1357 = mul i32 48, 4
  %t1358 = getelementptr i8, ptr %t1260, i32 %t1357
  store i32 334, ptr %t1358
  %t1359 = mul i32 49, 4
  %t1360 = getelementptr i8, ptr %t1260, i32 %t1359
  store i32 364, ptr %t1360
  %t1361 = mul i32 50, 4
  %t1362 = getelementptr i8, ptr %t1260, i32 %t1361
  store i32 384, ptr %t1362
  %t1363 = mul i32 51, 4
  %t1364 = getelementptr i8, ptr %t1260, i32 %t1363
  store i32 18, ptr %t1364
  %t1365 = mul i32 52, 4
  %t1366 = getelementptr i8, ptr %t1260, i32 %t1365
  store i32 352, ptr %t1366
  %t1367 = mul i32 53, 4
  %t1368 = getelementptr i8, ptr %t1260, i32 %t1367
  store i32 200, ptr %t1368
  %t1369 = mul i32 54, 4
  %t1370 = getelementptr i8, ptr %t1260, i32 %t1369
  store i32 132, ptr %t1370
  %t1371 = mul i32 55, 4
  %t1372 = getelementptr i8, ptr %t1260, i32 %t1371
  store i32 105, ptr %t1372
  %t1373 = mul i32 56, 4
  %t1374 = getelementptr i8, ptr %t1260, i32 %t1373
  store i32 139, ptr %t1374
  %t1375 = mul i32 57, 4
  %t1376 = getelementptr i8, ptr %t1260, i32 %t1375
  store i32 39, ptr %t1376
  %t1377 = mul i32 58, 4
  %t1378 = getelementptr i8, ptr %t1260, i32 %t1377
  store i32 292, ptr %t1378
  %t1379 = mul i32 59, 4
  %t1380 = getelementptr i8, ptr %t1260, i32 %t1379
  store i32 370, ptr %t1380
  %t1381 = mul i32 60, 4
  %t1382 = getelementptr i8, ptr %t1260, i32 %t1381
  store i32 320, ptr %t1382
  %t1383 = mul i32 61, 4
  %t1384 = getelementptr i8, ptr %t1260, i32 %t1383
  store i32 280, ptr %t1384
  %t1385 = mul i32 62, 4
  %t1386 = getelementptr i8, ptr %t1260, i32 %t1385
  store i32 292, ptr %t1386
  %t1387 = mul i32 63, 4
  %t1388 = getelementptr i8, ptr %t1260, i32 %t1387
  store i32 337, ptr %t1388
  %t1389 = mul i32 64, 4
  %t1390 = getelementptr i8, ptr %t1260, i32 %t1389
  store i32 252, ptr %t1390
  %t1391 = mul i32 65, 4
  %t1392 = getelementptr i8, ptr %t1260, i32 %t1391
  store i32 302, ptr %t1392
  %t1393 = mul i32 66, 4
  %t1394 = getelementptr i8, ptr %t1260, i32 %t1393
  store i32 277, ptr %t1394
  %t1395 = mul i32 67, 4
  %t1396 = getelementptr i8, ptr %t1260, i32 %t1395
  store i32 18, ptr %t1396
  %t1397 = mul i32 68, 4
  %t1398 = getelementptr i8, ptr %t1260, i32 %t1397
  store i32 176, ptr %t1398
  %t1399 = mul i32 69, 4
  %t1400 = getelementptr i8, ptr %t1260, i32 %t1399
  store i32 379, ptr %t1400
  %t1401 = mul i32 70, 4
  %t1402 = getelementptr i8, ptr %t1260, i32 %t1401
  store i32 82, ptr %t1402
  %t1403 = mul i32 71, 4
  %t1404 = getelementptr i8, ptr %t1260, i32 %t1403
  store i32 151, ptr %t1404
  %t1405 = mul i32 72, 4
  %t1406 = getelementptr i8, ptr %t1260, i32 %t1405
  store i32 271, ptr %t1406
  %t1407 = mul i32 73, 4
  %t1408 = getelementptr i8, ptr %t1260, i32 %t1407
  store i32 196, ptr %t1408
  %t1409 = mul i32 74, 4
  %t1410 = getelementptr i8, ptr %t1260, i32 %t1409
  store i32 111, ptr %t1410
  %t1411 = mul i32 75, 4
  %t1412 = getelementptr i8, ptr %t1260, i32 %t1411
  store i32 239, ptr %t1412
  %t1413 = mul i32 76, 4
  %t1414 = getelementptr i8, ptr %t1260, i32 %t1413
  store i32 297, ptr %t1414
  %t1415 = mul i32 77, 4
  %t1416 = getelementptr i8, ptr %t1260, i32 %t1415
  store i32 218, ptr %t1416
  %t1417 = mul i32 78, 4
  %t1418 = getelementptr i8, ptr %t1260, i32 %t1417
  store i32 303, ptr %t1418
  %t1419 = mul i32 79, 4
  %t1420 = getelementptr i8, ptr %t1260, i32 %t1419
  store i32 244, ptr %t1420
  %t1421 = mul i32 80, 4
  %t1422 = getelementptr i8, ptr %t1260, i32 %t1421
  store i32 370, ptr %t1422
  %t1423 = mul i32 81, 4
  %t1424 = getelementptr i8, ptr %t1260, i32 %t1423
  store i32 379, ptr %t1424
  %t1425 = mul i32 82, 4
  %t1426 = getelementptr i8, ptr %t1260, i32 %t1425
  store i32 385, ptr %t1426
  %t1427 = mul i32 83, 4
  %t1428 = getelementptr i8, ptr %t1260, i32 %t1427
  store i32 300, ptr %t1428
  %t1429 = mul i32 84, 4
  %t1430 = getelementptr i8, ptr %t1260, i32 %t1429
  store i32 297, ptr %t1430
  %t1431 = mul i32 85, 4
  %t1432 = getelementptr i8, ptr %t1260, i32 %t1431
  store i32 329, ptr %t1432
  %t1433 = mul i32 86, 4
  %t1434 = getelementptr i8, ptr %t1260, i32 %t1433
  store i32 183, ptr %t1434
  %t1435 = mul i32 87, 4
  %t1436 = getelementptr i8, ptr %t1260, i32 %t1435
  store i32 370, ptr %t1436
  %t1437 = mul i32 88, 4
  %t1438 = getelementptr i8, ptr %t1260, i32 %t1437
  store i32 379, ptr %t1438
  %t1439 = mul i32 89, 4
  %t1440 = getelementptr i8, ptr %t1260, i32 %t1439
  store i32 243, ptr %t1440
  %t1441 = mul i32 90, 4
  %t1442 = getelementptr i8, ptr %t1260, i32 %t1441
  store i32 334, ptr %t1442
  %t1443 = mul i32 91, 4
  %t1444 = getelementptr i8, ptr %t1260, i32 %t1443
  store i32 88, ptr %t1444
  %t1445 = mul i32 92, 4
  %t1446 = getelementptr i8, ptr %t1260, i32 %t1445
  store i32 388, ptr %t1446
  %t1447 = mul i32 93, 4
  %t1448 = getelementptr i8, ptr %t1260, i32 %t1447
  store i32 102, ptr %t1448
  %t1449 = mul i32 94, 4
  %t1450 = getelementptr i8, ptr %t1260, i32 %t1449
  store i32 121, ptr %t1450
  %t1451 = mul i32 95, 4
  %t1452 = getelementptr i8, ptr %t1260, i32 %t1451
  store i32 20, ptr %t1452
  %t1453 = mul i32 96, 4
  %t1454 = getelementptr i8, ptr %t1260, i32 %t1453
  store i32 17, ptr %t1454
  %t1455 = mul i32 97, 4
  %t1456 = getelementptr i8, ptr %t1260, i32 %t1455
  store i32 300, ptr %t1456
  %t1457 = mul i32 98, 4
  %t1458 = getelementptr i8, ptr %t1260, i32 %t1457
  store i32 147, ptr %t1458
  %t1459 = mul i32 99, 4
  %t1460 = getelementptr i8, ptr %t1260, i32 %t1459
  store i32 270, ptr %t1460
  %t1461 = mul i32 100, 4
  %t1462 = getelementptr i8, ptr %t1260, i32 %t1461
  store i32 11, ptr %t1462
  %t1463 = mul i32 101, 4
  %t1464 = getelementptr i8, ptr %t1260, i32 %t1463
  store i32 196, ptr %t1464
  %t1465 = mul i32 102, 4
  %t1466 = getelementptr i8, ptr %t1260, i32 %t1465
  store i32 208, ptr %t1466
  %t1467 = mul i32 103, 4
  %t1468 = getelementptr i8, ptr %t1260, i32 %t1467
  store i32 233, ptr %t1468
  %t1469 = mul i32 104, 4
  %t1470 = getelementptr i8, ptr %t1260, i32 %t1469
  store i32 136, ptr %t1470
  %t1471 = mul i32 105, 4
  %t1472 = getelementptr i8, ptr %t1260, i32 %t1471
  store i32 163, ptr %t1472
  %t1473 = mul i32 106, 4
  %t1474 = getelementptr i8, ptr %t1260, i32 %t1473
  store i32 97, ptr %t1474
  %t1475 = mul i32 107, 4
  %t1476 = getelementptr i8, ptr %t1260, i32 %t1475
  store i32 18, ptr %t1476
  %t1477 = mul i32 108, 4
  %t1478 = getelementptr i8, ptr %t1260, i32 %t1477
  store i32 70, ptr %t1478
  %t1479 = mul i32 109, 4
  %t1480 = getelementptr i8, ptr %t1260, i32 %t1479
  store i32 77, ptr %t1480
  %t1481 = mul i32 110, 4
  %t1482 = getelementptr i8, ptr %t1260, i32 %t1481
  store i32 302, ptr %t1482
  %t1483 = mul i32 111, 4
  %t1484 = getelementptr i8, ptr %t1260, i32 %t1483
  store i32 232, ptr %t1484
  %t1485 = mul i32 112, 4
  %t1486 = getelementptr i8, ptr %t1260, i32 %t1485
  store i32 8, ptr %t1486
  %t1487 = mul i32 113, 4
  %t1488 = getelementptr i8, ptr %t1260, i32 %t1487
  store i32 355, ptr %t1488
  %t1489 = mul i32 114, 4
  %t1490 = getelementptr i8, ptr %t1260, i32 %t1489
  store i32 172, ptr %t1490
  %t1491 = mul i32 115, 4
  %t1492 = getelementptr i8, ptr %t1260, i32 %t1491
  store i32 140, ptr %t1492
  %t1493 = mul i32 116, 4
  %t1494 = getelementptr i8, ptr %t1260, i32 %t1493
  store i32 385, ptr %t1494
  %t1495 = mul i32 117, 4
  %t1496 = getelementptr i8, ptr %t1260, i32 %t1495
  store i32 58, ptr %t1496
  %t1497 = mul i32 118, 4
  %t1498 = getelementptr i8, ptr %t1260, i32 %t1497
  store i32 33, ptr %t1498
  %t1499 = mul i32 119, 4
  %t1500 = getelementptr i8, ptr %t1260, i32 %t1499
  store i32 232, ptr %t1500
  %t1501 = mul i32 120, 4
  %t1502 = getelementptr i8, ptr %t1260, i32 %t1501
  store i32 129, ptr %t1502
  %t1503 = mul i32 121, 4
  %t1504 = getelementptr i8, ptr %t1260, i32 %t1503
  store i32 105, ptr %t1504
  %t1505 = mul i32 122, 4
  %t1506 = getelementptr i8, ptr %t1260, i32 %t1505
  store i32 227, ptr %t1506
  %t1507 = mul i32 123, 4
  %t1508 = getelementptr i8, ptr %t1260, i32 %t1507
  store i32 181, ptr %t1508
  %t1509 = mul i32 124, 4
  %t1510 = getelementptr i8, ptr %t1260, i32 %t1509
  store i32 252, ptr %t1510
  %t1511 = mul i32 125, 4
  %t1512 = getelementptr i8, ptr %t1260, i32 %t1511
  store i32 136, ptr %t1512
  %t1513 = mul i32 126, 4
  %t1514 = getelementptr i8, ptr %t1260, i32 %t1513
  store i32 10, ptr %t1514
  %t1515 = mul i32 127, 4
  %t1516 = getelementptr i8, ptr %t1260, i32 %t1515
  store i32 121, ptr %t1516
  %t1517 = mul i32 128, 4
  %t1518 = getelementptr i8, ptr %t1260, i32 %t1517
  store i32 213, ptr %t1518
  %t1519 = mul i32 129, 4
  %t1520 = getelementptr i8, ptr %t1260, i32 %t1519
  store i32 303, ptr %t1520
  %t1521 = mul i32 130, 4
  %t1522 = getelementptr i8, ptr %t1260, i32 %t1521
  store i32 277, ptr %t1522
  %t1523 = mul i32 131, 4
  %t1524 = getelementptr i8, ptr %t1260, i32 %t1523
  store i32 10, ptr %t1524
  %t1525 = mul i32 132, 4
  %t1526 = getelementptr i8, ptr %t1260, i32 %t1525
  store i32 132, ptr %t1526
  %t1527 = mul i32 133, 4
  %t1528 = getelementptr i8, ptr %t1260, i32 %t1527
  store i32 47, ptr %t1528
  %t1529 = mul i32 134, 4
  %t1530 = getelementptr i8, ptr %t1260, i32 %t1529
  store i32 229, ptr %t1530
  %t1531 = mul i32 135, 4
  %t1532 = getelementptr i8, ptr %t1260, i32 %t1531
  store i32 88, ptr %t1532
  %t1533 = mul i32 136, 4
  %t1534 = getelementptr i8, ptr %t1260, i32 %t1533
  store i32 163, ptr %t1534
  %t1535 = mul i32 137, 4
  %t1536 = getelementptr i8, ptr %t1260, i32 %t1535
  store i32 249, ptr %t1536
  %t1537 = mul i32 138, 4
  %t1538 = getelementptr i8, ptr %t1260, i32 %t1537
  store i32 249, ptr %t1538
  %t1539 = mul i32 139, 4
  %t1540 = getelementptr i8, ptr %t1260, i32 %t1539
  store i32 95, ptr %t1540
  %t1541 = mul i32 140, 4
  %t1542 = getelementptr i8, ptr %t1260, i32 %t1541
  store i32 254, ptr %t1542
  %t1543 = mul i32 141, 4
  %t1544 = getelementptr i8, ptr %t1260, i32 %t1543
  store i32 2, ptr %t1544
  %t1545 = mul i32 142, 4
  %t1546 = getelementptr i8, ptr %t1260, i32 %t1545
  store i32 184, ptr %t1546
  %t1547 = mul i32 143, 4
  %t1548 = getelementptr i8, ptr %t1260, i32 %t1547
  store i32 142, ptr %t1548
  %t1549 = mul i32 144, 4
  %t1550 = getelementptr i8, ptr %t1260, i32 %t1549
  store i32 83, ptr %t1550
  %t1551 = mul i32 145, 4
  %t1552 = getelementptr i8, ptr %t1260, i32 %t1551
  store i32 56, ptr %t1552
  %t1553 = mul i32 146, 4
  %t1554 = getelementptr i8, ptr %t1260, i32 %t1553
  store i32 277, ptr %t1554
  %t1555 = mul i32 147, 4
  %t1556 = getelementptr i8, ptr %t1260, i32 %t1555
  store i32 264, ptr %t1556
  %t1557 = mul i32 148, 4
  %t1558 = getelementptr i8, ptr %t1260, i32 %t1557
  store i32 31, ptr %t1558
  %t1559 = mul i32 149, 4
  %t1560 = getelementptr i8, ptr %t1260, i32 %t1559
  store i32 17, ptr %t1560
  %t1561 = mul i32 150, 4
  %t1562 = getelementptr i8, ptr %t1260, i32 %t1561
  store i32 232, ptr %t1562
  %t1563 = mul i32 151, 4
  %t1564 = getelementptr i8, ptr %t1260, i32 %t1563
  store i32 326, ptr %t1564
  %t1565 = mul i32 152, 4
  %t1566 = getelementptr i8, ptr %t1260, i32 %t1565
  store i32 227, ptr %t1566
  %t1567 = mul i32 153, 4
  %t1568 = getelementptr i8, ptr %t1260, i32 %t1567
  store i32 283, ptr %t1568
  %t1569 = mul i32 154, 4
  %t1570 = getelementptr i8, ptr %t1260, i32 %t1569
  store i32 181, ptr %t1570
  %t1571 = mul i32 155, 4
  %t1572 = getelementptr i8, ptr %t1260, i32 %t1571
  store i32 208, ptr %t1572
  %t1573 = mul i32 156, 4
  %t1574 = getelementptr i8, ptr %t1260, i32 %t1573
  store i32 300, ptr %t1574
  %t1575 = mul i32 157, 4
  %t1576 = getelementptr i8, ptr %t1260, i32 %t1575
  store i32 176, ptr %t1576
  %t1577 = mul i32 158, 4
  %t1578 = getelementptr i8, ptr %t1260, i32 %t1577
  store i32 46, ptr %t1578
  %t1579 = mul i32 159, 4
  %t1580 = getelementptr i8, ptr %t1260, i32 %t1579
  store i32 279, ptr %t1580
  %t1581 = mul i32 160, 4
  %t1582 = getelementptr i8, ptr %t1260, i32 %t1581
  store i32 394, ptr %t1582
  %t1583 = mul i32 161, 4
  %t1584 = getelementptr i8, ptr %t1260, i32 %t1583
  store i32 27, ptr %t1584
  %t1585 = mul i32 162, 4
  %t1586 = getelementptr i8, ptr %t1260, i32 %t1585
  store i32 64, ptr %t1586
  %t1587 = mul i32 163, 4
  %t1588 = getelementptr i8, ptr %t1260, i32 %t1587
  store i32 374, ptr %t1588
  %t1589 = mul i32 164, 4
  %t1590 = getelementptr i8, ptr %t1260, i32 %t1589
  store i32 320, ptr %t1590
  %t1591 = mul i32 165, 4
  %t1592 = getelementptr i8, ptr %t1260, i32 %t1591
  store i32 77, ptr %t1592
  %t1593 = mul i32 166, 4
  %t1594 = getelementptr i8, ptr %t1260, i32 %t1593
  store i32 102, ptr %t1594
  %t1595 = mul i32 167, 4
  %t1596 = getelementptr i8, ptr %t1260, i32 %t1595
  store i32 145, ptr %t1596
  %t1597 = mul i32 168, 4
  %t1598 = getelementptr i8, ptr %t1260, i32 %t1597
  store i32 65, ptr %t1598
  %t1599 = mul i32 169, 4
  %t1600 = getelementptr i8, ptr %t1260, i32 %t1599
  store i32 132, ptr %t1600
  %t1601 = mul i32 170, 4
  %t1602 = getelementptr i8, ptr %t1260, i32 %t1601
  store i32 294, ptr %t1602
  %t1603 = mul i32 171, 4
  %t1604 = getelementptr i8, ptr %t1260, i32 %t1603
  store i32 302, ptr %t1604
  %t1605 = mul i32 172, 4
  %t1606 = getelementptr i8, ptr %t1260, i32 %t1605
  store i32 97, ptr %t1606
  %t1607 = mul i32 173, 4
  %t1608 = getelementptr i8, ptr %t1260, i32 %t1607
  store i32 303, ptr %t1608
  %t1609 = mul i32 174, 4
  %t1610 = getelementptr i8, ptr %t1260, i32 %t1609
  store i32 64, ptr %t1610
  %t1611 = mul i32 175, 4
  %t1612 = getelementptr i8, ptr %t1260, i32 %t1611
  store i32 184, ptr %t1612
  %t1613 = mul i32 176, 4
  %t1614 = getelementptr i8, ptr %t1260, i32 %t1613
  store i32 140, ptr %t1614
  %t1615 = mul i32 177, 4
  %t1616 = getelementptr i8, ptr %t1260, i32 %t1615
  store i32 218, ptr %t1616
  %t1617 = mul i32 178, 4
  %t1618 = getelementptr i8, ptr %t1260, i32 %t1617
  store i32 20, ptr %t1618
  %t1619 = mul i32 179, 4
  %t1620 = getelementptr i8, ptr %t1260, i32 %t1619
  store i32 95, ptr %t1620
  %t1621 = mul i32 180, 4
  %t1622 = getelementptr i8, ptr %t1260, i32 %t1621
  store i32 82, ptr %t1622
  %t1623 = mul i32 181, 4
  %t1624 = getelementptr i8, ptr %t1260, i32 %t1623
  store i32 280, ptr %t1624
  %t1625 = mul i32 182, 4
  %t1626 = getelementptr i8, ptr %t1260, i32 %t1625
  store i32 354, ptr %t1626
  %t1627 = mul i32 183, 4
  %t1628 = getelementptr i8, ptr %t1260, i32 %t1627
  store i32 364, ptr %t1628
  %t1629 = mul i32 184, 4
  %t1630 = getelementptr i8, ptr %t1260, i32 %t1629
  store i32 14, ptr %t1630
  %t1631 = mul i32 185, 4
  %t1632 = getelementptr i8, ptr %t1260, i32 %t1631
  store i32 276, ptr %t1632
  %t1633 = mul i32 186, 4
  %t1634 = getelementptr i8, ptr %t1260, i32 %t1633
  store i32 196, ptr %t1634
  %t1635 = mul i32 187, 4
  %t1636 = getelementptr i8, ptr %t1260, i32 %t1635
  store i32 374, ptr %t1636
  %t1637 = mul i32 188, 4
  %t1638 = getelementptr i8, ptr %t1260, i32 %t1637
  store i32 244, ptr %t1638
  %t1639 = mul i32 189, 4
  %t1640 = getelementptr i8, ptr %t1260, i32 %t1639
  store i32 355, ptr %t1640
  %t1641 = mul i32 190, 4
  %t1642 = getelementptr i8, ptr %t1260, i32 %t1641
  store i32 173, ptr %t1642
  %t1643 = mul i32 191, 4
  %t1644 = getelementptr i8, ptr %t1260, i32 %t1643
  store i32 68, ptr %t1644
  %t1645 = mul i32 192, 4
  %t1646 = getelementptr i8, ptr %t1260, i32 %t1645
  store i32 274, ptr %t1646
  %t1647 = mul i32 193, 4
  %t1648 = getelementptr i8, ptr %t1260, i32 %t1647
  store i32 270, ptr %t1648
  %t1649 = mul i32 194, 4
  %t1650 = getelementptr i8, ptr %t1260, i32 %t1649
  store i32 263, ptr %t1650
  %t1651 = mul i32 195, 4
  %t1652 = getelementptr i8, ptr %t1260, i32 %t1651
  store i32 263, ptr %t1652
  %t1653 = mul i32 196, 4
  %t1654 = getelementptr i8, ptr %t1260, i32 %t1653
  store i32 95, ptr %t1654
  %t1655 = mul i32 197, 4
  %t1656 = getelementptr i8, ptr %t1260, i32 %t1655
  store i32 46, ptr %t1656
  %t1657 = mul i32 198, 4
  %t1658 = getelementptr i8, ptr %t1260, i32 %t1657
  store i32 263, ptr %t1658
  %t1659 = mul i32 199, 4
  %t1660 = getelementptr i8, ptr %t1260, i32 %t1659
  store i32 111, ptr %t1660
  %t1661 = mul i32 200, 4
  %t1662 = getelementptr i8, ptr %t1260, i32 %t1661
  store i32 389, ptr %t1662
  %t1663 = mul i32 201, 4
  %t1664 = getelementptr i8, ptr %t1260, i32 %t1663
  store i32 273, ptr %t1664
  %t1665 = mul i32 202, 4
  %t1666 = getelementptr i8, ptr %t1260, i32 %t1665
  store i32 332, ptr %t1666
  %t1667 = mul i32 203, 4
  %t1668 = getelementptr i8, ptr %t1260, i32 %t1667
  store i32 35, ptr %t1668
  %t1669 = mul i32 204, 4
  %t1670 = getelementptr i8, ptr %t1260, i32 %t1669
  store i32 86, ptr %t1670
  %t1671 = mul i32 205, 4
  %t1672 = getelementptr i8, ptr %t1260, i32 %t1671
  store i32 145, ptr %t1672
  %t1673 = mul i32 206, 4
  %t1674 = getelementptr i8, ptr %t1260, i32 %t1673
  store i32 392, ptr %t1674
  %t1675 = mul i32 207, 4
  %t1676 = getelementptr i8, ptr %t1260, i32 %t1675
  store i32 385, ptr %t1676
  %t1677 = mul i32 208, 4
  %t1678 = getelementptr i8, ptr %t1260, i32 %t1677
  store i32 196, ptr %t1678
  %t1679 = mul i32 209, 4
  %t1680 = getelementptr i8, ptr %t1260, i32 %t1679
  store i32 68, ptr %t1680
  %t1681 = mul i32 210, 4
  %t1682 = getelementptr i8, ptr %t1260, i32 %t1681
  store i32 149, ptr %t1682
  %t1683 = mul i32 211, 4
  %t1684 = getelementptr i8, ptr %t1260, i32 %t1683
  store i32 297, ptr %t1684
  %t1685 = mul i32 212, 4
  %t1686 = getelementptr i8, ptr %t1260, i32 %t1685
  store i32 145, ptr %t1686
  %t1687 = mul i32 213, 4
  %t1688 = getelementptr i8, ptr %t1260, i32 %t1687
  store i32 392, ptr %t1688
  %t1689 = mul i32 214, 4
  %t1690 = getelementptr i8, ptr %t1260, i32 %t1689
  store i32 298, ptr %t1690
  %t1691 = mul i32 215, 4
  %t1692 = getelementptr i8, ptr %t1260, i32 %t1691
  store i32 188, ptr %t1692
  %t1693 = mul i32 216, 4
  %t1694 = getelementptr i8, ptr %t1260, i32 %t1693
  store i32 323, ptr %t1694
  %t1695 = mul i32 217, 4
  %t1696 = getelementptr i8, ptr %t1260, i32 %t1695
  store i32 173, ptr %t1696
  %t1697 = mul i32 218, 4
  %t1698 = getelementptr i8, ptr %t1260, i32 %t1697
  store i32 384, ptr %t1698
  %t1699 = mul i32 219, 4
  %t1700 = getelementptr i8, ptr %t1260, i32 %t1699
  store i32 161, ptr %t1700
  %t1701 = mul i32 220, 4
  %t1702 = getelementptr i8, ptr %t1260, i32 %t1701
  store i32 67, ptr %t1702
  %t1703 = mul i32 221, 4
  %t1704 = getelementptr i8, ptr %t1260, i32 %t1703
  store i32 357, ptr %t1704
  %t1705 = mul i32 222, 4
  %t1706 = getelementptr i8, ptr %t1260, i32 %t1705
  store i32 279, ptr %t1706
  %t1707 = mul i32 223, 4
  %t1708 = getelementptr i8, ptr %t1260, i32 %t1707
  store i32 146, ptr %t1708
  %t1709 = mul i32 224, 4
  %t1710 = getelementptr i8, ptr %t1260, i32 %t1709
  store i32 233, ptr %t1710
  %t1711 = mul i32 225, 4
  %t1712 = getelementptr i8, ptr %t1260, i32 %t1711
  store i32 229, ptr %t1712
  %t1713 = mul i32 226, 4
  %t1714 = getelementptr i8, ptr %t1260, i32 %t1713
  store i32 270, ptr %t1714
  %t1715 = mul i32 227, 4
  %t1716 = getelementptr i8, ptr %t1260, i32 %t1715
  store i32 95, ptr %t1716
  %t1717 = mul i32 228, 4
  %t1718 = getelementptr i8, ptr %t1260, i32 %t1717
  store i32 357, ptr %t1718
  %t1719 = mul i32 229, 4
  %t1720 = getelementptr i8, ptr %t1260, i32 %t1719
  store i32 240, ptr %t1720
  %t1721 = mul i32 230, 4
  %t1722 = getelementptr i8, ptr %t1260, i32 %t1721
  store i32 111, ptr %t1722
  %t1723 = mul i32 231, 4
  %t1724 = getelementptr i8, ptr %t1260, i32 %t1723
  store i32 129, ptr %t1724
  %t1725 = mul i32 232, 4
  %t1726 = getelementptr i8, ptr %t1260, i32 %t1725
  store i32 149, ptr %t1726
  %t1727 = mul i32 233, 4
  %t1728 = getelementptr i8, ptr %t1260, i32 %t1727
  store i32 173, ptr %t1728
  %t1729 = mul i32 234, 4
  %t1730 = getelementptr i8, ptr %t1260, i32 %t1729
  store i32 280, ptr %t1730
  %t1731 = mul i32 235, 4
  %t1732 = getelementptr i8, ptr %t1260, i32 %t1731
  store i32 2, ptr %t1732
  %t1733 = mul i32 236, 4
  %t1734 = getelementptr i8, ptr %t1260, i32 %t1733
  store i32 172, ptr %t1734
  %t1735 = mul i32 237, 4
  %t1736 = getelementptr i8, ptr %t1260, i32 %t1735
  store i32 355, ptr %t1736
  %t1737 = mul i32 238, 4
  %t1738 = getelementptr i8, ptr %t1260, i32 %t1737
  store i32 145, ptr %t1738
  %t1739 = mul i32 239, 4
  %t1740 = getelementptr i8, ptr %t1260, i32 %t1739
  store i32 329, ptr %t1740
  %t1741 = mul i32 240, 4
  %t1742 = getelementptr i8, ptr %t1260, i32 %t1741
  store i32 142, ptr %t1742
  %t1743 = mul i32 241, 4
  %t1744 = getelementptr i8, ptr %t1260, i32 %t1743
  store i32 95, ptr %t1744
  %t1745 = mul i32 242, 4
  %t1746 = getelementptr i8, ptr %t1260, i32 %t1745
  store i32 149, ptr %t1746
  %t1747 = mul i32 243, 4
  %t1748 = getelementptr i8, ptr %t1260, i32 %t1747
  store i32 172, ptr %t1748
  %t1749 = mul i32 244, 4
  %t1750 = getelementptr i8, ptr %t1260, i32 %t1749
  store i32 45, ptr %t1750
  %t1751 = mul i32 245, 4
  %t1752 = getelementptr i8, ptr %t1260, i32 %t1751
  store i32 332, ptr %t1752
  %t1753 = mul i32 246, 4
  %t1754 = getelementptr i8, ptr %t1260, i32 %t1753
  store i32 45, ptr %t1754
  %t1755 = mul i32 247, 4
  %t1756 = getelementptr i8, ptr %t1260, i32 %t1755
  store i32 146, ptr %t1756
  %t1757 = mul i32 248, 4
  %t1758 = getelementptr i8, ptr %t1260, i32 %t1757
  store i32 232, ptr %t1758
  %t1759 = mul i32 249, 4
  %t1760 = getelementptr i8, ptr %t1260, i32 %t1759
  store i32 35, ptr %t1760
  %t1761 = mul i32 250, 4
  %t1762 = getelementptr i8, ptr %t1260, i32 %t1761
  store i32 303, ptr %t1762
  %t1763 = mul i32 251, 4
  %t1764 = getelementptr i8, ptr %t1260, i32 %t1763
  store i32 229, ptr %t1764
  %t1765 = mul i32 252, 4
  %t1766 = getelementptr i8, ptr %t1260, i32 %t1765
  store i32 181, ptr %t1766
  %t1767 = mul i32 253, 4
  %t1768 = getelementptr i8, ptr %t1260, i32 %t1767
  store i32 354, ptr %t1768
  %t1769 = mul i32 254, 4
  %t1770 = getelementptr i8, ptr %t1260, i32 %t1769
  store i32 301, ptr %t1770
  %t1771 = mul i32 255, 4
  %t1772 = getelementptr i8, ptr %t1260, i32 %t1771
  store i32 12, ptr %t1772
  %t1773 = mul i32 256, 4
  %t1774 = getelementptr i8, ptr %t1260, i32 %t1773
  store i32 172, ptr %t1774
  %t1775 = mul i32 257, 4
  %t1776 = getelementptr i8, ptr %t1260, i32 %t1775
  store i32 240, ptr %t1776
  %t1777 = mul i32 258, 4
  %t1778 = getelementptr i8, ptr %t1260, i32 %t1777
  store i32 58, ptr %t1778
  %t1779 = mul i32 259, 4
  %t1780 = getelementptr i8, ptr %t1260, i32 %t1779
  store i32 95, ptr %t1780
  %t1781 = mul i32 260, 4
  %t1782 = getelementptr i8, ptr %t1260, i32 %t1781
  store i32 247, ptr %t1782
  %t1783 = mul i32 261, 4
  %t1784 = getelementptr i8, ptr %t1260, i32 %t1783
  store i32 172, ptr %t1784
  %t1785 = mul i32 262, 4
  %t1786 = getelementptr i8, ptr %t1260, i32 %t1785
  store i32 353, ptr %t1786
  %t1787 = mul i32 263, 4
  %t1788 = getelementptr i8, ptr %t1260, i32 %t1787
  store i32 229, ptr %t1788
  %t1789 = mul i32 264, 4
  %t1790 = getelementptr i8, ptr %t1260, i32 %t1789
  store i32 365, ptr %t1790
  %t1791 = mul i32 265, 4
  %t1792 = getelementptr i8, ptr %t1260, i32 %t1791
  store i32 176, ptr %t1792
  %t1793 = mul i32 266, 4
  %t1794 = getelementptr i8, ptr %t1260, i32 %t1793
  store i32 280, ptr %t1794
  %t1795 = mul i32 267, 4
  %t1796 = getelementptr i8, ptr %t1260, i32 %t1795
  store i32 230, ptr %t1796
  %t1797 = mul i32 268, 4
  %t1798 = getelementptr i8, ptr %t1260, i32 %t1797
  store i32 142, ptr %t1798
  %t1799 = mul i32 269, 4
  %t1800 = getelementptr i8, ptr %t1260, i32 %t1799
  store i32 233, ptr %t1800
  %t1801 = mul i32 270, 4
  %t1802 = getelementptr i8, ptr %t1260, i32 %t1801
  store i32 78, ptr %t1802
  %t1803 = mul i32 271, 4
  %t1804 = getelementptr i8, ptr %t1260, i32 %t1803
  store i32 274, ptr %t1804
  %t1805 = mul i32 272, 4
  %t1806 = getelementptr i8, ptr %t1260, i32 %t1805
  store i32 14, ptr %t1806
  %t1807 = mul i32 273, 4
  %t1808 = getelementptr i8, ptr %t1260, i32 %t1807
  store i32 302, ptr %t1808
  %t1809 = mul i32 274, 4
  %t1810 = getelementptr i8, ptr %t1260, i32 %t1809
  store i32 250, ptr %t1810
  %t1811 = mul i32 275, 4
  %t1812 = getelementptr i8, ptr %t1260, i32 %t1811
  store i32 239, ptr %t1812
  %t1813 = mul i32 276, 4
  %t1814 = getelementptr i8, ptr %t1260, i32 %t1813
  store i32 191, ptr %t1814
  %t1815 = mul i32 277, 4
  %t1816 = getelementptr i8, ptr %t1260, i32 %t1815
  store i32 243, ptr %t1816
  %t1817 = mul i32 278, 4
  %t1818 = getelementptr i8, ptr %t1260, i32 %t1817
  store i32 136, ptr %t1818
  %t1819 = mul i32 279, 4
  %t1820 = getelementptr i8, ptr %t1260, i32 %t1819
  store i32 292, ptr %t1820
  %t1821 = mul i32 280, 4
  %t1822 = getelementptr i8, ptr %t1260, i32 %t1821
  store i32 39, ptr %t1822
  %t1823 = mul i32 281, 4
  %t1824 = getelementptr i8, ptr %t1260, i32 %t1823
  store i32 97, ptr %t1824
  %t1825 = mul i32 282, 4
  %t1826 = getelementptr i8, ptr %t1260, i32 %t1825
  store i32 78, ptr %t1826
  %t1827 = mul i32 283, 4
  %t1828 = getelementptr i8, ptr %t1260, i32 %t1827
  store i32 146, ptr %t1828
  %t1829 = mul i32 284, 4
  %t1830 = getelementptr i8, ptr %t1260, i32 %t1829
  store i32 365, ptr %t1830
  %t1831 = mul i32 285, 4
  %t1832 = getelementptr i8, ptr %t1260, i32 %t1831
  store i32 301, ptr %t1832
  %t1833 = mul i32 286, 4
  %t1834 = getelementptr i8, ptr %t1260, i32 %t1833
  store i32 136, ptr %t1834
  %t1835 = mul i32 287, 4
  %t1836 = getelementptr i8, ptr %t1260, i32 %t1835
  store i32 86, ptr %t1836
  %t1837 = mul i32 288, 4
  %t1838 = getelementptr i8, ptr %t1260, i32 %t1837
  store i32 230, ptr %t1838
  %t1839 = mul i32 289, 4
  %t1840 = getelementptr i8, ptr %t1260, i32 %t1839
  store i32 323, ptr %t1840
  %t1841 = mul i32 290, 4
  %t1842 = getelementptr i8, ptr %t1260, i32 %t1841
  store i32 47, ptr %t1842
  %t1843 = mul i32 291, 4
  %t1844 = getelementptr i8, ptr %t1260, i32 %t1843
  store i32 58, ptr %t1844
  %t1845 = mul i32 292, 4
  %t1846 = getelementptr i8, ptr %t1260, i32 %t1845
  store i32 188, ptr %t1846
  %t1847 = mul i32 293, 4
  %t1848 = getelementptr i8, ptr %t1260, i32 %t1847
  store i32 64, ptr %t1848
  %t1849 = mul i32 294, 4
  %t1850 = getelementptr i8, ptr %t1260, i32 %t1849
  store i32 276, ptr %t1850
  %t1851 = mul i32 295, 4
  %t1852 = getelementptr i8, ptr %t1260, i32 %t1851
  store i32 132, ptr %t1852
  %t1853 = mul i32 296, 4
  %t1854 = getelementptr i8, ptr %t1260, i32 %t1853
  store i32 312, ptr %t1854
  %t1855 = mul i32 297, 4
  %t1856 = getelementptr i8, ptr %t1260, i32 %t1855
  store i32 303, ptr %t1856
  %t1857 = mul i32 298, 4
  %t1858 = getelementptr i8, ptr %t1260, i32 %t1857
  store i32 312, ptr %t1858
  %t1859 = mul i32 299, 4
  %t1860 = getelementptr i8, ptr %t1260, i32 %t1859
  store i32 310, ptr %t1860
  %a0.slot1861 = alloca ptr
  %a0.owned1861 = alloca i1
  store ptr %t1257, ptr %a0.slot1861
  store i1 true, ptr %a0.owned1861
  %t1862 = call ptr @malloc(i64 1208)
  %t1863 = icmp ne ptr %t1862, null
  br i1 %t1863, label %alloc.ok11, label %alloc.fail11
alloc.fail11:
  %t1864 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t1864)
  unreachable
alloc.ok11:
  store i64 300, ptr %t1862
  %t1865 = getelementptr inbounds i8, ptr %t1862, i64 8
  %t1866 = mul i32 0, 4
  %t1867 = getelementptr i8, ptr %t1865, i32 %t1866
  store i32 0, ptr %t1867
  %t1868 = mul i32 1, 4
  %t1869 = getelementptr i8, ptr %t1865, i32 %t1868
  store i32 127, ptr %t1869
  %t1870 = mul i32 2, 4
  %t1871 = getelementptr i8, ptr %t1865, i32 %t1870
  store i32 0, ptr %t1871
  %t1872 = mul i32 3, 4
  %t1873 = getelementptr i8, ptr %t1865, i32 %t1872
  store i32 126, ptr %t1873
  %t1874 = mul i32 4, 4
  %t1875 = getelementptr i8, ptr %t1865, i32 %t1874
  store i32 1, ptr %t1875
  %t1876 = mul i32 5, 4
  %t1877 = getelementptr i8, ptr %t1865, i32 %t1876
  store i32 0, ptr %t1877
  %t1878 = mul i32 6, 4
  %t1879 = getelementptr i8, ptr %t1865, i32 %t1878
  store i32 0, ptr %t1879
  %t1880 = mul i32 7, 4
  %t1881 = getelementptr i8, ptr %t1865, i32 %t1880
  store i32 124, ptr %t1881
  %t1882 = mul i32 8, 4
  %t1883 = getelementptr i8, ptr %t1865, i32 %t1882
  store i32 124, ptr %t1883
  %t1884 = mul i32 9, 4
  %t1885 = getelementptr i8, ptr %t1865, i32 %t1884
  store i32 0, ptr %t1885
  %t1886 = mul i32 10, 4
  %t1887 = getelementptr i8, ptr %t1865, i32 %t1886
  store i32 0, ptr %t1887
  %t1888 = mul i32 11, 4
  %t1889 = getelementptr i8, ptr %t1865, i32 %t1888
  store i32 0, ptr %t1889
  %t1890 = mul i32 12, 4
  %t1891 = getelementptr i8, ptr %t1865, i32 %t1890
  store i32 0, ptr %t1891
  %t1892 = mul i32 13, 4
  %t1893 = getelementptr i8, ptr %t1865, i32 %t1892
  store i32 0, ptr %t1893
  %t1894 = mul i32 14, 4
  %t1895 = getelementptr i8, ptr %t1865, i32 %t1894
  store i32 122, ptr %t1895
  %t1896 = mul i32 15, 4
  %t1897 = getelementptr i8, ptr %t1865, i32 %t1896
  store i32 122, ptr %t1897
  %t1898 = mul i32 16, 4
  %t1899 = getelementptr i8, ptr %t1865, i32 %t1898
  store i32 122, ptr %t1899
  %t1900 = mul i32 17, 4
  %t1901 = getelementptr i8, ptr %t1865, i32 %t1900
  store i32 0, ptr %t1901
  %t1902 = mul i32 18, 4
  %t1903 = getelementptr i8, ptr %t1865, i32 %t1902
  store i32 0, ptr %t1903
  %t1904 = mul i32 19, 4
  %t1905 = getelementptr i8, ptr %t1865, i32 %t1904
  store i32 0, ptr %t1905
  %t1906 = mul i32 20, 4
  %t1907 = getelementptr i8, ptr %t1865, i32 %t1906
  store i32 0, ptr %t1907
  %t1908 = mul i32 21, 4
  %t1909 = getelementptr i8, ptr %t1865, i32 %t1908
  store i32 120, ptr %t1909
  %t1910 = mul i32 22, 4
  %t1911 = getelementptr i8, ptr %t1865, i32 %t1910
  store i32 0, ptr %t1911
  %t1912 = mul i32 23, 4
  %t1913 = getelementptr i8, ptr %t1865, i32 %t1912
  store i32 0, ptr %t1913
  %t1914 = mul i32 24, 4
  %t1915 = getelementptr i8, ptr %t1865, i32 %t1914
  store i32 0, ptr %t1915
  %t1916 = mul i32 25, 4
  %t1917 = getelementptr i8, ptr %t1865, i32 %t1916
  store i32 0, ptr %t1917
  %t1918 = mul i32 26, 4
  %t1919 = getelementptr i8, ptr %t1865, i32 %t1918
  store i32 0, ptr %t1919
  %t1920 = mul i32 27, 4
  %t1921 = getelementptr i8, ptr %t1865, i32 %t1920
  store i32 0, ptr %t1921
  %t1922 = mul i32 28, 4
  %t1923 = getelementptr i8, ptr %t1865, i32 %t1922
  store i32 118, ptr %t1923
  %t1924 = mul i32 29, 4
  %t1925 = getelementptr i8, ptr %t1865, i32 %t1924
  store i32 0, ptr %t1925
  %t1926 = mul i32 30, 4
  %t1927 = getelementptr i8, ptr %t1865, i32 %t1926
  store i32 117, ptr %t1927
  %t1928 = mul i32 31, 4
  %t1929 = getelementptr i8, ptr %t1865, i32 %t1928
  store i32 0, ptr %t1929
  %t1930 = mul i32 32, 4
  %t1931 = getelementptr i8, ptr %t1865, i32 %t1930
  store i32 0, ptr %t1931
  %t1932 = mul i32 33, 4
  %t1933 = getelementptr i8, ptr %t1865, i32 %t1932
  store i32 0, ptr %t1933
  %t1934 = mul i32 34, 4
  %t1935 = getelementptr i8, ptr %t1865, i32 %t1934
  store i32 0, ptr %t1935
  %t1936 = mul i32 35, 4
  %t1937 = getelementptr i8, ptr %t1865, i32 %t1936
  store i32 0, ptr %t1937
  %t1938 = mul i32 36, 4
  %t1939 = getelementptr i8, ptr %t1865, i32 %t1938
  store i32 0, ptr %t1939
  %t1940 = mul i32 37, 4
  %t1941 = getelementptr i8, ptr %t1865, i32 %t1940
  store i32 0, ptr %t1941
  %t1942 = mul i32 38, 4
  %t1943 = getelementptr i8, ptr %t1865, i32 %t1942
  store i32 0, ptr %t1943
  %t1944 = mul i32 39, 4
  %t1945 = getelementptr i8, ptr %t1865, i32 %t1944
  store i32 0, ptr %t1945
  %t1946 = mul i32 40, 4
  %t1947 = getelementptr i8, ptr %t1865, i32 %t1946
  store i32 0, ptr %t1947
  %t1948 = mul i32 41, 4
  %t1949 = getelementptr i8, ptr %t1865, i32 %t1948
  store i32 0, ptr %t1949
  %t1950 = mul i32 42, 4
  %t1951 = getelementptr i8, ptr %t1865, i32 %t1950
  store i32 0, ptr %t1951
  %t1952 = mul i32 43, 4
  %t1953 = getelementptr i8, ptr %t1865, i32 %t1952
  store i32 0, ptr %t1953
  %t1954 = mul i32 44, 4
  %t1955 = getelementptr i8, ptr %t1865, i32 %t1954
  store i32 0, ptr %t1955
  %t1956 = mul i32 45, 4
  %t1957 = getelementptr i8, ptr %t1865, i32 %t1956
  store i32 0, ptr %t1957
  %t1958 = mul i32 46, 4
  %t1959 = getelementptr i8, ptr %t1865, i32 %t1958
  store i32 107, ptr %t1959
  %t1960 = mul i32 47, 4
  %t1961 = getelementptr i8, ptr %t1865, i32 %t1960
  store i32 0, ptr %t1961
  %t1962 = mul i32 48, 4
  %t1963 = getelementptr i8, ptr %t1865, i32 %t1962
  store i32 0, ptr %t1963
  %t1964 = mul i32 49, 4
  %t1965 = getelementptr i8, ptr %t1865, i32 %t1964
  store i32 105, ptr %t1965
  %t1966 = mul i32 50, 4
  %t1967 = getelementptr i8, ptr %t1865, i32 %t1966
  store i32 105, ptr %t1967
  %t1968 = mul i32 51, 4
  %t1969 = getelementptr i8, ptr %t1865, i32 %t1968
  store i32 0, ptr %t1969
  %t1970 = mul i32 52, 4
  %t1971 = getelementptr i8, ptr %t1865, i32 %t1970
  store i32 0, ptr %t1971
  %t1972 = mul i32 53, 4
  %t1973 = getelementptr i8, ptr %t1865, i32 %t1972
  store i32 0, ptr %t1973
  %t1974 = mul i32 54, 4
  %t1975 = getelementptr i8, ptr %t1865, i32 %t1974
  store i32 0, ptr %t1975
  %t1976 = mul i32 55, 4
  %t1977 = getelementptr i8, ptr %t1865, i32 %t1976
  store i32 0, ptr %t1977
  %t1978 = mul i32 56, 4
  %t1979 = getelementptr i8, ptr %t1865, i32 %t1978
  store i32 0, ptr %t1979
  %t1980 = mul i32 57, 4
  %t1981 = getelementptr i8, ptr %t1865, i32 %t1980
  store i32 0, ptr %t1981
  %t1982 = mul i32 58, 4
  %t1983 = getelementptr i8, ptr %t1865, i32 %t1982
  store i32 0, ptr %t1983
  %t1984 = mul i32 59, 4
  %t1985 = getelementptr i8, ptr %t1865, i32 %t1984
  store i32 100, ptr %t1985
  %t1986 = mul i32 60, 4
  %t1987 = getelementptr i8, ptr %t1865, i32 %t1986
  store i32 0, ptr %t1987
  %t1988 = mul i32 61, 4
  %t1989 = getelementptr i8, ptr %t1865, i32 %t1988
  store i32 100, ptr %t1989
  %t1990 = mul i32 62, 4
  %t1991 = getelementptr i8, ptr %t1865, i32 %t1990
  store i32 0, ptr %t1991
  %t1992 = mul i32 63, 4
  %t1993 = getelementptr i8, ptr %t1865, i32 %t1992
  store i32 0, ptr %t1993
  %t1994 = mul i32 64, 4
  %t1995 = getelementptr i8, ptr %t1865, i32 %t1994
  store i32 0, ptr %t1995
  %t1996 = mul i32 65, 4
  %t1997 = getelementptr i8, ptr %t1865, i32 %t1996
  store i32 0, ptr %t1997
  %t1998 = mul i32 66, 4
  %t1999 = getelementptr i8, ptr %t1865, i32 %t1998
  store i32 0, ptr %t1999
  %t2000 = mul i32 67, 4
  %t2001 = getelementptr i8, ptr %t1865, i32 %t2000
  store i32 0, ptr %t2001
  %t2002 = mul i32 68, 4
  %t2003 = getelementptr i8, ptr %t1865, i32 %t2002
  store i32 98, ptr %t2003
  %t2004 = mul i32 69, 4
  %t2005 = getelementptr i8, ptr %t1865, i32 %t2004
  store i32 0, ptr %t2005
  %t2006 = mul i32 70, 4
  %t2007 = getelementptr i8, ptr %t1865, i32 %t2006
  store i32 0, ptr %t2007
  %t2008 = mul i32 71, 4
  %t2009 = getelementptr i8, ptr %t1865, i32 %t2008
  store i32 0, ptr %t2009
  %t2010 = mul i32 72, 4
  %t2011 = getelementptr i8, ptr %t1865, i32 %t2010
  store i32 0, ptr %t2011
  %t2012 = mul i32 73, 4
  %t2013 = getelementptr i8, ptr %t1865, i32 %t2012
  store i32 97, ptr %t2013
  %t2014 = mul i32 74, 4
  %t2015 = getelementptr i8, ptr %t1865, i32 %t2014
  store i32 97, ptr %t2015
  %t2016 = mul i32 75, 4
  %t2017 = getelementptr i8, ptr %t1865, i32 %t2016
  store i32 0, ptr %t2017
  %t2018 = mul i32 76, 4
  %t2019 = getelementptr i8, ptr %t1865, i32 %t2018
  store i32 96, ptr %t2019
  %t2020 = mul i32 77, 4
  %t2021 = getelementptr i8, ptr %t1865, i32 %t2020
  store i32 96, ptr %t2021
  %t2022 = mul i32 78, 4
  %t2023 = getelementptr i8, ptr %t1865, i32 %t2022
  store i32 96, ptr %t2023
  %t2024 = mul i32 79, 4
  %t2025 = getelementptr i8, ptr %t1865, i32 %t2024
  store i32 0, ptr %t2025
  %t2026 = mul i32 80, 4
  %t2027 = getelementptr i8, ptr %t1865, i32 %t2026
  store i32 0, ptr %t2027
  %t2028 = mul i32 81, 4
  %t2029 = getelementptr i8, ptr %t1865, i32 %t2028
  store i32 0, ptr %t2029
  %t2030 = mul i32 82, 4
  %t2031 = getelementptr i8, ptr %t1865, i32 %t2030
  store i32 0, ptr %t2031
  %t2032 = mul i32 83, 4
  %t2033 = getelementptr i8, ptr %t1865, i32 %t2032
  store i32 94, ptr %t2033
  %t2034 = mul i32 84, 4
  %t2035 = getelementptr i8, ptr %t1865, i32 %t2034
  store i32 0, ptr %t2035
  %t2036 = mul i32 85, 4
  %t2037 = getelementptr i8, ptr %t1865, i32 %t2036
  store i32 0, ptr %t2037
  %t2038 = mul i32 86, 4
  %t2039 = getelementptr i8, ptr %t1865, i32 %t2038
  store i32 0, ptr %t2039
  %t2040 = mul i32 87, 4
  %t2041 = getelementptr i8, ptr %t1865, i32 %t2040
  store i32 0, ptr %t2041
  %t2042 = mul i32 88, 4
  %t2043 = getelementptr i8, ptr %t1865, i32 %t2042
  store i32 0, ptr %t2043
  %t2044 = mul i32 89, 4
  %t2045 = getelementptr i8, ptr %t1865, i32 %t2044
  store i32 91, ptr %t2045
  %t2046 = mul i32 90, 4
  %t2047 = getelementptr i8, ptr %t1865, i32 %t2046
  store i32 0, ptr %t2047
  %t2048 = mul i32 91, 4
  %t2049 = getelementptr i8, ptr %t1865, i32 %t2048
  store i32 0, ptr %t2049
  %t2050 = mul i32 92, 4
  %t2051 = getelementptr i8, ptr %t1865, i32 %t2050
  store i32 0, ptr %t2051
  %t2052 = mul i32 93, 4
  %t2053 = getelementptr i8, ptr %t1865, i32 %t2052
  store i32 90, ptr %t2053
  %t2054 = mul i32 94, 4
  %t2055 = getelementptr i8, ptr %t1865, i32 %t2054
  store i32 90, ptr %t2055
  %t2056 = mul i32 95, 4
  %t2057 = getelementptr i8, ptr %t1865, i32 %t2056
  store i32 0, ptr %t2057
  %t2058 = mul i32 96, 4
  %t2059 = getelementptr i8, ptr %t1865, i32 %t2058
  store i32 0, ptr %t2059
  %t2060 = mul i32 97, 4
  %t2061 = getelementptr i8, ptr %t1865, i32 %t2060
  store i32 0, ptr %t2061
  %t2062 = mul i32 98, 4
  %t2063 = getelementptr i8, ptr %t1865, i32 %t2062
  store i32 0, ptr %t2063
  %t2064 = mul i32 99, 4
  %t2065 = getelementptr i8, ptr %t1865, i32 %t2064
  store i32 86, ptr %t2065
  %t2066 = mul i32 100, 4
  %t2067 = getelementptr i8, ptr %t1865, i32 %t2066
  store i32 0, ptr %t2067
  %t2068 = mul i32 101, 4
  %t2069 = getelementptr i8, ptr %t1865, i32 %t2068
  store i32 85, ptr %t2069
  %t2070 = mul i32 102, 4
  %t2071 = getelementptr i8, ptr %t1865, i32 %t2070
  store i32 85, ptr %t2071
  %t2072 = mul i32 103, 4
  %t2073 = getelementptr i8, ptr %t1865, i32 %t2072
  store i32 85, ptr %t2073
  %t2074 = mul i32 104, 4
  %t2075 = getelementptr i8, ptr %t1865, i32 %t2074
  store i32 0, ptr %t2075
  %t2076 = mul i32 105, 4
  %t2077 = getelementptr i8, ptr %t1865, i32 %t2076
  store i32 84, ptr %t2077
  %t2078 = mul i32 106, 4
  %t2079 = getelementptr i8, ptr %t1865, i32 %t2078
  store i32 84, ptr %t2079
  %t2080 = mul i32 107, 4
  %t2081 = getelementptr i8, ptr %t1865, i32 %t2080
  store i32 0, ptr %t2081
  %t2082 = mul i32 108, 4
  %t2083 = getelementptr i8, ptr %t1865, i32 %t2082
  store i32 0, ptr %t2083
  %t2084 = mul i32 109, 4
  %t2085 = getelementptr i8, ptr %t1865, i32 %t2084
  store i32 83, ptr %t2085
  %t2086 = mul i32 110, 4
  %t2087 = getelementptr i8, ptr %t1865, i32 %t2086
  store i32 0, ptr %t2087
  %t2088 = mul i32 111, 4
  %t2089 = getelementptr i8, ptr %t1865, i32 %t2088
  store i32 0, ptr %t2089
  %t2090 = mul i32 112, 4
  %t2091 = getelementptr i8, ptr %t1865, i32 %t2090
  store i32 0, ptr %t2091
  %t2092 = mul i32 113, 4
  %t2093 = getelementptr i8, ptr %t1865, i32 %t2092
  store i32 81, ptr %t2093
  %t2094 = mul i32 114, 4
  %t2095 = getelementptr i8, ptr %t1865, i32 %t2094
  store i32 81, ptr %t2095
  %t2096 = mul i32 115, 4
  %t2097 = getelementptr i8, ptr %t1865, i32 %t2096
  store i32 0, ptr %t2097
  %t2098 = mul i32 116, 4
  %t2099 = getelementptr i8, ptr %t1865, i32 %t2098
  store i32 0, ptr %t2099
  %t2100 = mul i32 117, 4
  %t2101 = getelementptr i8, ptr %t1865, i32 %t2100
  store i32 80, ptr %t2101
  %t2102 = mul i32 118, 4
  %t2103 = getelementptr i8, ptr %t1865, i32 %t2102
  store i32 0, ptr %t2103
  %t2104 = mul i32 119, 4
  %t2105 = getelementptr i8, ptr %t1865, i32 %t2104
  store i32 0, ptr %t2105
  %t2106 = mul i32 120, 4
  %t2107 = getelementptr i8, ptr %t1865, i32 %t2106
  store i32 0, ptr %t2107
  %t2108 = mul i32 121, 4
  %t2109 = getelementptr i8, ptr %t1865, i32 %t2108
  store i32 0, ptr %t2109
  %t2110 = mul i32 122, 4
  %t2111 = getelementptr i8, ptr %t1865, i32 %t2110
  store i32 0, ptr %t2111
  %t2112 = mul i32 123, 4
  %t2113 = getelementptr i8, ptr %t1865, i32 %t2112
  store i32 0, ptr %t2113
  %t2114 = mul i32 124, 4
  %t2115 = getelementptr i8, ptr %t1865, i32 %t2114
  store i32 0, ptr %t2115
  %t2116 = mul i32 125, 4
  %t2117 = getelementptr i8, ptr %t1865, i32 %t2116
  store i32 0, ptr %t2117
  %t2118 = mul i32 126, 4
  %t2119 = getelementptr i8, ptr %t1865, i32 %t2118
  store i32 76, ptr %t2119
  %t2120 = mul i32 127, 4
  %t2121 = getelementptr i8, ptr %t1865, i32 %t2120
  store i32 0, ptr %t2121
  %t2122 = mul i32 128, 4
  %t2123 = getelementptr i8, ptr %t1865, i32 %t2122
  store i32 0, ptr %t2123
  %t2124 = mul i32 129, 4
  %t2125 = getelementptr i8, ptr %t1865, i32 %t2124
  store i32 0, ptr %t2125
  %t2126 = mul i32 130, 4
  %t2127 = getelementptr i8, ptr %t1865, i32 %t2126
  store i32 0, ptr %t2127
  %t2128 = mul i32 131, 4
  %t2129 = getelementptr i8, ptr %t1865, i32 %t2128
  store i32 0, ptr %t2129
  %t2130 = mul i32 132, 4
  %t2131 = getelementptr i8, ptr %t1865, i32 %t2130
  store i32 0, ptr %t2131
  %t2132 = mul i32 133, 4
  %t2133 = getelementptr i8, ptr %t1865, i32 %t2132
  store i32 0, ptr %t2133
  %t2134 = mul i32 134, 4
  %t2135 = getelementptr i8, ptr %t1865, i32 %t2134
  store i32 72, ptr %t2135
  %t2136 = mul i32 135, 4
  %t2137 = getelementptr i8, ptr %t1865, i32 %t2136
  store i32 0, ptr %t2137
  %t2138 = mul i32 136, 4
  %t2139 = getelementptr i8, ptr %t1865, i32 %t2138
  store i32 0, ptr %t2139
  %t2140 = mul i32 137, 4
  %t2141 = getelementptr i8, ptr %t1865, i32 %t2140
  store i32 0, ptr %t2141
  %t2142 = mul i32 138, 4
  %t2143 = getelementptr i8, ptr %t1865, i32 %t2142
  store i32 0, ptr %t2143
  %t2144 = mul i32 139, 4
  %t2145 = getelementptr i8, ptr %t1865, i32 %t2144
  store i32 70, ptr %t2145
  %t2146 = mul i32 140, 4
  %t2147 = getelementptr i8, ptr %t1865, i32 %t2146
  store i32 0, ptr %t2147
  %t2148 = mul i32 141, 4
  %t2149 = getelementptr i8, ptr %t1865, i32 %t2148
  store i32 69, ptr %t2149
  %t2150 = mul i32 142, 4
  %t2151 = getelementptr i8, ptr %t1865, i32 %t2150
  store i32 0, ptr %t2151
  %t2152 = mul i32 143, 4
  %t2153 = getelementptr i8, ptr %t1865, i32 %t2152
  store i32 68, ptr %t2153
  %t2154 = mul i32 144, 4
  %t2155 = getelementptr i8, ptr %t1865, i32 %t2154
  store i32 0, ptr %t2155
  %t2156 = mul i32 145, 4
  %t2157 = getelementptr i8, ptr %t1865, i32 %t2156
  store i32 0, ptr %t2157
  %t2158 = mul i32 146, 4
  %t2159 = getelementptr i8, ptr %t1865, i32 %t2158
  store i32 0, ptr %t2159
  %t2160 = mul i32 147, 4
  %t2161 = getelementptr i8, ptr %t1865, i32 %t2160
  store i32 66, ptr %t2161
  %t2162 = mul i32 148, 4
  %t2163 = getelementptr i8, ptr %t1865, i32 %t2162
  store i32 0, ptr %t2163
  %t2164 = mul i32 149, 4
  %t2165 = getelementptr i8, ptr %t1865, i32 %t2164
  store i32 0, ptr %t2165
  %t2166 = mul i32 150, 4
  %t2167 = getelementptr i8, ptr %t1865, i32 %t2166
  store i32 0, ptr %t2167
  %t2168 = mul i32 151, 4
  %t2169 = getelementptr i8, ptr %t1865, i32 %t2168
  store i32 0, ptr %t2169
  %t2170 = mul i32 152, 4
  %t2171 = getelementptr i8, ptr %t1865, i32 %t2170
  store i32 0, ptr %t2171
  %t2172 = mul i32 153, 4
  %t2173 = getelementptr i8, ptr %t1865, i32 %t2172
  store i32 0, ptr %t2173
  %t2174 = mul i32 154, 4
  %t2175 = getelementptr i8, ptr %t1865, i32 %t2174
  store i32 0, ptr %t2175
  %t2176 = mul i32 155, 4
  %t2177 = getelementptr i8, ptr %t1865, i32 %t2176
  store i32 0, ptr %t2177
  %t2178 = mul i32 156, 4
  %t2179 = getelementptr i8, ptr %t1865, i32 %t2178
  store i32 0, ptr %t2179
  %t2180 = mul i32 157, 4
  %t2181 = getelementptr i8, ptr %t1865, i32 %t2180
  store i32 63, ptr %t2181
  %t2182 = mul i32 158, 4
  %t2183 = getelementptr i8, ptr %t1865, i32 %t2182
  store i32 63, ptr %t2183
  %t2184 = mul i32 159, 4
  %t2185 = getelementptr i8, ptr %t1865, i32 %t2184
  store i32 0, ptr %t2185
  %t2186 = mul i32 160, 4
  %t2187 = getelementptr i8, ptr %t1865, i32 %t2186
  store i32 0, ptr %t2187
  %t2188 = mul i32 161, 4
  %t2189 = getelementptr i8, ptr %t1865, i32 %t2188
  store i32 0, ptr %t2189
  %t2190 = mul i32 162, 4
  %t2191 = getelementptr i8, ptr %t1865, i32 %t2190
  store i32 61, ptr %t2191
  %t2192 = mul i32 163, 4
  %t2193 = getelementptr i8, ptr %t1865, i32 %t2192
  store i32 0, ptr %t2193
  %t2194 = mul i32 164, 4
  %t2195 = getelementptr i8, ptr %t1865, i32 %t2194
  store i32 0, ptr %t2195
  %t2196 = mul i32 165, 4
  %t2197 = getelementptr i8, ptr %t1865, i32 %t2196
  store i32 0, ptr %t2197
  %t2198 = mul i32 166, 4
  %t2199 = getelementptr i8, ptr %t1865, i32 %t2198
  store i32 59, ptr %t2199
  %t2200 = mul i32 167, 4
  %t2201 = getelementptr i8, ptr %t1865, i32 %t2200
  store i32 59, ptr %t2201
  %t2202 = mul i32 168, 4
  %t2203 = getelementptr i8, ptr %t1865, i32 %t2202
  store i32 0, ptr %t2203
  %t2204 = mul i32 169, 4
  %t2205 = getelementptr i8, ptr %t1865, i32 %t2204
  store i32 0, ptr %t2205
  %t2206 = mul i32 170, 4
  %t2207 = getelementptr i8, ptr %t1865, i32 %t2206
  store i32 0, ptr %t2207
  %t2208 = mul i32 171, 4
  %t2209 = getelementptr i8, ptr %t1865, i32 %t2208
  store i32 0, ptr %t2209
  %t2210 = mul i32 172, 4
  %t2211 = getelementptr i8, ptr %t1865, i32 %t2210
  store i32 0, ptr %t2211
  %t2212 = mul i32 173, 4
  %t2213 = getelementptr i8, ptr %t1865, i32 %t2212
  store i32 0, ptr %t2213
  %t2214 = mul i32 174, 4
  %t2215 = getelementptr i8, ptr %t1865, i32 %t2214
  store i32 56, ptr %t2215
  %t2216 = mul i32 175, 4
  %t2217 = getelementptr i8, ptr %t1865, i32 %t2216
  store i32 0, ptr %t2217
  %t2218 = mul i32 176, 4
  %t2219 = getelementptr i8, ptr %t1865, i32 %t2218
  store i32 0, ptr %t2219
  %t2220 = mul i32 177, 4
  %t2221 = getelementptr i8, ptr %t1865, i32 %t2220
  store i32 0, ptr %t2221
  %t2222 = mul i32 178, 4
  %t2223 = getelementptr i8, ptr %t1865, i32 %t2222
  store i32 0, ptr %t2223
  %t2224 = mul i32 179, 4
  %t2225 = getelementptr i8, ptr %t1865, i32 %t2224
  store i32 0, ptr %t2225
  %t2226 = mul i32 180, 4
  %t2227 = getelementptr i8, ptr %t1865, i32 %t2226
  store i32 0, ptr %t2227
  %t2228 = mul i32 181, 4
  %t2229 = getelementptr i8, ptr %t1865, i32 %t2228
  store i32 54, ptr %t2229
  %t2230 = mul i32 182, 4
  %t2231 = getelementptr i8, ptr %t1865, i32 %t2230
  store i32 54, ptr %t2231
  %t2232 = mul i32 183, 4
  %t2233 = getelementptr i8, ptr %t1865, i32 %t2232
  store i32 0, ptr %t2233
  %t2234 = mul i32 184, 4
  %t2235 = getelementptr i8, ptr %t1865, i32 %t2234
  store i32 53, ptr %t2235
  %t2236 = mul i32 185, 4
  %t2237 = getelementptr i8, ptr %t1865, i32 %t2236
  store i32 0, ptr %t2237
  %t2238 = mul i32 186, 4
  %t2239 = getelementptr i8, ptr %t1865, i32 %t2238
  store i32 52, ptr %t2239
  %t2240 = mul i32 187, 4
  %t2241 = getelementptr i8, ptr %t1865, i32 %t2240
  store i32 0, ptr %t2241
  %t2242 = mul i32 188, 4
  %t2243 = getelementptr i8, ptr %t1865, i32 %t2242
  store i32 0, ptr %t2243
  %t2244 = mul i32 189, 4
  %t2245 = getelementptr i8, ptr %t1865, i32 %t2244
  store i32 52, ptr %t2245
  %t2246 = mul i32 190, 4
  %t2247 = getelementptr i8, ptr %t1865, i32 %t2246
  store i32 52, ptr %t2247
  %t2248 = mul i32 191, 4
  %t2249 = getelementptr i8, ptr %t1865, i32 %t2248
  store i32 52, ptr %t2249
  %t2250 = mul i32 192, 4
  %t2251 = getelementptr i8, ptr %t1865, i32 %t2250
  store i32 52, ptr %t2251
  %t2252 = mul i32 193, 4
  %t2253 = getelementptr i8, ptr %t1865, i32 %t2252
  store i32 0, ptr %t2253
  %t2254 = mul i32 194, 4
  %t2255 = getelementptr i8, ptr %t1865, i32 %t2254
  store i32 0, ptr %t2255
  %t2256 = mul i32 195, 4
  %t2257 = getelementptr i8, ptr %t1865, i32 %t2256
  store i32 0, ptr %t2257
  %t2258 = mul i32 196, 4
  %t2259 = getelementptr i8, ptr %t1865, i32 %t2258
  store i32 0, ptr %t2259
  %t2260 = mul i32 197, 4
  %t2261 = getelementptr i8, ptr %t1865, i32 %t2260
  store i32 0, ptr %t2261
  %t2262 = mul i32 198, 4
  %t2263 = getelementptr i8, ptr %t1865, i32 %t2262
  store i32 0, ptr %t2263
  %t2264 = mul i32 199, 4
  %t2265 = getelementptr i8, ptr %t1865, i32 %t2264
  store i32 49, ptr %t2265
  %t2266 = mul i32 200, 4
  %t2267 = getelementptr i8, ptr %t1865, i32 %t2266
  store i32 0, ptr %t2267
  %t2268 = mul i32 201, 4
  %t2269 = getelementptr i8, ptr %t1865, i32 %t2268
  store i32 0, ptr %t2269
  %t2270 = mul i32 202, 4
  %t2271 = getelementptr i8, ptr %t1865, i32 %t2270
  store i32 47, ptr %t2271
  %t2272 = mul i32 203, 4
  %t2273 = getelementptr i8, ptr %t1865, i32 %t2272
  store i32 0, ptr %t2273
  %t2274 = mul i32 204, 4
  %t2275 = getelementptr i8, ptr %t1865, i32 %t2274
  store i32 46, ptr %t2275
  %t2276 = mul i32 205, 4
  %t2277 = getelementptr i8, ptr %t1865, i32 %t2276
  store i32 46, ptr %t2277
  %t2278 = mul i32 206, 4
  %t2279 = getelementptr i8, ptr %t1865, i32 %t2278
  store i32 46, ptr %t2279
  %t2280 = mul i32 207, 4
  %t2281 = getelementptr i8, ptr %t1865, i32 %t2280
  store i32 0, ptr %t2281
  %t2282 = mul i32 208, 4
  %t2283 = getelementptr i8, ptr %t1865, i32 %t2282
  store i32 46, ptr %t2283
  %t2284 = mul i32 209, 4
  %t2285 = getelementptr i8, ptr %t1865, i32 %t2284
  store i32 0, ptr %t2285
  %t2286 = mul i32 210, 4
  %t2287 = getelementptr i8, ptr %t1865, i32 %t2286
  store i32 45, ptr %t2287
  %t2288 = mul i32 211, 4
  %t2289 = getelementptr i8, ptr %t1865, i32 %t2288
  store i32 0, ptr %t2289
  %t2290 = mul i32 212, 4
  %t2291 = getelementptr i8, ptr %t1865, i32 %t2290
  store i32 0, ptr %t2291
  %t2292 = mul i32 213, 4
  %t2293 = getelementptr i8, ptr %t1865, i32 %t2292
  store i32 0, ptr %t2293
  %t2294 = mul i32 214, 4
  %t2295 = getelementptr i8, ptr %t1865, i32 %t2294
  store i32 0, ptr %t2295
  %t2296 = mul i32 215, 4
  %t2297 = getelementptr i8, ptr %t1865, i32 %t2296
  store i32 42, ptr %t2297
  %t2298 = mul i32 216, 4
  %t2299 = getelementptr i8, ptr %t1865, i32 %t2298
  store i32 42, ptr %t2299
  %t2300 = mul i32 217, 4
  %t2301 = getelementptr i8, ptr %t1865, i32 %t2300
  store i32 42, ptr %t2301
  %t2302 = mul i32 218, 4
  %t2303 = getelementptr i8, ptr %t1865, i32 %t2302
  store i32 0, ptr %t2303
  %t2304 = mul i32 219, 4
  %t2305 = getelementptr i8, ptr %t1865, i32 %t2304
  store i32 0, ptr %t2305
  %t2306 = mul i32 220, 4
  %t2307 = getelementptr i8, ptr %t1865, i32 %t2306
  store i32 0, ptr %t2307
  %t2308 = mul i32 221, 4
  %t2309 = getelementptr i8, ptr %t1865, i32 %t2308
  store i32 40, ptr %t2309
  %t2310 = mul i32 222, 4
  %t2311 = getelementptr i8, ptr %t1865, i32 %t2310
  store i32 0, ptr %t2311
  %t2312 = mul i32 223, 4
  %t2313 = getelementptr i8, ptr %t1865, i32 %t2312
  store i32 40, ptr %t2313
  %t2314 = mul i32 224, 4
  %t2315 = getelementptr i8, ptr %t1865, i32 %t2314
  store i32 0, ptr %t2315
  %t2316 = mul i32 225, 4
  %t2317 = getelementptr i8, ptr %t1865, i32 %t2316
  store i32 39, ptr %t2317
  %t2318 = mul i32 226, 4
  %t2319 = getelementptr i8, ptr %t1865, i32 %t2318
  store i32 0, ptr %t2319
  %t2320 = mul i32 227, 4
  %t2321 = getelementptr i8, ptr %t1865, i32 %t2320
  store i32 0, ptr %t2321
  %t2322 = mul i32 228, 4
  %t2323 = getelementptr i8, ptr %t1865, i32 %t2322
  store i32 0, ptr %t2323
  %t2324 = mul i32 229, 4
  %t2325 = getelementptr i8, ptr %t1865, i32 %t2324
  store i32 0, ptr %t2325
  %t2326 = mul i32 230, 4
  %t2327 = getelementptr i8, ptr %t1865, i32 %t2326
  store i32 0, ptr %t2327
  %t2328 = mul i32 231, 4
  %t2329 = getelementptr i8, ptr %t1865, i32 %t2328
  store i32 0, ptr %t2329
  %t2330 = mul i32 232, 4
  %t2331 = getelementptr i8, ptr %t1865, i32 %t2330
  store i32 36, ptr %t2331
  %t2332 = mul i32 233, 4
  %t2333 = getelementptr i8, ptr %t1865, i32 %t2332
  store i32 0, ptr %t2333
  %t2334 = mul i32 234, 4
  %t2335 = getelementptr i8, ptr %t1865, i32 %t2334
  store i32 35, ptr %t2335
  %t2336 = mul i32 235, 4
  %t2337 = getelementptr i8, ptr %t1865, i32 %t2336
  store i32 35, ptr %t2337
  %t2338 = mul i32 236, 4
  %t2339 = getelementptr i8, ptr %t1865, i32 %t2338
  store i32 35, ptr %t2339
  %t2340 = mul i32 237, 4
  %t2341 = getelementptr i8, ptr %t1865, i32 %t2340
  store i32 0, ptr %t2341
  %t2342 = mul i32 238, 4
  %t2343 = getelementptr i8, ptr %t1865, i32 %t2342
  store i32 0, ptr %t2343
  %t2344 = mul i32 239, 4
  %t2345 = getelementptr i8, ptr %t1865, i32 %t2344
  store i32 0, ptr %t2345
  %t2346 = mul i32 240, 4
  %t2347 = getelementptr i8, ptr %t1865, i32 %t2346
  store i32 34, ptr %t2347
  %t2348 = mul i32 241, 4
  %t2349 = getelementptr i8, ptr %t1865, i32 %t2348
  store i32 0, ptr %t2349
  %t2350 = mul i32 242, 4
  %t2351 = getelementptr i8, ptr %t1865, i32 %t2350
  store i32 0, ptr %t2351
  %t2352 = mul i32 243, 4
  %t2353 = getelementptr i8, ptr %t1865, i32 %t2352
  store i32 33, ptr %t2353
  %t2354 = mul i32 244, 4
  %t2355 = getelementptr i8, ptr %t1865, i32 %t2354
  store i32 0, ptr %t2355
  %t2356 = mul i32 245, 4
  %t2357 = getelementptr i8, ptr %t1865, i32 %t2356
  store i32 32, ptr %t2357
  %t2358 = mul i32 246, 4
  %t2359 = getelementptr i8, ptr %t1865, i32 %t2358
  store i32 0, ptr %t2359
  %t2360 = mul i32 247, 4
  %t2361 = getelementptr i8, ptr %t1865, i32 %t2360
  store i32 32, ptr %t2361
  %t2362 = mul i32 248, 4
  %t2363 = getelementptr i8, ptr %t1865, i32 %t2362
  store i32 0, ptr %t2363
  %t2364 = mul i32 249, 4
  %t2365 = getelementptr i8, ptr %t1865, i32 %t2364
  store i32 0, ptr %t2365
  %t2366 = mul i32 250, 4
  %t2367 = getelementptr i8, ptr %t1865, i32 %t2366
  store i32 0, ptr %t2367
  %t2368 = mul i32 251, 4
  %t2369 = getelementptr i8, ptr %t1865, i32 %t2368
  store i32 32, ptr %t2369
  %t2370 = mul i32 252, 4
  %t2371 = getelementptr i8, ptr %t1865, i32 %t2370
  store i32 0, ptr %t2371
  %t2372 = mul i32 253, 4
  %t2373 = getelementptr i8, ptr %t1865, i32 %t2372
  store i32 32, ptr %t2373
  %t2374 = mul i32 254, 4
  %t2375 = getelementptr i8, ptr %t1865, i32 %t2374
  store i32 32, ptr %t2375
  %t2376 = mul i32 255, 4
  %t2377 = getelementptr i8, ptr %t1865, i32 %t2376
  store i32 0, ptr %t2377
  %t2378 = mul i32 256, 4
  %t2379 = getelementptr i8, ptr %t1865, i32 %t2378
  store i32 31, ptr %t2379
  %t2380 = mul i32 257, 4
  %t2381 = getelementptr i8, ptr %t1865, i32 %t2380
  store i32 0, ptr %t2381
  %t2382 = mul i32 258, 4
  %t2383 = getelementptr i8, ptr %t1865, i32 %t2382
  store i32 31, ptr %t2383
  %t2384 = mul i32 259, 4
  %t2385 = getelementptr i8, ptr %t1865, i32 %t2384
  store i32 0, ptr %t2385
  %t2386 = mul i32 260, 4
  %t2387 = getelementptr i8, ptr %t1865, i32 %t2386
  store i32 0, ptr %t2387
  %t2388 = mul i32 261, 4
  %t2389 = getelementptr i8, ptr %t1865, i32 %t2388
  store i32 0, ptr %t2389
  %t2390 = mul i32 262, 4
  %t2391 = getelementptr i8, ptr %t1865, i32 %t2390
  store i32 0, ptr %t2391
  %t2392 = mul i32 263, 4
  %t2393 = getelementptr i8, ptr %t1865, i32 %t2392
  store i32 28, ptr %t2393
  %t2394 = mul i32 264, 4
  %t2395 = getelementptr i8, ptr %t1865, i32 %t2394
  store i32 28, ptr %t2395
  %t2396 = mul i32 265, 4
  %t2397 = getelementptr i8, ptr %t1865, i32 %t2396
  store i32 0, ptr %t2397
  %t2398 = mul i32 266, 4
  %t2399 = getelementptr i8, ptr %t1865, i32 %t2398
  store i32 0, ptr %t2399
  %t2400 = mul i32 267, 4
  %t2401 = getelementptr i8, ptr %t1865, i32 %t2400
  store i32 26, ptr %t2401
  %t2402 = mul i32 268, 4
  %t2403 = getelementptr i8, ptr %t1865, i32 %t2402
  store i32 0, ptr %t2403
  %t2404 = mul i32 269, 4
  %t2405 = getelementptr i8, ptr %t1865, i32 %t2404
  store i32 0, ptr %t2405
  %t2406 = mul i32 270, 4
  %t2407 = getelementptr i8, ptr %t1865, i32 %t2406
  store i32 0, ptr %t2407
  %t2408 = mul i32 271, 4
  %t2409 = getelementptr i8, ptr %t1865, i32 %t2408
  store i32 24, ptr %t2409
  %t2410 = mul i32 272, 4
  %t2411 = getelementptr i8, ptr %t1865, i32 %t2410
  store i32 0, ptr %t2411
  %t2412 = mul i32 273, 4
  %t2413 = getelementptr i8, ptr %t1865, i32 %t2412
  store i32 0, ptr %t2413
  %t2414 = mul i32 274, 4
  %t2415 = getelementptr i8, ptr %t1865, i32 %t2414
  store i32 0, ptr %t2415
  %t2416 = mul i32 275, 4
  %t2417 = getelementptr i8, ptr %t1865, i32 %t2416
  store i32 0, ptr %t2417
  %t2418 = mul i32 276, 4
  %t2419 = getelementptr i8, ptr %t1865, i32 %t2418
  store i32 0, ptr %t2419
  %t2420 = mul i32 277, 4
  %t2421 = getelementptr i8, ptr %t1865, i32 %t2420
  store i32 0, ptr %t2421
  %t2422 = mul i32 278, 4
  %t2423 = getelementptr i8, ptr %t1865, i32 %t2422
  store i32 0, ptr %t2423
  %t2424 = mul i32 279, 4
  %t2425 = getelementptr i8, ptr %t1865, i32 %t2424
  store i32 0, ptr %t2425
  %t2426 = mul i32 280, 4
  %t2427 = getelementptr i8, ptr %t1865, i32 %t2426
  store i32 0, ptr %t2427
  %t2428 = mul i32 281, 4
  %t2429 = getelementptr i8, ptr %t1865, i32 %t2428
  store i32 0, ptr %t2429
  %t2430 = mul i32 282, 4
  %t2431 = getelementptr i8, ptr %t1865, i32 %t2430
  store i32 0, ptr %t2431
  %t2432 = mul i32 283, 4
  %t2433 = getelementptr i8, ptr %t1865, i32 %t2432
  store i32 0, ptr %t2433
  %t2434 = mul i32 284, 4
  %t2435 = getelementptr i8, ptr %t1865, i32 %t2434
  store i32 19, ptr %t2435
  %t2436 = mul i32 285, 4
  %t2437 = getelementptr i8, ptr %t1865, i32 %t2436
  store i32 19, ptr %t2437
  %t2438 = mul i32 286, 4
  %t2439 = getelementptr i8, ptr %t1865, i32 %t2438
  store i32 0, ptr %t2439
  %t2440 = mul i32 287, 4
  %t2441 = getelementptr i8, ptr %t1865, i32 %t2440
  store i32 0, ptr %t2441
  %t2442 = mul i32 288, 4
  %t2443 = getelementptr i8, ptr %t1865, i32 %t2442
  store i32 0, ptr %t2443
  %t2444 = mul i32 289, 4
  %t2445 = getelementptr i8, ptr %t1865, i32 %t2444
  store i32 0, ptr %t2445
  %t2446 = mul i32 290, 4
  %t2447 = getelementptr i8, ptr %t1865, i32 %t2446
  store i32 0, ptr %t2447
  %t2448 = mul i32 291, 4
  %t2449 = getelementptr i8, ptr %t1865, i32 %t2448
  store i32 0, ptr %t2449
  %t2450 = mul i32 292, 4
  %t2451 = getelementptr i8, ptr %t1865, i32 %t2450
  store i32 0, ptr %t2451
  %t2452 = mul i32 293, 4
  %t2453 = getelementptr i8, ptr %t1865, i32 %t2452
  store i32 14, ptr %t2453
  %t2454 = mul i32 294, 4
  %t2455 = getelementptr i8, ptr %t1865, i32 %t2454
  store i32 0, ptr %t2455
  %t2456 = mul i32 295, 4
  %t2457 = getelementptr i8, ptr %t1865, i32 %t2456
  store i32 0, ptr %t2457
  %t2458 = mul i32 296, 4
  %t2459 = getelementptr i8, ptr %t1865, i32 %t2458
  store i32 14, ptr %t2459
  %t2460 = mul i32 297, 4
  %t2461 = getelementptr i8, ptr %t1865, i32 %t2460
  store i32 0, ptr %t2461
  %t2462 = mul i32 298, 4
  %t2463 = getelementptr i8, ptr %t1865, i32 %t2462
  store i32 0, ptr %t2463
  %t2464 = mul i32 299, 4
  %t2465 = getelementptr i8, ptr %t1865, i32 %t2464
  store i32 0, ptr %t2465
  %a1.slot2466 = alloca ptr
  %a1.owned2466 = alloca i1
  store ptr %t1862, ptr %a1.slot2466
  store i1 true, ptr %a1.owned2466
  %t2467 = call ptr @malloc(i64 32)
  %t2468 = icmp ne ptr %t2467, null
  br i1 %t2468, label %alloc.ok12, label %alloc.fail12
alloc.fail12:
  %t2469 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2469)
  unreachable
alloc.ok12:
  store i64 6, ptr %t2467
  %t2470 = getelementptr inbounds i8, ptr %t2467, i64 8
  %t2471 = mul i32 0, 4
  %t2472 = getelementptr i8, ptr %t2470, i32 %t2471
  store i32 105, ptr %t2472
  %t2473 = mul i32 1, 4
  %t2474 = getelementptr i8, ptr %t2470, i32 %t2473
  store i32 86, ptr %t2474
  %t2475 = mul i32 2, 4
  %t2476 = getelementptr i8, ptr %t2470, i32 %t2475
  store i32 66, ptr %t2476
  %t2477 = mul i32 3, 4
  %t2478 = getelementptr i8, ptr %t2470, i32 %t2477
  store i32 49, ptr %t2478
  %t2479 = mul i32 4, 4
  %t2480 = getelementptr i8, ptr %t2470, i32 %t2479
  store i32 32, ptr %t2480
  %t2481 = mul i32 5, 4
  %t2482 = getelementptr i8, ptr %t2470, i32 %t2481
  store i32 12, ptr %t2482
  %ck_len.slot2483 = alloca ptr
  %ck_len.owned2483 = alloca i1
  store ptr %t2467, ptr %ck_len.slot2483
  store i1 true, ptr %ck_len.owned2483
  %ck.slot2484 = alloca i32
  store i32 0, ptr %ck.slot2484
  store i32 0, ptr %i.slot612
  br label %while.cond13
while.cond13:
  %t2485 = load i32, ptr %i.slot612
  %t2486 = icmp slt i32 %t2485, 300
  br i1 %t2486, label %while.body13, label %while.end13
while.body13:
  %t2487 = load i32, ptr %i.slot612
  %t2488 = icmp sgt i32 %t2487, 0
  br i1 %t2488, label %and.rhs15, label %and.short15
and.short15:
  br label %and.end15
and.rhs15:
  %t2489 = load i32, ptr %i.slot612
  %t2491 = icmp ne i32 50, 0
  br i1 %t2491, label %integer.divisor.ok16, label %integer.divisor.fail16
integer.divisor.fail16:
  %t2492 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2492)
  unreachable
integer.divisor.ok16:
  %t2493 = icmp eq i32 %t2489, -2147483648
  %t2494 = icmp eq i32 50, -1
  %t2495 = and i1 %t2493, %t2494
  %t2496 = xor i1 %t2495, true
  br i1 %t2496, label %integer.overflow.ok17, label %integer.overflow.fail17
integer.overflow.fail17:
  %t2497 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2497)
  unreachable
integer.overflow.ok17:
  %t2490 = srem i32 %t2489, 50
  %t2498 = icmp eq i32 %t2490, 0
  br label %and.rhs.join15
and.rhs.join15:
  br label %and.end15
and.end15:
  %t2499 = phi i1 [ false, %and.short15 ], [ %t2498, %and.rhs.join15 ]
  br i1 %t2499, label %if.then14, label %if.else14
if.then14:
  %t2500 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2501 = call i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2500)
  %t2502 = load ptr, ptr %ck_len.slot2483
  %t2503 = load i32, ptr %ck.slot2484
  %t2504 = load i64, ptr %t2502
  %t2505 = zext i32 %t2503 to i64
  %t2506 = icmp ult i64 %t2505, %t2504
  br i1 %t2506, label %bounds.ok19, label %bounds.fail19
bounds.fail19:
  %t2507 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.11, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2507)
  unreachable
bounds.ok19:
  %t2508 = getelementptr inbounds i8, ptr %t2502, i64 8
  %t2509 = mul i32 %t2503, 4
  %t2510 = getelementptr i8, ptr %t2508, i32 %t2509
  %t2511 = load i32, ptr %t2510
  %t2512 = icmp ne i32 %t2501, %t2511
  br i1 %t2512, label %if.then18, label %if.else18
if.then18:
  %t2513 = getelementptr inbounds { i32, [44 x i8] }, ptr @.str.12, i32 0, i32 1
  %t2514 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2514, ptr %t2513)
  %t2515 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t2515)
  call i32 @putchar(i32 10)
  %t2516 = load i32, ptr %ck.slot2484
  %t2517 = add i32 111, %t2516
  %t2518 = load i1, ptr %ck_len.owned2483
  br i1 %t2518, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t2519 = load ptr, ptr %ck_len.slot2483
  %t2520 = load i64, ptr %t2519
  call void @free(ptr %t2519)
  br label %drop.local.end20
drop.local.end20:
  %t2521 = load i1, ptr %a0.owned1861
  br i1 %t2521, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t2522 = load ptr, ptr %a0.slot1861
  %t2523 = load i64, ptr %t2522
  call void @free(ptr %t2522)
  br label %drop.local.end21
drop.local.end21:
  %t2524 = load i1, ptr %ops.owned1256
  br i1 %t2524, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t2525 = load ptr, ptr %ops.slot1256
  %t2526 = load i64, ptr %t2525
  call void @free(ptr %t2525)
  br label %drop.local.end22
drop.local.end22:
  %t2527 = load i1, ptr %fill_len.owned611
  br i1 %t2527, label %drop.local.body23, label %drop.local.end23
drop.local.body23:
  %t2528 = load ptr, ptr %fill_len.slot611
  %t2529 = load i64, ptr %t2528
  call void @free(ptr %t2528)
  br label %drop.local.end23
drop.local.end23:
  %t2530 = load i1, ptr %a1.owned2466
  br i1 %t2530, label %drop.local.body24, label %drop.local.end24
drop.local.body24:
  %t2531 = load ptr, ptr %a1.slot2466
  %t2532 = load i64, ptr %t2531
  call void @free(ptr %t2531)
  br label %drop.local.end24
drop.local.end24:
  %t2533 = load i1, ptr %fill_values.owned306
  br i1 %t2533, label %drop.local.body25, label %drop.local.end25
drop.local.body25:
  %t2534 = load ptr, ptr %fill_values.slot306
  %t2535 = load i64, ptr %t2534
  call void @free(ptr %t2534)
  br label %drop.local.end25
drop.local.end25:
  %t2536 = load i1, ptr %s.owned1
  br i1 %t2536, label %drop.local.body26, label %drop.local.end26
drop.local.body26:
  %t2537 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2537)
  br label %drop.local.end26
drop.local.end26:
  ret i32 %t2517
if.else18:
  br label %if.end18
if.end18:
  %t2538 = load i32, ptr %ck.slot2484
  %t2539 = add i32 %t2538, 1
  store i32 %t2539, ptr %ck.slot2484
  br label %if.end14
if.else14:
  br label %if.end14
if.end14:
  %t2540 = load ptr, ptr %ops.slot1256
  %t2541 = load i32, ptr %i.slot612
  %t2542 = load i64, ptr %t2540
  %t2543 = zext i32 %t2541 to i64
  %t2544 = icmp ult i64 %t2543, %t2542
  br i1 %t2544, label %bounds.ok27, label %bounds.fail27
bounds.fail27:
  %t2545 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2545)
  unreachable
bounds.ok27:
  %t2546 = getelementptr inbounds i8, ptr %t2540, i64 8
  %t2547 = mul i32 %t2541, 4
  %t2548 = getelementptr i8, ptr %t2546, i32 %t2547
  %t2549 = load i32, ptr %t2548
  %op.slot2550 = alloca i32
  store i32 %t2549, ptr %op.slot2550
  %t2551 = load i32, ptr %op.slot2550
  %t2552 = icmp eq i32 %t2551, 0
  br i1 %t2552, label %if.then28, label %if.else28
if.then28:
  %t2553 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2554 = load ptr, ptr %a0.slot1861
  %t2555 = load i32, ptr %i.slot612
  %t2556 = load i64, ptr %t2554
  %t2557 = zext i32 %t2555 to i64
  %t2558 = icmp ult i64 %t2557, %t2556
  br i1 %t2558, label %bounds.ok29, label %bounds.fail29
bounds.fail29:
  %t2559 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2559)
  unreachable
bounds.ok29:
  %t2560 = getelementptr inbounds i8, ptr %t2554, i64 8
  %t2561 = mul i32 %t2555, 4
  %t2562 = getelementptr i8, ptr %t2560, i32 %t2561
  %t2563 = load i32, ptr %t2562
  call void @set_remove$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2553, i32 %t2563)
  br label %if.end28
if.else28:
  %t2564 = load i32, ptr %op.slot2550
  %t2565 = icmp eq i32 %t2564, 1
  br i1 %t2565, label %if.then30, label %if.else30
if.then30:
  %t2566 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2567 = load ptr, ptr %a0.slot1861
  %t2568 = load i32, ptr %i.slot612
  %t2569 = load i64, ptr %t2567
  %t2570 = zext i32 %t2568 to i64
  %t2571 = icmp ult i64 %t2570, %t2569
  br i1 %t2571, label %bounds.ok31, label %bounds.fail31
bounds.fail31:
  %t2572 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2572)
  unreachable
bounds.ok31:
  %t2573 = getelementptr inbounds i8, ptr %t2567, i64 8
  %t2574 = mul i32 %t2568, 4
  %t2575 = getelementptr i8, ptr %t2573, i32 %t2574
  %t2576 = load i32, ptr %t2575
  %t2577 = call i1 @set_contains$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2566, i32 %t2576)
  %present.slot2578 = alloca i1
  store i1 %t2577, ptr %present.slot2578
  %t2579 = load i1, ptr %present.slot2578
  br i1 %t2579, label %and.rhs33, label %and.short33
and.short33:
  br label %and.end33
and.rhs33:
  %t2580 = load ptr, ptr %a1.slot2466
  %t2581 = load i32, ptr %i.slot612
  %t2582 = load i64, ptr %t2580
  %t2583 = zext i32 %t2581 to i64
  %t2584 = icmp ult i64 %t2583, %t2582
  br i1 %t2584, label %bounds.ok34, label %bounds.fail34
bounds.fail34:
  %t2585 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2585)
  unreachable
bounds.ok34:
  %t2586 = getelementptr inbounds i8, ptr %t2580, i64 8
  %t2587 = mul i32 %t2581, 4
  %t2588 = getelementptr i8, ptr %t2586, i32 %t2587
  %t2589 = load i32, ptr %t2588
  %t2590 = icmp eq i32 %t2589, 0
  br label %and.rhs.join33
and.rhs.join33:
  br label %and.end33
and.end33:
  %t2591 = phi i1 [ false, %and.short33 ], [ %t2590, %and.rhs.join33 ]
  br i1 %t2591, label %if.then32, label %if.else32
if.then32:
  %t2592 = getelementptr inbounds { i32, [40 x i8] }, ptr @.str.17, i32 0, i32 1
  %t2593 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2593, ptr %t2592)
  %t2594 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t2594)
  call i32 @putchar(i32 10)
  %t2595 = load i1, ptr %ck_len.owned2483
  br i1 %t2595, label %drop.local.body35, label %drop.local.end35
drop.local.body35:
  %t2596 = load ptr, ptr %ck_len.slot2483
  %t2597 = load i64, ptr %t2596
  call void @free(ptr %t2596)
  br label %drop.local.end35
drop.local.end35:
  %t2598 = load i1, ptr %a0.owned1861
  br i1 %t2598, label %drop.local.body36, label %drop.local.end36
drop.local.body36:
  %t2599 = load ptr, ptr %a0.slot1861
  %t2600 = load i64, ptr %t2599
  call void @free(ptr %t2599)
  br label %drop.local.end36
drop.local.end36:
  %t2601 = load i1, ptr %ops.owned1256
  br i1 %t2601, label %drop.local.body37, label %drop.local.end37
drop.local.body37:
  %t2602 = load ptr, ptr %ops.slot1256
  %t2603 = load i64, ptr %t2602
  call void @free(ptr %t2602)
  br label %drop.local.end37
drop.local.end37:
  %t2604 = load i1, ptr %fill_len.owned611
  br i1 %t2604, label %drop.local.body38, label %drop.local.end38
drop.local.body38:
  %t2605 = load ptr, ptr %fill_len.slot611
  %t2606 = load i64, ptr %t2605
  call void @free(ptr %t2605)
  br label %drop.local.end38
drop.local.end38:
  %t2607 = load i1, ptr %a1.owned2466
  br i1 %t2607, label %drop.local.body39, label %drop.local.end39
drop.local.body39:
  %t2608 = load ptr, ptr %a1.slot2466
  %t2609 = load i64, ptr %t2608
  call void @free(ptr %t2608)
  br label %drop.local.end39
drop.local.end39:
  %t2610 = load i1, ptr %fill_values.owned306
  br i1 %t2610, label %drop.local.body40, label %drop.local.end40
drop.local.body40:
  %t2611 = load ptr, ptr %fill_values.slot306
  %t2612 = load i64, ptr %t2611
  call void @free(ptr %t2611)
  br label %drop.local.end40
drop.local.end40:
  %t2613 = load i1, ptr %s.owned1
  br i1 %t2613, label %drop.local.body41, label %drop.local.end41
drop.local.body41:
  %t2614 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2614)
  br label %drop.local.end41
drop.local.end41:
  ret i32 130
if.else32:
  br label %if.end32
if.end32:
  %t2615 = load i1, ptr %present.slot2578
  %t2616 = xor i1 %t2615, true
  br i1 %t2616, label %and.rhs43, label %and.short43
and.short43:
  br label %and.end43
and.rhs43:
  %t2617 = load ptr, ptr %a1.slot2466
  %t2618 = load i32, ptr %i.slot612
  %t2619 = load i64, ptr %t2617
  %t2620 = zext i32 %t2618 to i64
  %t2621 = icmp ult i64 %t2620, %t2619
  br i1 %t2621, label %bounds.ok44, label %bounds.fail44
bounds.fail44:
  %t2622 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2622)
  unreachable
bounds.ok44:
  %t2623 = getelementptr inbounds i8, ptr %t2617, i64 8
  %t2624 = mul i32 %t2618, 4
  %t2625 = getelementptr i8, ptr %t2623, i32 %t2624
  %t2626 = load i32, ptr %t2625
  %t2627 = icmp ne i32 %t2626, 0
  br label %and.rhs.join43
and.rhs.join43:
  br label %and.end43
and.end43:
  %t2628 = phi i1 [ false, %and.short43 ], [ %t2627, %and.rhs.join43 ]
  br i1 %t2628, label %if.then42, label %if.else42
if.then42:
  %t2629 = getelementptr inbounds { i32, [37 x i8] }, ptr @.str.19, i32 0, i32 1
  %t2630 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2630, ptr %t2629)
  %t2631 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t2631)
  call i32 @putchar(i32 10)
  %t2632 = load i1, ptr %ck_len.owned2483
  br i1 %t2632, label %drop.local.body45, label %drop.local.end45
drop.local.body45:
  %t2633 = load ptr, ptr %ck_len.slot2483
  %t2634 = load i64, ptr %t2633
  call void @free(ptr %t2633)
  br label %drop.local.end45
drop.local.end45:
  %t2635 = load i1, ptr %a0.owned1861
  br i1 %t2635, label %drop.local.body46, label %drop.local.end46
drop.local.body46:
  %t2636 = load ptr, ptr %a0.slot1861
  %t2637 = load i64, ptr %t2636
  call void @free(ptr %t2636)
  br label %drop.local.end46
drop.local.end46:
  %t2638 = load i1, ptr %ops.owned1256
  br i1 %t2638, label %drop.local.body47, label %drop.local.end47
drop.local.body47:
  %t2639 = load ptr, ptr %ops.slot1256
  %t2640 = load i64, ptr %t2639
  call void @free(ptr %t2639)
  br label %drop.local.end47
drop.local.end47:
  %t2641 = load i1, ptr %fill_len.owned611
  br i1 %t2641, label %drop.local.body48, label %drop.local.end48
drop.local.body48:
  %t2642 = load ptr, ptr %fill_len.slot611
  %t2643 = load i64, ptr %t2642
  call void @free(ptr %t2642)
  br label %drop.local.end48
drop.local.end48:
  %t2644 = load i1, ptr %a1.owned2466
  br i1 %t2644, label %drop.local.body49, label %drop.local.end49
drop.local.body49:
  %t2645 = load ptr, ptr %a1.slot2466
  %t2646 = load i64, ptr %t2645
  call void @free(ptr %t2645)
  br label %drop.local.end49
drop.local.end49:
  %t2647 = load i1, ptr %fill_values.owned306
  br i1 %t2647, label %drop.local.body50, label %drop.local.end50
drop.local.body50:
  %t2648 = load ptr, ptr %fill_values.slot306
  %t2649 = load i64, ptr %t2648
  call void @free(ptr %t2648)
  br label %drop.local.end50
drop.local.end50:
  %t2650 = load i1, ptr %s.owned1
  br i1 %t2650, label %drop.local.body51, label %drop.local.end51
drop.local.body51:
  %t2651 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2651)
  br label %drop.local.end51
drop.local.end51:
  ret i32 131
if.else42:
  br label %if.end42
if.end42:
  br label %if.end30
if.else30:
  %t2652 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2653 = call %set$s.i32$tag.flat_map @__noria_set_clone$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2652)
  %copy.slot2654 = alloca %set$s.i32$tag.flat_map
  %copy.owned2654 = alloca i1
  store %set$s.i32$tag.flat_map %t2653, ptr %copy.slot2654
  store i1 true, ptr %copy.owned2654
  %t2655 = load %set$s.i32$tag.flat_map, ptr %copy.slot2654
  %t2656 = load ptr, ptr %a0.slot1861
  %t2657 = load i32, ptr %i.slot612
  %t2658 = load i64, ptr %t2656
  %t2659 = zext i32 %t2657 to i64
  %t2660 = icmp ult i64 %t2659, %t2658
  br i1 %t2660, label %bounds.ok52, label %bounds.fail52
bounds.fail52:
  %t2661 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2661)
  unreachable
bounds.ok52:
  %t2662 = getelementptr inbounds i8, ptr %t2656, i64 8
  %t2663 = mul i32 %t2657, 4
  %t2664 = getelementptr i8, ptr %t2662, i32 %t2663
  %t2665 = load i32, ptr %t2664
  call void @set_remove$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2655, i32 %t2665)
  %t2666 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2667 = call i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2666)
  %t2668 = load ptr, ptr %a1.slot2466
  %t2669 = load i32, ptr %i.slot612
  %t2670 = load i64, ptr %t2668
  %t2671 = zext i32 %t2669 to i64
  %t2672 = icmp ult i64 %t2671, %t2670
  br i1 %t2672, label %bounds.ok54, label %bounds.fail54
bounds.fail54:
  %t2673 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2673)
  unreachable
bounds.ok54:
  %t2674 = getelementptr inbounds i8, ptr %t2668, i64 8
  %t2675 = mul i32 %t2669, 4
  %t2676 = getelementptr i8, ptr %t2674, i32 %t2675
  %t2677 = load i32, ptr %t2676
  %t2678 = icmp ne i32 %t2667, %t2677
  br i1 %t2678, label %or.short55, label %or.rhs55
or.short55:
  br label %or.end55
or.rhs55:
  %t2679 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2680 = load ptr, ptr %a0.slot1861
  %t2681 = load i32, ptr %i.slot612
  %t2682 = load i64, ptr %t2680
  %t2683 = zext i32 %t2681 to i64
  %t2684 = icmp ult i64 %t2683, %t2682
  br i1 %t2684, label %bounds.ok56, label %bounds.fail56
bounds.fail56:
  %t2685 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2685)
  unreachable
bounds.ok56:
  %t2686 = getelementptr inbounds i8, ptr %t2680, i64 8
  %t2687 = mul i32 %t2681, 4
  %t2688 = getelementptr i8, ptr %t2686, i32 %t2687
  %t2689 = load i32, ptr %t2688
  %t2690 = call i1 @set_contains$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2679, i32 %t2689)
  %t2691 = xor i1 %t2690, true
  br label %or.rhs.join55
or.rhs.join55:
  br label %or.end55
or.end55:
  %t2692 = phi i1 [ true, %or.short55 ], [ %t2691, %or.rhs.join55 ]
  br i1 %t2692, label %if.then53, label %if.else53
if.then53:
  %t2693 = getelementptr inbounds { i32, [43 x i8] }, ptr @.str.23, i32 0, i32 1
  %t2694 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2694, ptr %t2693)
  %t2695 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t2695)
  call i32 @putchar(i32 10)
  %t2696 = load i1, ptr %copy.owned2654
  br i1 %t2696, label %drop.local.body57, label %drop.local.end57
drop.local.body57:
  %t2697 = load %set$s.i32$tag.flat_map, ptr %copy.slot2654
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2697)
  br label %drop.local.end57
drop.local.end57:
  %t2698 = load i1, ptr %ck_len.owned2483
  br i1 %t2698, label %drop.local.body58, label %drop.local.end58
drop.local.body58:
  %t2699 = load ptr, ptr %ck_len.slot2483
  %t2700 = load i64, ptr %t2699
  call void @free(ptr %t2699)
  br label %drop.local.end58
drop.local.end58:
  %t2701 = load i1, ptr %a0.owned1861
  br i1 %t2701, label %drop.local.body59, label %drop.local.end59
drop.local.body59:
  %t2702 = load ptr, ptr %a0.slot1861
  %t2703 = load i64, ptr %t2702
  call void @free(ptr %t2702)
  br label %drop.local.end59
drop.local.end59:
  %t2704 = load i1, ptr %ops.owned1256
  br i1 %t2704, label %drop.local.body60, label %drop.local.end60
drop.local.body60:
  %t2705 = load ptr, ptr %ops.slot1256
  %t2706 = load i64, ptr %t2705
  call void @free(ptr %t2705)
  br label %drop.local.end60
drop.local.end60:
  %t2707 = load i1, ptr %fill_len.owned611
  br i1 %t2707, label %drop.local.body61, label %drop.local.end61
drop.local.body61:
  %t2708 = load ptr, ptr %fill_len.slot611
  %t2709 = load i64, ptr %t2708
  call void @free(ptr %t2708)
  br label %drop.local.end61
drop.local.end61:
  %t2710 = load i1, ptr %a1.owned2466
  br i1 %t2710, label %drop.local.body62, label %drop.local.end62
drop.local.body62:
  %t2711 = load ptr, ptr %a1.slot2466
  %t2712 = load i64, ptr %t2711
  call void @free(ptr %t2711)
  br label %drop.local.end62
drop.local.end62:
  %t2713 = load i1, ptr %fill_values.owned306
  br i1 %t2713, label %drop.local.body63, label %drop.local.end63
drop.local.body63:
  %t2714 = load ptr, ptr %fill_values.slot306
  %t2715 = load i64, ptr %t2714
  call void @free(ptr %t2714)
  br label %drop.local.end63
drop.local.end63:
  %t2716 = load i1, ptr %s.owned1
  br i1 %t2716, label %drop.local.body64, label %drop.local.end64
drop.local.body64:
  %t2717 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2717)
  br label %drop.local.end64
drop.local.end64:
  ret i32 150
if.else53:
  br label %if.end53
if.end53:
  %t2718 = load %set$s.i32$tag.flat_map, ptr %copy.slot2654
  %t2719 = call i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2718)
  %t2720 = load ptr, ptr %a1.slot2466
  %t2721 = load i32, ptr %i.slot612
  %t2722 = load i64, ptr %t2720
  %t2723 = zext i32 %t2721 to i64
  %t2724 = icmp ult i64 %t2723, %t2722
  br i1 %t2724, label %bounds.ok66, label %bounds.fail66
bounds.fail66:
  %t2725 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.24, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2725)
  unreachable
bounds.ok66:
  %t2726 = getelementptr inbounds i8, ptr %t2720, i64 8
  %t2727 = mul i32 %t2721, 4
  %t2728 = getelementptr i8, ptr %t2726, i32 %t2727
  %t2729 = load i32, ptr %t2728
  %t2730 = sub i32 %t2729, 1
  %t2731 = icmp ne i32 %t2719, %t2730
  br i1 %t2731, label %if.then65, label %if.else65
if.then65:
  %t2732 = getelementptr inbounds { i32, [40 x i8] }, ptr @.str.25, i32 0, i32 1
  %t2733 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2733, ptr %t2732)
  %t2734 = load i32, ptr %i.slot612
  call void @noria_print_int(i32 %t2734)
  call i32 @putchar(i32 10)
  %t2735 = load i1, ptr %copy.owned2654
  br i1 %t2735, label %drop.local.body67, label %drop.local.end67
drop.local.body67:
  %t2736 = load %set$s.i32$tag.flat_map, ptr %copy.slot2654
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2736)
  br label %drop.local.end67
drop.local.end67:
  %t2737 = load i1, ptr %ck_len.owned2483
  br i1 %t2737, label %drop.local.body68, label %drop.local.end68
drop.local.body68:
  %t2738 = load ptr, ptr %ck_len.slot2483
  %t2739 = load i64, ptr %t2738
  call void @free(ptr %t2738)
  br label %drop.local.end68
drop.local.end68:
  %t2740 = load i1, ptr %a0.owned1861
  br i1 %t2740, label %drop.local.body69, label %drop.local.end69
drop.local.body69:
  %t2741 = load ptr, ptr %a0.slot1861
  %t2742 = load i64, ptr %t2741
  call void @free(ptr %t2741)
  br label %drop.local.end69
drop.local.end69:
  %t2743 = load i1, ptr %ops.owned1256
  br i1 %t2743, label %drop.local.body70, label %drop.local.end70
drop.local.body70:
  %t2744 = load ptr, ptr %ops.slot1256
  %t2745 = load i64, ptr %t2744
  call void @free(ptr %t2744)
  br label %drop.local.end70
drop.local.end70:
  %t2746 = load i1, ptr %fill_len.owned611
  br i1 %t2746, label %drop.local.body71, label %drop.local.end71
drop.local.body71:
  %t2747 = load ptr, ptr %fill_len.slot611
  %t2748 = load i64, ptr %t2747
  call void @free(ptr %t2747)
  br label %drop.local.end71
drop.local.end71:
  %t2749 = load i1, ptr %a1.owned2466
  br i1 %t2749, label %drop.local.body72, label %drop.local.end72
drop.local.body72:
  %t2750 = load ptr, ptr %a1.slot2466
  %t2751 = load i64, ptr %t2750
  call void @free(ptr %t2750)
  br label %drop.local.end72
drop.local.end72:
  %t2752 = load i1, ptr %fill_values.owned306
  br i1 %t2752, label %drop.local.body73, label %drop.local.end73
drop.local.body73:
  %t2753 = load ptr, ptr %fill_values.slot306
  %t2754 = load i64, ptr %t2753
  call void @free(ptr %t2753)
  br label %drop.local.end73
drop.local.end73:
  %t2755 = load i1, ptr %s.owned1
  br i1 %t2755, label %drop.local.body74, label %drop.local.end74
drop.local.body74:
  %t2756 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2756)
  br label %drop.local.end74
drop.local.end74:
  ret i32 151
if.else65:
  br label %if.end65
if.end65:
  %t2757 = load i1, ptr %copy.owned2654
  br i1 %t2757, label %drop.local.body75, label %drop.local.end75
drop.local.body75:
  %t2758 = load %set$s.i32$tag.flat_map, ptr %copy.slot2654
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2758)
  br label %drop.local.end75
drop.local.end75:
  br label %if.end30
if.end30:
  br label %if.end28
if.end28:
  %t2759 = load i32, ptr %i.slot612
  %t2760 = add i32 %t2759, 1
  store i32 %t2760, ptr %i.slot612
  br label %while.cond13
while.end13:
  %t2761 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  %t2762 = call i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2761)
  %t2763 = load ptr, ptr %ck_len.slot2483
  %t2764 = load i32, ptr %ck.slot2484
  %t2765 = load i64, ptr %t2763
  %t2766 = zext i32 %t2764 to i64
  %t2767 = icmp ult i64 %t2766, %t2765
  br i1 %t2767, label %bounds.ok77, label %bounds.fail77
bounds.fail77:
  %t2768 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.26, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t2768)
  unreachable
bounds.ok77:
  %t2769 = getelementptr inbounds i8, ptr %t2763, i64 8
  %t2770 = mul i32 %t2764, 4
  %t2771 = getelementptr i8, ptr %t2769, i32 %t2770
  %t2772 = load i32, ptr %t2771
  %t2773 = icmp ne i32 %t2762, %t2772
  br i1 %t2773, label %if.then76, label %if.else76
if.then76:
  %t2774 = getelementptr inbounds { i32, [32 x i8] }, ptr @.str.27, i32 0, i32 1
  %t2775 = getelementptr inbounds [3 x i8], ptr @.fmt.str, i32 0, i32 0
  call i32 (ptr, ...) @printf(ptr %t2775, ptr %t2774)
  call i32 @putchar(i32 10)
  %t2776 = load i1, ptr %ck_len.owned2483
  br i1 %t2776, label %drop.local.body78, label %drop.local.end78
drop.local.body78:
  %t2777 = load ptr, ptr %ck_len.slot2483
  %t2778 = load i64, ptr %t2777
  call void @free(ptr %t2777)
  br label %drop.local.end78
drop.local.end78:
  %t2779 = load i1, ptr %a0.owned1861
  br i1 %t2779, label %drop.local.body79, label %drop.local.end79
drop.local.body79:
  %t2780 = load ptr, ptr %a0.slot1861
  %t2781 = load i64, ptr %t2780
  call void @free(ptr %t2780)
  br label %drop.local.end79
drop.local.end79:
  %t2782 = load i1, ptr %ops.owned1256
  br i1 %t2782, label %drop.local.body80, label %drop.local.end80
drop.local.body80:
  %t2783 = load ptr, ptr %ops.slot1256
  %t2784 = load i64, ptr %t2783
  call void @free(ptr %t2783)
  br label %drop.local.end80
drop.local.end80:
  %t2785 = load i1, ptr %fill_len.owned611
  br i1 %t2785, label %drop.local.body81, label %drop.local.end81
drop.local.body81:
  %t2786 = load ptr, ptr %fill_len.slot611
  %t2787 = load i64, ptr %t2786
  call void @free(ptr %t2786)
  br label %drop.local.end81
drop.local.end81:
  %t2788 = load i1, ptr %a1.owned2466
  br i1 %t2788, label %drop.local.body82, label %drop.local.end82
drop.local.body82:
  %t2789 = load ptr, ptr %a1.slot2466
  %t2790 = load i64, ptr %t2789
  call void @free(ptr %t2789)
  br label %drop.local.end82
drop.local.end82:
  %t2791 = load i1, ptr %fill_values.owned306
  br i1 %t2791, label %drop.local.body83, label %drop.local.end83
drop.local.body83:
  %t2792 = load ptr, ptr %fill_values.slot306
  %t2793 = load i64, ptr %t2792
  call void @free(ptr %t2792)
  br label %drop.local.end83
drop.local.end83:
  %t2794 = load i1, ptr %s.owned1
  br i1 %t2794, label %drop.local.body84, label %drop.local.end84
drop.local.body84:
  %t2795 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2795)
  br label %drop.local.end84
drop.local.end84:
  ret i32 160
if.else76:
  br label %if.end76
if.end76:
  %t2796 = load i1, ptr %ck_len.owned2483
  br i1 %t2796, label %drop.local.body85, label %drop.local.end85
drop.local.body85:
  %t2797 = load ptr, ptr %ck_len.slot2483
  %t2798 = load i64, ptr %t2797
  call void @free(ptr %t2797)
  br label %drop.local.end85
drop.local.end85:
  %t2799 = load i1, ptr %a0.owned1861
  br i1 %t2799, label %drop.local.body86, label %drop.local.end86
drop.local.body86:
  %t2800 = load ptr, ptr %a0.slot1861
  %t2801 = load i64, ptr %t2800
  call void @free(ptr %t2800)
  br label %drop.local.end86
drop.local.end86:
  %t2802 = load i1, ptr %ops.owned1256
  br i1 %t2802, label %drop.local.body87, label %drop.local.end87
drop.local.body87:
  %t2803 = load ptr, ptr %ops.slot1256
  %t2804 = load i64, ptr %t2803
  call void @free(ptr %t2803)
  br label %drop.local.end87
drop.local.end87:
  %t2805 = load i1, ptr %fill_len.owned611
  br i1 %t2805, label %drop.local.body88, label %drop.local.end88
drop.local.body88:
  %t2806 = load ptr, ptr %fill_len.slot611
  %t2807 = load i64, ptr %t2806
  call void @free(ptr %t2806)
  br label %drop.local.end88
drop.local.end88:
  %t2808 = load i1, ptr %a1.owned2466
  br i1 %t2808, label %drop.local.body89, label %drop.local.end89
drop.local.body89:
  %t2809 = load ptr, ptr %a1.slot2466
  %t2810 = load i64, ptr %t2809
  call void @free(ptr %t2809)
  br label %drop.local.end89
drop.local.end89:
  %t2811 = load i1, ptr %fill_values.owned306
  br i1 %t2811, label %drop.local.body90, label %drop.local.end90
drop.local.body90:
  %t2812 = load ptr, ptr %fill_values.slot306
  %t2813 = load i64, ptr %t2812
  call void @free(ptr %t2812)
  br label %drop.local.end90
drop.local.end90:
  %t2814 = load i1, ptr %s.owned1
  br i1 %t2814, label %drop.local.body91, label %drop.local.end91
drop.local.body91:
  %t2815 = load %set$s.i32$tag.flat_map, ptr %s.slot1
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t2815)
  br label %drop.local.end91
drop.local.end91:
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.28, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.29, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.30, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.31, i32 0, i32 1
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

define %set$s.i32$tag.flat_map @__noria_set_clone$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %set$s.i32$tag.flat_map, ptr %s
  %t7 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %set$s.i32$tag.flat_map, ptr %s
  %t13 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %set$s.i32$tag.flat_map, ptr %s
  %t19 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t62 = alloca %set$s.i32$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %set$s.i32$tag.flat_map, ptr %t62
  %result.slot66 = alloca %set$s.i32$tag.flat_map
  %result.owned66 = alloca i1
  store %set$s.i32$tag.flat_map %t65, ptr %result.slot66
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
  %elem.slot83 = alloca i32
  store i32 %t82, ptr %elem.slot83
  %t84 = load %set$s.i32$tag.flat_map, ptr %result.slot66
  %t85 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t84, ptr %t85
  %t86 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t85, i32 0, i32 0
  %t87 = load ptr, ptr %t86
  %t88 = load i32, ptr %elem.slot83
  %t89 = call i1 @flat_map_insert_slot$s.i32$s.i32(ptr %t87, i32 %t88, i32 0)
  %had_key.slot90 = alloca i1
  store i1 %t89, ptr %had_key.slot90
  %t91 = load i1, ptr %had_key.slot90
  %t92 = xor i1 %t91, true
  br i1 %t92, label %if.then2, label %if.else2
if.then2:
  %t93 = load %set$s.i32$tag.flat_map, ptr %result.slot66
  %t94 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t93, ptr %t94
  %t95 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t94, i32 0, i32 0
  %t96 = load ptr, ptr %t95
  %t97 = call i32 @load_i32_at(ptr %t96, i32 0)
  %cur_len.slot98 = alloca i32
  store i32 %t97, ptr %cur_len.slot98
  %t99 = load %set$s.i32$tag.flat_map, ptr %result.slot66
  %t100 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = load i32, ptr %cur_len.slot98
  %t104 = add i32 %t103, 1
  %t105 = call i32 @store_i32_at(ptr %t102, i32 0, i32 %t104)
  %inc.slot106 = alloca i32
  store i32 %t105, ptr %inc.slot106
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t107 = load i32, ptr %i.slot67
  %t108 = add i32 %t107, 1
  store i32 %t108, ptr %i.slot67
  br label %while.cond0
while.end0:
  %t109 = load %set$s.i32$tag.flat_map, ptr %result.slot66
  %t110 = load i1, ptr %result.owned66
  %return.result3 = alloca %set$s.i32$tag.flat_map
  br i1 %t110, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %result.owned66
  store %set$s.i32$tag.flat_map %t109, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t111 = call %set$s.i32$tag.flat_map @__noria_set_clone$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t109)
  store %set$s.i32$tag.flat_map %t111, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t112 = load %set$s.i32$tag.flat_map, ptr %return.result3
  %t113 = load i1, ptr %result.owned66
  br i1 %t113, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t114 = load %set$s.i32$tag.flat_map, ptr %result.slot66
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t114)
  br label %drop.local.end4
drop.local.end4:
  %t115 = load i1, ptr %s.owned
  br i1 %t115, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t116 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t116)
  br label %drop.local.end5
drop.local.end5:
  ret %set$s.i32$tag.flat_map %t112
}

define void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %set$s.i32$tag.flat_map, ptr %s
  %t7 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %set$s.i32$tag.flat_map, ptr %s
  %t13 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %set$s.i32$tag.flat_map, ptr %s
  %t19 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t31 = load i32, ptr %stride.slot27
  %t32 = call i32 @flat_map_drop_keys$s.i32(ptr %t28, i32 %t29, i32 %t30, i32 %t31)
  %drop_table.slot33 = alloca i32
  store i32 %t32, ptr %drop_table.slot33
  %t34 = load %set$s.i32$tag.flat_map, ptr %s
  %t35 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t34, ptr %t35
  %t36 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t35, i32 0, i32 0
  %t37 = load ptr, ptr %t36
  %t38 = call i32 @release_bytes(ptr %t37)
  %free_header.slot39 = alloca i32
  store i32 %t38, ptr %free_header.slot39
  %t40 = load i1, ptr %s.owned
  br i1 %t40, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t41 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t41)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define i1 @set_contains$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = call i1 @flat_map_contains$s.i32(ptr %t3, i32 %t4)
  %t6 = load i1, ptr %s.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t7)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t5
}

define void @set_insert$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = call i1 @flat_map_insert_slot$s.i32$s.i32(ptr %t3, i32 %t4, i32 0)
  %had_key.slot6 = alloca i1
  store i1 %t5, ptr %had_key.slot6
  %t7 = load i1, ptr %had_key.slot6
  %t8 = xor i1 %t7, true
  br i1 %t8, label %if.then0, label %if.else0
if.then0:
  %t9 = load %set$s.i32$tag.flat_map, ptr %s
  %t10 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t9, ptr %t10
  %t11 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t10, i32 0, i32 0
  %t12 = load ptr, ptr %t11
  %t13 = call i32 @load_i32_at(ptr %t12, i32 0)
  %len.slot14 = alloca i32
  store i32 %t13, ptr %len.slot14
  %t15 = load %set$s.i32$tag.flat_map, ptr %s
  %t16 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t15, ptr %t16
  %t17 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t16, i32 0, i32 0
  %t18 = load ptr, ptr %t17
  %t19 = load i32, ptr %len.slot14
  %t20 = add i32 %t19, 1
  %t21 = call i32 @store_i32_at(ptr %t18, i32 0, i32 %t20)
  %inc.slot22 = alloca i32
  store i32 %t21, ptr %inc.slot22
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t23 = load i1, ptr %s.owned
  br i1 %t23, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t24 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t24)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define i32 @set_len$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %set$s.i32$tag.flat_map @set_new$s.i32$tag.flat_map(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load i32, ptr %sample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = call i32 @type_size$s.i32(i32 0)
  %v_size.slot6 = alloca i32
  store i32 %t5, ptr %v_size.slot6
  %t7 = load ptr, ptr %header.slot1
  %t8 = call i32 @store_i32_at(ptr %t7, i32 0, i32 0)
  %init_len.slot9 = alloca i32
  store i32 %t8, ptr %init_len.slot9
  %t10 = load ptr, ptr %header.slot1
  %t11 = load i32, ptr %k_size.slot4
  %t12 = call i32 @store_i32_at(ptr %t10, i32 1, i32 %t11)
  %init_key_size.slot13 = alloca i32
  store i32 %t12, ptr %init_key_size.slot13
  %t14 = load ptr, ptr %header.slot1
  %t15 = load i32, ptr %v_size.slot6
  %t16 = call i32 @store_i32_at(ptr %t14, i32 2, i32 %t15)
  %init_val_size.slot17 = alloca i32
  store i32 %t16, ptr %init_val_size.slot17
  %init_cap.slot18 = alloca i32
  store i32 8, ptr %init_cap.slot18
  %t19 = load ptr, ptr %header.slot1
  %t20 = load i32, ptr %init_cap.slot18
  %t21 = call i32 @store_i32_at(ptr %t19, i32 3, i32 %t20)
  %init_cap_store.slot22 = alloca i32
  store i32 %t21, ptr %init_cap_store.slot22
  %t23 = load i32, ptr %k_size.slot4
  %t24 = load i32, ptr %v_size.slot6
  %t25 = call i32 @slot_bytes(i32 %t23, i32 %t24)
  %stride.slot26 = alloca i32
  store i32 %t25, ptr %stride.slot26
  %t27 = load i32, ptr %init_cap.slot18
  %t28 = load i32, ptr %stride.slot26
  %t29 = mul i32 %t27, %t28
  %table_bytes.slot30 = alloca i32
  store i32 %t29, ptr %table_bytes.slot30
  %t31 = load i32, ptr %table_bytes.slot30
  %t32 = call ptr @alloc_bytes(i32 %t31)
  %table.slot33 = alloca ptr
  store ptr %t32, ptr %table.slot33
  %t34 = load ptr, ptr %table.slot33
  %t35 = load i32, ptr %init_cap.slot18
  %t36 = load i32, ptr %stride.slot26
  %t37 = call i32 @flat_map_init_table(ptr %t34, i32 %t35, i32 %t36)
  %init_table.slot38 = alloca i32
  store i32 %t37, ptr %init_table.slot38
  %t39 = load ptr, ptr %header.slot1
  %t40 = load ptr, ptr %table.slot33
  %t41 = call i32 @store_ptr_at(ptr %t39, i32 2, ptr %t40)
  %init_table_ptr.slot42 = alloca i32
  store i32 %t41, ptr %init_table_ptr.slot42
  %t43 = alloca %set$s.i32$tag.flat_map
  %t44 = load ptr, ptr %header.slot1
  %t45 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t43, i32 0, i32 0
  store ptr %t44, ptr %t45
  %t46 = load %set$s.i32$tag.flat_map, ptr %t43
  ret %set$s.i32$tag.flat_map %t46
}

define void @set_remove$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.flat_map, ptr %s
  %t1 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = call i1 @flat_map_contains$s.i32(ptr %t3, i32 %t4)
  %t6 = xor i1 %t5, true
  br i1 %t6, label %if.then0, label %if.else0
if.then0:
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t8 = load %set$s.i32$tag.flat_map, ptr %s
  %t9 = alloca %set$s.i32$tag.flat_map
  store %set$s.i32$tag.flat_map %t8, ptr %t9
  %t10 = getelementptr inbounds %set$s.i32$tag.flat_map, ptr %t9, i32 0, i32 0
  %t11 = load ptr, ptr %t10
  %t12 = load i32, ptr %elem
  %t13 = call i32 @flat_map_remove$s.i32$s.i32(ptr %t11, i32 %t12)
  %_.slot14 = alloca i32
  store i32 %t13, ptr %_.slot14
  %t15 = load i1, ptr %s.owned
  br i1 %t15, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t16 = load %set$s.i32$tag.flat_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.flat_map(%set$s.i32$tag.flat_map %t16)
  br label %drop.local.end1
drop.local.end1:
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

define i32 @flat_map_drop_keys$s.i32(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %stride.param) {
entry:
  %table = alloca ptr
  store ptr %table.param, ptr %table
  %cap = alloca i32
  store i32 %cap.param, ptr %cap
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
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
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t27 = load i32, ptr %i.slot0
  %t28 = add i32 %t27, 1
  store i32 %t28, ptr %i.slot0
  br label %while.cond0
while.end0:
  %t29 = load ptr, ptr %table
  %t30 = call i32 @release_bytes(ptr %t29)
  %free0.slot31 = alloca i32
  store i32 %t30, ptr %free0.slot31
  ret i32 0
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
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.33, i32 0, i32 1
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.34, i32 0, i32 1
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
  %t16 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.35, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok1:
  %t17 = icmp eq i32 %t12, -2147483648
  %t18 = icmp eq i32 %t13, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t21 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.36, i32 0, i32 1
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
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.37, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok1:
  %t15 = icmp eq i32 %t10, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t19 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.38, i32 0, i32 1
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
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.39, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.40, i32 0, i32 1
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
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.41, i32 0, i32 1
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
  %t11 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.42, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.divisor.ok1:
  %t12 = icmp eq i32 %t7, -2147483648
  %t13 = icmp eq i32 %t8, -1
  %t14 = and i1 %t12, %t13
  %t15 = xor i1 %t14, true
  br i1 %t15, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t16 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.43, i32 0, i32 1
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

define i32 @hash_of$s.i32(i32 %key.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load i32, ptr %key
  %t2 = mul i32 %t0, 2654435761
  %t3 = and i32 %t2, 2147483647
  ret i32 %t3
}

