# Noria language reference

This document is the reference for Noria's implemented syntax and semantics. It includes the language's deliberate quirks, generic ADTs, ownership behavior, runtime traps, and current limitations. For project status and build instructions, start with the [README](README.md); for compiler internals and design rationale, see [ENGINEERING.md](ENGINEERING.md); for the optimization case study, see [PERFORMANCE.md](PERFORMANCE.md).

## Syntax that is intentionally different

These rules are easy to miss if you approach Noria from C++ or Rust:

| Choice                                             | Noria rule                                                                                                                                                                                                                                                                                                                                              | Example                                                             |
|----------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------------------------------------|
| **The ADT is named, not the backing container**    | `Sequence`, `Dictionary`, and `Set` are the public abstractions. `arr`, `list`, `bst`, `hashmap`, and `hashset` are compile-time implementation tags, never standalone runtime types.                                                                                                                                                                   | `Sequence<i32, list>` is still a `Sequence`, with the Sequence API. |
| **ADT implementation defaults**                    | An omitted final tag expands before type checking: `Sequence<T>` defaults to `arr`; `Dictionary<K, V>` and `Set<T>` default to `hashmap`. The shared standard-container registry defines these defaults by imported module, canonical ADT name, and full arity. `hashset` aliases `hashmap` and is considered idiomatic for Set implementations.        | `let seen: Set<str>;` creates an empty hashmap-backed set.          |
| **Default initialization is real initialization**  | A typed declaration may omit `= expr`; the compiler constructs the type's default value rather than leaving uninitialized storage. Heap defaults (`[T]`, ADTs, structs with managed fields) are owned and are dropped at scope exit or when overwritten.                                                                                                | `let n: i32;`, `let text: str;`, `let values: [i32];`               |
| **Trailing return types are optional**             | Omitting `-> Type` asks the typechecker to infer one type from all returns. Recursive or otherwise underconstrained functions need an annotation. Annotations are recommended for functions frequently called by other parts of code so that developers can see the return type from the function header, but can be omitted for internal helper logic. | `fn answer() { return 42; }` infers `i32`.                          |
| **Function keywords are enforced**                 | `fn`, `util`, `helper`, and `recfn` all declare a function, but only `fn` is unrestricted. A `util` has no loop, does not call itself and is at most 100 lines of code. A `recfn` calls itself. A `helper` is called by another function. Any test may call a `util`. Breaking a keyword's rule is a compile error.                                                                 | `recfn factorial(...) -> i32 { ... }`                               |
| **Type/name order is independent in declarations** | Parameters, struct fields, and typed locals accept either `name: Type` or `Type: name`.                                                                                                                                                                                                                                                                 | `left: i32` and `i32: left` are equivalent.                         |
| **Top-level declaration order is independent**     | Struct and function declarations are collected before bodies are checked, enabling forward calls and mutual references where the types can be resolved. Imports alone must precede declarations.                                                                                                                                                        | `main` may call a later declared helper.                            |
| **Names are case-insensitive**                     | The lexer lowercases identifiers and keywords. String contents retain their case.                                                                                                                                                                                                                                                                       | `val`, and `Val` are the same identifier.                           |
| **Returns are explicit on every completing path**  | Value functions use `return expr;`; void functions use `return;`.  `return`s are required to be included in void functions                                                                                                                                                                                                                               | Both branches of an exhaustive `if` may return.                     |
| **Invalid input is part of every function**        | Any function may `return INVALID_INPUT;`, whatever its return type, and its caller must check the result with `if INVALID(...)` or pass it on with `?`. A function that never does this must say so before its keyword: `[[allvalid]]`, or `[[assumevalid]]` under an `/ASSUMES:` line if it does not check its inputs. See [Invalid input](#invalid-input).                                                                                                                                               |

### Default values

| Type | Default                           |
| --- |-----------------------------------|
| `i32` | `0`                               |
| `f64` | `0.0`                             |
| `bool` | `false`                           |
| `str` | immortal empty string `""`        |
| `[T]` | allocated, length-zero array      |
| ordinary struct | field-wise defaults               |
| `Sequence<T>` | empty `Sequence<T, arr>`          |
| `Dictionary<K, V>` | empty `Dictionary<K, V, hashmap>` |
| `Set<T>` | empty `Set<T, hashmap>`           |

`void`, raw runtime pointers, and implementation tags cannot be local value types and therefore have no user-visible default. Heap allocated defaults are independent owned values (see [Ownership](#ownership)).

## Supported types

Noria currently supports:

```noria
i32
bool
f64
str
void
```

`i32` is a signed 32-bit integer.

`bool` is a boolean value:

```noria
true
false
```

`f64` is a 64-bit floating-point value. Literals use decimal notation such as `2.0` or `3.14` (see [Floats](#floats)).

`str` is a string value. String literals use double quotes (see [Strings](#strings)).

`void` is available only as a function return type. A void function must end every potentially
completing control-flow path with a bare `return;`.

Noria does not perform implicit conversions among `i32`, `bool`, `f64`, or `str`. Use `as` casts where conversions are supported (see [Casts](#casts)).

## Program structure

A Noria program is a list of optional import declarations followed by struct and function declarations.

```noria
import std::dictionary::{Dictionary, dictionary_insert, dictionary_len, dictionary_new,
                         dictionary_remove};

[[allvalid]] fn heap_n(n: i32) -> str {
  let s: str = "";
  let i: i32 = 0;
  while i < n {
    s = s + ".";
    i = i + 1;
  }
  return s;
}

struct Point {
  x: i32;
  y: i32;
}

fn main() -> i32 {
  let di: Dictionary<f64, i32, bst> = dictionary_new(0.0, 0);
  dictionary_insert(di, 1.5, 15);
  ...
  return 0;
}

```

After return inference, an executable program must contain a non-generic, zero-parameter entry point with this signature:

```noria
fn main() -> i32
```

## Modules

Noria supports importing selected symbols from bundled stdlib modules. Import declarations must appear before any struct or function declarations.

```noria
import std::mathx::{square};

fn main() -> i32 {
  return square(5);
}
```

Syntax:

```noria
import <module-path>::{<name> (, <name>)*};
```

Current limitations:

- Only the `std` module root is supported.
- Paths use `std::` followed by one or more segments (for example, `std::mathx` or `std::internal::rt`).
- Modules under `std::internal::` are available only to other standard-library modules, not to user programs.

The bundled stdlib lives in `stdlib/` next to the project root. The compiler resolves `std::mathx` to `stdlib/mathx.noria` and nested paths such as `std::internal::rt` to `stdlib/internal/rt.noria`.

The CLI finds that directory from the running executable: next to the binary, at `../stdlib` for in-tree `build/noria`, or at `../share/noria/stdlib` after `cmake --install`. Override with `--stdlib <dir>` or the `NORIA_STDLIB` environment variable.

## Sequence (arr and list)

`std::sequence` exports a generic `Sequence<T, I>` struct and tag-selected `impl arr` / `impl list` operation families:

| Operation | Signature | arr | list |
| --- | --- | --- | --- |
| `sequence_new` | `fn sequence_new<T, I>(sample: T) -> Sequence<T, I>` | Geometric initial capacity; `sample` seeds element type inference | Circular sentinel doubly linked list; empty list |
| `sequence_len` | `fn sequence_len<T, I>(s: Sequence<T, I>) -> i32` | O(1) | O(1) |
| `sequence_push` | `fn sequence_push<T, I>(s: Sequence<T, I>, value: T) -> void` | O(1) amortized; grow/reallocate when full | O(1); append before sentinel |
| `sequence_get` | `fn sequence_get<T, I>(s: Sequence<T, I>, index: i32) -> T` | O(1); traps on out-of-bounds | O(n); walk from front; traps on out-of-bounds |
| `sequence_set` | `fn sequence_set<T, I>(s: Sequence<T, I>, index: i32, value: T) -> void` | O(1); traps on out-of-bounds | O(n); walk from front; traps on out-of-bounds |
| `sequence_pop` | `fn sequence_pop<T, I>(s: Sequence<T, I>) -> T` | O(1); remove last; traps on empty | O(1); remove last before sentinel; traps on empty |
| `sequence_insert` | `fn sequence_insert<T, I>(s: Sequence<T, I>, index: i32, value: T) -> void` | O(n) shift; insert at index in `[0, len]`; traps otherwise | O(n); walk to index + link; insert at index in `[0, len]`; traps otherwise |
| `sequence_remove` | `fn sequence_remove<T, I>(s: Sequence<T, I>, index: i32) -> T` | O(n) shift; remove at index in `[0, len)`; traps otherwise | O(n); walk + unlink; remove at index in `[0, len)`; traps otherwise |

Callers may select the backing implementation with the second type argument (`Sequence<i32, arr>` vs `Sequence<i32, list>`); omitting it defaults to `arr` (`Sequence<i32>`). \
A typed `Sequence<T>` local without an initializer is an empty sequence, equivalent to `sequence_new` with a default sample; that handle is owned. \
Index a sequence with `s[i]` like a C++ `vector`: the result has type `T`, and `s[i] = expr` updates in place (a managed occupant is dropped first). \
Indexing a `Sequence<str>` clones the string into an independent owned value.  \
Equal-length sequences of the same type can be added with `+` when `T` supports `+`; the result is a new owned sequence and owned operands are released. 

```noria
import std::sequence::{Sequence, sequence_get, sequence_new, sequence_push};

fn main() -> i32 {
  let s: Sequence<i32, arr> = sequence_new(0);
  sequence_push(s, 10);
  sequence_push(s, 20);
  return sequence_get(s, 0) + sequence_get(s, 1);
}
```

```noria
import std::sequence::{Sequence, sequence_get, sequence_len, sequence_new, sequence_push};

fn main() -> i32 {
  let s: Sequence<i32, list> = sequence_new(0);
  sequence_push(s, 10);
  sequence_push(s, 20);
  if sequence_len(s) != 2 {
    return 1;
  }
  return sequence_get(s, 0) + sequence_get(s, 1);
}
```

## Dictionary (bst and hashmap)

`std::dictionary` exports a generic `Dictionary<K, V, I>` struct and tag-selected operation families. Omitting `I` defaults to `hashmap`, so `Dictionary<K, V>` is equivalent to `Dictionary<K, V, hashmap>`. \
Indexing `d[k]` behaves like C++ `unordered_map`: a present key yields the value, a missing key inserts a default `V` and returns it, and `d[k] = v` inserts or updates (a managed occupant is dropped first). \ 
Indexing a `Dictionary<K, str>` clones the string into an independent owned value.

| Operation | Signature | bst | hashmap |
| --- | --- | --- | --- |
| `dictionary_new` | `fn dictionary_new<K, V, I>(kSample: K, vSample: V) -> Dictionary<K, V, I>` | Empty tree; samples seed type inference | Empty table (cap 8); samples seed type inference |
| `dictionary_len` | `fn dictionary_len<K, V, I>(d: Dictionary<K, V, I>) -> i32` | O(1) | O(1) |
| `dictionary_insert` | `fn dictionary_insert<K, V, I>(d: Dictionary<K, V, I>, key: K, value: V) -> void` | Upsert; O(h) | Upsert; O(1) avg; resize at 75% load |
| `dictionary_contains` | `fn dictionary_contains<K, V, I>(d: Dictionary<K, V, I>, key: K) -> bool` | O(h) | O(1) avg |
| `dictionary_get` | `fn dictionary_get<K, V, I>(d: Dictionary<K, V, I>, key: K) -> V` | O(h); traps on missing key | O(1) avg; traps on missing key |
| `dictionary_get_or` | `fn dictionary_get_or<K, V, I>(d: Dictionary<K, V, I>, key: K, default: V) -> V` | O(h) | O(1) avg |
| `dictionary_remove` | `fn dictionary_remove<K, V, I>(d: Dictionary<K, V, I>, key: K) -> V` | O(h); traps on missing key | O(1) avg; tombstone; traps on missing key |

```noria
import std::dictionary::{Dictionary, dictionary_get, dictionary_insert, dictionary_new};

fn main() -> i32 {
  let d: Dictionary<i32, i32, hashmap> = dictionary_new(0, 0);
  dictionary_insert(d, 10, 100);
  return dictionary_get(d, 10);
}
```

```noria
import std::dictionary::{Dictionary, dictionary_get, dictionary_insert, dictionary_new};

fn main() -> i32 {
  let d: Dictionary<i32, i32, bst> = dictionary_new(0, 0);
  dictionary_insert(d, 10, 100);
  return dictionary_get(d, 10);
}
```

## Set (bst and hashmap)

`std::set` exports a generic `Set<T, I>` struct and tag-selected operation families. Omitting `I` defaults to the hashset implementation, so `Set<T>` is equivalent to `Set<T, hashset>`. \ Implementations reuse the dictionary BST/hashmap storage layout with a dummy `i32` value (same header, keys, and internal search paths as `Dictionary<T, i32, I>`). \ Indexing `s[x]` is a membership test (`bool`) and does not insert; `s[x] = expr` is rejected.

| Operation | Signature | bst | hashmap |
| --- | --- | --- | --- |
| `set_new` | `fn set_new<T, I>(sample: T) -> Set<T, I>` | Empty tree; sample seeds type inference | Empty table (cap 8); sample seeds type inference |
| `set_len` | `fn set_len<T, I>(s: Set<T, I>) -> i32` | O(1) | O(1) |
| `set_insert` | `fn set_insert<T, I>(s: Set<T, I>, elem: T) -> void` | Idempotent insert; O(h) | Idempotent insert; O(1) avg |
| `set_contains` | `fn set_contains<T, I>(s: Set<T, I>, elem: T) -> bool` | O(h) | O(1) avg |
| `set_remove` | `fn set_remove<T, I>(s: Set<T, I>, elem: T) -> void` | O(h); traps on missing element | O(1) avg; tombstone; traps on missing element |

```noria
import std::set::{Set, set_contains, set_insert, set_new, set_len};

fn main() -> i32 {
  let s: Set<i32, hashmap> = set_new(0);
  set_insert(s, 10);
  set_insert(s, 10);
  if set_len(s) != 1 {
    return 1;
  }
  return set_contains(s, 10);
}
```

## Heap (min-heap over Sequence)

`std::heap` exports tag-generic min-heap algorithms over `Sequence<T, I>`. Element type `T` must support `<` at use sites. Sift-up and sift-down use `sequence_get` / `sequence_set` to swap parent/child elements in place. Observable min-heap semantics are identical when only the sequence implementation tag changes (`arr` vs `list`); random access makes `arr` asymptotically preferable because each swap pays O(1) indexed access instead of O(n) list traversal.

| Operation | Signature | arr | list         |
| --- | --- | --- |--------------|
| `heappush` | `fn heappush<T, I>(s: Sequence<T, I>, value: T) -> void` | O(log n) | O(n log n)   |
| `heappop` | `fn heappop<T, I>(s: Sequence<T, I>) -> T` | O(log n) | O(n log n)   |
| `heapify` | `fn heapify<T, I>(s: Sequence<T, I>) -> void` | O(n) | O(n² log n)  |

```noria
import std::heap::{heappop, heappush};
import std::sequence::{Sequence, sequence_new};

fn main() -> i32 {
  let s: Sequence<i32, arr> = sequence_new(0);
  heappush(s, 5);
  heappush(s, 3);
  heappush(s, 7);
  return heappop(s);
}
```

```noria
import std::heap::{heappop, heappush};
import std::sequence::{Sequence, sequence_new};

fn main() -> i32 {
  let s: Sequence<i32, list> = sequence_new(0);
  heappush(s, 5);
  heappush(s, 3);
  heappush(s, 7);
  return heappop(s);
}
```

## Functions

Functions use typed parameters. A trailing return annotation is optional: when omitted, the
compiler infers one type from every `return` statement. Parameters may be written name-first or
type-first; both forms produce the same function signature. An explicit annotation remains useful
as documentation and is checked against the inferred body type. Keep it on functions that other
code calls often, so a reader can take the result type from the header; omit it on internal helpers
whose only job is to return whatever the body computes. A missing return type on a function not
declared with `helper` is planned to become a compile error (see [Planned changes](#planned-changes)).

`fn`, `util`, `helper`, and `recfn` all declare a function. The keyword tells the reader what kind
of function follows, and the compiler checks that the function matches it. The convention is `fn`
for ordinary entry points and public operations, `util` for small, reusable operations (square,
min, a cast wrapper), `helper` for logic that exists to serve one caller (merge, a partition step),
and `recfn` for functions whose interesting structure is recursion.

| Keyword  | Rule the compiler enforces |
| -------- | -------------------------- |
| `fn`     | None. Use it when no other keyword fits. |
| `util`   | It contains no `while` loop, does not call itself, and is at most 100 lines of code. |
| `recfn`  | Its body contains a call to itself. Recursion through another function does not count. |
| `helper` | At least one function with a different name calls it. A `helper` that only calls itself does not count. |

A function that breaks its keyword's rule is a compile error reported at the declaration:

```text
typecheck: function 'count_up' is declared 'util' but contains a loop
typecheck: function 'countdown' is declared 'util' but calls itself
typecheck: function 'total' is declared 'util' but has 101 lines of code; the limit is 100
typecheck: function 'not_recursive' is declared 'recfn' but never calls itself
typecheck: function 'unused' is declared 'helper' but no other function calls it
```

Details of the rules:

- A line of code is a source line holding at least one token of the declaration, from the keyword
  to the closing `}`. Blank lines and comment-only lines are not counted.
- The rules are one-way. A `fn` may recurse, loop, be long, or go uncalled.
- Calls are matched by name, so a call to any member of an `impl` family counts for the family.
- A call from a function that is itself never called still counts for `helper`.
- The keyword also decides what a test may call: any test may call a `util` (see [Tests](#tests)).

Every function except `main` either can return `INVALID_INPUT` or is marked `[[allvalid]]` before
its keyword; see [Invalid input](#invalid-input). The functions in this section never reject
their arguments, so they are marked.

```noria
[[allvalid]] util add(a: i32, b: i32) -> i32 {
  return a + b;
}

[[allvalid]] util add_swapped(i32: a, b: i32) -> i32 {
  return a + b;
}

[[allvalid]] recfn factorial(n: i32) -> i32 {
  if n <= 1 {
    return 1;
  } else {
    return n * factorial(n - 1);
  }
}

fn main() {
  return add(3, 4);
}
```

Bare `return;` infers `void`. All value returns must infer the same type. If a recursive cycle or
an empty literal leaves the result underconstrained, write an explicit `-> Type` annotation.
Empty array literals still need an expected element type, so `return [];` cannot seed inference.

Every function must explicitly return on each control-flow path that can reach the end of its body. Non-void functions use `return <value>;`; void procedures use `return;`. A `while` loop is conservatively considered capable of ending, including `while true`. Statements that follow an `if`/`else` where both branches return are still type-checked, but codegen does not emit them (unreachable).

```noria
[[allvalid]] fn announce(value: i32) -> void {
  print_int(value);
  return;
}

fn main() -> i32 {
  announce(42);
  return 0;
}
```

Recursion is supported:

```noria
[[allvalid]] recfn factorial(n: i32) -> i32 {
  if n <= 1 {
    return 1;
  } else {
    return n * factorial(n - 1);
  }
}
```

## Generic Functions

Functions may declare one or more type parameters in angle brackets after the name:

```noria
[[allvalid]] fn id<T>(x: T) -> T {
  return x;
}

fn main() -> i32 {
  return id(7);
}
```

Type parameters are bare identifiers with no bounds or defaults. At a call site, concrete type arguments are inferred from argument types (`id(7)` specializes to `i32`). When the call is the root of a `let` initializer, the binding's declared type also seeds still-unbound type parameters (for example `let s: Sequence<i32, list> = sequence_new(0)`). Nested expressions under that root ,  call arguments, casts, struct fields, and similar ,  do not inherit the declared type. Explicit type application (turbofish) is not supported. If a type parameter cannot be inferred, the compiler reports a type error.

Each distinct specialization is monomorphized into a concrete function with a deterministic mangled name such as `id$s.i32`. Calling the same generic twice with the same type reuses one specialization, including when the same concrete specialization is requested from multiple import paths.

When a generic call sits inside another specialization, type parameters that share a name with the caller (`V` in `dictionary_get<K, V>` calling `bst_load_value<V>`) are reused. Remaining parameters are inferred from arguments, then from a `let`/return expected type, then from leftover caller type arguments.

Generic functions may declare tag-selected implementations after an optional return type. Each
implementation shares the same public signature and is chosen at specialization time from the
inferred implementation tag in the type arguments:

```noria
[[allvalid]] fn kind<T, I>(b: Box<T, I>) -> i32 impl arr { return 1; }
[[allvalid]] fn kind<T, I>(b: Box<T, I>) -> i32 impl list { return 2; }
```

A tagged generic family must provide an implementation for every tag used at call sites. Mixing tagged and untagged bodies for the same name is rejected.

## Invalid input

Any function can reject its arguments by returning `INVALID_INPUT`, whatever its return type. The
caller cannot use the result until it has checked it or passed it on to its own caller.

```noria
recfn factorial(n: i32) -> i32 {
  if n < 0 {
    return INVALID_INPUT;
  }
  if n <= 1 {
    return 1;
  }
  return n * factorial(n - 1)?;
}

[[allvalid]] fn factorial_or_zero(n: i32) -> i32 {
  let result = factorial(n);
  if INVALID(result) {
    result = 0;
  }
  return result;
}

fn main() -> i32 {
  return factorial_or_zero(-3);
}
```

### Which functions can return it

- `return INVALID_INPUT;` is allowed in a function of any return type, including `void`. It is
  not allowed in `main` or in a test.
- A function can return `INVALID_INPUT` if its body contains `return INVALID_INPUT;` or a call
  followed by `?`. Such a function takes no marker.
- Every other function must be marked before its function keyword. The marker is a promise the
  compiler checks: a marked function that can return `INVALID_INPUT` is a compile error, and so
  is an unmarked function that cannot. There are two markers:
  - `[[allvalid]]`: every input is valid.
  - `[[assumevalid]]`: some inputs are not valid, and the function does not check for them. See
    [Assumed inputs](#assumed-inputs).
- A marker takes double brackets so it cannot be read as an array type or literal, which use
  single ones. `[allvalid]` is a syntax error.
- `main` can never return `INVALID_INPUT` and needs no marker. A marker on `main` is accepted.
  Tests take no marker.
- All implementations of a tag-selected generic function must agree: either every one can return
  `INVALID_INPUT` or none can.
- `return INVALID_INPUT;` gives return-type inference nothing to work with. A function whose only
  returns are `return INVALID_INPUT;` needs an explicit `-> Type`.
- Every standard library function is `[[allvalid]]`. Operations such as an out-of-range
  `sequence_get` still trap.

`INVALID_INPUT` is a reserved word and `INVALID` is a builtin name, so neither can name a
function. `allvalid` and `assumevalid` are only special inside the double brackets.

### Checking a result

A call to a function that can return `INVALID_INPUT` is a compile error unless it takes one of
these forms:

| Form | Meaning |
|------|---------|
| `let r = f(x);` or `r = f(x);`, then `if INVALID(r) { ... }` | Store the result in a local, then check it. The call must be the whole right-hand side, the target must be a plain local (not a field or an element), and the `if` must be the very next statement. |
| `INVALID(f(x))` | A `bool` that is true when the call returned `INVALID_INPUT`. The call's value is discarded. This is how the result of a `void` function is checked. |
| `f(x)?` | Propagate: see [Propagating with `?`](#propagating-with-). |
| `assert(...)` in a test | See [Tests](#tests). |

`INVALID(local)` is only allowed as the whole condition of the `if` that follows the assignment.
There is no `== INVALID_INPUT` comparison.

Inside the `if INVALID(r)` block, `r` holds no usable value:

- Reading `r` before it has been assigned is a compile error.
- Every path that reaches the end of the block must assign `r` or return. An assignment inside a
  `while` loop does not count, because the loop body may not run.
- An `else` branch is allowed. There, and after the `if`, `r` is an ordinary valid value.

```noria
fn half(n: i32) -> i32 {
  if n % 2 != 0 {
    return INVALID_INPUT;
  }
  return n / 2;
}

fn require_positive(n: i32) -> void {
  if n <= 0 {
    return INVALID_INPUT;
  }
  return;
}

[[allvalid]] fn half_percent(n: i32) -> i32 {
  if INVALID(require_positive(n)) {
    return -1;
  }
  let result = half(n);
  if INVALID(result) {
    result = 0;
  } else {
    result = result * 100;
  }
  return result;
}

fn main() -> i32 {
  return half_percent(10);
}
```

### Propagating with `?`

`f(x)?` returns `INVALID_INPUT` from the current function if the call returned it, and otherwise
evaluates to the call's value.

- The current function must itself be able to return `INVALID_INPUT`, so `?` is not allowed in an
  `[[allvalid]]` or `[[assumevalid]]` function, in `main` or in a test. A function that uses `?`
  takes no marker.
- The call must be to a function that can return `INVALID_INPUT`.
- `f(x)?` may be the whole value of a `let`, an assignment, a `return`, or a call statement
  (`require_positive(n)?;`).
- It may also sit inside a larger expression, but then every value in that statement's expression
  must be an `i32`, `f64` or `bool`. With a `str`, array or struct value in the expression, store
  the call in a local first:

```noria
fn half(n: i32) -> i32 {
  if n % 2 != 0 {
    return INVALID_INPUT;
  }
  return n / 2;
}

fn quarter(n: i32) -> i32 {
  return half(half(n)?)?;
}

fn describe(n: i32) -> str {
  let value = half(n)?;
  if value > 10 {
    return "big";
  }
  return "small";
}

fn main() -> i32 {
  let result = quarter(12);
  if INVALID(result) {
    return 1;
  }
  if INVALID(describe(3)) {
    return result;
  }
  return 0;
}
```

### Assumed inputs

Returning `INVALID_INPUT` has a small cost: the function returns a flag next to its value, and
the caller tests it. A function that must avoid that cost can skip the check and state what it
assumes instead. It is marked `[[assumevalid]]`, and the line above the marker starts with
`/ASSUMES:` and states, in plain English, what its inputs must be.

```noria
/ASSUMES: n is not negative, and n! fits in an i32.
[[assumevalid]] recfn factorial(n: i32) -> i32 {
  if n <= 1 {
    return 1;
  }
  return n * factorial(n - 1);
}

fn main() -> i32 {
  return factorial(5);
}
```

- An `[[assumevalid]]` function never returns `INVALID_INPUT`, like an `[[allvalid]]` one. It
  cannot contain `return INVALID_INPUT;` or `?`, its caller has nothing to check, and it compiles
  to the same code as the `[[allvalid]]` function would.
- Exactly one `/ASSUMES: <text>` line sits on the line directly above `[[assumevalid]]`. Like
  `/INV:`, it is not an ordinary comment: a missing, empty, or second `/ASSUMES:` line is a
  syntax error, as is an `/ASSUMES:` line anywhere else, including above an `[[allvalid]]` or
  unmarked function.
- The compiler requires the line but does not read its text. Nothing checks the assumption at
  compile time or at run time. Calling the function with an input the line rules out is the
  caller's mistake, and the result is whatever the body computes.
- Use `[[allvalid]]` when every input is valid, `INVALID_INPUT` when the caller should be told
  about a bad input, and `[[assumevalid]]` only when that check costs too much.

## Tests

A `test` declaration tests one function. The `@name` line before it names the function under
test (the target). The next line starts with `/INV:` and states, in plain English, the one
invariant the test covers. Inside the test, call the target as `@name(...)` and check results
with `assert`. A function may have several tests, each with its own name; a test may share its
target's name:

```noria
[[allvalid]] fn add(a: i32, b: i32) -> i32 {
  return a + b;
}

@add
/INV: Adding two positive numbers gives their sum.
test add() {
  assert(@add(1, 1) == 2);
}

@add
/INV: Adding a negative number subtracts its magnitude.
test add_negative() {
  assert(@add(-1, 1) == 0);
}
```

Rules:

- Exactly one `/INV: <text>` line sits between the `@target` line and `test`, each on its own
  line. It states the one invariant the test covers. `/INV:` is not an ordinary comment: a
  missing, empty, or second `/INV:` line is a syntax error, as is an `/INV:` line anywhere else.
  An ordinary `//` comment does not count as the invariant.
- A test has no parameters, type parameters, or return type. A final `return;` is optional.
- The target must be a function defined in, or imported into, the same file. It cannot be `main`
  or call `main` (directly or indirectly).
- A test may call only its target, functions declared with `util`, `assert` and `INVALID`: no
  other function or builtin, including ones its target calls and `print`. Any test may call any
  `util` function, whatever its target. A generic function counts as `util` only if every one of
  its definitions is declared `util`. A test cannot call a `util` function that calls `main`
  (directly or indirectly).
- The target must be called with `@`; `@name(...)` is not allowed outside a test, or with a name
  other than the test's target. A `util` function is called normally.
- `assert(cond)` is only allowed inside a test.
- A target that can return `INVALID_INPUT` (see [Invalid input](#invalid-input)) may be called
  directly inside `assert(...)` without a check. `assert(INVALID(@name(...)))` passes when the
  call returns `INVALID_INPUT`. Any other assertion fails when a target call in it returns
  `INVALID_INPUT`, even if the condition would otherwise hold. Outside `assert`, and for a
  `util` function everywhere, the usual rule applies: store the result and check it with
  `if INVALID(...)`, or test it with `INVALID(...)`. `?` and `return INVALID_INPUT;` are not
  allowed in a test.
- Test names are unique. A test is compiled as a function named `<test name>_test`, so no other
  function may have that name. Tests cannot be called by name.

Tests are built only by `noria test`. Ordinary `noria` and `noria build` compiles type-check the
tests and then leave them out, along with any generic specializations that only tests use.

`noria test <file>` builds a runner in place of the program's `main` and runs it. The file does
not need a `main`. The runner runs the tests in source order and prints one line per test, then
a summary. A failed `assert` prints its line and column, and the test keeps running, so one run
reports every failure:

```text
test add ... ok
  assertion failed at 21:3
test half ... FAILED
1 passed; 1 failed
```

An assertion that fails because its target returned `INVALID_INPUT` names the target:

```text
  assertion failed at 24:3: half returned INVALID_INPUT
```

The runner exits with status 0 if every test passed and 1 otherwise. A runtime trap inside a test
stops the run with the trap's exit status (70). Only tests in the file being compiled run; tests
in imported standard-library modules are never included.

## Variables

Local variables may use the original `let name: Type = expr;` form, a shorthand
typed form without `let`, or `let name = expr;` when the type can be inferred
from the initializer. Bare `name = expr;` is treated as assignment, so the `let` keyword is required for initialization in this case. Declarations
without an initializer must include an explicit type and are default-initialized.

```noria
let x: i32 = 42;
let flag: bool = x > 0;
x: i32 = 1;
i32: y = 2;
let inferred = x + y;
z: i32;
s: str;
values: [i32];
```

Variables can be reassigned:

```noria
x = x + 1;
```

Reassignment of a managed local drops the previous value before storing the replacement.

## Ownership

Noria has no garbage collector. `str`, `[T]`, `Sequence`/`Dictionary`/`Set`, and structs that contain those are managed: each independent heap value is dropped exactly once.

| Operation | Managed-value behavior |
| --- | --- |
| `let b = a` | Deep clone; `a` and `b` drop independently |
| Ordinary struct argument | Copy the aggregate and recursively clone managed fields; callee mutation is isolated from the caller |
| Direct `str`, `[T]`, or `Sequence`/`Dictionary`/`Set` argument | Borrow the caller's storage; array and ADT in-place mutation remains visible |
| Return owned local/temporary | Move ownership to the caller |
| Return borrowed direct managed parameter | Clone before returning |
| Reassignment of a local, field, or index | Drop the previous occupant, then store |
| Scope exit / `main` return | Drop every still-owned local |
| Default-initialized managed local | Owns the constructed default (empty `[T]`, empty ADT, field-wise struct defaults) |
| Temporary used by `print`/`len`, a call, an index, or a field read | Released after the result is copied or cloned |
| `+` on `str`, `[T]`, or Sequence | New owned result; owned operands are released |
| Index of `str` (`s[i]`, `d[k]`) | Independent clone of the string |
| Index of a non-string scalar | Copy; the container is not consumed |

String literals and the default empty string are immortal: `drop` is a no-op on them. Compiler lowering of the owned bit, places, and forgotten-drop residuals is in [ENGINEERING.md](ENGINEERING.md#ownership-and-memory-model).

## Expressions

Integer literals are signed 32-bit values in the range `[-2147483648, 2147483647]`. The literal `-2147483648` is accepted. Values outside that range are rejected with a located diagnostic.

```noria
42
-2147483648
```

Boolean literals:

```noria
true
false
```

Identifier expressions:

```noria
x
```

Function calls:

```noria
add(1, 2)
factorial(n - 1)
```

Parenthesized expressions:

```noria
(1 + 2) * 3
```

## Arithmetic

Supported arithmetic operators:

```noria
+
-
*
/
```

Example:

```noria
fn main() -> i32 {
  return 1 + 2 * 3;
}
```

Operator precedence is supported:

```noria
1 + 2 * 3     // 7
(1 + 2) * 3   // 9
```

Division is signed integer division that truncates toward zero. Integer `+`, `-`, and `*` wrap on overflow. Direct literal division or remainder by zero, `-2147483648 / -1`, `-2147483648 % -1`, and shifts with counts outside `0..31` are type errors. The same invalid operations with computed operands trap at runtime with exit status 70. Valid shifts use counts `0..31` and preserve LLVM's wrapping shift behavior.

## Comparisons

Supported comparison operators:

```noria
==
!=
<
<=
>
>=
```

Comparisons produce `bool`.

```noria
let flag: bool = x >= 10;
let same: bool = "noria" == "noria";
```

`==` and `!=` work on matching `i32`, `f64`, `bool`, or `str` operands. Ordered comparisons (`<`, `<=`, `>`, `>=`) work only on matching `i32` or `f64` operands.

`f64` `==` is IEEE-754 ordered equality: it is false if either operand is NaN.
`f64` `!=` is unordered not-equal: it is true if the values differ or if either
operand is NaN, so `x != x` detects NaN. Ordered comparisons stay false when
either operand is NaN.

## Unary Operators

Unary operators apply to a single operand:

```noria
!   // logical not (bool -> bool)
-   // negation (i32 -> i32 or f64 -> f64)
~   // bitwise not (i32 -> i32)
```

Example:

```noria
fn main() -> i32 {
  let enabled: bool = !false;
  let negated: i32 = -7;
  let inverted: i32 = ~0;
  if enabled {
    return negated + inverted;
  }
  return 0;
}
```

## Logical Operators

Logical operators require `bool` operands and short-circuit:

```noria
&&   // logical and
||   // logical or
```

Example:

```noria
fn main() -> i32 {
  let zero: i32 = 0;
  if false && 1 / zero == 1 {
    return 99;
  }
  return 0;
}
```

The right-hand side is not evaluated when the result is already determined.

## Bitwise Operators and Modulo

Bitwise operators and modulo apply to `i32` operands only:

```noria
&    // bitwise and
|    // bitwise or
^    // bitwise xor
<<   // left shift
>>   // right shift
%    // remainder
```

Example:

```noria
fn main() -> i32 {
  return (60 & 13) | (60 ^ 13);
}
```

## If / Else

`if` conditions must be `bool`.

```noria
fn main() -> i32 {
  let x: i32 = 7;

  if x > 5 {
    return 1;
  } else {
    return 0;
  }
}
```

Branches can also assign variables and continue:

```noria
fn main() -> i32 {
  let result: i32 = 0;

  if true {
    result = 7;
  } else {
    result = 9;
  }

  return result;
}
```

`else if` chains additional conditions:

```noria
[[allvalid]] fn classify(value: i32) -> i32 {
  if value < 0 {
    return 1;
  } else if value == 0 {
    return 2;
  } else {
    return 3;
  }
}
```

## While Loops

`while` conditions must be `bool`.

```noria
fn main() -> i32 {
  let i: i32 = 0;
  let sum: i32 = 0;

  while i <= 5 {
    sum = sum + i;
    i = i + 1;
  }

  return sum;
}
```

## Casts

Use `as` to convert between supported types. Identity casts (`T as T`) are allowed. Cross-type casts are limited to:

- `i32` to `f64`
- `f64` to `i32`
- `i32` to `bool`
- `bool` to `i32`

Example:

```noria
fn main() -> i32 {
  return (7 as i32) + (1 as i32);
}
```

Chained cross-type casts:

```noria
fn main() -> i32 {
  let value: i32 = 42;
  return value as f64 as i32;
}
```

An `f64 as i32` cast truncates toward zero. It traps at runtime if the input is
NaN or infinite, or if its truncated value cannot be represented by `i32`.
For example, `2147483647.5 as i32` produces `2147483647`, while
`2147483648.0 as i32` traps.

Other combinations are rejected:

```text
noria: error: 3:10: typecheck: cannot cast bool to f64
```

## Floats

Floating-point literals use decimal notation with a fractional part:

```noria
2.0
3.14
0.5
```

Arithmetic on `f64` values uses `+`, `-`, `*`, and `/`. Comparisons use the same
operators as integers. `f64` `!=` is true when either operand is NaN; `==` and
ordered comparisons are false when either operand is NaN.

Exponent syntax such as `1e3` is not supported.

Example:

```noria
fn main() -> i32 {
  let result: f64 = 6.0 / 2.0 + 1.0;
  return result as i32;
}
```

## Strings

String literals use double quotes. Supported escape sequences are `\n`, `\t`, `\"`, and `\\`.

```noria
"Hello, world!"
"line one\nline two"
"quote: \" backslash: \\"
```

`str` values can be stored in locals and passed as function parameters:

```noria
[[allvalid]] fn greet(name: str) -> i32 {
  print(name);
  return 0;
}

fn main() -> i32 {
  let message: str = "Hello";
  return greet(message);
}
```

Use `print`, `print_int`, `print_float`, and `print_char` to write to stdout without adding a newline; call `println()` when a newline is needed. For example, `print("A"); print("B");` writes `AB`, and `print_int(7); print(" items");` writes `7 items`. Use `len(s)` to get the byte length of a string as an `i32`. Index a string with `s[i]` where `i` is an `i32`; the result is an `i32` byte value (0–255). Out-of-range indexes, including negatives, trap at runtime. Concatenate strings with `+`; the result is a newly allocated C string (`malloc` + `strcpy`/`strcat`) and owned operands are released. String literals and the default empty string live in the program binary, are immortal and are never freed. Strings from concatenation are heap allocated and uniquely owned: reassignment, scope exit, and `main` return drop the previous value. `let b = a` on `str` locals deep-copies; function parameters borrow the caller's pointer without cloning. Returning a borrowed parameter clones so the caller keeps a valid value. A temporary string is released after it is consumed: `print(a + "!")` and `print_int(("xy" + "z")[2])` drop the concatenation after the builtin or index copies its result, without consuming `a`. `str` values compare with `==` and `!=`. A typed `str` local without an initializer is the empty string, not a null pointer. See [Ownership](#ownership).

## Arrays

Array types are written `[T]` where `T` is a scalar or array element type (for example, `[i32]`, `[str]`, `[[i32]]`). Struct types cannot be used as array elements.

```noria
let values: [i32] = [3, 4, 5, 6];
let names: [str] = ["alice", "bob"];
let empty: [i32] = [];
let grid: [[i32]] = [[]];
```

An empty literal uses a direct expected array type, such as a typed local declaration, function parameter, return value, assignment target, or struct-literal field. When an array literal is checked against `[T]`, each element is checked against `T`, so a nested `[]` is allowed when `T` is itself an array type (`let grid: [[i32]] = [[]];` or `let grid: [[i32]] = [[1], []];`). Unannotated declarations such as `let values = [];` and `let grid = [[]];` are rejected because no element type is known. A typed `[T]` local without an initializer is an empty array, equivalent to `[]`; that header is owned. Use `len(a)` on an array to read its element count as an `i32`. Index an array with `a[i]` where `i` is an `i32`; the result has the element type. Assign through an array index with `a[i] = expr` when the right-hand side matches the element type; a managed occupant is dropped first. Field and nested index chains rooted at a local are the same kind of assignment place: `h.items[i] = expr` and `h.grid[0][1] = expr` store through the shared heap buffer. Arrays of equal length can be added with `+` when the element type itself supports `+` (`i32`, `f64`, `str`, or nested arrays of those); the result is a new owned array and owned operands are released. Length mismatches trap at runtime. Indexing or field-reading a temporary array or struct drops that temporary after the result is copied or cloned. Arrays are heap-allocated and an array value degrades to a pointer at runtime. Passing an array to a function borrows the caller's buffer; callee mutation through `a[i] = ...` is visible to the caller. `let b = a` deep-copies managed arrays (including nested `[str]` / `[[T]]`). Returning an owned local moves its buffer; returning a borrowed parameter clones. Reassignment, scope exit, and `main` return drop the previous owned buffer. Out-of-range indexes, including negatives, trap at runtime. Failed allocations trap. `[bool]` elements are stored with byte stride even though SSA `bool` values are `i1`. See [Ownership](#ownership).

String indexing is read-only; `s[i] = expr` is rejected at type check.

Example:

```noria
[[allvalid]] fn sum(values: [i32], count: i32) -> i32 {
  let total: i32 = 0;
  let index: i32 = 0;

  while index < count {
    total = total + values[index];
    index = index + 1;
  }

  return total;
}

fn main() -> i32 {
  let values: [i32] = [3, 4, 5, 6];
  return sum(values, len(values));
}
```

## Structs

Declare a struct with named fields and semicolon-terminated field types. Field
declarations may be written name-first or type-first. Fields are public by
default; use `private:` and `public:` section labels inside the struct body to
control visibility. A private field is readable, assignable, and initializable
only from functions in the same module as the struct:

```noria
struct Point {
  x: i32;
  i32: y;
}

struct Sequence<T, I> {
  private:
  handle: __rt_ptr;
}
```

Module-private fields are enforced at typecheck time. Access from another module is rejected with a diagnostic such as `typecheck: field 'handle' is private to module 'std::sequence'`. Struct literals must respect the same rule, so ADTs with private fields are constructible only inside their declaring module,  callers use exported constructors such as `sequence_new`.

Construct a struct value with a literal: the struct name followed by `{ field: expr, ... }`. Fields may appear in any order; the compiler stores them in declaration order:

## Generic Structs

Structs may declare type parameters after the name:

```noria
struct Box<T> {
  value: T;
}
```

Use type applications in annotations and struct literals: `Box<i32>`, `Box<i32> { value: 42 }`. When type arguments are omitted from a literal (`Box { value: 42 }`), the compiler infers them from field values. Each concrete application is monomorphized into a specialized struct type such as `Box$s.i32`. Uncalled generic struct templates are not emitted in LLVM IR.

Implementation tags `arr`, `list`, `bst`, and `hashmap` are closed compile-time selectors used only inside type-argument lists (for example `Box<i32, arr>`). They are not runtime types and cannot appear as standalone value types. Each tag participates in specialization keys and mangling (`tag.arr`). Tagged specializations enforce key-type constraints at instantiation time: `bst` keys require `<` and `==` on `i32` or `f64`; `hashmap` keys require `==` and a V2 `hash` on `i32`, `bool`, or `str`. `arr` and `list` impose no key constraints.


```noria
let origin: Point = Point { x: 3, y: 4 };
let flipped: Point = Point { y: 4, x: 3 };
```

Read a field as an rvalue with postfix `.ident`:

```noria
origin.x + origin.y
```

Struct values are first-class aggregates stored in local slots. A typed struct local without an initializer default-initializes each field; managed fields are owned by that local. Copying an ordinary struct (`let b: Point = a;`) copies the aggregate value and recursively deep-clones managed fields, including fields inside nested structs, managed array elements, and standard-library ADTs. Passing an ordinary struct to a function creates the same independent copy, so assigning a parameter field or mutating storage reached through that field does not affect the caller's local. Returning an ordinary struct transfers an independent aggregate value to the caller. `Sequence`, `Dictionary`, and `Set` are standard-library ADTs with explicit borrowed call behavior when passed directly; their representation as structs does not give direct ADT parameters ordinary-struct argument semantics. Mutate a field through a local with postfix assignment; a managed occupant is dropped before the store:

```noria
p.x = 10;
p.y = p.y + 1;
h.items[0] = 50;
```

Example:

```noria
struct Point {
  x: i32;
  y: i32;
}

fn main() -> i32 {
  let origin: Point = Point { x: 3, y: 4 };
  origin.x = 10;
  return origin.x + origin.y;
}
```

## Builtins

Noria provides a small set of builtin functions:

| Name | Arity | Parameters | Return |
|------|-------|------------|--------|
| `print` | 1 | `str` | `void` |
| `print_int` | 1 | `i32` | `void` |
| `print_float` | 1 | `f64` | `void` |
| `print_char` | 1 | `i32` | `void` |
| `println` | 0 | ,  | `void` |
| `sqrt` | 1 | `f64` | `f64` |
| `pow` | 2 | `f64`, `f64` | `f64` |
| `len` | 1 | `str` or array | `i32` |
| `assert` | 1 | `bool` | `void` (only inside a `test`; see [Tests](#tests)) |
| `INVALID` | 1 | a checked local, or a call that can return `INVALID_INPUT` | `bool` (see [Invalid input](#invalid-input)) |

Builtin names are reserved. Declaring a user function whose name matches a builtin
(`print`, `print_int`, `len`, and the rest of the table) is a type error at the
`fn` keyword. Calls always resolve to the builtin; user declarations cannot shadow
them.

`print`, `print_int`, `print_float`, and `print_char` write to stdout without a trailing newline. `println()` is the only builtin that writes a newline.

Example:

```noria
fn main() -> i32 {
  print("Hello, world!");
  println();
  print_int(42);
  print(" items");
  println();
  print_float(3.14);
  println();
  print_char(65);
  println();
  let root: f64 = sqrt(2.0);
  let power: f64 = pow(2.0, 10.0);
  return 0;
}
```

## Expression Statements

A statement may be a call to any void-returning function followed by `;`. Functions and builtins that return a value (such as `sqrt` or `pow`) cannot be used as standalone statements. Other bare expressions are rejected:

```text
noria: error: 2:3: typecheck: expression statement must be a function call
noria: error: 2:3: typecheck: expression statement must call a void function
```

Example:

```noria
fn main() -> i32 {
  print("Hello");
  println();
  return 0;
}
```

## Lexical Scoping

Blocks introduce lexical scopes. Variables declared inside a block are not visible outside it.

```noria
fn main() -> i32 {
  let x: i32 = 1;

  if true {
    let y: i32 = 2;
    x = x + y;
  } else {
    x = 0;
  }

  return x;
}
```

This is invalid because `y` is out of scope:

```noria
fn main() -> i32 {
  if true {
    let y: i32 = 2;
  } else {
    let y: i32 = 3;
  }

  return y;
}
```

Shadowing in nested blocks is supported:

```noria
fn main() -> i32 {
  let x: i32 = 1;

  if true {
    let x: i32 = 9;
    return x;
  } else {
    return x;
  }
}
```

## Comments

Line comments start with `//`. A line starting with `/INV:` or `/ASSUMES:` is not a comment.
`/INV:` states a test's invariant (see [Tests](#tests)), and `/ASSUMES:` states what an
`[[assumevalid]]` function assumes about its inputs (see [Assumed inputs](#assumed-inputs)).

```noria
// this is a comment
fn main() -> i32 {
  return 0;
}
```

## Complete Example

```noria
[[allvalid]] fn adjust(value: i32) -> i32 {
  let result: i32 = value;
  let small: bool = result < 10;

  if small {
    let bonus: i32 = 5;
    result = result + bonus;
  } else {
    let penalty: i32 = 2;
    result = result - penalty;
  }

  return result;
}

fn main() -> i32 {
  let i: i32 = 0;
  let total: i32 = 0;

  while i < 5 {
    total = total + adjust(i * 3);
    i = i + 1;
  }

  return total;
}
```

## Current Limitations

Noria currently does not support:

- user-defined modules or a module search path (only bundled `std::` imports)
- `as` import renaming or glob imports
- `break` or `continue`
- `for` loops
- global variables
- implicit conversions between types
- additional integer types (`i64`, unsigned, or character types)
- float exponent literals (for example, `1e3` does not parse)
- boxed recursive types (trees/graphs as user structs)
- `Sequence<T>` elements that are structs
- `[T]` arrays whose element type `T` is a struct
- nested `Sequence`, `Dictionary`, or `Set` element types
- `?` inside a larger expression that also holds a `str`, array or struct value (store the call
  in a local first)
- checking an `INVALID_INPUT` result anywhere but the statement after it is stored

## Planned changes

These are decided but not implemented. Current behavior is described in the sections above.

- **Required return types outside `helper`.** A function not declared with `helper` that omits its trailing `-> Type` will be a compile error. Today any function may omit it.
- **A `strict` compiler flag for names.** Case folding exists for development speed: while prototyping, errors over trivial capitalization slow you down. A planned `strict` flag will turn case folding off.


## Commands

See the [project overview](README.md#build-and-run) for prerequisites, installation, test, sanitizer, and leak workflows. The compiler-facing commands are summarized here for reference.

Install into a prefix, then invoke `noria` from `PATH`:

```bash
cmake --install build --prefix /usr/local
noria --help
```

Emit LLVM IR:

```bash
./build/noria examples/basic/factorial.noria -o build/factorial.ll
```

Build a native executable:

```bash
./build/noria build -O2 examples/basic/factorial.noria -o build/factorial
./build/factorial
echo $?
```

Build and run a file's tests (see [Tests](#tests)); the exit status is 1 if any test failed:

```bash
./build/noria test examples/basic/unit_tests.noria
```

Emit optimized LLVM IR:

```bash
./build/noria -O2 examples/basic/variables.noria -o build/variables.opt.ll
```

Debug tokens:

```bash
./build/noria --emit-tokens examples/basic/lexer_smoke.noria
```

Debug the parsed AST:

```bash
./build/noria --emit-ast examples/basic/ast_smoke.noria
```

Time each compiler phase (lex, parse, imports, typecheck, monomorphize, ir, then `opt`, `llc` and link for `build`). The times go to stderr, so the output is unchanged:

```bash
./build/noria build --time-phases -O2 examples/basic/factorial.noria -o build/factorial
```

Type-checking errors include source line and column information:

```text
noria: error: 2:10: typecheck: unknown local variable 'missing'
```
