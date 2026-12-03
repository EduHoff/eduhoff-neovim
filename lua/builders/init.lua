local builders = {}
local builder_dir = vim.fn.stdpath("config") .. "/lua/builders"

if vim.fn.isdirectory(builder_dir) == 1 then
    for _, file in ipairs(vim.fn.readdir(builder_dir)) do
        if file:match("%.lua$") and file ~= "init.lua" then
            local ok, config = pcall(dofile, builder_dir .. "/" .. file)
            if ok and config then
                table.insert(builders, config)
            end
        end
    end
end

table.sort(builders, function(a, b)
    return (a.priority or 100) < (b.priority or 100)
end)

return builders
