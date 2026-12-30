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

-- get apis
function _get_apis()
    local apis = {values = {}, paths = {}}
    for _, scope in ipairs({"target", "option", "package", "toolchain"}) do
        for _, name in ipairs({"xcflags", "ldflags", "arflags", "shflags", "links", "syslinks", "frameworks", "defines", "undefines"}) do
            table.insert(apis.values, scope .. ".add_" .. name)
        end
        -- @note do not translate path, it's usually an absolute path or contains $ORIGIN/@loader_path
        table.insert(apis.values, scope .. ".add_rpathdirs")
        for _, name in ipairs({"linkdirs", "frameworkdirs"}) do
            table.insert(apis.paths, scope .. ".add_" .. name)
        end
    end
    return apis
end

-- the main entry
function main()
    return {apis = _get_apis()}
end
