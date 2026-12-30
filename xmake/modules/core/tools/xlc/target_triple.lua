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
-- @file        target_triple.lua
--

-- the targets of xlc, @see https://github.com/hasirciogluhq/xlc#targets
function _targets()
    return {
        linux = {
            x86_64  = "x86_64-unknown-linux-gnu",
            i386    = "i686-unknown-linux-gnu",
            i686    = "i686-unknown-linux-gnu",
            arm64   = "aarch64-unknown-linux-gnu",
            aarch64 = "aarch64-unknown-linux-gnu",
            arm     = "armv7-unknown-linux-gnueabihf",
            armv7   = "armv7-unknown-linux-gnueabihf"
        },
        macosx = {
            x86_64  = "x86_64-apple-darwin",
            arm64   = "aarch64-apple-darwin",
            aarch64 = "aarch64-apple-darwin"
        },
        windows = {
            x64     = "x86_64-pc-windows-msvc",
            x86_64  = "x86_64-pc-windows-msvc",
            x86     = "i686-pc-windows-msvc",
            i386    = "i686-pc-windows-msvc",
            arm64   = "aarch64-pc-windows-msvc"
        },
        wasm = {
            wasm32  = "wasm32-wasip1"
        }
    }
end

-- get the target triple of xlc
--
-- @param plat      the platform, e.g. linux, macosx, windows, wasm, cross
-- @param arch      the architecture, or a target triple
--
-- @return          the triple, nil if xlc has no such target
--
-- @code
-- target_triple("windows", "x64")                  -- x86_64-pc-windows-msvc
-- target_triple("cross", "aarch64-unknown-none")   -- aarch64-unknown-none
-- @endcode
--
function main(plat, arch)
    if arch and arch:match("^[%w_%.]+%-[%w_%.]+%-[%w_%.%-]+$") then
        return arch
    end
    return (_targets()[plat] or {})[arch]
end
