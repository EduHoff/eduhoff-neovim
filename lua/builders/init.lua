local builders = {}
local builder_dir = vim.fn.stdpath("config") .. "/lua/builders"

if vim.fn.isdirectory(builder_dir) == 1 then
    for _, file in ipairs(vim.fn.readdir(builder_dir)) do
        if file:match("%.lua$") and file ~= "init.lua" then
            local name = file:gsub("%.lua$", "")
            local ok, config = pcall(require, "builders." .. name)
            if ok and config then
                table.insert(builders, config)
            elseif not ok then
                vim.notify("Failed to load builders." .. name .. ":\n" .. config, vim.log.levels.ERROR)
            end
        end
    end
end

table.sort(builders, function(a, b)
    return (a.priority or 100) < (b.priority or 100)
end)

return builders
