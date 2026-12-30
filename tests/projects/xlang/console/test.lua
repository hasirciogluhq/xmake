import("lib.detect.find_tool")

function test_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    t:build()
end

function test_incremental(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end

    local workdir = os.tmpfile() .. ".dir"
    local function write(name, content)
        io.writefile(path.join(workdir, name), content)
    end
    write("xmake.lua", [[
target("test")
    set_kind("binary")
    set_targetdir("out")
    add_files("src/main.xl")
]])
    write("src/main.xl", [[
from "std" import println
from "message" import text
from "../shared/label" import label

@entry
fn main() -> i32 {
    println("{} {}", text(), label())
    return 0
}
]])
    write("src/message.xl", "export fn text() -> str { return \"one\" }\n")
    write("shared/label.xl", "export fn label() -> str { return \"a\" }\n")

    local opt = {curdir = workdir}
    local targetfile = path.join(workdir, "out", is_host("windows") and "test.exe" or "test")
    local function check_output(expected)
        os.execv(os.programfile(), {"-y"}, opt)
        t:are_equal(os.iorunv(targetfile):trim(), expected)
    end
    check_output("one a")

    -- nothing changed
    local mtime = os.mtime(targetfile)
    os.sleep(1100)
    os.execv(os.programfile(), {"-y"}, opt)
    t:are_equal(os.mtime(targetfile), mtime)

    -- an imported module, twice in the same second
    write("src/message.xl", "export fn text() -> str { return \"two\" }\n")
    check_output("two a")
    write("src/message.xl", "export fn text() -> str { return \"six\" }\n")
    check_output("six a")

    -- a module outside of the directory of the root
    write("shared/label.xl", "export fn label() -> str { return \"b\" }\n")
    check_output("six b")

    -- a file that hides the module found before
    write("src/message/index.xl", "export fn text() -> str { return \"dir\" }\n")
    os.rm(path.join(workdir, "src", "message.xl"))
    check_output("dir b")

    -- a failed build does not count
    write("shared/label.xl", "export fn label( {\n")
    t:require_not(try {function () os.runv(os.programfile(), {"-y"}, opt) return true end})
    write("shared/label.xl", "export fn label() -> str { return \"b\" }\n")
    check_output("dir b")
    os.tryrm(workdir)
end

-- xlc builds for each of its targets on every host
function test_cross_build(t)
    if not find_tool("xlc") then
        return t:skip("xlc not found")
    end
    local targets = {
        {"linux", "x86_64"}, {"linux", "i386"}, {"linux", "arm64"}, {"linux", "armv7"},
        {"macosx", "x86_64"}, {"macosx", "arm64"},
        {"windows", "x64"}, {"windows", "x86"}, {"windows", "arm64"},
        {"wasm", "wasm32"}
    }
    local builddir = os.tmpfile() .. ".dir"
    for _, item in ipairs(targets) do
        local plat, arch = item[1], item[2]
        os.runv(os.programfile(), {"f", "-c", "-y", "-p", plat, "-a", arch, "-o", builddir})
        os.runv(os.programfile(), {"-y"})
        local filename = ({windows = "console.exe", wasm = "console.wasm"})[plat] or "console"
        t:require(os.isfile(path.join(builddir, plat, arch, "release", filename)))
    end
    os.tryrm(builddir)
end
