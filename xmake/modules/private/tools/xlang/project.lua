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
-- @file        project.lua
--

-- imports
import("core.base.json")
import("core.base.option")
import("lib.detect.find_tool")

-- find the xlang.toml that the program root belongs to
function manifest(rootfile)
    local dir = path.directory(path.absolute(rootfile))
    while dir and #dir > 0 do
        local filepath = path.join(dir, "xlang.toml")
        if os.isfile(filepath) then
            return filepath
        end
        local parent = path.directory(dir)
        if parent == dir then
            break
        end
        dir = parent
    end
end

-- read the edition of the manifest, and whether it has dependencies
function _read_manifest(manifestfile)
    local edition, has_deps, section
    for _, line in ipairs(io.readfile(manifestfile):split("\n", {plain = true})) do
        line = line:trim()
        local name = line:match("^%[+%s*([%w%-_%.]+)")
        if name then
            section = name
        elseif #line > 0 and not line:startswith("#") then
            if section == "package" then
                edition = edition or line:match("^edition%s*=%s*\"([^\"]+)\"")
            elseif section and section:find("dependencies", 1, true) then
                has_deps = true
            end
        end
    end
    return {edition = edition, has_deps = has_deps}
end

-- ask `xl` how it builds this program root
function _env(xl, rootfile)
    local output = os.iorunv(xl, {"env", "--json", path.absolute(rootfile)})
    return json.decode(output)
end

-- load what the xlang.toml above the program root says
--
-- @return      nil without an xlang.toml, else {edition =, modules = {{name =, dir =, edition =}}, flags = {}, xlc =, std =}
--
function load(rootfile)
    local manifestfile = manifest(rootfile)
    if not manifestfile then
        return
    end
    local cachekey = path.absolute(rootfile)
    _g.projects = _g.projects or {}
    local result = _g.projects[cachekey]
    if result then
        return result
    end

    local xl = find_tool("xl")
    if xl then
        local env = _env(xl.program, rootfile)
        if env.missing and #env.missing > 0 then
            local names = {}
            for _, item in ipairs(env.missing) do
                table.insert(names, tostring(item))
            end
            cprint("${bright color.warning}note: ${clear}the packages of %s are not installed:", path.relative(manifestfile))
            for _, name in ipairs(names) do
                print("  -> %s", name)
            end
            if not utils.confirm({default = true, description = "run `xl pkg install`"}) then
                raise("the packages of %s are not installed, please run `xl pkg install`!", manifestfile)
            end
            os.vrunv(xl.program, {"pkg", "install"}, {curdir = path.directory(manifestfile)})
            env = _env(xl.program, rootfile)
        end
        if type(env.problem) == "string" then
            raise("%s: %s", manifestfile, env.problem)
        end
        result = {manifest = manifestfile, edition = env.edition, modules = env.modules or {}, flags = env.flags or {}, xlc = env.xlc, std = env.std}
    else
        local info = _read_manifest(manifestfile)
        if info.has_deps then
            raise("xl is needed to find the packages of %s, @see https://github.com/hasirciogluhq/xlang", manifestfile)
        end
        result = {manifest = manifestfile, edition = info.edition, modules = {}, flags = {}}
    end
    _g.projects[cachekey] = result
    return result
end
