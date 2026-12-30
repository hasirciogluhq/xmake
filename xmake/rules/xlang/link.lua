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
-- @file        link.lua
--

-- imports
import("utils.progress")
import("private.tools.xlang.builder")

-- compile the program and link it with the c/c++ objects
function main(target, opt)
    if target:is_object() or target:is_phony() then
        return
    end
    local cmd = builder.command(target)
    builder.run_changed(target, cmd, target:dependfile(), function ()
        progress.show(opt.progress, target:is_static() and "${color.build.target}archiving.$(mode) %s" or "${color.build.target}linking.$(mode) %s", target:filename())
        builder.run(cmd)
    end)
end
