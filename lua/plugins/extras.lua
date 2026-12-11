return {
{
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            preset = "modern",
            expand = 0,
            layout = {
                spacing = 4,
            },
            triggers = {
                { "<leader>", mode = { "n", "v" } },
            },
            spec = {
                { "<leader>b", group = "Buffer" },
                { "<leader>d", group = "Diagnostics" },
                { "<leader>D", group = "Debug" },
                { "<leader>f", group = "Find" },
                { "<leader>g", group = "Git" },
                { "<leader>s", group = "SQL" },
                { "<leader>t", group = "Run / Test / Terminal" },
            },
        },
    },
    {
        "windwp/nvim-autopairs",
        event = "InsertEnter",
        config = function()
        local npairs = require("nvim-autopairs")
        local Rule = require("nvim-autopairs.rule")
        local cond = require("nvim-autopairs.conds")

        npairs.setup({})

        npairs.get_rules("'")[1].not_filetypes = { "lisp" }

        npairs.add_rule(
            Rule("<", ">")
            :with_pair(cond.before_regex("[%w:]"))
            :with_pair(cond.not_after_regex("%w"))
            :with_move(function(opts)
            return opts.char == ">"
            end)
        )
        end,
    },
    {
        "windwp/nvim-ts-autotag",
        event = { "BufReadPre", "BufNewFile" },
        opts = {
            opts = {
                enable_close = true,
                enable_rename = true,
                enable_close_on_slash = false,
            },
            aliases = {
                ["htmlangular"] = "html",
            },
        },
    },
}
