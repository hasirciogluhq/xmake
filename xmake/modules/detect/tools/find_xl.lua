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
-- @file        find_xl.lua
--

-- imports
import("lib.detect.find_program")
import("lib.detect.find_programver")

-- the tool of the Xen hypervisor has the same name, but it has no `env` command
function _check(program)
    local help = os.iorunv(program, {"help"})
    assert(help and help:find("xlang", 1, true), "%s is not the xlang tool", program)
end

-- find xl
--
-- @param opt   the argument options, e.g. {version = true}
--
-- @return      program, version
--
-- @code
--
-- local xl = find_xl()
-- local xl, version = find_xl({version = true})
--
-- @endcode
--
function main(opt)
    opt = table.clone(opt or {})
    opt.check = opt.check or _check
    local program = find_program(opt.program or "xl", opt)
    local version
    if program and opt.version then
        version = find_programver(program, {command = "version", parse = function (output)
            return output:match("%d+%.%d+%.%d+[%w%.%-%+]*")
        end})
    end
    return program, version
end
