local function find_go_mod(start_dir)
    return vim.fs.find("go.mod", {
        path = start_dir,
        upward = true,
        type = "file",
    })[1]
end

local function run_go()
    if vim.fn.executable("go") ~= 1 then
        vim.notify("Go is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local file_dir = vim.fn.expand("%:p:h")
    if find_go_mod(file_dir) then
        return string.format("(cd %s && exec go run .)", vim.fn.shellescape(file_dir))
    end

    return "go run " .. vim.fn.shellescape(vim.fn.expand("%:p"))
end

local function test_go_cursor()
    if vim.fn.executable("go") ~= 1 then
        vim.notify("Go is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local file_dir = vim.fn.shellescape(vim.fn.expand("%:p:h"))
    local test_name = vim.fn.shellescape("^" .. vim.fn.expand("<cword>") .. "$")
    return string.format("(cd %s && exec go test -v -run %s .)", file_dir, test_name)
end

local function test_go_file()
    if vim.fn.executable("go") ~= 1 then
        vim.notify("Go is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local file_dir = vim.fn.shellescape(vim.fn.expand("%:p:h"))
    return string.format("(cd %s && exec go test -v .)", file_dir)
end

return {
    name = "go",
    filetypes = { "go", "gomod", "gowork", "gotmpl" },
    lsp = "gopls",
    treesitter = { "go", "gomod", "gowork", "gosum" },
    dap = "delve",
    runner = {
        run = run_go,
        test_cursor = test_go_cursor,
        test_file = test_go_file,
    },
    lsp_settings = {
        gopls = {
            staticcheck = true,
            completeUnimported = true,
            usePlaceholders = true,
            analyses = {
                unusedparams = true,
                shadow = true,
            },
        },
    },
}
