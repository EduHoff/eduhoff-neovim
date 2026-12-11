local function is_buffer_cmp_enabled()
    if vim.b.cmp_buffer_enabled ~= nil then
        return vim.b.cmp_buffer_enabled
    end
    return #vim.lsp.get_clients({ bufnr = 0 }) == 0
end

return {
    {
        "williamboman/mason.nvim",
        cmd = "Mason",
        config = function()
            require("mason").setup()
        end,
    },
    {
        "williamboman/mason-lspconfig.nvim",
        event = { "BufReadPre", "BufNewFile" },
        dependencies = {
            "williamboman/mason.nvim",
            "neovim/nvim-lspconfig",
            "hrsh7th/cmp-nvim-lsp",
        },
        config = function()
            local languages = require("languages")
            local servers = {}
            for _, lang in ipairs(languages) do
                if lang.lsp then
                    table.insert(servers, lang.lsp)
                end
            end

            require("mason-lspconfig").setup({
                ensure_installed = servers,
            })
            vim.lsp.config("*", {
                capabilities = require("cmp_nvim_lsp").default_capabilities(),
            })

            for _, lang in ipairs(languages) do
                if lang.lsp and lang.lsp_settings then
                    vim.lsp.config(lang.lsp, {
                        settings = lang.lsp_settings,
                    })
                end
            end

            local warnings_hidden = false
            local saved_diag_config = nil
            local diag_fields = { "virtual_text", "virtual_lines", "signs", "underline" }

            vim.keymap.set("n", "<leader>dw", function()
                warnings_hidden = not warnings_hidden

                if warnings_hidden then
                    local current = vim.diagnostic.config()
                    saved_diag_config = {}
                    local restricted = {}
                    local only_errors = { min = vim.diagnostic.severity.ERROR }

                    for _, field in ipairs(diag_fields) do
                        local val = current[field]
                        if val ~= nil then
                            saved_diag_config[field] = vim.deepcopy(val)
                            if val == false then
                                restricted[field] = false
                            elseif type(val) == "table" then
                                restricted[field] = vim.tbl_extend("force", val, { severity = only_errors })
                            else
                                restricted[field] = { severity = only_errors }
                            end
                        end
                    end

                    vim.diagnostic.config(restricted)
                    vim.notify("Warnings hidden (errors only)", vim.log.levels.INFO)
                else
                    vim.diagnostic.config(saved_diag_config)
                    vim.notify("Warnings visible", vim.log.levels.INFO)
                end
            end, { desc = "Diagnostics: Toggle warnings" })
        end,
    },
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp",
            "hrsh7th/cmp-buffer",
        },
        keys = {
            {
                "<leader>bd",
                function()
                    local next_state = not is_buffer_cmp_enabled()
                    vim.b.cmp_buffer_enabled = next_state
                    vim.notify(
                        next_state and "Buffer completion enabled" or "Buffer completion disabled",
                        vim.log.levels.INFO
                    )
                end,
                desc = "Buffer: Toggle word completion",
            },
        },
        config = function()
            local cmp = require("cmp")
            cmp.setup({
                sources = {
                    { name = "nvim_lsp" },
                    {
                        name = "buffer",
                        option = {
                            get_bufnrs = function()
                                if not is_buffer_cmp_enabled() then
                                    return {}
                                end
                                return { vim.api.nvim_get_current_buf() }
                            end,
                        },
                    },
                },
                mapping = cmp.mapping.preset.insert({
                    ["<C-Space>"] = cmp.mapping.complete(),
                    ["<CR>"] = cmp.mapping.confirm({ select = true }),
                }),
            })
        end,
    },
}
