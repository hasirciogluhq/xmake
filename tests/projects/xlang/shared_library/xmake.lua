add_rules("mode.debug", "mode.release")

target("counter")
    set_kind("shared")
    add_files("lib/index.xl")

target("app_c")
    set_kind("binary")
    add_deps("counter")
    add_files("app/main.c")

target("app_xl")
    set_kind("binary")
    add_deps("counter")
    add_files("app/main.xl")
