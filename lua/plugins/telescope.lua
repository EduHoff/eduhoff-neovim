return {
    "nvim-telescope/telescope.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
        { "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "Find files" },
        { "<leader>fg", "<cmd>Telescope live_grep<cr>",  desc = "Live grep (Ripgrep)" },
        { "<leader>fb", "<cmd>Telescope buffers<cr>",    desc = "Find open buffers" },
        { "<leader>da", "<cmd>Telescope diagnostics<cr>", desc = "Diagnostics: All (workspace)" },
        { "<leader>db", "<cmd>Telescope diagnostics bufnr=0<cr>", desc = "Diagnostics: Current buffer" },
    },
}
