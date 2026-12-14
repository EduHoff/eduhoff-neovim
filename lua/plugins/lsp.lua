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
            local errors_hidden = false
            local saved_diag_config = nil
            local diag_fields = { "virtual_text", "virtual_lines", "signs", "underline" }

            local function apply_diagnostic_filters()
                if not saved_diag_config then
                    local current = vim.diagnostic.config()
                    saved_diag_config = {}
                    for _, field in ipairs(diag_fields) do
                        if current[field] ~= nil then
                            saved_diag_config[field] = vim.deepcopy(current[field])
                        end
                    end
                end

                if not warnings_hidden and not errors_hidden then
                    vim.diagnostic.config(vim.deepcopy(saved_diag_config))
                    saved_diag_config = nil
                    return
                end

                local severity_filter = nil
                if warnings_hidden and not errors_hidden then
                    severity_filter = { min = vim.diagnostic.severity.ERROR }
                elseif not warnings_hidden and errors_hidden then
                    severity_filter = { max = vim.diagnostic.severity.WARN }
                end

                local restricted = {}
                for _, field in ipairs(diag_fields) do
                    local val = saved_diag_config[field]
                    if val ~= nil then
                        if val == false or (warnings_hidden and errors_hidden) then
                            restricted[field] = false
                        elseif type(val) == "table" then
                            restricted[field] = vim.tbl_extend("force", vim.deepcopy(val), { severity = severity_filter })
                        else
                            restricted[field] = { severity = severity_filter }
                        end
                    end
                end

                vim.diagnostic.config(restricted)
            end

            vim.keymap.set("n", "<leader>dw", function()
                warnings_hidden = not warnings_hidden
                apply_diagnostic_filters()

                local msg
                if warnings_hidden then
                    msg = errors_hidden and "Warnings hidden (all diagnostics hidden)" or "Warnings hidden (errors only)"
                else
                    msg = errors_hidden and "Warnings visible (errors still hidden)" or "Warnings visible"
                end
                vim.notify(msg, vim.log.levels.INFO)
            end, { desc = "Diagnostics: Toggle warnings" })

            vim.keymap.set("n", "<leader>de", function()
                errors_hidden = not errors_hidden
                apply_diagnostic_filters()

                local msg
                if errors_hidden then
                    msg = warnings_hidden and "Errors hidden (all diagnostics hidden)" or "Errors hidden"
                else
                    msg = warnings_hidden and "Errors visible (warnings still hidden)" or "Errors visible"
                end
                vim.notify(msg, vim.log.levels.INFO)
            end, { desc = "Diagnostics: Toggle errors" })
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
