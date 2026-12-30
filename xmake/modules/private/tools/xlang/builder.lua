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
-- @file        builder.lua
--

-- imports
import("core.base.option")
import("core.tool.compiler")
import("core.tool.linker")
import("core.project.depend")
import("core.tools.xlc", {alias = "xlc_tool"})
import("core.tools.xlc.has_flags")
import("core.tools.xlc.target_triple")
import("private.tools.xlang.home")
import("private.tools.xlang.project", {alias = "xlang_project"})
import("private.tools.xlang.sources", {alias = "xlang_sources"})

-- has this target xlang code?
function is_xlang(target)
    local sourcebatches = target:sourcebatches()
    return sourcebatches and sourcebatches["xlang.build"] ~= nil
end

-- has this target c++ code?
function _is_cxx(target)
    return target:has_sourcekind("cxx") or target:has_sourcekind("mxx")
end

-- get the xlang libraries that are compiled together with this target, they come before the ones they depend on
--
-- xlc compiles a program from its sources, and each output has its own copy of the standard library. So the archive of an
-- xlang library is only for c and c++ programs, an xlang target imports the source.
--
function source_deps(target)
    local deps = {}
    for _, dep in ipairs(target:orderdeps()) do
        if (dep:is_static() or dep:is_object()) and is_xlang(dep) then
            table.insert(deps, dep)
        end
    end
    return deps
end

-- get the target file kind for xlc
function _outputkind(target)
    if target:data("xlang.driver") then
        return "driver"
    elseif target:is_object() then
        return "object"
    end
    return target:kind()
end

-- select the program root
function _rootfile(target)
    local sourcefiles = target:sourcebatches()["xlang.build"].sourcefiles

    -- set_values("xlang.root", "src/app.xl")
    local root = target:values("xlang.root")
    if root then
        local rootfile = path.is_absolute(root) and root or path.join(target:scriptdir(), root)
        if not os.isfile(rootfile) then
            raise("target(%s): xlang.root(%s) not found!", target:name(), root)
        end
        return path.relative(rootfile, os.projectdir())
    end

    -- add_files("src/app.xl", {root = true})
    local candidates = {}
    for _, sourcefile in ipairs(sourcefiles) do
        local fileconfig = target:fileconfig(sourcefile)
        if fileconfig and fileconfig.root then
            table.insert(candidates, sourcefile)
        end
    end
    if #candidates == 1 then
        return candidates[1]
    elseif #candidates == 0 then
        for _, sourcefile in ipairs(sourcefiles) do
            if not sourcefile:endswith(".test.xl") then
                table.insert(candidates, sourcefile)
            end
        end
        if #candidates == 0 then
            candidates = sourcefiles
        end
        if #candidates == 1 then
            return candidates[1]
        end

        -- main.xl of a program, index.xl of a library
        local rootname = target:is_binary() and "main.xl" or "index.xl"
        local named = {}
        for _, sourcefile in ipairs(candidates) do
            if path.filename(sourcefile) == rootname then
                table.insert(named, sourcefile)
            end
        end
        if #named == 1 then
            return named[1]
        end
        candidates = #named > 0 and named or candidates
    end
    raise("target(%s): cannot select the root of the xlang program from these files, please set one with `set_values(\"xlang.root\", ...)`:\n  %s",
        target:name(), table.concat(candidates, "\n  "))
end

-- get the xlang configuration of the target
function load(target)
    local conf = target:data("xlang.conf")
    if conf then
        return conf
    end

    if not is_xlang(target) then
        raise("target(%s): it has no xlang source files!", target:name())
    end

    -- check the platform
    local triple = target_triple(target:plat(), target:arch())
    if not triple then
        raise("target(%s): xlc has no target for %s/%s!", target:name(), target:plat(), target:arch())
    end
    conf = {triple = triple, kind = _outputkind(target)}
    conf.bare = triple:find("%-none") ~= nil
    conf.wasm = triple:startswith("wasm32")
    conf.driver = conf.kind == "driver"
    if (conf.bare or conf.wasm) and not target:is_binary() and not target:is_object() then
        raise("target(%s): xlc only builds programs for %s, not %s libraries!", target:name(), triple, target:kind())
    end

    -- check the toolchain
    local toolchain_inst
    for _, inst in ipairs(target:toolchains()) do
        if inst:name() == "xlang" then
            toolchain_inst = inst
        end
    end
    conf.program = target:tool("xc")
    if not conf.program and target:get("toolchains") and not toolchain_inst then
        raise("target(%s): its toolchains have no xlang compiler, please add it: set_toolchains(\"%s\", \"xlang\")!",
            target:name(), table.concat(table.wrap(target:get("toolchains")), "\", \""))
    end
    if not conf.program then
        raise("target(%s): the xlang compiler was not found, please install it with `xl lc install` or use `add_requires(\"xlang\")`, `set_toolchains(\"@xlang\")`!", target:name())
    end

    -- the program root and its project
    conf.rootfile = _rootfile(target)
    conf.rootdir = path.directory(conf.rootfile)
    local projectinfo = xlang_project.load(conf.rootfile)
    if projectinfo then
        -- the project names its compiler, unless the user has given one
        local source = toolchain_inst and toolchain_inst:config("xlc_source")
        if projectinfo.xlc and (source == "home" or source == "path") then
            conf.program = projectinfo.xlc
        end
        conf.project = projectinfo
    end

    -- the standard library
    if not conf.bare and not conf.driver then
        local std = target:values("xlang.std")
        local stdenv = os.getenv("XLANG_STD")
        if std == nil and stdenv and #stdenv > 0 then
            std = stdenv
        end
        if std == nil then
            local source = toolchain_inst and toolchain_inst:config("xlc_source")
            std = toolchain_inst and toolchain_inst:config("std")
            if projectinfo and projectinfo.std and source ~= "sdk" then
                std = projectinfo.std
            end
            if not std then
                raise("target(%s): the xlang standard library was not found, please install it with `xl std install` or set `XLANG_STD`!", target:name())
            end
        end
        if std then
            if not path.is_absolute(std) then
                std = path.join(target:scriptdir(), std)
            end
            if not os.isfile(path.join(std, "index.xl")) then
                raise("target(%s): no xlang standard library in %s!", target:name(), std)
            end
            conf.std = std
        end
    end
    target:data_set("xlang.conf", conf)
    return conf
end

-- make a test program of the copy of a target
--
-- @param target    the copy
-- @param origin    the target
-- @param opt       {rootfile = "test/net.test.xl", inline = true}, a program root of its own, and whether it runs the `@test` functions
--
function init_test(target, origin, opt)
    opt = opt or {inline = true}
    local conf = origin:data("xlang.conf")
    target:data_set("xlang.conf", nil)
    target:set("kind", "binary")
    target:set("basename", target:name())
    target:add("files") -- the copy has its own object files
    if opt.inline then
        target:values_set("xlang.test", true)
    end
    if opt.rootfile then
        target:values_set("xlang.root", path.absolute(opt.rootfile, os.projectdir()))
    end
    -- the c code includes the header by the name of the target
    target:values_set("xlang.header", conf and conf.headerfile and path.filename(conf.headerfile) or false)
end

-- get the name that other xlang targets import this library with
function modulename(target)
    return target:values("xlang.modulename") or target:name()
end

-- add the packages of the xlang project
function _add_project(state, target, conf)
    for _, item in ipairs(conf.project and conf.project.modules) do
        _add_module(state, target, item.name, item.dir, {edition = item.edition})
    end
end

-- is this module root there already? it must have the same directory then
function _check_module(state, target, name, dir)
    local known = state.modules[name]
    if known and known ~= dir then
        raise("target(%s): the xlang module %s has two directories!\n  %s\n  %s", target:name(), name, known, dir)
    end
    return known ~= nil
end

-- add a module root, `import "NAME"` resolves to DIR/index.xl
function _add_module(state, target, name, dir, opt)
    dir = path.absolute(dir)
    if _check_module(state, target, name, dir) then
        return
    end
    state.modules[name] = dir
    table.join2(state.args, "-M", name .. "=" .. dir)
    if type(opt.edition) == "string" and #opt.edition > 0 then
        table.join2(state.args, "--edition", name .. "=" .. opt.edition)
    end
    if opt.own then
        table.insert(state.own, name)
    end
end

-- add what the source of an xlang library needs, it is compiled with the flags of this target
function _add_depflags(state, target, dep)
    local flags = compiler.load("xc", {target = dep}):compflags({target = dep})
    for _, root in ipairs(_module_roots(flags)) do
        _add_module(state, target, root.name, root.dir, {})
    end
    local defines = {}
    for _, flag in ipairs(state.args) do
        local name = tostring(flag):match("^%-[DU]([^=]+)")
        if name then
            defines[name] = true
        end
    end
    for _, flag in ipairs(flags) do
        local name = tostring(flag):match("^%-D([^=]+)")
        if name and not defines[name] then
            table.insert(state.args, flag)
        end
    end
end

-- get the optimization level
function _optimize_level(flags)
    local level = 0
    for _, flag in ipairs(flags) do
        level = tonumber(tostring(flag):match("^%-O(%d)$")) or level
    end
    return level
end

-- get the arguments for the xlang code of this target
--
-- @return      {args = {}, modules = {name = dir}}
--
function compargs(target)
    local conf = load(target)
    local compinst = compiler.load("xc", {target = target})
    local state = {args = {}, modules = {}, own = {}}

    -- the flags of the target, a module root can be in them too
    table.join2(state.args, compinst:compflags({target = target}))
    if conf.project then
        table.join2(state.args, conf.project.flags)
    end
    for _, root in ipairs(_module_roots(state.args)) do
        _check_module(state, target, root.name, root.dir)
        state.modules[root.name] = root.dir
    end

    -- the standard library
    if conf.std then
        _add_module(state, target, "std", conf.std, {})
        table.join2(state.args, "--import", "std", "-DfeatureDefaultAllocator=true")
    end

    -- the edition
    local edition = target:values("xlang.edition") or (conf.project and conf.project.edition)
    if type(edition) == "string" and #edition > 0 then
        table.join2(state.args, "--edition", edition)
    end

    -- the packages and the xlang libraries
    _add_project(state, target, conf)
    for _, dep in ipairs(source_deps(target)) do
        local depconf = load(dep)
        if path.filename(depconf.rootfile) ~= "index.xl" then
            raise("target(%s): the xlang library %s is imported from its directory, so its root must be index.xl, not %s!",
                target:name(), dep:name(), depconf.rootfile)
        end
        _add_module(state, target, modulename(dep), depconf.rootdir, {own = true, edition = dep:values("xlang.edition") or (depconf.project and depconf.project.edition)})
        _add_project(state, target, depconf)
        _add_depflags(state, target, dep)
    end

    -- the pass plugins, NAME=PATH
    for _, plugin in ipairs(target:values("xlang.plugins")) do
        local name, filepath = plugin:match("^([^=]+)=(.+)$")
        if not name then
            raise("target(%s): invalid xlang.plugins(%s), it must be NAME=PATH!", target:name(), plugin)
        end
        if not has_flags({"--plugin"}, {program = conf.program}) then
            raise("target(%s): this xlc has no pass plugins (--plugin), xlang.plugins(%s) needs a newer one!\n  %s", target:name(), plugin, conf.program)
        end
        if not path.is_absolute(filepath) then
            filepath = path.join(target:scriptdir(), filepath)
        end
        table.join2(state.args, "--plugin", name .. "=" .. path.absolute(filepath))
    end
    return state
end

-- get the c runtime that xlc links
function _crt(target, conf, foreign)
    if conf.driver or conf.bare or conf.wasm then
        return
    end
    local crt = target:values("xlang.crt")
    if crt then
        return crt
    end
    if target:is_plat("windows") then
        -- xlc has no c runtime for a shared library of windows x86
        if target:is_shared() and conf.triple:startswith("i686") then
            return
        end
        if foreign.objects or foreign.links or target:is_static() then
            local runtimes = target:get("runtimes")
            local static = false
            for _, runtime in ipairs(runtimes) do
                static = static or runtime:startswith("MT")
            end
            local mode = static and "static" or "dynamic"
            if target:is_static() or conf.sysroot or foreign.envs.LIB then
                return mode
            end
            return "ucrt"
        end
    elseif target:is_plat("macosx") then
        return foreign.cxx and "dynamic" or nil
    elseif foreign.objects or foreign.links then
        return "dynamic"
    end
end

-- get the directory with the crt and sdk libraries for a windows program
function _sysroot(target)
    if not target:is_plat("windows") then
        return
    end
    local sysroot = target:values("xlang.sysroot")
    if sysroot then
        return sysroot
    end
    if not is_host("windows") then
        -- the libraries of `xl sysroot install`
        local homedir = home.dir()
        local dir = homedir and path.join(homedir, "sysroot", "windows")
        if dir and os.isdir(path.join(dir, target:data("xlang.driver") and "sdk/lib/km" or "crt/lib")) then
            return dir
        end
    end
end

-- get the environments of xlc
function _runenvs(target)
    local envs = {}
    for _, inst in ipairs(target:toolchains()) do
        if target:is_plat("windows") then
            local runenvs = inst:runenvs()
            if runenvs and runenvs.LIB then
                envs.LIB = runenvs.LIB
            end
        elseif target:is_plat("macosx") then
            local sysroot = inst:config("xcode_sysroot")
            if sysroot and os.isdir(sysroot) then
                envs.SDKROOT = sysroot
            end
        end
    end
    return envs
end

-- get the link arguments for the policies of the c/c++ objects that the driver of the c++ compiler handles in a c++ target
function _policy_linkargs(target, deps)
    local targets = {target}
    for _, dep in ipairs(deps) do
        table.insert(targets, dep)
    end
    local args = {}
    local sanitizers = {address = "asan", thread = "tsan", leak = "lsan", undefined = "ubsan", memory = false}
    for _, item in ipairs(targets) do
        if #item:objectfiles() > 0 then
            if item:policy("build.optimization.lto") then
                raise("target(%s): xlc cannot link the c/c++ objects of target(%s) with policy(build.optimization.lto), please disable it for this target!",
                    target:name(), item:name())
            end
            for name, lib in table.orderpairs(sanitizers) do
                if item:policy("build.sanitizer." .. name) then
                    -- the shared runtime of gcc, it must be the first library
                    local program, toolname = item:tool(item:has_sourcekind("cxx") and "cxx" or "cc")
                    local libfile
                    if lib and target:is_plat("linux") and (toolname == "gcc" or toolname == "gxx") then
                        libfile = os.iorunv(program, {"-print-file-name=lib" .. lib .. ".so"}):trim()
                    end
                    if not libfile or not os.isfile(libfile) then
                        raise("target(%s): xlc cannot link the c/c++ objects of target(%s) with policy(build.sanitizer.%s) of this c++ compiler, please disable it for this target!",
                            target:name(), item:name(), name)
                    end
                    table.join2(args, "--link-arg=-L" .. path.directory(libfile), "--link-arg=-l" .. lib)
                end
            end
        end
    end
    return table.unique(args)
end

-- get the inputs and arguments to link this target
function linkargs(target, moduledirs)
    local conf = load(target)
    local kind = conf.kind
    local foreign = {envs = _runenvs(target)}
    conf.sysroot = _sysroot(target)

    -- the c/c++ objects of this target and of the xlang libraries that are compiled with it
    local inputs = table.clone(target:objectfiles())
    local deps = source_deps(target)
    local skiplinks = {}
    foreign.cxx = _is_cxx(target)
    foreign.imports = {}
    for _, dep in ipairs(target:orderdeps()) do
        if (dep:is_static() or dep:is_object()) and _is_cxx(dep) then
            foreign.cxx = true
        end
    end
    for _, dep in ipairs(deps) do
        local objectfiles = dep:is_object() and {} or dep:objectfiles()
        if #objectfiles > 0 or #dep:objectfiles() > 0 then
            table.insert(foreign.imports, modulename(dep))
        end
        for _, objectfile in ipairs(objectfiles) do
            if not table.contains(inputs, objectfile) then
                table.insert(inputs, objectfile)
            end
        end
        if dep:is_static() then
            skiplinks["--link-arg=-l" .. dep:linkname()] = true
        end
    end
    foreign.objects = #inputs > 0
    if foreign.objects and conf.wasm then
        raise("target(%s): xlc links no c/c++ objects into a WebAssembly module!", target:name())
    end
    -- the files that say what a system library exports, else the ones of the kernel package
    if conf.driver then
        local deffiles = target:data("xlang.deffiles")
        if not deffiles and not conf.sysroot then
            deffiles = {}
            for _, dir in ipairs(moduledirs) do
                table.join2(deffiles, os.files(path.join(dir, "*.def")), os.files(path.join(dir, "def", "*.def")))
            end
            table.sort(deffiles)
        end
        table.join2(inputs, deffiles)
    end

    -- the linker flags
    local args = {}
    if kind ~= "static" and kind ~= "object" then
        local linkkind = target:is_shared() and "shared" or "binary"
        local linkinst = linker.load(linkkind, {"xc"}, {target = target})
        for _, flag in ipairs(table.join(_policy_linkargs(target, deps), linkinst:linkflags({target = target}))) do
            -- the sanitizer policies force `-fsanitize=` for the c++ linker, _policy_linkargs() has the libraries
            if not skiplinks[flag] and not tostring(flag):startswith("-fsanitize=") then
                foreign.links = foreign.links or tostring(flag):find("^%-%-link%-arg=%-l") ~= nil or tostring(flag):startswith("-l")
                table.insert(args, flag)
            end
        end
    end

    -- the c and c++ runtime
    local crt = _crt(target, conf, foreign)
    if crt then
        table.insert(args, "--crt=" .. crt)
    end
    if conf.sysroot and (conf.driver or crt == "static" or crt == "dynamic") and kind ~= "static" then
        table.insert(args, "--sysroot=" .. conf.sysroot)
    end
    if foreign.cxx and crt == "dynamic" and target:is_plat("linux", "cross") and kind ~= "static" then
        table.insert(args, target:has_runtime("c++_shared", "c++_static") and "--link-arg=-lc++" or "--link-arg=-lstdc++")
    end

    -- the c code can call the exported functions of a library that the xlang code does not import
    for _, name in ipairs(foreign.imports) do
        table.join2(args, "--import", name)
    end

    -- a `declare fn` that a c object or a library defines is no mistake
    if foreign.objects or foreign.links then
        table.join2(args, "--allow", "W0301")
    end
    return {inputs = inputs, args = args, envs = foreign.envs}
end

-- get the arguments that change the speed of xlc, not its output
function _speedargs(target, state)
    local conf = load(target)
    local args = {}
    local jobs = tonumber(option.get("jobs"))
    if jobs and jobs ~= os.default_njob() then
        table.insert(args, "-j" .. jobs)
    end
    if not conf.bare and not conf.wasm and not conf.driver and conf.kind ~= "object" and _optimize_level(state.args) < 2 then
        table.insert(args, "--incremental")
        table.insert(args, "--cache-dir=" .. cachedir(target))
        local homedir = home.dir()
        if homedir and os.isdir(homedir) then
            table.insert(args, "--shared-cache-dir=" .. path.join(homedir, "cache", "xlc"))
        end
        for _, name in ipairs(state.own) do
            table.join2(args, "--own-root", name)
        end
    end
    return args
end

-- get the cache directory of the modules of this target
function cachedir(target)
    return path.join(target:autogendir(), "rules", "xlang", "cache")
end

-- get the command that makes the given output of the target
--
-- @param opt   {kind = "header", outputfile = "...", args = {}, nolink = true, verify = true}
-- @return      {program, argv, envs, outputfile, inputs, digest = function () end}
--
function command(target, opt)
    opt = opt or {}
    local conf = load(target)
    local kind = opt.kind or conf.kind
    local outputfile = opt.outputfile or target:targetfile()
    local state = compargs(target)
    local link = (opt.nolink or opt.verify) and {inputs = {}, args = {}, envs = {}} or linkargs(target, (table.values(state.modules)))
    if target:values("xlang.test") and not opt.nolink and not opt.verify then
        table.insert(state.args, "--test")
    end
    local flags = table.join(state.args, link.args, opt.args)
    if opt.verify then
        return {program = conf.program, argv = table.join(conf.rootfile, flags)}
    end
    local _, argv = xlc_tool.buildargv({program = function () return conf.program end}, table.join(conf.rootfile, link.inputs), kind, outputfile, flags)
    local rootdirs = table.join(conf.rootdir, (table.values(state.modules)))
    table.sort(rootdirs)
    return {
        program = conf.program,
        argv = argv,
        speedargs = opt.nolink and {} or _speedargs(target, state),
        envs = link.envs,
        outputfile = outputfile,
        inputs = link.inputs,
        rootdirs = table.unique(rootdirs),
        files = _argfiles(target, argv)
    }
end

-- get the module roots in the flags, e.g. add_xcflags("-M shapes=src/shapes")
function _module_roots(argv)
    local roots = {}
    for idx, arg in ipairs(argv) do
        local value
        if arg == "-M" or arg == "--module-root" then
            value = argv[idx + 1]
        else
            value = arg:match("^%-M(.+)$") or arg:match("^%-%-module%-root=(.+)$")
        end
        if value then
            local name, dir = value:match("^([^=]+)=(.+)$")
            if name then
                table.insert(roots, {name = name, dir = path.absolute(dir)})
            end
        end
    end
    return roots
end

-- get the files that the arguments name, and the archives of the libraries
function _argfiles(target, argv)
    local files = {}
    for idx, arg in ipairs(argv) do
        if argv[idx - 1] ~= "-o" then
            for _, value in ipairs({arg, arg:match("=(.+)$"), arg:match("=[^=]*=(.+)$"), arg:match(":(.+)$")}) do
                if #value < 1024 and os.isfile(value) then
                    table.insert(files, value)
                end
            end
        end
    end
    for _, dep in ipairs(target:orderdeps()) do
        if dep:is_static() and not is_xlang(dep) then
            table.insert(files, dep:targetfile())
        end
    end
    table.join2(files, target:data("linkdepfiles"))
    files = table.unique(files)
    table.sort(files)
    return files
end

-- get the values that decide whether the output is still right
function depvalues(cmd)
    local envs = {}
    for _, name in ipairs(table.orderkeys(cmd.envs)) do
        table.insert(envs, name .. "=" .. cmd.envs[name])
    end
    return {cmd.program, tostring(os.mtime(cmd.program)), os.args(cmd.argv), os.args(envs),
            xlang_sources.digest(cmd.rootdirs), xlang_sources.digest_files(cmd.files)}
end

-- run the command
function run(cmd, opt)
    os.mkdir(path.directory(cmd.outputfile))
    local argv = table.join(cmd.argv, cmd.speedargs)
    if option.get("verbose") then
        print(os.args(table.join(cmd.program, argv)))
    end
    if not option.get("dry-run") then
        xlc_tool.run({program = function () return cmd.program end, runenvs = function () end}, argv, table.join({envs = table.empty(cmd.envs) and nil or cmd.envs}, opt))
    end
end

-- run the command if a source, a flag or an input changed since the last time
function run_changed(target, cmd, dependfile, callback)
    -- it has a `./` in it for a target file at the top of the build directory, and the directory cannot be created then
    dependfile = path.normalize(dependfile)
    local dryrun = option.get("dry-run")
    depend.on_changed(function ()
        -- a failed run can leave a broken output, so the state before it does not count any more
        if not dryrun then
            os.tryrm(dependfile)
        end
        callback(cmd)
    end, {dependfile = dependfile,
          files = {},
          values = depvalues(cmd),
          changed = target:is_rebuilt() or not os.isfile(cmd.outputfile),
          dryrun = dryrun})
end

-- get the command for the project generators, they do not run the link script of the rule
--
-- @param outputdir     the directory of the generated file, the command runs there
-- @return              {command = "...", files = {...}}
--
function generator_command(target, outputdir)
    local cmd = command(target)
    local files = table.join(cmd.inputs, cmd.files)
    local conf = load(target)
    for _, rootdir in ipairs(cmd.rootdirs) do
        if rootdir ~= conf.std then
            table.join2(files, os.files(path.join(rootdir, "**.xl")))
        end
    end
    local curdir = path.relative(os.projectdir(), outputdir)
    local line = os.args(table.join(cmd.program, cmd.argv))
    if curdir ~= "." then
        line = "cd " .. os.args(curdir) .. " && " .. line
    end
    return {command = line, files = table.unique(files)}
end
