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

-- define language
language("xlang")
    add_rules("xlang")
    set_sourcekinds {xc = ".xl"}
    set_sourceflags {xc = "xcflags"}
    set_targetkinds {binary = "xcld", static = "xcar", shared = "xcsh"}
    set_targetflags {binary = "ldflags", static = "arflags", shared = "shflags"}
    set_langkinds {xlang = "xc"}
    set_mixingkinds("xc", "cc", "cxx", "mm", "mxx", "as", "mrc")

    on_load("load")
    on_check_main("check_main")

    set_nameflags {
        object = {
            "target.symbols"
        ,   "target.warnings"
        ,   "target.optimize"
        ,   "target.vectorexts"
        ,   "target.defines"
        ,   "target.undefines"
        ,   "toolchain.defines"
        ,   "toolchain.undefines"
        }
    ,   binary = {
            "config.linkdirs"
        ,   "config.frameworkdirs"
        ,   "target.linkdirs"
        ,   "target.frameworkdirs"
        ,   "target.rpathdirs"
        ,   "toolchain.linkdirs"
        ,   "toolchain.frameworkdirs"
        ,   "toolchain.rpathdirs"
        ,   "config.links"
        ,   "target.links"
        ,   "toolchain.links"
        ,   "config.frameworks"
        ,   "target.frameworks"
        ,   "toolchain.frameworks"
        ,   "config.syslinks"
        ,   "target.syslinks"
        ,   "toolchain.syslinks"
        }
    ,   shared = {
            "config.linkdirs"
        ,   "config.frameworkdirs"
        ,   "target.linkdirs"
        ,   "target.frameworkdirs"
        ,   "target.rpathdirs"
        ,   "toolchain.linkdirs"
        ,   "toolchain.frameworkdirs"
        ,   "toolchain.rpathdirs"
        ,   "config.links"
        ,   "target.links"
        ,   "toolchain.links"
        ,   "config.frameworks"
        ,   "target.frameworks"
        ,   "toolchain.frameworks"
        ,   "config.syslinks"
        ,   "target.syslinks"
        ,   "toolchain.syslinks"
        }
    ,   static = {}
    }

    set_menu {
                config =
                {
                    {category = "Cross Compilation Configuration/Compiler Configuration"         }
                ,   {nil, "xc",         "kv", nil,          "The Xlang Compiler"                }

                ,   {category = "Cross Compilation Configuration/Linker Configuration"           }
                ,   {nil, "xcld",       "kv", nil,          "The Xlang Linker"                  }
                ,   {nil, "xcar",       "kv", nil,          "The Xlang Static Library Archiver" }
                ,   {nil, "xcsh",       "kv", nil,          "The Xlang Shared Library Linker"   }

                ,   {category = "Cross Compilation Configuration/Compiler Flags Configuration"   }
                ,   {nil, "xcflags",    "kv", nil,          "The Xlang Compiler Flags"          }
                }
            }
