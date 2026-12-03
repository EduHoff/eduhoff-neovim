return {
    name = "Meson",
    priority = 25,
    markers = { "meson.build" },
    filetypes = { "c", "cpp" },
    get_actions = function(root_dir)
        local actions = {
            { label = "meson: Setup build", cmd = "meson setup build" },
            { label = "meson: Compile", cmd = "meson compile -C build" },
        }

        local meson_file = root_dir .. "/meson.build"
        if vim.fn.filereadable(meson_file) == 1 then
            for _, line in ipairs(vim.fn.readfile(meson_file)) do
                local target = line:match("executable%s*%(['\"]([%w_%-]+)['\"]")
                if target then
                    table.insert(actions, {
                        label = "meson: Compile & Run -> " .. target,
                        cmd = string.format("meson compile -C build && ./build/%s", target),
                    })
                end
            end
        end

        table.insert(actions, { label = "meson: Test", cmd = "meson test -C build" })
        return actions
    end,
}
