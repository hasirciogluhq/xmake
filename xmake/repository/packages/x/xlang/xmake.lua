package("xlang")
    set_kind("toolchain")
    set_homepage("https://github.com/hasirciogluhq/xlang")
    set_description("The xlang compiler (xlc) and its standard library")
    set_license("Apache-2.0")

    -- one version is one tested pair of xlc and xl-std
    if is_host("windows") then
        add_urls("https://github.com/hasirciogluhq/xlc/releases/download/v$(version)/xlc_$(version)_windows_amd64.zip")
        add_versions("1.0.0-rc.37", "96eafc829b297a8dc35dd9c4a38935d9130df40bbe2ad3c769b2009adec9f3be")
    elseif is_host("macosx") then
        if os.arch() == "arm64" then
            add_urls("https://github.com/hasirciogluhq/xlc/releases/download/v$(version)/xlc_$(version)_darwin_arm64.tar.gz")
            add_versions("1.0.0-rc.37", "928da7141945f15df2eb4595c36b0e0b950772603eee45495da351e41e39fbbb")
        else
            add_urls("https://github.com/hasirciogluhq/xlc/releases/download/v$(version)/xlc_$(version)_darwin_amd64.tar.gz")
            add_versions("1.0.0-rc.37", "c74c449cc3b4025bed7ebc52c73ca17d7193fdf390ba8c593754834e2f166842")
        end
    elseif is_host("linux") then
        if os.arch() == "arm64" then
            add_urls("https://github.com/hasirciogluhq/xlc/releases/download/v$(version)/xlc_$(version)_linux_arm64.tar.gz")
            add_versions("1.0.0-rc.37", "83247b72a2fccceed62d45aafe69df30804c38d479aba387bb6b22812dfb22ec")
        else
            add_urls("https://github.com/hasirciogluhq/xlc/releases/download/v$(version)/xlc_$(version)_linux_amd64.tar.gz")
            add_versions("1.0.0-rc.37", "29b6b1a2fe0447d3a1e2962b6676cd4a9bea09137a945f913765205b2e5ede34")
        end
    end
    add_resources("1.0.0-rc.37", "std", "https://github.com/hasirciogluhq/xl-std/releases/download/v3.0.0/xl-std_3.0.0.tar.gz",
        "75bf29e8f75d717fb7fd57374a322945959723ea4385fc6c1909f8daa9e3e8f8")

    -- the layout is an xlang home, @see xmake/modules/private/tools/xlang/home.lua
    on_install("@windows|x64", "@macosx", "@linux|x86_64", "@linux|arm64", function (package)
        local tag = "v" .. package:version_str()
        local program = is_host("windows") and "xlc.exe" or "xlc"
        os.cp(program, path.join(package:installdir("xlc", tag), program))
        local indexfile = os.files(path.join(package:resourcedir("std"), "**", "index.xl"))
        table.sort(indexfile, function (a, b) return #a < #b end)
        os.cp(path.join(path.directory(assert(indexfile[1], "index.xl not found!")), "*"), package:installdir("std", tag))
        io.writefile(package:installdir() .. "/toolchain.toml", format("xlc = \"%s\"\nstd = \"%s\"\n", tag, tag))
        package:addenv("PATH", path.join("xlc", tag))
    end)

    on_test(function (package)
        os.vrun("xlc --version")
    end)
