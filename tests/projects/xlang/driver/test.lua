import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    for _, arch in ipairs({"x64", "arm64"}) do
        os.execv(os.programfile(), {"f", "-c", "-y", "-p", "windows", "-a", arch})
        os.execv(os.programfile(), {"-y"})
        t:require(os.isfile(path.join("build", "windows", arch, "release", "hello.sys")))
    end
end
