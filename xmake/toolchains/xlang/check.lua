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
-- @file        check.lua
--

-- imports
import("core.project.config")
import("lib.detect.find_tool")
import("private.tools.xlang.home")

-- find xlc by its given path or name
function _find_xlc(program, opt)
    local xlc = find_tool("xlc", table.join({program = program, version = true, force = true}, opt))
    if xlc and xlc.program then
        return xlc
    end
end

-- find xlc and the standard library in the xlang homes, e.g. a toolchain package or `xmake f --sdk=DIR`
function _find_in_homes(homes)
    for _, homedir in ipairs(homes) do
        local active = home.active(homedir)
        if active and active.xlc then
            local xlc = _find_xlc(active.xlc)
            if xlc then
                return xlc, active.std
            end
        end
    end
end

-- check the xlang toolchain
--
-- @note it is an automatic candidate of the platforms, so it only returns nothing if there is no compiler
--
function main(toolchain)

    -- the compiler that the user names comes first
    local given = config.get("xc") or os.getenv("XLC")
    local xlc, std, source
    if given and #given > 0 then
        xlc = _find_xlc((given:gsub("^xlc@", "")))
        source = "given"
        if not xlc then
            wprint("xlc(%s) not found or is not the xlang compiler!", given)
            return
        end
    end

    -- the toolchain package and the sdk directory
    if not xlc then
        local homes = {}
        for _, package in ipairs(toolchain:packages()) do
            table.insert(homes, package:installdir())
        end
        local sdkdir = toolchain:sdkdir()
        if sdkdir then
            table.insert(homes, sdkdir)
        end
        xlc, std = _find_in_homes(homes)
        source = "sdk"
    end

    -- the active compiler of `xl lc` and the program directories
    local homedir = home.dir()
    if not xlc then
        xlc, std = _find_in_homes({homedir})
        source = "home"
    end
    if not xlc then
        xlc = _find_xlc("xlc")
        source = "path"
    end
    if not xlc then
        return
    end

    -- a compiler that is in an xlang home has its standard library there, e.g. `xrepo env -b xlang`
    if not std and source ~= "home" and path.is_absolute(xlc.program) then
        std = (home.active(path.directory(path.directory(path.directory(xlc.program)))) or {}).std
    end

    -- the standard library
    local stdenv = os.getenv("XLANG_STD")
    if stdenv and #stdenv > 0 then
        std = stdenv
    elseif not std then
        std = (home.active(homedir) or {}).std
    end

    toolchain:config_set("xlc", xlc.program)
    toolchain:config_set("xlc_version", xlc.version)
    toolchain:config_set("xlc_source", source)
    toolchain:config_set("std", std)
    cprint("checking for xlang compiler ... ${color.success}%s${clear} (%s)", xlc.version or "", xlc.program)
    return true
end
