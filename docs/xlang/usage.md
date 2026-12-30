# xlang in xmake

xmake builds `.xl` files with `xlc`, the xlang compiler. A project needs no addon and no rule of its own.

```lua
add_rules("mode.debug", "mode.release")

target("app")
    set_kind("binary")
    add_files("src/main.xl")
```

## The compiler

`xlc` is the first of these:

1. `xmake f --xc=PATH`, or `$XLC`
2. a toolchain package or `xmake f --sdk=DIR`, where DIR is an xlang home
3. the active version of `xl lc` in `$XLANG_HOME` (default `~/.xlang`)
4. `xlc` on `PATH`

The standard library is the first of `set_values("xlang.std", DIR)`, `$XLANG_STD`, the one of the package or the home.
In a project with an `xlang.toml`, the compiler and the library that the project names are used in place of 3 and 4.

xmake can install both, on a machine that has no xlang:

```lua
add_requires("xlang")
set_toolchains("@xlang")
```

`xmake create -l xlang -t console|static|shared|driver` makes a project.

## One root

`xlc` compiles a program from one root file and finds the other files by their imports. The root is the first of:

1. `set_values("xlang.root", "src/app.xl")`
2. `add_files("src/app.xl", {root = true})`
3. the only `.xl` file of the target, `*.test.xl` not counted
4. `main.xl` of a program, `index.xl` of a library

## Libraries

```lua
target("shapes")
    set_kind("static")
    add_files("src/shapes/index.xl")

target("app")
    set_kind("binary")
    add_deps("shapes")             -- from "shapes" import area
    add_files("src/main.xl")
```

An xlang target compiles the source of the static xlang libraries it depends on. The import name is the name of the target, or
`set_values("xlang.modulename", NAME)`. A shared library is used through its `export(c)` functions.

## C and C++

```lua
target("app")
    set_kind("binary")
    add_files("src/main.xl", "src/native/*.cpp")
```

- The C++ compiler makes the objects of its files, and `xlc` links them. The C++ linker is not used.
- The `export(c)` functions are in the header `<target>.h`, for this target and for the ones that depend on it.
  `set_values("xlang.header", false)` turns it off, a string names the file.
- `@entry` is in the xlang code. When `main()` is in C++, put the xlang code into a static or shared library. That program has no
  xlang file of its own, so the linker of the C++ toolchain links it.
- A C++ program links one static xlang library. Each one has its own copy of the standard library. Make one library that imports the
  others, or use shared libraries.
- The C runtime is chosen by the platform and `set_runtimes`. `set_values("xlang.crt", "none"|"static"|"dynamic"|"ucrt")` overrides it.
- For Windows from another host, `--crt=static` and `dynamic` need the libraries of `xl sysroot install`. Without them it is `ucrt`.
  xmake does not install them, because the user has to accept the license of Microsoft. `set_values("xlang.sysroot", DIR)` names
  another directory.

## Platforms

`xlc` builds for each of them on every host, without a C++ toolchain:

| `-p` | `-a` |
| --- | --- |
| linux | x86_64, i386, arm64, armv7 |
| macosx | x86_64, arm64 |
| windows | x64, x86, arm64 |
| wasm | wasm32 |
| cross | a triple, e.g. `aarch64-unknown-none`, `thumbv7em-none-eabihf` |

A target can fix them with `set_plat` and `set_arch`, then plain `xmake` builds it. A kernel without an OS:

```lua
target("kernel")
    set_kind("binary")
    set_plat("cross")
    set_arch("aarch64-unknown-none")
    add_files("src/kernel.xl")
    add_ldflags("-Wl,--image-base=0x40080000")
```

A Windows driver, `hello.sys` for x64 or arm64:

```lua
target("hello")
    add_rules("xlang.driver")
    add_files("src/hello.xl")
```

- It needs no WDK. `.def` files in `add_files`, or in the directory of a module root, let `xlc` check the imported names.
- C files are compiled with `/kernel`.
- `set_values("xlang.driver.integritycheck", true)` passes `--integrity-check`.
- It is not signed. On Windows the rule `wdk.sign` does that.

## Packages

With an `xlang.toml` above the root file, its dependencies are used as `xl build` uses them. Missing ones are installed after a
question, `-y` answers yes. Without one:

```lua
add_requires("xl::github.com/user/repo v1.2.0")
add_requires("xl::github.com/user/other", {configs = {branch = "main"}})

target("app")
    set_kind("binary")
    add_files("src/main.xl")
    add_packages("xl::github.com/user/repo", "xl::github.com/user/other")
```

## Tests and proofs

```lua
target("shapes")
    set_kind("static")
    add_files("src/index.xl")
    add_tests("inline", {xlang = true})                          -- the @test functions
    add_tests("parses", {xlang = true, runargs = "parses"})      -- the ones with this text in the name
    add_tests("net", {files = "test/net.test.xl"})               -- a program of its own
    add_tests("proofs", {xlang = "proof"})                       -- the @proof functions and `ensures`
```

`xmake check xlang.proof [--unwind=N] [--conflicts=N] [--smt2=DIR] [targets]` proves without a test.
`set_values("xlang.verify.unwind", N)` and `"xlang.verify.conflicts"` set the limits of a target.

## Tools that change the program

`before_link` and `after_link` of the target and of its rules run around the one call of `xlc`, as they do around the linker of a C++
target. An obfuscator or a virtualizer goes there:

```lua
target("app")
    set_kind("binary")
    add_files("src/main.xl")
    after_link(function (target)
        import("core.project.depend")
        depend.on_changed(function ()
            os.vrunv("protect", {target:targetfile()})
        end, {dependfile = target:dependfile("protect"),
              files = target:dependfile(),
              values = {hash.xxhash128(target:dependfile())},
              changed = target:is_rebuilt()})
    end)
```

- `after_link` runs in each build, also when nothing was linked. `depend.on_changed` keeps the tool from running twice on one file.
- On macOS a changed program needs a new signature. Run `codesign` after the tool. xmake signs bundles later, after the build.
- `add_values("xlang.plugins", "NAME=PATH")` passes `--plugin NAME=PATH` to `xlc`, and a changed plugin builds the target again. An
  `xlc` without that option stops the build. xlc 1.0.0-rc.37 has none, so this was only tried with a stand-in for the compiler.
- Only the plugins of the target itself are used, not the ones of its dependencies.

## When it builds again

xlc does not tell which files it read. xmake compares the content of every `.xl` file below the directory of the root, below each
module root and below the directories that an import with `../` reaches. So an edit of a file there that the program does not import
builds it again too.

The files of `xmake project -k make|ninja` compare the times of the files that existed when they were made. Make them again after a file is
added or an `export(c)` function changes. `-k compile_commands` has one entry for each xlang target. There is no cmake export.

## All values

`xlang.root`, `xlang.std`, `xlang.edition`, `xlang.modulename`, `xlang.header`, `xlang.crt`, `xlang.sysroot`, `xlang.plugins`,
`xlang.verify.unwind`, `xlang.verify.conflicts`, `xlang.driver.integritycheck`.

`set_values("xlang.std", false)` builds without the standard library. A driver and a target without an OS never have it.
`add_xcflags`, `add_ldflags` and `add_shflags` take the options of `xlc`.
