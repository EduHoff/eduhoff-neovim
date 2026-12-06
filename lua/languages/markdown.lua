local web_util = require("util.web")

local function preview_markdown()
    local dir_raw, file = web_util.get_current_file()
    local file_path = dir_raw .. "/" .. file

    if vim.fn.executable("grip") == 1 then
        local port = web_util.get_free_port(6419)
        local url = vim.fn.shellescape(string.format("http://127.0.0.1:%d/?t=%d", port, os.time()))
        return string.format(
            "(sleep 0.6 && %s %s >/dev/null 2>&1) & exec grip %s 127.0.0.1:%d",
            web_util.open_cmd(),
            url,
            vim.fn.shellescape(file_path),
            port
        )
    end

    vim.notify(
        "Markdown live preview requires 'grip' installed (or a markdown preview plugin).",
        vim.log.levels.WARN
    )
    return nil
end

return {
    name = "markdown",
    filetypes = { "markdown" },
    lsp = "marksman",
    treesitter = { "markdown", "markdown_inline" },
    runner = {
        run = preview_markdown,
    },
}
