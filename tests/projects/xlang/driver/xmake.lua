add_rules("mode.debug", "mode.release")

target("hello")
    add_rules("xlang.driver")
    add_files("src/hello.xl")
