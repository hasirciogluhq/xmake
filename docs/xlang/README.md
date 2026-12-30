# xlang in xmake

xmake builds xlang the way it builds C++ and Rust. All of it is in xmake's own tree (`xmake/languages`, `xmake/rules`,
`xmake/toolchains`, `xmake/modules`). A project's `xmake.lua` loads no addon, package or custom rule to get the language.

| File | Content |
| --- | --- |
| [usage.md](usage.md) | what a user writes, every value |
| [steps.md](steps.md) | the steps M1 to M11: what was built, how it differs from the first plan, what was tested |
| [limits.md](limits.md) | what today's xlc cannot do, and what xmake does then |

Status: M1 to M11 are built on the branch `xlang` of the fork, with xlc 1.0.0-rc.37, xl 1.0.0-rc.19 and xl-std 3.0.0. Only xmake is
changed. Nothing was sent to upstream.

## The main fact: one root, one compile

C++ compiles each file. `xlc` compiles a program: it takes one root `.xl` file, follows the imports, and writes one
output. An object also holds the parts of the standard library it uses, so two xlang objects in one image define the
same names (xlang-docs, `content/compiler/limitations.mdx`).

So the rule for a target is:

- One xlang target has one root file and makes one `xlc` call, which compiles its code and links it.
- The other `.xl` files are found by the imports. Listing them with `src/*.xl` is allowed and changes nothing.
- An xlang target that depends on an xlang static target compiles its source as a module root (`-M shapes=DIR`). It does
  not link its archive. A C or C++ target that depends on it links the archive.

```mermaid
flowchart LR
    R[main.xl] -->|imports| X
    D["add_deps('shapes')"] -->|"-M shapes=DIR"| X
    P["xlang.toml packages"] -->|"xl env --json, -M name=DIR"| X
    S[std] -->|"-M std=DIR --import std"| X[one xlc call]
    C["*.cpp"] --> CC[C++ compiler] --> CO["*.cpp.o"] --> X
    X --> E[app]
    E --> A["after_link: an obfuscator, a signature"]
```

What xmake runs for a program with C++ files, release mode on Linux:

```
g++ -c -O3 ... -o build/.objs/app/linux/x86_64/release/src/native/sum.cpp.o src/native/sum.cpp
xlc src/main.xl build/.objs/app/linux/x86_64/release/src/native/sum.cpp.o --emit=exe --target=x86_64-unknown-linux-gnu -O3 \
    -M std=$HOME/.xlang/std/v3.0.0 --import std -DfeatureDefaultAllocator=true --crt=dynamic --link-arg=-lstdc++ \
    --allow W0301 -o build/linux/x86_64/release/app
```

## Where the parts are

| Path | Content |
| --- | --- |
| `xmake/languages/xlang/` | `.xl` is the source kind `xc`, its linkers are `xcld`, `xcar`, `xcsh` |
| `xmake/toolchains/xlang/` | finds `xlc` and the standard library |
| `xmake/modules/core/tools/xlc.lua`, `xlc/` | flag mapping, target triples, which options this xlc has |
| `xmake/rules/xlang/` | `xlang.build`, `xlang`, and `xlang.driver` in `driver/` |
| `xmake/modules/private/tools/xlang/builder.lua` | the `xlc` call of a target; the rule, the tests, the proofs and the generators use it |
| `xmake/modules/private/tools/xlang/sources.lua` | the digest of the sources for the rebuild check |
| `xmake/modules/private/tools/xlang/project.lua` | `xlang.toml`, through `xl env --json` |
| `xmake/modules/package/manager/xl/` | `xl::` packages |
| `xmake/repository/packages/x/xlang/` | the package with xlc and xl-std |
| `xmake/templates/xlang/`, `tests/projects/xlang/` | templates, tests |

## Decisions

1. **xlc links every target that has xlang code**, with C and C++ in it too. The C++ linker is not used for it.
2. **xlc is not changed.** Where it cannot do something, xmake stops with a message ([limits.md](limits.md)).
3. **Rebuild check**: xlc does not tell which files it read, so xmake compares the content of all `.xl` files that a compile could
   read. It can build too often, not too rarely.
4. **Packages** are in `xlang.toml` when the project has one, so `xl build` and `xmake` build the same thing. `add_requires("xl::...")` is
   for projects without one.
5. **The compiler package** ships with xmake, in `xmake/repository/packages`.
6. **Licenses**: xmake never accepts the license of the Microsoft libraries for the user.
7. **Pass plugins**: `xlang.plugins` follows step 7 of xlc's `docs/plan.md`. xlc has no `--plugin` yet, so it is untested with a real one.
   xlc's plan lets only the project's own manifest name an external tool. xmake keeps that for `xlang.plugins`: the value of a
   dependency is not used. It is no protection, because the `xmake.lua` of a package is a program and can run anything.
