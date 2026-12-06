return {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
        signs = {
            add          = { text = "┃" },
            change       = { text = "┃" },
            delete       = { text = "_" },
            topdelete    = { text = "‾" },
            changedelete = { text = "~" },
            untracked    = { text = "┆" },
        },
        on_attach = function(bufnr)
            local gs = require("gitsigns")

            local function map(mode, lhs, rhs, desc)
                vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
            end

            map("n", "<leader>gt", function()
                local enabled = gs.toggle_signs()
                vim.notify(
                    enabled and "Git signs visible" or "Git signs hidden",
                    vim.log.levels.INFO
                )
            end, "Git: Toggle signs")

            map("n", "<leader>gp", gs.preview_hunk, "Git: Preview hunk")
            map("n", "<leader>gb", function()
                gs.blame_line({ full = true })
            end, "Git: Blame line")
            map("n", "]c", function()
                if vim.wo.diff then
                    vim.cmd.normal({ "]c", bang = true })
                else
                    gs.nav_hunk("next")
                end
            end, "Git: Next change")
            map("n", "[c", function()
                if vim.wo.diff then
                    vim.cmd.normal({ "[c", bang = true })
                else
                    gs.nav_hunk("prev")
                end
            end, "Git: Previous change")
        end,
    },
}
