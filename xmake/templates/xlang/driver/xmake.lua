add_rules("mode.debug", "mode.release")

-- a windows kernel-mode driver, ${TARGET_NAME}.sys is built on every host
target("${TARGET_NAME}")
    add_rules("xlang.driver")
    add_files("src/main.xl")

${FAQ}
