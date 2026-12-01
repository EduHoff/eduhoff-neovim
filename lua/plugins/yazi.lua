return {
    "mikavilpas/yazi.nvim",
    event = "VeryLazy",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
        { "<leader>e", "<cmd>Yazi<cr>", desc = "Open Yazi at current file" },
        { "<leader>E", "<cmd>Yazi cwd<cr>", desc = "Open Yazi at project root" },
    },
    opts = {
        open_for_directories = true,
    },
}
