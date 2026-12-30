add_rules("mode.debug", "mode.release")

target("console")
    set_kind("binary")
    add_files("src/main.xl")
