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
-- @file        has_flags.lua
--

-- imports
import("core.cache.detectcache")

-- the arguments of the linker that xlc has, `xlc --link-arg=<arg>`
--
-- xlc checks the `/options` of link.exe itself and names the one it does not know.
--
function _is_linkarg(flag)
    return flag:startswith("-L")
        or flag:startswith("-l")
        or flag:startswith("-Wl,-rpath,")
        or flag:startswith("-Wl,--image-base=")
        or flag:startswith("-Wl,-Tdata=")
        or flag:startswith("/")
end

-- get the options that `xlc --help` lists
function _get_options(opt)
    local cachekey = "core.tools.xlc.has_flags"
    local flagskey = opt.program .. "_" .. (opt.programver or "") .. "_" .. (os.mtime(opt.program) or "")
    local options = detectcache:get2(cachekey, flagskey)
    if not options then
        options = {}
        local help = try {function () return os.iorunv(opt.program, {"--help"}) end}
        for _, line in ipairs((help or ""):split("\n", {plain = true})) do
            -- e.g. "  -o, --output TEXT          Output file", "      --log[=PATH]           Write a JSON record"
            local head = line:match("^%s+(%-.*)")
            if head then
                for name in (" " .. head:split("  ", {plain = true})[1]):gmatch("%s(%-%-?[%a][%w%-]*)") do
                    options[name] = true
                end
            end
        end
        detectcache:set2(cachekey, flagskey, options)
    end
    return options
end

-- has the given flags?
--
-- an option exists if the help of this xlc lists it, a version says less because a compiler from a checkout has the version
-- of the last release.
--
function main(flags, opt)
    local flag = flags[1]
    if _is_linkarg(flag) then
        return true
    end
    local options = _get_options(opt)
    if flag:startswith("--") then
        return options[flag:split("=", {plain = true})[1]] or false
    end
    -- short options can have the value attached, e.g. -O3, -DNAME=1
    return options[flag:sub(1, 2)] or false
end
