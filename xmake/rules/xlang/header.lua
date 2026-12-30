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
-- @file        header.lua
--

-- imports
import("utils.progress")
import("private.tools.xlang.builder")

-- write the c header of the exported functions, before any c/c++ source is compiled
function main(target, opt)
    local headerfile = not target:is_phony() and builder.load(target).headerfile
    if not headerfile then
        return
    end
    local tmpfile = headerfile .. ".tmp"
    local cmd = builder.command(target, {kind = "header", outputfile = tmpfile, nolink = true})
    cmd.outputfile = headerfile
    builder.run_changed(target, cmd, target:dependfile(headerfile), function ()
        progress.show(opt.progress, "${color.build.object}generating.xlang.header %s", path.filename(headerfile))
        cmd.outputfile = tmpfile
        builder.run(cmd, {warnings = false})
        cmd.outputfile = headerfile
        if os.isfile(tmpfile) then
            if not os.isfile(headerfile) or io.readfile(tmpfile) ~= io.readfile(headerfile) then
                os.cp(tmpfile, headerfile)
            end
            os.rm(tmpfile)
        end
    end)
end
