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

-- define toolchain
toolchain("xlang")
    set_homepage("https://github.com/hasirciogluhq/xlang")
    set_description("Xlang Programming Language Compiler")

    on_check("check")
    on_load(function (toolchain)
        import("core.tools.xlc.target_triple")

        local xlc = "xlc@" .. (toolchain:config("xlc") or "xlc")
        for _, toolkind in ipairs({"xc", "xcld", "xcsh", "xcar"}) do
            toolchain:set("toolset", toolkind, xlc)
        end

        -- without a triple xlc has no such target, rule("xlang") reports it if a target really needs it
        local triple = target_triple(toolchain:plat(), toolchain:arch())
        if triple then
            toolchain:add("xcflags", "--target=" .. triple)
        end
    end)
