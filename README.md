# Diluvium

<div align="center">

<img src="doc/aloecraft_logo.png" style="height:96px; width:96px;"/>

**Lua for Modern Development**

[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)
[![Repo](https://img.shields.io/badge/github-repo-blue.svg)](https://github.com/Aloecraft-org/diluvium)
[![Lua Version](https://img.shields.io/badge/lua-5.5.1-purple.svg)](https://www.lua.org/)
[![WebAssembly](https://img.shields.io/badge/WebAssembly-Ready-orange.svg)](https://webassembly.org/)

[Try it Online](https://diluvium.aloecraft.org) | [Programmer's Guide](doc/Guide.md) | [Lua 5.5 manual](https://www.lua.org/manual/5.5/)

</div>

## 🚀 **Lightweight & Blazing Fast**

**Diluvium** is a general purpose programming language with modern syntax compiled to one portable bytecode that compiles to WebAssembly, x86_64, ARM64, and more.

It's blazing fast, tiny (~1MiB runtime), launches instantly and runs just about anywhere.

## 🏃🏽‍♀️‍➡️ Try Diluvium in Your Browser

See it in action at [diluvium.aloecraft.org](https://diluvium.aloecraft.org/#repl)

## Quick Links
- [Getting Started](#getting-started)
  - [Option 1. Install](#option-1-install)
    - [Install Diluvium Runtime (DRT) - Linux/MacOS](#install-diluvium-runtime-drt---linuxmacos)
    - [Install Diluvium Runtime (DRT) - Windows](#install-diluvium-runtime-drt---windows)
    - [Install Diluvium - Linux/MacOS](#install-diluvium---linuxmacos)
    - [Install Diluvium - Windows](#install-diluvium---windows)
  - [Option 2. Get Portable Executable](#option-2-get-portable-executable)
    - [Get Portable Diluvium Runtime (DRT) - Linux/MacOS](#get-portable-diluvium-runtime-drt-saves-in-current-directory---linuxmacos)
    - [Get Portable Diluvium Runtime (DRT) - Windows](#get-portable-diluvium-runtime-drt-saves-in-current-directory---windows)
    - [Get Portable Diluvium - Linux/MacOS](#get-portable-diluvium-saves-in-current-directory---linuxmacos)
    - [Get Portable Diluvium - Windows](#get-portable-diluvium-saves-in-current-directory---windows)
  - [When in doubt](#when-in-doubt)
    - [Helpful alias to manage versions - Linux/MacOS](#helpful-alias-to-manage-versions---linuxmacos)
    - [Helpful Powershell Functions to manage versions - Windows](#helpful-powershell-functions-to-manage-versions---windows)
    - [Show Help - Linux/MacOS](#show-help---linuxmacos)
    - [Show Help - Windows](#show-help---windows)
- [What is Diluvium?](#what-is-diluvium?)
  - [Platforms](#platforms)
  - [Do I need Diluvium or DRT?](#do-i-need-diluvium-or-drt)
  - [Language Features](#language-features)

## Getting Started

Diluvium runs without dependencies on all major platforms. It can be installed or downloaded as a portable executable with either of the following options.

[Do I need Diluvium or DRT?](#do-i-need-diluvium-or-drt)

### Option 1. Install

#### Install Diluvium Runtime (DRT) - Linux/MacOS
``` sh
curl -fsSL https://diluvium.aloecraft.org/start | sh
```

#### Install Diluvium Runtime (DRT) - Windows
``` powershell
irm https://diluvium.aloecraft.org/start.ps1 | iex
```

#### Install Diluvium - Linux/MacOS
``` sh
curl -fsSL https://diluvium.aloecraft.org/start-dlua | sh
```

#### Install Diluvium - Windows
``` powershell
irm https://diluvium.aloecraft.org/start-dlua.ps1 | iex
```
Need help deciding?
See: [Do I need Diluvium or DRT?](#do-i-need-diluvium-or-drt)

### Option 2. Get Portable Executable

#### Get Portable Diluvium Runtime (DRT) (saves in current directory) - Linux/MacOS
``` sh
curl -fsSL https://diluvium.aloecraft.org/get | sh
```

#### Get Portable Diluvium Runtime (DRT) (saves in current directory) - Windows
``` powershell
irm https://diluvium.aloecraft.org/get.ps1 | iex
```

#### Get Portable Diluvium (saves in current directory) - Linux/MacOS
``` sh
curl -fsSL https://diluvium.aloecraft.org/get-dlua | sh
```

#### Get Portable Diluvium (saves in current directory) - Windows
``` powershell
irm https://diluvium.aloecraft.org/get-dlua.ps1 | iex
```
Need help deciding?
See: [Do I need Diluvium or DRT?](#do-i-need-diluvium-or-drt)

### When in doubt


#### Helpful alias to manage versions - Linux/MacOS
``` sh
alias get-drt='curl -fsSL https://diluvium.aloecraft.org/get | sh -s --'
alias get-dlua='curl -fsSL https://diluvium.aloecraft.org/get-dlua | sh -s --'
```


#### Helpful Powershell Functions to manage versions - Windows
``` powershell
function get-drt { & ([scriptblock]::Create((irm https://diluvium.aloecraft.org/get.ps1))) @args }
function get-dlua { & ([scriptblock]::Create((irm https://diluvium.aloecraft.org/get-dlua.ps1))) @args }
```

#### Show Help - Linux/MacOS
``` sh
curl -fsSL https://diluvium.aloecraft.org/help | sh
```

#### Show Help - Windows
``` powershell
irm https://diluvium.aloecraft.org/help.ps1 | iex
```

## What is Diluvium?

Diluvium is a **100% backward-compatible** extension of Lua with modern features like string interpolation, regular expressions, null coalescing, security enhancements, and more, without breaking legacy code. 

🔄 **Lua Ecosystem Compatible**

- Works with existing Lua libraries and tools
- Standard Lua code runs unmodified

### Platforms

Download Here: [Github Releases](https://github.com/Aloecraft-org/diluvium/releases)

| Platform	| Diluvium Build	|
| --------	| ----	|
| Linux (Ubuntu, Fedora, CentOS, Arch, etc.)	| diluvium_linux_x86_64_musl |
| MacOS (Apple Silicon M1/M2/M3/M4)	| diluvium_darwin_arm64	|
| MacOS (Intel)	| diluvium_darwin_x86_64	|
| Windows	(64-bit) | diluvium_windows_x86_64.exe	| 
| WASI	(wasmtime 28+ with -W exceptions=y) | diluvium_wasi.wasm |
| WebAssembly (Browser) | diluvium_browser.wasm + diluvium.js |
| Raspberry Pi 3/4/5 (64-bit ARM)	| diluvium_linux_arm64_musl |
| Raspberry Pi Zero (32-bit ARM)	| diluvium_linux_armv7_musl |

### Do I need Diluvium or DRT?

**Diluvium** is the language: one small executable that runs Lua and Diluvium scripts, with a REPL. Pick it if you want a better Lua.

**DRT** is the runtime around the language, and it includes Diluvium. It runs programs sandboxed: `io`, `os` and the network come only from capabilities you grant, through connectors (fs, sql, rest, ssh, ...). It also adds agents, deployments, networking (WebRTC peer-to-peer, WireGuard, SSH, STUN, and a relay if you configure one) and an attachable REPL. Pick it if you're building something that runs, talks to things or deploys.

[Diluvium Runtime (Github)](https://github.com/Aloecraft-org/diluvium-drt)

### Language Features

  * [Interactive Mode (REPL)](#interactive-mode-repl)
  * [String Interpolation](#string-interpolation)
  * [Null Coalescing](#null-coalescing)
  * [Secure Functions](#secure-functions)
  * [Switch](#switch)
  * [Continue](#continue)
  * [Compound Assignment](#compound-assignment)
  * [Defer](#defer)
  * [Safe Navigation](#safe-navigation)
  * [Format Specifications](#format-specifications)
  * [Regular Expressions](#regular-expressions)
  * [With](#with)
  * [Shebangs](#shebangs)

#### Interactive Mode (REPL)

**Colon Commands**
  - Help: `:help`, `:h`, `:?`
  - Clear Screen: `:clear`
  - Exit REPL: `:quit`, `:q`, `:exit`

``` sh
$ diluvium

Diluvium 0.17.4 (Lua 5.5.1) aloecraft.org (C) 2026
Type :h for help, Ctrl-D to exit.
> 
```

**REPL Features:**
- Tab Completion (including through tables and metatable __index)
- Arrow keys navigate line history (`~/.diluvium_history`)
- Cursor word jump with `ctrl+arrow`
- Word delete with `ctrl+backspace`
- Set NO_COLOR to turn highlighting off

#### String Interpolation
```lua
-- Standard Lua works perfectly
local function greet(name)
    return "Hello, " .. name
end

-- So does string interpolation
function greet_modern(name)
    -- String interpolation
    return $"Hello, {name}!"
end
```

#### Null Coalescing
``` lua
-- And null coalescing
local config = user_config ?? default_config

print(nil ?? "hello!")
```

#### Secure Functions

**NOTE:** Secure functions are cryptographically weak but their contents cannot be read by simply opening a text editor.

``` lua
-- Use a tilde (~) to make a function into a secure function*
~function secure_function()
    -- Variable names and variable constants will be encrypted at rest
    password="BUY_SHIB_lol"

    -- That include string literals
    return $"My password is, {password}!"
end
``` 

A compiled chunk stores each distinct string once, so a literal a secure
function shares with ordinary code has a single copy — and it is the
secure function that decides, meaning that copy is hidden everywhere it
is used. Nothing a secure function contains appears in the dump in the
clear, whatever else in the chunk happens to use it.

#### Switch

``` lua
-- The subject is evaluated once, a case can list several values,
-- and there is no fallthrough
switch response_code do
    case 200, 201, 204 then
        print("ok")
    case 301, 302 then
        print("redirected")
    default
        print($"unexpected: {response_code}")
end
```

`switch` is a contextual keyword, so existing code that uses it as a
variable, field or function name keeps working. The one consequence is
that a subject cannot start with `(`, a string or a table constructor --
`switch (x)` is a function call in stock Lua and stays one. Write
`switch x do` (the usual Lua shape, as in `if x then` and `while x do`),
or bind the subject to a local first.

#### Continue

``` lua
-- skip to the next pass of the innermost loop
for _, line in ipairs(lines) do
    if line:sub(1, 1) == "#" then continue end   -- skip comment lines
    process(line)
end
```

`continue` moves to the next iteration: a `while` or `for` re-tests and
takes its step, a `repeat` evaluates its `until`. Any pending `defer` runs
and any to-be-closed variable is closed on the way, exactly as reaching the
end of the block would. Like `switch` and `defer` it is a contextual
keyword, so `continue` keeps working as an ordinary name.

#### Compound Assignment

``` lua
local total = 0
total += 10        -- and -=  *=  /=  //=  %=  ^=
total *= 2
local name = "dil"
name ..= "uvium"   -- concatenation
local flags = 0
flags |= 0x04      -- and &=  <<=  >>=
local port = nil
port ??= 8080      -- assign only when nil
```

The target's prefix is evaluated once, so `t[next_key()] += 1` calls
`next_key` a single time. There is no `~=` form, because `~=` already
means "not equal".

#### Defer

``` lua
local f = io.open("data.txt")
defer f:close()          -- runs however the block exits

do
    defer do             -- a block, when one statement is not enough
        print("cleaning up")
        release(handle)
    end
    risky()              -- even if this raises
end
```

Deferred statements run in reverse order when the block ends, and on
`break`, `goto`, `return`, an error, or `coroutine.close`. `defer` is a
contextual keyword, so existing code using it as a name keeps working.

#### Safe Navigation

``` lua
-- Once something is nil, the rest of the chain is skipped entirely --
-- nothing is indexed, and no call happens
local city = user?.address?.city
local name = config?.profile.display_name    -- plain '.' after '?.' is safe too
handler?.on_event(payload)                   -- not called when handler is nil

-- Pairs naturally with null coalescing
local port = config?.server?.port ?? 8080
```

`?.` and `?[` test for `nil` specifically, not for falsiness, so
`false?.x` still raises exactly as `false.x` does.

#### Format Specifications

``` lua
local pi, items, total, name = 3.14159, 42, 1234.5, "widget"
print($"pi is {pi::%.2f}")           -- pi is 3.14
print($"[{items::%5d}]")             -- [   42]
print($"{items::%#x}")               -- 0x2a
print($"total: ${total::%.2f}")      -- total: $1234.50
print($"[{name::%-10s}]")            -- [widget    ]
```

Everything after `::` is handed to `string.format`, so every directive it
has is available -- width, precision, alignment, `%q`, `%x`, `%e`. It is
`::` rather than `:` because `:` already means a method call, and
`$"{obj:method()}"` keeps meaning exactly that. Without a spec the value
goes through `tostring`, so `nil`, booleans and tables interpolate rather
than raising.

#### Regular Expressions

``` lua
-- a backtick literal is a compiled regular expression, and it is raw:
-- '\d' is the regex escape, not a Lua one
local ymd = `(\d{4})-(\d{2})-(\d{2})`

local y, m, d = ymd:match("shipped 2026-09-06 ok")   -- 2026  09  06
print(ymd:find(line))                                -- span, then captures

-- the library behind it, for a pattern that is not a literal
local re = regex.compile("(\\w+)@(\\w+\\.\\w+)", "i")
print(re:gsub(text, "%2!%1"))
for user, host in re:gmatch(text) do print(user, host) end
```

`find`, `match`, `gmatch`, `gsub` and `split`, shaped like their
`string.*` counterparts and scanning by exactly the same rule, plus
`regex.compile`, `regex.escape`, and `re.source` / `re.flags` /
`re.ngroups` / `re.names`.

The syntax is the RE2/Go subset of PCRE: classes, alternation, greedy and
lazy quantifiers, `{n,m}`, capturing, plain and named groups, anchors,
word boundaries and the `(?i)` `(?s)` `(?m)` flags. Backreferences and
lookaround are **refused by name**, because the engine is a Thompson NFA
simulated with Pike's submatch tracking -- **every match is O(length x
pattern), with no backtracking**. `(a+)+b` against sixty `a`s takes sixty
steps here; a backtracking engine takes longer than the universe has
existed. That is a correctness property in this runtime and not a
performance one: a match runs inside a single C call, so time spent
backtracking is time an agent's instruction budget cannot see.

Matching is byte-oriented, like the rest of Lua's string library, and a
compiled regex is an ordinary table, so an agent can be hibernated while
holding one. [`doc/Guide.md`](doc/Guide.md) has the syntax table, the
limits, and the two places this deliberately differs from Perl.

#### With

``` lua
with f = assert(io.open("data.txt")) do
    for line in f:lines() do process(line) end
end                      -- f is closed here, however the block is left
```

Each binding is a to-be-closed local scoped to the block, so the value
must have a `__close` metamethod. Several bindings close in reverse order.

#### Shebangs

A first line starting with `#` is skipped, as in stock Lua, so a script can be run directly:
``` lua
#!/usr/bin/env dlua
print($"hello from {arg[0]}")
```
``` sh
chmod +x hello.dlua && ./hello.dlua
```
DRT skips the line too, and line numbers in errors stay correct:
``` lua
#!/usr/bin/env -S drt run
```

---
---
---

## **WARNING**: There be dragons here (README out of date beyond this point)

**And coming soon:** 
- decimal literals and a literal-suffix registry
- and more

**Thousands of Isolated Agents, In One Process**

(TODO: This belongs in diluvium-drt)

Every agent is a sealed instance with its own heap, its own capability set, and its
own instruction and memory budget. An idle one costs about **90 KB awake and 1.4 KB
hibernated** — roughly 11,700 per GiB resident, or 750,000 hibernated — and an agent
parked on its inbox can be swapped out to a snapshot and woken by the next message
addressed to it.

Agents buy isolation and concurrency, not parallelism: the swarm layer is
single-threaded and a host supplies its own. [`doc/Benchmarks.md`](doc/Benchmarks.md)
has the measurements and `make swarm_bench` reproduces them.



---

## Quick Start

**[`doc/Guide.md` is the programmer's guide](doc/Guide.md)** — the language additions,
the `msgpack`, `queue`, `endpoint`, `bytes`, `json` and `time` libraries, the shape of a
program that parks on a queue, embedding an instance from C, and running a swarm of them.
Every sample in it was run against the tree.

The `diluvium` binary answers the `host` library itself (files, SQLite,
subprocesses, crypto, the clock) with the rights a Lua script has, so a program
that uses it needs nothing else to run: **[`examples/01-host-calls`](examples/01-host-calls)**.
`require("argcli")` gives a program subcommands, checked flags, `--help` and tab
completion from one table: **[`examples/02-argcli`](examples/02-argcli)**.
To run the same program sandboxed, under capabilities, use
**[`diluvium-drt`](https://github.com/Aloecraft-org/diluvium-drt)** — one binary that
embeds the language and implements the host protocol, with connectors, listeners and
deployment config in Rust over the instance ABI. It reads a `*.host.lua` configuration
unchanged and adds connectors the C host never had (`rest`, `ssh`), so a deployment
moves to it by swapping the binary.

The **generic host** (`host/`, `make build_host`) is the original C implementation of
the same protocol, and is now **deprecated in favour of DRT**. It is still built and
still shipped, so nothing breaks today, but new connector work belongs in DRT.
`doc/Host.md` is the contract both implement; **[`doc/DRT.md`](doc/DRT.md)** covers the
split and what the C host still does that DRT does not yet.

**[`doc/Benchmarks.md`](doc/Benchmarks.md) is what a swarm costs** — agents per
gibibyte awake and hibernated, spawn and wake rates, what a message across a queue is
worth, what happens when more agents exist than fit in memory, and how to turn any of
it into a capacity estimate on your own hardware. `make swarm_bench` and
`make host_bench` reproduce it.

The rest of `doc/` is about building Diluvium rather than using it:
`doc/Messaging.md` is the messaging and swarm design (and §18 the known defects),
`doc/ROADMAP.md` the language and compiler state, `doc/Lab.md` the brief for a REPL
and debugger, `doc/Determinism.md` an open design for a replayable scheduler, and
`doc/audit/` the evidence behind §18.

## Installation Instructions

**Linux (Portable AMD64) Installation**
``` sh
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_linux_x86_64_musl
cp diluvium_linux_x86_64_musl diluvium && chmod +x diluvium
./diluvium
```

**Linux (arm64/Raspberry Pi 3/4/5) Installation**
``` sh
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_linux_arm64_musl
cp diluvium_linux_arm64_musl diluvium && chmod +x diluvium
./diluvium
```

**Linux (32-bit armv7/Raspberry Pi 1/2/Zero/Zero W) Installation**
``` sh
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_linux_armv7_musl
cp diluvium_linux_armv7_musl diluvium && chmod +x diluvium
./diluvium
```

**MacOS (ARM64) Installation**
``` sh
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_darwin_arm64
cp diluvium_darwin_arm64 diluvium && chmod +x diluvium
./diluvium
```

**MacOS (Intel) Installation**
``` sh
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_darwin_x86_64
cp diluvium_darwin_x86_64 diluvium && chmod +x diluvium
./diluvium
```

**Windows Installation**
``` ps
wget https://github.com/Aloecraft-org/diluvium/releases/latest/download/diluvium_windows_x86_64.exe -OutFile diluvium.exe
./diluvium
```

## Interactive Mode

``` sh
diluvium          # syntax highlighting, tab completion, persistent history
diluvium -h       # the options
```

Tab completes names, including through tables and metatable `__index`, so
`string.f` offers `find` and `format`. The arrow keys walk history kept in
`~/.diluvium_history`. Type `help()` for what Diluvium adds to Lua and what
the editor's keys do. Set `NO_COLOR` to turn highlighting off.

Line editing is built in — Diluvium links no readline and depends on
nothing but libc.

## The WASM build

`doc/repl-reference.html` is a working Diluvium REPL in a browser
terminal, and the reference for driving the WASM build: load
`libdiluvium_wasi.wasm`, call `__wasm_call_ctors`, then `repl_eval` for
evaluation (it reports whether input is merely unfinished) and
`repl_complete` for completion.

[diluvium.aloecraft.org](https://diluvium.aloecraft.org) drives that build
in the page. The site lives in `site/` and is built by `./site/build.sh`;
`site/README.md` says how, and how it shares the page with DRT.

**What the artifact contains changed at `5.5.1_build3`, and nothing said
so.** `src/onelua.c` gained `dqueue.c`, `dendpoint.c`, `dmsgpack.c` and
`dv.c`, and `src/wasm_stubs.c` began calling `diluvium_openlibs`. Those
three edits landed in one release and took the browser build from plain
Lua to carrying the instance ABI and the guest messaging libraries.

| in `libdiluvium_wasi.wasm` | 5.4.7_release | 5.5.1_build1 | _build2 | _build3 |
|---|:---:|:---:|:---:|:---:|
| `repl_eval`, `repl_complete` | yes | yes | yes | yes |
| `dv_*` — the instance ABI, 27 exports | — | — | — | **yes** |
| `queue`, `endpoint`, `msgpack` as guest globals | — | — | — | **yes** |
| `dvs_*` — the swarm layer | — | — | — | — |

Measured rather than inferred: each published artifact was downloaded,
read with `WebAssembly.Module.exports`, and then asked `type(queue)` in a
running state.

The `dv_*` set is the whole of `dv.h` — `dv_new`, `dv_load`, `dv_run`,
`dv_resume`, `dv_snapshot`, `dv_restore`, the `dv_queue_*` and
`dv_endpoint_*` families, `dv_set_budget`, `dv_usage`, `dv_exceeded`,
`dv_waitset_get`, `dv_layout`, `dv_register_code`. So a browser host can
run sandboxed instances under an instruction budget and drain their
queues, which is what `doc/Messaging.md` §12.3's npm sketch describes. In
an ordinary `run_lua` state, `queue.declare`, `push`, `len`, `capacity`
and the non-blocking `pop` all work; only the blocking `queue.wait` needs
a host that resumes, which a bare state is not.

`dvs_*` is in no published artifact and will stay that way until somebody
decides otherwise. `dvs.c` is deliberately outside the amalgamation and
the wasi link line is `onelua.o + wasm_stubs.o + analyze.o +
diluvium_api.o` (`Makefile:199`), so the browser has every tier except
the swarm. That is not a decision about wasm — it is a side effect of one
about the amalgamation. See `doc/Lab.md` §1.

## In the browser

`make build_browser` produces `web/diluvium_browser.wasm`, a module a page
drives from JavaScript — run dlua, compile a chunk to bytecode, run the
analyzer — with a small ES module (`web/diluvium.js`) and no framework.

``` js
const dl = await loadDiluvium("./diluvium_browser.wasm");
dl.eval('print($"hi {1+1}")');   // { ok: true, output: "hi 2\n" }
dl.compile("return 1 + 1");      // Uint8Array of bytecode
dl.analyze("local x = 1");       // the analysis report as an object
```

It links `wasi-libc`, so numbers format correctly and the allocator is real
and grows rather than a fixed heap, and it lowers `setjmp`/`longjmp` onto the
wasm exception-handling proposal, so a Lua `error` is caught rather than
trapping the module. It is **not** `diluvium_wasi.wasm` (the wasmtime command
module) and carries no swarm. `web/demo.html` exercises it; `web/README.md`
has the build details and the (podman-free) toolchain.

## Compiler Features

**Bytecode analysis report**

The `-r` flag generates a compiler analysis report. This comes in handy working with bytecode compiled from secure functions.

``` sh
diluvium_compiler -r -o test_analysis.rpt ./test/test_analysis.lua
```

Example Output:
``` json
{
  "functions": [
    {
      "name": "@./test/secure_function.lua",
      "params": 0,
      "vararg": true,
      "upvalues": ["_ENV"],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:2",
      "params": 2,
      "param_names": ["a", "b"],
      "vararg": false,
      "upvalues": ["_ENV"],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:8",
      "params": 1,
      "param_names": ["name"],
      "vararg": false,
      "upvalues": [],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:15",
      "params": 0,
      "vararg": false,
      "upvalues": ["_ENV"],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:23",
      "params": 0,
      "vararg": false,
      "upvalues": ["_ENV"],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:26",
      "params": 0,
      "vararg": false,
      "upvalues": ["_ENV"],
      "returns_table": false
    },
    {
      "name": "@./test/secure_function.lua:34",
      "params": 0,
      "vararg": false,
      "upvalues": ["_ENV"],
      "returns_table": false
    }
  ],
  "globals_after_load": {
    "functions": ["SecureAdd", "SecureGreet", "SecureSecret", "OuterSecure"],
    "variables": ["NormalFunction", "InnerNotSecure"]
  }
}
```
## Loading bytecode you did not compile

**Compiled chunks from a source you do not trust are not safe to run.**
This is Lua's position as much as Diluvium's — Lua has shipped no
bytecode verifier since 5.2 — but it is worth stating plainly here,
because secure functions and the analysis report exist precisely so that
a chunk somebody else compiled can be handed to you.

A corrupt or hostile chunk can reach memory it should not: measured with
`script/fuzz_exec.py`, roughly 7% of single-byte-mutated chunks crash the
interpreter when run, and about a fifth of those are out-of-bounds heap
*writes*. Instructions carry register, constant and upvalue indices that
nothing currently checks against the prototype that owns them, so treat
running untrusted bytecode as equivalent to running untrusted native
code.

The complete mitigation is Lua's own `mode` argument, which refuses
binary chunks outright:

``` lua
local f, err = load(untrusted, "chunk", "t")   -- "t" = text only
-- => nil, "attempt to load a binary chunk (mode is 't')"
```

Inspecting is safer than running. `diluvium_compiler -r` loads a chunk
and describes it without executing it, and the loader itself survives
mutation testing — 30,000 mutated chunks, no crash. That is the intended
way to look at something before you decide to trust it. It is not a
guarantee: safer is not safe.

A load-time verifier that bounds-checks instruction operands is the fix
and is the largest open item on the runtime; `doc/ROADMAP.md` tracks it.
Source `.lua` files are unaffected by any of this.

## Compatibility

What this fork promises, so that "stable" means something specific:

**Source compatibility with stock Lua is absolute.** Every construct
Diluvium adds is a syntax error in stock Lua, and none of them takes a
reserved word — `switch`, `case`, `default`, `defer`, `with` and
`continue` are contextual keywords and stay usable as ordinary names. Lua
code runs
unmodified. This will not change.

**Diluvium's own syntax is settled for the 5.5 line.** The constructs
here are what 5.5 ships; new ones may be added, but what exists keeps its
meaning.

**Bytecode format may change between builds.** A compiled chunk carries a
format byte and loads only into a build carrying the same one, so a stale
chunk is refused rather than misread — recompile and carry on. The
current format is `0x46`; the next change is expected when decimal
literals land. Source is never affected.

**The C API is Lua's**, plus what `diluvium_api.h` adds. Diluvium's
changes to the Lua sources are held to 14 files and checked against
pristine upstream on every build, which is what keeps rebasing onto new
Lua releases tractable.

## Changelog

[`CHANGELOG.md`](CHANGELOG.md) records what changed in each release. It is
generated from [`CHANGELOG.yaml`](CHANGELOG.yaml), which is the source of
truth for the release page and the release mirror alike. A pull request
adds `changelog.d/<name>.yaml` instead of editing it, and a release folds
those in with `script/changelog.py fold` then `generate`.

## Testing (`test/`)

`test/run_tests.sh` runs active tests

### Make targets for testing
``` sh
make test_cases                        # build the debug binary, run everything
make test_one T="strings test_fstrings"  # run named tests
make failing_test_cases                # show what is skipped, and why
./test/run_tests.sh --include-skipped   # run the skipped ones anyway
```

The runner keeps going after a failure and prints a summary, so one broken
test does not hide the state of the rest. It exits non-zero if anything failed.

`make swarm_bench` and `make host_bench` are measurements rather than tests: they
print, they assert no number, and they are deliberately outside CI and outside the
sanitizers — timing under AddressSanitizer measures AddressSanitizer.
[`doc/Benchmarks.md`](doc/Benchmarks.md) says what they do assert, which is progress.