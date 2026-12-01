local languages = require("languages")

local servers = {}
for _, lang in ipairs(languages) do
    if lang.lsp then
        table.insert(servers, lang.lsp)
    end
end

return {
    {
        "williamboman/mason.nvim",
        config = function()
        require("mason").setup()
        end,
    },
    {
        "williamboman/mason-lspconfig.nvim",
        dependencies = { "neovim/nvim-lspconfig" },
        config = function()
            require("mason-lspconfig").setup({
                ensure_installed = servers,
            })
            vim.lsp.config('*', {
                capabilities = require('cmp_nvim_lsp').default_capabilities(),
            })

            for _, lang in ipairs(languages) do
                if lang.lsp and lang.lsp_settings then
                    vim.lsp.config(lang.lsp, {
                        settings = lang.lsp_settings,
                    })
                end
            end
        end,
    },
    {
        "hrsh7th/nvim-cmp",
        dependencies = { "hrsh7th/cmp-nvim-lsp" },
        config = function()
            local cmp = require("cmp")
            cmp.setup({
                sources = { { name = "nvim_lsp" } },
                mapping = cmp.mapping.preset.insert({
                    ['<C-Space>'] = cmp.mapping.complete(),
                    ['<CR>'] = cmp.mapping.confirm({ select = true }),
                }),
            })
        end,
    },
}
