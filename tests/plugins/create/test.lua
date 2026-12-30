import("lib.detect.find_tool")

function main ()
    os.tryrm("$(tmpdir)/test_create")
    os.exec("xmake create -P $(tmpdir)/test_create/test")
    os.exec("xmake -vD -P $(tmpdir)/test_create/test")
    os.exec("xmake create -l c++ -P $(tmpdir)/test_create/test_cpp")
    os.exec("xmake -vD -P $(tmpdir)/test_create/test_cpp")
    os.exec("xmake create -l c++ -t static -P $(tmpdir)/test_create/test_cpp2")
    os.exec("xmake -vD -P $(tmpdir)/test_create/test_cpp2")
    os.exec("xmake create -l c++ -t shared -P $(tmpdir)/test_create/test_cpp3")
    os.exec("xmake -vD -P $(tmpdir)/test_create/test_cpp3")
    if find_tool("xlc") then
        for _, template in ipairs({"console", "static", "shared", "driver"}) do
            os.exec("xmake create -l xlang -t " .. template .. " -P $(tmpdir)/test_create/test_xlang_" .. template)
            os.exec("xmake -vD -y -P $(tmpdir)/test_create/test_xlang_" .. template)
        end
    end
end
