local function run_slint()
    if vim.fn.executable("slint-viewer") ~= 1 then
        vim.notify(
            "'slint-viewer' is not installed (run: cargo install slint-viewer --locked).",
            vim.log.levels.ERROR
        )
        return nil
    end

    return "slint-viewer --auto-reload " .. vim.fn.shellescape(vim.fn.expand("%:p"))
end

return {
    name = "slint",
    filetypes = { "slint" },
    lsp = "slint_lsp",
    treesitter = { "slint" },
    runner = {
        run = run_slint,
    },
}
