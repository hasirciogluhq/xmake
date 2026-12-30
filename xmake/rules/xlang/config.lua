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
-- @file        config.lua
--

-- imports
import("core.project.project")
import("private.tools.xlang.builder")

-- get the xlang archives that a c/c++ target links
--
-- the archive of an xlang library holds the code of the xlang libraries that it imports, so these are not linked again
--
function _get_archives(target)
    local archives = {}
    local contained = {}
    for _, dep in ipairs(target:orderdeps()) do
        if dep:is_static() and builder.is_xlang(dep) then
            table.insert(archives, dep)
            for _, subdep in ipairs(builder.source_deps(dep)) do
                contained[subdep:name()] = subdep
            end
        end
    end
    return archives, contained
end

-- check the xlang libraries of the c/c++ targets
function _check_archives(target)
    if not (target:is_binary() or target:is_shared()) or builder.is_xlang(target) then
        return
    end
    local names = {}
    local archives, contained = _get_archives(target)
    for _, dep in ipairs(archives) do
        local name = dep:name()
        if contained[name] and not table.contains(table.wrap(target:get("deps")), name) then
            target:extraconf_set("deps", name, "links", false)
            for _, link in ipairs(dep:get("links", {interface = true})) do
                if link ~= dep:linkname() then
                    target:add("links", link)
                end
            end
        else
            table.insert(names, name)
        end
    end
    if #names > 1 then
        raise("target(%s): each xlang static library has its own copy of the standard library, so a c/c++ target links only one!\n" ..
            "please make one xlang library that imports the others, or use shared libraries: %s", target:name(), table.concat(names, ", "))
    end
end

-- does the program root export functions for c code?
function _has_exports(conf)
    for _, filepath in ipairs(os.files(path.join(conf.rootdir, "**.xl"))) do
        local content = io.readfile(filepath)
        if content and content:find("export%s*%(") then
            return true
        end
    end
end

-- add the c header of the exported functions
function _add_header(target, conf)
    local header = target:values("xlang.header")
    if header == false or conf.driver or conf.bare or conf.wasm or target:values("xlang.test") then
        return
    end
    if header == nil then
        local is_mixed = target:has_sourcekind("cc") or target:has_sourcekind("cxx") or target:has_sourcekind("mm") or target:has_sourcekind("mxx")
        if not (target:is_static() or target:is_shared() or is_mixed) or not _has_exports(conf) then
            return
        end
    end
    local headerdir = path.join(target:autogendir(), "rules", "xlang", "include")
    conf.headerfile = path.join(headerdir, type(header) == "string" and header or (target:name() .. ".h"))
    target:add("includedirs", headerdir, {public = true})
    if target:is_static() or target:is_shared() then
        target:add("headerfiles", conf.headerfile)
    end
end

function main(target)
    if target:is_phony() then
        return
    end
    local conf = builder.load(target)
    _add_header(target, conf)

    -- the c/c++ targets have no xlang rule, so we check them here
    if not _g.checked then
        _g.checked = true
        for _, item in ipairs(project.ordertargets()) do
            if item:is_enabled() then
                _check_archives(item)
            end
        end
    end
end
