# xlang in xmake: plan

Goal: xmake builds xlang the way it builds C++ and Rust. All of it is in xmake's own tree (`xmake/languages`,
`xmake/rules`, `xmake/toolchains`, `xmake/modules`). A project's `xmake.lua` loads no addon, package or custom rule to
get the language.

Status: plan only, written 2026-12-30. No xmake, xlc or xl code is changed.

| File | Content |
| --- | --- |
| this file | what a user writes, how it works, feature table, decisions, what was checked |
| [steps.md](steps.md) | the work in xmake, M1 to M11, one step at a time |
| [toolchain.md](toolchain.md) | the work in `xlc`, `xl-lsp` and `xl-kernel`, L1 to L8 |

Read at: xmake `5a1c4dd`, xlc `4d34f2b` (1.0.0-rc.37), xlang `608d623` (xl 1.0.0-rc.19), xl-std `77b2b0e` (3.0.0),
xlang-docs `6311506`, xl-lsp `61e38a6`, xl-kernel `dcc333d`.

## What a user writes

A program:

```lua
add_rules("mode.debug", "mode.release")

target("app")
    set_kind("binary")
    add_files("src/main.xl")
```

A library, a program that imports it, and tests:

```lua
target("shapes")
    set_kind("static")
    add_files("src/shapes/index.xl")
    add_tests("inline", {xlang = true})   -- the @test functions

target("app")
    set_kind("binary")
    add_deps("shapes")                    -- from "shapes" import area
    add_files("src/main.xl")
```

xlang and C++ in one target, in both directions:

```lua
target("app")
    set_kind("binary")
    add_files("src/main.xl", "src/native/*.cpp")   -- @entry in main.xl, or main() in C++
```

A Windows driver and a kernel without an OS:

```lua
target("hello")
    set_kind("binary")
    add_rules("xlang.driver")             -- hello.sys
    add_files("src/hello.xl")

target("kernel")                          -- xmake f -p cross -a aarch64-unknown-none
    set_kind("binary")
    add_files("src/kernel.xl")
    add_ldflags("-Wl,--image-base=0x40080000")
```

## The main fact: one root, one compile

C++ compiles each file. `xlc` compiles a program: it takes one root `.xl` file, follows the imports, and writes one
output. An object also holds the parts of the standard library it uses, so two xlang objects in one image define the
same names (xlang-docs, `content/compiler/limitations.mdx`).

So the rule for a target is:

- One xlang target has one root file and makes one `xlc` call for its code.
- The other `.xl` files are found by the imports. Listing them with `src/*.xl` is allowed and changes nothing.
- An xlang target that depends on an xlang static target compiles its source as a module root (`-M shapes=DIR`). It does
  not link its archive. A C or C++ target that depends on it links the archive.

```mermaid
flowchart LR
    R[main.xl] -->|imports| X
    D["add_deps('shapes')"] -->|"-M shapes=DIR"| X
    P["xlang.toml packages"] -->|"xl env --json, -M name=DIR"| X
    S[std] -->|"-M std=DIR --import std"| X[one xlc call]
    X -->|no C or C++ in the target| E1[xlc links: app]
    X -->|"C, C++ or links in the target: --emit=obj"| O[main.xl.o]
    C["*.cpp"] --> CC[C++ compiler] --> CO["*.cpp.o"]
    O --> L[C++ linker of the platform]
    CO --> L
    L --> E2[app]
```

What xmake runs for the program above, release mode on Linux:

```
xlc src/main.xl -M std=$HOME/.xlang/std/v3.0.0 --import std -DfeatureDefaultAllocator=true \
    -O3 --dep-file=<tmp> -o build/linux/x86_64/release/app
```

And for the C++ mix:

```
xlc src/main.xl --emit=obj -M std=... --import std -DfeatureDefaultAllocator=true -O3 --allow W0301 \
    --dep-file=<tmp> -o build/.objs/app/linux/x86_64/release/src/main.xl.o
g++ -c -O3 ... -o build/.objs/app/linux/x86_64/release/src/native/sum.cpp.o src/native/sum.cpp
g++ -o build/linux/x86_64/release/app <the two objects> ...
```

`--dep-file` does not exist yet. It is L1.

## Where a language touches xmake today

Read from Rust, Zig, Swift, Nim, Go and C++. xmake has no language registry to extend: it loads every directory in
`xmake/languages` (`language.load`, `xmake/core/language/language.lua`).

| Place | Rust has | xlang gets |
| --- | --- | --- |
| `xmake/languages/<l>/` | `.rs` is source kind `rc`, linkers `rcld`, `rcar`, `rcsh` | `.xl` is `xc`; `xcld`, `xcar`, `xcsh` |
| `xmake/rules/<l>/` | builds the whole target with `rustc` | the same idea, two ways to link |
| `xmake/toolchains/<l>/` | `rustc`, `--target` | `xlc`, the stdlib, `--target` |
| `xmake/modules/core/tools/<tool>.lua` | flag mapping | `xlc.lua` |
| `xmake/modules/detect/tools/find_<tool>.lua` | `find_rustc`, `find_cargo` | `find_xlc`, `find_xl` |
| `xmake/core/tool/toolchain.lua` `_description` | text per tool kind | four lines |
| `xmake/platforms/*/xmake.lua` `set_toolchains` | `"rust"` | `"xlang"` |
| `xmake/rules/utils/inherit_links/inherit_links.lua` | a branch for crates | nothing: `links = false` on the dependency |
| `xmake/modules/package/manager/<pm>/` | `cargo::` | `xl::` |
| `xmake/templates/<l>/` | console, static, shared | the same and driver |
| `xmake/plugins/project/clang/compile_commands.lua` | not listed | listed |
| `xmake/actions/test/main.lua` | nothing for `#[test]` | `@test` functions |
| `tests/projects/<l>/`, READMEs, `CHANGELOG.md` | yes | yes |

## Feature table

| Feature | C++ in xmake | Rust in xmake | xlc / xl today | xlang after |
| --- | --- | --- | --- | --- |
| Program, static, shared library | yes | yes | yes | M2 |
| Debug and release modes | yes | yes | `-O0` to `-O3`, `-g`; no size level, no strip | M2, L5 |
| Rebuild only when a source changed | yes | yes | **no dependency output** | M2, needs L1 |
| Faster second build | per file | whole crate | `--incremental` for a linked output at `-O0`, `-O1`; not for an object | M2, L4 |
| Library target used by a program target | yes | yes (`--extern`) | module roots `-M` | M4 |
| C and C++ in the same target | yes | separate targets | objects follow the C ABI; `--emit=header` | M5 |
| Several xlang libraries in one C++ program | yes | - | **the standard library collides** | needs L2 |
| `@init` in a library that C++ loads | yes | - | **does not run in a static library** | needs L3 |
| Language packages | many managers | `cargo::` | `xlang.toml`, `xl pkg` | M3, M8 |
| Compiler installed by xmake | yes | from its package repository | release archives with SHA-256 | M8 |
| Cross compilation | yes | yes | Linux, macOS, Windows from any host | M6 |
| Kernel or firmware without an OS | with a cross SDK | triple as `arch` | x86-64, arm64, Cortex-M3, M4, M7 | M6 |
| WebAssembly | emcc, wasi | yes | WASI and page, one module | M6 |
| Windows driver | `wdk.*` rules | no rule | `--emit=driver`, x64 and arm64; no KMDF | M7, L7 |
| Tests with `xmake test` | yes | no unit tests | `--test`, exit code, JSON | M9 |
| Templates, project scan | yes | yes | - | M10 |
| `compile_commands.json` | yes | no | editor uses `xl env --json` | M10, L8 |
| Export to CMake, Ninja, Make | yes | no | - | M10 |
| Android, iOS, BSD, MinGW, RISC-V | yes | partly | no such target in xlc | not planned: xmake stops with a message |

## What blocks

| Gap | Blocks | Without it |
| --- | --- | --- |
| L1: `xlc` cannot say which files it read | M2 and all after it | xmake cannot know when to rebuild |
| L2: each xlang object brings its own copy of `std` | two xlang static libraries in one C or C++ program | xmake stops with an error that names both |
| L3: `@init` and `@fini` of a library that a C linker links | M5 for libraries that use `@init` | those functions silently do not run |
| L7: the `kernel` package is only in xlc's tests | the driver template | the user clones xlc and sets `-M kernel=DIR` |

L1 is small and comes first. L2 and L3 do not stop pure xlang projects.

## Decisions for you

1. **Who links a target with C or C++ in it?** Recommended: the C++ linker of the platform. xlang gives it one object.
   Then C++ runtimes, `set_runtimes`, link groups, version scripts and cross SDKs work as they do now. The other choice
   is `xlc` with `--crt=dynamic`; for Linux that works on a Linux host only. `set_values("xlang.linker", "xlc")` keeps
   it available.
2. **Rebuild check before L1?** Recommended: none. xmake refuses an `xlc` without `--dep-file`. The other choice is to
   watch every `.xl` file below the root directory, which misses imports that lead out of it.
3. **Where do packages live?** Recommended: `xlang.toml` when the project has one, so `xl build` and `xmake` build the
   same thing. `add_requires("xl::...")` is for projects without an `xlang.toml`.
4. **How does xmake install the compiler?** Recommended: a package `xlang` in `xmake/repository/packages`, which ships
   with xmake. The other choice is the separate repository `xmake-repo`, where Rust and Zig are.
5. **Fork or upstream?** The steps follow upstream's `AGENTS.md`, so both stay possible. Upstream wants an approved
   feature issue before a change of the public API (`CONTRIBUTING.md`). Nothing was sent to upstream.

## What was checked

Read in the source or the documentation of the commits above:

- The places a language touches in xmake, and how rules, jobs, linker choice and dependencies work.
- Every option of `xlc` in `src/cli/args.xl`, what its three linkers take, and that nothing in `src/` writes a
  dependency file.
- `xl env --json`, the package store and the toolchain directories in xlang's `src/build` and `src/lc`.
- An xlang object defines the C `main`, and on Linux a weak `_start`, so that the C library's start code wins
  (`docs/codegen.md`). `cc main.c libshapes.a` is documented; on Windows xlc's own tests link its objects with
  `link.exe`.

Not checked:

- Nothing was built or run: not xmake, not xlc, not xl. Each step has a check for this reason.
- An xlang `@entry` in a C++ link by `g++` or `clang++`. M5 starts with that test, before any other work in it.
- That `xmake f -p macosx` and `-p windows` are accepted on other hosts. M6 starts with that.
- The names and the content of the release archives on GitHub. The names here come from `xl`'s source.
- xlang-docs says WebAssembly is not a target. The source and README of xlc say it is; this plan follows the source.
- No speed was measured, and the plan claims none.
