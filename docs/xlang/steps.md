# Steps in xmake

One step is one session and one commit. Paths are from the root of this repository. Follow `AGENTS.md`: four spaces, the
license header, sandbox conventions in `xmake/modules` and `xmake/rules`.

```mermaid
flowchart LR
    L1[L1 dep file] --> M2
    M1[M1 language, toolchain] --> M2[M2 build rule]
    M2 --> M3[M3 xlang.toml] --> M8[M8 packages]
    M2 --> M4[M4 target deps] --> M5[M5 C and C++]
    M2 --> M6[M6 cross, bare metal, wasm] --> M7[M7 drivers]
    M2 --> M9[M9 tests]
    M4 --> M10[M10 templates, editors, exporters]
    M5 --> M10 --> M11[M11 docs, CI]
```

L1 to L8 are in [toolchain.md](toolchain.md).

## M1. Language, toolchain, tool

Add:

| File | Content |
| --- | --- |
| `xmake/languages/xlang/xmake.lua` | the language |
| `xmake/languages/xlang/load.lua` | `add_xcflags`, `add_ldflags`, `add_arflags`, `add_shflags`, `add_links`, `add_syslinks`, `add_linkdirs`, `add_frameworks`, `add_frameworkdirs`, `add_rpathdirs`, `add_defines`, `add_undefines` for target, option, package and toolchain |
| `xmake/languages/xlang/check_main.lua` | true when the file has an `@entry` outside a comment |
| `xmake/toolchains/xlang/xmake.lua` | find `xlc` and `std`, set `--target` |
| `xmake/modules/core/tools/xlc.lua` | flag mapping, `compargv`, `compile`, `buildargv`, `build` |
| `xmake/modules/core/tools/xlc/has_flags.lua` | an option exists when `xlc --help` lists it; cached per program and version |
| `xmake/modules/core/tools/xlc/target_triple.lua` | platform and arch to triple |
| `xmake/modules/detect/tools/find_xlc.lua`, `find_xl.lua` | program and version |

Change:

| File | Change |
| --- | --- |
| `xmake/core/tool/toolchain.lua` | `_description`: `xc`, `xcld`, `xcsh`, `xcar` |
| `xmake/platforms/{linux,macosx,windows}/xmake.lua` | `"xlang"` in `set_toolchains` |

The language:

```lua
language("xlang")
    add_rules("xlang")
    set_sourcekinds {xc = ".xl"}
    set_sourceflags {xc = "xcflags"}
    set_targetkinds {binary = "xcld", static = "xcar", shared = "xcsh"}
    set_targetflags {binary = "ldflags", static = "arflags", shared = "shflags"}
    set_langkinds   {xlang = "xc"}
    set_mixingkinds("xc", "cc", "cxx", "mm", "mxx", "as", "mrc")
```

The toolchain:

- `xlc` is the first of: `xmake f --xc=PATH`; `$XLC`; the `PATH` of a toolchain package; `--sdk=DIR`, an xlang home; the
  active tag in `$XLANG_HOME/toolchain.toml`; `xlc` on `PATH`.
- `std` is the first of: `set_values("xlang.std", DIR)`; `$XLANG_STD`; the package; the active tag of the same home.
- A found `xlc` counts only when `xlc --version` prints a semantic version alone. IBM's XL C has the same program name.
- `on_check` returns nil when nothing is found. It MUST NOT raise: `xlang` is an automatic candidate of the platform.
- `xmake f --toolchain=xlang` works on a machine without a C compiler.

Flags of `xlc.lua`:

| xmake | xlc |
| --- | --- |
| `set_optimize("none")`, `fast`, `faster`, `fastest`, `aggressive` | `-O0`, `-O1`, `-O2`, `-O3`, `-O3` |
| `set_optimize("smallest")` | `-Os` when the help lists it (L5), else `-O2` |
| `set_symbols("debug")` | `-g` |
| `set_strip(...)` | `--strip` when the help lists it (L5), else nothing |
| `set_warnings("none")`, `allextra` and `everything`, `error` | `--allow-all`, `--warn-all`, `--deny-all` (L5) |
| `add_defines("NAME=VALUE")`, `add_undefines("NAME")` | `-DNAME=VALUE`, `-UNAME` |
| `add_vectorexts("avx2")` | `--cpu=x86-64-v3` |
| `add_linkdirs`, `add_frameworkdirs` | `--link-arg=-LDIR` |
| `add_links`, `add_syslinks`, `add_frameworks` | `--link-arg=-lNAME` |
| `add_rpathdirs` | `--link-arg=-Wl,-rpath,DIR`; nothing on Windows; `$ORIGIN` and `@loader_path` as in `rustc.lua` |
| `set_runtimes("MT")`, `"MD"` when xlc links | `--crt=static`, `--crt=dynamic` |
| `add_ldflags`, `add_shflags` when xlc links | `-L`, `-l`, `-Wl,` and `/option` go into `--link-arg=`, the rest as written |

Check: `xmake show -l toolchains` lists `xlang`. `xmake f --toolchain=xlang -v` prints the `xlc` it found. With a `PATH` and a
home without xlang, a C++ project configures as before.

## M2. The build rule

Needs M1, L1.

Add `xmake/rules/xlang/xmake.lua`, `xmake/rules/xlang/config.lua` (root file, module roots, std, link mode),
`xmake/rules/xlang/build.lua` (the `xlc` call and its dependencies), and `tests/projects/xlang/{console,static_library,shared_library}`.

```lua
rule("xlang.build")
    set_sourcekinds("xc", {objectfiles = false})   -- no object per file
    on_config("config")
    on_build_files("build.object", {jobgraph = true})
    on_link("build.link", {jobgraph = true})

rule("xlang")
    add_deps("xlang.build", "utils.inherit.links", "utils.merge.object", "utils.merge.archive")
```

The root file is the first of these that gives exactly one file:

1. `set_values("xlang.root", "src/app.xl")`;
2. the file added with `add_files("src/app.xl", {root = true})`;
3. the only `.xl` file of the target, `*.test.xl` not counted;
4. `main.xl` of a binary, `index.xl` of a library.

Otherwise the configuration stops and lists the candidates.

The call, when `xlc` links (link mode `xlc`; mode `host` comes with M5):

- `xlc ROOT OBJECT... --emit=exe|static|shared -M std=DIR --import std -DfeatureDefaultAllocator=true FLAGS -o TARGETFILE`.
- `set_values("xlang.std", false)` leaves out the three `std` arguments. A target without an OS has them left out always.
- `on_link` makes this call. `on_build_files` does nothing in this mode.
- It runs again when: a file of the dependency file changed; the program, a flag or an object changed; the output is
  gone; `xmake -r`. Use `depfiles_format = "gcc"` and `depend.on_changed`.
- With `-O0` and `-O1` it adds `--incremental --cache-dir=<autogendir>/xlang --shared-cache-dir=$XLANG_HOME/cache/xlc`. `xl` has
  the same limit, because `-O2` and `-O3` optimize across modules.
- An `xlc` whose help lacks `--dep-file` stops the build of an xlang target with `xlc VERSION or newer is needed: xl lc update`.
- `xmake -jN` passes `-jN`. The number is no part of the rebuild check: the output is the same for every N.
- `--color=always` when xmake prints color. Warnings of a build that succeeds are shown as `gcc.lua` shows them, under
  the policy `build.warning`.
- `xmake clean` removes the target file, the `.pdb`, the `.dSYM`, the import library and the cache directory of the target.

Check (`tests/projects/xlang/console/test.lua`, written like the one of Rust): build and run; change an imported file, the
output changes; build again, the time of the file stays; add an unused `.xl` file, nothing is built; debug and release
modes; a syntax error ends with the diagnostic of `xlc` and a failed build.

## M3. `xlang.toml`

Needs M2.

- When a directory above the root file has an `xlang.toml`, the rule runs `xl env --json ROOT` once per root and
  configuration. It runs again when `xlang.toml`, `xlang.lock`, `xlang.local.toml` or `$XLANG_HOME/toolchain.toml` changed.
- `modules` become `-M name=dir` and `--edition name=edition`; `edition` becomes `--edition`; `flags` are appended.
- `arguments` is not used: it always has the three `std` arguments, which a driver must not have.
- `xlc` and `std` come from `xl env`, unless the user named them with `--xc`, `$XLC`, `$XLANG_STD`, `--sdk` or a package.
- A root with an `edition` in `xlang.toml` can be overridden with `set_values("xlang.edition", "2027-q1-merve")`.
- `missing` is not empty: xmake asks as it does for packages (`-y` answers yes) and runs `xl pkg install` in the project.
- `problem` is not null after that: the configuration stops with its text.
- An `xlang.toml` without dependencies works without `xl` on the machine. With dependencies and no `xl`, it stops with
  `xl is needed to find the packages of xlang.toml`.
- A module that is not in the package store gets `--own-root name` when `--incremental` is on.

Check: a project made by `xl new` with one package builds with `xl build` and with `xmake`, with no edit but the `xmake.lua`.
Changing the version in `xlang.toml` builds again.

## M4. xlang targets that depend on xlang targets

Needs M2.

- For `add_deps("shapes")` between xlang targets, where `shapes` is static, the consumer gets `-M shapes=DIR` and
  `--own-root=shapes`. DIR is the directory of the root file of `shapes`.
- The name is `set_values("xlang.modulename", ...)` of the library, else the target name.
- `import "shapes"` resolves `DIR/index.xl`. A library with another root file name stops with a message that says so.
- The consumer does not link the archive: the rule sets `links = false` in the extra configuration of the dependency
  (`target:extraconf_set("deps", ...)`, read in `target.lua` `_get_from_deps`). Links that `shapes` itself needs are added
  back, and its C objects as in M5.
- Module roots go on to indirect consumers. Two dependencies that give one name two directories are an error.
- A shared xlang library is used through its C functions, as any shared library: it is linked and gives no module root.
- A source change in `shapes` builds `shapes` and the consumer.

Check: `tests/projects/xlang/target_deps`: program, library, library of the library. Change the lowest one, run, read the
new output.

## M5. C and C++

Needs M4. L2 and L3 for the cases named in the table of blocks.

First, before other work: compile an `@entry` program with `--emit=obj` and link it with one C++ file by `g++` on Linux,
`clang++` on macOS, `link.exe` on Windows. When that fails, the default of decision 1 becomes `xlc`, and the rest of this
step stays the same.

Link mode of a target, `set_values("xlang.linker", "auto"|"xlc"|"host")`:

| Target | `auto` gives |
| --- | --- |
| driver, no OS, WebAssembly | `xlc`; `host` is an error |
| C, C++, Objective-C or assembly sources, or a dependency that has them | `host` |
| links, system links or packages with libraries | `host` |
| anything else | `xlc` |

In mode `host`:

- `on_build_files` compiles the root to `target:objectfile(ROOT)` with `--emit=obj` and puts it into `target:objectfiles()`.
- `on_link` calls the normal link of xmake (`private.action.build.link_objects`).
- The linker is the one a C++ target gets. The rule sets `target:data_set("linker.sourcekinds", {"cc", "cxx"})`, and
  `linker.load` in `xmake/core/tool/linker.lua` takes that list in place of `sourcekinds` when it is there. No other target
  sets it, so nothing else changes.
- On Windows the object is compiled with `--crt=static` or `--crt=dynamic`, from `set_runtimes`. Without it the object
  brings its own `mainCRTStartup`.
- `--allow W0301` is added: a `declare fn` that a C object defines is no mistake here.

The C header:

- A static or shared xlang library, and an xlang target with C or C++ sources, writes `<autogendir>/rules/xlang/<name>.h`
  with `--emit=header`. Its directory is a public include directory, the file is in `headerfiles` for `xmake install`.
- It is made in `on_prepare_files`, so it exists before any C file of any target is compiled. `swift.interop` does the same.
- The file is written again only when its content changed.
- `set_values("xlang.header", false)` turns it off, a string names the file.

Two xlang static libraries below one C or C++ binary stop the configuration, with both names, until `xlc --help` shows L2.
The message names the ways out: one library that imports both, or shared libraries.

Check: `tests/projects/xlang/{xlang_call_c,cxx_call_xlang,mixed_target,shared_from_c}`, each built and run on the three
systems, in debug and release, and one with `set_languages("c++20")` and an exception inside the C++ part.

## M6. Other targets

Needs M2.

First: try `xmake f -p windows` and `-p macosx` on Linux with only the xlang toolchain. When a check refuses the host, make it
ask the toolchain.

| `-p` | `-a` | Triple |
| --- | --- | --- |
| linux | x86_64, i386, arm64, armv7 | `x86_64-unknown-linux-gnu`, `i686-unknown-linux-gnu`, `aarch64-unknown-linux-gnu`, `armv7-unknown-linux-gnueabihf` |
| macosx | x86_64, arm64 | `x86_64-apple-darwin`, `aarch64-apple-darwin` |
| windows | x64, x86, arm64 | `x86_64-pc-windows-msvc`, `i686-pc-windows-msvc`, `aarch64-pc-windows-msvc` |
| wasm | wasm32 | `wasm32-wasip1` |
| any | a triple with two hyphens or more | itself |

- Any other pair stops with `xlc has no target for PLAT/ARCH`.
- The platforms `cross` and `wasm` get `"xlang"` in `set_toolchains`.
- No OS (`*-none*`): kind `binary` only, no `std`, no extension. C and assembly objects of a cross compiler are inputs of
  `xlc`. Image base and data address are `add_ldflags("-Wl,--image-base=ADDR", "-Wl,-Tdata=ADDR")`.
- WebAssembly: kind `binary` only, extension `.wasm`, no `--incremental`, no `-g`. C sources in the target are an error.
- A Windows build with `--crt=static` or `dynamic` on another host passes `--sysroot=DIR` from `xmake f --sysroot=DIR`, else the
  directory `xl sysroot install` made.

Check: from one Linux machine, build the console test for each row; read the header of each file (ELF, Mach-O, PE, wasm). Boot
`tests/projects/xlang/bare_metal` in QEMU when QEMU is there.

## M7. Windows drivers

Needs M6. L7 for the template.

- `rule("xlang.driver")` in `xmake/rules/xlang/driver/xmake.lua`, extension `.def` included. Kind `binary`, file `NAME.sys`.
- It passes `--emit=driver`, no `std` arguments, no `--crt`, no `--incremental`. Platform `windows`, `x64` or `arm64`; else an
  error.
- `.def` files of the target are inputs of `xlc`. Without any, the `def/*.def` files of the package `xl-kernel` are.
- `-g` gives `NAME.pdb`, which counts as an output.
- C sources in the target are compiled with `/kernel`. An xlang library in a C driver is compiled with `--kernel`.
- `set_values("xlang.driver.integritycheck", true)` passes `--integrity-check`.
- Signing on Windows: the user adds the existing rule `wdk.sign` with its `wdk.sign.*` values. On another host nothing
  is signed.
- Not there: i686, KMDF, `--guard=cf`. xlc refuses them.

Check: build `hello.sys` on Linux, macOS and Windows for both CPUs. The image has the subsystem `native` and imports
`ntoskrnl.exe` only. Loading it is a manual test in a virtual machine.

## M8. Packages

Needs M3.

`xmake/modules/package/manager/xl/{install_package,find_package,configurations}.lua`:

```lua
add_requires("xl::github.com/hasirciogluhq/xl-http")

target("app")
    set_kind("binary")
    add_files("src/main.xl")
    add_packages("xl::github.com/hasirciogluhq/xl-http")
```

- A version goes after the name, as for every package: `"xl::github.com/user/repo v1.2.0"`.
- Install: write an `xlang.toml` with the dependency into the cache directory, run `xl pkg install`, save `modules` of
  `xl env --json`.
- Find: return `xcflags` with one `-M name=DIR` per module, the dependencies of the package included. DIR stays in the
  package store of `xl`; nothing is copied.
- Two packages that need different versions of a third are an error that names the three. In a project that has this,
  `xlang.toml` is the way.
- `add_requires("xl::...")` in a project with an `xlang.toml` that has dependencies is an error.

The toolchain package, `xmake/repository/packages/x/xlang/xmake.lua`:

- Installs `xlc_<version>_<os>_<arch>` (`.tar.gz`, `.zip` on Windows) of `hasirciogluhq/xlc` and `xl-std_<version>.tar.gz` of
  `hasirciogluhq/xl-std`, with the SHA-256 of each file in the package, laid out as an xlang home.
- `add_requires("xlang")` with `set_toolchains("@xlang")` builds on a machine that has no xlang.
- One version is one tested pair of `xlc` and `xl-std`.

Check: `tests/projects/xlang/package` in an empty `$XLANG_HOME`, with `-y`.

## M9. Tests

Needs M2.

- `add_tests("inline", {xlang = true})` builds the target a second time with `--test`, kind `binary`, under the name
  `<target>_inline`. The change is in `get_tests` of `xmake/actions/test/main.lua`: today only `files` makes a second target.
- The test passes with exit code 0. The output of the runner, with the name and place of each failed test, is shown
  as for every other failed test.
- `runargs = {"parses"}` runs the tests whose name has that text.
- `add_tests("net", {files = "test/net.test.xl"})` builds that file as a program of its own; it is then the root.
- An ordinary `xmake` builds no test target.

Check: a library with one good and one failing `@test`: `xmake test` reports one failure and names it.

## M10. Templates, scan, editors, exporters

Needs M4, M5. L8 for editors without `xlang.toml`.

- `xmake/templates/xlang/{console,static,shared,driver}`. Each has an `xlang.toml` and an `xmake.lua`, so `xl` and xmake both build
  it. The test in `tests/plugins/create` covers them.
- A directory with `.xl` files and no `xmake.lua`: `check_main` finds the `@entry` files (`actions/config/scangen.lua`). Only the root
  of a library goes into `add_files`.
- `compile_commands.json`: add `xlang.build` to `_sourcebatch_is_built` in `plugins/project/clang/compile_commands.lua`. One entry per
  target, for the root file, with the full `xlc` arguments.
- `xmake project -k make|ninja|cmake`: the rule also has `on_buildcmd_files` and `on_linkcmd`, which exporters use in place of the
  scripts (`private/action/build/target.lua`).
- `xmake format`: `.xl` files go to `xl fmt`.
- Policies that ask for a sanitizer or link-time optimization: one warning that xlang code is built without it.

Check: create, build and run each template; open one in an editor with `xl-lsp`; build the Ninja export of the mixed target.

## M11. Documentation and CI

Needs all above that are in the release.

- `README.md`, `README_zh.md`: the toolchain list and the `xl::` package line. `CHANGELOG.md`: one entry.
- `docs/xlang/usage.md`: the examples of the plan, every `xlang.*` value, the errors.
- A workflow of the fork that installs the `xlang` package and runs `xmake lua -v -D tests/run.lua xlang` on Linux, macOS and
  Windows.
- Tests that find no `xlc` skip, as the ones of Rust do.

Values a project can set: `xlang.root`, `xlang.std`, `xlang.edition`, `xlang.modulename`, `xlang.linker`, `xlang.header`,
`xlang.driver.integritycheck`. No other step adds one without a line here.
