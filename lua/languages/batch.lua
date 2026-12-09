return {
    name = "batch",
    filetypes = { "dosbatch" },
    lsp = nil,
    treesitter = { "dosbatch" },
    runner = {
        run = function()
            local file = vim.fn.shellescape(vim.fn.expand("%:p"))
            if vim.fn.has("win32") == 1 then
                return "cmd.exe /k " .. file
            end
            vim.notify("Batch scripts (.bat) require Windows (cmd.exe).", vim.log.levels.WARN)
            return nil
        end,
    },
}
