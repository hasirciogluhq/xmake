import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    t:build()
    t:are_equal(os.iorunv(os.programfile(), {"run", "mixed_target"}):trim(), "30 8 -5")
end
