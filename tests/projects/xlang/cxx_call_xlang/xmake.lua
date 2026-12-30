add_rules("mode.debug", "mode.release")

target("shapes")
    set_kind("static")
    add_files("shapes/index.xl")

target("app")
    set_kind("binary")
    add_deps("shapes")
    add_files("src/main.cpp")
