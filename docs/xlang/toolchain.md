# Work outside xmake: xlc, xl-lsp, xl-kernel

Each item is done in its own repository. xmake finds out what a compiler can do from `xlc --help`, as `xl` does
(`src/build/abilities.xl`), so a new option MUST be in the help text.

| Item | Repository | Needed by | Blocks |
| --- | --- | --- | --- |
| L1 dependency file | xlc | M2 | yes |
| L2 one standard library per image | xlc | M5 | two xlang static libraries in one C/C++ program |
| L3 hooks under a C linker | xlc | M5 | libraries with `@init` or `@fini` |
| L4 incremental objects | xlc | M5 | no, speed only |
| L5 size, strip, warnings as errors | xlc | M2 | no |
| L6 header in the same run | xlc | M5 | no, speed only |
| L7 kernel package | xl-kernel | M7 | the driver template |
| L8 editor without `xlang.toml` | xl-lsp | M10 | no |

## L1. `--dep-file PATH`

Today: no option of `src/cli/args.xl` writes the files a compile read. `--log` has stages and passes only.

- `xlc` writes one GNU make rule to PATH: `OUTPUT: FILE FILE ...`. A space in a name is `\ `, a `#` is `\#`, a `$` is `$$`.
- FILE is every file the run read for the result: each `.xl` file of the program, the packages and `std`, each `--unit`
  file, each `.def` file, each object and library the linker opened.
- A module that comes from the build cache is listed too. The list is the same with and without `--incremental`.
- It works with every `--emit` kind, with `--test` and with `--check`.
- It is written only when the run succeeds, under a temporary name and then renamed.
- With `-o -` OUTPUT is `-`.

Check: a program of three files and a package. The rule names all of them; an unused `.xl` file in the same directory is
not in it. Build twice with `--incremental`: both files are equal.

## L2. One standard library per image

Today: "Two of them in one program collide" (xlang-docs, `content/compiler/limitations.mdx`).

- Two xlang objects or static libraries made by the same `xlc` with the same `std` link into one image.
- That holds for `ld`, `lld`, Apple's `ld`, `link.exe` and xlc's own linkers.
- The functions and globals of a library module root (`-M`), the generic instances and the drop glue are emitted so that
  the linker keeps one: COMDAT groups on ELF, weak definitions on Mach-O, COMDAT sections on COFF.
- The image has one heap and one of each registered role. Two objects that register different functions for one role are
  an error that names the role.
- Functions of the program's own modules stay strong: two of one name are still an error.

Check: two static libraries that both use `String` and `Vec`, linked into a C program by the system linker on Linux, macOS
and Windows. Memory that one allocated is freed by the other.

## L3. `@init` and `@fini` under a C linker

Today: `_xl_initAll` is called by xlc's own `main`, by the DLL entry, and by the start function that xlc's linker sets
for a shared library (`docs/codegen.md`, "Entry and boot"). In a static library with a C `main`, nothing calls it. The
same holds for a shared library on Linux and macOS that another linker makes from xlang objects.

- An object without an `@entry` runs its hooks when the image is loaded: `.init_array` and `.fini_array` on ELF,
  `__mod_init_func` on Mach-O, `.CRT$XCU` on COFF.
- Each hook runs once, also when the image has an xlang `@entry` or is linked by xlc.
- The order inside one object stays the order of the imports.

Check: a static library with an `@init` that sets a global, a C `main` that reads it, on the three systems. The same as a
shared library made with `cc -shared`.

## L4. `--incremental` with `--emit=obj`

Today: `src/cli.xl` and `src/cli/emit.xl` use the cache only for `exe`, `static` and `shared`.

- `xlc main.xl --emit=obj --incremental` reads and writes the same two caches and merges the objects into one file.
- The result behaves like the one without the cache.

Check: a second build after a change in one module generates that module and the root only.

## L5. Small options

- `-Os`: optimize for size. Today `-O` takes 0 to 3.
- `--strip`: no symbol table in a linked output. The ELF output has a `.symtab` today (`docs/linker.md`).
- `--deny-all`: every warning is an error. Today `--deny` takes one code.

## L6. `--header-out PATH`

- Writes the C header beside the main output of the same run. Today a header needs a second run with `--emit=header`.

## L7. The kernel package

Today: the package that driver authors need (`DriverObject`, `log`, `ntoskrnl.def`) is in xlc at
`test/e2e/driver/kernel`. `xl-kernel` has one function, `helloWorld`.

- `xl-kernel` has a release with what is in `test/e2e/driver/kernel`, the `.def` lists included.
- `from "xl-kernel" import DriverObject` works after `xl pkg install xl-kernel`.
- The `.def` files are in the directory `def/` of the package, so that M7 finds them.

## L8. The editor in a project without `xlang.toml`

Today: `xl-lsp` takes the compiler and the options from `xl env --json` (`src/toolchain.xl`).

- Without an `xlang.toml` above the file, `xl-lsp` looks for `compile_commands.json` in the directories above it and takes
  the options of the entry whose `file` is the root of the program.
- It drops `-o`, `--emit`, `--dep-file` and `--check`, which `xlc --serve` refuses.

## What xmake relies on

These are used as they are. A change of one breaks xmake:

- `xl env --json FILE`: the keys `xlc`, `std`, `edition`, `modules` (`name`, `dir`, `edition`), `flags`, `missing`,
  `problem`, and exit code 0 with a `problem`.
- `$XLANG_HOME` (default `~/.xlang`): `toolchain.toml` with `xlc` and `std`, `xlc/<tag>/xlc`, `std/<tag>/index.xl`.
- `$XLC` and `$XLANG_STD` win over the active pair.
- `xlc --version` prints the version alone. Exit codes: 0 done, 1 errors, 2 wrong command line.
- The first `.xl` input is the root; every other input goes to the linker.
