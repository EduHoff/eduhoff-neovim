local function run_ruby()
    local file_path = vim.fn.expand("%:p")
    if file_path == "" then
        return nil
    end

    local file_dir = vim.fn.fnamemodify(file_path, ":h")
    local rails_root = vim.fs.root(0, { "bin/rails" })

    if rails_root and vim.fn.executable(rails_root .. "/bin/rails") == 1 then
        return string.format(
            "cd %s && bin/rails runner %s",
            vim.fn.shellescape(rails_root),
            vim.fn.shellescape(file_path)
        )
    end

    if vim.fn.executable("ruby") ~= 1 then
        vim.notify("Ruby is not installed.", vim.log.levels.ERROR)
        return nil
    end

    return string.format(
        "cd %s && ruby %s",
        vim.fn.shellescape(file_dir),
        vim.fn.shellescape(file_path)
    )
end

return {
    name = "ruby",
    filetypes = { "ruby" },
    lsp = "ruby_lsp",
    treesitter = { "ruby" },
    runner = {
        run = run_ruby,
    },
}
