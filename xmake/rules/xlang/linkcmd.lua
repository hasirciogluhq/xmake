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
-- @file        linkcmd.lua
--

-- imports
import("private.tools.xlang.builder")

-- the commands for the project generators, e.g. `xmake project -k ninja`
function main(target, batchcmds, opt)
    if target:is_object() or target:is_phony() then
        return
    end
    local cmd = builder.command(target)
    batchcmds:show_progress(opt.progress, "${color.build.target}linking.$(mode) %s", target:filename())
    batchcmds:mkdir(target:targetdir())
    batchcmds:vrunv(cmd.program, cmd.argv, {envs = cmd.envs})
    batchcmds:add_depfiles(cmd.inputs)
    for _, rootdir in ipairs(cmd.rootdirs) do
        batchcmds:add_depfiles(os.files(path.join(rootdir, "**.xl")))
    end
    batchcmds:set_depmtime(os.mtime(target:targetfile()))
    batchcmds:set_depcache(target:dependfile())
end
