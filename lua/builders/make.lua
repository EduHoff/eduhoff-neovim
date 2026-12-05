local NON_BUILD_TARGETS = {
    clean = true,
    distclean = true,
    mrproper = true,
    install = true,
    uninstall = true,
    help = true,
}

return {
    name = "GNU Make",
    priority = 20,
    markers = { "Makefile", "makefile", "GNUmakefile" },
    filetypes = { "c", "cpp", "asm", "gas", "nasm", "vmasm" },
    get_actions = function(root_dir)
        local makefile = nil
        for _, name in ipairs({ "Makefile", "makefile", "GNUmakefile" }) do
            if vim.fn.filereadable(root_dir .. "/" .. name) == 1 then
                makefile = root_dir .. "/" .. name
                break
            end
        end

        local targets = {}
        local makefile_handles_db = false
        local has_clean = false

        if makefile then
            local seen = {}
            for _, line in ipairs(vim.fn.readfile(makefile)) do
                if line:find("compile_commands.json", 1, true) then
                    makefile_handles_db = true
                end

                if not line:match("^%s*#") and not line:match("^[%w_%-]+%s*[:+?]?=") then
                    local target = line:match("^([%w%._%-]+)%s*:")
                    if target and not target:match("^%.") and not seen[target] then
                        seen[target] = true
                        table.insert(targets, target)
                        if target == "clean" then
                            has_clean = true
                        end
                    end
                end
            end
        end

        local is_c_cpp = vim.bo.filetype == "c" or vim.bo.filetype == "cpp"
        local has_bear = is_c_cpp and vim.fn.executable("bear") == 1
        local compiledb_path = root_dir .. "/compile_commands.json"
        local has_valid_db = vim.fn.getfsize(compiledb_path) > 2
        local should_auto_bear = has_bear and not makefile_handles_db and not has_valid_db

        local default_cmd = should_auto_bear and "bear -- make" or "make"
        local default_label = should_auto_bear and "make (default + bear)" or "make (default)"

        local actions = {
            { label = default_label, cmd = default_cmd },
        }

        for _, target in ipairs(targets) do
            local use_bear = should_auto_bear and not NON_BUILD_TARGETS[target]
            local cmd = use_bear and ("bear -- make " .. target) or ("make " .. target)
            local label = use_bear and ("make " .. target .. " (+ bear)") or ("make " .. target)

            table.insert(actions, {
                label = label,
                cmd = cmd,
            })
        end

        if has_bear and not makefile_handles_db and has_valid_db then
            local regen_cmd = has_clean and "make clean && bear -- make" or "bear -- make"
            table.insert(actions, {
                label = "bear: Regenerate compile_commands.json",
                cmd = regen_cmd,
            })
        end

        return actions
    end,
}
