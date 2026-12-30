add_rules("mode.debug", "mode.release")

add_requires("xl::github.com/hasirciogluhq/xl-kernel", {configs = {branch = "main"}})

target("package")
    set_kind("binary")
    add_files("src/main.xl")
    add_packages("xl::github.com/hasirciogluhq/xl-kernel")
