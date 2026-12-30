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
-- @file        load.lua
--

-- imports
import("core.tools.xlc.target_triple")

-- set the extension of the program
function main(target)
    if target:is_binary() and not target:get("extension") and not target:get("filename") then
        local triple = target_triple(target:plat(), target:arch())
        if triple and triple:startswith("wasm32") then
            target:set("extension", ".wasm")
        elseif triple and triple:find("%-none") then
            target:set("extension", "")
        end
    end
end
