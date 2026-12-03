local PREFERRED_SCRIPTS = {
    "dev",
    "start",
    "serve",
    "android",
    "ios",
    "web",
    "build",
    "preview",
    "test",
    "lint",
}

local function detect_package_manager(root_dir, pkg)
    local lockfiles = {
        { files = { "bun.lock", "bun.lockb" }, pm = "bun" },
        { files = { "pnpm-lock.yaml" }, pm = "pnpm" },
        { files = { "yarn.lock" }, pm = "yarn" },
        { files = { "package-lock.json" }, pm = "npm" },
    }

    for _, entry in ipairs(lockfiles) do
        for _, f in ipairs(entry.files) do
            if vim.fn.filereadable(root_dir .. "/" .. f) == 1 then
                if vim.fn.executable(entry.pm) == 1 then
                    return entry.pm
                end
            end
        end
    end

    if pkg and type(pkg.packageManager) == "string" then
        local declared = pkg.packageManager:match("^(%a+)")
        if declared and vim.fn.executable(declared) == 1 then
            return declared
        end
    end

    for _, pm in ipairs({ "npm", "pnpm", "yarn", "bun" }) do
        if vim.fn.executable(pm) == 1 then
            return pm
        end
    end

    return nil
end

return {
    name = "JS/TS Project",
    priority = 20,
    markers = { "package.json" },
    filetypes = {
        "javascript",
        "javascriptreact",
        "typescript",
        "typescriptreact",
        "html",
        "css",
        "scss",
        "less",
    },
    get_actions = function(root_dir)
        local pkg_path = root_dir .. "/package.json"
        local ok_read, lines = pcall(vim.fn.readfile, pkg_path)
        if not ok_read then
            return {}
        end

        local ok_json, pkg = pcall(vim.json.decode, table.concat(lines, "\n"))
        if not ok_json or type(pkg) ~= "table" then
            vim.notify("Failed to parse package.json", vim.log.levels.ERROR)
            return {}
        end

        local pm = detect_package_manager(root_dir, pkg)
        if not pm then
            vim.notify("No JS package manager found (npm, pnpm, yarn, or bun).", vim.log.levels.ERROR)
            return {}
        end

        local actions = {}
        local scripts = type(pkg.scripts) == "table" and pkg.scripts or {}
        local added = {}

        local function add_script(name)
            if scripts[name] and not added[name] then
                added[name] = true
                table.insert(actions, {
                    label = string.format("%s run %s  (%s)", pm, name, tostring(scripts[name])),
                    cmd = string.format("%s run %s", pm, vim.fn.shellescape(name)),
                })
            end
        end

        for _, name in ipairs(PREFERRED_SCRIPTS) do
            add_script(name)
        end

        local rest = {}
        for name in pairs(scripts) do
            if not added[name] then
                table.insert(rest, name)
            end
        end
        table.sort(rest)
        for _, name in ipairs(rest) do
            add_script(name)
        end

        table.insert(actions, {
            label = pm .. " install",
            cmd = pm .. " install",
        })

        return actions
    end,
}
