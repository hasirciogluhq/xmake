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
-- @file        proof.lua
--

-- imports
import("private.tools.xlang.builder")

-- prove the `@proof` functions of the target, and its functions with `ensures`
--
-- @param target    the xlang target
-- @param opt       {unwind = 32, conflicts = 50000, smt2dir = "build/smt2"}
-- @return          true or false, the output of xlc
--
function main(target, opt)
    opt = opt or {}
    local args = {"--verify", "--allow", "W0301"}
    local unwind = opt.unwind or target:values("xlang.verify.unwind")
    if unwind then
        table.join2(args, "--unwind", tostring(unwind))
    end
    local conflicts = opt.conflicts or target:values("xlang.verify.conflicts")
    if conflicts then
        table.join2(args, "--solver-conflicts", tostring(conflicts))
    end
    if opt.smt2dir then
        os.mkdir(opt.smt2dir)
        table.join2(args, "--emit=smt2", "-o", path.join(opt.smt2dir, target:name() .. ".smt2"))
    end
    local cmd = builder.command(target, {verify = true, args = args})
    vprint(os.args(table.join(cmd.program, cmd.argv)))

    -- the diagnostics are in stderr and the results in stdout
    local outfile, errfile = os.tmpfile(), os.tmpfile()
    local ok = os.execv(cmd.program, cmd.argv, {try = true, stdout = outfile, stderr = errfile})
    local output = (io.readfile(errfile) or "") .. (io.readfile(outfile) or "")
    os.tryrm(outfile)
    os.tryrm(errfile)
    return ok == 0, output:rtrim()
end
