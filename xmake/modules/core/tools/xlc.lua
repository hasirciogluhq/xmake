--!A cross-platform build utility based on Lua
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
--
-- Copyright (C) 2015-present, Xmake Open Source Community.
--
-- @author      hasirciogluhq
-- @file        xlc.lua
--

-- imports
import("core.base.option")
import("utils.progress")

-- init it
function init(self)
end

-- only the source kind has compiler flags, the same functions are also called for the linker kinds
function _is_compiler(self)
    return self:kind() == "xc"
end

-- make the optimize flag
function nf_optimize(self, level)
    if _is_compiler(self) then
        local maps = {
            none        = "-O0"
        ,   fast        = "-O1"
        ,   faster      = "-O2"
        ,   fastest     = "-O3"
        ,   smallest    = "-O2" -- xlc has no size level
        ,   aggressive  = "-O3"
        }
        return maps[level]
    end
end

-- make the symbol flag
function nf_symbol(self, level)
    if _is_compiler(self) and level == "debug" then
        -- a WebAssembly module has no debug data, and xlc 1.0.0-rc.37 panics with `-g` for a target without an OS
        local arch = self:arch()
        if not self:is_plat("wasm") and not arch:startswith("wasm") and not arch:find("%-none") then
            return "-g"
        end
    end
end

-- make the warning flag
function nf_warning(self, level)
    local maps = {
        none       = "--allow-all"
    ,   everything = "--warn-all"
    ,   allextra   = "--warn-all"
    }
    return maps[level]
end

-- make the vector extension flag
function nf_vectorext(self, extension)
    if _is_compiler(self) and extension == "avx2" then
        return "--cpu=x86-64-v3"
    end
end

-- make the define flag
function nf_define(self, macro)
    return "-D" .. macro
end

-- make the undefine flag
function nf_undefine(self, macro)
    return "-U" .. macro
end

-- make the link flag, a library can be given by its file too
function nf_link(self, lib)
    if path.is_absolute(lib) or lib:find("[/\\]") then
        return "--link-arg=" .. lib
    end
    return "--link-arg=-l" .. lib
end

-- make the syslink flag
function nf_syslink(self, lib)
    return nf_link(self, lib)
end

-- make the linkdir flag
function nf_linkdir(self, dir)
    return "--link-arg=-L" .. path.translate(dir)
end

-- make the framework flag, xlc looks for `NAME.framework` when there is no library of this name
function nf_framework(self, framework)
    return "--link-arg=-l" .. framework
end

-- make the frameworkdir flag
function nf_frameworkdir(self, frameworkdir)
    return nf_linkdir(self, frameworkdir)
end

-- make the rpathdir flag
function nf_rpathdir(self, dir)
    if self:is_plat("windows") then
        return
    end
    dir = path.translate(dir)
    if self:is_plat("macosx") then
        dir = dir:gsub("%$ORIGIN", "@loader_path")
    else
        dir = dir:gsub("@[%w_]+", function (name)
            local maps = {["@loader_path"] = "$ORIGIN", ["@executable_path"] = "$ORIGIN"}
            return maps[name]
        end)
    end
    return "--link-arg=-Wl,-rpath," .. dir
end

-- xlc takes the flags of a linker as `--link-arg=<flag>`
--
-- e.g. add_ldflags("-Wl,--image-base=0x40080000"), add_ldflags("/stack:1048576")
--
function _translate_flags(flags)
    local results = {}
    for _, flag in ipairs(flags) do
        flag = tostring(flag)
        if flag:startswith("-L") or flag:startswith("-l") or flag:startswith("-Wl,") or flag:match("^/%a+$") or flag:match("^/%a+:") then
            flag = "--link-arg=" .. flag
        end
        table.insert(results, flag)
    end
    return results
end

-- make the arguments list, the first source file is the root of the program, object files and libraries follow it
function buildargv(self, inputfiles, targetkind, targetfile, flags)
    local emits = {binary = "exe", static = "static", shared = "shared", driver = "driver", object = "obj", header = "header"}
    local emit = assert(emits[targetkind], "xlc: unknown target kind(%s)!", targetkind)
    return self:program(), table.join(inputfiles, "--emit=" .. emit, _translate_flags(flags), "-o", targetfile)
end

-- show warnings
function _show_warnings(output)
    local lines = output:rtrim():split("\n", {plain = true, strict = true})
    if #lines > 64 and not option.get("diagnosis") then
        lines = table.slice(lines, 1, 64)
        table.insert(lines, "...")
    end
    progress.show_output("%s", table.concat(lines, "\n"))
end

-- run xlc, and show the warnings of a run that succeeded
function run(self, argv, opt)
    opt = opt or {}
    local _, errdata = os.iorunv(self:program(), argv, {envs = opt.envs or self:runenvs()})
    if errdata and #errdata:trim() > 0 and opt.warnings ~= false then
        _show_warnings(errdata)
    end
end

-- build the target file, this is also how a program is linked
function build(self, inputfiles, targetkind, targetfile, flags, opt)
    os.mkdir(path.directory(targetfile))
    local _, argv = buildargv(self, inputfiles, targetkind, targetfile, flags)
    run(self, argv, opt)
end

-- the link interface of a tool, the root file is one of the inputs
function linkargv(self, inputfiles, targetkind, targetfile, flags)
    return buildargv(self, inputfiles, targetkind, targetfile, flags)
end

-- link the target file
function link(self, inputfiles, targetkind, targetfile, flags, opt)
    build(self, inputfiles, targetkind, targetfile, flags, opt)
end

-- make the compile arguments list
function compargv(self, sourcefile, objectfile, flags)
    return buildargv(self, table.wrap(sourcefile), "object", objectfile, flags)
end

-- compile the source file to an object file
function compile(self, sourcefile, objectfile, dependinfo, flags)
    build(self, table.wrap(sourcefile), "object", objectfile, flags)
end
