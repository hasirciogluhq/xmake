add_rules("mode.debug", "mode.release")

target("mixed_target")
    set_kind("binary")
    set_languages("c++17")
    add_files("src/main.xl", "src/native.cpp", "src/plain.c")
