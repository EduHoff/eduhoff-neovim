local function decode_deno_config(path)
    local ok_read, lines = pcall(vim.fn.readfile, path)
    if not ok_read then
        return nil
    end

    local cleaned = {}
    for _, line in ipairs(lines) do
        table.insert(cleaned, (line:gsub("^%s*//.*", "")))
    end

    local ok_json, data = pcall(vim.json.decode, table.concat(cleaned, "\n"))
    return ok_json and data or nil
end

return {
    name = "Deno",
    priority = 15,
    markers = { "deno.json", "deno.jsonc" },
    filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
    get_actions = function(root_dir)
        if vim.fn.executable("deno") ~= 1 then
            vim.notify("Deno is not installed.", vim.log.levels.ERROR)
            return {}
        end

        local config_path = nil
        for _, name in ipairs({ "deno.json", "deno.jsonc" }) do
            if vim.fn.filereadable(root_dir .. "/" .. name) == 1 then
                config_path = root_dir .. "/" .. name
                break
            end
        end

        local actions = {}
        local data = config_path and decode_deno_config(config_path) or nil

        if data and type(data.tasks) == "table" then
            local names = vim.tbl_keys(data.tasks)
            table.sort(names)
            for _, task in ipairs(names) do
                table.insert(actions, {
                    label = string.format("deno task %s  (%s)", task, tostring(data.tasks[task])),
                    cmd = "deno task " .. vim.fn.shellescape(task),
                })
            end
        end

        table.insert(actions, { label = "deno test", cmd = "deno test" })
        table.insert(actions, { label = "deno check", cmd = "deno check" })
        return actions
    end,
}
