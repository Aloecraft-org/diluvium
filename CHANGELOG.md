# Changelog

All notable changes to Diluvium are recorded here.

Generated from `CHANGELOG.yaml`, which is the source of truth --
edit that file, then run `script/changelog.py generate`.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Diluvium versions independently of Lua from `0.15.0` on; the fourteen
`5.5.1_build*` releases before it are its history. The repository also
holds upstream Lua's own tags, so a bare `v5.4.7` is Lua's -- Diluvium's
are the tags recorded here, and the Lua base each release embeds is the
`Lua x.y.z` fact on its entry.

## [0.17.5] - 2027-01-02

`v0.17.5` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**`argcli`, a command-line library in plain dlua, is built into the
binary.** `require("argcli")` turns a table into subcommands, typed
and checked flags, `--help` at every level and tab completion, with
nothing installed beside it. The `diluvium` binary answers the host
calls it uses (`fs/stat`, `fs/claim`) and a new `exit {code}`, so a
sealed program can end with a usage error and status 2.

**A host can drive programs by turns and stop them.** `dv_set_turn`
hands control back every n checks and `dv_stop` ends a program from
any thread. A program can no longer hold its host by catching the
error that ends it, or by looping inside its own coroutine or in
code that cannot yield.

The REPL's banner names the Diluvium release, and Ctrl-C on an
empty line says how to leave.

### Added

- `argcli`, a command-line library: `require("argcli")` turns a table into subcommands nested to any depth, short and long flags, typed values (`string`, `integer`, `number`, `boolean`, `path`) checked against `min`, `max`, `choices`, `required` and path conditions, `-h`/`--help` at every level, and tab completion for bash, zsh and fish (`--argcli-completions <shell>`). Written in Lua (`lib/argcli.lua`) and carried inside the binary, so nothing is installed beside it. `diluvium_argcli_source()` hands the text to a host that answers `require` for a sealed instance. `examples/02-argcli` runs it.
- The `diluvium` binary answers the host call `fs/stat`: `{exists, kind, size, readable, writable}` for a path, without reading it. A path that is not there is an answer, and its `writable` says whether it could be created. It also answers `fs/claim` (`{path, access}`), which `argcli` sends for every path argument so that a host granting by path can grant what was typed; the binary has nothing to grant and answers yes.
- The call `exit {code}`, as in `host.call("exit", {code = 2})`, ends a program with that exit status (0 to 255). The `diluvium` binary answers it; a code outside the range is answered `error` and the program runs on.
- `dv_set_turn(inst, n)` hands control back to the host every n checks. The VM makes a check at each loop back-jump and each call to a Lua function, tail calls included, so recursion with no loop is caught too. A check is a counter going down, and no hook runs between turns. `dv_run`, `dv_resume` and the new `dv_continue` return the new status `DV_YIELDED`, and `dv_continue` goes on from the same instruction. A guest's `pcall` or `xpcall` cannot catch it. It is not a budget: nothing ends. Rust: `Config::turn`, `Step::Yielded`, `Instance::continue_turn`.
- `dv_stop(inst)` asks a program to stop, from any thread, while it runs or while it is parked. A running program stops at its next instruction on its own thread, or when its turn runs out. A stop inside a guest `pcall` or `xpcall` still ends it. The call returns the new status `DV_STOPPED`. Rust: `Instance::stop`, `Instance::stopper()` for another thread, `Error::Stopped`.

### Changed

- The REPL opens with `Diluvium 0.17.5 (Lua 5.5.1) aloecraft.org (C) 2026` and `Type :h for help, Ctrl-D to exit.`, in place of `diluvium (lua) 5.5.1`, a second copyright line and `Show help: <:h+enter>`. `diluvium -v` and `luac -v` print the same first line. Lua.org's copyright stays in the binary's identification string. `_VERSION` is unchanged.
- Ctrl-C on an empty REPL line prints `Use :q or Ctrl-D (i.e. EOF) to exit`. With text on the line it still only abandons the line.
- A dev build ships `diluvium_linux_arm64_musl` and `diluvium_compiler_linux_arm64_musl` beside the x86_64 binaries, built and smoke-tested under QEMU as a release does, so a Raspberry Pi or an arm64 server can try one. armv7, macOS, Windows and wasm stay release-only (or a `full` dispatch).
- A pull request records its change as one new `changelog.d/<name>.yaml` (section keys and bullets) instead of editing `CHANGELOG.yaml`. `render md --newest`, which a dev build's notes now use, includes them; `fold` moves them into the newest entry in the release-prep commit, and `release-check --publish` refuses while any are left. Two open PRs no longer conflict in `changelog.json`.
- `argcli`'s `cli:main` asks the host to end the program with the call `exit` when the state has no `os.exit`, so a usage error in a sealed program can be exit status 2 and one sentence under a host that answers the call. Under a host that does not, it raises `exit status N` for a status other than zero, as before. A program whose `main` returned 0 and went on under such a host now ends at `main`, as it always has under the `diluvium` binary.

### Fixed

- The static Linux (musl) binaries and every `luac` now carry the release from `VERSION`, so `_DILUVIUM.version` and the banner name the release there too instead of the Lua base `5.5.1`.
- A program can no longer keep its host from running by catching the error that ends it. A budget error caught with `pcall` and looped on used to raise forever inside one turn; now the program gets the first error, and the next one ends it, and no `pcall`, `xpcall`, `coroutine.resume` or finalizer keeps that one. A stop inside code that cannot yield ends the program the same way.
- A loop in code that cannot yield (an `xpcall` message handler, a `__gc` finalizer, a `table.sort` or `string.gsub` callback, or a coroutine resumed from one) used to freeze a host that drives programs by turns. After 100 turns past a due turn, the program is now ended with an error saying so.
- Memory a program allocates now counts toward its turn, one check per KiB for allocations of 64 KiB or more, so a loop that copies large strings hands back about as often as one that only loops.
- A turn or a stop now reaches the host from a loop inside the program's own coroutine. Before, a program looping in a coroutine it made never handed back its turn, so a host driving programs by turns (DRT's swarm) froze, parent programs included. `coroutine.resume` and the functions `coroutine.wrap` makes now hand the turn on up by yielding their own thread, and the guest sees nothing of it. Code that cannot yield, such as a `table.sort` comparator, a finalizer or a message handler, still cannot hand one back (issue 68).


## [0.17.4] - 2026-11-02

`v0.17.4` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The `diluvium` binary answers the `host` library itself.** A program
that calls `host.fs`, `host.sql`, `host.exec`, `host.crypto` or
`host.time` now runs in plain dlua, with the rights a Lua script has,
and the same file runs under DRT with the capabilities its config
grants. Before this, plain dlua carried the library and nothing
answered it: a call failed at once, or after ten seconds under
`--task`, with no word that it needed DRT.

It also carries what was prepared as 0.17.3, which was never
tagged or published, so this is the first release with it:

**A compiler fix, and corrections to what 0.16.0 said about itself.
Compiling a chunk that uses `export` could write one instruction past
the end of the function's code array: a heap overflow reached from
source text alone, in every release since 0.16.0.**

The dv ABI is still 2. What the fix changes for a program is that
one chunk shape, which could crash the compiler or quietly corrupt
its heap, now compiles cleanly.

The release also ships a new installer, `dlua` as a second name for
`diluvium`, and colon commands in the REPL.

### Added

- **A local host in the binary** (`src/dlocalhost.c`). Each call is
  answered in place, from Lua's own `io` and `os` plus a few C
  primitives Lua lacks: a millisecond and a monotonic clock, the
  platform's random source, directory listing and a subprocess runner.
  The calls are synchronous, so they need no `--task` and work inside a
  `table.sort` comparator. The rules a deployment does not set are
  kept, so a program behaves the same in both: one SQL statement per
  call, a writing statement refused by `sql/query`, `argv` a vector,
  127 for a program that cannot run, and a `timeout_ms` that kills the
  child's whole tree (a process group on unix, a Job Object on Windows).
- **SQLite is built into the binary** (3.50.4, vendored in `src/sqlite`, public domain), so `host.sql` needs nothing installed. The release binaries grow by about 1.1 MB. WASI builds leave it out and refuse `sql` and `exec` with a reason.
- The signing calls (`crypto.hmac`, `jwt_sign`, `jwt_verify`) use the key in `DILUVIUM_CRYPTO_KEY` and derive their subkeys as DRT and the C host do, so a token signed in plain dlua verifies under a DRT given the same key, and the reverse.
- `--queue-host` keeps the queue transport, for a program that answers its own `host/calls`.
- `examples/01-host-calls`, one program run both ways, and a CI step that runs every example as its README says and diffs its output.
- **A spawned child's handle carries its endpoint reference.** On a
  swarm that routes endpoints (drt), `host.spawn` returns `child.ref`
  from the `spawned` event and `child.push(msg)` pushes into the
  child's `inbox` through it; `host.ref(id?)` asks for a reference to
  this instance or a descendant, to hand to another instance in a
  message, which is how siblings meet. On a swarm that does not
  (the C host's `dvs.c`), `child.ref` is nil and `child.push` and
  `host.ref` raise saying so.
- **One installer, shipped as eight assets per release.** `install.sh`
  and `install.ps1` are stamped into `start`, `install`, `get` and
  `help`, each also as `-dlua`, in `.sh` and `.ps1`. `start` installs
  the latest stable release, `install` the release that shipped the
  copy, and `get` only downloads and verifies it into the current
  directory. Releases sit side by side under
  `<prefix>/share/diluvium/versions/<tag>/`, with `list`, `list-all`,
  `check`, `use` and `remove` to manage them.
- An install links `dlua` beside `diluvium`, and writes tab completion for bash, zsh, fish and PowerShell under the prefix. No shell profile is edited; where one is needed the install prints the line to add.
- The REPL answers `:help` (`:h`, `:?`), `:quit` (`:q`, `:exit`) and `:clear`, the same colon commands as `drt repl`, and its banner says how to get help.
- Every merge to `main` publishes a Linux dev build, `v<version>-dev.<n>`, and the installers' `list-all` and `dev` read them from the `release-log` branch. Running "Cut a dev tag" by hand with `full` builds every platform, so a dev build can be tried on Windows and macOS.

### Changed

- What plain dlua cannot answer is refused at once with the reason instead of waiting out a timeout: `crypto.turn_credential` and named keys (no deployment config), `host.spawn` (no swarm; `host.events()` answers nil and `host.children()` nothing).
- Ctrl-L and `:clear` home the cursor and erase below it instead of clearing the whole screen, so VS Code's terminal no longer hides the redrawn line.

### Fixed

- **A root install runs for every user.** The installer built each
  version folder with `mktemp -d`, which makes it 0700, so after
  `curl ... | sudo sh` the bin link pointed into a folder only root
  could enter: other users got "command not found" and a systemd
  `DynamicUser` service failed with 203/EXEC. The folder is now 0755.
  On a machine installed before this, `sudo chmod 755
  /usr/local/share/diluvium/versions/*` repairs it.
- **The Windows installer says when the execution policy blocks the
  completion line it suggests,** and gives
  `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.
- **Page Up, Page Down and other unbound keys no longer type escape
  text into the site's REPL.** A key such as PgUp arrived as
  `ESC [ 5 ~`; the editor dropped the ESC and inserted `[5~`. The
  editor now reads each escape sequence whole and drops the ones it
  has no binding for. PgUp and PgDn scroll the terminal a page, and
  Delete deletes forward. `doc/repl-reference.html` has the same fix.

### Security

- **`export` wrote past the code array.** The module table `export`
  creates is a `NEWTABLE` whose extra-argument slot was patched before
  it was reserved, so whenever that `NEWTABLE` took the last slot of
  the code array the patch wrote four bytes beyond it. The array starts
  at four slots and doubles, so a chunk whose first `export` followed
  exactly two one-instruction statements was enough -- the homepage's
  "Small things that add up" sample is one -- and so were six, fourteen
  and thirty. The value written is fixed, not chosen by the source, but
  it lands in heap memory the compiler does not own: the static musl
  binary segfaults, glibc usually absorbs it in allocator slack, and a
  host compiling guest source in-process carries the corruption either
  way. Where it did not overflow, the slot was left holding a zero
  instruction instead of `EXTRAARG`, which the VM skips, so execution
  was unaffected.

  Affects 0.16.0, 0.16.1, 0.17.1 and 0.17.2; 0.15.1 and earlier have
  no `export`. Fixed by reserving the slot first, as the table
  constructor and `defer` already did. `dv_check` now walks the first
  export across every code-array boundary up to 64 instructions and
  aborts under AddressSanitizer on the unfixed compiler. Every other
  form Diluvium adds was swept the same way under the sanitizer, at
  every position up to 64 instructions, and is clean.

### Known issues

- **The prebuilt binaries do not carry the `numeric` feature**, though
  0.16.0's notes say it is on in the release builds. No release
  workflow sets `NUMERIC=1`, so every artifact on the release page --
  the native binaries, `diluvium_browser.wasm` and the WASI modules --
  is built without it, and `array` is `nil` in them. A build with it is
  `make NUMERIC=1`, or the `numeric` cargo feature through the Rust
  binding. Whether release builds should turn it on is open: it also
  moves `^` and `math` onto the vendored libm, which changes some
  results in their last bit.
- **0.16.0's notes say an ABI 1 snapshot will not restore; it does.**
  Only `dv_new` checks the ABI number. A snapshot's header is checked
  against the runtime fingerprint, the permanents, the capability set
  and the host stamp, and none of those moved: a snapshot taken by
  0.15.1 restores and resumes on this tree, with `numeric` on or off.
  What differs after the restore is `pairs` order over object keys,
  which follows the restoring runtime.
- **`_DILUVIUM.version` reads `5.5.1` in the Linux static and WASI
  builds**, the Lua base rather than Diluvium's own version, because
  `build_linux_static` and `build_wasm` do not pass `DILUVIUM_BUILD`
  and `dlibs.c` falls back to the Lua version. The browser build
  reads Diluvium's version as it should, and per the Makefile so do the macOS
  and Windows builds.
- **§7's own `tags-ignore` snippet does not work**, and the other
  repositories that copy it will hit this: GitHub rejects `tags` and
  `tags-ignore` together for one event. The exclusion is spelled as a
  negative pattern inside `tags:` here instead. §7 is not yet
  corrected. Carried forward from 0.16.1, still true here.
- **A dev build's binary reports the tree's version, not its tag.**
  `DILUVIUM_BUILD` is compiled from the `VERSION` file, so two dev
  builds cut from one tree report the same string. Does not affect
  this release, whose version and tag agree. Carried forward from
  0.16.1, still true here.

### Upgrading

**Nothing to do.** A chunk compiles to the same instructions as
before, except that a chunk using `export` now carries `EXTRAARG`
after its module table's `NEWTABLE` where it carried a zero
instruction the VM skipped. Bytecode compiled by 0.16.0 through 0.17.2
loads and runs here unchanged, the dv ABI is 2, and snapshots cross in
both directions.


## [0.17.2] - 2026-10-02

`v0.17.2` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**One build-script fix for Rust hosts on Windows; the runtime is
0.17.1's.** No file under `src/` has changed, the dv ABI is still 2,
and a program that ran on 0.17.1 runs here identically. What moves
is `bindings/rust/diluvium-sys/build.rs`, for a host that compiles
the C core on a Windows machine rather than cross-building it.

### Fixed

- **`diluvium-sys` builds with a native Windows GCC.** The build
  script canonicalizes the repository root, which on Windows is the
  verbatim `\\?\C:\…` form, and mingw's gcc cannot open that
  (`cc1.exe: fatal error: \\onelua.c: No such file`). The prefix
  comes off before the path reaches the compiler; a UNC path keeps
  its `\\server\share`, and nothing changes elsewhere. Found by
  drt's Windows CI row, which builds this crate on the runner with
  MSYS2's mingw-w64; cross-builds from Linux never saw it.


## [0.17.1] - 2026-09-20

`v0.17.1` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**A version number, and nothing else. The tree is 0.16.1's, which was
0.16.0's: no file under `src/` or `bindings/` has changed since 0.16.0,
the dv ABI is still 2, and a program that ran on either of those runs
here identically.**

The number goes 0.16.1 -> 0.17.1 because 0.17.0 is spoken for. Two dev
builds, `v0.17.0-dev.1` and `v0.17.0-dev.2`, were cut from the branch
carrying the ABI 3 inspection work, before that branch was renumbered
to `release/0.18.0` to keep it clear of the released line. Their notes
describe a break this release does not contain, and a stable `v0.17.0`
sitting under two prereleases that ship different code would read as
the release those prereleases led to. It is not. The released line
takes the next free number instead, and 0.17.0 stays unused.

**A consumer that tracks this repository by git can take this safely.**
That remains the arrangement 0.16.1 set up: the ABI 3 work lives on
`release/0.18.0` and reaches `main` only when it ships, so the released
line can keep moving without welding a spot fix to a breaking change.

### Changed

- **The released line is at 0.17.1.** `VERSION`, `.technoproj` and this
  file move together, as `changelog.py consistency` requires. Nothing
  else moves: the diff against `v0.16.1` is those three plus
  `CHANGELOG.md` and `changelog.json`, which are generated from this
  file.

### Known issues

- **`v0.17.0` does not exist and will not be cut.** The two
  `v0.17.0-dev.*` prereleases are the only tags in that series, and
  they point at commits on the ABI 3 branch, not at anything in the
  released line. Do not read them as previews of this release; the work
  they carry ships as 0.18.0.
- **§7's own `tags-ignore` snippet does not work**, and the other
  repositories that copy it will hit this: GitHub rejects `tags` and
  `tags-ignore` together for one event. The exclusion is spelled as a
  negative pattern inside `tags:` here instead. §7 is not yet
  corrected. Carried forward from 0.16.1, still true here.
- **A dev build's binary reports the tree's version, not its tag.**
  `DILUVIUM_BUILD` is compiled from the `VERSION` file, so two dev
  builds cut from one tree report the same string. Does not affect this
  release, whose version and tag agree. Carried forward from 0.16.1,
  still true here.

### Upgrading

**Nothing to do.** No source file changed between 0.16.0 and this
release, so the binaries differ only in the version string they report.
The dv ABI is 2, unchanged; snapshots, bytecode and every binding work
exactly as they did.


## [0.16.1] - 2026-09-19

`v0.16.1` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The dev-build machinery, and nothing else. The runtime is byte-for-byte
0.16.0's: no source file changed, the dv ABI is still 2, and a program
that ran on 0.16.0 runs here identically.**

This release exists so the released line keeps moving while a breaking
change is developed elsewhere. `doc/ALIGNMENT.md` §7's dev builds were
specified and never wired: no workflow carried a `schedule:` trigger,
`build.yml` had no push trigger and its only caller was `release.yml` on
a `v*` tag, and no `v*-dev.*` tag had ever been cut. Merging ran the
tests and published nothing.

**A consumer that tracks this repository by git can take this safely.**
That is the point of it: the ABI 3 work lives on `release/0.18.0` and
reaches `main` only when it ships, so a spot fix never arrives welded to
a breaking change.

### Added

- **Dev builds and nightlies (`doc/ALIGNMENT.md` §7).**
  `script/dev-tag.sh` allocates the next `v<version>-dev.<n>` from the
  tags that exist rather than from a counter in the tree, so a nightly
  commits nothing and two branches cannot collide; `make dev-tag` prints
  it. `nightly.yml` builds nothing itself -- it allocates a number and
  dispatches `release.yml`, on push to `release/**`, on a cron that
  skips an unmoved HEAD, and on dispatch.

  The counter is global and never reused, so a number names one build
  forever and does not restart when the version base moves.
- **`doc/ALIGNMENT.md` §7 gains "Where a dev build is cut from, and why
  not `main`".** The rule stated generally: a repository other projects
  track by git keeps `main` releasable. A git dependency updates all or
  nothing, so a `main` carrying an unreleased break means a consumer
  wanting a one-line fix can only have it by porting to the break --
  frozen rather than protected, and the two are indistinguishable until
  someone needs the fix.

### Changed

- **`release.yml` branches on the tag suffix.** A `v*-dev.*` tag skips
  the changelog's release-check (a dev build has no entry, by design),
  is always a prerelease, takes its notes from the newest entry, and is
  titled by its tag. `build.yml` gains a `dev` input that skips macOS,
  Windows, the ARM builds and both wasm builds -- one platform, as §7
  asks. A dev build takes about seven minutes against a full release's
  thirty-five.
- **`docker.yml` no longer fires on a dev tag.** An image per nightly is
  noise, and §7's retention argument applies to a registry the way it
  applies to the mirror.

### Known issues

- **§7's own `tags-ignore` snippet does not work**, and the other
  repositories that copy it will hit this: GitHub rejects `tags` and
  `tags-ignore` together for one event. The exclusion is spelled as a
  negative pattern inside `tags:` here instead. §7 is not yet corrected.
- **A dev build's binary reports the tree's version, not its tag.**
  `DILUVIUM_BUILD` is compiled from the `VERSION` file, so two dev
  builds cut from one tree report the same string. Does not affect this
  release, whose version and tag agree.

### Upgrading

**Nothing to do.** No source file changed between 0.16.0 and this
release, so the binaries differ only in the version string they report.
The dv ABI is 2, unchanged; snapshots, bytecode and every binding work
exactly as they did.


## [0.16.0] - 2026-09-17

`v0.16.0` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The numeric round: a typed array tier whose float results are the
same bits on every target, fourteen new syntax forms, and the last of
the ambient nondeterminism a pure program could observe.**

The language gains default parameters, numeral separators and `0b`
literals, `const`, spread, expression-bodied functions, lambdas,
destructuring, `if` and `switch` as expressions, slicing, `export` and
classes -- fourteen forms across three tiers, every one a parse error
in stock Lua 5.5, none of them a reserved word, none of them an opcode.
(`continue` landed in `0.15.1` and is unchanged.)

Alongside it, an `array` type behind the `numeric` build feature, with
kernels whose answers are bit-identical across x86-64, aarch64, wasm
and Windows, and the libm that makes that true of `math` as well. And
two things a program could watch vary from one run to the next that it
no longer can: the order `pairs` visits table, function, userdata and
coroutine keys in, and the result of `^`.

### Added

- **A numeric tier: the `array` type and the kernels over it.** Typed,
  1D and 2D, strided views, `f64`/`i64`/`u8`/`c128`, with elementwise
  and reduction kernels, sorting, grouping, linear algebra, and the
  transforms -- `fft`/`ifft`, `rfft`/`irfft`, `ntt`/`intt`, and
  `convolve`/`correlate`, which goes through the NTT and stays exact
  when both operands hold integers. A slice of an array is a view.

  Behind the `numeric` build feature: off in a default build, on in the
  release builds. `dv_features()` is what a host should ask.
- **Float results that are bit-identical on every target.** The
  reproducible tier is not a promise about a platform, it is a property
  the build enforces: a canonical eight-accumulator reduction order, a
  total order with NaN last, first-appearance group ids, a fixed
  SplitMix64 mix, and openlibm's stage-1 subset vendored under `dv_`
  prefixes so a transcendental does not depend on which libm the
  platform ships -- `math.exp` and its neighbours, and every kernel.
  `test/numeric/corpus.lua` prints 103 lines of IEEE bit patterns and
  CI diffs them across x86-64 and aarch64.

  One limit, stated where the kernels are: IEEE 754 does not interpret
  the sign of a NaN, so a program that computes one and then reads its
  bit pattern reads its libm's choice. Where an answer has to be the
  same everywhere the NaN is canonicalised rather than carried.
- **The `^` operator is one of them.** The vendored libm is installed
  over the `math` table, but `^` compiles to `OP_POW` and never looks
  at `math`, so it reached the platform's `pow` -- which disagrees with
  the vendored one in the last bit on 2,837 of 30,000 sampled pairs.
  Scalar `^`, the array kernel's `^`, and a `^` the compiler folds at
  compile time now all go through `dv_pow`, so two spellings of one
  expression give one answer on one build, and the corpus diffs a line
  for it target against target.
- **`pairs` order is a property of the program, for every key a program
  can make.** A table, closure, full userdata or coroutine used as a
  key hashes by an identity it takes when it is created -- a per-state
  counter -- and not by its address. Stock Lua hashes those by address,
  so under ASLR the same program visited the same keys in a different
  order on every run, and a different order again on every platform:
  the hole the fixed string hash seed closed for string keys, still
  open for every other kind, and silently so. Light userdata and C
  functions have no header to carry an identity and stay by address; a
  light userdata is a host pointer by definition.
- **Tier A syntax.** Default parameters, numeral separators and `0b`
  literals, `const`, spread, and expression-bodied functions.
- **Tier B syntax.** Lambdas, destructuring, `if` and `switch` as
  expressions, slicing, and `export`.
- **Classes.** `class NAME [extends exp] ... end`, with field defaults
  evaluated per instance, `function` methods taking an implicit `self`,
  `static` to opt out, `super(...)` and `super.m(...)`, and `@name` for
  `self.name`. The desugar is plain metatables through `dv.class`, so a
  class is a table and there is nothing new in the object model.
- **`dv_array_adopt`**, the zero-copy handover: a host buffer becomes an
  `array`'s elements with no copy at all, or a string where the feature
  is off. The adopted bytes count against the instance's memory limit
  from the moment it takes them, and a handover the instance cannot
  take is refused with `dv_last_error` set rather than aborting.
- **`test/test_determinism.lua` pins what was always true of
  `math.random`.** The `"DILU"` constant that fixes the string hash
  seed is also what `luaL_makeseed` returns, so a fresh state's first
  draw is the same number everywhere and `math.randomseed()` with no
  arguments does not consult the clock. Nothing in the suite held that;
  now the seed it reports and the first two draws are compared across
  processes and against recorded values.

### Changed

- **`dv_abi` is 2.** `dv_features`, `dv_build`, `dv_array_adopt` and the
  `dv_numeric_*` block are new surface, so a wrapper built against 1
  does not know what it is holding and is refused rather than allowed to
  misread it.
- **`tostring` prints an identity, not an address.** `table: #42`,
  `function: #17`, `thread: #3` -- the same per-state creation counter
  `pairs` hashes by -- rather than `table: 0x55e6db854690`, which was
  a different string on every run and, on Windows, a different shape
  (`%p` there prints no `0x`). A value with no identity to print keeps
  its pointer: light userdata and light C functions, so `tostring(print)`
  is as it was. A `__tostring` metamethod is untouched, and so is
  `string.format("%p")`, which is the way to ask for the address on
  purpose. Hosts read the same number through `lua_objectid`.
- **A table is eight bytes larger on 64-bit targets** (`sizeof(Table)`
  56, from 48). The key identity is a four-byte field, and `Table` was
  the one type with no padding to put it in; closures, userdata and
  threads absorbed theirs.
- **The homepage and `doc/Guide.md` describe this language**, rather
  than one seven forms smaller with no numeric tier.

### Fixed

- **A float prints as `1.5` whatever the host's locale.** `tostring`,
  concatenation, `%s` and `json.encode` went through libc's `%g`,
  which writes the locale's radix mark, so a host that had called
  `setlocale(LC_NUMERIC, "de_DE")` made every guest print `1,5` and
  emit `{"x":1,5}` as JSON -- and `json.decode` read `1.5` back as
  `1`, since `strtod` stops at a `.` there. All four now spell and
  read `.` regardless. `string.format("%f")` is libc's by name and
  keeps the locale's mark.

### Known issues

- **`dv_build()` outlived the counter it reports.** It was added to the
  ABI-2 surface as the `N` in `5.5.1_buildN`; `0.15.1` retired build
  numbers, so it returns a hardcoded value with nothing left to check
  it against. Retire it, feed it the version string, or give the
  counter a source of truth -- an open decision, recorded in
  `doc/Plan-2026-09.md`.
- **An adopted column never reaches the guest.** `dv_array_adopt`
  pushes the value onto the parked thread's stack, and the next
  `dv_resume` drops it: the call is staged for the hostcall reply lane
  (plan 3.1), and that wiring does not exist yet. Harmless -- nothing
  reads the slot -- but a host that adopts a buffer today has handed it
  over to be collected, not delivered. Owner: whoever lands the reply
  path.

### Upgrading

**Nothing to do for a program.** Every new form is syntax that was a
syntax error before, no existing construct changed meaning, and the
bytecode format byte does not move. Two results can differ from
`0.15.1` on the same machine: a `^` between non-trivial floats can move
by one ulp (it used to move by one ulp between machines instead), and a
loop over a table keyed by objects now sees creation order -- a program
that depended on the old order was depending on the allocator. And
`tostring` of a table, function or coroutine reads `table: #N` rather
than `table: 0x...`; a program that scraped the hex out of it was
scraping an address, and `string.format("%p")` still hands one over.

**A host built against dv ABI 1 is refused by `dv_new`, and a snapshot
taken by one will not restore here.** That is the ABI bump doing its
job. Rebuild the host against this `dv.h`; drain or replay snapshots
before upgrading a deployment that holds them.


## [0.15.1] - 2026-09-16

`v0.15.1` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Diluvium versions on its own line now.** Through build14 the version
*was* Lua's -- `5.5.1_buildNN`, three digits that belonged to upstream
and a build counter welded on for everything Diluvium itself had to
say. Fourteen builds of `5.5.1` were fourteen releases with something to
report and no free digit to report it in; `5.5.1_build12p1`, a patch on
a build, is where that finally showed. This release takes Diluvium's own
number -- `0.15`, the fourteen builds carried forward as fourteen
minors -- and `build14` stays the last `_build` release, unrewritten.

The Lua release Diluvium embeds and the bytecode format it speaks are
unchanged, and still recorded: `lua_base` and `bytecode_format` below,
facts you read off the release rather than digits the version is hostage
to. `_DILUVIUM` already drew the same line at runtime -- `.version` is
Diluvium's, `.lua` the base -- so nothing in the language moves.

It also collects the ergonomics work that landed since build14.

### Added

- **`continue`, in every loop form.** A contextual keyword like `switch`
  and `defer`: it skips to the next iteration of the enclosing `while`,
  `repeat`, numeric `for` or generic `for`, closing any to-be-closed
  variables and running `defer` blocks on the way out. It stays an
  ordinary identifier everywhere it is not the first word of a statement,
  so `continue = 1` and `t.continue` keep working.
- **`_DILUVIUM`, a version global.** A table the runtime installs:
  `version` is Diluvium's own (`0.15.1`), `lua` the Lua base it forks
  (`5.5.1`), and `bytecode_format` the `LUAC_FORMAT` byte. The split
  between `version` and `lua` is the one this release draws in the
  version scheme -- what is Diluvium's, and what is recorded about Lua.
- **A browser build with a real allocator.** `diluvium_browser.wasm` and
  the dependency-free `diluvium.js` loader run the language, compiler and
  analyzer in a page over wasi-libc, so numbers format correctly, the
  allocator is real and grows, and `pcall` catches rather than trapping
  the module. See `web/README.md`.
- **Docker images.** A CLI image (the interpreter and compiler as static
  musl binaries) and a browser-demo image (the wasm served as a page),
  both built from source, with a workflow to publish them to GHCR. See
  `docker/README.md`.

### Changed

- **Release artifact names follow the shared Aloecraft scheme.** The
  static Linux binaries drop the `static` link-mode token for the `musl`
  libc slot, and take the `arm64`/`armv7` arch spelling:
  `diluvium_linux_static_x86_64` is now `diluvium_linux_x86_64_musl`, and
  the same for the `_compiler`, `_host` and `_rest_plugin` binaries and
  the aarch64/armv7l builds. The macOS, Windows and wasm names already
  conformed. See `doc/ALIGNMENT.md` §4; releases already published keep
  the names they shipped with.
- **`BUILDINFO.txt` records the tag, branch and Lua compatibility
  facts.** Every release already shipped a build manifest; it now carries
  `tag` and `branch` alongside `commit` and `built`, and a Compatibility
  block naming `lua_base` and `bytecode_format` -- the same facts the
  changelog entry records, read by name off the release rather than off
  the version string (doc/ALIGNMENT.md §5).

### Removed

- **The old `libdiluvium_wasm_unknown.a` "Browser" download.** A ~9 MB
  freestanding archive with a bump allocator and stubbed libc; the real
  `diluvium_browser.wasm` above replaces it.

### Upgrading

No format movement: `LUAC_FORMAT` stays `0x46`, `DV_ABI_VERSION` stands,
and a snapshot crosses build14 and 0.15.1 in both directions. What
changes is spelling. The release tag is `v0.15.1`, not `v5.5.1_build15`;
`_DILUVIUM.version` reads `0.15.1`; and the Lua base is `_DILUVIUM.lua`
rather than welded into the one version string. A consumer that parsed
`5.5.1_buildNN` off a Diluvium tag keeps working for the releases already
published and needs a branch for `0.15.x`-shaped tags going forward.

(`v0.15.0` was tagged first, for the same tree; a stuck tag ref meant CI
could not cut a release for it, so `0.15.1` is the published cut. The
`v0.15.0` tag carries no release.)


## [5.5.1_build14] - 2026-09-12

`v5.5.1_build14` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**`DV_FLAG_TEXT_ONLY` now covers the guest's own `load`.**
The flag refused a precompiled chunk at `dv_load` and nowhere else, so
a program running under it could still hand `load` a binary chunk --
the same bytes entering the same VM by a second door, one the host
that asked for source only was not watching. That is the whole of this
release: build13's content plus one fix, no new surface, no ABI or
format movement.

### Changed

- **The Rust binding's `Config::text_only` no longer documents the
  defect as the design.** Its doc comment said the flag "binds
  `dv_load` and not the program's own `load()`", which was an accurate
  description of the hole. It now says both doors, and names the
  `load(string.dump(f))` casualty. Comment only; the crate passes the
  flag through and always did.

### Security

- **`DV_FLAG_TEXT_ONLY` did not reach the guest's own `load`.** The flag
  exists because the loader's operand checks are not a verifier -- Lua
  5.1 shipped a fuller one and still had escapes -- so a host that did
  not compile the bytes can refuse precompiled chunks outright. It
  refused them at `dv_load` only. The guest's `load` took a binary
  chunk regardless, and a guest can make one with `string.dump` or out
  of a string literal, so "source only" held at one door and not the
  other. `dlibs.c` had said as much in a comment beside `seal_base`,
  filed it under this flag, and left it; this is the flag's answer.

  `dv_new` now maps the flag to `DILUVIUM_GUEST_TEXT_ONLY`, and
  `diluvium_openguestlibs` replaces `load` with a closure over the real
  one that forces the mode to `"t"`. A wrapper rather than an edit to
  `luaB_load`, so `lbaselib.c` stays the stock file and merging a
  future Lua release stays a merge of upstream's diff. It applies
  sealed or not: a host sets the flag because it did not compile the
  bytes, which is as true of an unsealed instance as of a sealed one,
  and the stdlib seal already has its own flag.

  `text_only_reaches_the_guests_own_load` in `test/dv_check.c` holds
  it. The chunk it feeds `load` is built with `string.dump`, so the
  bytes are well-formed and made by this very VM -- a malformed chunk
  would be caught by the loader's own checks and prove nothing -- and
  the second half asserts that without the flag a dump still loads,
  which is stock Lua and stays.

  What it does not close: under `DV_FLAG_UNSAFE_STDLIB` the `package`
  searchers can still reach a precompiled *file*. That flag's own
  documentation is that an instance carrying it stops being a
  boundary, so closing one hole in a wall that has a door would be
  tidying. Recorded so that "both doors" is not read as "every door".

### Known issues

- **Carried forward from 5.5.1_build12p1, because it is still true: a
  guest that catches its budget error in a loop still spins.** build12p1
  bounded the *work* a guest can do past its budget; it did not make the
  error uncatchable and does not return control to the host.

  ```lua
  while true do pcall(function() while true do end end) end
  ```

  still never leaves `dv_run` -- each catch buys `DV_HOOK_STEP`
  instructions and the loop repeats. Lua has no uncatchable error.
  Closing it needs a `pcall`/`xpcall` that refuses to catch once
  `exceeded` is set, which is a core-file patch and so a
  `CORE_PATCH_ALLOWLIST` decision, or a process-level watchdog, since a
  host inside `dv_run` has no way in. The practical bound today is
  operational: run the host under a supervisor that restarts it, and
  alert on the restart count rather than absorbing it.

### Upgrading

Nothing to do for a host, and no format movement. `DV_ABI_VERSION`
stands, `LUAC_FORMAT` stays `0x46`, and the snapshot permanents
fingerprint is unmoved: it is a hash over the sorted *names* the
permanents walk finds, `load` keeps its name and only the function
under it changes, so a snapshot crosses build13 and build14 in both
directions. The restoring runtime's `load` is the one a woken program
gets, which is the behaviour to want.

One behaviour change, and only under the flag: `load(string.dump(f))`
is refused, a round trip through bytecode the VM produced itself. That
is deliberate. Nothing can tell that string from one a program
assembled byte by byte, so a host that asked for source gets source;
`string.dump` itself still works and its output still crosses a queue
to a host that wants it. A program that relied on reloading its own
dump under `DV_FLAG_TEXT_ONLY` was relying on the defect. A host that
does not set the flag sees stock Lua, as before -- and that includes
every instance in a swarm, and so `diluvium-host`: the swarm layer's
one flag authority is `dvs_allow_unsafe_stdlib`, which never sets this
one. The Python binding's `from_source` and the JS binding's default
(`allowBytecode: false`) do set it, so programs under those see the
change.


## [5.5.1_build13] - 2026-09-06

`v5.5.1_build13` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Regular expressions, at the language level and as a library.**
A backtick literal is a compiled regular expression -- `` `(\d+)-(\d+)` ``
-- and `regex` is the library behind it, with `find`, `match`, `gmatch`,
`gsub` and `split` shaped like their `string.*` counterparts. The engine
is a Thompson NFA with Pike's submatch tracking, so every match is
linear in the subject and nothing backtracks: `(a+)+b` against sixty
`a`s takes sixty steps rather than longer than the universe has existed.
That is a correctness property here and not a performance one -- a match
runs inside one C call, where the instruction budget cannot see it.

### Added

- **The `regex` library.** Compiled regular expressions as ordinary Lua
  values:

  ```lua
  local re = regex.compile("(\\w+)@(\\w+\\.\\w+)")
  re:find("mail bob@example.com now")   --> 6  20  bob  example.com
  re:gsub(text, "%2!%1")
  for user, host in re:gmatch(text) do ... end
  ```

  The pattern comes first in every function, so `re:find(s)` and
  `regex.find(re, s)` are one call, and a string pattern is compiled
  through a bounded cache rather than on every call. Result shapes are
  `string.find`'s and `string.match`'s, and the scanning rule is
  `string.gsub`'s to the letter -- a match that ends where the last one
  ended is not a match -- so `regex.gsub("a*", "aaa", "<%0>")` is
  `<aaa>`, exactly as the Lua-pattern version is.

  Syntax is the RE2/Go subset of PCRE: classes, alternation, greedy and
  lazy quantifiers, `{n,m}`, capturing, plain and named groups, anchors,
  word boundaries, and the `(?i)` `(?s)` `(?m)` flags. Backreferences,
  lookahead, lookbehind and `\p{...}` are refused **by name, with the
  reason**, because none of them can be had at O(length x pattern).
  `doc/Guide.md` has the syntax table, the limits (all refusals, never
  truncations) and the two places this deliberately differs from Perl.
- **A regex literal.** `` `\d+` `` is `regex.compile("\d+")`, with the
  text taken raw -- which is the point, since `"\d"` is not a valid Lua
  string escape and every pattern would otherwise be written doubled.
  Double a backtick to include one; a literal may not cross a line.

  It is a *primary* expression, so `` `\d+`:match(s) `` needs no
  parentheses. It is a backtick and not `r"..."` because `r"..."` is a
  function call in stock Lua, and every construct this fork adds has to
  be a syntax error there.
- **`test/test_regex.lua`**, 112 checks, in `test/run_tests.sh`. It pins
  the two properties that are easy to lose: that the scanning rule still
  agrees with `string.gsub` and `string.gmatch` case by case, and that
  the patterns which make a backtracker explode still return in
  microseconds. `test/dsnap_check.c` gains the round trip that says a
  compiled regex survives hibernation.

### Changed

- **The snapshot permanents set gained `regex`.** `DS_MODULES` names its
  module functions, and `dregex.mt` names the shared metatable -- for the
  same reason `dendpoint.refmt` is named: a regex is recognised by
  rawequal against that table, so a copy restored by content would be a
  regex every method refused to run. The consequence for existing
  snapshots is under "upgrading".
- **A compiled regex is a table holding a byte string**, not a userdata,
  and that is forced rather than chosen: `dsnap.c` refuses to capture a
  userdata (10.7 item 2), so an engine that put its compiled program in
  one would have made any agent holding a regex uncapturable -- the exact
  shape hibernation exists for. The simulator therefore reads a program a
  Lua program could have written, and bounds-checks every operand: a
  forged program fails to match rather than reaching memory.
- **What it costs an instance: about a kilobyte.** Every guest is handed
  the library whether it uses it or not, and doc/Benchmarks.md counts
  memory per agent, so the number is measured rather than waved at: a
  parked instance moves from 82 KB to 83 KB under `make footprint`. The
  method set is the module table itself rather than a second table of
  closures over the same C functions -- which the argument order already
  allowed, since `re:find(s)` and `regex.find(re, s)` are one call -- and
  the metatable is built on first use rather than at `luaopen`.
- **`dvs_check`'s flat-budget test no longer pins the collector's
  timing.** It spawned a child under `memory_kb = 77`, which reads like a
  tight budget and is below what an instance already holds when the
  budget is set -- some 87 KB of uncollected library setup. It passed
  because a collection happened to run inside `dv_load`. One more library
  moved that by a kilobyte and the test went red for a reason unrelated
  to the budget *form* it is named for. It now uses a budget with
  headroom and records why, along with the edge underneath it:
  `dv_set_budget` accepts a memory limit below current usage, and the
  failure surfaces later as "not enough memory" from whatever allocates
  next.
- **F-string format specifications are documented properly.** No code
  change -- `$"total: ${total::%.2f}"` has worked since the specs landed
  -- but the README and `doc/Guide.md` showed one example and left width,
  alignment, `%q` and the rest to be inferred from `string.format`.
- **The per-agent memory figures are re-measured, and one of them had
  drifted 23%.** `doc/Benchmarks.md` advertised ~73 KB of guest heap per
  awake agent and ~14,600 agents per GiB; the same harness, unchanged
  since those numbers were written, now reports **~90 KB and ~11,700**.
  About 1 KB of that is this release's `regex` library. The rest
  accumulated across earlier builds and nobody re-ran the benchmark, so
  the README, the guide and the benchmark doc had all been reprinting a
  figure that stopped being true some builds ago. Corrected in all four
  places. The hibernated figures did not move -- still ~1.4 KB and
  ~750,000 per GiB -- because a snapshot carries program state and not
  the library tables an instance is handed.

  Only the byte and count rows were re-measured; the timings in that
  table are still the reference machine's, because `swarm_bench` says
  byte figures are comparable across machines and times are not.

### Known issues

- **Carried forward from 5.5.1_build12p1, because it is still true: a
  guest that catches its budget error in a loop still spins.** build12p1
  bounded the *work* a guest can do past its budget; it did not make the
  error uncatchable and does not return control to the host.

  ```lua
  while true do pcall(function() while true do end end) end
  ```

  still never leaves `dv_run` -- each catch buys `DV_HOOK_STEP`
  instructions and the loop repeats. Lua has no uncatchable error.
  Closing it needs a `pcall`/`xpcall` that refuses to catch once
  `exceeded` is set, which is a core-file patch and so a
  `CORE_PATCH_ALLOWLIST` decision, or a process-level watchdog, since a
  host inside `dv_run` has no way in. The practical bound today is
  operational: run the host under a supervisor that restarts it, and
  alert on the restart count rather than absorbing it.

### Upgrading

Nothing to do for a program: `regex` is a new global, the literal is new
syntax that was a syntax error before, and no existing construct changed
meaning. Bytecode is unaffected and the format byte does not move.

**A snapshot taken by an earlier build will not restore into this one.**
`regex` joins the snapshot permanents (its module functions by name, and
the shared metatable as `dregex.mt`), which changes the permanents
fingerprint that `doc/Messaging.md` 10.4 requires to be identical on
save and restore. The refusal is clean and says so by name; there is no
silent misread. Drain or replay before upgrading a host that holds
snapshots.


## [5.5.1_build12p1] - 2026-09-02

`v5.5.1_build12p1` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**A patch release on build12: the instruction budget was switched off
by its own first firing.**
A guest that tripped the budget inside its own `pcall` ran unbounded
from then on, for the life of the instance, and `dv_usage` reported it
sitting exactly at its limit the whole time. Two lines of Lua were
enough. One line of C fixes it. Read the "what this does not fix"
note below before treating the whole class as closed.

### Changed

- **`dv_usage` keeps counting past a budget the guest tried to ignore.**
  `insn_used` advanced only in the hook, so it froze the moment the hook
  cleared itself: an escaped instance reported *exactly* its limit —
  the healthiest possible reading — while running on. A supervisor
  measuring saturation from `dv_usage` was reading a number the defect
  controlled. `usage_keeps_counting_past_the_budget` holds it, asserting
  strictly greater than the limit, because the frozen value was the
  limit exactly.

### Fixed

- **A guest `pcall` permanently disabled the instruction budget.** The
  count hook cleared itself before raising:

  ```c
  inst->exceeded = 1;
  lua_sethook(L, NULL, 0, 0);   /* once is enough; the error is on its way */
  luaL_error(L, "instruction budget of %I exceeded", ...);
  ```

  `luaL_error` raises an ordinary catchable Lua error, so a guest's own
  `pcall` caught it — and with the hook already cleared nothing re-armed
  it, because `dv_run` and `dv_restore` are the only other sites that arm
  it and neither is reachable again on a running instance. So:

  ```lua
  pcall(function() while true do end end)   -- trips the budget once
  while true do end                         -- then runs unbounded
  ```

  Measured against a 1,000,000-instruction budget, a program doing
  30,000,000 instructions of work returned `DV_DONE`. The hook now stays
  armed, so it fires again within `DV_HOOK_STEP` and the budget bounds
  the work again. `a_budget_survives_a_guest_pcall` holds it.

### Known issues

- **What this does not fix: a guest that catches in a loop still spins.**
  Stated plainly so the class is not filed as closed. The fix bounds the
  *work* a guest can do past its budget; it does not make the error
  uncatchable and it does not return control to the host.

  ```lua
  while true do pcall(function() while true do end end) end
  ```

  still never leaves `dv_run` — each catch buys `DV_HOOK_STEP`
  instructions and the loop repeats. Lua has no uncatchable error.
  Closing it needs one of: a `pcall`/`xpcall` that refuses to catch once
  `exceeded` is set, which is a core-file patch and so a
  `CORE_PATCH_ALLOWLIST` decision rather than a change; or a
  process-level watchdog, since a host inside `dv_run` has no way in --
  `dv.h` exposes no interrupt. The practical bound today is operational:
  run the host under a supervisor that restarts it, and alert on the
  restart count rather than absorbing it.

### Upgrading

Nothing to do, and no format movement. One behaviour change worth
knowing: a guest that catches the budget error in a `pcall` no longer
continues past it — the error is re-raised roughly every 1,000
instructions until the program unwinds. A program that relied on
catching the budget error and carrying on was relying on the defect.


## [5.5.1_build12] - 2026-09-01

`v5.5.1_build12` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**A crash fix for hosts that create instances on more than one
thread.** `dv_new` appended to two process-global arrays with no
synchronisation at all, so two threads creating their own
instances at the same moment could kill the process -- inside
`strcmp`, in a registry scan, in the first microseconds of a fresh
process. Nothing else changes: no new surface, no format
movement, and a single-threaded host behaves exactly as it did on
build11.

### Added

- **`make dshim_race_check` and `make dshim_race_tsan`**, over a
  new `test/dshim_race_check.c`: several threads released together
  into `dv_new` in a *fresh* process, repeated over many
  executions, asserting both that nothing crashes and that every
  continuation name is still registered afterwards. The
  ThreadSanitizer lane is the one that decides -- ASan, UBSan and
  valgrind's default tool detect no data races, which is why the
  existing sanitizer sweep was silent on this -- and it reports
  the race on the unfixed tree within the first execution.

### Changed

- **The generic host (`host/`, `make build_host`) is deprecated in
  favour of [`diluvium-drt`](https://github.com/Aloecraft-org/diluvium-drt).**
  Documentation only -- the host is still built, still shipped, and
  behaves exactly as it did; there is no runtime deprecation notice,
  because a deployment's log is the wrong place for a warning nobody
  can act on without changing runtimes. `doc/Host.md` stays normative
  for both implementations. New `doc/DRT.md` covers the split and
  analyses what the C host still does that DRT does not yet -- local
  `exec/run` most notably, which appears in none of DRT's own tracking.
- **`doc/Messaging.md` §12.1's artifact list is marked superseded in
  part.** `src/dvs.c` is now a frozen differential-test reference that
  `diluvium-drt` reimplements and benchmarks against, and its SPEC
  records that this repository deletes it once that port passes
  acceptance -- so `diluvium-swarm-*` is deliberately not a release
  artifact, and `make build_swarm_lib`/`dvs_check` stay in the test
  sweep where a reference implementation belongs. Stated because the
  stale line reads as a broken release otherwise.

### Fixed

- **A data race in the named-continuation registries could kill
  the process on concurrent `dv_new` (SIGSEGV in `strcmp`).**
  `diluvium_shim_addcont` and `diluvium_snap_addcont` scanned and
  appended to process-global arrays with no lock, atomic or
  once-guard. Two threads could claim the same slot and both
  increment the count, leaving an entry whose name was still
  `NULL` for the next scan to hand to `strcmp`; separately,
  nothing ordered the name store before the increment, so a
  scanner could see the larger count and the older name. Both are
  closed by a mutex (`src/dsync.h`: pthreads, SRWLOCK on Windows,
  a no-op where there are no threads) held across the whole
  scan-then-append -- and across the four readers too, which had
  the same exposure.

  This was reachable from a host obeying `dv.h` to the letter:
  the "one instance, one thread" rule is per instance and the
  registries are per process, and the header said nothing about
  the gap. It now does. Anyone holding a binary built from
  `f137b308c4dce917b24c71ab41add61606945e58` or earlier has an
  affected copy.
- **`ds_learnconts`'s once-flag raced.** A plain `static int done`
  let two threads run the body at once, which both widened the
  window above and could leave the registry missing
  `baselib.pcall` -- surfacing much later, and far from its cause,
  as a snapshot refused for a continuation the process could
  perfectly well have known. Now guarded, with the body held
  across the guard so nobody proceeds against a half-filled
  registry.
- **`msgpack`'s hex-byte formatter used a shared static buffer.**
  Found while fixing the above: two instances on two threads
  decoding malformed bytes at the same moment could each read the
  other's digits into their own error message. The caller supplies
  the buffer now. A garbled message rather than a crash, but a
  race on a guest-reachable path all the same.

### Upgrading

Nothing to do. The snapshot format, the permanents fingerprint and
the bytecode format are all unmoved, so snapshots and compiled
chunks cross this build in both directions.

Hosts that worked around the crash by serialising instance
*creation* behind their own mutex can drop that once they are on
this build; the runtime does it now, and only around the
registration itself rather than around `dv_new`.


## [5.5.1_build11] - 2026-08-24

`v5.5.1_build11` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The interop build.** Everything here exists so a deployment can
speak protocols whose other end is not Diluvium: TURN REST
credentials for a WebRTC stack, webhook signature verification
under a provider's own secret, TOTP from guest-held per-user
secrets, JSON that can spell an empty array. One deliberate
snapshot-compatibility break rides it (see upgrading); everything
else is additive, and a deployment that configures none of it
behaves as it did on build10.

### Added

- **Guest-side digests.** `bytes.sha256`, `bytes.sha1`,
  `bytes.hmac_sha256`, `bytes.hmac_sha1` -- raw bytes in and out,
  composing with the codecs already there (TOTP truncates the raw
  MAC, a TURN password base64s it). Guest-side because their key,
  when there is one, is the caller's own -- a per-user TOTP secret
  out of the program's database gains nothing from a hostcall but a
  copy of itself in the log. SHA-1 is wire-interop only and says so
  where it lives; nothing identity-shaped may use it.
- `bytes.consteq`: equal-or-not without a data-dependent branch once lengths agree, for comparing MACs, tokens and pins where `==` times its answer.
- **TURN REST credentials.** `crypto/turn_credential {user, ttl?}`
  -> `{username, password, expires, uris?}`: the use-auth-secret
  scheme, HMAC-SHA1 under a shared secret configured as
  `connectors.crypto.turn` (`secret`/`secret_env`/`secret_file`,
  `ttl`, `uris`). The secret is held raw -- the TURN server holds
  the same bytes -- and still never reaches a guest. The host owns
  the expiry the way `jwt_sign` owns `exp`, and the deployment's
  `uris` are echoed verbatim so the reply is a complete ICE server
  entry: where the TURN server lives is deployment data, not
  program code.
- **Named raw secrets for webhook verification.**
  `connectors.crypto.secrets = { <name> = { secret | secret_env |
  secret_file } }` (at most 8), selected per call as
  `crypto/hmac {data, key=<name>}`. The derived subkey cannot
  verify what a provider signed -- the peer holds specific bytes --
  so these are raw, like TURN's. `expect=<hex>` (either case) turns
  the call into a constant-time verification answering
  `{valid=bool}`, the jwt_verify convention, so no guest writes the
  comparison that leaks. Without `key`, nothing changes.
- **`msgpack.null`, the value that encodes as nil.** A table cannot
  hold nil, so an intentional null among positional values -- a
  bound SQL NULL in a params array -- was a hole that changes the
  table's shape. The sentinel is a value on the Lua side, msgpack
  nil on the wire, JSON null in `json.encode`, and a named
  permanent in snapshots, so `x == msgpack.null` still holds after
  a wake. Decode never produces it: null -> nil stays.
  `host.sql.NULL` re-exports it where a statement binder will look;
  a nil param stays refused, because an accidental nil is still a
  bug worth catching.
- **`json.encode` honours `msgpack.as_array`/`as_map`, at any
  depth.** The empty table was the encoder's one honest ambiguity
  (`{}` is a valid array and a valid object; it says object), and
  the msgpack encoder already owned the answer: one wrapper tag,
  now honoured by both codecs. `{entries = msgpack.as_array({}),
  total = 0}` encodes as `{"entries":[],"total":0}`. A non-empty
  tagged array encodes exactly as it would untagged; a tag
  contradicting the keys is an error, not a coercion.
- `host.monotonic()`: monotonic milliseconds -- deliberately the same unit as `host.time()`. The epoch is the host process's own: good for intervals within a run (rate buckets, throttles, deadline loops), reset by a restart or a restore, never comparable to a persisted wall timestamp. Intervals here, records on `host.time()`. Granted as `host:time/monotonic`.

### Changed

- The listener's `headers` and `response_headers` allowlists take up to 16 names each (was 8) -- room for a CORS preflight set without a runtime release in the critical path. The refusal message now derives its number from the bound.
- `json.encode` of an `msgpack.ext` wrapper now refuses by name. It previously encoded the wrapper's own internals (payload, kind, code) as a plain table, which was an accident of representation, not a contract; an ext has no JSON form.

### Upgrading

**Snapshots hibernated by 5.5.1_build10 or earlier do not restore
on this build.** The `bytes` library grew C functions (`sha256`,
`sha1`, `hmac_sha256`, `hmac_sha1`, `consteq`) and `msgpack` grew
the `null` sentinel; new permanent names move the permanents
fingerprint, and restore requires an exact match. A resident swarm
upgrades by draining and restarting; a deployment whose root never
hibernates is unaffected. The break was taken once, deliberately,
at a release boundary, and every name that wanted it rode the same
crossing -- bytecode is untouched (`LUAC_FORMAT` stays 0x46), so
compiled chunks still load.


## [5.5.1_build10] - 2026-08-18

`v5.5.1_build10` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Assistant enablement, the additive half.** The workload this build
serves is an AI assistant deployed as a swarm: inbound webhooks,
outbound LLM and API calls, a few credentials, bounded workers.
Everything here is additive -- new config keys, new result fields, new
library surface, new tooling -- and a deployment that configures none
of it behaves as it did on build9. The behaviour-changing half (rest
egress hardening, consuming the plugin wake policy, exec on the
deferred seam) is deliberately not here; `doc/BUILD10.md` §6 records
each with its reason.

### Added

- **Listener response headers.** A reply may carry `headers = { ... }`,
  gated per listener by `response_headers` -- a lowercase allowlist
  mirroring build7's request side. The host-owned framing names
  (content-length, connection, transfer-encoding, content-type) are
  refused in the allowlist at config load. On the wire the header
  name always comes from the allowlist, never from guest bytes, and a
  value carrying a control byte, a name not listed, or a value past
  the bound drops that header whole -- never truncated -- while the
  response still answers.
- **Rest plugin response headers.** `rest/get` and `rest/post` results
  carry a `headers` map: names lowercased, repeats joined ", ", at
  most 32 entries with names <= 64 and joined values <= 4096 bytes,
  past a bound dropped whole. Both bindings, one manifest; the C
  plugin's header comment had promised this shape since the file was
  written, and now tells the truth.
- **`host.spawn`, `host.children`, `host.events`** -- the swarm half
  of the build7 guest library. A spawn returns a handle when the
  swarm's `spawned` event lands; a denial raises with the refused
  capability in the message; `handle.kill()` awaits its outcome;
  `host.events` drains child exits, faults and budget overruns,
  buffered through any outcome wait. No `child.push`: the swarm does
  not yet deliver endpoint references between instances (build7's
  recorded cap4 gap), and the library does not pretend otherwise.
- **`script/mint_vault.lua`** -- mint a secrets vault as a compiled
  secure function. Names arrive as environment-variable names (values
  never ride argv); the output loads in a sealed guest via `load`.
  The claim is the secure-function claim and no more: obfuscation,
  not encryption. The tool refuses to write a vault whose values
  survive a plaintext or single-byte-xor search, and
  `test/test_vault.lua` proves the checks can fail on a non-secure
  build of the same table.
- **An assistant-shaped example** -- `host/assistant.host.lua` and
  `host/assistant.lua`: listener + rest + vault + spawn wired with
  honest bounds, including the raised `call_timeout_ms` an LLM round
  trip needs and the caveats (fetch-per-use, snapshots) the vault
  docs insist on.

### Upgrading

**Snapshots taken by 5.5.1_build9 restore on this build.** The host
library grew members inside its module table, which is a named
permanent resolved to the runtime's own copy on restore; no permanent
name was added or moved, and no wire shape changed -- the reply
message's `headers` and the rest results' `headers` are new optional
fields old programs never send or read.

**Nothing activates by itself.** Response headers need a
`response_headers` allowlist in the listen block; `host.spawn` needs
the `lifecycle` capability the raw idiom already needed; the vault is
a tool you run, not a connector.


## [5.5.1_build9] - 2026-08-15

`v5.5.1_build9` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The host ships.** Build 8 added a plugin channel and a generic host
that could defer a call, and published neither binary -- so using any
of it meant cloning the repository and building in a container. This
release carries `diluvium_host_linux_static_x86_64` and
`diluvium_rest_plugin_linux_static_x86_64` as release artifacts,
checksummed alongside everything else.

That gap was not academic. It cost three separate round trips
downstream, and every one of them looked the same from the outside: a
host older than the configuration it was handed refuses a key it does
not know, correctly and by name, and the refusal reads like a bad
config rather than an old binary.

So the other half of this release is being able to tell those apart.
`diluvium-host --version` answers which build it is, and the startup
banner leads with it, so the line above any refusal already says which
binary is doing the refusing.

Nothing in the runtime changed. This is build 8's feature set, made
obtainable.

### Added

- **`diluvium_host_linux_static_x86_64`** -- the generic host, fully
  static musl, so it runs on an Alpine older than the builder with no
  libc to match and no shared SQLite. This is the binary the capability
  model lives in: connectors, the listener, the driven swarm. The
  installer still ships only the CLI, which is a separate gap
  (doc/BUILD7.md §5).
- **`diluvium_rest_plugin_linux_static_x86_64`** -- outbound HTTP and
  HTTPS as a plugin, so build 8's plugin channel has something runnable
  to point at. It links OpenSSL and the host links none, which is the
  arrangement the channel exists to make possible.
- **`diluvium-host --version`**, and the build in the startup banner.
  The build number now reaches a compiled artifact for the first time:
  VERSION stays the single source of truth and the makefile passes it
  in, so there is no second copy to drift.

### Fixed

- `host/build-musl.sh` and `host/Dockerfile.musl` build and export the rest plugin beside the host, rather than the host alone.

### Upgrading

**Snapshots taken by 5.5.1_build8 restore on this build**, and so do
build7's: the permanents fingerprint has not moved since build 7, and
no guest-visible surface changed here at all.

**The host and the rest plugin are x86_64 Linux only.** The aarch64 and
armv7l CLI builds go through QEMU, and the host additionally needs
`sqlite-static` for those arches while the plugin needs
`openssl-libs-static`. Other platforms still build from source.

**A consumer should pin a version and verify the checksum.** Every
artifact is listed in the release's `SHA256SUMS.txt`. Following
`latest` means being unable to tell a Diluvium regression from your
own.


## [5.5.1_build8] - 2026-08-15

`v5.5.1_build8` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Nothing blocks the shared thread, and a capability can live in
another program.** Until now a connector answered inline: the host
called it and wrote the reply on the next line, so a connector that
needed time simply did not return, and `exec` sitting in a `poll()`
loop stalled every guest and the listener until its child exited. A
connector can now say *later* -- take the call, return, and answer
when the answer exists. Eight 200ms calls from one instance finish in
about 208ms rather than 1600.

**The plugin channel** is what that makes possible. A capability
answered by a separate program the host execs from an absolute path,
talking length-prefixed msgpack over a socketpair it inherits as fd 3,
described by a self-contained `<name>.plugin.json` manifest and wired
by a `plugins` table beside `connectors`. New capability without a new
Diluvium release.

**`plugins/rest` is the first one**, and closes the `net` gap build 7
deferred -- in C against OpenSSL and in JavaScript against `fetch`,
one manifest describing both, and a guest that cannot tell them apart.
The point is what `diluvium-host` did *not* have to learn: it links no
TLS, resolves no names, and opens no outbound socket.

**`host.capabilities()`** answers what this host can do and what of it
the caller may do, and keeps them apart. Every entry carries
`granted`, so a capability a deployment wires and a program may not
call is still listed rather than absent -- the difference between
"this host cannot" and "I may not", which had produced identical
silence. A `visibility` field (public, private, hidden, inherit;
public by default) decides what a caller is told exists, which is a
separate axis from what it may do.

The guest side needed no new surface for any of it: `host.call` already
reached any connector by name, and now forwards an optional timeout.

### Added

- **Deferred hostcall replies.** `DH_CALL_PENDING` is a fourth
  connector status meaning *taken; exactly one reply is owed*. The
  host keeps a ledger keyed by (instance, token), sweeps it when an
  instance dies so a dead program's work is abandoned rather than
  computed, and reclaims an entry whose deadline elapses so a wedged
  connector cannot hang a guest.
- **The plugin channel.** `plugins = { name = { manifest = ... } }` in
  a deployment; `<name>.plugin.json` beside it. Manifests are parsed
  with the runtime's own strict JSON decoder in a `lua_State` the host
  owns, so nothing is vendored and no schema validator is embedded --
  the runtime reads the flat metadata and reads past `args`/`result`.
  Per-plugin `max_inflight` bounds what a serial plugin is handed;
  `call_timeout_ms` is the host-side backstop. Errors carry one of
  three classes -- `transport`, `plugin`, `capability` -- because the
  caller's retry decision differs for each.
- **`plugins/rest`**, outbound HTTP and HTTPS, in C (OpenSSL,
  verifying the chain *and* the name) and in JavaScript (`fetch`, on
  fd 3 under Node and over `postMessage` in a Worker). Plus
  `plugins/dvplug.h`, a dependency-free single-header kit for writing
  a plugin in C, and `plugins/README.md`.
- **`host.capabilities()`** and the `visibility` field, on the
  deployment and per plugin. Discovery is gated on
  `host:capabilities/list`, which is what makes an auditing agent
  expressible: one that can report everything a swarm can reach while
  being able to reach none of it.
- `doc/Extending.md`: adding a capability as a C connector, as a plugin, or as a Lab connector, side by side.
- `doc/BUILD8.md`: the plan, and the honest list of what it did not build.

### Changed

- **The host sleeps in exactly one place.** `dh_host_sleep` folds the
  listener's sockets, the plugin channels and a plain timeout into a
  single `poll()`. Two sleeping polls in sequence would not deadlock,
  but the first to sleep would delay the second by its whole timeout,
  and "nothing blocks the shared thread" is only checkable if there is
  one place the thread stops.
- `host.call` and `host.try` take an optional `waitms`, which `roundtrip` had always accepted.
- `dh_call_fn` carries the request's correlation token, so a connector that defers can name the call it is answering.
- `DH_MAX_CONNECTORS` is 16, since every plugin claims a slot beside the built-ins.

### Fixed

- **The generic host builds on macOS.** `dhost_crypto.c` called
  `getrandom(2)` unguarded; that is Linux's, and `<sys/random.h>` is
  spelled the same on macOS but declares `getentropy` instead, so the
  `/dev/urandom` fallback underneath it was unreachable -- the file
  never compiled. Split at compile time. Pre-existing and invisible
  because `host_check` did not run in CI until this build put it
  there.
- **A reply-queue accounting bug the deferral seam exposed.** The pump
  refused to drain a request when the reply queue was full, but a
  deferred call is drained and not yet answered, so the queue looked
  emptier than it was. Pending calls now count against the headroom.
- `realpath` was handed a 512-byte buffer in `host_check`; it writes up to `PATH_MAX`. Found by adding `host_check` to `sanitize_checks`, which `_FORTIFY_SOURCE` catches and ASan does not.

### Security

- **A plugin is exec'd with `execv` from an absolute path**, never
  `execvp`: a plugin path comes from a manifest an operator wrote, and
  resolving it through `PATH` is an injection surface with nothing on
  the other side of the trade. A relative path is refused by name at
  config load.
- **There is no plugin authentication, deliberately.** Containment
  comes from a plugin being a narrow program rather than from
  certifying it, and an attacker who can swap the plugin binary can
  equally swap `diluvium-host`. The channel has no filesystem path and
  no port, so parentage is structural rather than negotiated. A
  manifest checksum is recorded and logged at startup without being
  enforced, which is forensics now and a one-line change later.
- The rest plugin refuses credentials in a URL rather than laundering them into the host's log and the guest's message log, and refuses a header value carrying CR or LF rather than stripping it -- silently changing what was sent is worse than declining to send it.

### Upgrading

**Snapshots taken by 5.5.1_build7 restore on this build.** Unlike
build7, which added a module table to the permanents set and moved the
fingerprint, everything build8 adds on the guest side is a Lua closure
inside the existing `host` table. `ds_perm_walk` names only C
functions and the fingerprint hashes the sorted name list, so it is
byte-identical. `DILUVIUM_SNAP_FORMAT`, `DS_THREAD_VERSION` and
`LUAC_FORMAT` are unchanged.

**A deployment that wants `host.capabilities()` must grant it.**
Discovery is a capability like any other and is gated on
`host:capabilities/list`; a program without it is denied by name. No
existing deployment grants it, because none could until now.

**`exec` still answers synchronously.** Build 8 made deferral possible
and did not convert `exec`, which is a behaviour change to a shipped
connector and belongs in its own build. A running child still stalls
every guest and the listener, and `host/types/host.lua` still says so.

**Plugin binaries are not release assets.** The plugin channel ships,
and nothing to run through it does: `diluvium-host` itself is still
not published either (build 7 §5's open item). Building both from
source is the path today.


## [5.5.1_build7] - 2026-08-13

`v5.5.1_build7` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The `host` guest library: a hostcall is a call.** Reaching a
connector used to take a hand-rolled queue pair, a token, and a
request map -- ceremony every program repeated and none designed. The
new `host` global owns all of it: `host.sql.open(name)` returning a
database handle whose `exec`/`query` are plain calls,
`host.crypto.hash/hmac/random/jwt_sign/jwt_verify`, `host.time()`,
and `host.call(name, args)` for any connector by name. A non-`ok`
reply raises with the connector's own sentence in the message; the
`try_` forms (`db.try_exec`, `host.try`) hand the status back
instead, so an expected denial stays expressible. The queues remain
the substrate and `doc/Hostcall.md` remains the protocol -- the
library multiplexes one lazily-declared pair, correlates replies by
token in any order, and is implemented as a Lua chunk so a future
`await` keyword changes its internals and no program. LuaCATS
definitions for every guest global (`queue`, `msgpack`, `endpoint`,
`bytes`, `json`, `time`, `host`) ship as `types/guest.lua`, so an
editor stops flagging them unknown.

**The sql config grants a scope, not an application detail.** A
deployment used to name an exact database file (`path =
"example.db"`), resolved against whatever directory the host happened
to start in -- the config carrying the program's business, ambiguously.
Now `connectors.sql` grants a **scope** (a directory, resolved once,
canonically) and the program names its database inside it: `args.db`
on the wire, `host.sql.open("name")` in a program. A name with a
separator, a `.`/`..`, or one resolving (through a symlink) outside
the scope is DENIED, never clamped; multiple databases fall out for
free, opened on first use, nothing preallocated. The liars are
renamed and split: `max_rows` is `max_result_rows` (it always was a
per-query cap), and `mode`'s two jobs are `access`
("read"/"readwrite" -- the grant, which wires or unwires `sql/exec`)
and `create` (the open-mode detail, defaulting to the write grant).
The old keys are refused with directions, not as anonymous typos.

**Three connector gaps filled, host-side.** The `fs` connector
(`host:fs/read`, `host:fs/write`; `host.fs.read/write` in a program)
works files inside a granted scope under the same discipline as sql
-- a path may descend into existing structure, but `..`, absolute
paths, and anything resolving (through a symlink) outside the scope
are denied, both directions refuse past `max_bytes`, and nothing
creates directories on the way. The `exec` connector
(`host:exec/run`; `host.exec.run(argv, opts?)`) is the honest escape
hatch, bounded because the instruction budget cannot reach a
subprocess: argv is a vector so there is no shell unless the program
names one, a wall-clock deadline (config ceiling, per-call at most
that) kills a runaway child, each output stream refuses past its byte
cap, and a nonzero exit is an answer, not an error -- granting exec
is leaving the sandbox, and the docs say so. And the listener now
forwards an **allowlisted subset of request headers**: config names
lowercase header names (empty by default), matching values arrive as
a `headers` map on each request message (present whenever an
allowlist is configured, so the shape is the config's decision),
repeats join per RFC 7230, and a value past the host's bound answers
431 rather than truncating.

### Upgrading

**Snapshots taken by 5.5.1_build6 and earlier are refused by this
build.** The `host` module table joins the permanents set, which
moves the permanents fingerprint the snapshot header carries -- the
same mechanism, and the same clean format-mismatch refusal, as
build6's own library additions. Nothing half-loads, and there is no
converter. `DILUVIUM_SNAP_FORMAT` and `DS_THREAD_VERSION` are
unchanged from build6; only the permanents list grew.

**Bytecode is unaffected.** `LUAC_FORMAT` stays 0x46; chunks compiled
by build6 load without recompiling.

**The `host` global is new.** A program that used `host` as a global
name of its own now shadows the library; programs that kept to locals
are unaffected. Like every guest library it is present in the CLI
too, where a call fails loudly rather than answering -- nothing
drains the queues there.

**`queue.declare`'s size option is `capacity`.** It always was; the
documented raw-hostcall idiom passed `cap`, which was silently
ignored, so those queues ran at the default 64. Programs following the
old example still work -- the option never did anything -- but the
examples now say `capacity`, and so should the code.

**The sql connector's config changed shape.** `path` gave way to
`scope` (a directory; the program names its database within it),
`mode` split into `access` and `create`, and `max_rows` is
`max_result_rows`. A build6 config is refused with a sentence naming
each replacement, and hostcalls now carry `args.db` -- raw-idiom
programs add it; programs on the `host` library say
`host.sql.open("name")` once and are done.


## [5.5.1_build6] - 2026-08-12

`v5.5.1_build6` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Three guest libraries and the rest host-side.**

The sealed sandbox met text edges -- a JWT segment, an HTTP body, a
config, a timestamp for a human -- with no tools for them, because the
libraries that would have them (`os`, and any C-module loader) are the
ones sealing takes away. Three new libraries fill that in, all pure
computation and so libraries rather than hostcalls: nothing about them
reaches outside the instance or is nondeterministic, so none needs a
capability.

`bytes` transcodes: `tohex`/`fromhex`, `tobase64`/`frombase64`,
`tobase64url`/`frombase64url` (the JWT and URL alphabet, unpadded),
and `urlencode`/`urldecode` (RFC 3986 percent-encoding). The decoders
are strict about the alphabet and a truncated group and name a bad
byte's position rather than skipping it. `json` is the whole-value
codec that sits beside `msgpack`: `json.encode`/`json.decode`, with
the array-or-object question settled by a documented heuristic and a
decoder that is bounded in depth and strict about the number grammar,
because it reads bytes a client sent. `time` is the pure half of the
clock -- the reading of it stays the `host:time` connector, but
`time.iso`, `time.parse`, `time.fields` and `time.of` convert between
Unix seconds, ISO 8601 and broken-down UTC fields, the calendar
arithmetic `os.date` used to do. `crypto/random` returning hex was the
first sign the gap was real; these close it.

Host-side, two additions since build5. The crypto connector gains
`host:crypto/jwt_sign` and `host:crypto/jwt_verify` alongside
`random`, `hash` and `hmac`: JWT-HS256, minted and checked with the
key in the host and never in a guest, the header fixed so
alg-confusion has no field to set, and the host owning `iat`/`exp`.
The configured secret signs nothing directly -- two subkeys are
derived from it, one for `hmac` and one for the JWT MAC -- so a
program holding only `host:crypto/hmac` cannot use it as an oracle to
forge a token, which it otherwise could. And the listener connector
accepts an array of blocks, so a deployment that cannot bind at
runtime pre-binds a block of ports up front; they share one poll and
one connection-token space, so replies route correctly whether the
ports share a queue or not.

### Upgrading

**Snapshots taken by 5.5.1_build5 and earlier are refused by a build
with these libraries.** Their functions join the permanents set (they
must, or a program holding one could not be snapshotted at all), which
moves the permanents fingerprint the snapshot header carries -- the
same mechanism, and the same clean format-mismatch refusal, as
build5's endpoint-metatable move. Nothing half-loads, and there is no
converter. `DILUVIUM_SNAP_FORMAT` and `DS_THREAD_VERSION` are
unchanged from build5; only the permanents list grew.

**Bytecode is unaffected.** `LUAC_FORMAT` stays 0x46; chunks compiled
by build5 load without recompiling.

**The `bytes`, `json` and `time` globals are new.** A program that
used one of those as a global name of its own now shadows the library;
guests that kept to locals are unaffected, and the libraries are only
present inside an instance, as `queue` and `msgpack` are.


## [5.5.1_build5] - 2026-08-12

`v5.5.1_build5` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**Hibernation is on, and `stable` is true again.**

5.5.1_build4 shipped `stable: false` for exactly one reason: an
ungated `dv_restore` with a known corruption path. That block --
profile C of the M0-M7 audit, hibernation at scale -- is closed.
Every confirmed finding from the audit is now fixed, each with a
named test that fails when its fix is removed, and hibernation is
on by default: park an instance, snapshot it, free it, restore the
bytes into a fresh instance and resume, with the failure paths as
tested as the happy one. A restored program that raises gets the
right error with a traceback; a restored `pcall` still catches and
re-arms the handler it displaced; a woken runaway is stopped with
both residencies charged against the one instruction budget; an
endpoint reference held across the gap still binds; and a
malformed snapshot is refused, never a crash -- the fuzzer's
known-failure set is empty and stays that way.

`dvs_allow_hibernation` survives as a host's opt-out. The comment
that made it off by default is struck rather than edited, which is
what its own text asked for.

The release also builds out the host story. `doc/Hostcall.md`
reserves the hostcall encoding -- correlation token required from
the first prototype -- and `doc/Host.md` states the protocol both
planned hosts implement, the lab JavaScript host and the generic C
one, with the acceptance test that a guest cannot tell them apart.
The swarm layer reaches WebAssembly: a new
`diluvium_swarm_wasi.wasm` carries it with the host vtable crossing
the boundary as "env" imports, so a swarm can be driven by a
JavaScript host -- which is what lab picks up. And the generic host
itself now exists (`host/`, `make build_host`): a deployment is a
supervisor program plus a typed `*.host.lua` configuration, not C,
with connectors for the wall clock, SQLite and an HTTP listener,
each off until wired and gated by the capability grammar.

### Added

- **The generic host** (`host/`, `make build_host`): the host
  protocol as one configurable binary, so a deployment is a
  supervisor program plus a `*.host.lua` configuration rather than
  bespoke C. The config is Lua's syntax without its power --
  evaluated in an empty environment, every unknown key refused by
  name -- and typed by a LuaCATS schema (`host/types/host.lua`).
  Three connectors, all off until wired and each gated by a
  `host:` capability the same way queues are gated: the wall clock,
  SQLite (`sql/query` reads, `sql/exec` writes, confined to one
  file by an authorizer), and an HTTP listener behind a
  TLS-terminating load balancer (a request is a message, a message
  is a response, `conn` echoed like a hostcall token).
  `examples/discofetch/swarmd.c` is the bespoke ancestor this
  retires.
- **The swarm layer reaches WebAssembly.** `dvs.c` joins both wasm
  archives, and `diluvium_swarm_wasi.wasm` is a new artifact
  carrying it plus `dvs_shim.c`: a JavaScript host cannot make the
  C function pointers `dvs_new` wants, so the trampolines live on
  the C side as mandatory "env" imports and `dvsjs_new` stands in
  as the constructor. A separate module on purpose -- mandatory
  imports linked into `diluvium_wasi.wasm` would have broken
  `wasmtime diluvium_wasi.wasm` and every other pure-WASI
  consumer, which keep the module they had. The JS binding always
  supplies the trampolines, `setSwarmHost` installs the real host,
  and `instantiate` is exported as the layer a host builds on.
- `dvs_set_host_identity`: a swarm can hold an identity, and every
  snapshot it takes carries it. A foreign stamp is refused at
  wake, and so is a missing one on a stamped host -- 10.10's
  asymmetry, now true of the swarm layer and not only the ABI
  under it. Not authentication; a label that fails loudly.
- `diluvium_snap_headerusage`: read a snapshot's instruction count
  from its header without restoring it. In the header rather than
  the payload so a host deciding whether it can afford to wake a
  cached instance can ask the bytes -- the same reasoning that
  made the budget a query at the swarm layer.
- `doc/Hostcall.md` and `doc/Host.md`: the hostcall request/reply
  encoding with the correlation token reserved before any host
  ships a handler, and the host protocol -- construction, drive
  loop, roster, queue pump, hostcalls, hibernation policy,
  shutdown -- written so the lab JavaScript host and the generic C
  host are two implementations of one contract.
- Tests for every path the audit found untested, each verified to
  fail with its fix removed: a woken instance still budgeted (the
  test that never existed), a restored program's traceback, a
  restored `pcall`'s handler chain, all four host-identity stamp
  quadrants, a nested coroutine refused by name and capturable
  once dropped, an endpoint reference surviving hibernation, and a
  woken program re-binding its own endpoint with ordering held
  across the gap.

### Changed

- Hibernation is on by default; `dvs_allow_hibernation` is a
  host's opt-out. The swarm's budget test the audit caught
  certifying only readback now wakes what it caches and asserts
  the counter came through.
- The snapshot fuzzer labels mutants with the format-2 record
  layout and its known-failure set is empty -- audit S2's two
  crashers are refusals now, and adding an entry to that set needs
  a better reason than a red run.
- Refusal sentences widened where the checks did: a to-be-closed
  slot can be refused for holding nothing closable, a permanents
  mismatch speaks of named values rather than only C functions,
  and restore refusals gained their own distinctness test.

### Fixed

- **Any error raised in any restored program corrupted memory**
  (audit finding 0, the reason hibernation shipped off). The
  thread record now round-trips what it dropped, and
  `a_restored_program_can_raise` -- the first test in the tree to
  ever resume a restored thread into an error -- holds it.
- A woken instance's instruction budget was never re-armed, and
  the counter did not travel, so a budget quietly became
  per-residency (finding 1). `dv_restore` arms the count hook and
  the header carries `insn_used`; both residencies charge one
  limit.
- A restored program's error was correct but bare (old_errfunc).
  The record carries the thread's error-handler slot and each
  pcall frame's saved one, in slot units so the stream does not
  depend on a build's `sizeof`; validation refuses rather than
  asserts, which is S2's lesson applied ahead of time.
- Two malformed snapshots reached an abort instead of a refusal
  (audit S2). A crafted to-be-closed list naming a non-closable
  slot reached the raise inside `luaF_newtbcupval`, which escapes
  the lock convention -- one extra unlock, the counter at -1, the
  opposite of the leaked lock the audit predicted at the same
  site. `diluvium_shim_settbc` refuses it first now; the full
  corpus runs 0 crashed.
- Nested coroutines were captured rather than refused (finding
  14). A program parked holding a suspended coroutine is refused
  by name and told what to do -- let it finish or drop it -- and
  the same program snapshots once it has.
- An endpoint reference did not survive a snapshot, and `bind`
  refused it with a false statement (finding 12). The reference
  metatable is the permanent `dendpoint.refmt`; `bind` adopts an
  endpoint queue no token claims, which is how a woken program
  re-binds its own endpoint and the only route by which the
  host's drain path returns after a wake; and messages buffered
  before a hibernate drain out in order after it.
- A crafted to-be-closed count could send record reads four
  gigabytes out of bounds on platforms with a 32-bit `unsigned
  long` (pre-existing; LP64 was never affected). Every marked
  slot is a distinct stack slot, so a count above the slot count
  is refused as not credible.

### Known issues

- **A sealed program still has no way to ask for the time -- but
  the encoding it will use is now fixed.**

  The hostcall needs no ABI: it is a message on a queue the host
  drains and an answer on a queue it pushes to, and
  `doc/Hostcall.md` now reserves the request and reply shapes with
  the correlation token required from the first prototype. What
  does not exist yet is any host that connects a call: until one
  ships, a program that genuinely needs a clock or a file has
  `DV_FLAG_UNSAFE_STDLIB` and nothing better, which is exactly why
  that flag is scaffolding rather than a configuration.
- `DV_FLAG_UNSAFE_DEBUG` is a real hole, deliberately.

  Unchanged from 5.5.1_build4: a host that sets it gets the whole
  `debug` library back and, with it, the endpoint forgery route
  and the budget escape. Supported for trusted code; recorded in a
  test rather than only here.
- **The swarm's snapshot cache is in-memory only, and the swarm's
  own topology has no serializer.** A host may persist any
  instance's snapshot bytes and restore them after a process
  restart -- the header checks make stale or foreign bytes a
  refusal, never a corruption -- but recording which bytes
  belonged to what, and every parent, capability and budget
  relationship around them, is the host's own bookkeeping.
  Instance ids restart with a new swarm, so ids a program
  remembers from a previous life are volatile and must not be
  trusted across generations.
- The rebuilt `u2.funcidx` of a restored vararg pcall frame
  differs from the organic value by the argument count -- the
  "agree by construction" claim at the reconstruction site is
  measurably false for vararg callees. Benign on every tested
  path, recorded in `doc/Hibernate.md` so nobody extending the
  frame rebuild trusts the comment.

### Upgrading

**Snapshots taken by 5.5.1_build3 or 5.5.1_build4 are refused by
this release.** Three stream changes land together so the cost is
paid once: the snapshot header carries the instruction count
(`DILUVIUM_SNAP_FORMAT` 2), the thread record carries the error
handler slots (`DS_THREAD_VERSION` 2), and the endpoint reference
metatable joins the permanents set, which moves the permanents
fingerprint. A restore of older bytes fails cleanly with the
format-mismatch sentence; nothing half-loads. There is no
converter, deliberately: those releases said to treat
`dv_snapshot`/`dv_restore` as unsupported, so bytes from them are
exactly the thing a refusal is for.

**Bytecode is unaffected.** `LUAC_FORMAT` is unchanged at 0x46;
chunks compiled by build3 or build4 load without recompiling.

**Hibernation is on by default.** A swarm that relied on the old
refusal as policy should call `dvs_allow_hibernation(sw, 0)`; a
host that called it with 1 keeps working unchanged. The opt-out's
refusal names the call that switched it off rather than pointing
at a defect that no longer exists.

**`endpoint.bind`'s failure message changed.** It now says the
value "does not carry this runtime's reference identity" instead
of asserting the program built the value itself -- the old text
was false in exactly the case this release fixes. A program
matching on the old wording needs updating; matching on error
prose was never promised to survive.


## [5.5.1_build4] - 2026-08-11 (prerelease)

`v5.5.1_build4` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**The capability layer becomes a boundary.**

5.5.1_build3 shipped as a pre-release for two stated reasons:
hibernation was switched off, and the capability layer was a
structuring device rather than a security boundary, because a program
could reach past it through the `debug` library. This release closes
the second one. A program loaded into an instance can no longer forge
an endpoint reference, read the runtime's registry, walk past a
protected metatable, or switch off the instruction budget it was given.

That last one was not on anyone's list. A `lua_State` has one hook slot
and the instruction budget is a count hook in it, so `debug.sethook()`
-- the documented way to clear a hook, one line, no setup -- disarmed
it: an instance limited to 200,000 instructions ran three million and
reported nought used. It was found while closing the forgery route and
is closed by the same change.

**Still a pre-release, and now for one reason rather than two.**
Hibernation is off by default and should stay off; the defect behind
that switch is unchanged and is described under **Known issues**. Every
other confirmed finding from the M0-M7 audit that is not part of
hibernation is now fixed -- twenty-nine of thirty-five, and the six
that remain are hibernation entire.

**An instance is now sealed by default**, and that is the change most
likely to affect you. Section 18.2 said the `debug` library was the one
item between a deployment and running programs it did not write. That was
wrong: `dv_new` opened every standard library, so an instance also had
`os.execute`, `io.popen`, `io.open`, `package.loadlib`, `dofile` and
`loadfile`, and a program that can start a process has no need to forge an
endpoint reference.

It is a default rather than a flag because it is what the design already
said. An instance reaches outside itself by yielding a request its host
answers -- `queue.wait` is that, and `doc/Determinism.md` calls the general
form a hostcall. `io`/`os`/`package` were a second boundary that arrived by
inheriting `luaL_openlibs` and was never decided anywhere. Having them
costs more than the obvious: the instruction budget stops meaning anything
(a subprocess costs no VM instructions) and the swarm stops being
replayable (inputs stop arriving through the message log), and neither
failure announces itself.

Beyond that: four checks that reported success without checking
anything, and a defect where destroying an endpoint queue made its
token permanently unusable.

### Added

- `DV_FLAG_UNSAFE_STDLIB` in `dv_config.flags`: put `io`, `os` and
  `package` back, with `dofile` and `loadfile`. **Scaffolding for
  programs that predate the sealed default, not a supported
  configuration** -- see **Changed** and **Upgrading**.

  A snapshot does not cross this flag: the permanents fingerprint covers
  the module tables, so a sealed instance and an unsealed one disagree
  and `dv_restore` refuses with the permanents-set message. That is the
  right answer -- a program captured holding `io.open` cannot wake
  somewhere there is none. It *does* cross `DV_FLAG_UNSAFE_DEBUG`,
  because there the names are all still present.
- `dvs_allow_unsafe_stdlib` in the swarm layer, and flag attenuation
  with it.

  Flags were the one authority in that layer that did not narrow:
  `build` zeroed its `dv_config` and never consulted the parent, so a
  sealed supervisor spawned children that had `os.execute`. Now the
  swarm has a ceiling (off by default), the root takes it, and a child
  inherits its parent's set. A spawn request carrying `sealed = true`
  narrows further, which is the supervisor that needs `os.time` itself
  but hands its workers an instance without it. There is no way to
  widen -- section 9.3 applied to flags.
- `DV_FLAG_UNSAFE_DEBUG` in `dv_config.flags`: open the whole `debug`
  library in this instance rather than the narrowed one. For profile A
  hosts, whose programs are their own. See **Upgrading**.

### Changed

- **An instance no longer has `io`, `os` or `package`, or `dofile` and
  `loadfile`.** Breaking for a program that used them; see **Upgrading**
  for the one-flag escape and what it costs.

  Taken now rather than deferred because the arithmetic only gets worse:
  `dv_new` has shipped exactly once, in 5.5.1_build3, which is flagged
  prerelease, is not `latest`, and is not on the release mirror -- so the
  set of hosts affected is as small as it will ever be, and grows from
  the moment a release carrying `dv_new` becomes `latest`. Deciding it
  here also means the `DV_FLAG_SEALED` of earlier drafts never ships and
  is not deprecated one release after being introduced.

### Fixed

- Destroying an endpoint queue no longer makes its token permanently
  unusable.

  Nothing removed an entry from the token-to-handle map, and `bind`
  short-circuits on it, so binding the same reference again returned
  the destroyed handle and reported success. Pushing through it raised
  "handle 4 has been destroyed", and the host's `dv_endpoint_queue`
  went on naming the dead handle as the buffer to drain. Reachable by
  accident rather than by trying: `endpoint.bind` and `queue.destroy`
  are both in the guest table. Audit finding 11.
- Four checks that reported success without checking anything, which is
  worse than an absent check because an absent check is visibly absent.

  `dsnap_check`'s "every header refusal code has its own sentence"
  walked to the code that was last when it was written, so the two
  added since -- the two most likely to be reached by a hostile
  snapshot -- were never inspected, and it compared each sentence only
  against the fallback, so two codes could share one. `make
  verify_wasm` named four files no target produces and swallowed its
  own exit status through `| head`, so its first step could not fail
  and the target only ever failed for the wrong reason.
  `patch_series.sh check` exited 0 having examined nothing when the
  fork point was unreachable, which a shallow clone does.
  `test.yml`'s `include_skipped` named six tests when three are
  skipped, three of them recovered a release ago.

  Audit findings 18, 29, 30 and 31. Each is now confirmed to fail
  against the mutation it was supposed to catch.
- Two assertions that could not fail, and a row of section 6.4 that
  nothing checked from the host side.

  `test_msgpack.lua`'s malformed-input loops counted
  `pcall(...) == nil`, which cannot happen, so both were tautologies:
  the decoder could have returned a partially built value for every
  truncated input and the file would still have printed "0 failed".
  They now assert the property -- each single byte decodes exactly when
  it is a whole encoding, and every proper prefix of a real encoding is
  refused. And `disabled` was the one row of 6.4 with no host-side
  assertion: deleting the enabled check in `diluvium_queue_push_bytes`
  made a host push into a queue the program had disabled succeed
  silently, and nothing turned red. Audit findings 9 and 10.
- The parent-visible half of build3's sticky-error fix now has a test.

  The fix was in and asserted at the ABI level; what no test reproduced
  was what a *supervisor* is told. A supervisor that spawns a worker
  and asks for it to be hibernated in the same batch -- "start it
  asleep" -- had the hibernate correctly denied, and the refusal was
  left on the child, so when the child finished its work it was
  reported as `faulted` and a restart policy restarted it. Audit
  findings 15 and 19.

### Security

- **An instance had every standard library, which section 18.2 did not
  say and this release did not intend.**

  `os.execute`, `os.remove`, `io.popen`, `io.open`, `package.loadlib`,
  `require`, `dofile` and `loadfile` were all reachable by a program
  loaded into an instance; `io.open('/etc/passwd')` returned a file
  handle. `dv_new` called `luaL_openlibs`, and no section of
  `doc/Messaging.md` ever decided the standard library surface -- it
  was inherited and never looked at.

  This is not a smaller version of the forgery problem below. It is a
  larger one, and it means 18.2's profile B was not reachable in
  5.5.1_build3 for a reason nobody had written down. The fix is the
  sealed default in **Changed**, not a flag you have to know about.

  Recorded as S1 in `doc/audit/M0-M7.md` under "Found since the sweep".
- **An endpoint reference can no longer be forged through the
  registry.**

  A reference is a table wearing a private metatable, and identity was
  metatable equality. `__metatable = false` hid it from `getmetatable`
  but not from `debug.getmetatable`, and the metatable itself sat in
  the registry under its own `__name`, which `debug.getregistry`
  returns. So a program that had been given nothing could prime the
  metatable into existence with any table at all, read it back out of
  the registry, wrap guessed peer bytes in a table wearing it, and get
  a live endpoint handle to any peer the host had pre-authorised. Every
  message it pushed arrived.

  Section 7.3's "a reference cannot be forged" was false, and 9.3's
  attenuation -- which treats a reference as a capability rather than a
  guessable name -- rested on it. Audit finding 6, reproduced end to
  end before it was fixed.

  No registry-side scheme fixes this while `debug.getregistry` is open,
  including keeping a weak-keyed set of the references the runtime
  actually made: a program that can read the registry finds that table
  too and adds itself to it. So the library narrows. See **Upgrading**.
- **A program can no longer switch off its own instruction budget.**

  `debug.sethook()` takes the single hook slot a `lua_State` has, and
  the budget of section 9.4 is a count hook in it. One line, no setup,
  no capability required: an instance given 200,000 instructions ran
  three million to completion, `dv_exceeded` reported false and
  `dv_usage` reported nought used.

  Not found by the M0-M7 audit. It is the same shape as two defects
  that audit did find on the host side -- a budget stored, reported by
  an accessor, and enforced by nothing -- reached from the guest side.

### Known issues

- **Hibernation is switched off by default, and this release still
  recommends leaving it off.** Unchanged from 5.5.1_build3.

  `dvs_hibernate` refuses unless a host calls `dvs_allow_hibernation`
  first. The reason is a defect the layer above cannot work around: the
  thread record does not carry `u2.funcidx`, so an error raised in a
  *restored* program unwinds from the stack base instead of the frame
  that raised it, closing every to-be-closed slot in the thread and
  writing the error object over the driver's own function slot. That is
  memory corruption, not a wrong answer, and the ordinary
  wake-then-error path reaches it.

  **Note the switch covers the swarm layer and not the ABI underneath
  it.** `dv_restore` is a public call with no equivalent gate, so a
  host driving instances directly can reach the same path. Treat
  `dv_snapshot` and `dv_restore` as unsupported in this release unless
  you have read section 18.2 of `doc/Messaging.md` and decided
  otherwise.

  A deployment that keeps agent state at the application level and
  spawns a fresh instance per unit of work never enters that path, and
  pays little for it: `dv_new` plus `dv_load` of a small chunk is
  comparable to `dv_new` plus `dv_restore` of a value graph. Sizing for
  that: 42 KB per resident instance (`make footprint`).

  Four smaller snapshot defects sit behind the same switch: a woken
  instance's instruction budget is not re-armed, the swarm layer passes
  no host-identity stamp so its own snapshots are not authenticated,
  endpoints do not survive a snapshot, and the snapshot fuzzer's
  field-validation coverage is currently hollow -- a digest added later
  refuses every mutant before the field checks it was built to
  exercise, so "0 crashes" there is true but proves less than it
  appears to.

  These six are now the whole of what is open against the M0-M7 audit,
  and section 18.3 states the decision they amount to: whether this
  project supports hibernation at scale, or says it does not and
  strikes them.
- **A sealed program has no way to ask for the time.**

  Sealing closes the second boundary; it does not populate the first. An
  instance is supposed to reach outside itself by yielding a request its
  host answers, and `queue.wait` is the only thing that implements that
  -- there is no general hostcall yet. So a program that genuinely needs
  a clock or a file has `DV_FLAG_UNSAFE_STDLIB` and nothing better, which
  is exactly why that flag is scaffolding rather than a configuration.

  `doc/Determinism.md` carries the design, and it needs no ABI: a
  hostcall is a message on a queue the host drains and an answer on a
  queue it pushes to, which is measured working against this tree today
  with no new machinery. The one thing with a deadline is reserving a
  correlation token in the request encoding before the first hostcall
  ships, since a guest may have several outstanding at once.
- `DV_FLAG_UNSAFE_DEBUG` is a real hole, deliberately.

  A host that sets it gets the whole `debug` library back and, with it,
  the endpoint forgery route and the budget escape this release closed.
  That is profile A's configuration and it is supported -- but the flag
  is not a convenience toggle, and an instance carrying it should be
  treated as running trusted code. `dv_check` asserts that a program in
  such an instance can still switch its own budget off, so the cost is
  recorded in a test rather than only here.
- Section 10.7's precondition that a snapshot capture involve a single
  thread is documented but not enforced: nested coroutines are captured
  rather than refused. Audit finding 14, and part of the hibernation
  block above.

### Upgrading

**A program running inside an instance now gets a narrowed `debug`
library.** This is the one change here that can break working code.

Twelve of its sixteen functions raise instead of running: `debug`,
`getregistry`, `getmetatable`, `setmetatable`, `getupvalue`,
`setupvalue`, `upvalueid`, `upvaluejoin`, `getuservalue`,
`setuservalue`, `sethook` and `setlocal`. Each names what it would have
defeated, so a program that hits one reports something a human can act
on rather than "attempt to call a nil value". `getinfo`, `getlocal`,
`gethook` and `traceback` are unchanged: a program may read its own
frames.

This applies to instances only -- states created by `dv_new`, which
includes every child the swarm layer spawns. The `diluvium` and
`diluvium_compiler` binaries, the browser build and anything embedding
the runtime through `luaL_openlibs` are unaffected, and the upstream
test suite still drives the whole library.

A host that wants the old behaviour sets `DV_FLAG_UNSAFE_DEBUG` in
`dv_config.flags`. Do that only where the program is one you wrote or
generated yourself: it restores the forgery route, the registry and the
budget escape together, which is why it is spelled that way.

Snapshots are unaffected. The twelve names are still present -- they
are refusals, not deletions -- so the permanents fingerprint is
unchanged and a snapshot taken by 5.5.1_build3 still restores. A
snapshot also crosses `DV_FLAG_UNSAFE_DEBUG` in both directions, and
the permanent resolves in the restoring instance, so a program captured
holding `debug.sethook` wakes with whichever one the instance it wakes
in is entitled to.

**An instance no longer has `io`, `os` or `package`, nor `dofile` and
`loadfile`.** This is the breaking change in this release.

Nothing fails at load time -- sealing cannot be checked statically -- so
a program that uses `os` reports `attempt to index a nil value (global
'os')` when it reaches that line, and a program whose only use is on an
error path will not fail until that path runs. Grep your programs for
`os.`, `io.`, `package.`, `require`, `dofile` and `loadfile` rather than
relying on a test pass.

Two ways forward. Prefer handing the program what it needs through a
queue: section 8.3 already says the host owns the clock, and a value that
arrives as a message is one that can be replayed and faked in a test.
Failing that, set `DV_FLAG_UNSAFE_STDLIB` (`unsafe_stdlib` in Rust and
Python, `unsafeStdlib` in JavaScript, `dvs_allow_unsafe_stdlib` for a
swarm) and understand that it makes `dv_usage` approximate and the swarm
non-replayable.

A program that feature-detects -- `if os and os.time then` -- keeps
working and takes its own fallback, which is why the libraries are
removed rather than replaced with stubs that raise.

`print` is unaffected; it is in the base library and does not go through
`io`.

`LUAC_FORMAT` is unchanged at 0x46; chunks compiled by 5.5.1_build3
load without recompiling.


## [5.5.1_build3] - 2026-08-10 (prerelease)

`v5.5.1_build3` &middot; Lua 5.5.1 &middot; bytecode format `0x46`

**A pre-release, deliberately.** Not because it is unfinished or
untested -- the suite, the sanitizers and the fuzzers are green, and the
feature set below is complete -- but because the configuration it is
*supported in* is narrower than the feature set it ships. Hibernation is
switched off and should stay off; the capability layer is a structuring
device rather than a security boundary, so every program loaded must be
one you wrote or templated. Both are spelled out under **Known issues**,
which is the part of these notes to read before deploying anything.

`latest` stays on 5.5.1_build2 for that reason, and the release mirror
does not carry this one. A deployment that wants it should name the tag.

Two things in it, and the second is the larger one.

Compiled chunks are checked at load time instead of being trusted,
which closes finding 8.

And Diluvium becomes a messaging runtime: a program can hold bounded
queues, park on them, and be driven by a host that moves bytes between
instances -- with a C ABI for embedding one instance, an optional
library for supervising many, and snapshot and restore underneath. The
design and its milestones are `doc/Messaging.md`; what is finished, what
is deliberately switched off, and what a deployment is accepting are in
**Known issues** below and in section 18 of that document.

Read the profiles in 18.2 before deploying this. The short version:
**hibernation is off by default and should stay off** in this release,
and the capability layer is a structuring device rather than a security
boundary while the `debug` library is available to guests. Everything
else in the messaging feature set is finished and tested.

### Added

- `msgpack`: a codec that round-trips a Lua value graph.

  Encode, decode, `as_array` and `as_map` for the shapes msgpack can
  represent but Lua cannot distinguish (an empty table is a map, not an
  array -- one of several places this bites), and `msgpack.ext` for
  application ext codes 0x10 to 0x7F. Codes below 0x10 are reserved by
  the registry in section 5.5 and are refused in both directions, so a
  program cannot write bytes only the runtime is supposed to mean
  something by.

  Integers stay integers and floats stay floats across a round trip,
  which is a property the queue layer depends on rather than a nicety.
- `queue`: bounded message queues, and a program that can park on one.

  `queue.declare`, `lookup`, `push`, `pop`, `len`, `capacity`,
  `destroy`, `disable`, and `queue.wait` over a set of them with an
  optional timeout. Queues are bounded on purpose: a full queue blocks
  the sender or fails the push, so backpressure is visible instead of
  being absorbed by memory growth.

  A program that calls `queue.wait` with nothing to read parks, and its
  host decides when it runs again. That is the whole shape of the
  runtime: no threads, no scheduler, no callbacks -- a program is a
  coroutine that stops when it has nothing to do.
- `endpoint`: a queue handle for something that is not in this state.

  A program receives an *endpoint reference* in a message and calls
  `endpoint.bind`, and what it gets back is an ordinary queue handle --
  `push`, `len`, `wait` all work unchanged. A sender cannot tell an
  endpoint from a local queue and does not need to.

  The runtime never learns what a reference means. The host resolves it,
  either through a callback or by pre-authorising bytes with
  `dv_endpoint_allow`, and then moves bytes between instances itself. A
  three-instance relay is five lines of Lua and no C on either side.
- `diluvium --task`: run a program that waits.

  The CLI grew a second entry mode, hosted on a coroutine, so a program
  that parks on `queue.wait` can be run from the command line and driven
  to completion. Ctrl-C interrupts a runaway loop in both modes.
- The instance ABI (`dv.h`, `libdiluvium`): one sandboxed instance,
  embeddable in about a dozen calls.

  `dv_new`, `dv_load`, `dv_run`, `dv_resume`, `dv_free`; queue push and
  pop by name; endpoint resolution; `dv_set_budget`, `dv_usage`,
  `dv_exceeded`; `dv_snapshot` and `dv_restore`. An instance never runs
  unbounded: a budget caps instructions and memory, and exceeding one
  stops the program with an error rather than the process with an abort.

  The header is self-contained -- no Lua header, no internal type -- and
  the contract tests are written against it alone, which is how that
  claim is kept true. Bindings for Rust (including a wasmtime host),
  Python and JavaScript ship with it, and the JavaScript one carries a
  portable WASI preview-1 host so a `.wasm` build runs in Node with no
  native dependency.
- Snapshot and restore: a running program's state as bytes.

  A parked instance can be written out and read back -- the value graph
  including cycles and shared references, closures with their upvalues,
  suspended coroutines with their frames, and content-addressed
  prototypes so a snapshot names code rather than carrying it. A
  permanents table keeps host objects out of the bytes.

  Restore treats its input as hostile: a header with a runtime
  fingerprint, structural validation, and a structure-aware fuzzer that
  mutates real snapshots and asserts a refusal rather than a crash. See
  **Known issues** for what is not finished here.
- `libdiluvium-swarm` (`dvs.h`): supervising many instances, as a
  separate library.

  An instance table, one parent link each, a capability set per
  instance, and a step function that drains each program's
  `system/lifecycle` queue and acts on what it finds -- spawn, kill,
  hibernate, query. Capabilities attenuate: a supervisor can never grant
  a child more than it holds, and `dvs_kill` takes the subtree because
  reparenting is harder to remove once something depends on it. Spawns
  are rate-limited per step, because a self-rewriting system produces a
  fork bomb eventually as a bug rather than an attack.

  There is no supervisor type, and that is the design rather than an
  omission: a supervisor is a program holding one capability. Restart
  strategies, backoff, routing and topology are ordinary Diluvium
  programs, which for a system whose programs are generated at runtime
  is the entire point.

  An app embedding a single sandbox links none of this.
- `make footprint`: what a resident instance costs, measured.

  42 KB for an instance parked on a queue -- 41 MB for a thousand, 410
  MB for ten thousand, roughly 25,000 on a 1 GB machine. Measured
  through `dv_usage` rather than RSS so the number is the same on every
  machine. It prints and asserts nothing: a threshold here would fail
  when someone adds a library rather than when something is wrong.

  This is the number to plan capacity with, and it had been guessed at
  from a snapshot's size (about 1.8 KB), which is the wrong figure once
  instances stay resident.

### Fixed

- The swarm layer's own audit found fourteen defects in it, and the four
  that a supervisor would hit first are fixed.

  A clean exit was reported to the parent as `"faulted"`, because the
  instance's last error is sticky and nothing cleared it -- so a
  supervisor restarted healthy children. Certain to happen, not a corner
  case. A kill or hibernate request narrowed a 64-bit id to 32 bits,
  which destroyed a *different live instance* instead of refusing the
  request. A spawn's code was truncated at the first zero byte, and the
  child ran a prefix while the parent was told the spawn succeeded --
  harmless for source, silent corruption for bytecode. And a budget
  written the way section 9.1 documents it, nested under `budget = {...}`,
  was ignored: the child ran unbudgeted, which let a program escape its
  own budget through a child and hang the host's step loop.

  Also: a fault's detail was read from an instance the same function had
  already freed; a capability wildcard could *widen* a grant instead of
  narrowing it; querying a hibernated instance dereferenced a null; and
  subtree kill recursed once per link where its own comment said it did
  not (measured before fixing: not reachable on any machine that could
  hold the instances, and fixed anyway so the code matches the comment).
- A reference could not be passed in a message, which is the shape a
  router has.

  A reference is an opaque object, so it went onto the wire as a plain
  one-element array: a program could use an endpoint it was handed but
  could not hand one on. The codec's resolver seam had an encode hook
  for exactly this and nothing implemented it -- and could not have, since
  the hook was only offered values the codec could not encode, and this
  one it could. Asserted now on the wire and end to end through two
  instances.
- A five-byte message could make the decoder ask for 131 MB.

  A map header claiming a huge length pre-sized a table before any
  bytes were read. Table pre-sizing is now clamped by what is actually
  left in the buffer. Found by feeding the token cursor 400,000 hostile
  inputs under AddressSanitizer, which also found an integer overflow
  that only bites where `size_t` is 32 bits -- which is wasm32, one of
  the platforms this ships for.
- `dv_resume` invented a timeout that had never elapsed.

  A host naming a queue that was live, enabled and empty was told
  `"timeout"` -- to a program that had passed no timeout, which would
  then take that branch and index the nil it was handed. It now stays
  parked and reports idle, which the host may retry. The CLI host had
  always done this correctly, so two in-tree hosts of one protocol had
  disagreed.
- Three CI jobs had been red on every run, and the tests that only ran
  there were the reason to care.

  The wasm job needed a wasmtime feature that had been renamed, the Rust
  binding pinned a wasmtime four major versions back, and a
  library-loading test needed a container it did not have. Asking the
  same question of everything else found more: no contract test had ever
  run under a sanitizer (which found undefined behaviour on its first
  run), the token cursor had never seen malformed input, four of six
  skipped tests were skipped for reasons that were factually wrong, and
  `libdiluvium-swarm` -- named as a release artifact -- was never built
  by anything. All six now run, and the swarm library's layer boundary is
  checked at the linker rather than by inspection.

### Security

- The bytecode loader verifies an instruction's operands against the
  prototype that owns them.

  Lua has shipped no bytecode verifier since 5.2, and Diluvium
  inherited that. `script/fuzz_exec.py` measured what it costs:
  roughly 7% of single-byte-mutated chunks crashed the release
  interpreter when run -- segmentation faults and
  `munmap_chunk(): invalid pointer`, not errors -- and about a fifth
  of those were out-of-bounds heap *writes*. The loader reported
  clean only because `script/fuzz_undump.lua` never executed what it
  accepted.

  `luai_verifycode` is now implemented rather than empty. Every
  instruction's register, constant, upvalue and prototype index is
  checked against the prototype's own limits, and every jump target
  against its code length, before the chunk is handed back. The check
  also reaches past the instruction stream: line info must cover the
  code or be absent (a short one reads out of bounds on the first
  error), absolute line entries must be ordered and in range, and a
  few operands with undefined behaviour at the extremes (a table hash
  size that would shift a word by its full width) are bounded.

  Two fuzzers now gate it. `script/fuzz_exec.py` flips random bytes
  and measures the accident rate; `script/fuzz_struct.py` is new and
  measures the attack rate -- it finds the code array and sets each
  operand out of range for the prototype that owns it, which is
  exactly what the verifier checks. On one corpus that turns 111
  crashes into none.

  One opcode needed more than the verifier. `OP_SETLIST` (and the
  vararg-table path) read a register as a table without testing it
  was one -- a dataflow property a load-time check cannot settle --
  so the VM now tests it and raises a catchable error rather than
  dereferencing a wild pointer, the way its sibling opcodes already
  do. With that, both fuzzers pass at `--allowed 0`: no single-byte
  or operand mutation crashes the release interpreter on the corpus.

  The claim this supports is that **malformed bytecode is refused or
  errors rather than crashing**. It is not that bytecode is safe: Lua
  5.1 shipped a fuller checker than this one and still had escapes.
  `load(bytes, name, "t")` remains the complete mitigation, and
  inspecting a chunk with `diluvium_compiler -r` remains safer than
  running it.
- A secure (`~`) function's strings no longer fall out of a single
  XOR pass over the dump.

  The scramble was one repeated byte, and had been since the feature
  was written; the two rounds of fixes before this one were about
  *where* it was applied, never what it was. So `strings` on a dump
  found nothing, exactly as advertised -- and `tr` or two lines of
  `xxd` recovered every hidden string at once, which is not
  meaningfully better than the text editor the README says a secure
  function defends against. The gap was between the claim and the
  constant, not in the coverage.

  It is now a generated keystream, seeded from the block length so
  blocks do not all share a prefix. `test_secure_dump.lua` sweeps all
  256 single-byte keys rather than checking the one in `ldump.c`, so
  the test states a property of the encoding instead of a fact about
  a number, and the CI obfuscation audit does the same sweep over the
  real `luac` output. Verified to fail on the previous scheme.

  Two properties are now asserted because other work depends on them.
  The scramble is deterministic -- no nonce, nothing carried between
  blocks -- because content-addressing prototypes by the hash of
  their stripped dump needs identical source to give identical bytes,
  and a nonce would have broken that silently, round-tripping
  perfectly while the cache stopped working. And it is self-inverse,
  which is what lets the loader hold the same function under another
  name.

  This is still obfuscation and still not encryption. What changed is
  that recovering the strings now takes reading these sources and
  implementing the keystream -- trivial for anyone who wants to, and
  no longer one shell command for anyone who does not.
- An endpoint reference could be forged by a guest, two ways. One is
  closed; the other is why the capability layer is not yet a security
  boundary.

  Section 7.3 claims a reference "cannot be forged" because there is no
  constructor anywhere. There was one: `msgpack.decode` is callable by
  the program, and it ran the host's resolver on whatever bytes it was
  handed -- so a program could write `msgpack.decode('\xd4\x02' .. name)`
  and get a genuine reference to any peer the host had authorised.
  Proven end to end against a host that had authorised one peer and
  delivered nothing, where the guest reached that peer's queue. The
  reference was a guessable name, not a capability.

  Bytes that arrive from the host now resolve; bytes a program decodes
  itself surface as an inert opaque value. And they cannot be pushed
  back out to be re-decoded by the trusted path, because reserved ext
  codes are now refused at the point they would be written.

  **Not closed:** `debug.getmetatable` reaches the reference metatable
  and `debug.getregistry` reaches everything else, so a program holding
  one real reference can still mint one to any peer name it can guess.
  No scheme that keeps a reference's identity inside the runtime fixes
  that while the `debug` library is open to guests, which is why
  narrowing that library is the first item of the next profile rather
  than a patch here.
- A reserved ext code could be written from a program.

  `msgpack.ext` refuses codes below 0x10, but the wrapper it returns is
  an ordinary table: `w = msgpack.ext(0x10, s)` and then `w[3] = 0x02`
  produced exactly what the constructor had just refused. The check now
  runs where the bytes are written, because a constructor cannot vouch
  for a value that stays mutable.

  Filed as tidiness and turned out to be the security fix: it is what
  stops a decoded endpoint reference from being laundered back through a
  queue into the host's trusted delivery path.

### Known issues

- **Hibernation is switched off by default, and this release recommends
  leaving it off.**

  `dvs_hibernate` refuses unless a host calls `dvs_allow_hibernation`
  first. The reason is a defect the layer above cannot work around: the
  thread record does not carry `u2.funcidx`, so an error raised in a
  *restored* program unwinds from the stack base instead of the frame
  that raised it, closing every to-be-closed slot in the thread and
  writing the error object over the driver's own function slot. That is
  memory corruption, not a wrong answer, and the ordinary
  wake-then-error path reaches it.

  The switch exists to make the defect unreachable rather than
  documented. A deployment that keeps agent state at the application
  level and spawns a fresh instance per unit of work never enters that
  path, and pays little for it: `dv_new` plus `dv_load` of a small chunk
  is comparable to `dv_new` plus `dv_restore` of a value graph. Sizing
  for that: 42 KB per resident instance (`make footprint`).

  Four smaller snapshot defects sit behind the same switch: a woken
  instance's instruction budget is not re-armed, the swarm layer passes
  no host-identity stamp so its own snapshots are not authenticated,
  endpoints do not survive a snapshot, and the snapshot fuzzer's
  field-validation coverage is currently hollow -- a digest added later
  refuses every mutant before the field checks it was built to exercise,
  so "0 crashes" there is true but proves less than it appears to.
- **The capability layer is not a security boundary in this release.**

  It is a structuring device, and a good one: attenuation, subtree kill
  and per-instance budgets all work and are tested. But a program that
  holds one endpoint reference can forge another through the `debug`
  library, so a deployment must treat every program it loads as trusted
  -- written or templated by the operator, not generated by an untrusted
  party and not accepting arbitrary code from a user.

  Section 18.2 of `doc/Messaging.md` calls this profile A and states what
  closing the gap requires.
- Two smaller sharp edges worth knowing.

  Rebinding an endpoint token whose queue was destroyed returns the
  destroyed handle and poisons the token permanently -- a program should
  not `destroy` a bound endpoint queue and re-bind it. And section 10.7's
  precondition that a snapshot capture involve a single thread is
  documented but not enforced: nested coroutines are captured rather
  than refused.

### Upgrading

Nothing in the messaging work changes an existing program: the new
libraries are additions, and a program that does not call them behaves
as before. The two new libraries are opened for every state, so a
program with its own global named `queue`, `endpoint` or `msgpack`
will find it shadowed.

`LUAC_FORMAT` is 0x46. Chunks compiled by an earlier Diluvium will
be refused at the header and must be recompiled from source. The
layout did not change; the secure-function scramble did, and a
chunk scrambled under the old one would still parse and decode to
garbage, so the format byte is what turns a silent misread into a
refusal.


## [5.5.1_build2] - 2026-08-08

`v5.5.1_build2` &middot; Lua 5.5.1 &middot; bytecode format `0x45`

A security release for the 5.5 line. Secure (`~`) functions did not
hide string constants that ordinary code in the same chunk also
used, so a shared literal was stored in the dump in the clear.

Only the 5.5 line is affected. Lua 5.5 introduced the saved-string
table this depends on, so 5.4.7 and earlier never had it.

### Added

- `test/test_secure_dump.lua`, covering the dump-level security
  property directly: shared literals, both sibling orders, both sides
  of the short-string boundary, debug names, stripped and unstripped,
  and back-references -- and that all of it still round-trips once a
  string is hidden away from the function that hid it.
- CI's obfuscation audit now shares a literal between a secure
  function and ordinary code, and checks the unstripped dump too.
  Its previous probe used markers only inside the secure function and
  so could not have caught this.
- `CHANGELOG.yaml` is now the source of truth for release notes,
  rendered by `script/changelog.py`.

  Release bodies previously carried no changelog at all -- the whole
  user-visible change list for 5.5.1_build1 was GitHub's
  auto-generated line naming one squashed pull request. That
  auto-generation is off, and the release page is now built from this
  file plus the download guide, which is derived from what a build
  produced rather than from what changed.

  `CHANGELOG.md` and `changelog.json` are generated and committed;
  CI fails when they drift, and the release mirror reads the JSON.
  The `mirror` and `latest` fields replace the mirror's
  hand-maintained tag pins.
- CI checks that the tree agrees with the newest changelog entry.

  The version is written in three places -- `VERSION`,
  `.technoproj` and `src/lua.h` -- and `LUAC_FORMAT` in a fourth.
  `script/changelog.py consistency` fails when any of them drifts
  from the entry that claims to describe them.
- A release cannot be published for a tag the changelog does not
  describe as released, so a release page can no longer say
  "unreleased".
- Performance is tracked per release, in `BUILDSTATS.json`.

  `script/bench.lua` measures thirteen cases, Diluvium's own
  constructs among them -- f-strings with and without a format spec,
  `switch`, safe navigation, `defer`, and a dump/load round trip
  through a secure function -- so the cost of the features this fork
  exists for is measured rather than assumed.

  The comparable figure is the VM instruction count, not elapsed
  time. It is deterministic: the same code on the same build gives
  the same number on any machine, so a movement in it is real work
  added or removed, where a wall-clock movement on a shared runner
  usually is not. Counting uses a count hook rather than a patched
  VM, so the harness is ordinary Lua and runs anywhere Diluvium
  runs. Times are recorded beside the counts and are advisory.

  `build_stats.sh compare` reports instruction deltas alongside size
  deltas and can fail over a percentage, so a performance regression
  can be refused rather than merely logged. Counts are comparable
  within a build configuration: the debug build changes codegen
  parameters and so emits different bytecode.

### Fixed

- The bytecode loader leaked memory on every malformed chunk it
  refused.

  `loadString` held a secure function's scratch buffer in a local
  across `loadVector`, which raises on a truncated chunk, so the
  buffer was never freed. A program refusing untrusted bytecode in a
  loop leaked without bound. Short strings now unscramble in a local
  buffer and long ones in the string's own storage, so there is no
  allocation to lose. Present since the 5.5.1 rebase.
- A corrupt string size is rejected by name instead of being acted on.
- The analysis report decoded table constructor sizes with the wrong
  instruction operands.

  `OP_NEWTABLE` is an `ivABC` instruction, where `vB` is six bits and
  `vC` ten, against eight each for `B` and `C`. `analyze.c` still
  read it as Lua 5.4 did, so it took two bits of `vC` along with
  `vB` and started two bits into `vC` -- wrong array and hash sizes
  in every report, and a shift wide enough to be undefined
  behaviour. The guard that would have caught it is a debug-build
  assertion, so release builds read the wrong bits in silence.
  Found by UBSan on a valid chunk.

### Security

- Secure functions no longer leak strings that ordinary code shares.

  Lua 5.5 writes each distinct string in a chunk once and refers back
  to it by index. Scrambling decided by a function's position in the
  prototype tree stops being sound under that, because a string
  shared between a secure function and ordinary code has exactly one
  stored copy -- at whichever site was written first. A function
  dumps its own constants before recursing into its children, so a
  literal shared with the enclosing function was always stored
  unscrambled, whatever the source order:

      local tag = "license-key";
      ~function check() return "license-key" end

  `strings` found it. Among siblings it depended on which was dumped
  first, so the same source leaked or did not depending on where else
  a literal happened to appear. It round-tripped correctly either
  way, which is why nothing failed: the function was marked secure
  and the bytes simply were not there.

  The dump now walks the whole prototype tree before writing
  anything and marks every string a secure function will contribute;
  a marked string is scrambled wherever it is written. A consequence
  worth knowing: a literal shared with a secure function is hidden in
  the ordinary function's copy too. There is only the one copy, and
  the secure function decides.
- `LUAC_FORMAT` moves from 0x44 to 0x45.

  Because a string's secrecy is no longer implied by its position, a
  written string's size field now carries a scramble flag in its low
  bit. That is a format change, so the byte is bumped and stale
  chunks are refused rather than misread.

### Known issues

- Compiled chunks from an untrusted source are not safe to run.

  Instructions carry register, constant and upvalue indices that
  nothing checks against the prototype that owns them, so a corrupt
  or hostile chunk can reach memory it should not. Measured with
  `script/fuzz_exec.py`: about 7% of single-byte-mutated chunks
  crash the interpreter when run, and roughly a fifth of those are
  out-of-bounds heap writes rather than mere crashes.

  This is Lua's position as much as Diluvium's -- Lua has shipped no
  bytecode verifier since 5.2 -- but it deserves stating outright
  here, because secure functions and the analysis report exist so
  that a chunk somebody else compiled can be handed to you. The
  complete mitigation is Lua's own `mode` argument:
  `load(bytes, name, "t")` refuses binary chunks.

  Inspecting is safer than running: `diluvium_compiler -r` describes
  a chunk without executing it, and the loader alone survived 30,000
  mutated chunks without a crash. Safer is not safe. A load-time
  verifier is the fix and is the largest open item on the runtime.
  Source `.lua` files are unaffected.

### Upgrading

Bytecode compiled by 5.5.1_build1 will not load in 5.5.1_build2, and
the reverse. Recompile any `.luac` produced by build1. Source is
unaffected, and nothing about the language changed.

This release also states the fork's compatibility promise outright
(see `Compatibility` in the README), so that "stable" means
something specific rather than being a tone of voice. In short:
source compatibility with stock Lua is absolute and will not change;
the 5.5 syntax is settled and keeps its meaning; the bytecode format
may move between builds, and a stale chunk is refused rather than
misread. The next format change is expected when decimal literals
land.


## [5.5.1_build1] - 2026-08-07

`v5.5.1_build1` &middot; Lua 5.5.1 &middot; bytecode format `0x44`

First release of the 5.5 line, and the one that brings the language
work: `switch`, `defer`, `with`, safe navigation, compound
assignment and f-string format specifications, plus a rewritten
interactive interpreter that no longer depends on GNU readline.

Named `5.5.1_build1` rather than a release candidate to stay out of
upstream Lua's version space -- upstream will never ship that
suffix, so a Diluvium build cannot be mistaken for one.

### Added

- `switch` statement. The subject is evaluated once, a case can list
  several values, and there is no fallthrough.

  It is a contextual keyword, so existing code using `switch` as a
  name keeps working. The one consequence is that a subject cannot
  start with `(`, a string or a table constructor, because
  `switch (x)`, `switch "s"` and `switch {}` are all calls in stock
  Lua and have to keep meaning that.
- `defer` and `with`, for scope-bound cleanup.

  `defer stat` runs a statement however the block is left. `with
  NAME = expr do ... end` binds a to-be-closed local scoped to the
  block. Both desugar to Lua's to-be-closed variables, so ordering
  and unwinding are inherited rather than invented: they run in
  reverse declaration order on end of block, `break`, `goto`,
  `return`, an error, and `coroutine.close`.
- Safe navigation, `a?.b` and `a?[k]`.

  Once the value left of a `?` is nil the whole remaining chain is
  skipped -- nothing further is indexed or called -- and the result
  is nil. It tests nil, not falsiness, so `false?.x` still raises.
- Compound assignment: `+=`, `-=`, `*=`, `/=`, `//=`, `%=`, `^=`,
  `|=`, `&=`, `<<=`, `>>=`, `..=` and `??=`.

  The target's prefix is evaluated once, so `t[next_key()] += 1`
  calls `next_key` a single time. There is no `~=` form, since that
  already means "not equal".
- F-string format specifications, `$"{value::%.2f}"`.

  Everything after `::` is handed to `string.format`. It is `::` and
  not the `:` other languages use because `:` already introduces a
  method call, and `$"{obj:method()}"` has to keep meaning that.
- A built-in line editor: syntax highlighting as you type, tab
  completion through tables and metatable `__index`, and persistent
  history in `~/.diluvium_history`.

  `NO_COLOR`, `DILUVIUM_NO_COLOR` and `TERM=dumb` turn highlighting
  off. `diluvium -h` lists the options and `help()` explains what
  Diluvium adds to Lua.
- The REPL's intelligence is now shared with every front end.

  Telling unfinished input from broken input, echoing expressions and
  completing names live in `drepl.c` -- on-top code using only the
  public C API -- so the interpreter and the WASM host run one
  implementation. The WASM builds export `repl_eval`, `repl_complete`
  and `reset_lua`. Before this a browser front end could only tell
  "keep typing" from "that's wrong" by matching the text of Lua's
  error messages.
- `doc/repl-reference.html`, a working browser REPL and the reference for driving the WASM build.
- Build statistics. `script/build_stats.sh` records every artifact's
  size plus `text`/`data`/`bss` for the native ones, which is what
  says where growth came from rather than only that it happened.
  `BUILDSTATS.json` ships as a release asset, so every release is a
  permanent data point.
- `doc/Analyzer.md`, describing what the bytecode analyzer computes today and the four limits that shape it.

### Changed

- Rebased onto Lua 5.5.1, from 5.4.7.

  Diluvium's changes to the Lua sources are held to 14 files, checked
  against pristine upstream by `script/patch_series.sh` in CI, which
  is what makes a rebase of this size tractable.
- F-strings rewritten.

  Escape handling is now shared with plain strings, so `\x`, `\ddd`,
  `\u` and `\z` mean the same thing inside an f-string as outside --
  they were silently wrong before. Nesting works, interpolation
  resolves `tostring` through `_ENV` so a sandbox can control it, and
  a whole f-string compiles to a single N-ary `CONCAT` rather than a
  chain of pairwise ones.

### Removed

- GNU readline.

  It was GPLv3, which made the released binaries a combined work
  under GPLv3 rather than the Apache-2.0 the repository advertises,
  and statically linked it was larger than the whole runtime. The
  replacement is `dline.c`, written rather than vendored so the tree
  stays under one licence. The binary now links only libc and libm,
  and grew 13 KB for it.

### Fixed

- F-string nesting and escape sequences (handoff findings 6 and 7).
- `$` no longer falls through to create `$`-prefixed identifiers.

### Known issues

- Secure functions leak string constants that ordinary code in the
  same chunk also uses. Fixed in 5.5.1_build2; see that entry. A
  `~function` whose literals are unique to it is unaffected.

### Upgrading

Bytecode from the 5.4 line will not load: this is a different Lua
release with a different bytecode format. Recompile. Source is
backward compatible, as ever -- every new construct is a syntax
error in stock Lua and none of them takes a reserved word.


## [5.5.1_rc1] - 2026-08-06 (prerelease, tagged, not published)

`v5.5.1_rc1` &middot; Lua 5.5.1 &middot; bytecode format `0x44`

The rebase itself, tagged but never published as a release. Recorded
here because it is where the 5.5.1 base came from; the language work
landed afterwards, in 5.5.1_build1.

### Changed

- Rebased Diluvium onto Lua 5.5.1, inheriting upstream's changes since 5.4.7.
- Platform builds fixed for the new base.

### Fixed

- `files.lua` guards its Linux-only `/dev/full` sub-test, which is not portable to CI.


## [5.4.7] - 2026-08-05

`v5.4.7_release` &middot; Lua 5.4.7 &middot; bytecode format `0x44`

The first Diluvium release proper, carrying string interpolation,
null coalescing, secure functions and the bytecode analysis report,
and the round of correctness work that made them trustworthy.

### Added

- String interpolation, `$"Hello, {name}!"`.
- Null coalescing `??`, which short-circuits and needs no dedicated opcode.
- Secure functions, `~function`, whose contents are obfuscated at rest in the dump.
- A bytecode analysis report, `diluvium_compiler -r`, for reading what a compiled chunk will do.
- `script/patch_series.sh`: generates Diluvium's patch series against
  pristine upstream Lua and fails CI when a core file diverges
  without being allowlisted. This is what keeps the fork rebaseable.
- Reworked CI. Every workflow can be run by hand against any commit,
  and releases are opt-in -- a manual Release run defaults to
  `publish: false`, so it is a full rehearsal that leaves the
  Releases page untouched.

### Changed

- `LUAC_FORMAT` set to 0x44.

  Diluvium bytecode is not loadable by stock Lua, so it now carries
  its own format byte. Stock Lua rejects a Diluvium chunk at the
  header instead of misparsing it, and the reverse.
- The string hash seed is fixed, so `pairs` iteration order is deterministic across runs.

### Fixed

- `local ~function` silently created a global instead of a local.
- Obfuscation covered only about a quarter of a secure function: the scramble length was an instruction count where it needed to be a byte count.
- Closures nested inside a secure function were not obfuscated; `is_encrypted` now propagates to them.
- `??` evaluated both operands. It now compiles as a branch, and `OP_2Q` is gone.

### Known issues

- GNU readline is statically linked into these binaries and is
  GPLv3, which makes the published artifacts a combined work under
  GPLv3 rather than Apache-2.0. Source availability is satisfied on
  both sides; what is missing is disclosure, which is what this note
  is. Resolved from 5.5.1_build1, where readline left the build.


## [5.4.7-rc4] - 2026-01-21 (prerelease)

`v5.4.7_rc4` &middot; Lua 5.4.7 &middot; bytecode format `0x0`

The last of four January release candidates -- `v5.4.7_rc`,
`v5.4.7_rc2`, `v5.4.7_rc3` and `v5.4.7_rc4`, which differ from one
another only in build fixes and shipped no notes.

They are deliberately excluded from the release mirror. They predate
`SHA256SUMS.txt`, so nothing about them can be verified after the
fact, and they use the pre-WASI asset names, so current tooling
cannot load them. They are left published as history rather than as
something to download.

### Known issues

- Bytecode carries the stock Lua format byte (0) despite not being
  loadable by stock Lua, so a mismatched chunk is misparsed rather
  than refused. Fixed in 5.4.7.
- Secure functions obfuscate only part of their contents, and not nested closures at all. Fixed in 5.4.7.
