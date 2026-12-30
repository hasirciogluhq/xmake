# Steps M1 to M11

What each step of the plan became. "Tested" means run on Linux x86-64. Nothing was run on a real macOS or Windows machine.

| Step | Built | Tested |
| --- | --- | --- |
| M1 language, toolchain, tool | yes | found by home, `--xc`, `$XLC`, package; IBM's XL C is not taken for it |
| M2 build rule | yes | program, static, shared; debug and release; rebuild check |
| M3 `xlang.toml` | yes | a git package on a branch and a `path` package; without `xl` it stops with a message |
| M4 xlang libraries of xlang targets | yes | program, library, library of the library |
| M5 C and C++ | yes, xlc links | C++ exceptions and `std::vector` in both directions; Windows with clang-cl objects, run in Wine |
| M6 other targets | yes | each pair of [usage.md](usage.md#platforms) built; arm64 and armv7 run in QEMU, i386 run, Windows x64 run in Wine, wasm run in Node, an arm64 kernel booted in QEMU |
| M7 drivers | yes | x64 and arm64 built, with a C object too; no driver was loaded |
| M8 packages | yes | `xl::` package; the compiler package on a home without xlang |
| M9 tests | yes | `@test`, one test by name, a `.test.xl` file, a failing test |
| M10 templates, generators | yes, no cmake | all four templates; make and ninja built and rebuilt; `xl fmt` |
| M11 docs, CI | yes | the workflow `.github/workflows/xlang.yml` did not run yet |

Added to the plan later: proofs (`xmake check xlang.proof`, `add_tests` with `xlang = "proof"`), tools in `after_link`, pass plugins,
sanitizers of gcc for the C and C++ objects of a target.

## What differs from the first plan

- **Linking.** The first plan let the C++ linker link targets with C or C++ in them. xlc does it now, and `xlang.linker` is gone.
- **Rebuild check.** The plan waited for a `--dep-file` option of xlc. The digest of `sources.lua` is used in its place. An unused `.xl` file
  next to the root builds the target again.
- **`xmake f -p windows` on Linux** needs no C++ toolchain when the target has only xlang code (`xmake/modules/private/utils/target.lua`).
- **`xmake f --toolchain=clang`** keeps the xlang toolchain of the platform (`xmake/core/platform/platform.lua`), because clang has no
  compiler for `.xl`. `set_toolchains("clang")` in a target needs `"xlang"` beside it.
- **The driver template** has the few declarations it needs in `src/kernel.xl`. `xl-kernel` has no release with them.
- **cmake** has no xlang language, so `xmake project -k cmake` stops with a message.
- **Debug data** is left out for a target without an OS, because xlc 1.0.0-rc.37 panics with `-g` there.

## Tests

`xmake lua -D tests/run.lua xlang` runs `tests/projects/xlang`. The tests skip when there is no xlc.

| Test | What it shows |
| --- | --- |
| `console` | rebuild after an edit, twice in one second, outside of the root directory, after a failed build; a build for ten platforms |
| `target_deps` | a library of a library |
| `shared_library` | one shared library used by C and by xlang |
| `mixed_target` | C++ and C in an xlang program, with calls in both directions |
| `cxx_call_xlang` | a C++ program with a static xlang library |
| `bare_metal` | a kernel, booted when QEMU is there |
| `driver` | `hello.sys` for x64 and arm64 |
| `package` | an `xl::` package |
| `inline_tests` | `@test`, a test file, `@proof` |

## Open

- Run the tests on macOS and Windows. The workflow does it once Actions are on in the fork.
- Load a driver on a test machine.
- Try `xlang.plugins` when xlc has `--plugin`.
- Build a Windows program with `--crt=static` and `dynamic` from Linux. The Microsoft libraries could not be downloaded here.
