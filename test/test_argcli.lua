-- test_argcli.lua
-- The command-line library (lib/argcli.lua) as the binary carries it:
-- `require("argcli")` here is the embedded copy, which is what a program
-- gets. Parsing, validation, help, completion and spec mistakes, then the
-- path checks against a stub and against this host's own fs/stat.

local pass, fail = 0, 0
local function ok(cond, what)
    if cond then pass = pass + 1
    else fail = fail + 1; print(string.format("[FAIL] %s", what)) end
end
local function eq(got, want, what)
    ok(got == want, string.format("%s (got %s, want %s)",
        what, tostring(got), tostring(want)))
end
local function has(text, needle, what)
    ok(type(text) == "string" and text:find(needle, 1, true) ~= nil,
       string.format("%s (got %s)", what, tostring(text)))
end
local function raises(f, needle, what)
    local good, err = pcall(f)
    ok(not good and tostring(err):find(needle, 1, true) ~= nil,
       string.format("%s (got %s)", what, tostring(err)))
end

local argcli = require("argcli")
eq(type(argcli.command), "function", "require('argcli') answers the library")
eq(rawget(_G, "argcli"), nil, "and makes no global")

-- ---- the header is the library ---------------------------------------

do
    local check = loadfile("../script/embed_lib.lua")
    if check and io.open("../lib/argcli.lua", "rb") then
        ok(check("--check", ".."),
           "src/dargcli_src.h is lib/argcli.lua (run script/embed_lib.lua)")
    else
        print("skipped: the embed check needs the source tree beside test/")
    end
end

-- ---- a command tree ---------------------------------------------------

local ran
local cli = argcli.command {
    name = "xyz", help = "Does xyz things",
    flags = { { "-v", "--verbose", inherit = true, help = "Say more" },
              { "--root-only" } },
    commands = {
        { name = "cmd_a", help = "The first thing",
          flags = {
              { "-i", "--ijk", type = "integer", min = 1, max = 10,
                required = true, help = "How many" },
              { "--mode", choices = { "fast", "slow" }, type = "string",
                default = "fast" },
              { "-t", "--tag", type = "string", multiple = true },
              { "-r", "--ratio", type = "number", max = 1 },
              { "-d", "--dry-run" },
              { "--color", type = "boolean" },
          },
          args = { { name = "input", help = "What to read" },
                   { name = "rest", required = false, multiple = true } },
          run = function(opts, result) ran = { opts, result } return 7 end },
        { name = "cmd_b", help = "Has subcommands",
          commands = {
              { name = "sub1",
                commands = {
                    { name = "subsub1",
                      commands = { { name = "subsubsub1",
                                     run = function() return true end } } },
                } },
          } },
        { name = "both", run = function() end,
          commands = { { name = "inner", run = function() return false end } } },
    },
}

local function parse(...) return cli:parse({ ... }) end
local function err_of(...)
    local r, stop = cli:parse({ ... })
    ok(r == nil and stop ~= nil and stop.code == 2,
       "a usage error stops with code 2: " .. table.concat({ ... }, " "))
    return stop and stop.text or ""
end

-- flags and arguments
local r = parse("cmd_a", "-i", "3", "in.txt")
eq(r.opts.ijk, 3, "-i 3 is the integer 3")
eq(math.type(r.opts.ijk), "integer", "  as an integer")
eq(r.opts.input, "in.txt", "the argument lands under its name")
eq(r.opts.mode, "fast", "a default fills an absent flag")
eq(r.opts.verbose, false, "an absent switch is false")
eq(r.opts.dry_run, false, "a dash in a long name is an underscore in opts")
eq(#r.opts.tag, 0, "an absent multiple flag is an empty list")
eq(#r.opts.rest, 0, "an absent multiple argument is an empty list")
eq(r.opts.ratio, nil, "an absent flag with no default is nil")
eq(r.path, "xyz cmd_a", "result.path names the command")
eq(table.concat(r.command, "/"), "cmd_a", "result.command lists it")

r = parse("cmd_a", "-vdi3", "--mode=slow", "-t", "a", "--tag", "b",
          "-r=0.5", "--color", "no", "in", "x", "y")
eq(r.opts.verbose, true, "-vdi3: the first switch")
eq(r.opts.dry_run, true, "-vdi3: the second switch")
eq(r.opts.ijk, 3, "-vdi3: the value glued to the last flag")
eq(r.opts.mode, "slow", "--mode=slow")
eq(table.concat(r.opts.tag, ","), "a,b", "a multiple flag keeps every value")
eq(r.opts.ratio, 0.5, "-r=0.5")
eq(r.opts.color, false, "a boolean reads no")
eq(table.concat(r.opts.rest, ","), "x,y", "the last argument takes the rest")

r = parse("-v", "cmd_a", "--ijk", "1", "--", "-not-a-flag")
eq(r.opts.verbose, true, "a parent's flag before the command")
eq(r.opts.input, "-not-a-flag", "after -- every word is an argument")
r = parse("cmd_a", "-v", "-i", "1", "f")
eq(r.opts.verbose, true, "an inherit flag is typeable under the command")
r = parse("cmd_a", "-i", "1", "f", "-r", "-2.5")
eq(r.opts.ratio, -2.5, "a negative number is a value, not a flag")
r = parse("cmd_a", "-i", "1", "-")
eq(r.opts.input, "-", "a lone dash is an argument")
r = parse("cmd_a", "-i", "1", "-i", "2", "f")
eq(r.opts.ijk, 2, "a repeated single flag keeps the last value")

-- no command line at all is no words
local _, none = cli:parse(nil)
has(none.text, "expected a command", "a nil argv reads as no words")
raises(function() cli:parse("cmd_a") end, "takes the list of words",
       "a string is not a command line")

-- subcommands, four deep
r = parse("cmd_b", "sub1", "subsub1", "subsubsub1")
eq(r.path, "xyz cmd_b sub1 subsub1 subsubsub1", "four levels of command")
eq(#r.command, 4, "  all four in result.command")
r = parse("both")
eq(r.path, "xyz both", "a command with run and subcommands runs bare")
r = parse("both", "inner")
eq(r.path, "xyz both inner", "  and its subcommand is still reachable")

-- validation
has(err_of("cmd_a", "f"), "missing required flag --ijk", "required flag")
has(err_of("cmd_a", "-i", "1"), "missing argument <input>", "required argument")
has(err_of("cmd_a", "-i", "x", "f"), "-i: expected an integer, got 'x'",
    "datatype: integer")
has(err_of("cmd_a", "-i", "1.5", "f"), "expected an integer", "1.5 is no integer")
has(err_of("cmd_a", "-i", "0", "f"), "0 is below the minimum, 1", "min")
has(err_of("cmd_a", "-i", "11", "f"), "11 is above the maximum, 10", "max")
has(err_of("cmd_a", "-i", "1", "-r", "x", "f"), "expected a number", "number")
has(err_of("cmd_a", "-i", "1", "-r", "2", "f"), "above the maximum, 1",
    "max with no min")
has(err_of("cmd_a", "-i", "1", "--mode", "med", "f"),
    "'med' is not one of: fast, slow", "choices")
has(err_of("cmd_a", "-i", "1", "--color", "maybe", "f"),
    "expected true or false", "boolean")
has(err_of("cmd_a", "-i"), "-i needs a value", "a flag at the end needs a value")
has(err_of("cmd_a", "--mode", "--verbose"), "--mode needs a value",
    "a flag is not taken as another flag's value")
has(err_of("cmd_a", "-i", "1", "--dry-run=yes", "f"), "--dry-run takes no value",
    "a switch takes no value")
has(err_of("cmd_a", "--ikj", "1"), "unknown flag --ikj (did you mean '--ijk'?)",
    "an unknown flag, with the near one")
has(err_of("cmd_a", "-z"), "unknown flag -z", "an unknown short flag")
has(err_of("cmd_c"), "unknown command 'cmd_c' (did you mean 'cmd_a'?)",
    "an unknown command, with the near one")
has(err_of("cmd_a", "--root-only", "-i", "1", "f"), "unknown flag --root-only",
    "a flag without inherit stays at its own command")
has(err_of("both", "inner", "extra"), "unexpected argument 'extra'",
    "a word no argument takes")
local text = err_of("cmd_b")
has(text, "xyz cmd_b: expected a command", "a command group needs a command")
has(text, "Usage: xyz cmd_b [flags] <command>", "  and shows its help")
has(err_of("cmd_a", "f"), "Try 'xyz cmd_a --help'.", "an error points at help")

-- ---- help -------------------------------------------------------------

local _, stop = parse("cmd_a", "--help")
eq(stop.code, 0, "--help stops with code 0")
eq(stop.help, true, "  and says it is help")
eq(stop.text, [[
Usage: xyz cmd_a [flags] <input> [rest...]

The first thing

Arguments:
  <input>  What to read
  <rest>   (repeatable)

Flags:
  -i, --ijk <integer>       How many (required; 1..10)
      --mode <string>       (one of: fast, slow; default: fast)
  -t, --tag <string>        (repeatable)
  -r, --ratio <number>      (at most 1)
  -d, --dry-run
      --color <true|false>
  -v, --verbose             Say more
  -h, --help                Show this help]], "the help of a leaf command")
_, stop = parse("cmd_a", "-i", "bad", "-h")
eq(stop.code, 2, "an error before -h is still the error")
_, stop = parse("-h")
has(stop.text, "Commands:\n  cmd_a  The first thing\n  cmd_b  Has subcommands",
    "the root's help lists its commands")
has(stop.text, "Run 'xyz <command> --help' for a command's own help.",
    "  and says where the rest is")
_, stop = parse("cmd_a", "-vh")
eq(stop.help, true, "-h inside a cluster of short flags is help")
eq(cli:help({ "cmd_b", "sub1" }):match("^[^\n]+"),
   "Usage: xyz cmd_b sub1 [flags] <command>", "cli:help(names)")
has(cli:help({ "both" }), "[command]", "an optional subcommand is bracketed")

-- the program's name comes from arg[0] when the spec gives none
local anon = argcli.command { args = { { name = "n", type = "integer" } } }
_, stop = anon:parse({ [0] = "/usr/local/bin/tool.dlua", "x" })
has(stop.text, "tool: <n>: expected an integer", "the name is arg[0]'s basename")

-- ---- run --------------------------------------------------------------

eq(cli:run({ "cmd_a", "-i", "2", "f" }), 7, "run answers the handler's code")
eq(ran[1].ijk, 2, "  and hands it opts")
eq(ran[2].path, "xyz cmd_a", "  and the result")
eq(cli:run({ "cmd_b", "sub1", "subsub1", "subsubsub1" }), 0, "true is exit 0")
eq(cli:run({ "both", "inner" }), 1, "false is exit 1")
eq(cli:run({ "both" }), 0, "nothing is exit 0")
do
    local real_print, lines = print, {}
    print = function(s) lines[#lines + 1] = s end
    local code = cli:run({ "--help" })
    print = real_print
    eq(code, 0, "run prints help and answers 0")
    has(lines[1], "Usage: xyz [flags] <command>", "  on stdout")
end
raises(function()
    argcli.command({ name = "p", args = { { name = "a" } } }):run({ "x" })
end, "'p' has no run function", "run without a handler says so")

-- main ends the program through argcli.exit; a state with no os.exit
-- asks its host with the call `exit`, and under a host that does not end
-- it, returns success and raises anything else
do
    local real_os, real_host = os, host
    local asked = {}
    os = nil
    host = { try = function(call, args)
        asked[#asked + 1] = call .. " " .. tostring(args.code)
        return nil, "denied", "no such call here"
    end }
    eq(cli:main({ "both" }), 0, "main, sealed: success returns 0")
    raises(function() cli:main({ "both", "inner" }) end, "exit status 1",
           "main, sealed: a failure raises its status")
    eq(table.concat(asked, ","), "exit 0,exit 1",
       "main, sealed: the host is asked first, for success too")
    host = nil
    raises(function() cli:main({ "both", "inner" }) end, "exit status 1",
           "main, sealed, no host library: a failure still raises")
    os, host = real_os, real_host
    local seen
    local real_exit = argcli.exit
    argcli.exit = function(code) seen = code return code end
    cli:main({ "cmd_a", "-i", "2", "f" })
    argcli.exit = real_exit
    eq(seen, 7, "main hands run's code to argcli.exit")
end


local function comp(...) return table.concat(cli:complete({ ... }), " ") end
eq(comp(""), "cmd_a cmd_b both", "commands, for an empty word")
eq(comp("cmd_"), "cmd_a cmd_b", "commands, by prefix")
eq(comp("cmd_b", "sub1", ""), "subsub1", "a nested command")
eq(comp("cmd_a", "--"), "--ijk --mode --tag --ratio --dry-run --color --verbose --help",
   "flags in scope, the inherited one too")
eq(comp("cmd_a", "--m"), "--mode", "a flag by prefix")
eq(comp("cmd_a", "--mode", ""), "fast slow", "a flag's choices")
eq(comp("cmd_a", "--mode", "s"), "slow", "  by prefix")
eq(comp("cmd_a", "--mode=s"), "--mode=slow", "  after an equals sign")
eq(comp("cmd_a", "--mode", "=", "s"), "slow", "  as bash splits it")
eq(comp("cmd_a", "--color", ""), "true false", "a boolean's words")
eq(comp("cmd_a", "-i", ""), "", "an integer offers nothing")
eq(comp("cmd_a", "-vi", ""), "", "a value due after a cluster")
eq(comp("nope", ""), "", "nothing under an unknown command")
local pathcli = argcli.command { name = "p", flags = { { "-o", type = "path" } },
    args = { { name = "src", type = "path" }, { name = "n", required = false } } }
eq(table.concat(pathcli:complete({ "" }), " "), ":files", "a path argument")
eq(table.concat(pathcli:complete({ "-o", "x" }), " "), ":files", "a path flag")
eq(table.concat(pathcli:complete({ "a", "" }), " "), "", "the next argument")

_, stop = parse("--argcli-complete", "cmd_a", "--mode", "")
eq(stop.code, 0, "--argcli-complete stops with code 0")
eq(stop.text, "fast\nslow", "  one candidate a line")
_, stop = pathcli:parse({ "--argcli-complete", "" })
eq(stop.text, ":files", "  or the files mark alone")
for i, shell in ipairs({ "bash", "zsh", "fish" }) do
    _, stop = parse("--argcli-completions", shell)
    ok(stop.code == 0 and stop.text:find("xyz --argcli-complete", 1, true) == nil
       and stop.text:find("--argcli-complete", 1, true) ~= nil
       and stop.text:find("_xyz_argcli", 1, true) ~= nil,
       "--argcli-completions " .. shell .. " prints a function for xyz")
end
has(err_of("--argcli-completions", "csh"), "takes one of: bash, zsh, fish",
    "an unknown shell is named")
local dotted = argcli.command { name = "my-tool.v2" }
_, stop = dotted:parse({ "--argcli-completions", "bash" })
has(stop.text, "_my_tool_v2_argcli", "a name is made safe for a function")
has(stop.text, "_argcli my-tool.v2\n", "  and registered as typed")

-- ---- a spec's mistakes raise, by name -----------------------------------

local function bad(spec, needle, what)
    raises(function() argcli.command(spec) end, needle, what)
end
bad({ name = "x", flags = { { "-h" } } }, "-h is reserved for help", "-h")
bad({ name = "x", flags = { { "--help" } } }, "--help is reserved for help",
    "--help")
bad({ name = "x", flags = { { "--argcli-complete" } } },
    "reserved for completion", "the completion flag")
bad({ name = "x", flags = { { "ijk" } } }, "'ijk' is not a flag name",
    "a flag name without dashes")
bad({ name = "x", flags = { {} } }, "a flag needs -x or --word", "a nameless flag")
bad({ name = "x", flags = { { "--a", type = "int" } } }, "unknown type 'int'",
    "an unknown type")
bad({ name = "x", flags = { { "--a", type = "string", min = 1 } } },
    "'min' does not apply to type 'string'", "a check on the wrong type")
bad({ name = "x", flags = { { "--a", type = "integer", min = 5, max = 1 } } },
    "min is above max", "min above max")
bad({ name = "x", flags = { { "--a" }, { "--a" } } }, "--a is declared twice",
    "a flag twice")
bad({ name = "x", flags = { { "--a", required = true } } },
    "a switch cannot be required", "a required switch")
bad({ name = "x", flags = { { "--a", type = "string", required = true,
                              default = "d" } } },
    "required and default contradict", "required with a default")
bad({ name = "x", flags = { { "--name" } },
      commands = { { name = "c", args = { { name = "name" } } } } },
    "would be opts.name", "two things under one key")
bad({ name = "x", args = { { name = "a", multiple = true }, { name = "b" } } },
    "only the last argument may be multiple", "multiple before the end")
bad({ name = "x", args = { { name = "a", required = false }, { name = "b" } } },
    "required but follows an optional", "required after optional")
bad({ name = "x", args = { { name = "a" } }, commands = { { name = "c" } } },
    "subcommands or arguments, not both", "both arguments and subcommands")
bad({ name = "x", commands = { { name = "c" }, { name = "c" } } },
    "command 'c' is declared twice", "a command twice")
bad({ name = "x", commands = { {} } }, "a subcommand needs a name",
    "a nameless subcommand")
bad({ name = "x", flags = { { "--p", type = "path", kind = "socket" } } },
    "kind must be one of: dir, file", "an unknown kind")
bad({ name = "x", flags = { { "--p", type = "path", exists = false,
                              kind = "file" } } },
    "exists = false contradicts", "must not exist, must be a file")

-- ---- path checks, against a stub ----------------------------------------

local world = {
    ["a.txt"] = { exists = true, kind = "file", readable = true, writable = false },
    ["dir"] = { exists = true, kind = "dir", readable = true, writable = true },
    ["secret"] = { exists = true, kind = "file", readable = false, writable = false },
    ["new"] = { exists = false, writable = true },
    ["nowhere/new"] = { exists = false, writable = false },
}
local asked, claims = 0, {}
local real_stat, real_claim = argcli.stat, argcli.claim
argcli.claim = function(p, access) claims[#claims + 1] = p .. ":" .. access end
argcli.stat = function(p)
    asked = asked + 1
    if p == "outside" then return nil, "denied", "not in scope" end
    if p == "broken" then return nil, "error", "'broken': Input/output error" end
    return world[p] or { exists = false, writable = false }
end
local function check(spec, word)
    spec[1], spec.type = "--p", "path"
    local c = argcli.command { name = "t", flags = { spec } }
    local res, st = c:parse({ "--p", word })
    return res and res.opts.p, st and st.text
end
local v, why
v = check({}, "anything")
eq(v, "anything", "a path with no check is taken as written")
eq(asked, 0, "  with no stat")
eq(claims[#claims], "anything:read", "  and claimed for reading")
check({ writable = true }, "new")
eq(claims[#claims], "new:readwrite", "a writable path is claimed for writing")
v = check({ exists = true }, "a.txt")
eq(v, "a.txt", "exists: a file that is there")
v, why = check({ exists = true }, "ghost")
has(why, "--p: 'ghost' does not exist", "exists: one that is not")
v, why = check({ exists = false }, "a.txt")
has(why, "'a.txt' already exists", "must not exist")
eq(check({ exists = false }, "new"), "new", "must not exist: and does not")
eq(check({ kind = "file" }, "a.txt"), "a.txt", "kind file")
v, why = check({ kind = "file" }, "dir")
has(why, "'dir' is not a file", "kind file, given a directory")
v, why = check({ kind = "dir" }, "a.txt")
has(why, "'a.txt' is not a directory", "kind dir, given a file")
v, why = check({ kind = "dir" }, "ghost")
has(why, "'ghost' does not exist", "kind implies it exists")
v, why = check({ not_kind = "dir" }, "dir")
has(why, "'dir' is a directory", "not_kind dir")
eq(check({ not_kind = "dir" }, "new"), "new", "not_kind passes what is not there")
v, why = check({ readable = true }, "secret")
has(why, "'secret' is not readable", "readable")
v, why = check({ writable = true }, "a.txt")
has(why, "'a.txt' is not writable", "writable, of a file that is there")
eq(check({ writable = true }, "new"), "new", "writable, of one that can be made")
v, why = check({ writable = true }, "nowhere/new")
has(why, "'nowhere/new' cannot be created", "writable, of one that cannot")
v, why = check({ exists = true }, "outside")
has(why, "'outside' is outside what this program was granted",
    "a denied path says granted, never missing")
ok(not why:find("does not exist", 1, true), "  and does not say it is missing")
v, why = check({ exists = true }, "broken")
has(why, "cannot check 'broken': 'broken': Input/output error",
    "another failure is passed on in the host's words")
argcli.stat, argcli.claim = real_stat, real_claim

-- ---- path checks, against this host's fs/stat ---------------------------

if host and host.try and host.try("fs/stat", { path = "." }) then
    local here = argcli.command { name = "t", flags = {
        { "--dir", type = "path", kind = "dir" },
        { "--file", type = "path", kind = "file", readable = true },
        { "--out", type = "path", exists = false, writable = true },
    } }
    local res = here:parse({ "--dir", ".", "--file", "test_argcli.lua" })
    ok(res and res.opts.dir == "." and res.opts.file == "test_argcli.lua",
       "a real directory and a real file pass")
    _, stop = here:parse({ "--file", "." })
    has(stop and stop.text, "'.' is not a file", "a real directory is not a file")
    _, stop = here:parse({ "--file", "no-such-file-here" })
    has(stop and stop.text, "'no-such-file-here' does not exist", "a real absence")
    _, stop = here:parse({ "--out", "test_argcli.lua" })
    has(stop and stop.text, "already exists", "a real file already exists")
    _, stop = here:parse({ "--out", "no-such-dir-here/out.txt" })
    has(stop and stop.text, "cannot be created", "no directory to create it in")
else
    print("skipped: this host answers no fs/stat")
end

print(string.format("\n%d passed, %d failed", pass, fail))
if fail > 0 then os.exit(1) end
