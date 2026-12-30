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
import("core.base.option")
import("core.base.task")
import("core.project.project")
import("private.tools.xlang.builder")
import("private.tools.xlang.proof")

-- the options
local options = {
    {nil, "unwind",    "kv", nil, "Set how often a loop or a recursion may run (default: 32)."},
    {nil, "conflicts", "kv", nil, "Set the effort of the solver for each condition (default: 50000)."},
    {nil, "smt2",      "kv", nil, "Write the conditions that the solver gives up as SMT-LIB2 files to this directory."},
    {nil, "targets",   "vs", nil, "Check the given targets.",
                                  "e.g.",
                                  "    - xmake check xlang.proof",
                                  "    - xmake check xlang.proof --unwind=64 [targets]"}
}

function main(argv)
    local args = option.parse(argv or {}, options, "Prove the @proof functions and the contracts of xlang code."
                                           , ""
                                           , "Usage: xmake check xlang.proof [options] [targets]")

    -- load the targets, and check the toolchains
    task.run("config", {}, {disable_dump = true})

    local targets = {}
    if args.targets then
        for _, name in ipairs(args.targets) do
            table.insert(targets, assert(project.target(name), "target(%s) not found!", name))
        end
    else
        for _, target in ipairs(project.ordertargets()) do
            if target:is_enabled() and target:is_default() and builder.is_xlang(target) then
                table.insert(targets, target)
            end
        end
    end

    local failed = {}
    for _, target in ipairs(targets) do
        if not builder.is_xlang(target) then
            raise("target(%s): it has no xlang code!", target:name())
        end
        cprint("proving ${bright}%s${clear} ..", target:name())
        local ok, output = proof(target, {unwind = args.unwind, conflicts = args.conflicts, smt2dir = args.smt2})
        if #output > 0 then
            print("%s", output)
        end
        if not ok then
            table.insert(failed, target:name())
        end
    end
    if #failed > 0 then
        raise("not every proof holds: %s", table.concat(failed, ", "))
    end
end
