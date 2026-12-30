add_rules("mode.debug", "mode.release")

target("shapes")
    set_kind("static")
    add_files("src/index.xl", "src/scale.c")
    add_tests("inline", {xlang = true})
    add_tests("scaled", {xlang = true, runargs = "scaled"})
    add_tests("program", {files = "test/area.test.xl", pass_outputs = "area 16", trim_output = true})
    add_tests("proofs", {xlang = "proof"})
