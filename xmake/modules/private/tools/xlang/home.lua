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
-- @file        home.lua
--

-- get the home of the xlang tools, it is where `xl lc` and `xl std` install to
function dir()
    local homedir = os.getenv("XLANG_HOME")
    if homedir and #homedir > 0 then
        return homedir
    end
    local userdir = os.getenv(is_host("windows") and "USERPROFILE" or "HOME")
    return userdir and path.join(userdir, ".xlang")
end

-- get the active compiler and standard library of the given home
--
--   $XLANG_HOME/toolchain.toml       xlc = "<tag>", std = "<tag>"
--   $XLANG_HOME/xlc/<tag>/xlc        a compiler release
--   $XLANG_HOME/std/<tag>/index.xl   a release of the standard library
--
-- @return      {xlc = program, std = directory}, nil if there is no such home
--
function active(homedir)
    local configfile = homedir and path.join(homedir, "toolchain.toml")
    if not configfile or not os.isfile(configfile) then
        return
    end
    local tags = {}
    for _, line in ipairs(io.readfile(configfile):split("\n", {plain = true})) do
        local name, tag = line:match("^%s*(%w+)%s*=%s*\"([^\"]+)\"")
        if name then
            tags[name] = tag
        end
    end
    local result = {}
    if tags.xlc then
        local program = path.join(homedir, "xlc", tags.xlc, is_host("windows") and "xlc.exe" or "xlc")
        result.xlc = os.isfile(program) and program or nil
    end
    if tags.std then
        local stddir = path.join(homedir, "std", tags.std)
        result.std = os.isfile(path.join(stddir, "index.xl")) and stddir or nil
    end
    return result
end
