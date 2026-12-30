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

%dictionary$s.i32$s.bool$tag.flat_map = type { ptr }
%dictionary$s.i32$s.f64$tag.flat_map = type { ptr }
%dictionary$s.i32$s.i32$tag.flat_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [1 x i8] } { i32 -1, [1 x i8] c"\00" }
@.str.1 = private unnamed_addr constant { i32, [2 x i8] } { i32 -1, [2 x i8] c".\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.12 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.13 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.14 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.15 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.16 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.17 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_remove: key not found\0A\00" }
@.str.18 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.19 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.20 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.21 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.22 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.23 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.24 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.25 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.26 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.27 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.28 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.29 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.30 = private unnamed_addr constant { i32, [34 x i8] } { i32 -1, [34 x i8] c"dictionary_insert: flat_map full\0A\00" }
@.str.31 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.32 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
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
  %t0 = call %dictionary$s.i32$s.i32$tag.flat_map @dictionary_new$s.i32$s.i32$tag.flat_map(i32 0, i32 0)
  %di.slot1 = alloca %dictionary$s.i32$s.i32$tag.flat_map
  %di.owned1 = alloca i1
  store %dictionary$s.i32$s.i32$tag.flat_map %t0, ptr %di.slot1
  store i1 true, ptr %di.owned1
  %t2 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %di.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t2, i32 1, i32 10)
  %t3 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %di.slot1
  call void @dictionary_insert$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t3, i32 2, i32 20)
  %t4 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %di.slot1
  %t5 = call i32 @dictionary_remove$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t4, i32 1)
  %ri.slot6 = alloca i32
  store i32 %t5, ptr %ri.slot6
  %t7 = call %dictionary$s.i32$s.f64$tag.flat_map @dictionary_new$s.i32$s.f64$tag.flat_map(i32 0, double 0.0)
  %df.slot8 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  %df.owned8 = alloca i1
  store %dictionary$s.i32$s.f64$tag.flat_map %t7, ptr %df.slot8
  store i1 true, ptr %df.owned8
  %t9 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %df.slot8
  call void @dictionary_insert$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t9, i32 1, double 1.5)
  %t10 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %df.slot8
  %t11 = call double @dictionary_remove$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t10, i32 1)
  %rf.slot12 = alloca double
  store double %t11, ptr %rf.slot12
  %t13 = call %dictionary$s.i32$s.bool$tag.flat_map @dictionary_new$s.i32$s.bool$tag.flat_map(i32 0, i1 false)
  %db.slot14 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  %db.owned14 = alloca i1
  store %dictionary$s.i32$s.bool$tag.flat_map %t13, ptr %db.slot14
  store i1 true, ptr %db.owned14
  %t15 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %db.slot14
  call void @dictionary_insert$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t15, i32 1, i1 true)
  %t16 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %db.slot14
  %t17 = call i1 @dictionary_remove$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t16, i32 1)
  %rb.slot18 = alloca i1
  store i1 %t17, ptr %rb.slot18
  %t19 = load i32, ptr %ri.slot6
  %t20 = icmp ne i32 %t19, 10
  br i1 %t20, label %or.short1, label %or.rhs1
or.short1:
  br label %or.end1
or.rhs1:
  %t21 = load double, ptr %rf.slot12
  %t22 = fcmp une double %t21, 1.5
  br label %or.rhs.join1
or.rhs.join1:
  br label %or.end1
or.end1:
  %t23 = phi i1 [ true, %or.short1 ], [ %t22, %or.rhs.join1 ]
  br i1 %t23, label %or.short2, label %or.rhs2
or.short2:
  br label %or.end2
or.rhs2:
  %t24 = load i1, ptr %rb.slot18
  %t25 = xor i1 %t24, true
  br label %or.rhs.join2
or.rhs.join2:
  br label %or.end2
or.end2:
  %t26 = phi i1 [ true, %or.short2 ], [ %t25, %or.rhs.join2 ]
  br i1 %t26, label %if.then0, label %if.else0
if.then0:
  %t27 = load i1, ptr %db.owned14
  br i1 %t27, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t28 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %db.slot14
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t28)
  br label %drop.local.end3
drop.local.end3:
  %t29 = load i1, ptr %df.owned8
  br i1 %t29, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t30 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %df.slot8
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t30)
  br label %drop.local.end4
drop.local.end4:
  %t31 = load i1, ptr %di.owned1
  br i1 %t31, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t32 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %di.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t32)
  br label %drop.local.end5
drop.local.end5:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t33 = load i1, ptr %db.owned14
  br i1 %t33, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t34 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %db.slot14
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t34)
  br label %drop.local.end6
drop.local.end6:
  %t35 = load i1, ptr %df.owned8
  br i1 %t35, label %drop.local.body7, label %drop.local.end7
drop.local.body7:
  %t36 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %df.slot8
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t36)
  br label %drop.local.end7
drop.local.end7:
  %t37 = load i1, ptr %di.owned1
  br i1 %t37, label %drop.local.body8, label %drop.local.end8
drop.local.body8:
  %t38 = load %dictionary$s.i32$s.i32$tag.flat_map, ptr %di.slot1
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.flat_map(%dictionary$s.i32$s.i32$tag.flat_map %t38)
  br label %drop.local.end8
drop.local.end8:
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.4, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.5, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.6, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.7, i32 0, i32 1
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
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.8, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
integer.divisor.ok2:
  %t34 = icmp eq i32 %t29, -2147483648
  %t35 = icmp eq i32 %t30, -1
  %t36 = and i1 %t34, %t35
  %t37 = xor i1 %t36, true
  br i1 %t37, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t38 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.9, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.11, i32 0, i32 1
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

define %dictionary$s.i32$s.bool$tag.flat_map @__noria_dictionary_clone$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t62 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %t62
  %result.slot66 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  %result.owned66 = alloca i1
  store %dictionary$s.i32$s.bool$tag.flat_map %t65, ptr %result.slot66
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
  %t87 = call i1 @slot_value$s.bool(ptr %t84, i32 %t85, i32 %t86)
  %value.slot88 = alloca i1
  store i1 %t87, ptr %value.slot88
  %t89 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %result.slot66
  %t90 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t89, ptr %t90
  %t91 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t90, i32 0, i32 0
  %t92 = load ptr, ptr %t91
  %t93 = load i32, ptr %key.slot83
  %t94 = load i1, ptr %value.slot88
  %t95 = call i1 @flat_map_insert_slot$s.i32$s.bool(ptr %t92, i32 %t93, i1 %t94)
  %had_key.slot96 = alloca i1
  store i1 %t95, ptr %had_key.slot96
  %t97 = load i1, ptr %had_key.slot96
  %t98 = xor i1 %t97, true
  br i1 %t98, label %if.then2, label %if.else2
if.then2:
  %t99 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %result.slot66
  %t100 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = call i32 @load_i32_at(ptr %t102, i32 0)
  %cur_len.slot104 = alloca i32
  store i32 %t103, ptr %cur_len.slot104
  %t105 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %result.slot66
  %t106 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t105, ptr %t106
  %t107 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t106, i32 0, i32 0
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
  %t115 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %result.slot66
  %t116 = load i1, ptr %result.owned66
  %return.result3 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  br i1 %t116, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %result.owned66
  store %dictionary$s.i32$s.bool$tag.flat_map %t115, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t117 = call %dictionary$s.i32$s.bool$tag.flat_map @__noria_dictionary_clone$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t115)
  store %dictionary$s.i32$s.bool$tag.flat_map %t117, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t118 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %return.result3
  %t119 = load i1, ptr %result.owned66
  br i1 %t119, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t120 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %result.slot66
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t120)
  br label %drop.local.end4
drop.local.end4:
  %t121 = load i1, ptr %d.owned
  br i1 %t121, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t122 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t122)
  br label %drop.local.end5
drop.local.end5:
  ret %dictionary$s.i32$s.bool$tag.flat_map %t118
}

define %dictionary$s.i32$s.f64$tag.flat_map @__noria_dictionary_clone$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t62 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  %t63 = load ptr, ptr %header.slot29
  %t64 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t62, i32 0, i32 0
  store ptr %t63, ptr %t64
  %t65 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %t62
  %result.slot66 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  %result.owned66 = alloca i1
  store %dictionary$s.i32$s.f64$tag.flat_map %t65, ptr %result.slot66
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
  %t87 = call double @slot_value$s.f64(ptr %t84, i32 %t85, i32 %t86)
  %value.slot88 = alloca double
  store double %t87, ptr %value.slot88
  %t89 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %result.slot66
  %t90 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t89, ptr %t90
  %t91 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t90, i32 0, i32 0
  %t92 = load ptr, ptr %t91
  %t93 = load i32, ptr %key.slot83
  %t94 = load double, ptr %value.slot88
  %t95 = call i1 @flat_map_insert_slot$s.i32$s.f64(ptr %t92, i32 %t93, double %t94)
  %had_key.slot96 = alloca i1
  store i1 %t95, ptr %had_key.slot96
  %t97 = load i1, ptr %had_key.slot96
  %t98 = xor i1 %t97, true
  br i1 %t98, label %if.then2, label %if.else2
if.then2:
  %t99 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %result.slot66
  %t100 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t99, ptr %t100
  %t101 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t100, i32 0, i32 0
  %t102 = load ptr, ptr %t101
  %t103 = call i32 @load_i32_at(ptr %t102, i32 0)
  %cur_len.slot104 = alloca i32
  store i32 %t103, ptr %cur_len.slot104
  %t105 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %result.slot66
  %t106 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t105, ptr %t106
  %t107 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t106, i32 0, i32 0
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
  %t115 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %result.slot66
  %t116 = load i1, ptr %result.owned66
  %return.result3 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  br i1 %t116, label %return.move3, label %return.clone3
return.move3:
  store i1 false, ptr %result.owned66
  store %dictionary$s.i32$s.f64$tag.flat_map %t115, ptr %return.result3
  br label %return.ready3
return.clone3:
  %t117 = call %dictionary$s.i32$s.f64$tag.flat_map @__noria_dictionary_clone$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t115)
  store %dictionary$s.i32$s.f64$tag.flat_map %t117, ptr %return.result3
  br label %return.ready3
return.ready3:
  %t118 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %return.result3
  %t119 = load i1, ptr %result.owned66
  br i1 %t119, label %drop.local.body4, label %drop.local.end4
drop.local.body4:
  %t120 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %result.slot66
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t120)
  br label %drop.local.end4
drop.local.end4:
  %t121 = load i1, ptr %d.owned
  br i1 %t121, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t122 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t122)
  br label %drop.local.end5
drop.local.end5:
  ret %dictionary$s.i32$s.f64$tag.flat_map %t118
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

define void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t33 = call i32 @flat_map_drop_table$s.i32$s.bool(ptr %t28, i32 %t29, i32 %t30, i32 %t31, i32 %t32)
  %drop_table.slot34 = alloca i32
  store i32 %t33, ptr %drop_table.slot34
  %t35 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t36 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t35, ptr %t36
  %t37 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t36, i32 0, i32 0
  %t38 = load ptr, ptr %t37
  %t39 = call i32 @release_bytes(ptr %t38)
  %free_header.slot40 = alloca i32
  store i32 %t39, ptr %free_header.slot40
  %t41 = load i1, ptr %d.owned
  br i1 %t41, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t42 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t42)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %key_size.slot5 = alloca i32
  store i32 %t4, ptr %key_size.slot5
  %t6 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @load_i32_at(ptr %t9, i32 2)
  %val_size.slot11 = alloca i32
  store i32 %t10, ptr %val_size.slot11
  %t12 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = call i32 @load_i32_at(ptr %t15, i32 3)
  %cap.slot17 = alloca i32
  store i32 %t16, ptr %cap.slot17
  %t18 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t19, i32 0, i32 0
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
  %t33 = call i32 @flat_map_drop_table$s.i32$s.f64(ptr %t28, i32 %t29, i32 %t30, i32 %t31, i32 %t32)
  %drop_table.slot34 = alloca i32
  store i32 %t33, ptr %drop_table.slot34
  %t35 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t36 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t35, ptr %t36
  %t37 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t36, i32 0, i32 0
  %t38 = load ptr, ptr %t37
  %t39 = call i32 @release_bytes(ptr %t38)
  %free_header.slot40 = alloca i32
  store i32 %t39, ptr %free_header.slot40
  %t41 = load i1, ptr %d.owned
  br i1 %t41, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t42 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t42)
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

define void @dictionary_insert$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %d.param, i32 %key.param, i1 %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load i1, ptr %value
  %t6 = call i1 @flat_map_insert_slot$s.i32$s.bool(ptr %t3, i32 %t4, i1 %t5)
  %had_key.slot7 = alloca i1
  store i1 %t6, ptr %had_key.slot7
  %t8 = load i1, ptr %had_key.slot7
  %t9 = xor i1 %t8, true
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t11 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t10, ptr %t11
  %t12 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t11, i32 0, i32 0
  %t13 = load ptr, ptr %t12
  %t14 = call i32 @load_i32_at(ptr %t13, i32 0)
  %len.slot15 = alloca i32
  store i32 %t14, ptr %len.slot15
  %t16 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t17 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t16, ptr %t17
  %t18 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t17, i32 0, i32 0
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
  %t25 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t25)
  br label %drop.local.end1
drop.local.end1:
  ret void
}

define void @dictionary_insert$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %d.param, i32 %key.param, double %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load double, ptr %value
  %t6 = call i1 @flat_map_insert_slot$s.i32$s.f64(ptr %t3, i32 %t4, double %t5)
  %had_key.slot7 = alloca i1
  store i1 %t6, ptr %had_key.slot7
  %t8 = load i1, ptr %had_key.slot7
  %t9 = xor i1 %t8, true
  br i1 %t9, label %if.then0, label %if.else0
if.then0:
  %t10 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t11 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t10, ptr %t11
  %t12 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t11, i32 0, i32 0
  %t13 = load ptr, ptr %t12
  %t14 = call i32 @load_i32_at(ptr %t13, i32 0)
  %len.slot15 = alloca i32
  store i32 %t14, ptr %len.slot15
  %t16 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t17 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t16, ptr %t17
  %t18 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t17, i32 0, i32 0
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
  %t25 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t25)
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

define %dictionary$s.i32$s.bool$tag.flat_map @dictionary_new$s.i32$s.bool$tag.flat_map(i32 %ksample.param, i1 %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample = alloca i1
  store i1 %vsample.param, ptr %vsample
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load i32, ptr %ksample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = load i1, ptr %vsample
  %t6 = call i32 @type_size$s.bool(i1 %t5)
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
  %t44 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  %t45 = load ptr, ptr %header.slot1
  %t46 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t44, i32 0, i32 0
  store ptr %t45, ptr %t46
  %t47 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %t44
  ret %dictionary$s.i32$s.bool$tag.flat_map %t47
}

define %dictionary$s.i32$s.f64$tag.flat_map @dictionary_new$s.i32$s.f64$tag.flat_map(i32 %ksample.param, double %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample = alloca double
  store double %vsample.param, ptr %vsample
  %t0 = call ptr @alloc_bytes(i32 32)
  %header.slot1 = alloca ptr
  store ptr %t0, ptr %header.slot1
  %t2 = load i32, ptr %ksample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %k_size.slot4 = alloca i32
  store i32 %t3, ptr %k_size.slot4
  %t5 = load double, ptr %vsample
  %t6 = call i32 @type_size$s.f64(double %t5)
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
  %t44 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  %t45 = load ptr, ptr %header.slot1
  %t46 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t44, i32 0, i32 0
  store ptr %t45, ptr %t46
  %t47 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %t44
  ret %dictionary$s.i32$s.f64$tag.flat_map %t47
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

define i1 @dictionary_remove$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.bool$tag.flat_map
  store %dictionary$s.i32$s.bool$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.bool$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = call i1 @flat_map_remove$s.i32$s.bool(ptr %t3, i32 %t4)
  %t6 = load i1, ptr %d.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load %dictionary$s.i32$s.bool$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.bool$tag.flat_map(%dictionary$s.i32$s.bool$tag.flat_map %t7)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t5
}

define double @dictionary_remove$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.f64$tag.flat_map
  store %dictionary$s.i32$s.f64$tag.flat_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.f64$tag.flat_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = call double @flat_map_remove$s.i32$s.f64(ptr %t3, i32 %t4)
  %t6 = load i1, ptr %d.owned
  br i1 %t6, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t7 = load %dictionary$s.i32$s.f64$tag.flat_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.f64$tag.flat_map(%dictionary$s.i32$s.f64$tag.flat_map %t7)
  br label %drop.local.end0
drop.local.end0:
  ret double %t5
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

define i32 @flat_map_drop_table$s.i32$s.bool(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %val_size.param, i32 %stride.param) {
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
  %t30 = call i1 @slot_value$s.bool(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca i1
  store i1 %t30, ptr %value.slot31
  %t32 = load ptr, ptr %slot.slot8
  %t33 = load i32, ptr %key_size
  %t34 = load i32, ptr %val_size
  %t35 = call i32 @slot_value_offset(i32 %t33, i32 %t34)
  %t36 = call ptr @byte_offset(ptr %t32, i32 %t35)
  %val_ptr.slot37 = alloca ptr
  store ptr %t36, ptr %val_ptr.slot37
  %t38 = load ptr, ptr %val_ptr.slot37
  %t39 = load i1, ptr %value.slot31
  %t40 = call i32 @drop_witness$s.bool(ptr %t38, i32 0, i1 %t39)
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

define i32 @flat_map_drop_table$s.i32$s.f64(ptr %table.param, i32 %cap.param, i32 %key_size.param, i32 %val_size.param, i32 %stride.param) {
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
  %t30 = call double @slot_value$s.f64(ptr %t27, i32 %t28, i32 %t29)
  %value.slot31 = alloca double
  store double %t30, ptr %value.slot31
  %t32 = load ptr, ptr %slot.slot8
  %t33 = load i32, ptr %key_size
  %t34 = load i32, ptr %val_size
  %t35 = call i32 @slot_value_offset(i32 %t33, i32 %t34)
  %t36 = call ptr @byte_offset(ptr %t32, i32 %t35)
  %val_ptr.slot37 = alloca ptr
  store ptr %t36, ptr %val_ptr.slot37
  %t38 = load ptr, ptr %val_ptr.slot37
  %t39 = load double, ptr %value.slot31
  %t40 = call i32 @drop_witness$s.f64(ptr %t38, i32 0, double %t39)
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

define i1 @flat_map_insert_slot$s.i32$s.bool(ptr %header.param, i32 %key.param, i1 %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i1
  store i1 %value.param, ptr %value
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
  %t11 = call i32 @flat_map_maybe_grow$s.i32$s.bool(ptr %t10)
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
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.12, i32 0, i32 1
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
  %t53 = call i1 @slot_value$s.bool(ptr %t50, i32 %t51, i32 %t52)
  %old_value.slot54 = alloca i1
  store i1 %t53, ptr %old_value.slot54
  %t55 = load ptr, ptr %slot.slot25
  %t56 = load i32, ptr %key_size.slot2
  %t57 = load i32, ptr %val_size.slot5
  %t58 = call i32 @slot_value_offset(i32 %t56, i32 %t57)
  %t59 = call ptr @byte_offset(ptr %t55, i32 %t58)
  %val_ptr.slot60 = alloca ptr
  store ptr %t59, ptr %val_ptr.slot60
  %t61 = load ptr, ptr %val_ptr.slot60
  %t62 = load i1, ptr %old_value.slot54
  %t63 = call i32 @drop_witness$s.bool(ptr %t61, i32 0, i1 %t62)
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
  %t77 = load i1, ptr %value
  %t78 = call i32 @set_slot_value$s.bool(ptr %t74, i32 %t75, i32 %t76, i1 %t77)
  %sv.slot79 = alloca i32
  store i32 %t78, ptr %sv.slot79
  %t80 = load i1, ptr %had_key.slot36
  ret i1 %t80
}

define i1 @flat_map_insert_slot$s.i32$s.f64(ptr %header.param, i32 %key.param, double %value.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca double
  store double %value.param, ptr %value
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
  %t11 = call i32 @flat_map_maybe_grow$s.i32$s.f64(ptr %t10)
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
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.13, i32 0, i32 1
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
  %t53 = call double @slot_value$s.f64(ptr %t50, i32 %t51, i32 %t52)
  %old_value.slot54 = alloca double
  store double %t53, ptr %old_value.slot54
  %t55 = load ptr, ptr %slot.slot25
  %t56 = load i32, ptr %key_size.slot2
  %t57 = load i32, ptr %val_size.slot5
  %t58 = call i32 @slot_value_offset(i32 %t56, i32 %t57)
  %t59 = call ptr @byte_offset(ptr %t55, i32 %t58)
  %val_ptr.slot60 = alloca ptr
  store ptr %t59, ptr %val_ptr.slot60
  %t61 = load ptr, ptr %val_ptr.slot60
  %t62 = load double, ptr %old_value.slot54
  %t63 = call i32 @drop_witness$s.f64(ptr %t61, i32 0, double %t62)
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
  %t77 = load double, ptr %value
  %t78 = call i32 @set_slot_value$s.f64(ptr %t74, i32 %t75, i32 %t76, double %t77)
  %sv.slot79 = alloca i32
  store i32 %t78, ptr %sv.slot79
  %t80 = load i1, ptr %had_key.slot36
  ret i1 %t80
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
  %t29 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.14, i32 0, i32 1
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

define i1 @flat_map_remove$s.i32$s.bool(ptr %header.param, i32 %key.param) {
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.15, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t14 = load ptr, ptr %slot.slot9
  %t15 = load i32, ptr %key_size.slot2
  %t16 = load i32, ptr %val_size.slot5
  %t17 = call i1 @slot_value$s.bool(ptr %t14, i32 %t15, i32 %t16)
  %value.slot18 = alloca i1
  store i1 %t17, ptr %value.slot18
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
  %t38 = load i1, ptr %value.slot18
  %t39 = call i32 @drop_witness$s.bool(ptr %t37, i32 0, i1 %t38)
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
  %t53 = load i1, ptr %value.slot18
  ret i1 %t53
}

define double @flat_map_remove$s.i32$s.f64(ptr %header.param, i32 %key.param) {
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.16, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t13)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t14 = load ptr, ptr %slot.slot9
  %t15 = load i32, ptr %key_size.slot2
  %t16 = load i32, ptr %val_size.slot5
  %t17 = call double @slot_value$s.f64(ptr %t14, i32 %t15, i32 %t16)
  %value.slot18 = alloca double
  store double %t17, ptr %value.slot18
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
  %t38 = load double, ptr %value.slot18
  %t39 = call i32 @drop_witness$s.f64(ptr %t37, i32 0, double %t38)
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
  %t53 = load double, ptr %value.slot18
  ret double %t53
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
  %t13 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.17, i32 0, i32 1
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

define i1 @slot_value$s.bool(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t5 = call i1 @load_at$s.bool(ptr %t4, i32 0)
  ret i1 %t5
}

define double @slot_value$s.f64(ptr %slot.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t5 = call double @load_at$s.f64(ptr %t4, i32 0)
  ret double %t5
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

define i32 @type_size$s.bool(i1 %sample.param) {
entry:
  %sample = alloca i1
  store i1 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.bool()
  ret i32 %t0
}

define i32 @type_size$s.f64(double %sample.param) {
entry:
  %sample = alloca double
  store double %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.f64()
  ret i32 %t0
}

define i32 @type_size$s.i32(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.i32()
  ret i32 %t0
}

define i32 @drop_witness$s.bool(ptr %p.param, i32 %index.param, i1 %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness = alloca i1
  store i1 %witness.param, ptr %witness
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.bool(ptr %t0, i32 %t1)
  ret i32 %t2
}

define i32 @drop_witness$s.f64(ptr %p.param, i32 %index.param, double %witness.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %witness = alloca double
  store double %witness.param, ptr %witness
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = call i32 @drop_at$s.f64(ptr %t0, i32 %t1)
  ret i32 %t2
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
  %t16 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.18, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.divisor.ok1:
  %t17 = icmp eq i32 %t12, -2147483648
  %t18 = icmp eq i32 %t13, -1
  %t19 = and i1 %t17, %t18
  %t20 = xor i1 %t19, true
  br i1 %t20, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t21 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.19, i32 0, i32 1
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

define i32 @flat_map_maybe_grow$s.i32$s.bool(ptr %header.param) {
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
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.20, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.21, i32 0, i32 1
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
  %t25 = call i32 @flat_map_rehash$s.i32$s.bool(ptr %t23, i32 %t24)
  %grow.slot26 = alloca i32
  store i32 %t25, ptr %grow.slot26
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  ret i32 0
}

define i32 @flat_map_maybe_grow$s.i32$s.f64(ptr %header.param) {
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
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.22, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.23, i32 0, i32 1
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
  %t25 = call i32 @flat_map_rehash$s.i32$s.f64(ptr %t23, i32 %t24)
  %grow.slot26 = alloca i32
  store i32 %t25, ptr %grow.slot26
  br label %if.end2
if.else2:
  br label %if.end2
if.end2:
  ret i32 0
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
  %t10 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.24, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t10)
  unreachable
integer.divisor.ok0:
  %t11 = icmp eq i32 %t7, -2147483648
  %t12 = icmp eq i32 4, -1
  %t13 = and i1 %t11, %t12
  %t14 = xor i1 %t13, true
  br i1 %t14, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t15 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.25, i32 0, i32 1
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

define i1 @load_at$s.bool(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 1
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load i8, ptr %t3
  %t5 = icmp ne i8 %t4, 0
  ret i1 %t5
}

define double @load_at$s.f64(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  %t4 = load double, ptr %t3
  ret double %t4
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

define i32 @set_slot_value$s.bool(ptr %slot.param, i32 %key_size.param, i32 %val_size.param, i1 %value.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load i1, ptr %value
  %t6 = call i32 @store_at$s.bool(ptr %t4, i32 0, i1 %t5)
  ret i32 %t6
}

define i32 @set_slot_value$s.f64(ptr %slot.param, i32 %key_size.param, i32 %val_size.param, double %value.param) {
entry:
  %slot = alloca ptr
  store ptr %slot.param, ptr %slot
  %key_size = alloca i32
  store i32 %key_size.param, ptr %key_size
  %val_size = alloca i32
  store i32 %val_size.param, ptr %val_size
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load ptr, ptr %slot
  %t1 = load i32, ptr %key_size
  %t2 = load i32, ptr %val_size
  %t3 = call i32 @slot_value_offset(i32 %t1, i32 %t2)
  %t4 = call ptr @byte_offset(ptr %t0, i32 %t3)
  %t5 = load double, ptr %value
  %t6 = call i32 @store_at$s.f64(ptr %t4, i32 0, double %t5)
  ret i32 %t6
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

define i32 @size_of$s.bool() {
entry:
  %t0 = add i32 0, 1
  ret i32 %t0
}

define i32 @size_of$s.f64() {
entry:
  %t0 = add i32 0, 8
  ret i32 %t0
}

define i32 @size_of$s.i32() {
entry:
  %t0 = add i32 0, 4
  ret i32 %t0
}

define i32 @drop_at$s.bool(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 1
  %t3 = getelementptr i8, ptr %t0, i32 %t2
  ret i32 0
}

define i32 @drop_at$s.f64(ptr %p.param, i32 %index.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = mul i32 %t1, 8
  %t3 = getelementptr i8, ptr %t0, i32 %t2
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
  %t14 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.26, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t14)
  unreachable
integer.divisor.ok1:
  %t15 = icmp eq i32 %t10, -2147483648
  %t16 = icmp eq i32 %t11, -1
  %t17 = and i1 %t15, %t16
  %t18 = xor i1 %t17, true
  br i1 %t18, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t19 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.27, i32 0, i32 1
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

define i32 @flat_map_rehash$s.i32$s.bool(ptr %header.param, i32 %new_cap.param) {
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
  %t50 = call i1 @slot_value$s.bool(ptr %t47, i32 %t48, i32 %t49)
  %value.slot51 = alloca i1
  store i1 %t50, ptr %value.slot51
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
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.28, i32 0, i32 1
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
  %t75 = load i1, ptr %value.slot51
  %t76 = call i32 @set_slot_value$s.bool(ptr %t72, i32 %t73, i32 %t74, i1 %t75)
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
  %t85 = call i32 @flat_map_drop_table$s.i32$s.bool(ptr %t80, i32 %t81, i32 %t82, i32 %t83, i32 %t84)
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

define i32 @flat_map_rehash$s.i32$s.f64(ptr %header.param, i32 %new_cap.param) {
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
  %t50 = call double @slot_value$s.f64(ptr %t47, i32 %t48, i32 %t49)
  %value.slot51 = alloca double
  store double %t50, ptr %value.slot51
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
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.29, i32 0, i32 1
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
  %t75 = load double, ptr %value.slot51
  %t76 = call i32 @set_slot_value$s.f64(ptr %t72, i32 %t73, i32 %t74, double %t75)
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
  %t85 = call i32 @flat_map_drop_table$s.i32$s.f64(ptr %t80, i32 %t81, i32 %t82, i32 %t83, i32 %t84)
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
  %t62 = getelementptr inbounds { i32, [34 x i8] }, ptr @.str.30, i32 0, i32 1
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
  %t11 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.31, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t11)
  unreachable
integer.divisor.ok1:
  %t12 = icmp eq i32 %t7, -2147483648
  %t13 = icmp eq i32 %t8, -1
  %t14 = and i1 %t12, %t13
  %t15 = xor i1 %t14, true
  br i1 %t15, label %integer.overflow.ok2, label %integer.overflow.fail2
integer.overflow.fail2:
  %t16 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.32, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t16)
  unreachable
integer.overflow.ok2:
  %t9 = srem i32 %t7, %t8
  ret i32 %t9
}

define i32 @store_at$s.bool(ptr %p.param, i32 %index.param, i1 %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca i1
  store i1 %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load i1, ptr %value
  %t3 = mul i32 %t1, 1
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  %t5 = zext i1 %t2 to i8
  store i8 %t5, ptr %t4
  ret i32 0
}

define i32 @store_at$s.f64(ptr %p.param, i32 %index.param, double %value.param) {
entry:
  %p = alloca ptr
  store ptr %p.param, ptr %p
  %index = alloca i32
  store i32 %index.param, ptr %index
  %value = alloca double
  store double %value.param, ptr %value
  %t0 = load ptr, ptr %p
  %t1 = load i32, ptr %index
  %t2 = load double, ptr %value
  %t3 = mul i32 %t1, 8
  %t4 = getelementptr i8, ptr %t0, i32 %t3
  store double %t2, ptr %t4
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

define i32 @hash_of$s.i32(i32 %key.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load i32, ptr %key
  %t2 = mul i32 %t0, 2654435761
  %t3 = and i32 %t2, 2147483647
  ret i32 %t3
}

