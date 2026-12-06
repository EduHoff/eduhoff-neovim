local web_util = require("util.web")

local function folder_has_php(dir)
    for name, kind in vim.fs.dir(dir) do
        if kind == "file" and name:match("%.php$") then
            return true
        end
    end
    return false
end

local function serve_html()
    local dir_raw, file = web_util.get_current_file()
    local dir = vim.fn.shellescape(dir_raw)
    local open_cmd = web_util.open_cmd()
    local stamp = os.time()

    if folder_has_php(dir_raw) and vim.fn.executable("php") == 1 then
        return web_util.php_server_cmd(dir_raw, file, 8000, stamp)
    end

    if vim.fn.executable("live-server") == 1 then
        local port = web_util.get_free_port(8080)
        local open_path = vim.fn.shellescape(string.format("/%s?t=%d", file, stamp))
        return string.format("exec live-server %s --port=%d --open=%s", dir, port, open_path)
    end

    if vim.fn.executable("browser-sync") == 1 then
        local file_escaped = vim.fn.shellescape(string.format("%s?t=%d", file, stamp))
        return string.format(
            "cd -P -- %s && exec browser-sync start --server --files '**/*' --startPath %s",
            dir,
            file_escaped
        )
    end

    if vim.fn.executable("python3") == 1 then
        local port = web_util.get_free_port(5500)
        local url = vim.fn.shellescape(web_util.build_url(port, file, stamp))
        return string.format(
            "(sleep 0.5 && %s %s >/dev/null 2>&1) & exec python3 -m http.server %d --bind 127.0.0.1 --directory %s",
            open_cmd,
            url,
            port,
            dir
        )
    end

    vim.notify(
        "No web server found (install 'live-server', 'browser-sync', or 'python3').",
        vim.log.levels.ERROR
    )
    return nil
end

return {
    name = "html",
    filetypes = { "html" },
    lsp = "html",
    treesitter = { "html" },
    runner = {
        run = serve_html,
    },
}
