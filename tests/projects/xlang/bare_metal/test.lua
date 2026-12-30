import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    t:build()
    local kernel = path.join("build", "cross", "aarch64-unknown-none", "release", "kernel")
    t:require(os.isfile(kernel))
    local qemu = find_tool("qemu-system-aarch64", {check = "--version"})
    if qemu then
        local output = os.iorunv(qemu.program, {"-M", "virt", "-cpu", "cortex-a76", "-display", "none", "-serial", "stdio", "-kernel", kernel}, {timeout = 30000})
        t:are_equal(output:trim(), "hello kernel")
    end
end
