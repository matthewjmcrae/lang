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
%dictionary$s.i32$s.str$tag.bst = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.5 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
define ptr @heap_n(i32 %n.param) {
entry:
  %n = alloca i32
  store i32 %n.param, ptr %n
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.0, i32 0, i32 1
  %s.slot1 = alloca ptr
  %s.owned1 = alloca i1
  store ptr %t0, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %i.slot2 = alloca i32
  store i32 0, ptr %i.slot2
  br label %while.cond0
while.cond0:
  %t3 = load i32, ptr %i.slot2
  %t4 = load i32, ptr %n
  %t5 = icmp slt i32 %t3, %t4
  br i1 %t5, label %while.body0, label %while.end0
while.body0:
  %t6 = load ptr, ptr %s.slot1
  %t7 = getelementptr inbounds { i32, [2 x i8] }, ptr @.str.1, i32 0, i32 1
  %t8 = call i64 @strlen(ptr %t6)
  %t9 = call i64 @strlen(ptr %t7)
  %t10 = add i64 %t8, %t9
  %t11 = add i64 %t10, 1
  %t12 = add i64 %t11, 4
  %t13 = call ptr @malloc(i64 %t12)
  %t14 = icmp ne ptr %t13, null
  br i1 %t14, label %alloc.ok1, label %alloc.fail1
alloc.fail1:
  %t15 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t15)
  unreachable
alloc.ok1:
  store i32 1, ptr %t13
  %t16 = getelementptr i8, ptr %t13, i64 4
  call ptr @strcpy(ptr %t16, ptr %t6)
  call ptr @strcat(ptr %t16, ptr %t7)
  %t17 = load i1, ptr %s.owned1
  br i1 %t17, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t18 = load ptr, ptr %s.slot1
  call void @__noria.rt.drop_str(ptr %t18)
  br label %drop.local.end2
drop.local.end2:
  store ptr %t16, ptr %s.slot1
  store i1 true, ptr %s.owned1
  %t19 = load i32, ptr %i.slot2
  %t20 = add i32 %t19, 1
  store i32 %t20, ptr %i.slot2
  br label %while.cond0
while.end0:
  %t21 = load ptr, ptr %s.slot1
  %t22 = load i1, ptr %s.owned1
  %return.result3 = alloca ptr
  br i1 %t22, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %s.owned1
  store ptr %t21, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t23 = call ptr @__noria.rt.clone_str(ptr %t21)
  store ptr %t23, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t24 = load ptr, ptr %return.result3
  %t25 = load i1, ptr %s.owned1
  br i1 %t25, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t26 = load ptr, ptr %s.slot1
  call void @__noria.rt.drop_str(ptr %t26)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t24
}

define i32 @main() {
entry:
  %t0 = call %dictionary$s.i32$s.i32$tag.bst @dictionary_new$s.i32$s.i32$tag.bst(i32 0, i32 0)
  %d.slot1 = alloca %dictionary$s.i32$s.i32$tag.bst
  %d.owned1 = alloca i1
  store %dictionary$s.i32$s.i32$tag.bst %t0, ptr %d.slot1
  store i1 true, ptr %d.owned1
  %t2 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t2, i32 3, i32 30)
  %t3 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t3, i32 1, i32 10)
  %t4 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t4, i32 2, i32 20)
  %t5 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t5, i32 5, i32 50)
  %t6 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t6, i32 4, i32 40)
  %t7 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t7, i32 3, i32 33)
  %t8 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t9 = call i32 @dictionary_remove$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t8, i32 3)
  %removed.slot10 = alloca i32
  store i32 %t9, ptr %removed.slot10
  %t11 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  %t12 = call %dictionary$s.i32$s.i32$tag.bst @__noria_dictionary_clone$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t11)
  %copy.slot13 = alloca %dictionary$s.i32$s.i32$tag.bst
  %copy.owned13 = alloca i1
  store %dictionary$s.i32$s.i32$tag.bst %t12, ptr %copy.slot13
  store i1 true, ptr %copy.owned13
  %t14 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot13
  call void @dictionary_insert$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t14, i32 9, i32 90)
  %t15 = call %dictionary$s.i32$s.i32$tag.bst @dictionary_new$s.i32$s.i32$tag.bst(i32 0, i32 0)
  %t16 = load i1, ptr %d.owned1
  br i1 %t16, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t17 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t17)
  br label %drop.local.end0
drop.local.end0:
  store %dictionary$s.i32$s.i32$tag.bst %t15, ptr %d.slot1
  store i1 true, ptr %d.owned1
  %t18 = load i32, ptr %removed.slot10
  %t19 = icmp ne i32 %t18, 33
  br i1 %t19, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t20 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot13
  %t21 = call i32 @dictionary_len$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t20)
  %t22 = icmp ne i32 %t21, 5
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t23 = phi i1 [ true, %or.short2 ], [ %t22, %or.rhs.join2 ]
  br i1 %t23, label %if.then1, label %if.else1
if.then1:
  %t24 = load i1, ptr %copy.owned13
  br i1 %t24, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t25 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot13
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t25)
  br label %drop.local.end3
drop.local.end3:
  %t26 = load i1, ptr %d.owned1
  br i1 %t26, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t27 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t27)
  br label %drop.local.end4
drop.local.end4:
  ret i32 1
if.else1:
  br label %if.end1
if.end1:
  %t28 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  %t29 = call %dictionary$s.i32$s.str$tag.bst @dictionary_new$s.i32$s.str$tag.bst(i32 0, ptr %t28)
  %ds.slot30 = alloca %dictionary$s.i32$s.str$tag.bst
  %ds.owned30 = alloca i1
  store %dictionary$s.i32$s.str$tag.bst %t29, ptr %ds.slot30
  store i1 true, ptr %ds.owned30
  %t31 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t32 = call ptr @heap_n(i32 3)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t31, i32 3, ptr %t32)
  call void @__noria.rt.drop_str(ptr %t32)
  %t33 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t34 = call ptr @heap_n(i32 1)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t33, i32 1, ptr %t34)
  call void @__noria.rt.drop_str(ptr %t34)
  %t35 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t36 = call ptr @heap_n(i32 2)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t35, i32 2, ptr %t36)
  call void @__noria.rt.drop_str(ptr %t36)
  %t37 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t38 = call ptr @heap_n(i32 5)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t37, i32 5, ptr %t38)
  call void @__noria.rt.drop_str(ptr %t38)
  %t39 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t40 = call ptr @heap_n(i32 4)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t39, i32 4, ptr %t40)
  call void @__noria.rt.drop_str(ptr %t40)
  %t41 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t42 = call ptr @heap_n(i32 30)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t41, i32 3, ptr %t42)
  call void @__noria.rt.drop_str(ptr %t42)
  %t43 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t44 = call ptr @dictionary_remove$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t43, i32 3)
  %removed_s.slot45 = alloca ptr
  %removed_s.owned45 = alloca i1
  store ptr %t44, ptr %removed_s.slot45
  store i1 true, ptr %removed_s.owned45
  %t46 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t47 = call ptr @dictionary_remove$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t46, i32 1)
  %leftmost.slot48 = alloca ptr
  %leftmost.owned48 = alloca i1
  store ptr %t47, ptr %leftmost.slot48
  store i1 true, ptr %leftmost.owned48
  %t49 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  %t50 = call %dictionary$s.i32$s.str$tag.bst @__noria_dictionary_clone$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t49)
  %copy_s.slot51 = alloca %dictionary$s.i32$s.str$tag.bst
  %copy_s.owned51 = alloca i1
  store %dictionary$s.i32$s.str$tag.bst %t50, ptr %copy_s.slot51
  store i1 true, ptr %copy_s.owned51
  %t52 = load %dictionary$s.i32$s.str$tag.bst, ptr %copy_s.slot51
  %t53 = call ptr @heap_n(i32 9)
  call void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t52, i32 9, ptr %t53)
  call void @__noria.rt.drop_str(ptr %t53)
  %t54 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.4, i32 0, i32 1
  %t55 = call %dictionary$s.i32$s.str$tag.bst @dictionary_new$s.i32$s.str$tag.bst(i32 0, ptr %t54)
  %t56 = load i1, ptr %ds.owned30
  br i1 %t56, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t57 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t57)
  br label %drop.local.end5
drop.local.end5:
  store %dictionary$s.i32$s.str$tag.bst %t55, ptr %ds.slot30
  store i1 true, ptr %ds.owned30
  %t58 = load ptr, ptr %removed_s.slot45
  %t59 = call i64 @strlen(ptr %t58)
  %t60 = trunc i64 %t59 to i32
  %t61 = icmp ne i32 %t60, 30
  br i1 %t61, label %or.short7, label %or.rhs7
or.short7:
  br label %or.end7
or.rhs7:
  %t62 = load ptr, ptr %leftmost.slot48
  %t63 = call i64 @strlen(ptr %t62)
  %t64 = trunc i64 %t63 to i32
  %t65 = icmp ne i32 %t64, 1
  br label %or.rhs.join7
or.rhs.join7:
  br label %or.end7
or.end7:
  %t66 = phi i1 [ true, %or.short7 ], [ %t65, %or.rhs.join7 ]
  br i1 %t66, label %or.short8, label %or.rhs8
or.short8:
  br label %or.end8
or.rhs8:
  %t67 = load %dictionary$s.i32$s.str$tag.bst, ptr %copy_s.slot51
  %t68 = call i32 @dictionary_len$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t67)
  %t69 = icmp ne i32 %t68, 4
  br label %or.rhs.join8
or.rhs.join8:
  br label %or.end8
or.end8:
  %t70 = phi i1 [ true, %or.short8 ], [ %t69, %or.rhs.join8 ]
  br i1 %t70, label %if.then6, label %if.else6
if.then6:
  %t71 = load i1, ptr %removed_s.owned45
  br i1 %t71, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t72 = load ptr, ptr %removed_s.slot45
  call void @__noria.rt.drop_str(ptr %t72)
  br label %drop.local.end9
drop.local.end9:
  %t73 = load i1, ptr %leftmost.owned48
  br i1 %t73, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t74 = load ptr, ptr %leftmost.slot48
  call void @__noria.rt.drop_str(ptr %t74)
  br label %drop.local.end10
drop.local.end10:
  %t75 = load i1, ptr %ds.owned30
  br i1 %t75, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t76 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t76)
  br label %drop.local.end11
drop.local.end11:
  %t77 = load i1, ptr %copy.owned13
  br i1 %t77, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t78 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot13
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t78)
  br label %drop.local.end12
drop.local.end12:
  %t79 = load i1, ptr %copy_s.owned51
  br i1 %t79, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t80 = load %dictionary$s.i32$s.str$tag.bst, ptr %copy_s.slot51
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t80)
  br label %drop.local.end13
drop.local.end13:
  %t81 = load i1, ptr %d.owned1
  br i1 %t81, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t82 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t82)
  br label %drop.local.end14
drop.local.end14:
  ret i32 2
if.else6:
  br label %if.end6
if.end6:
  %t83 = load i1, ptr %removed_s.owned45
  br i1 %t83, label %drop.local.body15, label %drop.local.end15
drop.local.body15:
  %t84 = load ptr, ptr %removed_s.slot45
  call void @__noria.rt.drop_str(ptr %t84)
  br label %drop.local.end15
drop.local.end15:
  %t85 = load i1, ptr %leftmost.owned48
  br i1 %t85, label %drop.local.body16, label %drop.local.end16
drop.local.body16:
  %t86 = load ptr, ptr %leftmost.slot48
  call void @__noria.rt.drop_str(ptr %t86)
  br label %drop.local.end16
drop.local.end16:
  %t87 = load i1, ptr %ds.owned30
  br i1 %t87, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t88 = load %dictionary$s.i32$s.str$tag.bst, ptr %ds.slot30
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t88)
  br label %drop.local.end17
drop.local.end17:
  %t89 = load i1, ptr %copy.owned13
  br i1 %t89, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t90 = load %dictionary$s.i32$s.i32$tag.bst, ptr %copy.slot13
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t90)
  br label %drop.local.end18
drop.local.end18:
  %t91 = load i1, ptr %copy_s.owned51
  br i1 %t91, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t92 = load %dictionary$s.i32$s.str$tag.bst, ptr %copy_s.slot51
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t92)
  br label %drop.local.end19
drop.local.end19:
  %t93 = load i1, ptr %d.owned1
  br i1 %t93, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t94 = load %dictionary$s.i32$s.i32$tag.bst, ptr %d.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.bst(%dictionary$s.i32$s.i32$tag.bst %t94)
  br label %drop.local.end20
drop.local.end20:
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.7, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.9, i32 0, i32 1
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
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
integer.divisor.ok2:
  %t34 = icmp eq i32 %t29, -2147483648
  %t35 = icmp eq i32 %t30, -1
  %t36 = and i1 %t34, %t35
  %t37 = xor i1 %t36, true
  br i1 %t37, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t38 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.11, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.13, i32 0, i32 1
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

define %dictionary$s.i32$s.str$tag.bst @__noria_dictionary_clone$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %len.slot5 = alloca i32
  store i32 %t4, ptr %len.slot5
  %t6 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 1)
  %key_size.slot11 = alloca i32
  store i32 %t10, ptr %key_size.slot11
  %t12 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 2)
  %val_size.slot17 = alloca i32
  store i32 %t16, ptr %val_size.slot17
  %t18 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t19 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t19, i32 0, i32 0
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
  %t44 = call ptr @bst_clone_node$s.i32$s.str(ptr %t41, i32 %t42, i32 %t43)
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
  %t54 = alloca %dictionary$s.i32$s.str$tag.bst
  %t55 = load ptr, ptr %header.slot25
  %t56 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t54, i32 0, i32 0
  store ptr %t55, ptr %t56
  %t57 = load %dictionary$s.i32$s.str$tag.bst, ptr %t54
  %t58 = load i1, ptr %d.owned
  br i1 %t58, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t59 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t59)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.i32$s.str$tag.bst %t57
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

define void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key_size.slot5
  %t20 = load i32, ptr %val_size.slot11
  %t21 = call i32 @bst_drop_node$s.i32$s.str(ptr %t18, i32 %t19, i32 %t20)
  %drop_tree.slot22 = alloca i32
  store i32 %t21, ptr %drop_tree.slot22
  %t23 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t24 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t23, ptr %t24
  %t25 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t24, i32 0, i32 0
  %t26 = load ptr, ptr %t25
  %t27 = call i32 @release_bytes(ptr %t26)
  %free_header.slot28 = alloca i32
  store i32 %t27, ptr %free_header.slot28
  %t29 = load i1, ptr %d.owned
  br i1 %t29, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t30 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t30)
  br label %drop.local.end0
drop.local.end0:
  ret void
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

define void @dictionary_insert$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %d.param, i32 %key.param, ptr %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key
  %t20 = load i32, ptr %key_size.slot5
  %t21 = call i1 @bst_contains_node$s.i32$s.str(ptr %t18, i32 %t19, i32 %t20)
  %had_key.slot22 = alloca i1
  store i1 %t21, ptr %had_key.slot22
  %t23 = load ptr, ptr %root.slot17
  %t24 = load i32, ptr %key
  %t25 = load ptr, ptr %value
  %t26 = load i32, ptr %key_size.slot5
  %t27 = load i32, ptr %val_size.slot11
  %t28 = call ptr @bst_insert_node$s.i32$s.str(ptr %t23, i32 %t24, ptr %t25, i32 %t26, i32 %t27)
  %new_root.slot29 = alloca ptr
  store ptr %t28, ptr %new_root.slot29
  %t30 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t31 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t30, ptr %t31
  %t32 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t31, i32 0, i32 0
  %t33 = load ptr, ptr %t32
  %t34 = load ptr, ptr %new_root.slot29
  %t35 = call i32 @store_ptr_at(ptr %t33, i32 2, ptr %t34)
  %patch.slot36 = alloca i32
  store i32 %t35, ptr %patch.slot36
  %t37 = load i1, ptr %had_key.slot22
  %t38 = xor i1 %t37, true
  br i1 %t38, label %if.then0, label %if.else0
if.then0:
  %t39 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t40 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t39, ptr %t40
  %t41 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t40, i32 0, i32 0
  %t42 = load ptr, ptr %t41
  %t43 = call i32 @load_i32_at(ptr %t42, i32 0)
  %len.slot44 = alloca i32
  store i32 %t43, ptr %len.slot44
  %t45 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t46 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t45, ptr %t46
  %t47 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t46, i32 0, i32 0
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
  %t53 = load i1, ptr %value.owned
  br i1 %t53, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t54 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t54)
  br label %drop.local.end1
drop.local.end1:
  %t55 = load i1, ptr %d.owned
  br i1 %t55, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t56 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t56)
  br label %drop.local.end2
drop.local.end2:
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

define i32 @dictionary_len$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %d.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t6)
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

define %dictionary$s.i32$s.str$tag.bst @dictionary_new$s.i32$s.str$tag.bst(i32 %ksample.param, ptr %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample.owned = alloca i1
  %vsample = alloca ptr
  store ptr %vsample.param, ptr %vsample
  store i1 false, ptr %vsample.owned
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
  %t8 = load ptr, ptr %vsample
  %t9 = call i32 @type_size$s.str(ptr %t8)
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
  %t23 = alloca %dictionary$s.i32$s.str$tag.bst
  %t24 = load ptr, ptr %header.slot1
  %t25 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t23, i32 0, i32 0
  store ptr %t24, ptr %t25
  %t26 = load %dictionary$s.i32$s.str$tag.bst, ptr %t23
  %t27 = load i1, ptr %vsample.owned
  br i1 %t27, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t28 = load ptr, ptr %vsample
  call void @__noria.rt.drop_str(ptr %t28)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.i32$s.str$tag.bst %t26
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
  %t26 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.14, i32 0, i32 1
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

define ptr @dictionary_remove$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t1 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t7 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t13 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call ptr @load_ptr_at(ptr %t15, i32 2)
  %root.slot17 = alloca ptr
  store ptr %t16, ptr %root.slot17
  %t18 = load ptr, ptr %root.slot17
  %t19 = load i32, ptr %key
  %t20 = load i32, ptr %key_size.slot5
  %t21 = call ptr @bst_find_node$s.i32$s.str(ptr %t18, i32 %t19, i32 %t20)
  %node.slot22 = alloca ptr
  store ptr %t21, ptr %node.slot22
  %t23 = load ptr, ptr %node.slot22
  %t24 = call ptr @null_ptr()
  %t25 = call i1 @ptr_eq(ptr %t23, ptr %t24)
  br i1 %t25, label %if.then0, label %if.else0
if.then0:
  %t26 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t26)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t27 = load ptr, ptr %node.slot22
  %t28 = load i32, ptr %key_size.slot5
  %t29 = load i32, ptr %val_size.slot11
  %t30 = call ptr @bst_load_value$s.str(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca ptr
  %value.owned31 = alloca i1
  store ptr %t30, ptr %value.slot31
  store i1 true, ptr %value.owned31
  %t32 = load ptr, ptr %root.slot17
  %t33 = load i32, ptr %key
  %t34 = load i32, ptr %key_size.slot5
  %t35 = load i32, ptr %val_size.slot11
  %t36 = call ptr @bst_remove_node$s.i32$s.str(ptr %t32, i32 %t33, i32 %t34, i32 %t35)
  %new_root.slot37 = alloca ptr
  store ptr %t36, ptr %new_root.slot37
  %t38 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t39 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t38, ptr %t39
  %t40 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t39, i32 0, i32 0
  %t41 = load ptr, ptr %t40
  %t42 = load ptr, ptr %new_root.slot37
  %t43 = call i32 @store_ptr_at(ptr %t41, i32 2, ptr %t42)
  %patch.slot44 = alloca i32
  store i32 %t43, ptr %patch.slot44
  %t45 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t46 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t45, ptr %t46
  %t47 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t46, i32 0, i32 0
  %t48 = load ptr, ptr %t47
  %t49 = call i32 @load_i32_at(ptr %t48, i32 0)
  %len.slot50 = alloca i32
  store i32 %t49, ptr %len.slot50
  %t51 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  %t52 = alloca %dictionary$s.i32$s.str$tag.bst
  store %dictionary$s.i32$s.str$tag.bst %t51, ptr %t52
  %t53 = getelementptr inbounds %dictionary$s.i32$s.str$tag.bst, ptr %t52, i32 0, i32 0
  %t54 = load ptr, ptr %t53
  %t55 = load i32, ptr %len.slot50
  %t56 = sub i32 %t55, 1
  %t57 = call i32 @store_i32_at(ptr %t54, i32 0, i32 %t56)
  %dec.slot58 = alloca i32
  store i32 %t57, ptr %dec.slot58
  %t59 = load ptr, ptr %value.slot31
  %t60 = load i1, ptr %value.owned31
  %return.result1 = alloca ptr
  br i1 %t60, label %return.move1, label %return.clone1
return.move1:
  store i1 false, ptr %value.owned31
  store ptr %t59, ptr %return.result1
  br label %return.ready1
return.clone1:
  %t61 = call ptr @__noria.rt.clone_str(ptr %t59)
  store ptr %t61, ptr %return.result1
  br label %return.ready1
return.ready1:
  %t62 = load ptr, ptr %return.result1
  %t63 = load i1, ptr %value.owned31
  br i1 %t63, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t64 = load ptr, ptr %value.slot31
  call void @__noria.rt.drop_str(ptr %t64)
  br label %drop.local.end2
drop.local.end2:
  %t65 = load i1, ptr %d.owned
  br i1 %t65, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t66 = load %dictionary$s.i32$s.str$tag.bst, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.str$tag.bst(%dictionary$s.i32$s.str$tag.bst %t66)
  br label %drop.local.end3
drop.local.end3:
  ret ptr %t62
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

define ptr @bst_clone_node$s.i32$s.str(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t10 = call ptr @bst_load_value$s.str(ptr %t7, i32 %t8, i32 %t9)
  %value.slot11 = alloca ptr
  %value.owned11 = alloca i1
  store ptr %t10, ptr %value.slot11
  store i1 true, ptr %value.owned11
  %t12 = load i32, ptr %key.slot6
  %t13 = load ptr, ptr %value.slot11
  %t14 = load i32, ptr %key_size
  %t15 = load i32, ptr %val_size
  %t16 = call ptr @bst_new_node$s.i32$s.str(i32 %t12, ptr %t13, i32 %t14, i32 %t15)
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
  %t27 = call ptr @bst_clone_node$s.i32$s.str(ptr %t24, i32 %t25, i32 %t26)
  %new_left.slot28 = alloca ptr
  store ptr %t27, ptr %new_left.slot28
  %t29 = load ptr, ptr %right.slot23
  %t30 = load i32, ptr %key_size
  %t31 = load i32, ptr %val_size
  %t32 = call ptr @bst_clone_node$s.i32$s.str(ptr %t29, i32 %t30, i32 %t31)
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
  %t43 = load i1, ptr %value.owned11
  br i1 %t43, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t44 = load ptr, ptr %value.slot11
  call void @__noria.rt.drop_str(ptr %t44)
  br label %drop.local.end1
drop.local.end1:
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

define i1 @bst_contains_node$s.i32$s.str(ptr %node.param, i32 %key.param, i32 %key_size.param) {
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
  %t18 = call i1 @bst_contains_node$s.i32$s.str(ptr %t15, i32 %t16, i32 %t17)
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
  %t25 = call i1 @bst_contains_node$s.i32$s.str(ptr %t22, i32 %t23, i32 %t24)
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

define i32 @bst_drop_node$s.i32$s.str(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t12 = call i32 @bst_drop_node$s.i32$s.str(ptr %t9, i32 %t10, i32 %t11)
  %drop_left.slot13 = alloca i32
  store i32 %t12, ptr %drop_left.slot13
  %t14 = load ptr, ptr %right.slot8
  %t15 = load i32, ptr %key_size
  %t16 = load i32, ptr %val_size
  %t17 = call i32 @bst_drop_node$s.i32$s.str(ptr %t14, i32 %t15, i32 %t16)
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
  %t33 = call ptr @bst_load_value$s.str(ptr %t30, i32 %t31, i32 %t32)
  %value.slot34 = alloca ptr
  %value.owned34 = alloca i1
  store ptr %t33, ptr %value.slot34
  store i1 true, ptr %value.owned34
  %t35 = load ptr, ptr %node
  %t36 = load i32, ptr %key_size
  %t37 = load i32, ptr %val_size
  %t38 = call i32 @value_offset(i32 %t36, i32 %t37)
  %t39 = call ptr @byte_offset(ptr %t35, i32 %t38)
  %val_ptr.slot40 = alloca ptr
  store ptr %t39, ptr %val_ptr.slot40
  %t41 = load ptr, ptr %val_ptr.slot40
  %t42 = load ptr, ptr %value.slot34
  %t43 = call i32 @drop_witness$s.str(ptr %t41, i32 0, ptr %t42)
  %drop_val.slot44 = alloca i32
  store i32 %t43, ptr %drop_val.slot44
  %t45 = load ptr, ptr %node
  %t46 = call i32 @release_bytes(ptr %t45)
  %free0.slot47 = alloca i32
  store i32 %t46, ptr %free0.slot47
  %t48 = load i1, ptr %value.owned34
  br i1 %t48, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t49 = load ptr, ptr %value.slot34
  call void @__noria.rt.drop_str(ptr %t49)
  br label %drop.local.end1
drop.local.end1:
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

define ptr @bst_find_node$s.i32$s.str(ptr %node.param, i32 %key.param, i32 %key_size.param) {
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
  %t20 = call ptr @bst_find_node$s.i32$s.str(ptr %t17, i32 %t18, i32 %t19)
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
  %t27 = call ptr @bst_find_node$s.i32$s.str(ptr %t24, i32 %t25, i32 %t26)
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

define ptr @bst_insert_node$s.i32$s.str(ptr %node.param, i32 %key.param, ptr %value.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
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
  %t4 = load ptr, ptr %value
  %t5 = load i32, ptr %key_size
  %t6 = load i32, ptr %val_size
  %t7 = call ptr @bst_new_node$s.i32$s.str(i32 %t3, ptr %t4, i32 %t5, i32 %t6)
  %t8 = load i1, ptr %value.owned
  br i1 %t8, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t9 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t9)
  br label %drop.local.end1
drop.local.end1:
  ret ptr %t7
if.else0:
  br label %if.end0
if.end0:
  %t10 = load ptr, ptr %node
  %t11 = call i32 @bst_load_key$s.i32(ptr %t10)
  %node_key.slot12 = alloca i32
  store i32 %t11, ptr %node_key.slot12
  %t13 = load i32, ptr %key
  %t14 = load i32, ptr %node_key.slot12
  %t15 = icmp eq i32 %t13, %t14
  br i1 %t15, label %if.then2, label %if.else2
if.then2:
  %t16 = load ptr, ptr %node
  %t17 = load i32, ptr %key_size
  %t18 = load i32, ptr %val_size
  %t19 = call ptr @bst_load_value$s.str(ptr %t16, i32 %t17, i32 %t18)
  %old_value.slot20 = alloca ptr
  %old_value.owned20 = alloca i1
  store ptr %t19, ptr %old_value.slot20
  store i1 true, ptr %old_value.owned20
  %t21 = load ptr, ptr %node
  %t22 = load i32, ptr %key_size
  %t23 = load i32, ptr %val_size
  %t24 = call i32 @value_offset(i32 %t22, i32 %t23)
  %t25 = call ptr @byte_offset(ptr %t21, i32 %t24)
  %val_ptr.slot26 = alloca ptr
  store ptr %t25, ptr %val_ptr.slot26
  %t27 = load ptr, ptr %val_ptr.slot26
  %t28 = load ptr, ptr %old_value.slot20
  %t29 = call i32 @drop_witness$s.str(ptr %t27, i32 0, ptr %t28)
  %drop_val.slot30 = alloca i32
  store i32 %t29, ptr %drop_val.slot30
  %t31 = load ptr, ptr %node
  %t32 = load i32, ptr %key_size
  %t33 = load i32, ptr %val_size
  %t34 = load ptr, ptr %value
  %t35 = call i32 @bst_store_value$s.str(ptr %t31, i32 %t32, i32 %t33, ptr %t34)
  %upsert.slot36 = alloca i32
  store i32 %t35, ptr %upsert.slot36
  %t37 = load ptr, ptr %node
  %t38 = load i1, ptr %old_value.owned20
  br i1 %t38, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t39 = load ptr, ptr %old_value.slot20
  call void @__noria.rt.drop_str(ptr %t39)
  br label %drop.local.end3
drop.local.end3:
  %t40 = load i1, ptr %value.owned
  br i1 %t40, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t41 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t41)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t37
if.else2:
  br label %if.end2
if.end2:
  %t42 = load i32, ptr %key
  %t43 = load i32, ptr %node_key.slot12
  %t44 = icmp slt i32 %t42, %t43
  br i1 %t44, label %if.then5, label %if.else5
if.then5:
  %t45 = load ptr, ptr %node
  %t46 = call ptr @load_ptr_at(ptr %t45, i32 0)
  %left.slot47 = alloca ptr
  store ptr %t46, ptr %left.slot47
  %t48 = load ptr, ptr %left.slot47
  %t49 = load i32, ptr %key
  %t50 = load ptr, ptr %value
  %t51 = load i32, ptr %key_size
  %t52 = load i32, ptr %val_size
  %t53 = call ptr @bst_insert_node$s.i32$s.str(ptr %t48, i32 %t49, ptr %t50, i32 %t51, i32 %t52)
  %new_left.slot54 = alloca ptr
  store ptr %t53, ptr %new_left.slot54
  %t55 = load ptr, ptr %node
  %t56 = load ptr, ptr %new_left.slot54
  %t57 = call i32 @store_ptr_at(ptr %t55, i32 0, ptr %t56)
  %patch.slot58 = alloca i32
  store i32 %t57, ptr %patch.slot58
  %t59 = load ptr, ptr %node
  %t60 = load i1, ptr %value.owned
  br i1 %t60, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t61 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t61)
  br label %drop.local.end6
drop.local.end6:
  ret ptr %t59
if.else5:
  br label %if.end5
if.end5:
  %t62 = load ptr, ptr %node
  %t63 = call ptr @load_ptr_at(ptr %t62, i32 1)
  %right.slot64 = alloca ptr
  store ptr %t63, ptr %right.slot64
  %t65 = load ptr, ptr %right.slot64
  %t66 = load i32, ptr %key
  %t67 = load ptr, ptr %value
  %t68 = load i32, ptr %key_size
  %t69 = load i32, ptr %val_size
  %t70 = call ptr @bst_insert_node$s.i32$s.str(ptr %t65, i32 %t66, ptr %t67, i32 %t68, i32 %t69)
  %new_right.slot71 = alloca ptr
  store ptr %t70, ptr %new_right.slot71
  %t72 = load ptr, ptr %node
  %t73 = load ptr, ptr %new_right.slot71
  %t74 = call i32 @store_ptr_at(ptr %t72, i32 1, ptr %t73)
  %patch.slot75 = alloca i32
  store i32 %t74, ptr %patch.slot75
  %t76 = load ptr, ptr %node
  %t77 = load i1, ptr %value.owned
  br i1 %t77, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t78 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t78)
  br label %drop.local.end7
drop.local.end7:
  ret ptr %t76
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

define ptr @bst_load_value$s.str(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t5 = call ptr @load_at$s.str(ptr %t4, i32 0)
  ret ptr %t5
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

define ptr @bst_remove_node$s.i32$s.str(ptr %node.param, i32 %key.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t17 = call ptr @bst_remove_node$s.i32$s.str(ptr %t13, i32 %t14, i32 %t15, i32 %t16)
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
  %t34 = call ptr @bst_remove_node$s.i32$s.str(ptr %t30, i32 %t31, i32 %t32, i32 %t33)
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
  %t61 = call ptr @bst_load_value$s.str(ptr %t58, i32 %t59, i32 %t60)
  %leaf_value.slot62 = alloca ptr
  %leaf_value.owned62 = alloca i1
  store ptr %t61, ptr %leaf_value.slot62
  store i1 true, ptr %leaf_value.owned62
  %t63 = load ptr, ptr %node
  %t64 = load i32, ptr %key_size
  %t65 = load i32, ptr %val_size
  %t66 = call i32 @value_offset(i32 %t64, i32 %t65)
  %t67 = call ptr @byte_offset(ptr %t63, i32 %t66)
  %val_ptr.slot68 = alloca ptr
  store ptr %t67, ptr %val_ptr.slot68
  %t69 = load ptr, ptr %val_ptr.slot68
  %t70 = load ptr, ptr %leaf_value.slot62
  %t71 = call i32 @drop_witness$s.str(ptr %t69, i32 0, ptr %t70)
  %drop_val.slot72 = alloca i32
  store i32 %t71, ptr %drop_val.slot72
  %t73 = load ptr, ptr %node
  %t74 = call i32 @release_bytes(ptr %t73)
  %free0.slot75 = alloca i32
  store i32 %t74, ptr %free0.slot75
  %t76 = load ptr, ptr %right.slot46
  %t77 = load i1, ptr %leaf_value.owned62
  br i1 %t77, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t78 = load ptr, ptr %leaf_value.slot62
  call void @__noria.rt.drop_str(ptr %t78)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t76
if.else3:
  br label %if.end3
if.end3:
  %t79 = load ptr, ptr %right.slot46
  %t80 = call ptr @null_ptr()
  %t81 = call i1 @ptr_eq(ptr %t79, ptr %t80)
  br i1 %t81, label %if.then5, label %if.else5
if.then5:
  %t82 = load ptr, ptr %node
  %t83 = call i32 @key_offset()
  %t84 = call ptr @byte_offset(ptr %t82, i32 %t83)
  %key_ptr_r.slot85 = alloca ptr
  store ptr %t84, ptr %key_ptr_r.slot85
  %t86 = load ptr, ptr %key_ptr_r.slot85
  %t87 = load i32, ptr %node_key.slot6
  %t88 = call i32 @drop_witness$s.i32(ptr %t86, i32 0, i32 %t87)
  %drop_key_r.slot89 = alloca i32
  store i32 %t88, ptr %drop_key_r.slot89
  %t90 = load ptr, ptr %node
  %t91 = load i32, ptr %key_size
  %t92 = load i32, ptr %val_size
  %t93 = call ptr @bst_load_value$s.str(ptr %t90, i32 %t91, i32 %t92)
  %one_child_value.slot94 = alloca ptr
  %one_child_value.owned94 = alloca i1
  store ptr %t93, ptr %one_child_value.slot94
  store i1 true, ptr %one_child_value.owned94
  %t95 = load ptr, ptr %node
  %t96 = load i32, ptr %key_size
  %t97 = load i32, ptr %val_size
  %t98 = call i32 @value_offset(i32 %t96, i32 %t97)
  %t99 = call ptr @byte_offset(ptr %t95, i32 %t98)
  %val_ptr_r.slot100 = alloca ptr
  store ptr %t99, ptr %val_ptr_r.slot100
  %t101 = load ptr, ptr %val_ptr_r.slot100
  %t102 = load ptr, ptr %one_child_value.slot94
  %t103 = call i32 @drop_witness$s.str(ptr %t101, i32 0, ptr %t102)
  %drop_val_r.slot104 = alloca i32
  store i32 %t103, ptr %drop_val_r.slot104
  %t105 = load ptr, ptr %node
  %t106 = call i32 @release_bytes(ptr %t105)
  %free1.slot107 = alloca i32
  store i32 %t106, ptr %free1.slot107
  %t108 = load ptr, ptr %left.slot43
  %t109 = load i1, ptr %one_child_value.owned94
  br i1 %t109, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t110 = load ptr, ptr %one_child_value.slot94
  call void @__noria.rt.drop_str(ptr %t110)
  br label %drop.local.end6
drop.local.end6:
  ret ptr %t108
if.else5:
  br label %if.end5
if.end5:
  %t111 = load ptr, ptr %right.slot46
  %t112 = call ptr @bst_min_node(ptr %t111)
  %successor.slot113 = alloca ptr
  store ptr %t112, ptr %successor.slot113
  %t114 = load ptr, ptr %successor.slot113
  %t115 = call i32 @bst_load_key$s.i32(ptr %t114)
  %succ_key.slot116 = alloca i32
  store i32 %t115, ptr %succ_key.slot116
  %t117 = load ptr, ptr %successor.slot113
  %t118 = load i32, ptr %key_size
  %t119 = load i32, ptr %val_size
  %t120 = call ptr @bst_load_value$s.str(ptr %t117, i32 %t118, i32 %t119)
  %succ_val.slot121 = alloca ptr
  %succ_val.owned121 = alloca i1
  store ptr %t120, ptr %succ_val.slot121
  store i1 true, ptr %succ_val.owned121
  %t122 = load ptr, ptr %node
  %t123 = call i32 @key_offset()
  %t124 = call ptr @byte_offset(ptr %t122, i32 %t123)
  %key_ptr_s.slot125 = alloca ptr
  store ptr %t124, ptr %key_ptr_s.slot125
  %t126 = load ptr, ptr %key_ptr_s.slot125
  %t127 = load i32, ptr %node_key.slot6
  %t128 = call i32 @drop_witness$s.i32(ptr %t126, i32 0, i32 %t127)
  %drop_key_s.slot129 = alloca i32
  store i32 %t128, ptr %drop_key_s.slot129
  %t130 = load ptr, ptr %node
  %t131 = load i32, ptr %key_size
  %t132 = load i32, ptr %val_size
  %t133 = call ptr @bst_load_value$s.str(ptr %t130, i32 %t131, i32 %t132)
  %replaced_value.slot134 = alloca ptr
  %replaced_value.owned134 = alloca i1
  store ptr %t133, ptr %replaced_value.slot134
  store i1 true, ptr %replaced_value.owned134
  %t135 = load ptr, ptr %node
  %t136 = load i32, ptr %key_size
  %t137 = load i32, ptr %val_size
  %t138 = call i32 @value_offset(i32 %t136, i32 %t137)
  %t139 = call ptr @byte_offset(ptr %t135, i32 %t138)
  %val_ptr_s.slot140 = alloca ptr
  store ptr %t139, ptr %val_ptr_s.slot140
  %t141 = load ptr, ptr %val_ptr_s.slot140
  %t142 = load ptr, ptr %replaced_value.slot134
  %t143 = call i32 @drop_witness$s.str(ptr %t141, i32 0, ptr %t142)
  %drop_val_s.slot144 = alloca i32
  store i32 %t143, ptr %drop_val_s.slot144
  %t145 = load ptr, ptr %node
  %t146 = load i32, ptr %succ_key.slot116
  %t147 = call i32 @bst_store_key$s.i32(ptr %t145, i32 %t146)
  %copy_key.slot148 = alloca i32
  store i32 %t147, ptr %copy_key.slot148
  %t149 = load ptr, ptr %node
  %t150 = load i32, ptr %key_size
  %t151 = load i32, ptr %val_size
  %t152 = load ptr, ptr %succ_val.slot121
  %t153 = call i32 @bst_store_value$s.str(ptr %t149, i32 %t150, i32 %t151, ptr %t152)
  %copy_val.slot154 = alloca i32
  store i32 %t153, ptr %copy_val.slot154
  %t155 = load ptr, ptr %right.slot46
  %t156 = load i32, ptr %succ_key.slot116
  %t157 = load i32, ptr %key_size
  %t158 = load i32, ptr %val_size
  %t159 = call ptr @bst_remove_node$s.i32$s.str(ptr %t155, i32 %t156, i32 %t157, i32 %t158)
  %new_right.slot160 = alloca ptr
  store ptr %t159, ptr %new_right.slot160
  %t161 = load ptr, ptr %node
  %t162 = load ptr, ptr %new_right.slot160
  %t163 = call i32 @store_ptr_at(ptr %t161, i32 1, ptr %t162)
  %patch.slot164 = alloca i32
  store i32 %t163, ptr %patch.slot164
  %t165 = load ptr, ptr %node
  %t166 = load i1, ptr %replaced_value.owned134
  br i1 %t166, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t167 = load ptr, ptr %replaced_value.slot134
  call void @__noria.rt.drop_str(ptr %t167)
  br label %drop.local.end7
drop.local.end7:
  %t168 = load i1, ptr %succ_val.owned121
  br i1 %t168, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t169 = load ptr, ptr %succ_val.slot121
  call void @__noria.rt.drop_str(ptr %t169)
  br label %drop.local.end8
drop.local.end8:
  ret ptr %t165
}

define i32 @type_size$s.i32(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.i32()
  ret i32 %t0
}

define i32 @type_size$s.str(ptr %sample.param) {
entry:
  %sample.owned = alloca i1
  %sample = alloca ptr
  store ptr %sample.param, ptr %sample
  store i1 false, ptr %sample.owned
  %t0 = call i32 @size_of$s.str()
  %t1 = load i1, ptr %sample.owned
  br i1 %t1, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t2 = load ptr, ptr %sample
  call void @__noria.rt.drop_str(ptr %t2)
  br label %drop.local.end0
drop.local.end0:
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

define ptr @bst_new_node$s.i32$s.str(i32 %key.param, ptr %value.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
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
  %t24 = load ptr, ptr %value
  %t25 = call i32 @store_at$s.str(ptr %t23, i32 0, ptr %t24)
  %val0.slot26 = alloca i32
  store i32 %t25, ptr %val0.slot26
  %t27 = load ptr, ptr %node.slot4
  %t28 = load i1, ptr %value.owned
  br i1 %t28, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t29 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t29)
  br label %drop.local.end0
drop.local.end0:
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

define i32 @bst_store_value$s.str(ptr %node.param, i32 %key_size.param, i32 %val_size.param, ptr %value.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %node
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load ptr, ptr %value
  %t6 = call i32 @store_at$s.str(ptr %t4, i32 0, ptr %t5)
  %t7 = load i1, ptr %value.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end0
drop.local.end0:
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

define i32 @drop_witness$s.str(ptr %p.param, i32 %index.param, ptr %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness.owned = alloca i1
  %witness = alloca ptr
  store ptr %witness.param, ptr %witness
  store i1 false, ptr %witness.owned
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.str(ptr %t0, i32 %t1)
  %t3 = load i1, ptr %witness.owned
  br i1 %t3, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t4 = load ptr, ptr %witness
  call void @__noria.rt.drop_str(ptr %t4)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t2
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

define ptr @load_at$s.str(ptr %p.param, i32 %index.param) {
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
  %t5 = call ptr @__noria.rt.clone_str(ptr %t4)
  ret ptr %t5
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @size_of$s.str() {
entry:
  %t0 = add i32 0, 8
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

define i32 @drop_at$s.str(ptr %p.param, i32 %index.param) {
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
  call void @__noria.rt.drop_str(ptr %t4)
  ret i32 0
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

define i32 @store_at$s.str(ptr %p.param, i32 %index.param, ptr %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load ptr, ptr %value
  %t3 = call ptr @__noria.rt.clone_str(ptr %t2)
  %t4 = mul i32 %t1, 8
  %t5 = getelementptr i8, ptr %t0, i32 %t4
  %t6 = call ptr @__noria.rt.clone_str(ptr %t3)
  store ptr %t6, ptr %t5
  call void @__noria.rt.drop_str(ptr %t3)
  %t7 = load i1, ptr %value.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t8)
  br label %drop.local.end0
drop.local.end0:
  ret i32 0
}

