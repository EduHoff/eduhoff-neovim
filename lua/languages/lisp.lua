local function run_lisp()
    local file_raw = vim.fn.expand("%:p")
    local file = vim.fn.shellescape(file_raw)
    local ext = vim.fn.expand("%:e")
    local name = vim.fn.expand("%:t")

    if ext == "el" or name == ".emacs" then
        if vim.fn.executable("emacs") ~= 1 then
            vim.notify("Emacs is not installed.", vim.log.levels.ERROR)
            return nil
        end
        return "emacs --batch -l " .. file
    end

    if vim.fn.executable("sbcl") == 1 then
        return "sbcl --script " .. file
    elseif vim.fn.executable("clisp") == 1 then
        return "clisp " .. file
    end

    vim.notify("No Common Lisp implementation found (install 'sbcl' or 'clisp').", vim.log.levels.ERROR)
    return nil
end

return {
    name = "lisp",
    filetypes = { "lisp" },
    lsp = nil,
    treesitter = { "commonlisp" },
    runner = {
        run = run_lisp,
    },
}
