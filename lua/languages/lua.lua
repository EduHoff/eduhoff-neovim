return {
    name = "lua",
    lsp = "lua_ls",
    treesitter = { "lua" },
    runner = {
        run = function()
            return "lua " .. vim.fn.shellescape(vim.fn.expand("%"))
        end,
    },
    lsp_settings = {
        Lua = {
            runtime = { version = "LuaJIT" },
            diagnostics = { globals = { "vim" } },
            workspace = {
                library = vim.api.nvim_get_runtime_file("", true),
                checkThirdParty = false,
            },
            telemetry = { enable = false },
        },
    },
}
