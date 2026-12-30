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
-- @file        sources.lua
--

-- imports
import("core.project.config")

-- is the path the given directory or below it?
function _is_below(filepath, dir)
    return filepath == dir or filepath:startswith(dir .. path.sep())
end

-- does the listing of the given directory have this path? it leaves out hidden directories and the build directory
function _is_listed(filepath, rootdir)
    if not _is_below(filepath, rootdir) then
        return false
    end
    if filepath:sub(#rootdir + 1):find("[/\\]%.") then
        return false
    end
    local builddir = path.absolute(config.builddir())
    return _is_below(rootdir, builddir) or not _is_below(filepath, builddir)
end

-- is the path in the listing of one of the given directories?
function _is_covered(filepath, roots)
    for _, rootdir in ipairs(roots) do
        if _is_listed(filepath, rootdir) then
            return true
        end
    end
end

-- get all xlang sources below the given directory
function _list(rootdir)
    local files = {}
    for _, filepath in ipairs(os.files(path.join(rootdir, "**.xl"))) do
        if _is_listed(filepath, rootdir) then
            table.insert(files, filepath)
        end
    end
    -- the history of the memory layouts, xlc reads it next to the program root
    local layoutfile = path.join(rootdir, "xl.layout")
    if os.isfile(layoutfile) then
        table.insert(files, layoutfile)
    end
    table.sort(files)
    return files
end

-- find the directories of the imports that leave the tree, e.g. from "../shared/text" import trim
function _find_outside(filepath, content, roots)
    local results
    if content:find("../", 1, true) then
        for spec in content:gmatch("\"([^\"\n]*%.%./[^\"\n]*)\"") do
            for _, basedir in ipairs(table.join(path.directory(filepath), roots)) do
                local modulepath = path.normalize(path.join(basedir, spec))
                if os.isfile(modulepath .. ".xl") or os.isfile(path.join(modulepath, "index.xl")) then
                    local dir = os.isdir(modulepath) and modulepath or path.directory(modulepath)
                    if not _is_covered(dir, roots) then
                        results = results or {}
                        table.insert(results, dir)
                    end
                end
            end
        end
    end
    return results
end

-- get the digest of all sources that a compile can read
--
-- xlc does not tell which files it read. The digest covers the names and the content of every xlang source below the
-- directory of the program root and below each module root, and the directories that an import reaches with `../`. So an
-- added, removed or changed module always counts, also one that shadows a module found before. An edit of a file that the
-- program does not import counts too.
--
-- @param rootdirs  the directories
--
function digest(rootdirs)
    local roots = {}
    for _, rootdir in ipairs(rootdirs) do
        rootdir = path.normalize(path.absolute(rootdir))
        if not _is_covered(rootdir, roots) then
            table.insert(roots, rootdir)
        end
    end
    local digests = {}
    local idx = 1
    while idx <= #roots do
        local rootdir = roots[idx]
        for _, filepath in ipairs(_list(rootdir)) do
            local content = io.readfile(filepath, {encoding = "binary"}) or ""
            table.insert(digests, filepath)
            table.insert(digests, hash.strhash128(content))
            table.join2(roots, _find_outside(filepath, content, roots))
        end
        idx = idx + 1
    end
    return hash.strhash128(table.concat(digests, "\n"))
end

-- get the digest of the given files
function digest_files(files)
    local digests = {}
    for _, filepath in ipairs(files) do
        table.insert(digests, filepath)
        table.insert(digests, os.isfile(filepath) and hash.xxhash128(filepath) or "")
    end
    return hash.strhash128(table.concat(digests, "\n"))
end
