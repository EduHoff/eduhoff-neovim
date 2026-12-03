local function run_single_file()
    local ft = vim.bo.filetype
    local is_ts = (ft == "typescript" or ft == "typescriptreact")
    local is_jsx = (ft == "javascriptreact" or ft == "typescriptreact")

    local runtimes = is_jsx and { "bun", "deno", "tsx" }
        or (is_ts and { "bun", "node", "deno", "tsx" } or { "node", "bun", "deno" })

    local chosen = nil
    for _, rt in ipairs(runtimes) do
        if vim.fn.executable(rt) == 1 then
            chosen = rt
            break
        end
    end

    if not chosen then
        vim.notify(
            "No JS/TS runtime found (" .. table.concat(runtimes, " or ") .. ").",
            vim.log.levels.ERROR
        )
        return nil
    end

    local file = vim.fn.shellescape(vim.fn.expand("%:p"))
    if chosen == "deno" then
        return "deno run --allow-all " .. file
    elseif chosen == "bun" then
        return "bun run " .. file
    end

    return chosen .. " " .. file
end

return {
    name = "js_ts",
    filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
    lsp = "ts_ls",
    treesitter = { "javascript", "typescript", "tsx", "jsdoc" },
    runner = {
        run = run_single_file,
    },
}
