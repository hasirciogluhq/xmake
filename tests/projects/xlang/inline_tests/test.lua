import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    os.execv(os.programfile(), {"f", "-c", "-y"})
    os.execv(os.programfile(), {"test", "-y"})
    os.execv(os.programfile(), {"check", "xlang.proof"})
end
