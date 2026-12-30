import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") or not find_tool("xl") then
        return t:skip("xlc or xl not found")
    end
    t:build()
    t:are_equal(os.iorunv(os.programfile(), {"run", "package"}):trim(), "hello world")
end
