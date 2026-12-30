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
-- @file        find_xlc.lua
--

-- imports
import("lib.detect.find_program")
import("lib.detect.find_programver")
import("private.tools.xlang.home")

-- the program of IBM XL C has the same name, but it does not print a bare version
function _check(program)
    local version = os.iorunv(program, {"--version"})
    assert(version and version:trim():match("^%d+%.%d+%.%d+[%w%.%-%+]*$"), "%s is not the xlang compiler", program)
end

-- find xlc
--
-- @param opt   the argument options, e.g. {version = true}
--
-- @return      program, version
--
-- @code
--
-- local xlc = find_xlc()
-- local xlc, version = find_xlc({version = true})
--
-- @endcode
--
function main(opt)
    opt = table.clone(opt or {})
    opt.check = opt.check or _check
    local program = opt.program
    if not program then
        -- the active compiler of `xl lc` comes before the one in $PATH
        local active = home.active(home.dir())
        program = active and active.xlc or "xlc"
    end
    program = find_program(program, opt)
    local version
    if program and opt.version then
        version = find_programver(program, {command = "--version", parse = function (output)
            return output:match("%d+%.%d+%.%d+[%w%.%-%+]*")
        end})
    end
    return program, version
end
