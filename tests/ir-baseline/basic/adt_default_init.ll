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

%dictionary$s.i32$s.i32$tag.chain_map = type { ptr }
%sequence$s.i32$tag.arr = type { ptr }
%set$s.i32$tag.chain_map = type { ptr }
@.str.0 = private unnamed_addr constant { i32, [26 x i8] } { i32 -1, [26 x i8] c"integer division by zero\0A\00" }
@.str.1 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer division overflow\0A\00" }
@.str.2 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.3 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.4 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.5 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.6 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.7 = private unnamed_addr constant { i32, [27 x i8] } { i32 -1, [27 x i8] c"integer remainder by zero\0A\00" }
@.str.8 = private unnamed_addr constant { i32, [28 x i8] } { i32 -1, [28 x i8] c"integer remainder overflow\0A\00" }
@.str.9 = private unnamed_addr constant { i32, [19 x i8] } { i32 -1, [19 x i8] c"allocation failed\0A\00" }
@.str.10 = private unnamed_addr constant { i32, [31 x i8] } { i32 -1, [31 x i8] c"dictionary_get: key not found\0A\00" }
@.str.11 = private unnamed_addr constant { i32, [35 x i8] } { i32 -1, [35 x i8] c"sequence_get: index out of bounds\0A\00" }
define i32 @main() {
entry:
  %numbers.slot0 = alloca %sequence$s.i32$tag.arr
  %numbers.owned0 = alloca i1
  %t1 = call %sequence$s.i32$tag.arr @__noria_sequence_new$s.i32$tag.arr(i32 0)
  store %sequence$s.i32$tag.arr %t1, ptr %numbers.slot0
  store i1 true, ptr %numbers.owned0
  %t2 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  %t3 = call i32 @sequence_len$s.i32$tag.arr(%sequence$s.i32$tag.arr %t2)
  %t4 = icmp ne i32 %t3, 0
  br i1 %t4, label %if.then0, label %if.else0
if.then0:
  %t5 = load i1, ptr %numbers.owned0
  br i1 %t5, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t6 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t6)
  br label %drop.local.end1
drop.local.end1:
  ret i32 1
if.else0:
  br label %if.end0
if.end0:
  %t7 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @sequence_push$s.i32$tag.arr(%sequence$s.i32$tag.arr %t7, i32 42)
  %t8 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  %t9 = call i32 @__noria_sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %t8, i32 0)
  %t10 = icmp ne i32 %t9, 42
  br i1 %t10, label %if.then2, label %if.else2
if.then2:
  %t11 = load i1, ptr %numbers.owned0
  br i1 %t11, label %drop.local.body3, label %drop.local.end3
drop.local.body3:
  %t12 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t12)
  br label %drop.local.end3
drop.local.end3:
  ret i32 2
if.else2:
  br label %if.end2
if.end2:
  %seen.slot13 = alloca %set$s.i32$tag.chain_map
  %seen.owned13 = alloca i1
  %t14 = call %set$s.i32$tag.chain_map @__noria_set_new$s.i32$tag.chain_map(i32 0)
  store %set$s.i32$tag.chain_map %t14, ptr %seen.slot13
  store i1 true, ptr %seen.owned13
  %t15 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  %t16 = call i32 @set_len$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t15)
  %t17 = icmp ne i32 %t16, 0
  br i1 %t17, label %if.then4, label %if.else4
if.then4:
  %t18 = load i1, ptr %seen.owned13
  br i1 %t18, label %drop.local.body5, label %drop.local.end5
drop.local.body5:
  %t19 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t19)
  br label %drop.local.end5
drop.local.end5:
  %t20 = load i1, ptr %numbers.owned0
  br i1 %t20, label %drop.local.body6, label %drop.local.end6
drop.local.body6:
  %t21 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t21)
  br label %drop.local.end6
drop.local.end6:
  ret i32 3
if.else4:
  br label %if.end4
if.end4:
  %t22 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @set_insert$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t22, i32 7)
  %t23 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  %t24 = call i1 @__noria_set_contains$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t23, i32 7)
  %t25 = xor i1 %t24, true
  br i1 %t25, label %or.short8, label %or.rhs8
or.short8:
  br label %or.end8
or.rhs8:
  %t26 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  %t27 = call i1 @set_contains$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t26, i32 7)
  %t28 = xor i1 %t27, true
  br label %or.rhs.join8
or.rhs.join8:
  br label %or.end8
or.end8:
  %t29 = phi i1 [ true, %or.short8 ], [ %t28, %or.rhs.join8 ]
  br i1 %t29, label %if.then7, label %if.else7
if.then7:
  %t30 = load i1, ptr %seen.owned13
  br i1 %t30, label %drop.local.body9, label %drop.local.end9
drop.local.body9:
  %t31 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t31)
  br label %drop.local.end9
drop.local.end9:
  %t32 = load i1, ptr %numbers.owned0
  br i1 %t32, label %drop.local.body10, label %drop.local.end10
drop.local.body10:
  %t33 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t33)
  br label %drop.local.end10
drop.local.end10:
  ret i32 4
if.else7:
  br label %if.end7
if.end7:
  %values.slot34 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  %values.owned34 = alloca i1
  %t35 = call %dictionary$s.i32$s.i32$tag.chain_map @__noria_dictionary_new$s.i32$s.i32$tag.chain_map(i32 0, i32 0)
  store %dictionary$s.i32$s.i32$tag.chain_map %t35, ptr %values.slot34
  store i1 true, ptr %values.owned34
  %t36 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  %t37 = call i32 @dictionary_len$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t36)
  %t38 = icmp ne i32 %t37, 0
  br i1 %t38, label %if.then11, label %if.else11
if.then11:
  %t39 = load i1, ptr %values.owned34
  br i1 %t39, label %drop.local.body12, label %drop.local.end12
drop.local.body12:
  %t40 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t40)
  br label %drop.local.end12
drop.local.end12:
  %t41 = load i1, ptr %seen.owned13
  br i1 %t41, label %drop.local.body13, label %drop.local.end13
drop.local.body13:
  %t42 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t42)
  br label %drop.local.end13
drop.local.end13:
  %t43 = load i1, ptr %numbers.owned0
  br i1 %t43, label %drop.local.body14, label %drop.local.end14
drop.local.body14:
  %t44 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t44)
  br label %drop.local.end14
drop.local.end14:
  ret i32 5
if.else11:
  br label %if.end11
if.end11:
  %t45 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  call void @__noria_dictionary_insert$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t45, i32 3, i32 9)
  %t46 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  %t47 = call i1 @__noria_dictionary_contains$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t46, i32 3)
  br i1 %t47, label %dictionary.index.present16, label %dictionary.index.missing16
dictionary.index.present16:
  br label %dictionary.index.ready16
dictionary.index.missing16:
  call void @__noria_dictionary_insert$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t46, i32 3, i32 0)
  br label %dictionary.index.ready16
dictionary.index.ready16:
  %t48 = call i32 @__noria_dictionary_get$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t46, i32 3)
  %t49 = icmp ne i32 %t48, 9
  br i1 %t49, label %if.then15, label %if.else15
if.then15:
  %t50 = load i1, ptr %values.owned34
  br i1 %t50, label %drop.local.body17, label %drop.local.end17
drop.local.body17:
  %t51 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t51)
  br label %drop.local.end17
drop.local.end17:
  %t52 = load i1, ptr %seen.owned13
  br i1 %t52, label %drop.local.body18, label %drop.local.end18
drop.local.body18:
  %t53 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t53)
  br label %drop.local.end18
drop.local.end18:
  %t54 = load i1, ptr %numbers.owned0
  br i1 %t54, label %drop.local.body19, label %drop.local.end19
drop.local.body19:
  %t55 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t55)
  br label %drop.local.end19
drop.local.end19:
  ret i32 6
if.else15:
  br label %if.end15
if.end15:
  %t56 = load i1, ptr %values.owned34
  br i1 %t56, label %drop.local.body20, label %drop.local.end20
drop.local.body20:
  %t57 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %values.slot34
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t57)
  br label %drop.local.end20
drop.local.end20:
  %t58 = load i1, ptr %seen.owned13
  br i1 %t58, label %drop.local.body21, label %drop.local.end21
drop.local.body21:
  %t59 = load %set$s.i32$tag.chain_map, ptr %seen.slot13
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t59)
  br label %drop.local.end21
drop.local.end21:
  %t60 = load i1, ptr %numbers.owned0
  br i1 %t60, label %drop.local.body22, label %drop.local.end22
drop.local.body22:
  %t61 = load %sequence$s.i32$tag.arr, ptr %numbers.slot0
  call void @__noria_sequence_drop$s.i32$tag.arr(%sequence$s.i32$tag.arr %t61)
  br label %drop.local.end22
drop.local.end22:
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
  %t7 = getelementptr inbounds { i32, [26 x i8] }, ptr @.str.0, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t3, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.1, i32 0, i32 1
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
  %t4 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.2, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.3, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.4, i32 0, i32 1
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
  %t33 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.5, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t33)
  unreachable
integer.divisor.ok2:
  %t34 = icmp eq i32 %t29, -2147483648
  %t35 = icmp eq i32 %t30, -1
  %t36 = and i1 %t34, %t35
  %t37 = xor i1 %t36, true
  br i1 %t37, label %integer.overflow.ok3, label %integer.overflow.fail3
integer.overflow.fail3:
  %t38 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.6, i32 0, i32 1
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
  %t7 = getelementptr inbounds { i32, [27 x i8] }, ptr @.str.7, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t7)
  unreachable
integer.divisor.ok0:
  %t8 = icmp eq i32 %t2, -2147483648
  %t9 = icmp eq i32 %t4, -1
  %t10 = and i1 %t8, %t9
  %t11 = xor i1 %t10, true
  br i1 %t11, label %integer.overflow.ok1, label %integer.overflow.fail1
integer.overflow.fail1:
  %t12 = getelementptr inbounds { i32, [28 x i8] }, ptr @.str.8, i32 0, i32 1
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
  %t5 = getelementptr inbounds { i32, [19 x i8] }, ptr @.str.9, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t5)
  unreachable
alloc.ok0:
  ret ptr %t3
}

define %dictionary$s.i32$s.i32$tag.chain_map @__noria_dictionary_clone$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %t5 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t6 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t5, ptr %t6
  %t7 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t6, i32 0, i32 0
  %t8 = load ptr, ptr %t7
  %t9 = call i32 @load_i32_at(ptr %t8, i32 2)
  %t10 = call ptr @chain_new_header(i32 %t4, i32 %t9)
  %header.slot11 = alloca ptr
  store ptr %t10, ptr %header.slot11
  %t12 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t13 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t12, ptr %t13
  %t14 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load ptr, ptr %header.slot11
  %t17 = call i32 @chain_copy_entries$s.i32$s.i32(ptr %t15, ptr %t16)
  %copy.slot18 = alloca i32
  store i32 %t17, ptr %copy.slot18
  %t19 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  %t20 = load ptr, ptr %header.slot11
  %t21 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t19, i32 0, i32 0
  store ptr %t20, ptr %t21
  %t22 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %t19
  %t23 = load i1, ptr %d.owned
  br i1 %t23, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t24 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t24)
  br label %drop.local.end0
drop.local.end0:
  ret %dictionary$s.i32$s.i32$tag.chain_map %t22
}

define i1 @__noria_dictionary_contains$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load i32, ptr %key
  %t6 = call i32 @chain_hash$s.i32(i32 %t5)
  %t7 = call ptr @chain_find_node$s.i32(ptr %t3, i32 %t4, i32 %t6)
  %t8 = call ptr @null_ptr()
  %t9 = call i1 @ptr_eq(ptr %t7, ptr %t8)
  %t10 = xor i1 %t9, true
  %t11 = load i1, ptr %d.owned
  br i1 %t11, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t12 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t12)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t10
}

define void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @chain_drop_entries$s.i32$s.i32(ptr %t3)
  %drop_entries.slot5 = alloca i32
  store i32 %t4, ptr %drop_entries.slot5
  %t6 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t7 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t6, ptr %t7
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @release_bytes(ptr %t9)
  %free_header.slot11 = alloca i32
  store i32 %t10, ptr %free_header.slot11
  %t12 = load i1, ptr %d.owned
  br i1 %t12, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t13 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t13)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define i32 @__noria_dictionary_get$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param, i32 %key.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load i32, ptr %key
  %t6 = call i32 @chain_hash$s.i32(i32 %t5)
  %t7 = call ptr @chain_find_node$s.i32(ptr %t3, i32 %t4, i32 %t6)
  %node.slot8 = alloca ptr
  store ptr %t7, ptr %node.slot8
  %t9 = load ptr, ptr %node.slot8
  %t10 = call ptr @null_ptr()
  %t11 = call i1 @ptr_eq(ptr %t9, ptr %t10)
  br i1 %t11, label %if.then0, label %if.else0
if.then0:
  %t12 = getelementptr inbounds { i32, [31 x i8] }, ptr @.str.10, i32 0, i32 1
  call void @"__noria.rt.trap"(ptr %t12)
  br label %if.end0
if.else0:
  br label %if.end0
if.end0:
  %t13 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t14 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t13, ptr %t14
  %t15 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t14, i32 0, i32 0
  %t16 = load ptr, ptr %t15
  %t17 = call i32 @load_i32_at(ptr %t16, i32 1)
  %t18 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t19 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t18, ptr %t19
  %t20 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t19, i32 0, i32 0
  %t21 = load ptr, ptr %t20
  %t22 = call i32 @load_i32_at(ptr %t21, i32 2)
  %t23 = call i32 @chain_node_value_offset(i32 %t17, i32 %t22)
  %offset.slot24 = alloca i32
  store i32 %t23, ptr %offset.slot24
  %t25 = load ptr, ptr %node.slot8
  %t26 = load i32, ptr %offset.slot24
  %t27 = call ptr @byte_offset(ptr %t25, i32 %t26)
  %t28 = call i32 @load_at$s.i32(ptr %t27, i32 0)
  %t29 = load i1, ptr %d.owned
  br i1 %t29, label %drop.local.body1, label %drop.local.end1
drop.local.body1:
  %t30 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t30)
  br label %drop.local.end1
drop.local.end1:
  ret i32 %t28
}

define void @__noria_dictionary_insert$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param, i32 %key.param, i32 %value.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %key = alloca i32
  store i32 %key.param, ptr %key
  %value = alloca i32
  store i32 %value.param, ptr %value
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %key
  %t5 = load i32, ptr %value
  %t6 = call i32 @chain_insert$s.i32$s.i32(ptr %t3, i32 %t4, i32 %t5)
  %inserted.slot7 = alloca i32
  store i32 %t6, ptr %inserted.slot7
  %t8 = load i1, ptr %d.owned
  br i1 %t8, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t9 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t9)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define %dictionary$s.i32$s.i32$tag.chain_map @__noria_dictionary_new$s.i32$s.i32$tag.chain_map(i32 %ksample.param, i32 %vsample.param) {
entry:
  %ksample = alloca i32
  store i32 %ksample.param, ptr %ksample
  %vsample = alloca i32
  store i32 %vsample.param, ptr %vsample
  %t0 = load i32, ptr %ksample
  %t1 = call i32 @type_size$s.i32(i32 %t0)
  %t2 = load i32, ptr %vsample
  %t3 = call i32 @type_size$s.i32(i32 %t2)
  %t4 = call ptr @chain_new_header(i32 %t1, i32 %t3)
  %header.slot5 = alloca ptr
  store ptr %t4, ptr %header.slot5
  %t6 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  %t7 = load ptr, ptr %header.slot5
  %t8 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t6, i32 0, i32 0
  store ptr %t7, ptr %t8
  %t9 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %t6
  ret %dictionary$s.i32$s.i32$tag.chain_map %t9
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

define i32 @__noria_sequence_get$s.i32$tag.arr(%sequence$s.i32$tag.arr %s.param, i32 %index.param) {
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
  %t12 = getelementptr inbounds { i32, [35 x i8] }, ptr @.str.11, i32 0, i32 1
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

define %sequence$s.i32$tag.arr @__noria_sequence_new$s.i32$tag.arr(i32 %sample.param) {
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

define %set$s.i32$tag.chain_map @__noria_set_clone$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 1)
  %t5 = load %set$s.i32$tag.chain_map, ptr %s
  %t6 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t5, ptr %t6
  %t7 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t6, i32 0, i32 0
  %t8 = load ptr, ptr %t7
  %t9 = call i32 @load_i32_at(ptr %t8, i32 2)
  %t10 = call ptr @chain_new_header(i32 %t4, i32 %t9)
  %header.slot11 = alloca ptr
  store ptr %t10, ptr %header.slot11
  %t12 = load %set$s.i32$tag.chain_map, ptr %s
  %t13 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t12, ptr %t13
  %t14 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t13, i32 0, i32 0
  %t15 = load ptr, ptr %t14
  %t16 = load ptr, ptr %header.slot11
  %t17 = call i32 @chain_copy_keys$s.i32(ptr %t15, ptr %t16)
  %copy.slot18 = alloca i32
  store i32 %t17, ptr %copy.slot18
  %t19 = alloca %set$s.i32$tag.chain_map
  %t20 = load ptr, ptr %header.slot11
  %t21 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t19, i32 0, i32 0
  store ptr %t20, ptr %t21
  %t22 = load %set$s.i32$tag.chain_map, ptr %t19
  %t23 = load i1, ptr %s.owned
  br i1 %t23, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t24 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t24)
  br label %drop.local.end0
drop.local.end0:
  ret %set$s.i32$tag.chain_map %t22
}

define i1 @__noria_set_contains$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = load i32, ptr %elem
  %t6 = call i32 @chain_hash$s.i32(i32 %t5)
  %t7 = call ptr @chain_find_node$s.i32(ptr %t3, i32 %t4, i32 %t6)
  %t8 = call ptr @null_ptr()
  %t9 = call i1 @ptr_eq(ptr %t7, ptr %t8)
  %t10 = xor i1 %t9, true
  %t11 = load i1, ptr %s.owned
  br i1 %t11, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t12 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t12)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t10
}

define void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @chain_drop_keys$s.i32(ptr %t3)
  %drop_keys.slot5 = alloca i32
  store i32 %t4, ptr %drop_keys.slot5
  %t6 = load %set$s.i32$tag.chain_map, ptr %s
  %t7 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t6, ptr %t7
  %t8 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t7, i32 0, i32 0
  %t9 = load ptr, ptr %t8
  %t10 = call i32 @release_bytes(ptr %t9)
  %free_header.slot11 = alloca i32
  store i32 %t10, ptr %free_header.slot11
  %t12 = load i1, ptr %s.owned
  br i1 %t12, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t13 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t13)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define %set$s.i32$tag.chain_map @__noria_set_new$s.i32$tag.chain_map(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = load i32, ptr %sample
  %t1 = call i32 @type_size$s.i32(i32 %t0)
  %t2 = call i32 @type_size$s.i32(i32 0)
  %t3 = call ptr @chain_new_header(i32 %t1, i32 %t2)
  %header.slot4 = alloca ptr
  store ptr %t3, ptr %header.slot4
  %t5 = alloca %set$s.i32$tag.chain_map
  %t6 = load ptr, ptr %header.slot4
  %t7 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t5, i32 0, i32 0
  store ptr %t6, ptr %t7
  %t8 = load %set$s.i32$tag.chain_map, ptr %t5
  ret %set$s.i32$tag.chain_map %t8
}

define i32 @dictionary_len$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %d.param) {
entry:
  %d.owned = alloca i1
  %d = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %d.param, ptr %d
  store i1 false, ptr %d.owned
  %t0 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  %t1 = alloca %dictionary$s.i32$s.i32$tag.chain_map
  store %dictionary$s.i32$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %dictionary$s.i32$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %d.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %dictionary$s.i32$s.i32$tag.chain_map, ptr %d
  call void @__noria_dictionary_drop$s.i32$s.i32$tag.chain_map(%dictionary$s.i32$s.i32$tag.chain_map %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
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

define i1 @set_contains$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = load i32, ptr %elem
  %t6 = call i32 @chain_hash$s.i32(i32 %t5)
  %t7 = call ptr @chain_find_node$s.i32(ptr %t3, i32 %t4, i32 %t6)
  %t8 = call ptr @null_ptr()
  %t9 = call i1 @ptr_eq(ptr %t7, ptr %t8)
  %t10 = xor i1 %t9, true
  %t11 = load i1, ptr %s.owned
  br i1 %t11, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t12 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t12)
  br label %drop.local.end0
drop.local.end0:
  ret i1 %t10
}

define void @set_insert$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param, i32 %elem.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %elem = alloca i32
  store i32 %elem.param, ptr %elem
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = load i32, ptr %elem
  %t5 = call i32 @chain_insert$s.i32$s.i32(ptr %t3, i32 %t4, i32 0)
  %inserted.slot6 = alloca i32
  store i32 %t5, ptr %inserted.slot6
  %t7 = load i1, ptr %s.owned
  br i1 %t7, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t8 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t8)
  br label %drop.local.end0
drop.local.end0:
  ret void
}

define i32 @set_len$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %s.param) {
entry:
  %s.owned = alloca i1
  %s = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %s.param, ptr %s
  store i1 false, ptr %s.owned
  %t0 = load %set$s.i32$tag.chain_map, ptr %s
  %t1 = alloca %set$s.i32$tag.chain_map
  store %set$s.i32$tag.chain_map %t0, ptr %t1
  %t2 = getelementptr inbounds %set$s.i32$tag.chain_map, ptr %t1, i32 0, i32 0
  %t3 = load ptr, ptr %t2
  %t4 = call i32 @load_i32_at(ptr %t3, i32 0)
  %t5 = load i1, ptr %s.owned
  br i1 %t5, label %drop.local.body0, label %drop.local.end0
drop.local.body0:
  %t6 = load %set$s.i32$tag.chain_map, ptr %s
  call void @__noria_set_drop$s.i32$tag.chain_map(%set$s.i32$tag.chain_map %t6)
  br label %drop.local.end0
drop.local.end0:
  ret i32 %t4
}

define i32 @chain_copy_entries$s.i32$s.i32(ptr %source.param, ptr %dest.param) {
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
  %t30 = call i32 @chain_copy_entry$s.i32$s.i32(ptr %t26, ptr %t27, i32 %t28, i32 %t29)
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

define i32 @chain_copy_keys$s.i32(ptr %source.param, ptr %dest.param) {
entry:
  %source = alloca ptr
  store ptr %source.param, ptr %source
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %t0 = load ptr, ptr %source
  %t1 = call i32 @load_i32_at(ptr %t0, i32 3)
  %bucket_count.slot2 = alloca i32
  store i32 %t1, ptr %bucket_count.slot2
  %t3 = load ptr, ptr %source
  %t4 = call ptr @load_ptr_at(ptr %t3, i32 2)
  %buckets.slot5 = alloca ptr
  store ptr %t4, ptr %buckets.slot5
  %bucket.slot6 = alloca i32
  store i32 0, ptr %bucket.slot6
  %t7 = call ptr @null_ptr()
  %node.slot8 = alloca ptr
  store ptr %t7, ptr %node.slot8
  %ignored.slot9 = alloca i32
  store i32 0, ptr %ignored.slot9
  br label %while.cond0
while.cond0:
  %t10 = load i32, ptr %bucket.slot6
  %t11 = load i32, ptr %bucket_count.slot2
  %t12 = icmp slt i32 %t10, %t11
  br i1 %t12, label %while.body0, label %while.end0
while.body0:
  %t13 = load ptr, ptr %buckets.slot5
  %t14 = load i32, ptr %bucket.slot6
  %t15 = call ptr @load_ptr_at(ptr %t13, i32 %t14)
  store ptr %t15, ptr %node.slot8
  br label %while.cond1
while.cond1:
  %t16 = load ptr, ptr %node.slot8
  %t17 = call ptr @null_ptr()
  %t18 = call i1 @ptr_eq(ptr %t16, ptr %t17)
  %t19 = xor i1 %t18, true
  br i1 %t19, label %while.body1, label %while.end1
while.body1:
  %t20 = load ptr, ptr %node.slot8
  %t21 = load ptr, ptr %dest
  %t22 = call i32 @chain_copy_key$s.i32(ptr %t20, ptr %t21)
  store i32 %t22, ptr %ignored.slot9
  %t23 = load ptr, ptr %node.slot8
  %t24 = call ptr @chain_node_next(ptr %t23)
  store ptr %t24, ptr %node.slot8
  br label %while.cond1
while.end1:
  %t25 = load i32, ptr %bucket.slot6
  %t26 = add i32 %t25, 1
  store i32 %t26, ptr %bucket.slot6
  br label %while.cond0
while.end0:
  ret i32 0
}

define i32 @chain_drop_entries$s.i32$s.i32(ptr %header.param) {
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
  %t33 = call i32 @chain_drop_entry$s.i32$s.i32(ptr %t30, i32 %t31, i32 %t32)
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

define i32 @chain_drop_keys$s.i32(ptr %header.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %t0 = load ptr, ptr %header
  %t1 = call i32 @load_i32_at(ptr %t0, i32 3)
  %bucket_count.slot2 = alloca i32
  store i32 %t1, ptr %bucket_count.slot2
  %t3 = load ptr, ptr %header
  %t4 = call ptr @load_ptr_at(ptr %t3, i32 2)
  %buckets.slot5 = alloca ptr
  store ptr %t4, ptr %buckets.slot5
  %bucket.slot6 = alloca i32
  store i32 0, ptr %bucket.slot6
  %t7 = call ptr @null_ptr()
  %node.slot8 = alloca ptr
  store ptr %t7, ptr %node.slot8
  %t9 = call ptr @null_ptr()
  %next.slot10 = alloca ptr
  store ptr %t9, ptr %next.slot10
  %ignored.slot11 = alloca i32
  store i32 0, ptr %ignored.slot11
  br label %while.cond0
while.cond0:
  %t12 = load i32, ptr %bucket.slot6
  %t13 = load i32, ptr %bucket_count.slot2
  %t14 = icmp slt i32 %t12, %t13
  br i1 %t14, label %while.body0, label %while.end0
while.body0:
  %t15 = load ptr, ptr %buckets.slot5
  %t16 = load i32, ptr %bucket.slot6
  %t17 = call ptr @load_ptr_at(ptr %t15, i32 %t16)
  store ptr %t17, ptr %node.slot8
  br label %while.cond1
while.cond1:
  %t18 = load ptr, ptr %node.slot8
  %t19 = call ptr @null_ptr()
  %t20 = call i1 @ptr_eq(ptr %t18, ptr %t19)
  %t21 = xor i1 %t20, true
  br i1 %t21, label %while.body1, label %while.end1
while.body1:
  %t22 = load ptr, ptr %node.slot8
  %t23 = call ptr @chain_node_next(ptr %t22)
  store ptr %t23, ptr %next.slot10
  %t24 = load ptr, ptr %node.slot8
  %t25 = call i32 @chain_drop_key_node$s.i32(ptr %t24)
  store i32 %t25, ptr %ignored.slot11
  %t26 = load ptr, ptr %next.slot10
  store ptr %t26, ptr %node.slot8
  br label %while.cond1
while.end1:
  %t27 = load i32, ptr %bucket.slot6
  %t28 = add i32 %t27, 1
  store i32 %t28, ptr %bucket.slot6
  br label %while.cond0
while.end0:
  %t29 = load ptr, ptr %buckets.slot5
  %t30 = call i32 @release_bytes(ptr %t29)
  ret i32 %t30
}

define ptr @chain_find_node$s.i32(ptr %header.param, i32 %key.param, i32 %hash.param) {
entry:
  %header = alloca ptr
  store ptr %header.param, ptr %header
  %key = alloca i32
  store i32 %key.param, ptr %key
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
  %t15 = call i32 @load_at$s.i32(ptr %t14, i32 0)
  %node_key.slot16 = alloca i32
  store i32 %t15, ptr %node_key.slot16
  %t17 = load i32, ptr %node_key.slot16
  %t18 = load i32, ptr %key
  %t19 = icmp eq i32 %t17, %t18
  br i1 %t19, label %if.then2, label %if.else2
if.then2:
  %t20 = load ptr, ptr %node.slot3
  ret ptr %t20
if.else2:
  br label %if.end2
if.end2:
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t21 = load ptr, ptr %node.slot3
  %t22 = call ptr @chain_node_next(ptr %t21)
  store ptr %t22, ptr %node.slot3
  br label %while.cond0
while.end0:
  %t23 = call ptr @null_ptr()
  ret ptr %t23
}

define i32 @chain_hash$s.i32(i32 %key.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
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
  ret i32 %t7
}

define i32 @chain_insert$s.i32$s.i32(ptr %header.param, i32 %key.param, i32 %value.param) {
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
  %t6 = load i32, ptr %key
  %t7 = call i32 @chain_hash$s.i32(i32 %t6)
  %hash.slot8 = alloca i32
  store i32 %t7, ptr %hash.slot8
  %t9 = load ptr, ptr %header
  %t10 = load i32, ptr %key
  %t11 = load i32, ptr %hash.slot8
  %t12 = call ptr @chain_find_node$s.i32(ptr %t9, i32 %t10, i32 %t11)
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
  ret i32 %t33
if.else0:
  br label %if.end0
if.end0:
  %t34 = load ptr, ptr %header
  %t35 = call i32 @load_i32_at(ptr %t34, i32 0)
  %len.slot36 = alloca i32
  store i32 %t35, ptr %len.slot36
  %t37 = load i32, ptr %len.slot36
  %t38 = load ptr, ptr %header
  %t39 = call i32 @load_i32_at(ptr %t38, i32 3)
  %t40 = icmp sge i32 %t37, %t39
  br i1 %t40, label %if.then1, label %if.else1
if.then1:
  %t41 = load ptr, ptr %header
  %t42 = load ptr, ptr %header
  %t43 = call i32 @load_i32_at(ptr %t42, i32 3)
  %t44 = mul i32 %t43, 2
  %t45 = call i32 @chain_rehash(ptr %t41, i32 %t44)
  %grow.slot46 = alloca i32
  store i32 %t45, ptr %grow.slot46
  br label %if.end1
if.else1:
  br label %if.end1
if.end1:
  %t47 = load i32, ptr %key_size.slot2
  %t48 = load i32, ptr %val_size.slot5
  %t49 = call i32 @chain_node_bytes(i32 %t47, i32 %t48)
  %t50 = call ptr @alloc_bytes(i32 %t49)
  %node.slot51 = alloca ptr
  store ptr %t50, ptr %node.slot51
  %t52 = load ptr, ptr %node.slot51
  %t53 = load ptr, ptr %header
  %t54 = load i32, ptr %hash.slot8
  %t55 = call ptr @chain_bucket_head(ptr %t53, i32 %t54)
  %t56 = call i32 @store_ptr_at(ptr %t52, i32 0, ptr %t55)
  %link.slot57 = alloca i32
  store i32 %t56, ptr %link.slot57
  %t58 = load ptr, ptr %node.slot51
  %t59 = load i32, ptr %hash.slot8
  %t60 = call i32 @store_i32_at(ptr %t58, i32 2, i32 %t59)
  %store_hash.slot61 = alloca i32
  store i32 %t60, ptr %store_hash.slot61
  %t62 = load ptr, ptr %node.slot51
  %t63 = call i32 @chain_node_key_offset()
  %t64 = call ptr @byte_offset(ptr %t62, i32 %t63)
  %t65 = load i32, ptr %key
  %t66 = call i32 @store_at$s.i32(ptr %t64, i32 0, i32 %t65)
  %store_key.slot67 = alloca i32
  store i32 %t66, ptr %store_key.slot67
  %t68 = load ptr, ptr %node.slot51
  %t69 = load i32, ptr %key_size.slot2
  %t70 = load i32, ptr %val_size.slot5
  %t71 = call i32 @chain_node_value_offset(i32 %t69, i32 %t70)
  %t72 = call ptr @byte_offset(ptr %t68, i32 %t71)
  %t73 = load i32, ptr %value
  %t74 = call i32 @store_at$s.i32(ptr %t72, i32 0, i32 %t73)
  %store_value.slot75 = alloca i32
  store i32 %t74, ptr %store_value.slot75
  %t76 = load ptr, ptr %header
  %t77 = load i32, ptr %hash.slot8
  %t78 = load ptr, ptr %node.slot51
  %t79 = call i32 @chain_set_bucket_head(ptr %t76, i32 %t77, ptr %t78)
  %publish.slot80 = alloca i32
  store i32 %t79, ptr %publish.slot80
  %t81 = load ptr, ptr %header
  %t82 = load i32, ptr %len.slot36
  %t83 = add i32 %t82, 1
  %t84 = call i32 @store_i32_at(ptr %t81, i32 0, i32 %t83)
  ret i32 %t84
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

define i32 @type_size$s.i32(i32 %sample.param) {
entry:
  %sample = alloca i32
  store i32 %sample.param, ptr %sample
  %t0 = call i32 @size_of$s.i32()
  ret i32 %t0
}

define i32 @chain_copy_entry$s.i32$s.i32(ptr %node.param, ptr %dest.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t3 = call i32 @load_at$s.i32(ptr %t2, i32 0)
  %key.slot4 = alloca i32
  store i32 %t3, ptr %key.slot4
  %t5 = load ptr, ptr %node
  %t6 = load i32, ptr %key_size
  %t7 = load i32, ptr %val_size
  %t8 = call i32 @chain_node_value_offset(i32 %t6, i32 %t7)
  %t9 = call ptr @byte_offset(ptr %t5, i32 %t8)
  %t10 = call i32 @load_at$s.i32(ptr %t9, i32 0)
  %value.slot11 = alloca i32
  store i32 %t10, ptr %value.slot11
  %t12 = load ptr, ptr %dest
  %t13 = load i32, ptr %key.slot4
  %t14 = load i32, ptr %value.slot11
  %t15 = call i32 @chain_insert$s.i32$s.i32(ptr %t12, i32 %t13, i32 %t14)
  ret i32 %t15
}

define i32 @chain_copy_key$s.i32(ptr %node.param, ptr %dest.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %dest = alloca ptr
  store ptr %dest.param, ptr %dest
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %t3 = call i32 @load_at$s.i32(ptr %t2, i32 0)
  %key.slot4 = alloca i32
  store i32 %t3, ptr %key.slot4
  %t5 = load ptr, ptr %dest
  %t6 = load i32, ptr %key.slot4
  %t7 = call i32 @chain_insert$s.i32$s.i32(ptr %t5, i32 %t6, i32 0)
  ret i32 %t7
}

define i32 @chain_drop_entry$s.i32$s.i32(ptr %node.param, i32 %key_size.param, i32 %val_size.param) {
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
  %t5 = call i32 @load_at$s.i32(ptr %t4, i32 0)
  %key.slot6 = alloca i32
  store i32 %t5, ptr %key.slot6
  %t7 = load ptr, ptr %key_ptr.slot3
  %t8 = load i32, ptr %key.slot6
  %t9 = call i32 @drop_witness$s.i32(ptr %t7, i32 0, i32 %t8)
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
  ret i32 %t25
}

define i32 @chain_drop_key_node$s.i32(ptr %node.param) {
entry:
  %node = alloca ptr
  store ptr %node.param, ptr %node
  %t0 = load ptr, ptr %node
  %t1 = call i32 @chain_node_key_offset()
  %t2 = call ptr @byte_offset(ptr %t0, i32 %t1)
  %key_ptr.slot3 = alloca ptr
  store ptr %t2, ptr %key_ptr.slot3
  %t4 = load ptr, ptr %key_ptr.slot3
  %t5 = call i32 @load_at$s.i32(ptr %t4, i32 0)
  %key.slot6 = alloca i32
  store i32 %t5, ptr %key.slot6
  %t7 = load ptr, ptr %key_ptr.slot3
  %t8 = load i32, ptr %key.slot6
  %t9 = call i32 @drop_witness$s.i32(ptr %t7, i32 0, i32 %t8)
  %drop_key.slot10 = alloca i32
  store i32 %t9, ptr %drop_key.slot10
  %t11 = load ptr, ptr %node
  %t12 = call i32 @release_bytes(ptr %t11)
  ret i32 %t12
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

define i32 @hash_of$s.i32(i32 %key.param) {
entry:
  %key = alloca i32
  store i32 %key.param, ptr %key
  %t0 = load i32, ptr %key
  %t2 = mul i32 %t0, 2654435761
  %t3 = and i32 %t2, 2147483647
  ret i32 %t3
}

