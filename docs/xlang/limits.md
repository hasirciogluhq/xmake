# What today's xlc cannot do

Seen with xlc 1.0.0-rc.37. xlc is not changed for xmake. "Read" means from its source or docs, not run.

| Limit | What xmake does | Seen |
| --- | --- | --- |
| A program whose `main()` is in C++: no `@entry`, error E0739 | the xlang code goes into a library, and the linker of the C++ toolchain links that program | run |
| Two static xlang libraries in one C++ program define the same names | stops and names both | run |
| `@init` and `@fini` of a static library do not run in a C++ program | nothing, they silently do not run | read |
| C or C++ in a Linux program needs a Linux host, with `crt1.o` and the loader of that CPU in the directories of the system | the message of xlc; C code without the C library builds with `set_values("xlang.crt", "none")` | run |
| C++ in a macOS program from another host needs `libc++` of an SDK | the message of xlc | run |
| C runtime `static` and `dynamic` for Windows from another host need Microsoft's libraries | takes `ucrt` without them | run |
| A shared library for Windows x86 has no C runtime | links the C objects without one | run |
| Shared library with the standard library for Linux armv7 and i386 does not link | the message of xlc | run |
| WebAssembly: programs only, no C objects, no debug data | stops; leaves out `-g` | run |
| Target without an OS: programs only; `-g` ends in a panic of xlc | stops; leaves out `-g` | run |
| Objects for link-time optimization of a C++ compiler | stops | run |
| Sanitizers for C and C++ objects | links the runtime of gcc on Linux, else stops | run |
| No size level, no strip, no "all warnings are errors" | `smallest` is `-O2`, the other two do nothing | read |
| Drivers for x86, KMDF, `--guard=cf` drivers | stops for x86, else the message of xlc | read |
| No `--plugin` | stops when `xlang.plugins` is set | run |
| No list of the files it read | the digest of all sources | read |
| No Android, iOS, BSD, MinGW, RISC-V | stops | read |

`xl-kernel` has no release with `DriverObject`, `log` and the export lists. They are in xlc's `test/e2e/driver/kernel`.

## What xmake relies on

These are used as they are. A change of one breaks xmake:

- `xl env --json FILE`: the keys `xlc`, `std`, `edition`, `modules` (`name`, `dir`, `edition`), `flags`, `missing`,
  `problem`, and exit code 0 with a `problem`.
- `$XLANG_HOME` (default `~/.xlang`): `toolchain.toml` with `xlc` and `std`, `xlc/<tag>/xlc`, `std/<tag>/index.xl`.
- `$XLC` and `$XLANG_STD` win over the active pair.
- `xlc --version` prints the version alone. Exit codes: 0 done, 1 errors, 2 wrong command line.
- `xlc --help` lists every option.
- The first `.xl` input is the root; every other input goes to the linker.
