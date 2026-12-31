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

%dictionary$s.str$s.i32$tag.chain_map = type { ptr }
%dictionary$s.str$s.str$tag.chain_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.4 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.5 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.6 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.7 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.8 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [51 x i8] } { i32 -1, [51 x i8] c"integer shift count out of range (expected 0..31)\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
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
  %t0 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.3, i32 0, i32 1
  %t1 = call %dictionary$s.str$s.i32$tag.chain_map @dictionary_new$s.str$s.i32$tag.chain_map(ptr %t0, i32 0)
  %d.slot2 = alloca %dictionary$s.str$s.i32$tag.chain_map
  %d.owned2 = alloca i1
  store %dictionary$s.str$s.i32$tag.chain_map %t1, ptr %d.slot2
  store i1 true, ptr %d.owned2
  %t3 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t4 = call ptr @heap_n(i32 1)
  call void @dictionary_insert$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t3, ptr %t4, i32 1)
  call void @__noria.rt.drop_str(ptr %t4)
  %t5 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t6 = call ptr @heap_n(i32 2)
  call void @dictionary_insert$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t5, ptr %t6, i32 2)
  call void @__noria.rt.drop_str(ptr %t6)
  %t7 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t8 = call ptr @heap_n(i32 1)
  call void @dictionary_insert$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t7, ptr %t8, i32 11)
  call void @__noria.rt.drop_str(ptr %t8)
  %t9 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t10 = call ptr @heap_n(i32 1)
  %t11 = call i32 @dictionary_remove$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t9, ptr %t10)
  call void @__noria.rt.drop_str(ptr %t10)
  %removed.slot12 = alloca i32
  store i32 %t11, ptr %removed.slot12
  %t13 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t14 = call ptr @heap_n(i32 1)
  call void @dictionary_insert$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t13, ptr %t14, i32 12)
  call void @__noria.rt.drop_str(ptr %t14)
  %t15 = load i32, ptr %removed.slot12
  %t16 = icmp ne i32 %t15, 11
  br i1 %t16, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t17 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t18 = call ptr @heap_n(i32 1)
  %t19 = call i1 @dictionary_contains$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t17, ptr %t18)
  call void @__noria.rt.drop_str(ptr %t18)
  %t20 = xor i1 %t19, true
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t21 = phi i1 [ true, %or.short1 ], [ %t20, %or.rhs.join1 ]
  br i1 %t21, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t22 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  %t23 = call ptr @heap_n(i32 1)
  %t24 = call i32 @dictionary_get$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t22, ptr %t23)
  call void @__noria.rt.drop_str(ptr %t23)
  %t25 = icmp ne i32 %t24, 12
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t26 = phi i1 [ true, %or.short2 ], [ %t25, %or.rhs.join2 ]
  br i1 %t26, label %if.then0, label %if.else0
if.then0:
  %t27 = load i1, ptr %d.owned2
  br i1 %t27, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t28 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t28)
  br label %drop.local.end3
drop.local.end3:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t29 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.4, i32 0, i32 1
  %t30 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.5, i32 0, i32 1
  %t31 = call %dictionary$s.str$s.str$tag.chain_map @dictionary_new$s.str$s.str$tag.chain_map(ptr %t29, ptr %t30)
  %ds.slot32 = alloca %dictionary$s.str$s.str$tag.chain_map
  %ds.owned32 = alloca i1
  store %dictionary$s.str$s.str$tag.chain_map %t31, ptr %ds.slot32
  store i1 true, ptr %ds.owned32
  %t33 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t34 = call ptr @heap_n(i32 1)
  %t35 = call ptr @heap_n(i32 10)
  call void @dictionary_insert$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t33, ptr %t34, ptr %t35)
  call void @__noria.rt.drop_str(ptr %t34)
  call void @__noria.rt.drop_str(ptr %t35)
  %t36 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t37 = call ptr @heap_n(i32 2)
  %t38 = call ptr @heap_n(i32 20)
  call void @dictionary_insert$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t36, ptr %t37, ptr %t38)
  call void @__noria.rt.drop_str(ptr %t37)
  call void @__noria.rt.drop_str(ptr %t38)
  %t39 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t40 = call ptr @heap_n(i32 1)
  %t41 = call ptr @heap_n(i32 11)
  call void @dictionary_insert$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t39, ptr %t40, ptr %t41)
  call void @__noria.rt.drop_str(ptr %t40)
  call void @__noria.rt.drop_str(ptr %t41)
  %t42 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t43 = call ptr @heap_n(i32 1)
  %t44 = call ptr @dictionary_remove$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t42, ptr %t43)
  call void @__noria.rt.drop_str(ptr %t43)
  %removed_s.slot45 = alloca ptr
  %removed_s.owned45 = alloca i1
  store ptr %t44, ptr %removed_s.slot45
  store i1 true, ptr %removed_s.owned45
  %t46 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t47 = call ptr @heap_n(i32 1)
  %t48 = call ptr @heap_n(i32 12)
  call void @dictionary_insert$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t46, ptr %t47, ptr %t48)
  call void @__noria.rt.drop_str(ptr %t47)
  call void @__noria.rt.drop_str(ptr %t48)
  %t49 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  %t50 = call %dictionary$s.str$s.str$tag.chain_map @__noria_dictionary_clone$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t49)
  %copy.slot51 = alloca %dictionary$s.str$s.str$tag.chain_map
  %copy.owned51 = alloca i1
  store %dictionary$s.str$s.str$tag.chain_map %t50, ptr %copy.slot51
  store i1 true, ptr %copy.owned51
  %t52 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.6, i32 0, i32 1
  %t53 = getelementptr inbounds { i32, [1 x i8] }, ptr @.str.7, i32 0, i32 1
  %t54 = call %dictionary$s.str$s.str$tag.chain_map @dictionary_new$s.str$s.str$tag.chain_map(ptr %t52, ptr %t53)
  %t55 = load i1, ptr %ds.owned32
  br i1 %t55, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t56 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t56)
  br label %drop.local.end4
drop.local.end4:
  store %dictionary$s.str$s.str$tag.chain_map %t54, ptr %ds.slot32
  store i1 true, ptr %ds.owned32
  %t57 = load ptr, ptr %removed_s.slot45
  %t58 = call i64 @strlen(ptr %t57)
  %t59 = trunc i64 %t58 to i32
  %t60 = icmp ne i32 %t59, 11
  br i1 %t60, label %or.short6, label %or.rhs6
or.short6:
  br label %or.end6
or.rhs6:
  %t61 = load %dictionary$s.str$s.str$tag.chain_map, ptr %copy.slot51
  %t62 = call i32 @dictionary_len$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t61)
  %t63 = icmp ne i32 %t62, 2
  br label %or.rhs.join6
or.rhs.join6:
  br label %or.end6
or.end6:
  %t64 = phi i1 [ true, %or.short6 ], [ %t63, %or.rhs.join6 ]
  br i1 %t64, label %if.then5, label %if.else5
if.then5:
  %t65 = load i1, ptr %copy.owned51
  br i1 %t65, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t66 = load %dictionary$s.str$s.str$tag.chain_map, ptr %copy.slot51
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t66)
  br label %drop.local.end7
drop.local.end7:
  %t67 = load i1, ptr %removed_s.owned45
  br i1 %t67, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t68 = load ptr, ptr %removed_s.slot45
  call void @__noria.rt.drop_str(ptr %t68)
  br label %drop.local.end8
drop.local.end8:
  %t69 = load i1, ptr %ds.owned32
  br i1 %t69, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t70 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t70)
  br label %drop.local.end9
drop.local.end9:
  %t71 = load i1, ptr %d.owned2
  br i1 %t71, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t72 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t72)
  br label %drop.local.end10
drop.local.end10:
  ret i32 2
if.else5:
  br label %if.end5
if.end5:
  %t73 = load i1, ptr %copy.owned51
  br i1 %t73, label %drop.local.body11, label %drop.local.end11
drop.local.body11:
  %t74 = load %dictionary$s.str$s.str$tag.chain_map, ptr %copy.slot51
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t74)
  br label %drop.local.end11
drop.local.end11:
  %t75 = load i1, ptr %removed_s.owned45
  br i1 %t75, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t76 = load ptr, ptr %removed_s.slot45
  call void @__noria.rt.drop_str(ptr %t76)
  br label %drop.local.end12
drop.local.end12:
  %t77 = load i1, ptr %ds.owned32
  br i1 %t77, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t78 = load %dictionary$s.str$s.str$tag.chain_map, ptr %ds.slot32
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t78)
  br label %drop.local.end13
drop.local.end13:
  %t79 = load i1, ptr %d.owned2
  br i1 %t79, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t80 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d.slot2
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t80)
  br label %drop.local.end14
drop.local.end14:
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.9, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.10, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [51 x i8] }, ptr @.str.11, i32 0, i32 1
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

define %dictionary$s.str$s.i32$tag.chain_map @__noria_dictionary_clone$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %t5 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t6 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t5, ptr %t6
  %t7 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t6, i32 0, i32 0
  %t8 = load ptr, ptr %t7
  %t9 = call i32 @load_i32_at(ptr %t8, i32 2)
  %t10 = call ptr @chain_new_header(i32 %t4, i32 %t9)
  %header.slot11 = alloca ptr
  store ptr %t10, ptr %header.slot11
  %t12 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t13 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load ptr, ptr %header.slot11
  %t17 = call i32 @chain_copy_entries$s.str$s.i32(ptr %t15, ptr %t16)
  %copy.slot18 = alloca i32
  store i32 %t17, ptr %copy.slot18
  %t19 = alloca %dictionary$s.str$s.i32$tag.chain_map
  %t20 = load ptr, ptr %header.slot11
  %t21 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t19, i32 0, i32 0
  store ptr %t20, ptr %t21
  %t22 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %t19
  %t23 = load i1, ptr %d.owned
  br i1 %t23, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t24 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t24)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.str$s.i32$tag.chain_map %t22
}

define %dictionary$s.str$s.str$tag.chain_map @__noria_dictionary_clone$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %t5 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t6 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t5, ptr %t6
  %t7 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t6, i32 0, i32 0
  %t8 = load ptr, ptr %t7
  %t9 = call i32 @load_i32_at(ptr %t8, i32 2)
  %t10 = call ptr @chain_new_header(i32 %t4, i32 %t9)
  %header.slot11 = alloca ptr
  store ptr %t10, ptr %header.slot11
  %t12 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t13 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load ptr, ptr %header.slot11
  %t17 = call i32 @chain_copy_entries$s.str$s.str(ptr %t15, ptr %t16)
  %copy.slot18 = alloca i32
  store i32 %t17, ptr %copy.slot18
  %t19 = alloca %dictionary$s.str$s.str$tag.chain_map
  %t20 = load ptr, ptr %header.slot11
  %t21 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t19, i32 0, i32 0
  store ptr %t20, ptr %t21
  %t22 = load %dictionary$s.str$s.str$tag.chain_map, ptr %t19
  %t23 = load i1, ptr %d.owned
  br i1 %t23, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t24 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t24)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.str$s.str$tag.chain_map %t22
}

define void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @chain_drop_entries$s.str$s.i32(ptr %t3)
  %drop_entries.slot5 = alloca i32
  store i32 %t4, ptr %drop_entries.slot5
  %t6 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t7 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @release_bytes(ptr %t9)
  %free_header.slot11 = alloca i32
  store i32 %t10, ptr %free_header.slot11
  %t12 = load i1, ptr %d.owned
  br i1 %t12, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t13 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t13)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @chain_drop_entries$s.str$s.str(ptr %t3)
  %drop_entries.slot5 = alloca i32
  store i32 %t4, ptr %drop_entries.slot5
  %t6 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t7 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @release_bytes(ptr %t9)
  %free_header.slot11 = alloca i32
  store i32 %t10, ptr %free_header.slot11
  %t12 = load i1, ptr %d.owned
  br i1 %t12, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t13 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t13)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define i1 @dictionary_contains$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = load ptr, ptr %key
  %t6 = call i32 @hash_of$s.str(ptr %t5)
  %t7 = call ptr @chain_find_node$s.str(ptr %t3, ptr %t4, i32 %t6)
  %t8 = call ptr @null_ptr()
  %t9 = call i1 @ptr_eq(ptr %t7, ptr %t8)
  %t10 = xor i1 %t9, true
  %t11 = load i1, ptr %key.owned
  br i1 %t11, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t12 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t12)
  br label %drop.local.end0
drop.local.end0:
  %t13 = load i1, ptr %d.owned
  br i1 %t13, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t14 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t14)
  br label %drop.local.end1
drop.local.end1:
  ret i1 %t10
}

define i32 @dictionary_get$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = load ptr, ptr %key
  %t6 = call i32 @hash_of$s.str(ptr %t5)
  %t7 = call ptr @chain_find_node$s.str(ptr %t3, ptr %t4, i32 %t6)
  %node.slot8 = alloca ptr
  store ptr %t7, ptr %node.slot8
  %t9 = load ptr, ptr %node.slot8
  %t10 = call ptr @null_ptr()
  %t11 = call i1 @ptr_eq(ptr %t9, ptr %t10)
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.12, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t14 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t13, ptr %t14
  %t15 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call i32 @load_i32_at(ptr %t16, i32 1)
  %t18 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t19 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call i32 @load_i32_at(ptr %t21, i32 2)
  %t23 = call i32 @chain_node_value_offset(i32 %t17, i32 %t22)
  %offset.slot24 = alloca i32
  store i32 %t23, ptr %offset.slot24
  %t25 = load ptr, ptr %node.slot8
  %t26 = load i32, ptr %offset.slot24
  %t27 = call ptr @byte_offset(ptr %t25, i32 %t26)
  %t28 = call i32 @load_at$s.i32(ptr %t27, i32 0)
  %t29 = load i1, ptr %key.owned
  br i1 %t29, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t30 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t30)
  br label %drop.local.end1
drop.local.end1:
  %t31 = load i1, ptr %d.owned
  br i1 %t31, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t32 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t32)
  br label %drop.local.end2
drop.local.end2:
  ret i32 %t28
}

define void @dictionary_insert$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %key.param, i32 %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = load i32, ptr %value
  %t6 = call i32 @chain_insert$s.str$s.i32(ptr %t3, ptr %t4, i32 %t5)
  %inserted.slot7 = alloca i32
  store i32 %t6, ptr %inserted.slot7
  %t8 = load i1, ptr %key.owned
  br i1 %t8, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t9 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t9)
  br label %drop.local.end0
drop.local.end0:
  %t10 = load i1, ptr %d.owned
  br i1 %t10, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t11 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t11)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @dictionary_insert$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %d.param, ptr %key.param, ptr %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = load ptr, ptr %value
  %t6 = call i32 @chain_insert$s.str$s.str(ptr %t3, ptr %t4, ptr %t5)
  %inserted.slot7 = alloca i32
  store i32 %t6, ptr %inserted.slot7
  %t8 = load i1, ptr %value.owned
  br i1 %t8, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t9 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t9)
  br label %drop.local.end0
drop.local.end0:
  %t10 = load i1, ptr %key.owned
  br i1 %t10, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t11 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t11)
  br label %drop.local.end1
drop.local.end1:
  %t12 = load i1, ptr %d.owned
  br i1 %t12, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t13 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t13)
  br label %drop.local.end2
drop.local.end2:
  ret void
}

define i32 @dictionary_len$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %d.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define %dictionary$s.str$s.i32$tag.chain_map @dictionary_new$s.str$s.i32$tag.chain_map(ptr %ksample.param, i32 %vsample.param) {
entry:
  %ksample.owned = alloca i1
  %ksample = alloca ptr
  store ptr %ksample.param, ptr %ksample
  store i1 false, ptr %ksample.owned
  %vsample = alloca i32
  store i32 %vsample.param, ptr %vsample
  %t0 = load ptr, ptr %ksample
  %t1 = call i32 @type_size$s.str(ptr %t0)
  %t2 = load i32, ptr %vsample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %t4 = call ptr @chain_new_header(i32 %t1, i32 %t3)
  %header.slot5 = alloca ptr
  store ptr %t4, ptr %header.slot5
  %t6 = alloca %dictionary$s.str$s.i32$tag.chain_map
  %t7 = load ptr, ptr %header.slot5
  %t8 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t6, i32 0, i32 0
  store ptr %t7, ptr %t8
  %t9 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %t6
  %t10 = load i1, ptr %ksample.owned
  br i1 %t10, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t11 = load ptr, ptr %ksample
  call void @__noria.rt.drop_str(ptr %t11)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.str$s.i32$tag.chain_map %t9
}

define %dictionary$s.str$s.str$tag.chain_map @dictionary_new$s.str$s.str$tag.chain_map(ptr %ksample.param, ptr %vsample.param) {
entry:
  %ksample.owned = alloca i1
  %ksample = alloca ptr
  store ptr %ksample.param, ptr %ksample
  store i1 false, ptr %ksample.owned
  %vsample.owned = alloca i1
  %vsample = alloca ptr
  store ptr %vsample.param, ptr %vsample
  store i1 false, ptr %vsample.owned
  %t0 = load ptr, ptr %ksample
  %t1 = call i32 @type_size$s.str(ptr %t0)
  %t2 = load ptr, ptr %vsample
  %t3 = call i32 @type_size$s.str(ptr %t2)
  %t4 = call ptr @chain_new_header(i32 %t1, i32 %t3)
  %header.slot5 = alloca ptr
  store ptr %t4, ptr %header.slot5
  %t6 = alloca %dictionary$s.str$s.str$tag.chain_map
  %t7 = load ptr, ptr %header.slot5
  %t8 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t6, i32 0, i32 0
  store ptr %t7, ptr %t8
  %t9 = load %dictionary$s.str$s.str$tag.chain_map, ptr %t6
  %t10 = load i1, ptr %vsample.owned
  br i1 %t10, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t11 = load ptr, ptr %vsample
  call void @__noria.rt.drop_str(ptr %t11)
  br label %drop.local.end0
drop.local.end0:
  %t12 = load i1, ptr %ksample.owned
  br i1 %t12, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t13 = load ptr, ptr %ksample
  call void @__noria.rt.drop_str(ptr %t13)
  br label %drop.local.end1
drop.local.end1:
  ret %dictionary$s.str$s.str$tag.chain_map %t9
}

define i32 @dictionary_remove$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.i32$tag.chain_map
  store %dictionary$s.str$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = call i32 @chain_remove$s.str$s.i32(ptr %t3, ptr %t4)
  %t6 = load i1, ptr %key.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end0
drop.local.end0:
  %t8 = load i1, ptr %d.owned
  br i1 %t8, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t9 = load %dictionary$s.str$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.i32$tag.chain_map(%dictionary$s.str$s.i32$tag.chain_map %t9)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t5
}

define ptr @dictionary_remove$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %d.param, ptr %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.str$s.str$tag.chain_map
  store %dictionary$s.str$s.str$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.str$s.str$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load ptr, ptr %key
  %t5 = call ptr @chain_remove$s.str$s.str(ptr %t3, ptr %t4)
  %t6 = load i1, ptr %key.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t7)
  br label %drop.local.end0
drop.local.end0:
  %t8 = load i1, ptr %d.owned
  br i1 %t8, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t9 = load %dictionary$s.str$s.str$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.str$s.str$tag.chain_map(%dictionary$s.str$s.str$tag.chain_map %t9)
  br label %drop.local.end1
drop.local.end1:
  ret ptr %t5
}

define i32 @chain_copy_entries$s.str$s.i32(ptr %source.param, ptr %dest.param) {
entry:
  %source = alloca ptr
  store ptr %source.param, ptr %source
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %t0 = load ptr, ptr %source
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %source
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %source
  %t7 = call i32 @load_i32_at(ptr %t6, i32 3)
  %bucket_count.slot8 = alloca i32
  store i32 %t7, ptr %bucket_count.slot8
  %t9 = load ptr, ptr %source
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %buckets.slot11 = alloca ptr
  store ptr %t10, ptr %buckets.slot11
  %bucket.slot12 = alloca i32
  store i32 0, ptr %bucket.slot12
  %t13 = call ptr @null_ptr()
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %ignored.slot15 = alloca i32
  store i32 0, ptr %ignored.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i32, ptr %bucket.slot12
  %t17 = load i32, ptr %bucket_count.slot8
  %t18 = icmp slt i32 %t16, %t17
  br i1 %t18, label %while.body0, label %while.end0
while.body0:
  %t19 = load ptr, ptr %buckets.slot11
  %t20 = load i32, ptr %bucket.slot12
  %t21 = call ptr @load_ptr_at(ptr %t19, i32 %t20)
  store ptr %t21, ptr %node.slot14
  br label %while.cond1
while.cond1:
  %t22 = load ptr, ptr %node.slot14
  %t23 = call ptr @null_ptr()
  %t24 = call i1 @ptr_eq(ptr %t22, ptr %t23)
  %t25 = xor i1 %t24, true
  br i1 %t25, label %while.body1, label %while.end1
while.body1:
  %t26 = load ptr, ptr %node.slot14
  %t27 = load ptr, ptr %dest
  %t28 = load i32, ptr %key_size.slot2
  %t29 = load i32, ptr %val_size.slot5
  %t30 = call i32 @chain_copy_entry$s.str$s.i32(ptr %t26, ptr %t27, i32 %t28, i32 %t29)
  store i32 %t30, ptr %ignored.slot15
  %t31 = load ptr, ptr %node.slot14
  %t32 = call ptr @chain_node_next(ptr %t31)
  store ptr %t32, ptr %node.slot14
  br label %while.cond1
while.end1:
  %t33 = load i32, ptr %bucket.slot12
  %t34 = add i32 %t33, 1
  store i32 %t34, ptr %bucket.slot12
  br label %while.cond0
while.end0:
  ret i32 0
}

define i32 @chain_copy_entries$s.str$s.str(ptr %source.param, ptr %dest.param) {
entry:
  %source = alloca ptr
  store ptr %source.param, ptr %source
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %t0 = load ptr, ptr %source
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %source
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %source
  %t7 = call i32 @load_i32_at(ptr %t6, i32 3)
  %bucket_count.slot8 = alloca i32
  store i32 %t7, ptr %bucket_count.slot8
  %t9 = load ptr, ptr %source
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %buckets.slot11 = alloca ptr
  store ptr %t10, ptr %buckets.slot11
  %bucket.slot12 = alloca i32
  store i32 0, ptr %bucket.slot12
  %t13 = call ptr @null_ptr()
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %ignored.slot15 = alloca i32
  store i32 0, ptr %ignored.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i32, ptr %bucket.slot12
  %t17 = load i32, ptr %bucket_count.slot8
  %t18 = icmp slt i32 %t16, %t17
  br i1 %t18, label %while.body0, label %while.end0
while.body0:
  %t19 = load ptr, ptr %buckets.slot11
  %t20 = load i32, ptr %bucket.slot12
  %t21 = call ptr @load_ptr_at(ptr %t19, i32 %t20)
  store ptr %t21, ptr %node.slot14
  br label %while.cond1
while.cond1:
  %t22 = load ptr, ptr %node.slot14
  %t23 = call ptr @null_ptr()
  %t24 = call i1 @ptr_eq(ptr %t22, ptr %t23)
  %t25 = xor i1 %t24, true
  br i1 %t25, label %while.body1, label %while.end1
while.body1:
  %t26 = load ptr, ptr %node.slot14
  %t27 = load ptr, ptr %dest
  %t28 = load i32, ptr %key_size.slot2
  %t29 = load i32, ptr %val_size.slot5
  %t30 = call i32 @chain_copy_entry$s.str$s.str(ptr %t26, ptr %t27, i32 %t28, i32 %t29)
  store i32 %t30, ptr %ignored.slot15
  %t31 = load ptr, ptr %node.slot14
  %t32 = call ptr @chain_node_next(ptr %t31)
  store ptr %t32, ptr %node.slot14
  br label %while.cond1
while.end1:
  %t33 = load i32, ptr %bucket.slot12
  %t34 = add i32 %t33, 1
  store i32 %t34, ptr %bucket.slot12
  br label %while.cond0
while.end0:
  ret i32 0
}

define i32 @chain_drop_entries$s.str$s.i32(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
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
  %bucket_count.slot8 = alloca i32
  store i32 %t7, ptr %bucket_count.slot8
  %t9 = load ptr, ptr %header
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %buckets.slot11 = alloca ptr
  store ptr %t10, ptr %buckets.slot11
  %bucket.slot12 = alloca i32
  store i32 0, ptr %bucket.slot12
  %t13 = call ptr @null_ptr()
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %t15 = call ptr @null_ptr()
  %next.slot16 = alloca ptr
  store ptr %t15, ptr %next.slot16
  %ignored.slot17 = alloca i32
  store i32 0, ptr %ignored.slot17
  br label %while.cond0
while.cond0:
  %t18 = load i32, ptr %bucket.slot12
  %t19 = load i32, ptr %bucket_count.slot8
  %t20 = icmp slt i32 %t18, %t19
  br i1 %t20, label %while.body0, label %while.end0
while.body0:
  %t21 = load ptr, ptr %buckets.slot11
  %t22 = load i32, ptr %bucket.slot12
  %t23 = call ptr @load_ptr_at(ptr %t21, i32 %t22)
  store ptr %t23, ptr %node.slot14
  br label %while.cond1
while.cond1:
  %t24 = load ptr, ptr %node.slot14
  %t25 = call ptr @null_ptr()
  %t26 = call i1 @ptr_eq(ptr %t24, ptr %t25)
  %t27 = xor i1 %t26, true
  br i1 %t27, label %while.body1, label %while.end1
while.body1:
  %t28 = load ptr, ptr %node.slot14
  %t29 = call ptr @chain_node_next(ptr %t28)
  store ptr %t29, ptr %next.slot16
  %t30 = load ptr, ptr %node.slot14
  %t31 = load i32, ptr %key_size.slot2
  %t32 = load i32, ptr %val_size.slot5
  %t33 = call i32 @chain_drop_entry$s.str$s.i32(ptr %t30, i32 %t31, i32 %t32)
  store i32 %t33, ptr %ignored.slot17
  %t34 = load ptr, ptr %next.slot16
  store ptr %t34, ptr %node.slot14
  br label %while.cond1
while.end1:
  %t35 = load i32, ptr %bucket.slot12
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %bucket.slot12
  br label %while.cond0
while.end0:
  %t37 = load ptr, ptr %buckets.slot11
  %t38 = call i32 @release_bytes(ptr %t37)
  ret i32 %t38
}

define i32 @chain_drop_entries$s.str$s.str(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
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
  %bucket_count.slot8 = alloca i32
  store i32 %t7, ptr %bucket_count.slot8
  %t9 = load ptr, ptr %header
  %t10 = call ptr @load_ptr_at(ptr %t9, i32 2)
  %buckets.slot11 = alloca ptr
  store ptr %t10, ptr %buckets.slot11
  %bucket.slot12 = alloca i32
  store i32 0, ptr %bucket.slot12
  %t13 = call ptr @null_ptr()
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %t15 = call ptr @null_ptr()
  %next.slot16 = alloca ptr
  store ptr %t15, ptr %next.slot16
  %ignored.slot17 = alloca i32
  store i32 0, ptr %ignored.slot17
  br label %while.cond0
while.cond0:
  %t18 = load i32, ptr %bucket.slot12
  %t19 = load i32, ptr %bucket_count.slot8
  %t20 = icmp slt i32 %t18, %t19
  br i1 %t20, label %while.body0, label %while.end0
while.body0:
  %t21 = load ptr, ptr %buckets.slot11
  %t22 = load i32, ptr %bucket.slot12
  %t23 = call ptr @load_ptr_at(ptr %t21, i32 %t22)
  store ptr %t23, ptr %node.slot14
  br label %while.cond1
while.cond1:
  %t24 = load ptr, ptr %node.slot14
  %t25 = call ptr @null_ptr()
  %t26 = call i1 @ptr_eq(ptr %t24, ptr %t25)
  %t27 = xor i1 %t26, true
  br i1 %t27, label %while.body1, label %while.end1
while.body1:
  %t28 = load ptr, ptr %node.slot14
  %t29 = call ptr @chain_node_next(ptr %t28)
  store ptr %t29, ptr %next.slot16
  %t30 = load ptr, ptr %node.slot14
  %t31 = load i32, ptr %key_size.slot2
  %t32 = load i32, ptr %val_size.slot5
  %t33 = call i32 @chain_drop_entry$s.str$s.str(ptr %t30, i32 %t31, i32 %t32)
  store i32 %t33, ptr %ignored.slot17
  %t34 = load ptr, ptr %next.slot16
  store ptr %t34, ptr %node.slot14
  br label %while.cond1
while.end1:
  %t35 = load i32, ptr %bucket.slot12
  %t36 = add i32 %t35, 1
  store i32 %t36, ptr %bucket.slot12
  br label %while.cond0
while.end0:
  %t37 = load ptr, ptr %buckets.slot11
  %t38 = call i32 @release_bytes(ptr %t37)
  ret i32 %t38
}

define ptr @chain_find_node$s.str(ptr %header.param, ptr %key.param, i32 %hash.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %hash = alloca i32
  store i32 %hash.param, ptr %hash
  %t0 = load ptr, ptr %header
  %t1 = load i32, ptr %hash
  %t2 = call ptr @chain_bucket_head(ptr %t0, i32 %t1)
  %node.slot3 = alloca ptr
  store ptr %t2, ptr %node.slot3
  br label %while.cond0
while.cond0:
  %t4 = load ptr, ptr %node.slot3
  %t5 = call ptr @null_ptr()
  %t6 = call i1 @ptr_eq(ptr %t4, ptr %t5)
  %t7 = xor i1 %t6, true
  br i1 %t7, label %while.body0, label %while.end0
while.body0:
  %t8 = load ptr, ptr %node.slot3
  %t9 = call i32 @chain_node_hash(ptr %t8)
  %t10 = load i32, ptr %hash
  %t11 = icmp eq i32 %t9, %t10
  br i1 %t11, label %if.then1, label %if.else1
if.then1:
  %t12 = load ptr, ptr %node.slot3
  %t13 = call i32 @chain_node_key_offset()
  %t14 = call ptr @byte_offset(ptr %t12, i32 %t13)
  %t15 = call ptr @load_at$s.str(ptr %t14, i32 0)
  %node_key.slot16 = alloca ptr
  %node_key.owned16 = alloca i1
  store ptr %t15, ptr %node_key.slot16
  store i1 true, ptr %node_key.owned16
  %t17 = load ptr, ptr %node_key.slot16
  %t18 = load ptr, ptr %key
  %t20 = call i32 @strcmp(ptr %t17, ptr %t18)
  %t19 = icmp eq i32 %t20, 0
  br i1 %t19, label %if.then2, label %if.else2
if.then2:
  %t21 = load ptr, ptr %node.slot3
  %t22 = load i1, ptr %node_key.owned16
  br i1 %t22, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t23 = load ptr, ptr %node_key.slot16
  call void @__noria.rt.drop_str(ptr %t23)
  br label %drop.local.end3
drop.local.end3:
  %t24 = load i1, ptr %key.owned
  br i1 %t24, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t25 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t25)
  br label %drop.local.end4
drop.local.end4:
  ret ptr %t21
if.else2:
  br label %if.end2
if.end2:
  %t26 = load i1, ptr %node_key.owned16
  br i1 %t26, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t27 = load ptr, ptr %node_key.slot16
  call void @__noria.rt.drop_str(ptr %t27)
  br label %drop.local.end5
drop.local.end5:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t28 = load ptr, ptr %node.slot3
  %t29 = call ptr @chain_node_next(ptr %t28)
  store ptr %t29, ptr %node.slot3
  br label %while.cond0
while.end0:
  %t30 = call ptr @null_ptr()
  %t31 = load i1, ptr %key.owned
  br i1 %t31, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t32 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t32)
  br label %drop.local.end6
drop.local.end6:
  ret ptr %t30
}

define i32 @chain_insert$s.str$s.i32(ptr %header.param, ptr %key.param, i32 %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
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
  %t6 = load ptr, ptr %key
  %t7 = call i32 @hash_of$s.str(ptr %t6)
  %hash.slot8 = alloca i32
  store i32 %t7, ptr %hash.slot8
  %t9 = load ptr, ptr %header
  %t10 = load ptr, ptr %key
  %t11 = load i32, ptr %hash.slot8
  %t12 = call ptr @chain_find_node$s.str(ptr %t9, ptr %t10, i32 %t11)
  %existing.slot13 = alloca ptr
  store ptr %t12, ptr %existing.slot13
  %t14 = load ptr, ptr %existing.slot13
  %t15 = call ptr @null_ptr()
  %t16 = call i1 @ptr_eq(ptr %t14, ptr %t15)
  %t17 = xor i1 %t16, true
  br i1 %t17, label %if.then0, label %if.else0
if.then0:
  %t18 = load ptr, ptr %existing.slot13
  %t19 = load i32, ptr %key_size.slot2
  %t20 = load i32, ptr %val_size.slot5
  %t21 = call i32 @chain_node_value_offset(i32 %t19, i32 %t20)
  %t22 = call ptr @byte_offset(ptr %t18, i32 %t21)
  %value_ptr.slot23 = alloca ptr
  store ptr %t22, ptr %value_ptr.slot23
  %t24 = load ptr, ptr %value_ptr.slot23
  %t25 = call i32 @load_at$s.i32(ptr %t24, i32 0)
  %old_value.slot26 = alloca i32
  store i32 %t25, ptr %old_value.slot26
  %t27 = load ptr, ptr %value_ptr.slot23
  %t28 = load i32, ptr %old_value.slot26
  %t29 = call i32 @drop_witness$s.i32(ptr %t27, i32 0, i32 %t28)
  %drop_old.slot30 = alloca i32
  store i32 %t29, ptr %drop_old.slot30
  %t31 = load ptr, ptr %value_ptr.slot23
  %t32 = load i32, ptr %value
  %t33 = call i32 @store_at$s.i32(ptr %t31, i32 0, i32 %t32)
  %t34 = load i1, ptr %key.owned
  br i1 %t34, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t35 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t35)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t33
if.else0:
  br label %if.end0
if.end0:
  %t36 = load ptr, ptr %header
  %t37 = call i32 @load_i32_at(ptr %t36, i32 0)
  %len.slot38 = alloca i32
  store i32 %t37, ptr %len.slot38
  %t39 = load i32, ptr %len.slot38
  %t40 = load ptr, ptr %header
  %t41 = call i32 @load_i32_at(ptr %t40, i32 3)
  %t42 = icmp sge i32 %t39, %t41
  br i1 %t42, label %if.then2, label %if.else2
if.then2:
  %t43 = load ptr, ptr %header
  %t44 = load ptr, ptr %header
  %t45 = call i32 @load_i32_at(ptr %t44, i32 3)
  %t46 = mul i32 %t45, 2
  %t47 = call i32 @chain_rehash(ptr %t43, i32 %t46)
  %grow.slot48 = alloca i32
  store i32 %t47, ptr %grow.slot48
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t49 = load i32, ptr %key_size.slot2
  %t50 = load i32, ptr %val_size.slot5
  %t51 = call i32 @chain_node_bytes(i32 %t49, i32 %t50)
  %t52 = call ptr @alloc_bytes(i32 %t51)
  %node.slot53 = alloca ptr
  store ptr %t52, ptr %node.slot53
  %t54 = load ptr, ptr %node.slot53
  %t55 = load ptr, ptr %header
  %t56 = load i32, ptr %hash.slot8
  %t57 = call ptr @chain_bucket_head(ptr %t55, i32 %t56)
  %t58 = call i32 @store_ptr_at(ptr %t54, i32 0, ptr %t57)
  %link.slot59 = alloca i32
  store i32 %t58, ptr %link.slot59
  %t60 = load ptr, ptr %node.slot53
  %t61 = load i32, ptr %hash.slot8
  %t62 = call i32 @store_i32_at(ptr %t60, i32 2, i32 %t61)
  %store_hash.slot63 = alloca i32
  store i32 %t62, ptr %store_hash.slot63
  %t64 = load ptr, ptr %node.slot53
  %t65 = call i32 @chain_node_key_offset()
  %t66 = call ptr @byte_offset(ptr %t64, i32 %t65)
  %t67 = load ptr, ptr %key
  %t68 = call i32 @store_at$s.str(ptr %t66, i32 0, ptr %t67)
  %store_key.slot69 = alloca i32
  store i32 %t68, ptr %store_key.slot69
  %t70 = load ptr, ptr %node.slot53
  %t71 = load i32, ptr %key_size.slot2
  %t72 = load i32, ptr %val_size.slot5
  %t73 = call i32 @chain_node_value_offset(i32 %t71, i32 %t72)
  %t74 = call ptr @byte_offset(ptr %t70, i32 %t73)
  %t75 = load i32, ptr %value
  %t76 = call i32 @store_at$s.i32(ptr %t74, i32 0, i32 %t75)
  %store_value.slot77 = alloca i32
  store i32 %t76, ptr %store_value.slot77
  %t78 = load ptr, ptr %header
  %t79 = load i32, ptr %hash.slot8
  %t80 = load ptr, ptr %node.slot53
  %t81 = call i32 @chain_set_bucket_head(ptr %t78, i32 %t79, ptr %t80)
  %publish.slot82 = alloca i32
  store i32 %t81, ptr %publish.slot82
  %t83 = load ptr, ptr %header
  %t84 = load i32, ptr %len.slot38
  %t85 = add i32 %t84, 1
  %t86 = call i32 @store_i32_at(ptr %t83, i32 0, i32 %t85)
  %t87 = load i1, ptr %key.owned
  br i1 %t87, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t88 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t88)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t86
}

define i32 @chain_insert$s.str$s.str(ptr %header.param, ptr %key.param, ptr %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %value.owned = alloca i1
  %value = alloca ptr
  store ptr %value.param, ptr %value
  store i1 false, ptr %value.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %key
  %t7 = call i32 @hash_of$s.str(ptr %t6)
  %hash.slot8 = alloca i32
  store i32 %t7, ptr %hash.slot8
  %t9 = load ptr, ptr %header
  %t10 = load ptr, ptr %key
  %t11 = load i32, ptr %hash.slot8
  %t12 = call ptr @chain_find_node$s.str(ptr %t9, ptr %t10, i32 %t11)
  %existing.slot13 = alloca ptr
  store ptr %t12, ptr %existing.slot13
  %t14 = load ptr, ptr %existing.slot13
  %t15 = call ptr @null_ptr()
  %t16 = call i1 @ptr_eq(ptr %t14, ptr %t15)
  %t17 = xor i1 %t16, true
  br i1 %t17, label %if.then0, label %if.else0
if.then0:
  %t18 = load ptr, ptr %existing.slot13
  %t19 = load i32, ptr %key_size.slot2
  %t20 = load i32, ptr %val_size.slot5
  %t21 = call i32 @chain_node_value_offset(i32 %t19, i32 %t20)
  %t22 = call ptr @byte_offset(ptr %t18, i32 %t21)
  %value_ptr.slot23 = alloca ptr
  store ptr %t22, ptr %value_ptr.slot23
  %t24 = load ptr, ptr %value_ptr.slot23
  %t25 = call ptr @load_at$s.str(ptr %t24, i32 0)
  %old_value.slot26 = alloca ptr
  %old_value.owned26 = alloca i1
  store ptr %t25, ptr %old_value.slot26
  store i1 true, ptr %old_value.owned26
  %t27 = load ptr, ptr %value_ptr.slot23
  %t28 = load ptr, ptr %old_value.slot26
  %t29 = call i32 @drop_witness$s.str(ptr %t27, i32 0, ptr %t28)
  %drop_old.slot30 = alloca i32
  store i32 %t29, ptr %drop_old.slot30
  %t31 = load ptr, ptr %value_ptr.slot23
  %t32 = load ptr, ptr %value
  %t33 = call i32 @store_at$s.str(ptr %t31, i32 0, ptr %t32)
  %t34 = load i1, ptr %old_value.owned26
  br i1 %t34, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t35 = load ptr, ptr %old_value.slot26
  call void @__noria.rt.drop_str(ptr %t35)
  br label %drop.local.end1
drop.local.end1:
  %t36 = load i1, ptr %value.owned
  br i1 %t36, label %drop.local.body2, label %drop.local.end2
drop.local.body2:
  %t37 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t37)
  br label %drop.local.end2
drop.local.end2:
  %t38 = load i1, ptr %key.owned
  br i1 %t38, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t39 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t39)
  br label %drop.local.end3
drop.local.end3:
  ret i32 %t33
if.else0:
  br label %if.end0
if.end0:
  %t40 = load ptr, ptr %header
  %t41 = call i32 @load_i32_at(ptr %t40, i32 0)
  %len.slot42 = alloca i32
  store i32 %t41, ptr %len.slot42
  %t43 = load i32, ptr %len.slot42
  %t44 = load ptr, ptr %header
  %t45 = call i32 @load_i32_at(ptr %t44, i32 3)
  %t46 = icmp sge i32 %t43, %t45
  br i1 %t46, label %if.then4, label %if.else4
if.then4:
  %t47 = load ptr, ptr %header
  %t48 = load ptr, ptr %header
  %t49 = call i32 @load_i32_at(ptr %t48, i32 3)
  %t50 = mul i32 %t49, 2
  %t51 = call i32 @chain_rehash(ptr %t47, i32 %t50)
  %grow.slot52 = alloca i32
  store i32 %t51, ptr %grow.slot52
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  %t53 = load i32, ptr %key_size.slot2
  %t54 = load i32, ptr %val_size.slot5
  %t55 = call i32 @chain_node_bytes(i32 %t53, i32 %t54)
  %t56 = call ptr @alloc_bytes(i32 %t55)
  %node.slot57 = alloca ptr
  store ptr %t56, ptr %node.slot57
  %t58 = load ptr, ptr %node.slot57
  %t59 = load ptr, ptr %header
  %t60 = load i32, ptr %hash.slot8
  %t61 = call ptr @chain_bucket_head(ptr %t59, i32 %t60)
  %t62 = call i32 @store_ptr_at(ptr %t58, i32 0, ptr %t61)
  %link.slot63 = alloca i32
  store i32 %t62, ptr %link.slot63
  %t64 = load ptr, ptr %node.slot57
  %t65 = load i32, ptr %hash.slot8
  %t66 = call i32 @store_i32_at(ptr %t64, i32 2, i32 %t65)
  %store_hash.slot67 = alloca i32
  store i32 %t66, ptr %store_hash.slot67
  %t68 = load ptr, ptr %node.slot57
  %t69 = call i32 @chain_node_key_offset()
  %t70 = call ptr @byte_offset(ptr %t68, i32 %t69)
  %t71 = load ptr, ptr %key
  %t72 = call i32 @store_at$s.str(ptr %t70, i32 0, ptr %t71)
  %store_key.slot73 = alloca i32
  store i32 %t72, ptr %store_key.slot73
  %t74 = load ptr, ptr %node.slot57
  %t75 = load i32, ptr %key_size.slot2
  %t76 = load i32, ptr %val_size.slot5
  %t77 = call i32 @chain_node_value_offset(i32 %t75, i32 %t76)
  %t78 = call ptr @byte_offset(ptr %t74, i32 %t77)
  %t79 = load ptr, ptr %value
  %t80 = call i32 @store_at$s.str(ptr %t78, i32 0, ptr %t79)
  %store_value.slot81 = alloca i32
  store i32 %t80, ptr %store_value.slot81
  %t82 = load ptr, ptr %header
  %t83 = load i32, ptr %hash.slot8
  %t84 = load ptr, ptr %node.slot57
  %t85 = call i32 @chain_set_bucket_head(ptr %t82, i32 %t83, ptr %t84)
  %publish.slot86 = alloca i32
  store i32 %t85, ptr %publish.slot86
  %t87 = load ptr, ptr %header
  %t88 = load i32, ptr %len.slot42
  %t89 = add i32 %t88, 1
  %t90 = call i32 @store_i32_at(ptr %t87, i32 0, i32 %t89)
  %t91 = load i1, ptr %value.owned
  br i1 %t91, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t92 = load ptr, ptr %value
  call void @__noria.rt.drop_str(ptr %t92)
  br label %drop.local.end5
drop.local.end5:
  %t93 = load i1, ptr %key.owned
  br i1 %t93, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t94 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t94)
  br label %drop.local.end6
drop.local.end6:
  ret i32 %t90
}

define i32 @chain_remove$s.str$s.i32(ptr %header.param, ptr %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %key
  %t7 = call i32 @hash_of$s.str(ptr %t6)
  %hash.slot8 = alloca i32
  store i32 %t7, ptr %hash.slot8
  %t9 = call ptr @null_ptr()
  %previous.slot10 = alloca ptr
  store ptr %t9, ptr %previous.slot10
  %t11 = load ptr, ptr %header
  %t12 = load i32, ptr %hash.slot8
  %t13 = call ptr @chain_bucket_head(ptr %t11, i32 %t12)
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %found.slot15 = alloca i1
  store i1 false, ptr %found.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i1, ptr %found.slot15
  %t17 = xor i1 %t16, true
  br i1 %t17, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t18 = load ptr, ptr %node.slot14
  %t19 = call ptr @null_ptr()
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t22 = phi i1 [ false, %and.short1 ], [ %t21, %and.rhs.join1 ]
  br i1 %t22, label %while.body0, label %while.end0
while.body0:
  %t23 = load ptr, ptr %node.slot14
  %t24 = call i32 @chain_node_hash(ptr %t23)
  %t25 = load i32, ptr %hash.slot8
  %t26 = icmp eq i32 %t24, %t25
  br i1 %t26, label %if.then2, label %if.else2
if.then2:
  %t27 = load ptr, ptr %node.slot14
  %t28 = call i32 @chain_node_key_offset()
  %t29 = call ptr @byte_offset(ptr %t27, i32 %t28)
  %t30 = call ptr @load_at$s.str(ptr %t29, i32 0)
  %node_key.slot31 = alloca ptr
  %node_key.owned31 = alloca i1
  store ptr %t30, ptr %node_key.slot31
  store i1 true, ptr %node_key.owned31
  %t32 = load ptr, ptr %node_key.slot31
  %t33 = load ptr, ptr %key
  %t35 = call i32 @strcmp(ptr %t32, ptr %t33)
  %t34 = icmp eq i32 %t35, 0
  store i1 %t34, ptr %found.slot15
  %t36 = load i1, ptr %node_key.owned31
  br i1 %t36, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t37 = load ptr, ptr %node_key.slot31
  call void @__noria.rt.drop_str(ptr %t37)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t38 = load i1, ptr %found.slot15
  %t39 = xor i1 %t38, true
  br i1 %t39, label %if.then4, label %if.else4
if.then4:
  %t40 = load ptr, ptr %node.slot14
  store ptr %t40, ptr %previous.slot10
  %t41 = load ptr, ptr %node.slot14
  %t42 = call ptr @chain_node_next(ptr %t41)
  store ptr %t42, ptr %node.slot14
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  br label %while.cond0
while.end0:
  %t43 = load i1, ptr %found.slot15
  %t44 = xor i1 %t43, true
  br i1 %t44, label %if.then5, label %if.else5
if.then5:
  %t45 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.13, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t45)
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t46 = load ptr, ptr %previous.slot10
  %t47 = call ptr @null_ptr()
  %t48 = call i1 @ptr_eq(ptr %t46, ptr %t47)
  br i1 %t48, label %if.then6, label %if.else6
if.then6:
  %t49 = load ptr, ptr %header
  %t50 = load i32, ptr %hash.slot8
  %t51 = load ptr, ptr %node.slot14
  %t52 = call ptr @chain_node_next(ptr %t51)
  %t53 = call i32 @chain_set_bucket_head(ptr %t49, i32 %t50, ptr %t52)
  %unlink_head.slot54 = alloca i32
  store i32 %t53, ptr %unlink_head.slot54
  br label %if.end6
if.else6:
  %t55 = load ptr, ptr %previous.slot10
  %t56 = load ptr, ptr %node.slot14
  %t57 = call ptr @chain_node_next(ptr %t56)
  %t58 = call i32 @store_ptr_at(ptr %t55, i32 0, ptr %t57)
  %unlink.slot59 = alloca i32
  store i32 %t58, ptr %unlink.slot59
  br label %if.end6
if.end6:
  %t60 = load ptr, ptr %node.slot14
  %t61 = load i32, ptr %key_size.slot2
  %t62 = load i32, ptr %val_size.slot5
  %t63 = call i32 @chain_node_value_offset(i32 %t61, i32 %t62)
  %t64 = call ptr @byte_offset(ptr %t60, i32 %t63)
  %t65 = call i32 @load_at$s.i32(ptr %t64, i32 0)
  %value.slot66 = alloca i32
  store i32 %t65, ptr %value.slot66
  %t67 = load ptr, ptr %node.slot14
  %t68 = load i32, ptr %key_size.slot2
  %t69 = load i32, ptr %val_size.slot5
  %t70 = call i32 @chain_drop_entry$s.str$s.i32(ptr %t67, i32 %t68, i32 %t69)
  %free_node.slot71 = alloca i32
  store i32 %t70, ptr %free_node.slot71
  %t72 = load ptr, ptr %header
  %t73 = load ptr, ptr %header
  %t74 = call i32 @load_i32_at(ptr %t73, i32 0)
  %t75 = sub i32 %t74, 1
  %t76 = call i32 @store_i32_at(ptr %t72, i32 0, i32 %t75)
  %dec.slot77 = alloca i32
  store i32 %t76, ptr %dec.slot77
  %t78 = load i32, ptr %value.slot66
  %t79 = load i1, ptr %key.owned
  br i1 %t79, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t80 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t80)
  br label %drop.local.end7
drop.local.end7:
  ret i32 %t78
}

define ptr @chain_remove$s.str$s.str(ptr %header.param, ptr %key.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 1)
  %key_size.slot2 = alloca i32
  store i32 %t1, ptr %key_size.slot2
  %t3 = load ptr, ptr %header
  %t4 = call i32 @load_i32_at(ptr %t3, i32 2)
  %val_size.slot5 = alloca i32
  store i32 %t4, ptr %val_size.slot5
  %t6 = load ptr, ptr %key
  %t7 = call i32 @hash_of$s.str(ptr %t6)
  %hash.slot8 = alloca i32
  store i32 %t7, ptr %hash.slot8
  %t9 = call ptr @null_ptr()
  %previous.slot10 = alloca ptr
  store ptr %t9, ptr %previous.slot10
  %t11 = load ptr, ptr %header
  %t12 = load i32, ptr %hash.slot8
  %t13 = call ptr @chain_bucket_head(ptr %t11, i32 %t12)
  %node.slot14 = alloca ptr
  store ptr %t13, ptr %node.slot14
  %found.slot15 = alloca i1
  store i1 false, ptr %found.slot15
  br label %while.cond0
while.cond0:
  %t16 = load i1, ptr %found.slot15
  %t17 = xor i1 %t16, true
  br i1 %t17, label %and.rhs1, label %and.short1
and.short1:
  br label %and.end1
and.rhs1:
  %t18 = load ptr, ptr %node.slot14
  %t19 = call ptr @null_ptr()
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br label %and.rhs.join1
and.rhs.join1:
  br label %and.end1
and.end1:
  %t22 = phi i1 [ false, %and.short1 ], [ %t21, %and.rhs.join1 ]
  br i1 %t22, label %while.body0, label %while.end0
while.body0:
  %t23 = load ptr, ptr %node.slot14
  %t24 = call i32 @chain_node_hash(ptr %t23)
  %t25 = load i32, ptr %hash.slot8
  %t26 = icmp eq i32 %t24, %t25
  br i1 %t26, label %if.then2, label %if.else2
if.then2:
  %t27 = load ptr, ptr %node.slot14
  %t28 = call i32 @chain_node_key_offset()
  %t29 = call ptr @byte_offset(ptr %t27, i32 %t28)
  %t30 = call ptr @load_at$s.str(ptr %t29, i32 0)
  %node_key.slot31 = alloca ptr
  %node_key.owned31 = alloca i1
  store ptr %t30, ptr %node_key.slot31
  store i1 true, ptr %node_key.owned31
  %t32 = load ptr, ptr %node_key.slot31
  %t33 = load ptr, ptr %key
  %t35 = call i32 @strcmp(ptr %t32, ptr %t33)
  %t34 = icmp eq i32 %t35, 0
  store i1 %t34, ptr %found.slot15
  %t36 = load i1, ptr %node_key.owned31
  br i1 %t36, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t37 = load ptr, ptr %node_key.slot31
  call void @__noria.rt.drop_str(ptr %t37)
  br label %drop.local.end3
drop.local.end3:
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  %t38 = load i1, ptr %found.slot15
  %t39 = xor i1 %t38, true
  br i1 %t39, label %if.then4, label %if.else4
if.then4:
  %t40 = load ptr, ptr %node.slot14
  store ptr %t40, ptr %previous.slot10
  %t41 = load ptr, ptr %node.slot14
  %t42 = call ptr @chain_node_next(ptr %t41)
  store ptr %t42, ptr %node.slot14
  br label %if.end4
if.else4:
  br label %if.end4
if.end4:
  br label %while.cond0
while.end0:
  %t43 = load i1, ptr %found.slot15
  %t44 = xor i1 %t43, true
  br i1 %t44, label %if.then5, label %if.else5
if.then5:
  %t45 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.14, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t45)
  br label %if.end5
if.else5:
  br label %if.end5
if.end5:
  %t46 = load ptr, ptr %previous.slot10
  %t47 = call ptr @null_ptr()
  %t48 = call i1 @ptr_eq(ptr %t46, ptr %t47)
  br i1 %t48, label %if.then6, label %if.else6
if.then6:
  %t49 = load ptr, ptr %header
  %t50 = load i32, ptr %hash.slot8
  %t51 = load ptr, ptr %node.slot14
  %t52 = call ptr @chain_node_next(ptr %t51)
  %t53 = call i32 @chain_set_bucket_head(ptr %t49, i32 %t50, ptr %t52)
  %unlink_head.slot54 = alloca i32
  store i32 %t53, ptr %unlink_head.slot54
  br label %if.end6
if.else6:
  %t55 = load ptr, ptr %previous.slot10
  %t56 = load ptr, ptr %node.slot14
  %t57 = call ptr @chain_node_next(ptr %t56)
  %t58 = call i32 @store_ptr_at(ptr %t55, i32 0, ptr %t57)
  %unlink.slot59 = alloca i32
  store i32 %t58, ptr %unlink.slot59
  br label %if.end6
if.end6:
  %t60 = load ptr, ptr %node.slot14
  %t61 = load i32, ptr %key_size.slot2
  %t62 = load i32, ptr %val_size.slot5
  %t63 = call i32 @chain_node_value_offset(i32 %t61, i32 %t62)
  %t64 = call ptr @byte_offset(ptr %t60, i32 %t63)
  %t65 = call ptr @load_at$s.str(ptr %t64, i32 0)
  %value.slot66 = alloca ptr
  %value.owned66 = alloca i1
  store ptr %t65, ptr %value.slot66
  store i1 true, ptr %value.owned66
  %t67 = load ptr, ptr %node.slot14
  %t68 = load i32, ptr %key_size.slot2
  %t69 = load i32, ptr %val_size.slot5
  %t70 = call i32 @chain_drop_entry$s.str$s.str(ptr %t67, i32 %t68, i32 %t69)
  %free_node.slot71 = alloca i32
  store i32 %t70, ptr %free_node.slot71
  %t72 = load ptr, ptr %header
  %t73 = load ptr, ptr %header
  %t74 = call i32 @load_i32_at(ptr %t73, i32 0)
  %t75 = sub i32 %t74, 1
  %t76 = call i32 @store_i32_at(ptr %t72, i32 0, i32 %t75)
  %dec.slot77 = alloca i32
  store i32 %t76, ptr %dec.slot77
  %t78 = load ptr, ptr %value.slot66
  %t79 = load i1, ptr %value.owned66
  %return.result7 = alloca ptr
  br i1 %t79, label %return.move7, label %return.clone7
return.move7:
  store i1 false, ptr %value.owned66
  store ptr %t78, ptr %return.result7
  br label %return.ready7
return.clone7:
  %t80 = call ptr @__noria.rt.clone_str(ptr %t78)
  store ptr %t80, ptr %return.result7
  br label %return.ready7
return.ready7:
  %t81 = load ptr, ptr %return.result7
  %t82 = load i1, ptr %value.owned66
  br i1 %t82, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t83 = load ptr, ptr %value.slot66
  call void @__noria.rt.drop_str(ptr %t83)
  br label %drop.local.end8
drop.local.end8:
  %t84 = load i1, ptr %key.owned
  br i1 %t84, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t85 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t85)
  br label %drop.local.end9
drop.local.end9:
  ret ptr %t81
}

define i32 @hash_of$s.str(ptr %key.param) {
entry:
  %key.owned = alloca i1
  %key = alloca ptr
  store ptr %key.param, ptr %key
  store i1 false, ptr %key.owned
  %t0 = load ptr, ptr %key
  %t1 = call i32 @noria_hash_str(ptr %t0)
  %t2 = load i1, ptr %key.owned
  br i1 %t2, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t3 = load ptr, ptr %key
  call void @__noria.rt.drop_str(ptr %t3)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t1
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

define i32 @chain_copy_entry$s.str$s.i32(ptr %node.param, ptr %dest.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call ptr @load_at$s.str(ptr %t2, i32 0)
  %key.slot4 = alloca ptr
  %key.owned4 = alloca i1
  store ptr %t3, ptr %key.slot4
  store i1 true, ptr %key.owned4
  %t5 = load ptr, ptr %node
  %t6 = load i32, ptr %key_size
  %t7 = load i32, ptr %val_size
  %t8 = call i32 @chain_node_value_offset(i32 %t6, i32 %t7)
  %t9 = call ptr @byte_offset(ptr %t5, i32 %t8)
  %t10 = call i32 @load_at$s.i32(ptr %t9, i32 0)
  %value.slot11 = alloca i32
  store i32 %t10, ptr %value.slot11
  %t12 = load ptr, ptr %dest
  %t13 = load ptr, ptr %key.slot4
  %t14 = load i32, ptr %value.slot11
  %t15 = call i32 @chain_insert$s.str$s.i32(ptr %t12, ptr %t13, i32 %t14)
  %t16 = load i1, ptr %key.owned4
  br i1 %t16, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t17 = load ptr, ptr %key.slot4
  call void @__noria.rt.drop_str(ptr %t17)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t15
}

define i32 @chain_copy_entry$s.str$s.str(ptr %node.param, ptr %dest.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call ptr @load_at$s.str(ptr %t2, i32 0)
  %key.slot4 = alloca ptr
  %key.owned4 = alloca i1
  store ptr %t3, ptr %key.slot4
  store i1 true, ptr %key.owned4
  %t5 = load ptr, ptr %node
  %t6 = load i32, ptr %key_size
  %t7 = load i32, ptr %val_size
  %t8 = call i32 @chain_node_value_offset(i32 %t6, i32 %t7)
  %t9 = call ptr @byte_offset(ptr %t5, i32 %t8)
  %t10 = call ptr @load_at$s.str(ptr %t9, i32 0)
  %value.slot11 = alloca ptr
  %value.owned11 = alloca i1
  store ptr %t10, ptr %value.slot11
  store i1 true, ptr %value.owned11
  %t12 = load ptr, ptr %dest
  %t13 = load ptr, ptr %key.slot4
  %t14 = load ptr, ptr %value.slot11
  %t15 = call i32 @chain_insert$s.str$s.str(ptr %t12, ptr %t13, ptr %t14)
  %t16 = load i1, ptr %value.owned11
  br i1 %t16, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t17 = load ptr, ptr %value.slot11
  call void @__noria.rt.drop_str(ptr %t17)
  br label %drop.local.end0
drop.local.end0:
  %t18 = load i1, ptr %key.owned4
  br i1 %t18, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t19 = load ptr, ptr %key.slot4
  call void @__noria.rt.drop_str(ptr %t19)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t15
}

define i32 @chain_drop_entry$s.str$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %key_ptr.slot3 = alloca ptr
  store ptr %t2, ptr %key_ptr.slot3
  %t4 = load ptr, ptr %key_ptr.slot3
  %t5 = call ptr @load_at$s.str(ptr %t4, i32 0)
  %key.slot6 = alloca ptr
  %key.owned6 = alloca i1
  store ptr %t5, ptr %key.slot6
  store i1 true, ptr %key.owned6
  %t7 = load ptr, ptr %key_ptr.slot3
  %t8 = load ptr, ptr %key.slot6
  %t9 = call i32 @drop_witness$s.str(ptr %t7, i32 0, ptr %t8)
  %drop_key.slot10 = alloca i32
  store i32 %t9, ptr %drop_key.slot10
  %t11 = load ptr, ptr %node
  %t12 = load i32, ptr %key_size
  %t13 = load i32, ptr %val_size
  %t14 = call i32 @chain_node_value_offset(i32 %t12, i32 %t13)
  %t15 = call ptr @byte_offset(ptr %t11, i32 %t14)
  %value_ptr.slot16 = alloca ptr
  store ptr %t15, ptr %value_ptr.slot16
  %t17 = load ptr, ptr %value_ptr.slot16
  %t18 = call i32 @load_at$s.i32(ptr %t17, i32 0)
  %value.slot19 = alloca i32
  store i32 %t18, ptr %value.slot19
  %t20 = load ptr, ptr %value_ptr.slot16
  %t21 = load i32, ptr %value.slot19
  %t22 = call i32 @drop_witness$s.i32(ptr %t20, i32 0, i32 %t21)
  %drop_value.slot23 = alloca i32
  store i32 %t22, ptr %drop_value.slot23
  %t24 = load ptr, ptr %node
  %t25 = call i32 @release_bytes(ptr %t24)
  %t26 = load i1, ptr %key.owned6
  br i1 %t26, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t27 = load ptr, ptr %key.slot6
  call void @__noria.rt.drop_str(ptr %t27)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t25
}

define i32 @chain_drop_entry$s.str$s.str(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %key_ptr.slot3 = alloca ptr
  store ptr %t2, ptr %key_ptr.slot3
  %t4 = load ptr, ptr %key_ptr.slot3
  %t5 = call ptr @load_at$s.str(ptr %t4, i32 0)
  %key.slot6 = alloca ptr
  %key.owned6 = alloca i1
  store ptr %t5, ptr %key.slot6
  store i1 true, ptr %key.owned6
  %t7 = load ptr, ptr %key_ptr.slot3
  %t8 = load ptr, ptr %key.slot6
  %t9 = call i32 @drop_witness$s.str(ptr %t7, i32 0, ptr %t8)
  %drop_key.slot10 = alloca i32
  store i32 %t9, ptr %drop_key.slot10
  %t11 = load ptr, ptr %node
  %t12 = load i32, ptr %key_size
  %t13 = load i32, ptr %val_size
  %t14 = call i32 @chain_node_value_offset(i32 %t12, i32 %t13)
  %t15 = call ptr @byte_offset(ptr %t11, i32 %t14)
  %value_ptr.slot16 = alloca ptr
  store ptr %t15, ptr %value_ptr.slot16
  %t17 = load ptr, ptr %value_ptr.slot16
  %t18 = call ptr @load_at$s.str(ptr %t17, i32 0)
  %value.slot19 = alloca ptr
  %value.owned19 = alloca i1
  store ptr %t18, ptr %value.slot19
  store i1 true, ptr %value.owned19
  %t20 = load ptr, ptr %value_ptr.slot16
  %t21 = load ptr, ptr %value.slot19
  %t22 = call i32 @drop_witness$s.str(ptr %t20, i32 0, ptr %t21)
  %drop_value.slot23 = alloca i32
  store i32 %t22, ptr %drop_value.slot23
  %t24 = load ptr, ptr %node
  %t25 = call i32 @release_bytes(ptr %t24)
  %t26 = load i1, ptr %value.owned19
  br i1 %t26, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t27 = load ptr, ptr %value.slot19
  call void @__noria.rt.drop_str(ptr %t27)
  br label %drop.local.end0
drop.local.end0:
  %t28 = load i1, ptr %key.owned6
  br i1 %t28, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t29 = load ptr, ptr %key.slot6
  call void @__noria.rt.drop_str(ptr %t29)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t25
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

