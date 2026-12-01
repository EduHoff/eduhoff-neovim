local languages = require("languages")

local parsers = {}
for _, lang in ipairs(languages) do
    if lang.treesitter then
    for _, parser in ipairs(lang.treesitter) do
        table.insert(parsers, parser)
        end
    end
end

return {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
        local ts = require("nvim-treesitter")
        ts.setup()
        ts.install(parsers)

    vim.api.nvim_create_autocmd("FileType", {
        pattern = parsers,
        callback = function()
        vim.treesitter.start()
        end,
    })
    end,
}
