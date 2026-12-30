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
-- @file        find_package.lua
--

-- find package from the package store of xl
--
-- @param name  the package name, e.g. github.com/user/repo
-- @param opt   the options, e.g. {verbose = true, require_version = "v1.2.0", installdir = }
--
function main(name, opt)
    opt = opt or {}
    local modulesfile = opt.installdir and path.join(opt.installdir, "modules.txt")
    if not modulesfile or not os.isfile(modulesfile) then
        return
    end
    local info = io.load(modulesfile)
    local xcflags = {}
    local found = false
    for _, item in ipairs(info.modules) do
        -- the store can be cleaned with `xl pkg clean`
        if not os.isdir(item.dir) then
            return
        end
        found = found or item.name == name
        table.insert(xcflags, "--module-root=" .. item.name .. "=" .. item.dir)
        if type(item.edition) == "string" and #item.edition > 0 then
            table.insert(xcflags, "--edition=" .. item.name .. "=" .. item.edition)
        end
    end
    if found then
        table.join2(xcflags, info.flags)
        return {xcflags = xcflags, version = opt.require_version}
    end
end
