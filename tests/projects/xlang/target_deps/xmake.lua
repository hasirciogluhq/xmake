add_rules("mode.debug", "mode.release")

target("text")
    set_kind("static")
    add_files("text/index.xl")

target("shapes")
    set_kind("static")
    add_deps("text")
    add_files("shapes/*.xl")

target("app")
    set_kind("binary")
    add_deps("shapes")
    add_files("app/main.xl")
