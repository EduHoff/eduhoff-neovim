local languages = {}
local lang_dir = vim.fn.stdpath("config") .. "/lua/languages"

if vim.fn.isdirectory(lang_dir) == 1 then
    for _, file in ipairs(vim.fn.readdir(lang_dir)) do
        if file:match("%.lua$") and file ~= "init.lua" then
            local name = file:gsub("%.lua$", "")
            local ok, config = pcall(require, "languages." .. name)
            if ok and config then
                table.insert(languages, config)
            elseif not ok then
                vim.notify("Failed to load." .. name .. ":\n" .. config, vim.log.levels.ERROR)
            end
        end
    end
end

return languages
