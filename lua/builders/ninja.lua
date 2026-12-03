return {
    name = "Ninja",
    priority = 30,
    markers = { "build.ninja" },
    filetypes = { "c", "cpp" },
    get_actions = function(root_dir)
        local actions = {
            { label = "ninja (default)", cmd = "ninja" },
        }

        local ninja_file = root_dir .. "/build.ninja"
        if vim.fn.filereadable(ninja_file) == 1 then
            local seen = {}
            for _, line in ipairs(vim.fn.readfile(ninja_file)) do
                local target = line:match("^build%s+([%w%._%-]+)%s*:")
                if target and not seen[target] then
                    seen[target] = true
                    table.insert(actions, {
                        label = "ninja " .. target,
                        cmd = "ninja " .. target,
                    })
                end
            end
        end

        table.insert(actions, { label = "ninja -t clean", cmd = "ninja -t clean" })
        return actions
    end,
}
