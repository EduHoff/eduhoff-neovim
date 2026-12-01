local languages = {}
local lang_dir = vim.fn.stdpath("config") .. "/lua/languages"

for _, file in ipairs(vim.fn.readdir(lang_dir)) do
    if file:match("%.lua$") and file ~= "init.lua" then
        local name = file:gsub("%.lua$", "")
        local ok, config = pcall(dofile, lang_dir .. "/" .. file)
        if ok and config then
            table.insert(languages, config)
        end
    end
end

return languages
