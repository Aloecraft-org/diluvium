# A command line with argcli

`argcli` turns a table into a command line: subcommands, short and long
flags, typed and checked values, `--help` at every level, and tab
completion. It is built into the `diluvium` binary, so `require("argcli")`
needs nothing installed.

## Run it

```
cd examples/02-argcli
diluvium app.dlua
```

```
hello
```

A subcommand, with a flag it declares and one it inherits:

```
$ diluvium app.dlua say --shout --times 3 hi
HI HI HI
```

A value outside its range is refused by name, with exit status 2:

```
$ diluvium app.dlua say --times 9 hi
greet say: --times: 9 is above the maximum, 5
Try 'greet say --help'.
```

`diluvium app.dlua say --help` prints the help argcli wrote from the table.

## Tab completion

With the shebang line in place and the file on your `PATH` as `greet`:

```
eval "$(greet --argcli-completions bash)"
```

`zsh` and `fish` are the other two shells it prints a function for.

The whole spec, with every type and check, is the comment at the top of
[`lib/argcli.lua`](../../lib/argcli.lua).
