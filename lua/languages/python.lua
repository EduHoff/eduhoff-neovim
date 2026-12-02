return {
    name = "python",
    lsp = "pyright",
    treesitter = { "python" },
    dap = "python",
    runner = {
        run = function()
            return "python3 " .. vim.fn.shellescape(vim.fn.expand("%"))
        end,
        test_cursor = function()
            return "python3 -m pytest -k " .. vim.fn.expand("<cword>") .. " -s"
        end,
        test_file = function()
            return "python3 -m pytest " .. vim.fn.shellescape(vim.fn.expand("%")) .. " -s"
        end,
    },
    lsp_settings = {
        python = {
            analysis = {
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
                diagnosticMode = "workspace",
            },
        },
    },
}
