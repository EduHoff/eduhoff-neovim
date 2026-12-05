return {
    name = "bash",
    filetypes = { "sh", "bash" },
    lsp = "bashls",
    treesitter = { "bash" },
    runner = {
        run = function()
            return "bash " .. vim.fn.shellescape(vim.fn.expand("%:p"))
        end,
    },
}
