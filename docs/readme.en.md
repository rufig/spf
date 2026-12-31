
SP-Forth
========

<title>SP-Forth</title>

<!-- Translation in sync with readme.ru.md 2023-02-27 -->

ABOUT
-----

SP-Forth is a reliable and comfortable Forth system producing optimized native
code for the Intel x86 processors. It runs on MS Windows 9x, NT and Linux.

SP-Forth is free software, see [LICENSE](#license) section for more information.

This program is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
PARTICULAR PURPOSE.


INSTALLATION (Windows)
----------------------

SP-Forth (SPF) for Windows is distributed as an archive or as a self-installing
executable.

If you have an executable package - just run it. The wizard will guide you
through the setup process.

If you've got an archive - unpack it to the desired folder. It is ready to
use now. If you want to associate `*.f` and `*.spf` files with `spf4.exe` - run
`docs/install/install.bat` script, which will launch a GUI program for tweaking the
registry settings. Alternatively you can edit `docs/install/spf_path_install.reg`
manually (specify the correct path to your spf4.exe) and run it. Now you can
write your code, save it as the *.f file and execute it by simply
double-clicking the source file.

INSTALLATION (Linux)
--------------------

SP-Forth for Linux is distributed as a source tarball or packaged for a specific Linux
distribution (currently Debian only).

After unpacking the tarball, put a symlink to the spf4 binary somewhere in your PATH. So it will find
required `lib` and `devel` files. You will need gcc to compile `src/posix/consts.c` to generate
platform-specific code.

The packaged version will install the root tree in separate directories,
according to the distro recommendations (`/usr/bin`, `/usr/lib`
and `/usr/share`). Source code is patched to correctly find `lib` and `devel`
directories. At startup spf will include `~/.spf4.ini`.

CONTENTS
--------

See the [/docs/whatsnew.en.txt](whatsnew.en.txt) file for the short overview of recent changes.

Directories:

* `/devel`   - additional contributed libraries and examples
* `/docs`    - documentation
* `/lib`     - standard libraries, ANS and non-ANS extensions like `float.f`, `locals.f` ...
* `/samples` - debugged GUI and console mode samples.
* `/src`     - full sources with comments and compilation script.

Files in the root directory:

* `help.fhlp`        - default include for the `lib/ext/help.f` extension
* `jpf375c.exe`      - an older version of SPF used to build itself
* `spf4.exe`         - SPF itself
* `spf4.ini`         - This file is automatically included by SPF at startup (if any)


DOCUMENTATION
-------------

See the `/docs` directory. The majority of the documentation is in Russian for
now. If you need an English version, contact us, the translation will be done.

1.  [SPF specifics](https://spf.sourceforge.net/docs/intro.en.html) ([source md](https://github.com/rufig/spf4-utf8/blob/master/docs/intro.en.md))

    If you are familiar with Forth, but not with SPF.

2.  [Short overview of libraries](https://spf.sourceforge.net/docs/devel.en.html) ([source xml](https://github.com/rufig/spf4-utf8/blob/master/docs/devel.xml))

    Additional libraries in the SPF distribution.

3.  [Windows automation](https://raw.githack.com/rufig/spf4-utf8/master/devel/~yz/automate-e.html)

    The documentation for the library [~yz/lib/automate.f](https://github.com/rufig/spf4-utf8/blob/master/devel/~yz/lib/automate.f) created by Yury Zhilovets.


SPF extension (`lib/ext/help.f`) adds help support to the interpreter with the word `HELP`.

If you have more questions - ask them in the [Issue tracker](https://github.com/rufig/spf/issues).


DEVELOPMENT
-----------

*   The latest version can be downloaded from GitHub:

    <https://github.com/rufig/spf/releases>

    The latest sources are available in a Git repository. The URI to clone the repository
    for anonymous read-only access is
    `https://github.com/rufig/spf.git`

    Subscribing to commit notifications is available on the
    [project webpage](https://github.com/rufig/spf).

*   The first place to contact the developers is the [Issue tracker](https://github.com/rufig/spf/issues).
    - Another place is the Telegram group <https://t.me/spforthchat>.

*   Bugtracker (feature requests and bug reports welcome)

    <https://github.com/rufig/spf/issues>

    Please provide a comprehensive description of the bug behaviour and ways
    to reproduce. Don't hesitate to report errors or omissions in the
    documentation too.

    Notifications on bugtracker activity are available via the GitHub platform.

*   Some past projects that use SP-Forth:

    <https://www.eserv.ru>        - HTTP/FTP/SMTP/POP3/IMAP server and proxy for Win32

    <https://nncron.ru>           - scriptable unix-like cron scheduler for Windows

    <https://forth-script.sf.net> - SP-Forth as CGI

    <https://acweb.sf.net>        - web server for Win32

    <https://acfreeproxy.sf.net>  - http proxy server

    <https://acftp.sf.net>        - ftp server

*   Russian Forth Interest Group:

    <https://t.me/ruforth> (Telegram chat)

    <https://web.archive.org/web/20261009073907/http://www.forth.org.ru/> (old website)




LICENSE <a id="license"/>
-------

You can modify and/or redistribute the core SP-Forth system (i.e. all files in `src`)
under the terms of [GNU GPL](https://www.gnu.org/licenses/old-licenses/gpl-2.0.html) as published by
[FSF](https://www.fsf.org/). All other files, including contributed code in `devel`, are
licensed under [GNU LGPL](https://www.gnu.org/licenses/old-licenses/lgpl-2.0.html) by default (if not stated
otherwise).

In short, it means that:

*    You are prohibited to modify the core SPF system and distribute the result of this modification without providing full sources.

*    You are allowed to compile and distribute closed-source projects with the original SPF.

*    You are allowed to use unmodified code from `devel` in combination with your own code in closed-source projects.

*    You are obliged to contribute back your modifications to original code from `devel` if you modified and used it in closed-source project,
     but you may leave your own code closed.


AUTHORS
-------

SP-Forth was started by Andrey Cherezov in 1992.

The Russian Forth Interest Group and many contributors are coauthors of SP-Forth.

----
Last updated: 2026-12-31
