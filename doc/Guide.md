# The Diluvium programmer's guide

Everything else in `doc/` is about *building* Diluvium. This is about *using* it.

Two people read this. One writes **programs** — Lua that runs inside an instance,
holds queues, and parks. The other writes a **host** — C, Rust, Python or JavaScript
that creates instances, moves bytes between them, and owns the clock. Parts 1–5 are
for the first, 6–7 for the second, and 8–9 for both.

Every code sample here was run against this tree before being written down, and the
API shapes come from the source rather than from the design document — where the two
disagree, the source wins and `doc/Messaging.md` §17 records the correction. If a
sample does not work for you, that is a bug in this file; there is nothing aspirational
in it.

```
diluvium script.lua          # ordinary Lua, plus the language in part 1
diluvium --task script.lua    # the coroutine-hosted driver: the program may park
diluvium --queue-host s.lua   # host.* over the queue pair, for a program that answers it
diluvium -i                   # REPL
diluvium_compiler -r f.lua    # static analysis report as JSON, to luac.out
```

**Contents**

1. [The language](#1-the-language)
2. [Messages](#2-messages-msgpack)
3. [Queues](#3-queues)
4. [The shape of a program](#4-the-shape-of-a-program)
5. [Endpoints](#5-endpoints)
6. [Embedding one instance](#6-embedding-one-instance)
7. [Running a swarm](#7-running-a-swarm)
8. [Idioms and traps](#8-idioms-and-traps)
9. [What not to rely on yet](#9-what-not-to-rely-on-yet)

---

## 1. The language

Diluvium is Lua 5.5. Every Lua program is a Diluvium program. What follows is what
it adds, and all of it is optional.

The additions that read as keywords — `switch`, `case`, `default`, `defer`, `with`,
`class`, `extends`, `static`, `super`, `const`, `continue`, `export` — are
**contextual**: they are still ordinary names, so `local switch = 1` and
`t.defer = 2` and `local function with() end` all still compile. That follows the
precedent 5.5 set with its own `global`, and it is checked rather than asserted:
`script/freeness_check.sh` compiles every form here against a pristine Lua 5.5 and
requires it to be refused there and accepted here, for all 25 of them. The cost is
that `switch (x)`, `switch "s"` and `switch {}` stay *function calls*, because they
always were.

### String interpolation

```lua
local name, pi = "world", 3.14159
print($"hello {name}, pi is {pi::%.2f}")   --> hello world, pi is 3.14
```

The `$` prefix is required. `{expr}` takes any expression; `{expr::spec}` passes the
value through `string.format` with that spec, and everything after the `::` is handed
to it unchanged, so every directive `string.format` has is available:

```lua
local total, qty, name = 1234.5, 42, "widget"

$"total: ${total::%.2f}"      --> total: $1234.50      -- money, two places
$"[{qty::%5d}]"               --> [   42]              -- right-aligned in five
$"[{name::%-10s}]"            --> [widget    ]         -- left-aligned in ten
$"{qty::%#x}"                 --> 0x2a                 -- hex, with the prefix
$"{total::%08.2f}"            --> 01234.50             -- zero-padded
$"{name::%q}"                 --> "widget"             -- quoted for re-reading
$"{qty::%.3e}"                --> 4.200e+01
```

It is `::` and not the single `:` other languages use because `:` already introduces
a method call, and `$"{obj:method()}"` has to keep meaning that. The `$` immediately
before `{total::%.2f}` in the first line is an ordinary dollar sign in the literal
text — only `$` *before the quote* opens an interpolated string.

Without a spec the value goes through `tostring`, so `nil`, booleans, tables and
anything with a `__tostring` interpolate rather than raising. Both the `tostring`
and the `string.format` are looked up in `_ENV` rather than in the enclosing scope,
so a local named `tostring` cannot silently change what an f-string means, while a
sandbox that installs its own `_ENV` can.

Write a literal brace as `\{` or `\}`. Every other escape means exactly what it means
in an ordinary string.

### Regular expressions

A backtick literal is a compiled regular expression:

```lua
local ymd = `(\d{4})-(\d{2})-(\d{2})`

if ymd:find(line) then ... end
local y, m, d = ymd:match("shipped 2026-09-06 ok")   --> 2026  09  06
```

The text between the backticks is **raw** — `\d` is the regex escape, not a Lua one,
which is the reason the literal exists rather than `regex.compile("\\d")` everywhere.
Write a backtick inside one by doubling it (`` `a``b` `` is the pattern ``a`b``), and
note that a literal may not cross a line. Because it is a primary expression, calling
a method on one needs no parentheses, unlike a string literal.

The literal is exactly `regex.compile("...")`, so everything below about the library
applies to it, and a pattern is compiled once however often the literal is evaluated
— the compiler keeps a bounded cache keyed by the pattern text. The one consequence
of that desugaring: a malformed pattern is an error where the literal is *evaluated*,
not where the file is compiled.

The engine, the syntax it accepts, and what it refuses are in
[§2, `regex`](#regular-expressions-regex).

### Null coalescing and safe navigation

```lua
local t = {}
print(t.missing ?? "fallback")     --> fallback
print(t?.a?.b, t?["a"])            --> nil   nil
```

`??` short-circuits: the right side is not evaluated when the left is non-nil. `?.`
and `?[` stop at the first nil instead of raising, which is the difference between a
missing optional field and a bug.

### Compound assignment

```lua
local n = 1
n += 4
n *= 3      --> 15
```

`+= -= *= /= //= %= ^= ..= &= |=` and the shifts. There is deliberately **no `~=`**,
because `~=` already means "not equal".

### `switch`

```lua
local function classify (x)
  switch x do
    case 1 then return "one"
    case 2, 3 then return "a few"
    default return "many"
  end
end
```

One `case` may list several values. `default` takes **no `then`** — a wart, but the
real syntax. Cases do not fall through, and the subject is evaluated once and frozen
at entry, so a `case` expression with a side effect cannot change what is being
matched. Nothing runs when no case matches and there is no `default`.

### `continue`

```lua
for _, row in ipairs(rows) do
  if row.skip then continue end
  emit(row)
end
```

`continue` jumps to the next pass of the innermost loop — a `while` or `for`
re-tests its condition and runs its step, a `repeat` evaluates its `until`. It is a
`goto` underneath, to a label each loop plants at that point, so it closes `defer`,
`with` and any other to-be-closed local, and any per-iteration upvalue, on the way
out — exactly as reaching the end of the block does. It compiles to existing
opcodes, so the bytecode format does not move.

It is a contextual keyword, so `continue` is still an ordinary name: a variable, a
field, a call, and even a compound-assignment target (`continue += 1`). A
hand-written `::continue::` label is untouched, because the loop plants its own
label only when the keyword is actually used. One edge is a compile error rather
than a surprise: in a `repeat`, a `continue` that jumps past a local the `until`
then reads is refused by name, the same way an explicit `goto` into a local's scope
is — move the `continue` below that local, or lift the local above the loop.

### `if` and `switch` as expressions

```lua
local function sign (x) return if x < 0 then -1 elseif x > 0 then 1 else 0 end

local code = 404
local kind = switch code
  case 200, 204: "ok"
  case 301, 302: "redirect"
  else "other"
print(kind)                       --> other
```

Both are expressions: they produce a value and go anywhere a value goes — an
argument, a table field, a lambda body, another arm.

The expression forms are spelled differently from the statement forms on purpose,
and the difference is not decoration. An expression must always produce a value, so
`else` is **required** (`'else' is required in a 'switch' expression`) and the word
is `else` rather than `default`; the arms take `:` rather than `then`, and there is
no `end`, because an arm is one expression and ends where it ends. A statement need
not produce anything, so `switch ... do ... end` keeps `then`, `default`, and the
right to match nothing.

`switch` is still an ordinary name. To keep `local switch = 1` and `switch (x)`
working, a `switch` *expression* requires its subject to begin on the same line as
the word; a `switch` on its own at the end of a line is the variable.

### `defer` and `with`

```lua
local function f ()
  defer print("second")
  print("first")
end

with fh = io.open("/dev/null", "r") do
  -- fh is closed at the end of the block, on any exit path
end
```

`defer stat` runs `stat` when the enclosing block ends, however it ends — return,
error, or falling off the end. It desugars to a to-be-closed local, so it survives a
`coroutine.yield` in between and runs at the right time rather than at yield time.
`with name = expr do ... end` binds a to-be-closed local directly, for a value with a
`__close`. Several bindings may be separated by commas.

### Numerals

```lua
print(1_000_000, 1_0.5_5, 0xFF_FF)   --> 1000000  10.55  65535
print(0b1010, 0b1010_0001)           --> 10       161
```

An underscore may go **between digits**, on either side of the point and in the
exponent, in any base. It may not trail (`1_`), double up (`1__0`), sit against
the point (`1._5`) or follow the base prefix (`0x_FF`) — each of those is a
syntax error rather than a number that quietly means something else. A *leading*
underscore is not an error and not a numeral either: `_1` is an identifier, as
it always was. `0b` is binary; there was no binary literal before.

### `const`

```lua
const RATE = 0.05
const A, B = 1, 2

const T = {1, 2}
T[1] = 9          -- fine: the binding is constant, the value is not
```

Assigning to one is a compile error — `attempt to assign to const variable 'A'`
— not a runtime one. It is Lua's `<const>` attribute with a keyword in front of
it, so the same constant-folding applies and there is no runtime cost.

### Functions: defaults, expression bodies, spread

```lua
local function connect (host, port = 8080, tls = true)
  return string.format("%s:%d:%s", host, port, tostring(tls))
end
print(connect("h"))          --> h:8080:true
print(connect("h", 99))      --> h:99:true

local function area (w, h) = w * h     -- an expression body: no return, no end
print(area(3, 4))                      --> 12

local args = {2, 3, 4}
local function four (a, b, c, d) return a, b, c, d end
print(four(...args))         --> 2  3  4  nil
print(four(1, ...args))      --> 1  2  3  4
```

A default is evaluated **per call**, not once at definition, so
`function f (t = {})` gives every call its own table — the opposite of the trap
the same syntax sets in Python. It fires only for a missing or `nil` argument.

`= expr` is a whole body: `function f(a) = expr` is `function f(a) return expr end`.
It works for a `local function`, a global one, a method (`function P:len() = ...`)
and an anonymous one.

`...t` expands a table into an argument list. It is `table.unpack`, spelled where
the arguments are, so it may appear at any position and only the last one expands
to more than a single value.

### Lambdas

```lua
print((|x| x * 2)(21))           --> 42
print((|a, b| a + b)(3, 4))      --> 7
print((|| 42)())                 --> 42

local xs = {3, 1, 2}
table.sort(xs, |a, b| a < b)
```

The body is **one expression**, so a lambda ends where its expression does: in
`{half = |x| x / 2, name = "half"}` the comma belongs to the table, not to the
lambda. That also means `|x| x | y` is a lambda returning a bitwise or — the `|`
inside a body is the operator it always was.

### Destructuring

```lua
local cfg = {host = "h", port = 8080}
local {host, port} = cfg
local {absent} = cfg              --> nil, not an error
local [first, second] = {"a", "b", "c"}
print(host, port, absent, first, second)   --> h  8080  nil  a  b

for _, row in ipairs{{name = "a", n = 1}, {name = "b", n = 2}} do
  local {name, n} = row
  io.write(name, n, " ")                   --> a1 b2
end
```

`{}` takes names out by key, `[]` by position. A name that is not there is `nil`,
which is the rule indexing a table already follows. An empty pattern is refused —
`a destructuring pattern needs at least one name` — because it can only be a typo.
The right-hand side is evaluated once, so `local {a, b} = f()` calls `f` once.

### Slicing

```lua
local list = {10, 20, 30, 40, 50}
print(table.concat(list[2:4], ","))    --> 20,30,40
print(table.concat(list[3:], ","))     --> 30,40,50
print(table.concat(list[:2], ","))     --> 10,20
print(table.concat(list[-2:], ","))    --> 40,50

local s = "hello world"
print(s[7:], s[1:5])                   --> world  hello
```

Both ends are inclusive and either may be left out. A negative index counts from
the end. On a string it slices characters and on a table it builds a new table, so
the original is untouched either way.

It is a metamethod lookup (`__slice`), not a fixed rule, which is why an `array`
slices to a **view** that shares storage while a table slices to a copy. Slicing a
`nil` raises `cannot slice a nil value`, naming the operation rather than the
indexing it desugars to.

### Classes

```lua
class Account
  balance = 0            -- a field default, evaluated per instance
  owner = "nobody"

  function new (owner)
    @owner = owner       -- '@x' is 'self.x'
  end

  function deposit (n)
    @balance += n
    return self
  end

  static function empty () = Account("nobody")

  function __tostring () = "Account(" .. @owner .. ":" .. @balance .. ")"
end

class Savings extends Account
  function deposit (n) = super.deposit(n * 2)
end

local a = Account("bob"):deposit(5):deposit(6)
print(tostring(a))              --> Account(bob:11)
print(Account.empty().owner)    --> nobody
print(dv.isa(a, Account))       --> true
```

Calling the class constructs; `new` is the constructor and takes no explicit
`self`. `static` opts a function out of the implicit `self`, so it is called on
the class. `super(...)` calls the parent's `new` and `super.m(...)` calls the
parent's `m`, both passing `self`.

`@` is `self`, in every spelling: `@name`, `@.name`, `@[k]`, `@:m()`, and `@` on
its own. `@m()` is `self.m()` — a *field* call with no self — which is the same
distinction Lua already draws between `obj.m()` and `obj:m()`. It works in any
method, not only one in a class body.

The desugar is plain metatables, so nothing new entered the object model: a class
*is* a table, an instance's metatable is its class, `Account.__index` is `Account`,
and `getmetatable` and the metamethods behave exactly as they always did.

Three consequences worth knowing.

A field default is re-evaluated **for each instance**, so `items = {}` gives every
instance its own table rather than one shared between them — the mistake a
hand-written class library usually makes once.

A metamethod inherited from a parent is *copied down* at class-creation time,
because Lua looks metamethods up raw and would otherwise not find one on a
grandparent. So an inherited `__tostring` fires whether or not the subclass has a
constructor of its own.

**A parent's field defaults are applied by the parent's constructor**, and that is
the one place the desugar can surprise you:

```lua
class Base
  tag = "base"
  function new () end
end

class Quiet extends Base            -- no 'new' of its own
end
class Loud extends Base
  function new () super() end       -- calls up
end
class Silent extends Base
  function new () end               -- does not call up
end

print(Quiet().tag, Loud().tag, Silent().tag)   --> base  base  nil
```

`Quiet` inherits `Base.new` and so runs its prologue; `Loud` reaches it through
`super()`. `Silent` defines a constructor and never calls up, so `Base`'s defaults
are never applied — the same thing that happens in hand-written Lua when a subclass
forgets to chain, spelled the same way. If a subclass declares `new`, call
`super(...)` from it unless you mean not to.

### `export`

```lua
-- port.lua
export PORT = 8080
export function connect (url) return url .. ":" .. PORT end
local hidden = "not exported"
```

```lua
local m = dofile("port.lua")    -- or require, where 'package' is present
print(m.PORT, m.connect("h"))   --> 8080  h:8080
print(m.hidden)                 --> nil
```

A chunk with any `export` in it returns a table of exactly the exported names, and
they see each other — a function can call another export, and itself. An export is
not a global, and a `local` is not an export.

`export` is only allowed at the top level of a chunk, never inside a function or a
`do` block, and a chunk that exports may not also `return` something of its own.
Both are refused at compile time, by name, because either would make what a chunk
returns depend on where you looked.

### Secure functions

```lua
local ~function hidden (s) return "secret:" .. s end
print(hidden("x"))   --> secret:x
```

A `~function` has its strings and constants obfuscated in the compiled chunk, so
`strings` on a dump finds nothing. **This is obfuscation, not encryption** — recovering
the strings takes reading `ldump.c` and implementing the keystream, which is trivial
for anyone who wants to. It raises the cost from one shell command to an afternoon.
Do not put a credential in one.

---

## 2. Messages (msgpack)

Everything that crosses a queue is msgpack. The `msgpack` library is the only encoder
involved, and it round-trips a Lua value graph.

```lua
local bytes = msgpack.encode({id = 7, tags = {"a", "b"}})
local back  = msgpack.decode(bytes)
```

Integers stay integers and floats stay floats across a round trip — that is a
property the queue layer depends on, not a nicety.

### The one trap that will get you

**An empty table encodes as a map, not an array.**

```lua
('%02x'):format(msgpack.encode({}):byte(1))         --> 80   (map, 0 pairs)
('%02x'):format(msgpack.encode({1,2,3}):byte(1))    --> 93   (array, 3 items)
```

A table is an array if it has at least one element and its keys are exactly
`1..n`; otherwise it is a map. So `{}` is a map, and a list you happened to empty
changes shape on the wire. If the far side cares, say which you meant:

```lua
msgpack.encode(msgpack.as_array({}))   -- 0x90, an empty array
msgpack.encode(msgpack.as_map({1,2}))  -- 0x82, a map with keys 1 and 2
```

This has bitten this project more than once, including a capability list that was
refused as malformed because `caps = {}` arrived as a map.

### Ext codes

```lua
msgpack.ext(0x20, "payload")   -- fine: 0x10..0x7F is yours
msgpack.ext(0x02, "payload")   -- error: "ext code 2 is reserved"
```

Codes below `0x10` are reserved by the registry in §5.5 — decimals, endpoint
references, prototypes, backreferences, closures, threads. They are refused in **both**
directions, including for a wrapper you mutate after construction, so a program cannot
produce bytes that only the runtime is supposed to mean something by.

### Text encodings: `bytes`

`msgpack` is for what crosses a queue; `bytes` is for what a program meets at an
edge — a JWT segment, an HTTP body, a nonce printed for a human — where the
carrier is text, not bytes. It converts, and nothing more:

```lua
bytes.tohex("abc")            --> "616263"
bytes.fromhex("616263")       --> "abc"        (odd length or non-digit: error)

bytes.tobase64("foobar")      --> "Zm9vYmFy"
bytes.frombase64("Zm8=")      --> "fo"

bytes.tobase64url("foobar")   --> "Zm9vYmFy"   (the '-'/'_' alphabet, no padding)
bytes.frombase64url("Zg")     --> "f"

bytes.urlencode("a b/c")      --> "a%20b%2Fc"  (RFC 3986; a space is %20)
bytes.urldecode("a%20b")      --> "a b"        ('+' stays a literal '+')
```

All of them take and return byte strings — a Lua string already is one. It is a
library and not a hostcall on purpose: these are functions of their input and
nothing else, so they need no capability and reach nothing outside the instance.
The decoders are strict about the alphabet and about a truncated final group,
and name the position of a bad byte rather than skipping it; they tolerate a
missing `=` pad and, on `base64url`, expect none. The signing bytes a JWT is
built from are exactly `bytes.tobase64url` of a payload and of a MAC, so a guest
holding `host:crypto/*` (§7) can assemble and read tokens without a codec of its
own.

### Structured text: `json`

`json` is to text what `msgpack` is to the wire — the whole-value codec, for the
edge that speaks JSON rather than a queue.

```lua
json.encode({ ok = true, ids = {1, 2, 3} })   --> {"ids":[1,2,3],"ok":true}
json.decode('{"n": 42, "xs": [1, null, 3]}')  --> { n = 42, xs = { 1, nil, 3 } }
```

Two things to hold in mind, both from Lua rather than from JSON. A table is
encoded as an **array** when its keys are exactly `1..n`, an **object** when they
are all strings, an object when it is empty, and is an **error** otherwise — a
table with a hole or a mix of key kinds has no clean JSON form, and the encoder
says so rather than guessing. And JSON `null` decodes to `nil`, which in an array
leaves a hole exactly as a `nil` always does; a program that must keep null
distinct from absent should check before decoding, or carry that data in
`msgpack`, which has its own null. The decoder reads bytes that may come from
outside, so it is strict — a malformed number, a control byte in a string,
trailing bytes, or nesting past a fixed depth are each refused, not accepted into
a wrong value.

### Regular expressions: `regex`

Lua patterns are not regular expressions and were never meant to be: no alternation,
no grouping of a quantified subexpression, and `%b` and `%f` are not regular at all.
They stay the right tool for `%b()` and for a fixed literal. `regex` is for the other
case — a log line, a header, a route, a config value somebody else wrote, which
usually arrives with a regular expression already written for it.

```lua
local re = regex.compile("(\\w+)@(\\w+\\.\\w+)")   -- or the literal: `(\w+)@(\w+\.\w+)`

re:find("mail bob@example.com now")  --> 6  20  bob  example.com
re:match("mail bob@example.com now") --> bob  example.com
re:gsub("a@b.c and d@e.f", "%2!%1")  --> "b.c!a and e.f!d"   2
re:split("x")                        --> { "x" }
for user, host in re:gmatch(text) do ... end
```

Every function takes the pattern first, so `re:find(s)` and `regex.find(re, s)` are
the same call — and where a pattern is a string rather than a compiled regex, it is
compiled through the same cache, so `regex.find("\\d+", s)` in a loop compiles once.
The result shapes are `string.find`'s and `string.match`'s deliberately: `find`
returns the span and then the captures, `match` returns the captures, or the whole
match when the pattern has none. A group that did not take part — the other side of
an alternation — is `false` rather than `nil`, so `{re:match(s)}` keeps its shape.

`gsub` is `string.gsub`: a replacement string using `%1`..`%9` and `%0`, or a table
indexed by the first capture, or a function called with the captures, and it returns
the count. Its scanning rule is `string.gsub`'s too, to the letter, including the
one that catches people out — a match that ends where the last one ended is not a
match, which is why `regex.gsub("a*", "aaa", "<%0>")` is `<aaa>` and not `<aaa><>`.
That is measured rather than asserted: 67,200 pattern/subject pairs written both
ways agree on `find`, `gsub` and `gmatch`, output and count alike, and
`test/test_regex.lua` keeps a table of the cases that mattered.

The one place the two deliberately part company is `^` in `gmatch`. Lua's manual
says a caret there "does not work as an anchor, as this would prevent the
iteration", so `string.gmatch` treats it as a literal `^`; here it is an anchor
like everywhere else, and a literal caret is `\^`. An anchored `gmatch` therefore
yields at most one match rather than none.

The syntax is the RE2/Go subset of PCRE:

```
literals            .  any byte, and '\n' too under (?s)
[abc] [^a-z]        a byte class; \d \w \s and [:alpha:] work inside it
\d \D \w \W \s \S   digit, word, space, and the complements (ASCII)
\b \B              a word boundary, and not one
\A \z              the start and the end of the subject
^ $                 the same, or a line boundary under (?m)
( ) (?: )           a capturing group, and a plain one
(?<name> )          a named group; (?P<name> ) is the same
|                   alternation, preferring the left branch
* + ? {n} {n,} {n,m}   greedy; a trailing '?' makes it lazy
(?i) (?s) (?m)      ignore case, '.' crosses lines, '^'/'$' per line
\n \t \xHH \.       the usual escapes, and '\<punctuation>' for itself
```

A compiled regex reports what it is: `re.source`, `re.flags`, `re.ngroups`, and
`re.names` (a name-to-number table, when the pattern has named groups).
`regex.escape(s)` quotes a string so it matches literally.

**What it will not do, and why.** Backreferences (`\1`), lookahead (`(?=`), lookbehind
(`(?<=`) and Unicode property classes (`\p{...}`) are refused by name, with the
reason in the message. The first three are not regular languages, and having them
means backtracking; this engine is a Thompson NFA simulated with Pike's submatch
tracking, so **every match is O(length × pattern)** with no backtracking anywhere.
That is not a performance footnote in this runtime. A match runs inside one C call,
and §7's instruction budget charges VM instructions — so an agent that spent four
minutes inside a backtracking matcher would report having spent nothing, and the
budget would be a number that stops meaning anything. `(a+)+b` against sixty `a`s
takes sixty steps here and longer than the universe has existed in PCRE.

The prices, stated rather than discovered:

* **Bytes, not codepoints.** `.` is one byte and `\w` is ASCII, exactly as everything
  else in Lua's string library is. A literal `é` in a pattern still matches, because
  its UTF-8 bytes are matched as bytes; what is not offered is `.` counting one
  character or `\w` meaning a letter in another script.
* **`$` is the end of the subject**, not "the end, or before a final newline" as in
  Perl. Write `\n?\z` for Perl's meaning. Under `(?m)` it is the end of a line.
* **A repeated group that can match nothing** may report a different capture than
  PCRE would — `((?:\s)*)*` over `"  "` leaves group 1 holding `"  "` here and `""`
  in Perl. The overall match is identical; it is the submatch that differs, and RE2
  has the same divergence for the same reason. Such a pattern means the same as
  `(\s*)` anyway.
* **Everything is bounded**, because a pattern is input too: 1024 bytes of pattern,
  512 instructions, 24 capture groups, 48 levels of nesting, `{n,m}` up to 255. Each
  is a refusal with a message, never a truncation.

`regex` is a library and not a hostcall: it is a function of its input, needs no
capability, and reaches nothing outside the instance. A compiled regex is an
ordinary table holding an ordinary string, so an agent can park while holding one
and be hibernated — see `doc/Messaging.md` §10.7 for why a userdata could not.
Every instance is handed it whether it uses it or not, which costs about a
kilobyte of the per-agent figure in `doc/Benchmarks.md`; a compiled pattern costs
its own program on top, a few hundred bytes for an ordinary one.

### Time, in UTC: `time`

Reading the clock is a capability — it is nondeterministic, so it is the
`host:time` connector (§7) and lands in the message log where a replay can
reproduce it. Turning a moment you already have into fields or a string is *not*
nondeterministic, and that is what `time` does, all in UTC:

```lua
time.iso(1786554000)                      --> "2026-08-12T17:00:00Z"
time.parse("2026-08-12T18:00:00+01:00")   --> 1786554000      (the offset applied)
time.fields(0)   --> { year=1970, month=1, day=1, hour=0, min=0, sec=0,
                       wday=5, yday=1 }              (wday 1=Sunday..7=Saturday)
time.of({ year = 2026, month = 8, day = 12, hour = 17 })  --> 1786554000
```

Seconds, not milliseconds — the unit `os.time` and a JWT's `exp` already speak;
`host:time` answers in milliseconds, so divide by 1000 at the boundary. `time.of`
and `time.parse` refuse an impossible date (Feb 29 in a common year, a month past
12) rather than rolling it over.

### Numbers in bulk: `array`

Present only when the build carries the `numeric` feature — `dv_features()` from a
host, or `array ~= nil` from a program. A default build of the interpreter does not
have it; the release builds do.

```lua
local a = array.from{3.0, 1.0, 2.0}
print(array.dtype(a), #a, a[1])        --> f64  3  3.0
print(a:sum(), a:mean(), a:max())      --> 6.0  2.0  3.0
print(table.concat(a:sort():to_table(), ","))   --> 1.0,2.0,3.0
```

An array is typed and flat: `f64`, `i64`, `u8`, or `c128` for a complex pair. One
or two dimensions. `array.from{...}` infers the dtype from the values (one float
makes the whole thing `f64`) and takes an explicit one as a second argument;
`array.new(dtype, d0, d1?)`, `zeros`, `ones`, `arange(dtype, from, to, step?)` and
`linspace(a, b, n)` build one directly. Every function is also a method, so
`array.sum(a)` and `a:sum()` are the same call.

```lua
local a, b = array.from{3.0, 1.0, 2.0}, array.from{10.0, 20.0, 30.0}
print(table.concat((a + b):to_table(), ","))        --> 13.0,21.0,32.0
print(table.concat(a:mul(2):to_table(), ","))       --> 6.0,2.0,4.0
print(table.concat(a:gt(1.5):to_table(), ","))      --> 1,0,1
```

The operators do the obvious elementwise thing. The comparisons are **named calls**
rather than operators — `gt`, `ge`, `lt`, `le`, `eq`, `ne` — because `a > b` on two
arrays has to answer either "a mask" or "a boolean" and Lua's `__lt` must answer the
second. Naming it means a mask is asked for rather than assumed.

```lua
local m = array.arange("i64", 0, 6)
local v = m[3:5]                       -- elements 3..5
print(array.isview(v))                 --> true
v[1] = 99
print(table.concat(m:to_table(), ","))  --> 0,1,99,3,4,5
```

**A slice of an array is a view, not a copy** — it shares storage, and writing
through it writes to the base. That is the opposite of slicing a table, and it is
the point: a column of ten million elements should not be copied to look at a
window of it. `array.copy` when you want the copy, `array.isview` when you need to
know which you are holding.

```lua
local keys = array.from{7, 7, 9}
local vals = array.from{1.0, 2.0, 10.0}
local ids, ngroups = array.group_index(keys)
print(ngroups, table.concat(ids:to_table(), ","))              --> 2  1,1,2
print(table.concat(array.group_sum(vals, ids, ngroups):to_table(), ","))
                                                               --> 3.0,10.0
```

Grouping is two steps on purpose: `group_index` turns keys into dense ids once, and
then any number of `group_sum`/`group_mean`/`group_count`/`group_min`/`group_max`
reductions run against the same ids. Ids are assigned in **first-appearance order**,
not sorted order, so the answer does not depend on how the keys compare.

Also here: `sort`/`argsort`, `where`/`select` for masking, `dot`/`matmul`,
`cumsum`, `var`/`std`, `argmin`/`argmax`, the complex accessors
(`complex`/`real`/`imag`/`conj`/`magnitude`), and the transforms —
`fft`/`ifft`, `rfft`/`irfft`, `ntt`/`intt`, `convolve`/`correlate`.

```lua
local h = array.rfft(array.from{1.0, 2.0, 3.0, 4.0})
print(array.dtype(h), array.size(h))                    --> c128  3
print(table.concat(array.real(h):to_table(), ","))      --> 10.0,-2.0,-2.0
print(table.concat(array.irfft(h):to_table(), ","))     --> 1.0,2.0,3.0,4.0

local c = array.convolve(array.from{1, 2}, array.from{1, 1})
print(array.get(c, 1), array.get(c, 2), array.get(c, 3))   --> 1  3  2
```

`rfft` returns one `c128` array of the half spectrum, not a real/imaginary pair;
`real` and `imag` take it apart. `convolve` picks its own route: two integer arrays
go through the NTT and the answer is **exact**, anything else goes through the FFT.
An integer convolution that would overflow is refused rather than wrapped.

#### The same bits everywhere

This is the reason to reach for `array` rather than a table and a loop. Every kernel
here is *reproducible tier*: the same input gives the same bits on every target this
runtime builds for — x86-64 and aarch64, gcc and clang, `-O0` through `-Os`, native
and WebAssembly.

That is enforced rather than hoped for. Reductions run in a canonical
eight-accumulator order regardless of length, ordering is a total order with NaN
last, group ids come from a fixed 64-bit mix rather than the string hash seed, and
the transcendentals are a vendored libm rather than the platform's.
`test/numeric/corpus.lua` prints 102 lines of raw IEEE bit patterns and CI diffs
them across architectures on every change.

```lua
print(array.bits(array.from{1.0}))             --> 3ff0000000000000
print(array.bits(array.from({1}, "u8")))       --> 01
```

`array.bits` is the exact answer to "did this change", which `print` on a float is
not.

**One limit, and it is IEEE 754's rather than ours.** The standard does not
interpret the sign of a NaN, so a NaN produced by an invalid operation has a
target-dependent sign bit. Every kernel here moves a NaN without touching its bits,
so a program that computes one and then reads its bit pattern reads its target's
choice. Where an answer has to be identical everywhere the NaN is canonicalised
instead of carried — which is why grouping puts every NaN in one group on every
target, and why a program that needs a pinned NaN should build it from its bits with
`string.pack`.

A kernel charges the instruction budget by **element count**, one instruction per 64
elements, checked at a block boundary — not by time. So an instance that exceeds its
budget does so at the same element of the same kernel on every target, which is what
makes replaying a budget-exceeded run mean anything. `dv_numeric_set_max_elements`
caps how many elements one call may touch.

### Reaching the host: `host`

Everything above is pure. The things only a host can do — the clock, a
database, a signature under a key the guest must not hold — are **hostcalls**
(`doc/Hostcall.md`): a request pushed to a queue, answered by whichever
connector the deployment wired, gated by the capability grant. The `host`
library is how a program makes one. It owns the queue pair, the tokens and the
correlation, so a call is just a call:

```lua
local db  = host.sql.open("kv.sqlite")   -- a name inside the granted scope
db.exec("INSERT INTO kv VALUES (?, ?)", "demo", json.encode(record))
local rows = db.query("SELECT v FROM kv WHERE k = ?", "demo").rows
local tok  = host.crypto.jwt_sign({ sub = "u1" }, 60)
local ms   = host.time()
```

The deployment's config grants the sql connector a **scope** — a directory —
and the program names the database it wants inside it, which is where an
application detail belongs. `host.sql.open` is client-side sugar (the name
rides in each call as `args.db`); a name with a separator in it, or one that
resolves outside the scope, is denied, never clamped. Its calls are
dot-calls — `db.exec(...)`, not `db:exec(...)` — and the colon mistake is
caught with a message saying so.

A non-`ok` reply **raises**, with the connector's own sentence in the message —
`host.sql.exec: denied: this program does not hold 'host:sql/exec'; ...` — which
is the readable default: most programs cannot do anything with a refusal except
stop and say why. A program that *expects* one keeps it expressible without
`pcall`: every `sql` call has a `try_` form returning `value, status, detail`
instead, and `host.try(name, args)` is the same escape for any call. Two shapes
to know: `host.crypto.jwt_verify` never raises on a bad token, because
`{valid = false, reason = "signature"}` is an *answer*, and `host.crypto.random`
comes back as hex, two characters per byte. `host.call(name, args, waitms?)` reaches any
connector by name — the typed wrappers are exactly it, spelled out — so a
deployment that wires a connector this runtime predates is not out of reach,
and a capability that lives in another program (a *plugin*, `doc/BUILD8.md`)
arrives through the same call with no new surface at all. The optional third
argument is how long to wait; the library's own default is tuned for a
connector answering out of local state, and a call that leaves the machine is
not that.

`host.capabilities()` answers what this host can do **and** what of it is
yours, keeping the two apart: every entry carries `granted`, so a capability
this deployment wires and this program may not call is still listed, marked
`granted = false`. That is the difference between *"this host cannot do
that"* and *"this host can, and I may not"* — different problems with
different fixes. `doc/Capabilities.md` §1 is why they are separate axes, and
a deployment's `visibility` setting decides what a caller is told exists.
Discovery is itself a capability: grant `host:capabilities/list`.

Files and subprocesses follow the same grammar. `host.fs.read(path)` /
`host.fs.write(path, data, {append=true}?)` work files inside a directory the
deployment granted, exactly as `sql` works databases inside its scope — a
path that says or resolves to outside it is denied, and both directions
refuse past the deployment's byte cap. `host.exec.run(argv, opts?)` runs a
subprocess: `argv` is a vector (a shell only if the program names one),
`{status, stdout, stderr}` is the answer — a nonzero exit included; the
raise is for the deadline or the output cap, either of which kills the
child. Granting `exec` is leaving the sandbox (`doc/Capabilities.md` §5);
the bounds are the deployment's, and they are the point.

`host.call("exit", {code = 2})` ends the program there, with that exit
status (a whole number from 0 to 255; anything else is an `error` and the
program runs on). The `diluvium` binary answers it. A host that does not
answers `denied`, and the program runs on.

What answers is the deployment's business twice over: the connector must be
wired in the `*.host.lua` (§7) *and* the program must hold the grant
(`host:sql/*`, `host:time`, ...), or the reply is `denied` — never an exception
at declare time, never a dropped request. The queues underneath
(`host/calls`/`host/replies`) remain the substrate and the protocol is still
`doc/Hostcall.md`; a program that wants them raw can have them — the library
looks a pre-declared pair up before declaring its own, and allocates its
tokens from `2^30` up so a program's own small integers never collide
(sequential mixing only: one reply queue cannot serve two concurrent
consumers).

**In the `diluvium` binary itself**, nothing else is in the process to drain
`host/calls`, so the binary answers the library directly instead
(`src/dlocalhost.c`). A program there has the rights a Lua script has, so
there is no grant and no scope: `fs` paths and `sql` database names are the
program's own, relative to where it runs, and `exec` runs any program on the
`PATH`. The calls are synchronous, so they need no `--task` and work where a
queue wait cannot, such as a `table.sort` comparator. The rules a deployment
does not set are kept, so a program behaves the same under DRT: one SQL
statement per call, a writing statement refused by `query`, `argv` a vector
and 127 for a program that cannot run, a `timeout_ms` that kills the child's
whole tree. `sql` is SQLite, built into the binary. The signing calls use the
key in `DILUVIUM_CRYPTO_KEY` and derive their subkeys as DRT does, so a token
signed here verifies under a DRT given the same key. What needs a deployment
is refused at once with a reason, not a timeout: `crypto.turn_credential`,
named keys, `host.spawn`. On WASI, `exec` and `sql` are refused too.
`examples/01-host-calls` is one program run both ways. `--queue-host` keeps
the queue pair, for a program that answers its own hostcalls.

### Command lines: `argcli`

`require("argcli")` answers a library that turns a table into a command
line. It is written in Lua (`lib/argcli.lua`) and carried inside the binary,
so it is there wherever `require` is.

```lua
local argcli = require("argcli")
local cli = argcli.command {
  name = "xyz", help = "Does xyz things",
  commands = {
    { name = "cmd_a", help = "The first thing",
      flags = { { "-i", "--ijk", type = "integer", min = 1, max = 10,
                  required = true, help = "How many" } },
      args = { { name = "input", type = "path", kind = "file" } },
      run = function(opts) print(opts.ijk, opts.input) end },
  },
}
return cli:main(arg)
```

A command has `flags`, and either `args` (its positional words) or
`commands` (subcommands, nested as deep as the table goes). A flag with no
`type` is a switch; `string`, `integer`, `number`, `boolean` and `path` take
a value, and `min`, `max`, `choices`, `required`, `default` and `multiple`
check or fill it. `inherit = true` keeps a flag typeable under the command's
subcommands. `-h` and `--help` are reserved at every level and print help
written from the table. A wrong command line prints one sentence naming the
flag and exits with status 2.

A `path` is checked through the host call `fs/stat`: `exists`, `kind`
(`"file"` or `"dir"`), `not_kind`, `readable`, `writable`. A path the host
refuses is reported as outside the program's grant, never as missing. Before
that, every `path` is announced with `fs/claim` (`access = "readwrite"` when
the spec says `writable`), which is where a host that grants by path can
grant a path the person typed. The `diluvium` binary answers yes to all.

`cli:main(arg)` parses, runs the chosen command's `run(opts)` and exits with
what it returns. A sealed program has no `os.exit`, so there `main` asks its
host with the call `exit` (above); under a host that does not answer it, a
status other than zero is raised as `exit status N`. `cli:parse(arg)`
answers `{opts, command, path}` or `nil, {code, text}` for a program that
would rather decide itself.
`xyz --argcli-completions bash` (or `zsh`, `fish`) prints the shell function
that completes commands, flags, choices and paths. `examples/02-argcli` is a
runnable one.

---

## 3. Queues

A queue is a bounded ring of msgpack messages with a name. Handles are integers,
private to the instance that made them.

```lua
local q = queue.declare('work', {capacity = 2, on_full = 'reject'})
queue.push(q, {n = 1})     --> true   "ok"
queue.push(q, 'two')       --> true   "ok"
queue.push(q, 'three')     --> false  "full"
queue.len(q), queue.capacity(q)          --> 2  2
queue.pop(q)               --> {n=1}  "ok"   (a table, decoded)
queue.pop(q)               --> 'two'  "ok"
queue.pop(q)               --> nil    "empty"
```

### `queue.declare(name, opts?)`

| Option | Values | Default |
|---|---|---|
| `capacity` | a positive integer | `64` |
| `on_full` | `"reject"`, `"drop_oldest"`, `"drop_newest"`, `"block"` | `"reject"` |
| `exported` | `true` to let the host read and write it | `false` |
| `direction` | `"both"`, `"guest_write"`, `"guest_read"` | `"both"` |

Bounded is the point: a full queue makes backpressure visible instead of absorbing it
as memory growth. `on_full = "block"` parks the *sender* until space appears, which
means only a program running under a host that can park may use it.

Declaring a name twice is an error rather than a silent reconfigure — re-declaring is
`destroy` then `declare`, and saying so beats a call that sometimes creates and
sometimes mutates.

### The rest of the API

```lua
queue.lookup('work')       -- the handle, or nil if there is no such queue
queue.push(q, value)       -- true,"ok" | false,"full"|"disabled"|"gone"
                           --            | true,"dropped_oldest"
queue.pop(q)               -- value,"ok" | nil,"empty"
queue.wait(list, ms?)      -- id, value, why   (yields; see below)
queue.len(q)               -- messages waiting
queue.capacity(q)          -- the bound
queue.state(q)             -- "enabled" | ...
queue.disable(q)           -- pushes now fail with "disabled"
queue.enable(q)
queue.destroy(q)           -- lookup returns nil afterwards
queue.info(q)              -- name, capacity, len, on_full, direction,
                           -- exported, endpoint
```

`inbox` and `outbox` **already exist** in every instance, declared exported, so the
zero-configuration case needs no code at all. Use `queue.lookup`, not `queue.declare`,
or you will get "already declared" — which is how this was found in practice.

### `queue.wait`

```lua
local id, msg, why = queue.wait({inbox, control}, 5000)
```

Returns **three** values: which handle fired, the message (already decoded and taken
off the queue), and why.

| `why` | Meaning | `id` | `msg` |
|---|---|---|---|
| `"ok"` | a message arrived | the handle | the value |
| `"timeout"` | the timeout elapsed | `nil` | `nil` |
| `"closed"` | a waited-on queue went away | the handle | `nil` |

The timeout is in **milliseconds**, and omitting it means no timeout. There is no
timer in the runtime — the host owns the clock and answers the wait, so a host may
answer a five-second timeout whenever it likes. At most 32 handles; wanting more is a
routing problem, and routing belongs in a program.

The message is *taken* by the wait, not left to be popped: that way a message can
never be reported ready and then lost to another waiter.

---

## 4. The shape of a program

A Diluvium program is a coroutine that stops when it has nothing to do. There are no
threads, no scheduler and no callbacks. The whole idiom is:

```lua
-- 1. declare what you own
local inbox = queue.lookup('inbox')
local log   = queue.declare('log', {capacity = 32, exported = true})

-- 2. set up
local seen = 0

-- 3. loop: park, wake, act
while true do
  local id, msg, why = queue.wait({inbox})
  if why == 'closed' then break end
  seen = seen + 1
  queue.push(log, ('handled %d: %s'):format(seen, tostring(msg.kind)))
end
return 0
```

Run it with `diluvium --task prog.lua`. Without `--task` the program runs on the main
thread, which cannot park, and `queue.wait` will raise rather than yield.

When that program is parked it costs about **46 KB** and no CPU (`make footprint`).
That is the number to plan capacity with: a thousand idle sessions is ~45 MB, ten
thousand ~449 MB.

Three things a program cannot do, and each is deliberate:

- **It cannot push into another program's queue.** Only a host can (`dvs_push`), or an
  endpoint reference can. Part 5 and part 7 are the two ways round it.
- **It cannot learn its own instance id.** Ids belong to the swarm layer. A program
  identifies itself by something it already knows — a name it was given.
- **It cannot limit itself.** A runaway loop never yields, so nothing cooperative can
  stop it. Limits live outside, in the host's budget (part 6).

---

## 5. Endpoints

An endpoint is a queue handle for something that is not in this state. You receive an
opaque *reference* in a message and bind it:

```lua
local id, ref = queue.wait({inbox})
local peer    = endpoint.bind(ref, 'peer')     -- an ordinary queue handle
queue.push(peer, {hello = true})               -- push, len, wait: all unchanged
```

That is the whole trick: a sender cannot tell an endpoint from a local queue, and does
not need to. Where the bytes actually go is the host's business.

```lua
endpoint.status(handle)       -- "live" | "gone"; errors on a non-endpoint handle
endpoint.is_endpoint(handle)  -- true/false. Takes a QUEUE HANDLE, not a reference
```

**You cannot construct a reference.** There is no constructor anywhere, `msgpack.decode`
of hand-made ext `0x02` bytes gives you an inert opaque value that `bind` refuses, and
those bytes cannot be written back out to be laundered through the trusted delivery
path. A reference arrives in a message or you do not have one.

A reference *can* be passed on in a message — a router handing a handler its
destination — as of `v5.5.1_build3`. Before that it silently became a plain
one-element array on the wire.

See §9: while the `debug` library is open to guests, a program holding one real
reference can still forge another, so this is a structuring device and not yet a
security boundary.

---

## 6. Embedding one instance

`dv.h` is self-contained: no `lua.h`, no internal types. The contract tests are written
against it alone, which is how that stays true.

### What an instance is, and is not, allowed to reach

**An instance reaches nothing outside itself unless you ask.** Measured by *calling*
each one rather than testing whether it exists — the `debug` narrowing replaces a
function with a stub that refuses and names a reason, so a `~= nil` check gets the
wrong answer there:

| `cfg.flags` | `os.execute` | `io.popen` | `debug.getregistry` | `debug.sethook` |
|---|---|---|---|---|
| `0` (the default) | refused | refused | refused | refused |
| `DV_FLAG_UNSAFE_STDLIB` | **ALLOWED** | **ALLOWED** | refused | refused |
| `DV_FLAG_UNSAFE_DEBUG` | refused | refused | **ALLOWED** | **ALLOWED** |

The default is the whole model: **an instance reaches outside itself by yielding a
request its host answers.** `queue.wait` is the only thing that implements it today,
and `doc/Determinism.md` calls the general form a hostcall. A program that needs the
time, a file, or anything else from the machine should be handed it through a queue —
§8.3 already says the host owns the clock.

Both flags undo part of that, and both are spelled `UNSAFE` for the same reason.

`DV_FLAG_UNSAFE_STDLIB` puts back `io`, `os` and `package` (and `dofile`/`loadfile`).
**It is scaffolding for programs that predate the sealed default, not a supported
configuration.** Three things stop being true:

- **The instruction budget stops meaning anything.** §9.4 charges VM instructions, and a
  subprocess started by `os.execute` costs none of them — so a program can burn an hour
  of machine time while `dv_usage` reports a few thousand instructions.
- **Replay stops working.** `doc/Determinism.md`'s claim is that a swarm replays because
  every input arrives through the message log. `os.time` and `io.read` do not, and they
  do not cross the seam the analyzer watches — so the swarm is not replayable and
  nothing reports that it is not.
- **The instance stops being a boundary**, which is the obvious reading and the least
  interesting of the three.

```c
dv_config cfg;
memset(&cfg, 0, sizeof(cfg));
cfg.flags = 0;                       /* sealed, and debug already narrowed */
dv_instance *inst = dv_new(&cfg);
```

`DV_FLAG_UNSAFE_DEBUG` hands back the whole `debug` library, for when the program is
your own and you are debugging it.

A snapshot does not cross `DV_FLAG_UNSAFE_STDLIB`: the permanents fingerprint covers the
module tables, so a sealed instance and an unsealed one disagree and `dv_restore`
refuses — a program captured holding `io.open` cannot wake somewhere there is none. It
*does* cross `DV_FLAG_UNSAFE_DEBUG`, because there the names are all still present.

**In a swarm, flags attenuate.** `dvs_allow_unsafe_stdlib` sets the ceiling for the
whole swarm, off by default; the root takes it, and a child inherits its parent's set. A
spawn request carrying `sealed = true` drops the flag for that child — so a supervisor
that needs `os.time` itself can still hand its workers an instance without it. There is
no way to widen, which is §9.3's rule applied to flags.

What an instance gives you unconditionally is **isolation between instances**: separate
`lua_State`s, separate heaps, a budget on each, and a kill that takes the subtree. That
is what makes one-instance-per-client worth doing, and it holds regardless of the flags.

**From a binding.** All three seal by default too, and all three expose the same escape
hatches — a host that cannot set them has no way to run legacy code at all:

```rust
// Rust: a builder, so the switches are not positional booleans.
let inst = diluvium::Config::new().unsafe_stdlib(true).load_source(src, "=legacy")?;
```
```python
# Python: keyword-only, defaulting to the same thing C does.
inst = diluvium.Instance.from_source(src, "=legacy", unsafe_stdlib=True)
```
```js
// JavaScript: options on the existing load call.
const inst = await Diluvium.load(wasm, src, { name: "=legacy", unsafeStdlib: true });
```

Each also takes the `debug` switch — `unsafe_debug` in Rust and Python, `unsafeDebug`
in JavaScript. Note for the wasm build specifically: its WASI shim implements
`clock_time_get` mainly to serve `os.time` and `os.clock`, so without `unsafeStdlib`
that shim has nothing to serve.

```c
#include "dv.h"

dv_instance *inst = dv_new(NULL);
dv_set_budget(inst, 5000000, 4096);           /* instructions, memory in KB */
dv_load(inst, (const uint8_t *)src, len, "=agent");

dv_waitset ws;
memset(&ws, 0, sizeof(ws));
dv_status st = dv_run(inst, &ws);              /* runs until it parks or ends */

while (st == DV_IDLE) {                        /* parked on ws.ids[0..ws.n-1] */
  dv_queue_id q = dv_queue_lookup(inst, "inbox");
  dv_queue_push(inst, q, msgpack_bytes, n);    /* the host encodes */
  st = dv_resume(inst, q);                     /* answer the wait */
}

dv_free(inst);
```

The status is the whole protocol: `DV_OK`/`DV_DONE` finished, `DV_IDLE` parked and
waiting, `DV_ERROR` failed with `dv_last_error(inst)`. `DV_BUSY` means you called
`dv_run` on something already started.

Set a budget **before** `dv_run`; setting one on a running instance is refused, because
a budget that changed mid-flight would make "exceeded" mean nothing. Exceeding it stops
the program with a catchable-looking error and sets `dv_exceeded(inst)`; the count hook
raises rather than yields, so a program cannot ride through it.

`dv_usage`'s instruction count is exact only to the hook's granularity, which is
1000 instructions — so a program that does very little honestly reports `0 insns`. The
memory figure is a high-water mark in KB and is the one to plan capacity with.

The rest of the surface, by job:

| Job | Calls |
|---|---|
| Lifecycle | `dv_new` `dv_load` `dv_run` `dv_resume` `dv_free` |
| Queues | `dv_queue_lookup` `dv_queue_state` `dv_queue_push` `dv_queue_pop` `dv_queue_peek` `dv_queue_release` |
| Waiting | `dv_waitset_get` |
| Limits | `dv_set_budget` `dv_usage` `dv_exceeded` |
| Endpoints | `dv_set_endpoint_handler` `dv_endpoint_allow` `dv_endpoint_queue` `dv_endpoint_close` |
| Snapshots | `dv_snapshot` `dv_restore` `dv_register_code` |
| Misc | `dv_abi_version` `dv_status_name` `dv_last_error` `dv_set_notify` `dv_layout` |

`dv_queue_peek` plus `dv_queue_release` is the zero-copy read: peek gives you a pointer
into the queue, release consumes it. Read the bytes before releasing, and copy anything
you keep — that pointer dies with the message.

To resolve endpoint references, either install a callback with
`dv_set_endpoint_handler`, or pre-authorise specific bytes with `dv_endpoint_allow(inst,
ref, len, token)` and then read the resulting queue with `dv_endpoint_queue(inst,
token)`. Pre-authorising is the only shape available to a host reaching the ABI through
wasm.

Bindings for Rust, Python and JavaScript ship in `bindings/`; the JavaScript one
carries a portable WASI preview-1 host, so a `.wasm` build runs under Node with no
native dependency.

---

## 7. Running a swarm

`libdiluvium-swarm` (`dvs.h`) adds an instance table, one parent link per instance,
capabilities, budget enforcement, and a snapshot cache. It is a separate library: an
app embedding a single sandbox links none of it.

**There is no supervisor type.** A supervisor is a program holding the `"lifecycle"`
capability. Restart policy, backoff, naming, discovery, routing and topology are all
ordinary programs — which, for a system whose programs are generated at runtime, is the
entire point.

### The host

The swarm cannot spawn anything by itself, because spawning means something different
in every environment. You supply three functions:

```c
dvs_host host = {0};
host.create  = my_create;    /* handed a made, loaded, budgeted instance */
host.destroy = my_destroy;
host.drive   = my_drive;     /* advance one step; return 1 to keep it */

dvs_swarm *sw = dvs_new(&host, 64 /* max instances */, 4 /* spawns per step */);
dvs_root(sw, src, len, caps, ncaps, insns, mem_kb, &root);
while (dvs_step(sw) > 0) { /* ... */ }
```

A single-threaded `drive` is one `dv_run` or `dv_resume` — that is a legitimate host,
not a stub. Most deployments do not write one: the **generic host** (`host/`,
`make build_host`) implements the whole protocol from a `*.host.lua` config. To embed
your own, `test/dvs_check.c`'s `host_drive` is the minimal one to copy and
`host/dhost.c` the full one.

**Return something non-NULL from `create` if you want `destroy` to fire at all**:
`release()` guards the destroy callback on `ctx != NULL`, so a host whose `create`
returns `NULL` is never told an instance went away.

### The lifecycle protocol

A program with the capability pushes to `system/lifecycle` and reads `system/events`.
Four operations:

```lua
queue.push(sys, {
  op    = 'spawn',
  code  = source_string,
  caps  = { 'queue:work/*' },                       -- must be an attenuation
  budget = { instructions = 5e6, memory_kb = 512 }, -- nested, as shown
  wake_on_message = true,                           -- optional
})
queue.push(sys, {op = 'kill',      id = child})   -- kills the subtree
queue.push(sys, {op = 'query',     id = child})   -- answered with a 'status' event
queue.push(sys, {op = 'hibernate', id = child})   -- swaps it out to the cache
```

And the events that come back, on the **parent's** `system/events`:

| `event` | Means | `detail` |
|---|---|---|
| `spawned` | the child exists; `id` is its handle | — |
| `exited` | it finished cleanly | sometimes `"killed"` |
| `faulted` | it raised | the error, with a traceback |
| `exceeded` | it hit its budget | which limit |
| `denied` | the request was refused | the capability, or the reason |
| `throttled` | the spawn rate limit; the request stays queued | — |
| `status` | the answer to `query` | `alive insns=N mem_kb=N` |

`faulted`, `exceeded` and `exited` are three events rather than one "it stopped",
because a supervisor's response to each is different.

A fault detail arrives with a traceback in it, so it has newlines — flatten it before
logging:

```lua
local function oneline (s) return (tostring(s):gsub('%s*\n.*', '')) end
```

### Capabilities

A trailing `*` is a prefix wildcard. A bare `"*"` is a **literal name**, deliberately:
otherwise a parent holding `"**"` could grant a child `"*"` and the child would end up
holding everything the parent did not.

Attenuation admits no exceptions. `caps` on a spawn must be implied by what the parent
holds, or the spawn is denied and nothing is created:

```
parent holds  queue:*            child may get  queue:client/alice     ✓
parent holds  queue:client/*     child may get  queue:*                ✗ denied
```

`"lifecycle"` is the one name the swarm layer itself checks, and it checks it at
*drain* time rather than at declare time — a program without it may declare
`system/lifecycle` and write to it all it likes, and nothing will ever read it. There
is no error to catch and work around.

### What it costs

`make swarm_bench` measures it: an idle agent is about 90 KB resident and about
1.4 KB hibernated, a spawn is a few hundred microseconds, a message across a
queue is a few, and `max_instances` costs 1632 bytes a slot whether the slot is
used or not. `doc/Benchmarks.md` has the figures, what they do and do not
include, and the two things worth knowing before designing around hibernation —
that `query` does not wake an agent and a message does, and that the wake buffer
holds sixteen.

### Running one without writing C

The **generic host** (`host/`, `make build_host`) runs a swarm from a supervisor
program plus a typed `*.host.lua` configuration — the drive loop, the roster, the
hostcall pump, and connectors for the clock, SQLite, crypto, files, subprocesses
and an HTTP listener, all in one binary, so a deployment is data rather than C. `doc/Host.md` is its contract and
`host/dhost.c` the code. That is where a real deployment starts; write a host in C
(above) only to embed the swarm in a larger program of your own.

---

## 8. Idioms and traps

Collected from things that actually went wrong.

**Generate a program per unit of work.** A coordinator cannot send its handler a setup
message, so it writes the handler's parameters into the handler's *source* and spawns
that. Use `%q` for every value you interpolate:

```lua
src = template:gsub('@CLIENT@', function () return ('%q'):format(name) end)
```

`%q` produces a Lua-safe quoted literal. Without it, a client name containing a quote
or a newline becomes code. This is the difference between code generation and an
injection hole.

**Code is data.** Hand a program its source over a queue like any other string. A
supervisor does exactly that rather than pasting Lua into Lua.

**A queue must exist before anything can be pushed to it**, and it exists once the
program that declares it has run. So a host cannot push into an instance it has not
driven yet. Drive first, then push.

**Handles are never reused.** A restarted child is a *different instance* with a new
id. A host that caches the first id keeps pushing at a dead handle and gets
`DVS_GONE`, silently, forever.

**A `spawned` event arrives before the child runs an instruction**, so a
`name → id` mapping built from it is always in place before that child's first
message. Rely on that ordering; it is the only one you get.

**Prefer relative timing to absolute steps.** The number of steps a handshake takes is
not a contract.

**Don't skip a msgpack header byte to read a string.** fixstr has a one-byte header,
`str8` has two. "Skip the first byte" works until a string passes 31 characters. Use
the token cursor (`diluvium_mp_open`/`diluvium_mp_read`) in C, or decode properly.

**One `lua_sethook` slot.** If you install your own hook you replace the instruction
budget's count hook and silently disable the budget. Dispatch to both, or don't.

---

## 9. What not to rely on yet

As of `0.15.0`. The full list with its reasoning is `doc/Messaging.md` §18; this is
what it means for code you are writing now.

**Hibernation is on.** This paragraph used to say off-and-stay-off, because the thread
record dropped `u2.funcidx` and an error raised in a *restored* program corrupted
memory. That block is closed — the record carries what it dropped plus the error-handler
slots, a woken instance's budget is re-armed and cumulative, the swarm stamps host
identity when given one (`dvs_set_host_identity`), endpoints survive a snapshot, and a
nested coroutine is refused by name rather than half-captured. `dvs_allow_hibernation`
remains as an opt-out for a deployment that keeps agent state at the application level
and spawns a fresh instance per unit of work — still a fine design: `dv_new` plus
`dv_load` of a small chunk is comparable to `dv_new` plus `dv_restore` of a value graph,
and at 46 KB resident, ten thousand idle instances is about 449 MB.

**A default instance is a boundary, but not one that has been attacked.** `debug` is
narrowed and `io`/`os`/`package` are absent, both by default, so a program reaches
nothing outside itself without the host asking. See part 6 for the measured table.

Understand what that is and is not worth: attenuation, subtree kill and budgets
constrain what a program is *given*, and sealing constrains what it can *reach*, but
neither has been adversarially tested against a determined guest. Profile B in §18.2 is
true rather than aspirational; treat it as a boundary you have reason to trust, not one
that has survived an attack.

**`DV_FLAG_UNSAFE_STDLIB` is scaffolding, and using it costs more than it looks.** It
exists for programs written before the sealed default. Beyond putting `os.execute` back,
it makes §9.4's instruction budget approximate — a subprocess costs no VM instructions —
and it makes the swarm non-replayable, because inputs stop arriving through the message
log. The intended end state is that it has no users: a program that needs the time asks
its host, which is also what makes the answer fakeable and therefore what makes replay
work. `doc/Determinism.md` is where that goes.

**One smaller edge.** Rebinding an endpoint token whose queue was destroyed returns
the destroyed handle and poisons the token permanently — do not `destroy` a bound
endpoint queue and re-bind it. (§10.7's single-thread precondition, which used to sit
in this paragraph as documented-but-unenforced, is now enforced: a program parked
holding a suspended coroutine is refused a snapshot, by name, and snapshots once it
lets the coroutine finish or drops it.)

**No decimals.** Ext `0x01` is reserved for decQuad and unimplemented, so `1.23d`-style
literals do not exist and money is not a solved problem here yet. Numbers are Lua
numbers: 64-bit integers and doubles.
