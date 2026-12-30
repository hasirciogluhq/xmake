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
-- @file        xmake.lua
--

-- define rule: xlang.build
--
-- xlc compiles a whole program from its root file and links it, so there are no object files of xlang sources
rule("xlang.build")
    set_sourcekinds("xc", {objectfiles = false})
    on_load("load")
    on_config("config")
    on_prepare("header")
    on_link("link")
    on_linkcmd("linkcmd")
    after_clean("clean")

-- define rule: xlang
rule("xlang")
    add_deps("xlang.build")
    add_deps("utils.inherit.links", "utils.merge.object", "utils.merge.archive")
