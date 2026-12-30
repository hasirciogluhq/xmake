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
-- @file        install_package.lua
--

-- imports
import("core.base.json")
import("lib.detect.find_tool")

-- get the reference of the dependency, e.g. "v1.2.0", { branch = "main" }
function _get_reference(opt)
    local configs = opt.configs or {}
    for _, kind in ipairs({"branch", "tag", "rev"}) do
        if configs[kind] then
            return string.format("{ %s = \"%s\" }", kind, configs[kind])
        end
    end
    local version = opt.require_version
    if not version or version == "latest" then
        return "\"latest\""
    end
    return "\"" .. (version:match("^%d") and "v" .. version or version) .. "\""
end

-- install package
--
-- the sources stay in the package store of xl, and we only save where they are
--
-- e.g.
-- add_requires("xl::github.com/user/repo")
-- add_requires("xl::github.com/user/repo v1.2.0")
-- add_requires("xl::github.com/user/repo", {configs = {branch = "main"}})
--
-- @param name  the package name, e.g. github.com/user/repo
-- @param opt   the options, e.g. {verbose = true, require_version = "v1.2.0", installdir = , cachedir = }
--
function main(name, opt)
    opt = opt or {}
    local xl = find_tool("xl")
    if not xl then
        raise("xl not found!")
    end

    -- generate a project with this dependency
    local sourcedir = path.join(opt.cachedir, "source")
    os.tryrm(sourcedir)
    io.writefile(path.join(sourcedir, "xlang.toml"), string.format([[
[package]
name = "xmake-package"
root = "src"

[dependencies]
"%s" = %s
]], name, _get_reference(opt)))
    local rootfile = path.join(sourcedir, "src", "main.xl")
    io.writefile(rootfile, "")

    -- download it, with the packages that it needs
    os.vrunv(xl.program, {"pkg", "install"}, {curdir = sourcedir})

    -- save the module roots
    local env = json.decode(os.iorunv(xl.program, {"env", "--json", path.absolute(rootfile)}))
    if type(env.problem) == "string" then
        raise(env.problem)
    end
    local modules = {}
    for _, item in ipairs(env.modules) do
        table.insert(modules, {name = item.name, dir = item.dir, edition = item.edition})
    end
    io.save(path.join(opt.installdir, "modules.txt"), {modules = modules, flags = env.flags})
end
