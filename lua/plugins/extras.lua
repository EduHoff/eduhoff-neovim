return {
    {
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            expand = 5,
            triggers = {
                { "<leader>", mode = { "n", "v" } },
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
}
