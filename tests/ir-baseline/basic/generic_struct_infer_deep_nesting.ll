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

%box$s.i32 = type { i32 }
%box$st.box$s.i32 = type { %box$s.i32 }
%box$st.box$st.box$s.i32 = type { %box$st.box$s.i32 }
%box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
%box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 = type { %box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$st.box$s.i32 }
define i32 @main() {
entry:
  %t0 = alloca %box$s.i32
  %t1 = alloca %box$s.i32
  %t2 = alloca %box$s.i32
  %t3 = alloca %box$s.i32
  %t4 = alloca %box$s.i32
  %t5 = alloca %box$s.i32
  %t6 = alloca %box$s.i32
  %t7 = alloca %box$s.i32
  %t8 = alloca %box$s.i32
  %t9 = alloca %box$s.i32
  %t10 = alloca %box$s.i32
  %t11 = alloca %box$s.i32
  %t12 = alloca %box$s.i32
  %t13 = alloca %box$s.i32
  %t14 = alloca %box$s.i32
  %t15 = alloca %box$s.i32
  %t16 = alloca %box$s.i32
  %t17 = alloca %box$s.i32
  %t18 = alloca %box$s.i32
  %t19 = alloca %box$s.i32
  %t20 = alloca %box$s.i32
  %t21 = alloca %box$s.i32
  %t22 = alloca %box$s.i32
  %t23 = alloca %box$s.i32
  %t24 = alloca %box$s.i32
  %t25 = alloca %box$s.i32
  %t26 = alloca %box$s.i32
  %t27 = alloca %box$s.i32
  %t28 = getelementptr inbounds %box$s.i32, ptr %t27, i32 0, i32 0
  store i32 1, ptr %t28
  %t29 = load %box$s.i32, ptr %t27
  %t30 = getelementptr inbounds %box$s.i32, ptr %t26, i32 0, i32 0
  store i32 %t29, ptr %t30
  %t31 = load %box$s.i32, ptr %t26
  %t32 = getelementptr inbounds %box$s.i32, ptr %t25, i32 0, i32 0
  store i32 %t31, ptr %t32
  %t33 = load %box$s.i32, ptr %t25
  %t34 = getelementptr inbounds %box$s.i32, ptr %t24, i32 0, i32 0
  store i32 %t33, ptr %t34
  %t35 = load %box$s.i32, ptr %t24
  %t36 = getelementptr inbounds %box$s.i32, ptr %t23, i32 0, i32 0
  store i32 %t35, ptr %t36
  %t37 = load %box$s.i32, ptr %t23
  %t38 = getelementptr inbounds %box$s.i32, ptr %t22, i32 0, i32 0
  store i32 %t37, ptr %t38
  %t39 = load %box$s.i32, ptr %t22
  %t40 = getelementptr inbounds %box$s.i32, ptr %t21, i32 0, i32 0
  store i32 %t39, ptr %t40
  %t41 = load %box$s.i32, ptr %t21
  %t42 = getelementptr inbounds %box$s.i32, ptr %t20, i32 0, i32 0
  store i32 %t41, ptr %t42
  %t43 = load %box$s.i32, ptr %t20
  %t44 = getelementptr inbounds %box$s.i32, ptr %t19, i32 0, i32 0
  store i32 %t43, ptr %t44
  %t45 = load %box$s.i32, ptr %t19
  %t46 = getelementptr inbounds %box$s.i32, ptr %t18, i32 0, i32 0
  store i32 %t45, ptr %t46
  %t47 = load %box$s.i32, ptr %t18
  %t48 = getelementptr inbounds %box$s.i32, ptr %t17, i32 0, i32 0
  store i32 %t47, ptr %t48
  %t49 = load %box$s.i32, ptr %t17
  %t50 = getelementptr inbounds %box$s.i32, ptr %t16, i32 0, i32 0
  store i32 %t49, ptr %t50
  %t51 = load %box$s.i32, ptr %t16
  %t52 = getelementptr inbounds %box$s.i32, ptr %t15, i32 0, i32 0
  store i32 %t51, ptr %t52
  %t53 = load %box$s.i32, ptr %t15
  %t54 = getelementptr inbounds %box$s.i32, ptr %t14, i32 0, i32 0
  store i32 %t53, ptr %t54
  %t55 = load %box$s.i32, ptr %t14
  %t56 = getelementptr inbounds %box$s.i32, ptr %t13, i32 0, i32 0
  store i32 %t55, ptr %t56
  %t57 = load %box$s.i32, ptr %t13
  %t58 = getelementptr inbounds %box$s.i32, ptr %t12, i32 0, i32 0
  store i32 %t57, ptr %t58
  %t59 = load %box$s.i32, ptr %t12
  %t60 = getelementptr inbounds %box$s.i32, ptr %t11, i32 0, i32 0
  store i32 %t59, ptr %t60
  %t61 = load %box$s.i32, ptr %t11
  %t62 = getelementptr inbounds %box$s.i32, ptr %t10, i32 0, i32 0
  store i32 %t61, ptr %t62
  %t63 = load %box$s.i32, ptr %t10
  %t64 = getelementptr inbounds %box$s.i32, ptr %t9, i32 0, i32 0
  store i32 %t63, ptr %t64
  %t65 = load %box$s.i32, ptr %t9
  %t66 = getelementptr inbounds %box$s.i32, ptr %t8, i32 0, i32 0
  store i32 %t65, ptr %t66
  %t67 = load %box$s.i32, ptr %t8
  %t68 = getelementptr inbounds %box$s.i32, ptr %t7, i32 0, i32 0
  store i32 %t67, ptr %t68
  %t69 = load %box$s.i32, ptr %t7
  %t70 = getelementptr inbounds %box$s.i32, ptr %t6, i32 0, i32 0
  store i32 %t69, ptr %t70
  %t71 = load %box$s.i32, ptr %t6
  %t72 = getelementptr inbounds %box$s.i32, ptr %t5, i32 0, i32 0
  store i32 %t71, ptr %t72
  %t73 = load %box$s.i32, ptr %t5
  %t74 = getelementptr inbounds %box$s.i32, ptr %t4, i32 0, i32 0
  store i32 %t73, ptr %t74
  %t75 = load %box$s.i32, ptr %t4
  %t76 = getelementptr inbounds %box$s.i32, ptr %t3, i32 0, i32 0
  store i32 %t75, ptr %t76
  %t77 = load %box$s.i32, ptr %t3
  %t78 = getelementptr inbounds %box$s.i32, ptr %t2, i32 0, i32 0
  store i32 %t77, ptr %t78
  %t79 = load %box$s.i32, ptr %t2
  %t80 = getelementptr inbounds %box$s.i32, ptr %t1, i32 0, i32 0
  store i32 %t79, ptr %t80
  %t81 = load %box$s.i32, ptr %t1
  %t82 = getelementptr inbounds %box$s.i32, ptr %t0, i32 0, i32 0
  store i32 %t81, ptr %t82
  %t83 = load %box$s.i32, ptr %t0
  %boxed.slot84 = alloca %box$s.i32
  store %box$s.i32 %t83, ptr %boxed.slot84
  ret i32 0
}

