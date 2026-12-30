add_rules("mode.debug", "mode.release")

-- xmake f -p cross -a aarch64-unknown-none
-- qemu-system-aarch64 -M virt -cpu cortex-a76 -kernel build/cross/aarch64-unknown-none/release/kernel -display none -serial stdio
target("kernel")
    set_kind("binary")
    set_plat("cross")
    set_arch("aarch64-unknown-none")
    add_files("src/kernel.xl")
    add_ldflags("-Wl,--image-base=0x40080000")
