local function run_csharp()
    local file_dir = vim.fn.expand("%:p:h")
    local csproj = vim.fs.find(function(name)
        return name:match("%.csproj$")
    end, { path = file_dir, upward = true, type = "file" })[1]

    if csproj then
        local proj_dir = vim.fn.shellescape(vim.fn.fnamemodify(csproj, ":h"))
        return string.format("dotnet run --project %s", proj_dir)
    end

    if vim.fn.executable("dotnet-script") == 1 then
        return "dotnet-script " .. vim.fn.shellescape(vim.fn.expand("%:p"))
    end

    vim.notify("No .csproj found and 'dotnet-script' is not installed.", vim.log.levels.ERROR)
    return nil
end

return {
    name = "csharp",
    filetypes = { "cs" },
    lsp = "csharp_ls",
    treesitter = { "c_sharp" },
    runner = {
        run = run_csharp,
    },
}
