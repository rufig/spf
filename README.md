## About

SP-Forth/4 is a highly extended, 32bit, Forth-94 compatible Forth system.
It generates optimized [IA-32](https://en.wikipedia.org/wiki/IA-32) (i686)
native code for Windows and Linux platforms.

### Key features
  - Access external functions from DLL and SO libraries.
  - Create callbacks that can be called from external functions.
  - Handle [SEH](https://en.wikipedia.org/wiki/Microsoft-specific_exception_handling_mechanisms) exceptions
    and [Signals](https://en.wikipedia.org/wiki/Signal_(IPC))
    by automatically converting them to exceptions in Forth (catchable by `CATCH`).
  - Provide Forth multitasking based on the operation system's preemptive multithreading.
  - Export the Forth system dictionary into a standalone executable file.

### Executable files
  - `spf4` is a basic executable file with case-sensitive dictionary search.
  - `spf4e` is an extended executable file that includes all available standard words and performs case-insensitive dictionary search.

The command line arguments may contain file names and Forth code to evaluate:
```shell
spf4 myprogram.fth 2 3 + . BYE
```

#### Extendent executable

`spf4e` starts in case-insensitive mode (for ASCII only).
```shell
spf4e myprogram.fth 2 3 + . bye
```
It terminates if an unhandled exception occurs during command-line processing.
Use the command-line option `--force-repl` (or `-f`) to run REPL anyway.
Use `--batch` (or `-b`) to terminate the system on any unhandled exception.

Use the option `--case-sensitive` (or `-s`) to enter case-sensitive mode,
`--ignore-case` (or `-i`) to leave case-sensitive mode.

Use the option `--eval 'forth phrase'` (or `-e 'forth phrase'`) to evaluate the specified phrase,
`--include "filename"` to include the specified file.

Any option can be used multiple times. The options are evaluated immediately in the specified order.
The word `help` loads Help.


## Some useful links

  - A set of documentaion files in [/docs/](https://github.com/rufig/spf/tree/master/docs), particularly:
    - [readme.en.md](https://github.com/rufig/spf/blob/master/docs/readme.en.md) - Overview
    - [intro.en.md](https://github.com/rufig/spf/blob/master/docs/intro.en.md) - SP-Forth specifics
  - The documentation online at https://spf.sourceforge.net/
  - Some additional hints in [Wiki](https://github.com/rufig/spf/wiki)
  - The sources in UTF-8 encoding in the repository [spf4-utf8](https://github.com/rufig/spf4-utf8)
    (since some files in the [spf](https://github.com/rufig/spf) repository
    are shown incorrectly via the GitHub online viewer)
  - https://github.com/yarus23/SPF.JS

## How to build from the sources

Clone the sources into your _spf4 working tree root_ directory, as
```
git clone https://github.com/rufig/spf/ ~/spf4 && cd ~/spf4/src/
```

or download the [ZIP archive](https://github.com/rufig/spf/archive/refs/heads/master.zip)
and unpack it into your arbitrary _spf4 working tree root_ forlder.

### In Windows

Run `src/compile.bat` — it will build
`spf4.exe` and `spf4e.exe`
in the _spf4 working tree root_.

Prerequisites: `powershell` to download the initial binary.

### In Linux

In the sub-directory `src/` run `make` — it will build `spf4` and `spf4e`
in the _spf4 working tree root_
(near to the directorory `src`).

Prerequisites (in Debian or Ubuntu, as an example):
```
dpkg --add-architecture i386
apt update
apt install  coreutils ca-certificates git wget build-essential gcc-multilib
```

### In Cygwin

In the sub-directory `src/`, run `make` — it will build `spf4.exe` and `spf4e.exe`
in the _spf4 working tree root_.
