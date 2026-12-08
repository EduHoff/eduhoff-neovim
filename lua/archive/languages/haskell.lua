local function run_haskell()
    local file_dir = vim.fn.expand("%:p:h")
    local cabal = vim.fs.find(function(name)
        return name:match("%.cabal$")
    end, { path = file_dir, upward = true, type = "file" })[1]

    if cabal and vim.fn.executable("cabal") == 1 then
        local proj_dir = vim.fn.shellescape(vim.fn.fnamemodify(cabal, ":h"))
        return string.format("(cd %s && exec cabal run)", proj_dir)
    end

    local stack = vim.fs.find("stack.yaml", { path = file_dir, upward = true, type = "file" })[1]
    if stack and vim.fn.executable("stack") == 1 then
        local proj_dir = vim.fn.shellescape(vim.fn.fnamemodify(stack, ":h"))
        return string.format("(cd %s && exec stack run)", proj_dir)
    end

    if vim.fn.executable("runghc") == 1 then
        return "runghc " .. vim.fn.shellescape(vim.fn.expand("%:p"))
    end

    vim.notify("No Cabal/Stack project found and 'runghc' is not installed.", vim.log.levels.ERROR)
    return nil
end

return {
    name = "haskell",
    filetypes = { "haskell", "lhaskell" },
    lsp = "hls",
    treesitter = { "haskell" },
    runner = {
        run = run_haskell,
    },
}
