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
-- @file        xmake.lua
--

-- define rule: xlang.driver
--
-- a windows kernel-mode driver, xlc builds NAME.sys on every host
--
-- @code
-- target("hello")
--     add_rules("xlang.driver")
--     add_files("src/hello.xl")
-- @endcode
--
rule("xlang.driver")
    set_extensions(".def")
    on_load(function (target)
        if target:kind() ~= "binary" then
            target:set("kind", "binary")
        end

        -- a driver is always for windows, so it needs no `xmake f -p windows` on another host
        if not target:is_plat("windows") then
            target:set("plat", "windows")
            target:set("arch", target:is_arch("arm64.*", "aarch64") and "arm64" or "x64")
        elseif not target:is_arch("x64", "x86_64", "arm64") then
            raise("target(%s): xlc builds drivers for x64 and arm64, not for %s!", target:name(), target:arch())
        end
        if not target:get("extension") and not target:get("filename") then
            target:set("extension", ".sys")
        end
        target:data_set("xlang.driver", true)

        -- the rules of the kernel for the c objects
        target:add("cxflags", "/kernel", {tools = {"cl", "clang_cl"}, force = true})
        if target:values("xlang.driver.integritycheck") then
            target:add("ldflags", "--integrity-check", {force = true})
        end
    end)

    -- the lists of what the system libraries export
    on_config(function (target)
        local sourcebatch = target:sourcebatches()["xlang.driver"]
        if sourcebatch then
            target:data_set("xlang.deffiles", sourcebatch.sourcefiles)
        end
    end)
    on_build_files(function (target, sourcebatch, opt) end)
