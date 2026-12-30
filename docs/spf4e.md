# `spf4e` — Extended SP-Forth/4 Executable

`spf4e` (`spf4e.exe` on Windows) is the extended, ready-to-use executable of SP-Forth/4.

SP-Forth/4 builds two executables:

- **`spf4`** — the minimal base system. Its dictionary (the catalog of known commands, called *words* in Forth) is case-sensitive.
- **`spf4e`** — the extended system built on top of `spf4` using [`lib/ext/spf4e.f`](../lib/ext/spf4e.f). It comes preloaded with standard and utility libraries, ignores letter case for ASCII commands by default, supports convenient command-line options, and provides **10 MiB** of free dictionary memory for loading libraries and compiling your own programs.

If you are new to SP-Forth or just want a comfortable environment for interactive work, scripting, or automation, `spf4e` is the recommended executable to start with.

## Contents

- [Quick start](#quick-start)
- [Command-line options](#command-line-options)
- [Error handling, batch mode, and exit codes](#error-handling-batch-mode-and-exit-codes)
- [Running tests](#running-tests)
- [Letter-case sensitivity](#letter-case-sensitivity)
- [Loading files and relative paths](#loading-files-and-relative-paths)
- [Included libraries and extra words](#included-libraries-and-extra-words)
- [How `spf4e` is built](#how-spf4e-is-built)

---

## Quick start

**Start an interactive session (REPL):**

```shell
spf4e
```

At the prompt, you can type Forth expressions and press Enter. Type `bye` (or press Ctrl+D on Linux / Ctrl+Z then Enter on Windows) to exit.

**Run a Forth source file and evaluate code:**

```shell
spf4e myprogram.fth 2 3 + . bye
```

**Run a one-liner and exit immediately without waiting for input:**

```shell
spf4e --no-stdin --eval '2 3 + . cr'
```
or
```shell
spf4e -n -e '2 3 + . cr'
```

**Look up built-in documentation for a word:**

Inside an interactive session (or via `-e`), type `help` followed by a word name:

```forth
help dup
```

You can also list all command-line options at any time:

```shell
spf4e --help
```

---

## Command-line options

Unlike many command-line tools where flags only configure a single run, SP-Forth processes command-line arguments **from left to right, immediately in the order they appear**. Arguments can mix options, file names, and Forth code.

- Any option may be given **more than once**.
- Each option takes effect **immediately** for everything that follows it.
- After finishing the command line, `spf4e` normally enters the interactive prompt (reading from standard input) until it sees `bye` or reaches end-of-input — unless you pass `--no-stdin` or run `bye` on the command line.

### Running code and loading files

| Option | Description |
| --- | --- |
| `-e 'forth phrase'`, `--eval 'forth phrase'` | Evaluate the given Forth code. Quote the phrase if it contains spaces. |
| `--include filename` | Load and run the given Forth source file. Quote the filename if it contains spaces. |
| `-s:filename` | Load `filename` in **case-sensitive** mode, then restore the previous letter-case mode. |
| `-i:filename` | Load `filename` in **case-insensitive** (ASCII) mode, then restore the previous letter-case mode. |

> **Notes:**
> - While evaluating the argument of `--eval` (`-e`), `--include`, `-s:filename`, or `-i:filename`, command-line option names are temporarily removed from the search order so your Forth code runs in the normal environment.
> - `-s:filename` and `-i:filename` take a filename without spaces. If a filename contains spaces, combine `-s`/`-i` with `--include`, for example: `spf4e -s --include "my file.f" -i`.

### Switching letter-case mode

| Option | Description |
| --- | --- |
| `--case-sensitive`, `-s` | Switch to case-sensitive dictionary search (respect letter case) for subsequent arguments and input. |
| `--ignore-case`, `-i` | Switch to case-insensitive dictionary search (ignore ASCII letter case) for subsequent arguments and input. |

### Error handling, batch mode, and standard input

| Option | Description |
| --- | --- |
| `--batch`, `-b` | Exit immediately on **any** unhandled error (exception), including errors that occur while reading standard input after the command line finishes. Does not print the interactive ` Ok` prompt while reading standard input, so script and pipeline output stays free of prompt text. Disables `--force-repl`. |
| `--force-repl`, `-f` | Enter the interactive prompt (REPL, Forth shell) even if an unhandled error occurs during command-line processing. Disables `--batch` and implies `--stdin`. |
| `--no-stdin`, `-n` | Treat standard input as empty, so `spf4e` exits cleanly once command-line processing finishes instead of waiting for interactive input or reading piped `stdin`. |
| `--stdin` | Restore reading from standard input (undoes an earlier `--no-stdin`). |

### Testing

| Option | Description |
| --- | --- |
| `--test`, `-t` | Enable `--batch` mode (including no ` Ok` prompt) and load the built-in test framework ([`lib/ext/test-lex.f`](../lib/ext/test-lex.f)), providing `t{ ... -> ... }t` test cases and a test summary on exit. |

### Help

| Option | Description |
| --- | --- |
| `--help`, `-h` | Display the SP-Forth banner, supported options, the path to `lib/ext/spf4e.f`, and a hint on using `help`. Exits immediately unless `--force-repl` was already given earlier on the command line. |

### Examples

Run a file with spaces in its name and exit afterward:

```shell
spf4e -n --include "my script.f"
```

This is equivalent to `spf4e --include "my script.f" -e bye` (unless the script executes `quit` or reads from standard input; see the tip below).

Load a case-sensitive file, then a case-insensitive file, and—provided no errors occur—proceed to interactive mode:

```shell
spf4e -s:legacy.f -i:modern.f
```

> **Tip on `--no-stdin` order:** Place `--no-stdin` *before* `-e` or file arguments. Because options take effect from left to right, if your code executes `quit` (the Forth word that returns from a program to the interactive Forth shell) before `--no-stdin` is reached — as in `spf4e -e 'quit' --no-stdin` — `spf4e` will enter the REPL and read standard input, because `--no-stdin` has not been evaluated yet. Putting `--no-stdin` first (`spf4e --no-stdin -e 'quit'`) prevents reading from standard input in that case as well.

Run piped input in strict batch mode (stop immediately on the first error). The output contains only what the script prints:

```shell
spf4e --batch < script.f
```

Run a test file and print the test summary on exit:

```shell
spf4e -n -t tests.f
```

Load a file and drop into the interactive prompt even if the file raises an error while loading:

```shell
spf4e --force-repl myprogram.f
```

---

## Error handling, batch mode, and exit codes

By default, **`spf4e` exits immediately if an unhandled error occurs while processing the command line** (unlike base `spf4`, which drops into the interactive prompt by default).

- If the command line succeeds and `spf4e` enters the interactive prompt, errors print a message and return you to the prompt.
- Pass **`--force-repl` (`-f`)** if you want to enter the interactive prompt even when command-line processing fails.
- Pass **`--batch` (`-b`)** for scripts, pipelines, and CI jobs so that *any* unhandled error — whether on the command line or on standard input — terminates `spf4e` with a non-zero exit status. In this mode `spf4e` does not print ` Ok` after each line from standard input. Interactive mode and `--force-repl` still print it.

When `spf4e` terminates due to an unhandled exception, it returns the following process exit codes:

| Exit code | Meaning |
| --- | --- |
| `0` | Normal exit (including when all `--test` cases pass). |
| `1` | Aborted (`abort` or `-1 throw`), or at least one test case failed under `--test`. |
| `2` | Unhandled exception during command-line processing. |
| `3` | Unhandled exception while reading standard input in `--batch` mode. |

When `abort` (`-1 throw`) is uncaught while reading from standard input (in the interactive prompt or `--batch` mode), `spf4e` displays `(aborted)` instead of printing an error line with `-1` (during command-line processing, no message is displayed). Note that according to the [Forth standard for `ABORT`](https://forth-standard.org/standard/core/ABORT#:~:text=without%20displaying%20a%20message), the system itself should not display any message on `ABORT`.

---

## Running tests

Passing `--test` (or `-t`) enables `--batch` mode and loads the test framework from [`lib/ext/test-lex.f`](../lib/ext/test-lex.f), which provides the well-known Forth test syntax:

```forth
t{ <code-under-test> -> <expected-results> }t
```

(Uppercase `T{` and `}T` are also defined, so test files work in case-sensitive mode too.)

For example:

```forth
t{ 2 3 + -> 5 }t
t{ 10 3 /mod -> 1 3 }t
t{ 1.5e 2.5e f+ -> 4.0e }t
```

How it works:

- Each `t{ ... -> ... }t` block evaluates the code before `->`, evaluates the expected expression after `->`, and checks that both the number of results and their values match on the data stack and the floating-point stack.
- If a test produces the wrong number of results or wrong values, an error message is printed and `spf4e` continues running the remaining tests. (An unhandled exception thrown by test code itself still terminates immediately, since `--test` enables `--batch`.)
- When `spf4e` exits after running at least one test, it automatically prints a summary showing how many tests were run and whether all passed or how many failed. If all tests pass, `spf4e` exits with code `0`; if any test failed, it exits with code `1` (unless a non-zero exit code was already set by an unhandled exception). You can also print the summary at any point by calling `print-testing-summary`.

You can run a test file from the command line with:

```shell
spf4e -n -t tests.f
```

---

## Letter-case sensitivity

### ASCII-only case insensitivity

`spf4e` starts in **case-insensitive mode** for ASCII letters (`A`–`Z` and `a`–`z`), so `dup`, `DUP`, and `Dup` all refer to the same word.

Case folding is intentionally restricted to ASCII characters so that UTF-8 and other non-ASCII encodings are never altered or broken.

### Automatic case sensitivity for `lib/` and `devel/`

Most existing libraries shipped in SP-Forth's `lib/` and `devel/` directories were written for case-sensitive `spf4` and rely on letter case to distinguish word names.

To avoid name collisions when you load those libraries from `spf4e`, **`spf4e` automatically switches to case-sensitive mode whenever it includes a file located under `lib/` or `devel/`** (inside the SP-Forth directory), and restores your previous mode once the file finishes loading.

- If you write a file inside `lib/` or `devel/` that should be loaded case-insensitively, put the `[ignore-lettercase]` directive inside the file.
- Advanced: this automatic behavior is controlled by the `lettercase-respected-for-legacy` value (defaults to `true`).

### Switching modes in Forth code

`spf4e` preloads [`lib/ext/lettercase.f`](../lib/ext/lettercase.f), which provides words for controlling letter case from code:

- `ignore-lettercase` / `respect-lettercase` — switch the current mode for the running thread.
- `[ignore-lettercase]` / `[respect-lettercase]` — switch the mode only for the rest of the current file (and any files it includes), then automatically restore the previous mode.
- `ignore-lettercase-initially` / `respect-lettercase-initially` — set the default mode for newly created threads (`spf4e` starts with `ignore-lettercase-initially`).
- `execute-ignoring-lettercase`, `execute-respecting-lettercase`, `execute-preserving-lettercase` — run an execution token (`xt`) under a temporary letter-case mode.

---

## Loading files and relative paths

In SP-Forth, `included` (as well as `include` and `require` / `require-word`) normally searches for a file in three places in order:

1. The current working directory
2. `<spf-dir>/devel/`
3. `<spf-dir>/`

In `spf4e`, **any filename starting with `./` is resolved relative to the directory of the source file currently being loaded**, rather than the current working directory.

For example, if `projects/app/main.f` contains:

```forth
include ./helpers.f
```

`spf4e` loads `projects/app/helpers.f` regardless of which directory you launched `spf4e` from.

- If there is no current source file (for example, in the interactive prompt or inside `--eval`), `./` falls back to the current working directory.
- If the resolved file does not exist, `spf4e` throws exception `-38` (non-existent file).

---

## Included libraries and extra words

`spf4e` preloads the following libraries and tools so they are available without manual `include` or `require` statements:

- **Standard Forth word sets** ([`lib/include/ansi.f`](../lib/include/ansi.f)) — all available standard ANS Forth / Forth-94 optional word sets (except the obsolete `BLOCK` word set), including `case`/`of`/`endof`/`endcase`, string utilities (`/string`), conditional compilation (`[if]`, `[else]`, `[then]`, `[defined]`, `[undefined]`), deferred words (`defer`, `is`, `action-of`), `synonym`, `time&date`, double-number arithmetic, and standard file words (`include`, `bin`, `file-status`, `rename-file`).
- **Floating-point math** ([`lib/include/float2.f`](../lib/include/float2.f)) — 64-bit floating-point arithmetic (`fconstant`, `f.`, `fs.`, etc.).
- **Quotations** ([`lib/include/quotations.f`](../lib/include/quotations.f)) — anonymous inline functions written as `[: ... ;]`.
- **Interactive Help system** (`help`) — loads [`lib/ext/help.f`](../lib/ext/help.f) on first use. Running `help` loads the help system; running `help <wordname>` (such as `help dup`) loads it and immediately shows the reference entry for `<wordname>`.
- **Disassembler / code inspection** ([`lib/ext/disasm.f`](../lib/ext/disasm.f)) — lets you inspect the generated x86 machine code for Forth words:
  - `see <wordname>` — disassemble a named word
  - `see-name` (` nt -- `) — disassemble by name token (example: `s" dup" find-name ?found see-name`)
  - `see-xt` (` xt -- `) — disassemble by execution token (example: `' dup see-xt`)
  - `see-code-within` (` addr1 addr2 -- `) — disassemble an address range
  - `dump-code` (` addr u -- `) — disassemble `u` bytes starting at `addr`
- **Letter-case controls** ([`lib/ext/lettercase.f`](../lib/ext/lettercase.f)) — see [Letter-case sensitivity](#letter-case-sensitivity).
- **Additional helper synonyms**:
  - `filename-exists` (synonym for `file-exist`) — checks whether a path exists regardless of file type.
  - `execute-parsing` (synonym for `evaluate-with`) — executes a parsing word against a given string.

---

## How `spf4e` is built

`spf4e` is built automatically alongside `spf4` when you build SP-Forth from source (`make` in `src/` on Linux/Cygwin, or `src/compile.bat` on Windows). The build runs `spf4`, loads [`lib/ext/spf4e.f`](../lib/ext/spf4e.f), and saves the resulting image with 10 MiB of reserved dictionary space via `SAVE-WITH-RESERVE`.

For build instructions and prerequisites, see [`README.md`](../README.md).
