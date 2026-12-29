-- argcli: a program's command line, described as a table.
--
--   local argcli = require("argcli")
--   local cli = argcli.command {
--     name = "xyz", help = "Does xyz things",
--     commands = {
--       { name = "cmd_a", help = "The first thing",
--         flags = { { "-i", "--ijk", type = "integer", min = 1, max = 10 } },
--         args  = { { name = "input", type = "path", kind = "file" } },
--         run   = function(opts) print(opts.ijk, opts.input) end },
--     },
--   }
--   return cli:main(arg)
--
-- Pure Lua: nothing here reaches outside the state except `argcli.claim`
-- and `argcli.stat`, which a path argument calls and a host may replace. src/dargcli_src.h is this
-- file as bytes (script/embed_lib.lua writes it), which is how the binary
-- answers `require("argcli")` with nothing installed beside it.

local argcli = {}

-- ==== surface ====
--
-- Entry points:
--   argcli.command(spec) -> cli     check a spec once; a mistake in it raises
--   cli:parse(argv)  -> result      { opts, command, path, run }
--                    |  nil, stop   { code, text, help?, complete? }
--   cli:run(argv)    -> exit code   parse, print what stopped it, or call the
--                                   chosen command's `run(opts, result)`
--   cli:main(argv)                  `run`, then `argcli.exit` with its code
--   cli:help(names)  -> string      the help of the command at that path
--   cli:complete(words) -> list     candidates for the last of `words`
--   argcli.claim(path, access)      what a path argument asks first; replaceable
--   argcli.stat(path)               what a path check asks; replaceable
--   argcli.exit(code)               how `main` ends the program; replaceable
--
-- A spec (every field but `name` on a subcommand is optional):
--   command    { name, help, description, flags = {flag..}, args = {arg..},
--                commands = {command..}, run = function(opts, result) }
--   flag       { "-i", "--ijk", type, help, required, default, multiple,
--                inherit, name, value, + the checks its type allows }
--   arg        { name, type, help, required (default true), default,
--                multiple (last only), + the checks its type allows }
--   checks     min, max (integer, number); choices (string, integer, number);
--              exists, kind, not_kind, readable, writable (path)
--
-- `argv` is Lua's `arg`: the words at 1..n, the program's name at 0. A host
-- that gave the program no command line leaves `arg` nil, which reads as no
-- words.

-- Configurable.
local EXIT_OK, EXIT_USAGE = 0, 2
-- Reserved in every command. A spec that declares either is refused.
local HELP_SHORT, HELP_LONG = "-h", "--help"
-- What a shell's completion function calls: `xyz --argcli-complete <words>`
-- answers one candidate a line, or FILES_MARK alone for "complete a path".
-- `xyz --argcli-completions <shell>` prints the function that calls it.
local COMPLETE_FLAG = "--argcli-complete"
local COMPLETIONS_FLAG = "--argcli-completions"
local FILES_MARK = ":files"
-- The host calls a path argument makes, and the reply status that means the
-- path is outside the program's grant (doc/Hostcall.md).
local CLAIM_CALL = "fs/claim"
local STAT_CALL = "fs/stat"
local EXIT_CALL = "exit"
local STATUS_DENIED = "denied"
-- What a claim asks for: the second when the spec says `writable`.
local ACCESS_READ, ACCESS_WRITE = "read", "readwrite"
local DEFAULT_NAME = "program"
local HELP_INDENT, HELP_GAP = 2, 2
-- An unknown word this close to a known one is offered as "did you mean".
local SUGGEST_DISTANCE = 2

-- Fan-out: the value types. `convert` names a function of `convert` below,
-- `checks` the spec fields this type accepts, `complete` what a shell offers.
local TYPES = {
  flag    = { takes_value = false, label = nil },
  string  = { takes_value = true, label = "string", convert = "string",
              checks = { choices = true } },
  integer = { takes_value = true, label = "integer", convert = "integer",
              checks = { min = true, max = true, choices = true } },
  number  = { takes_value = true, label = "number", convert = "number",
              checks = { min = true, max = true, choices = true } },
  boolean = { takes_value = true, label = "true|false", convert = "boolean",
              complete = { "true", "false" } },
  path    = { takes_value = true, label = "path", convert = "path",
              complete = FILES_MARK,
              checks = { exists = true, kind = true, not_kind = true,
                         readable = true, writable = true } },
}
-- What `boolean` reads. Anything else is refused by name.
local BOOLEAN_WORDS = {
  ["true"] = true, yes = true, on = true, ["1"] = true,
  ["false"] = false, no = false, off = false, ["0"] = false,
}
-- What `kind` and `not_kind` may name, and how an error calls each.
local PATH_KINDS = { file = "a file", dir = "a directory" }
-- Every check a spec may carry, so an unknown one can be told from a check
-- that belongs to another type.
local ALL_CHECKS = { "min", "max", "choices", "exists", "kind", "not_kind",
                     "readable", "writable" }
-- Fan-out: the shells `--argcli-completions` knows, each a template in
-- `SHELL_SCRIPTS` below. @NAME@ is the program, @FUNC@ a name safe in a
-- function identifier.
local SHELLS = { "bash", "zsh", "fish" }

-- ==== depth: the completion functions, one per shell ====

local SHELL_SCRIPTS = {}

-- `-o default` hands an empty reply to readline's own file completion,
-- which is what FILES_MARK asks for and what bash 3.2 can do too.
SHELL_SCRIPTS.bash = [=[
_@FUNC@_argcli() {
  local IFS=$'\n' out
  out=$("${COMP_WORDS[0]}" @COMPLETE@ "${COMP_WORDS[@]:1:COMP_CWORD}" 2>/dev/null) || return
  COMPREPLY=()
  [ "$out" = "@FILES@" ] && return
  COMPREPLY=($(compgen -W "$out" -- "${COMP_WORDS[COMP_CWORD]}"))
}
complete -o default -F _@FUNC@_argcli @NAME@
]=]

SHELL_SCRIPTS.zsh = [=[
_@FUNC@_argcli() {
  local out
  out=$("${words[1]}" @COMPLETE@ "${(@)words[2,CURRENT]}" 2>/dev/null) || return
  if [[ "$out" == "@FILES@" ]]; then
    _files
  elif [[ -n "$out" ]]; then
    compadd -- "${(@f)out}"
  fi
}
compdef _@FUNC@_argcli @NAME@
]=]

SHELL_SCRIPTS.fish = [=[
function __@FUNC@_argcli
    set -l cur (commandline -ct)
    set -l words (commandline -opc) "$cur"
    set -l out ($words[1] @COMPLETE@ $words[2..-1] 2>/dev/null)
    if test "$out[1]" = "@FILES@"
        __fish_complete_path "$cur"
    else
        printf '%s\n' $out
    end
end
complete -c @NAME@ -f -a '(__@FUNC@_argcli)'
]=]

-- ==== depth: small helpers ====

local function quote(s) return "'" .. tostring(s) .. "'" end

local function basename(path)
  local name = tostring(path):match("([^/\\]+)$") or tostring(path)
  return (name:gsub("%.d?lua$", ""))
end

-- Edit distance, for "did you mean". Words here are a few bytes long.
local function distance(a, b)
  local prev = {}
  for j = 0, #b do prev[j] = j end
  for i = 1, #a do
    local row = { [0] = i }
    for j = 1, #b do
      local cost = a:byte(i) == b:byte(j) and 0 or 1
      row[j] = math.min(prev[j] + 1, row[j - 1] + 1, prev[j - 1] + cost)
    end
    prev = row
  end
  return prev[#b]
end

local function suggest(word, known)
  local best, best_d
  for _, k in ipairs(known) do
    local d = distance(word, k)
    if d <= SUGGEST_DISTANCE and (not best_d or d < best_d) then
      best, best_d = k, d
    end
  end
  return best and (" (did you mean " .. quote(best) .. "?)") or ""
end

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

-- ==== depth: the two questions a path argument asks its host ====

local function ask_host(call, args)
  local h = _ENV.host
  if type(h) ~= "table" or type(h.try) ~= "function" then
    return nil, "error", "this host answers no " .. call
  end
  return h.try(call, args)
end

-- A path the person typed is theirs to hand over, so the program says which
-- word it is and what it means to do with it, before it touches the file. A
-- host that grants by path (drt) may answer by granting exactly that; plain
-- diluvium has nothing to grant. The answer is not acted on here: a host
-- that refuses, or knows no such call, says so when the path is used.
function argcli.claim(path, access)
  return ask_host(CLAIM_CALL, { path = path, access = access })
end

-- Answers { exists, kind = "file"|"dir"|"other", readable, writable }, or
-- nil, status, detail. `writable` for a path that is not there says whether
-- it could be created. The default asks the host, so plain diluvium answers
-- with the rights a script has and a host with grants answers inside them.
function argcli.stat(path)
  local value, status, detail = ask_host(STAT_CALL, { path = path })
  if value == nil then return nil, status, detail end
  return value
end

-- Ends the program with `code`. Plain diluvium has os.exit. A sealed
-- program has none, so its host is asked with the call `exit {code}`,
-- which a host that answers it does not return from. Under a host that
-- does not answer it, success returns and anything else raises: the one
-- way left for such a program to make its host exit non-zero.
function argcli.exit(code)
  local oslib = _ENV.os
  if type(oslib) == "table" and type(oslib.exit) == "function" then
    oslib.exit(code, true)
  end
  ask_host(EXIT_CALL, { code = code })
  if code ~= EXIT_OK then error("exit status " .. tostring(code), 0) end
  return code
end

-- ==== depth: text to value, one function per TYPES row ====

local convert = {}

function convert.string(raw) return raw end

function convert.integer(raw)
  local n = math.tointeger(tonumber(raw))
  if n == nil then return nil, "expected an integer, got " .. quote(raw) end
  return n
end

function convert.number(raw)
  local n = tonumber(raw)
  if n == nil or n ~= n then
    return nil, "expected a number, got " .. quote(raw)
  end
  return n
end

function convert.boolean(raw)
  local b = BOOLEAN_WORDS[raw:lower()]
  if b == nil then return nil, "expected true or false, got " .. quote(raw) end
  return b
end

function convert.path(raw, spec)
  if raw == "" then return nil, "expected a path, got an empty word" end
  argcli.claim(raw, spec.writable and ACCESS_WRITE or ACCESS_READ)
  if not spec.asks_host then return raw end
  local st, status, detail = argcli.stat(raw)
  if st == nil then
    if status == STATUS_DENIED then
      return nil, quote(raw) .. " is outside what this program was granted"
    end
    return nil, ("cannot check %s: %s"):format(quote(raw),
                                               tostring(detail or status))
  end
  if spec.exists == false and st.exists then
    return nil, quote(raw) .. " already exists"
  end
  local must_exist = spec.exists or spec.kind or spec.readable
  if must_exist and not st.exists then
    return nil, quote(raw) .. " does not exist"
  end
  if st.exists then
    if spec.kind and st.kind ~= spec.kind then
      return nil, ("%s is not %s"):format(quote(raw), PATH_KINDS[spec.kind])
    end
    if spec.not_kind and st.kind == spec.not_kind then
      return nil, ("%s is %s"):format(quote(raw), PATH_KINDS[spec.not_kind])
    end
    if spec.readable and not st.readable then
      return nil, quote(raw) .. " is not readable"
    end
  end
  if spec.writable and not st.writable then
    return nil, quote(raw) .. (st.exists and " is not writable"
                                          or " cannot be created")
  end
  return raw
end

-- One word to its checked value, or nil and the sentence that says why not.
local function value_of(spec, raw)
  local v, why = convert[spec.T.convert](raw, spec)
  if v == nil then return nil, why end
  if spec.min ~= nil and v < spec.min then
    return nil, ("%s is below the minimum, %s"):format(raw, spec.min)
  end
  if spec.max ~= nil and v > spec.max then
    return nil, ("%s is above the maximum, %s"):format(raw, spec.max)
  end
  if spec.choices then
    local found = false
    for _, c in ipairs(spec.choices) do
      if c == v then found = true break end
    end
    if not found then
      local words = {}
      for i, c in ipairs(spec.choices) do words[i] = tostring(c) end
      return nil, ("%s is not one of: %s"):format(quote(raw),
                                                  table.concat(words, ", "))
    end
  end
  return v
end

-- ==== depth: checking a spec, once, into the tree the rest walks ====

-- A mistake in a spec is the programmer's, so it raises, naming where.
local function bad(where, fmt, ...)
  error(("argcli: %s: %s"):format(where, fmt:format(...)), 0)
end

-- The fields a flag and an argument share: type, checks, default.
local function typed(out, spec, where)
  local tname = spec.type or out.default_type
  local T = TYPES[tname]
  if not T then
    bad(where, "unknown type %s (known: %s)", quote(tname),
        table.concat(sorted_keys(TYPES), ", "))
  end
  out.type, out.T = tname, T
  for _, check in ipairs(ALL_CHECKS) do
    if spec[check] ~= nil then
      if not (T.checks and T.checks[check]) then
        bad(where, "%s does not apply to type %s", quote(check), quote(tname))
      end
      out[check] = spec[check]
    end
  end
  for _, bound in ipairs({ "min", "max" }) do
    if out[bound] ~= nil and type(out[bound]) ~= "number" then
      bad(where, "%s must be a number", bound)
    end
  end
  if out.min and out.max and out.min > out.max then
    bad(where, "min is above max")
  end
  if out.choices ~= nil
     and (type(out.choices) ~= "table" or #out.choices == 0) then
    bad(where, "choices must be a list with something in it")
  end
  for _, field in ipairs({ "kind", "not_kind" }) do
    if out[field] ~= nil and not PATH_KINDS[out[field]] then
      bad(where, "%s must be one of: %s", field,
          table.concat(sorted_keys(PATH_KINDS), ", "))
    end
  end
  if out.exists == false and (out.kind or out.readable) then
    bad(where, "exists = false contradicts kind and readable")
  end
  out.asks_host = out.exists ~= nil or out.kind ~= nil or out.not_kind ~= nil
                  or out.readable ~= nil or out.writable ~= nil
  out.help = spec.help
  out.multiple = spec.multiple and true or false
  out.default = spec.default
  if out.default ~= nil and out.required then
    bad(where, "required and default contradict each other")
  end
end

local function build_flag(spec, where)
  if type(spec) ~= "table" then bad(where, "a flag is a table") end
  local f = { default_type = "flag" }
  for _, name in ipairs(spec) do
    if type(name) ~= "string" then bad(where, "a flag's names are strings") end
    if name:match("^%-%-[%w][%w_%-]*$") then
      if f.long then bad(where, "two long names, %s and %s", f.long, name) end
      f.long = name
    elseif name:match("^%-[%a%d?]$") then
      if f.short then bad(where, "two short names, %s and %s", f.short, name) end
      f.short = name
    else
      bad(where, "%s is not a flag name; write -x or --word", quote(name))
    end
  end
  if not (f.long or f.short) then bad(where, "a flag needs -x or --word") end
  f.display = f.long or f.short
  where = where .. " " .. f.display
  for _, name in pairs({ long = f.long, short = f.short }) do
    if name == HELP_SHORT or name == HELP_LONG then
      bad(where, "%s is reserved for help", name)
    end
    if name == COMPLETE_FLAG or name == COMPLETIONS_FLAG then
      bad(where, "%s is reserved for completion", name)
    end
  end
  f.key = spec.name
          or (f.long and f.long:sub(3):gsub("%-", "_")) or f.short:sub(2)
  f.required = spec.required and true or false
  f.inherit = spec.inherit and true or false
  f.value = spec.value
  typed(f, spec, where)
  if not f.T.takes_value then
    if f.required then bad(where, "a switch cannot be required") end
    if f.multiple then bad(where, "a switch cannot be multiple") end
    if f.default ~= nil then bad(where, "a switch has no default") end
  end
  return f
end

local function build_arg(spec, where)
  if type(spec) ~= "table" or type(spec.name) ~= "string" then
    bad(where, "an argument is a table with a name")
  end
  local a = { default_type = "string", key = spec.name,
              display = "<" .. spec.name .. ">" }
  where = where .. " " .. a.display
  a.required = spec.required ~= false and spec.default == nil
  typed(a, spec, where)
  if not a.T.takes_value then bad(where, "an argument cannot be a switch") end
  return a
end

local function build_node(spec, parent)
  if type(spec) ~= "table" then
    bad(parent and parent.path or "command", "a command is a table")
  end
  if parent and type(spec.name) ~= "string" then
    bad(parent.path, "a subcommand needs a name")
  end
  if spec.name ~= nil
     and (type(spec.name) ~= "string" or not spec.name:match("^[%w][%w_%-.]*$")) then
    bad(parent and parent.path or "command",
        "%s is not a command name", quote(spec.name))
  end
  local node = {
    name = spec.name, parent = parent,
    help = spec.help, description = spec.description, run = spec.run,
    flags = {}, args = {}, commands = {}, by_name = {},
    scope_long = {}, scope_short = {}, keys = {},
  }
  node.path = parent and (parent.path .. " " .. node.name)
              or (node.name or DEFAULT_NAME)
  if node.run ~= nil and type(node.run) ~= "function" then
    bad(node.path, "run must be a function")
  end
  -- What an ancestor declared: its `inherit` flags stay typeable here, and
  -- every key it took stays taken, because `opts` is one flat table.
  if parent then
    for key, owner in pairs(parent.keys) do node.keys[key] = owner end
    for _, scope in ipairs({ "scope_long", "scope_short" }) do
      for name, f in pairs(parent[scope]) do
        if f.inherit then node[scope][name] = f end
      end
    end
  end
  local function take_key(key, what)
    if node.keys[key] then
      bad(node.path, "%s would be opts.%s, which %s already is",
          what, key, node.keys[key])
    end
    node.keys[key] = what
  end
  for _, fspec in ipairs(spec.flags or {}) do
    local f = build_flag(fspec, node.path)
    for scope, name in pairs({ scope_long = f.long, scope_short = f.short }) do
      if node[scope][name] then
        bad(node.path, "%s is declared twice", name)
      end
      node[scope][name] = f
    end
    take_key(f.key, f.display .. " of " .. quote(node.path))
    node.flags[#node.flags + 1] = f
  end
  local optional_seen
  for i, aspec in ipairs(spec.args or {}) do
    local a = build_arg(aspec, node.path)
    if node.args[i - 1] and node.args[i - 1].multiple then
      bad(node.path, "only the last argument may be multiple")
    end
    if a.required and optional_seen then
      bad(node.path, "%s is required but follows an optional argument",
          a.display)
    end
    optional_seen = optional_seen or not a.required
    take_key(a.key, a.display .. " of " .. quote(node.path))
    node.args[i] = a
  end
  for _, cspec in ipairs(spec.commands or {}) do
    local child = build_node(cspec, node)
    if node.by_name[child.name] then
      bad(node.path, "command %s is declared twice", quote(child.name))
    end
    node.by_name[child.name] = child
    node.commands[#node.commands + 1] = child
  end
  if #node.commands > 0 and #node.args > 0 then
    bad(node.path, "a command has subcommands or arguments, not both")
  end
  return node
end

-- ==== depth: help ====

-- The root's name is the spec's, or else the name the program was run as.
local function program_name(root, argv)
  if root.name then return root.name end
  local zero = type(argv) == "table" and argv[0] or nil
  return zero and basename(zero) or DEFAULT_NAME
end

local function path_of(node, prog)
  local names = {}
  while node.parent do
    table.insert(names, 1, node.name)
    node = node.parent
  end
  table.insert(names, 1, prog)
  return table.concat(names, " ")
end

local function placeholder(spec)
  return "<" .. (spec.value or spec.T.label) .. ">"
end

-- What a row of help says after the spec's own sentence.
local function notes(spec)
  local out = {}
  if spec.required and spec.long then out[#out + 1] = "required" end
  if spec.min ~= nil and spec.max ~= nil then
    out[#out + 1] = ("%s..%s"):format(spec.min, spec.max)
  elseif spec.min ~= nil then
    out[#out + 1] = "at least " .. tostring(spec.min)
  elseif spec.max ~= nil then
    out[#out + 1] = "at most " .. tostring(spec.max)
  end
  if spec.choices then
    local words = {}
    for i, c in ipairs(spec.choices) do words[i] = tostring(c) end
    out[#out + 1] = "one of: " .. table.concat(words, ", ")
  end
  if spec.multiple then out[#out + 1] = "repeatable" end
  if spec.default ~= nil then
    out[#out + 1] = "default: " .. tostring(spec.default)
  end
  if #out == 0 then return spec.help or "" end
  local tail = "(" .. table.concat(out, "; ") .. ")"
  return spec.help and (spec.help .. " " .. tail) or tail
end

local function section(lines, title, rows)
  if #rows == 0 then return end
  local width = 0
  for _, row in ipairs(rows) do width = math.max(width, #row[1]) end
  lines[#lines + 1] = ""
  lines[#lines + 1] = title .. ":"
  for _, row in ipairs(rows) do
    local line = (" "):rep(HELP_INDENT) .. row[1]
    if row[2] ~= "" then
      line = line .. (" "):rep(width - #row[1] + HELP_GAP) .. row[2]
    end
    lines[#lines + 1] = line
  end
end

-- Every flag typeable at `node`: its own, then each ancestor's `inherit` ones.
local function flags_in_scope(node)
  local out = {}
  for _, f in ipairs(node.flags) do out[#out + 1] = f end
  local up = node.parent
  while up do
    for _, f in ipairs(up.flags) do
      if f.inherit then out[#out + 1] = f end
    end
    up = up.parent
  end
  return out
end

local function usage_line(node, prog)
  local parts = { path_of(node, prog), "[flags]" }
  if #node.commands > 0 then
    parts[#parts + 1] = node.run and "[command]" or "<command>"
  end
  for _, a in ipairs(node.args) do
    local word = a.multiple and (a.key .. "...") or a.key
    parts[#parts + 1] = a.required and ("<" .. word .. ">")
                                    or ("[" .. word .. "]")
  end
  return table.concat(parts, " ")
end

local function help_text(node, prog)
  local lines = { "Usage: " .. usage_line(node, prog) }
  local about = node.description or node.help
  if about then
    lines[#lines + 1] = ""
    lines[#lines + 1] = about
  end
  local rows = {}
  for _, c in ipairs(node.commands) do rows[#rows + 1] = { c.name, c.help or "" } end
  section(lines, "Commands", rows)
  rows = {}
  for _, a in ipairs(node.args) do
    rows[#rows + 1] = { a.display, notes(a) }
  end
  section(lines, "Arguments", rows)
  rows = {}
  for _, f in ipairs(flags_in_scope(node)) do
    local left = f.short and f.long and (f.short .. ", " .. f.long)
                 or f.long and ("    " .. f.long) or f.short
    if f.T.takes_value then left = left .. " " .. placeholder(f) end
    rows[#rows + 1] = { left, notes(f) }
  end
  rows[#rows + 1] = { HELP_SHORT .. ", " .. HELP_LONG, "Show this help" }
  section(lines, "Flags", rows)
  if #node.commands > 0 then
    lines[#lines + 1] = ""
    lines[#lines + 1] = ("Run '%s <command> %s' for a command's own help.")
                        :format(path_of(node, prog), HELP_LONG)
  end
  return table.concat(lines, "\n")
end

-- ==== depth: completion ====

local function candidates_for(spec, prefix)
  local source = spec.choices or spec.T.complete
  if source == FILES_MARK then return { FILES_MARK } end
  local out = {}
  for _, c in ipairs(source or {}) do
    local word = tostring(c)
    if word:sub(1, #prefix) == prefix then out[#out + 1] = word end
  end
  return out
end

-- `words` is the command line after the program's name, up to and including
-- the word under the cursor, which may be empty. Lenient where `parse` is
-- strict: a line being typed is allowed to be wrong so far.
local function complete(root, words)
  local node, pending, npos, only_positional = root, nil, 0, false
  for k = 1, #words - 1 do
    local w = words[k]
    if pending and w == "=" then
      -- bash breaks `--flag=value` into three words; the value is still due
    elseif pending then
      pending = nil
    elseif only_positional then
      npos = npos + 1
    elseif w == "--" then
      only_positional = true
    elseif w:sub(1, 2) == "--" then
      local name, eq = w:match("^(%-%-[^=]+)(=?)")
      local f = name and node.scope_long[name]
      if f and f.T.takes_value and eq == "" then pending = f end
    elseif w:match("^%-.") then
      for j = 2, #w do
        local f = node.scope_short["-" .. w:sub(j, j)]
        if f and f.T.takes_value then
          if j == #w then pending = f end
          break
        end
      end
    elseif #node.commands > 0 then
      node = node.by_name[w]
      if not node then return {} end
      npos = 0
    else
      npos = npos + 1
    end
  end
  local cur = words[#words] or ""
  if pending then
    return candidates_for(pending, cur == "=" and "" or cur)
  end
  if not only_positional and cur:sub(1, 1) == "-" then
    local name, partial = cur:match("^(%-%-[^=]+)=(.*)$")
    local f = name and node.scope_long[name]
    if f and f.T.takes_value then
      local out = candidates_for(f, partial)
      if out[1] == FILES_MARK then return out end
      for i, word in ipairs(out) do out[i] = name .. "=" .. word end
      return out
    end
    local out = {}
    for _, known in ipairs(flags_in_scope(node)) do
      local word = known.long or known.short
      if word:sub(1, #cur) == cur then out[#out + 1] = word end
    end
    if HELP_LONG:sub(1, #cur) == cur then out[#out + 1] = HELP_LONG end
    return out
  end
  if #node.commands > 0 then
    local out = {}
    for _, c in ipairs(node.commands) do
      if c.name:sub(1, #cur) == cur then out[#out + 1] = c.name end
    end
    return out
  end
  local a = node.args[npos + 1]
  if not a and #node.args > 0 and node.args[#node.args].multiple then
    a = node.args[#node.args]
  end
  return a and candidates_for(a, cur) or {}
end

local function completion_script(shell, prog)
  local template = SHELL_SCRIPTS[shell]
  if not template then return nil end
  local subs = {
    NAME = prog, FUNC = prog:gsub("[^%w_]", "_"),
    COMPLETE = COMPLETE_FLAG, FILES = FILES_MARK,
  }
  return (template:gsub("@(%u+)@", subs))
end

-- ==== depth: parse ====

local function stop_error(node, prog, message)
  local where = path_of(node, prog)
  return nil, {
    code = EXIT_USAGE,
    text = ("%s: %s\nTry '%s %s'."):format(where, message, where, HELP_LONG),
  }
end

-- True for a word that would be read as a flag where a value is due, so
-- `--name --verbose` says a value is missing rather than taking a flag as
-- one. A negative number is a value.
local function flag_like(word)
  return #word > 1 and word:sub(1, 1) == "-" and tonumber(word) == nil
end

local function parse(root, argv)
  local prog = program_name(root, argv)
  if argv[1] == COMPLETE_FLAG then
    local words = table.move(argv, 2, #argv, 1, {})
    return nil, { code = EXIT_OK, complete = true,
                  text = table.concat(complete(root, words), "\n") }
  end
  if argv[1] == COMPLETIONS_FLAG then
    local script = completion_script(argv[2], prog)
    if not script then
      return stop_error(root, prog, ("%s takes one of: %s"):format(
        COMPLETIONS_FLAG, table.concat(SHELLS, ", ")))
    end
    return nil, { code = EXIT_OK, complete = true, text = script }
  end

  local node, chain = root, { root }
  local opts, command, words = {}, {}, {}
  local only_positional = false
  local i, n = 1, #argv

  local function set(f, name, raw)
    local v, why = true, nil
    if f.T.takes_value then v, why = value_of(f, raw) end
    if v == nil then return name .. ": " .. why end
    if f.multiple then
      opts[f.key] = opts[f.key] or {}
      table.insert(opts[f.key], v)
    else
      opts[f.key] = v
    end
  end

  -- The value of flag `name`: what followed `=`, or else the next word.
  local function take(f, name, inline)
    if inline ~= nil then return inline end
    local nextw = argv[i]
    if nextw == nil or flag_like(nextw) then
      return nil, ("%s needs a value%s"):format(name,
        nextw and (" (write " .. name .. "=" .. nextw
                   .. " if that is the value)") or "")
    end
    i = i + 1
    return nextw
  end

  while i <= n do
    local tok = argv[i]
    i = i + 1
    local message
    if only_positional then
      words[#words + 1] = tok
    elseif tok == "--" then
      only_positional = true
    elseif tok == HELP_SHORT or tok == HELP_LONG then
      return nil, { code = EXIT_OK, help = true, text = help_text(node, prog) }
    elseif tok:sub(1, 2) == "--" then
      local name, inline = tok:match("^(%-%-[^=]+)=(.*)$")
      name = name or tok
      local f = node.scope_long[name]
      if not f then
        message = ("unknown flag %s%s"):format(name,
          suggest(name, sorted_keys(node.scope_long)))
      elseif f.T.takes_value then
        local raw, why = take(f, name, inline)
        message = why or set(f, name, raw)
      elseif inline ~= nil then
        message = name .. " takes no value"
      else
        message = set(f, name)
      end
    elseif tok:match("^%-.")
           and not (tonumber(tok) and not node.scope_short[tok:sub(1, 2)]) then
      -- One or more short flags in a word: -v, -vx, -i5, -i=5, -vi 5.
      local j = 2
      while j <= #tok and not message do
        local name = "-" .. tok:sub(j, j)
        if name == HELP_SHORT then
          return nil, { code = EXIT_OK, help = true,
                        text = help_text(node, prog) }
        end
        local f = node.scope_short[name]
        if not f then
          message = "unknown flag " .. name
        elseif f.T.takes_value then
          local rest = tok:sub(j + 1)
          if rest:sub(1, 1) == "=" then rest = rest:sub(2) end
          local raw, why = take(f, name, rest ~= "" and rest or nil)
          message = why or set(f, name, raw)
          break
        else
          message = set(f, name)
          j = j + 1
        end
      end
    elseif #node.commands > 0 then
      local child = node.by_name[tok]
      if child then
        node = child
        chain[#chain + 1] = node
        command[#command + 1] = node.name
      else
        local names = {}
        for k, c in ipairs(node.commands) do names[k] = c.name end
        message = ("unknown command %s%s"):format(quote(tok),
                                                  suggest(tok, names))
      end
    else
      words[#words + 1] = tok
    end
    if message then return stop_error(node, prog, message) end
  end

  if #node.commands > 0 and not node.run then
    return nil, {
      code = EXIT_USAGE,
      text = ("%s: expected a command\n\n%s"):format(path_of(node, prog),
                                                     help_text(node, prog)),
    }
  end

  -- The words left over are the chosen command's arguments, in order.
  for k, a in ipairs(node.args) do
    if a.multiple then
      local list = {}
      for w = k, #words do
        local v, why = value_of(a, words[w])
        if v == nil then return stop_error(node, prog, a.display .. ": " .. why) end
        list[#list + 1] = v
      end
      if #list == 0 and a.required then
        return stop_error(node, prog, "missing argument " .. a.display)
      end
      opts[a.key] = list
    elseif words[k] ~= nil then
      local v, why = value_of(a, words[k])
      if v == nil then return stop_error(node, prog, a.display .. ": " .. why) end
      opts[a.key] = v
    elseif a.required then
      return stop_error(node, prog, "missing argument " .. a.display)
    else
      opts[a.key] = a.default
    end
  end
  local last = node.args[#node.args]
  if #words > #node.args and not (last and last.multiple) then
    return stop_error(node, prog,
                      "unexpected argument " .. quote(words[#node.args + 1]))
  end

  -- Every flag of every command on the way down: required, or defaulted.
  for _, level in ipairs(chain) do
    for _, f in ipairs(level.flags) do
      if opts[f.key] == nil then
        if f.required then
          return stop_error(node, prog, "missing required flag " .. f.display)
        elseif f.default ~= nil then
          opts[f.key] = f.default
        elseif f.multiple then
          opts[f.key] = {}
        elseif not f.T.takes_value then
          opts[f.key] = false
        end
      end
    end
  end

  return {
    opts = opts, command = command, path = path_of(node, prog),
    run = node.run,
  }
end

-- ==== depth: the object `argcli.command` hands back ====

local Cli = {}
Cli.__index = Cli

function Cli:parse(argv)
  if argv ~= nil and type(argv) ~= "table" then
    error("argcli: parse takes the list of words, as Lua's `arg`", 2)
  end
  return parse(self.root, argv or {})
end

function Cli:help(names)
  local node = self.root
  for _, name in ipairs(names or {}) do
    node = node.by_name[name]
    if not node then error("argcli: no command " .. quote(name), 2) end
  end
  return help_text(node, program_name(self.root))
end

function Cli:complete(words)
  return complete(self.root, words)
end

-- Help and completion go to stdout; an error goes to stderr where the
-- state has one. The exit code is returned, never taken: a sealed program
-- has no os.exit, and `return cli:run(arg)` works in both.
function Cli:run(argv)
  local result, stop = self:parse(argv)
  if not result then
    local err = stop.code ~= EXIT_OK and _ENV.io and _ENV.io.stderr
    if err then err:write(stop.text, "\n") else print(stop.text) end
    return stop.code
  end
  if not result.run then
    error(("argcli: %s has no run function"):format(quote(result.path)), 2)
  end
  local code = result.run(result.opts, result)
  if code == nil or code == true then return EXIT_OK end
  if code == false then return 1 end
  return code
end

function Cli:main(argv)
  return argcli.exit(self:run(argv))
end

function argcli.command(spec)
  return setmetatable({ root = build_node(spec, nil) }, Cli)
end

return argcli
