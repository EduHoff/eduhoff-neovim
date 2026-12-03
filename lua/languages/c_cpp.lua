local function compile_and_run_single()
    local ft = vim.bo.filetype
    local is_cpp = (ft == "cpp" or ft == "objcpp")
    local compilers = is_cpp and { "g++", "clang++" } or { "gcc", "clang" }

    local chosen = nil
    for _, cc in ipairs(compilers) do
        if vim.fn.executable(cc) == 1 then
            chosen = cc
            break
        end
    end

    if not chosen then
        vim.notify(
            "No compiler found (" .. table.concat(compilers, " or ") .. ").",
            vim.log.levels.ERROR
        )
        return nil
    end

    local file = vim.fn.shellescape(vim.fn.expand("%:p"))
    local out = "/tmp/nvim_c_single_run"
    return string.format("%s -g %s -o %s && %s", chosen, file, out, out)
end

return {
    name = "c_cpp",
    filetypes = { "c", "cpp", "objc", "objcpp" },
    lsp = "clangd",
    treesitter = { "c", "cpp" },
    dap = "codelldb",
    runner = {
        run = compile_and_run_single,
    },
}
