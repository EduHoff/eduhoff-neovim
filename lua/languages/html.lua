local function is_port_free(port)
    local uv = vim.uv or vim.loop
    for _, host in ipairs({ "0.0.0.0", "127.0.0.1", "::1" }) do
        local server = uv.new_tcp()
        if not server then
            return false
        end
        local ok_bind, bound = pcall(server.bind, server, host, port)
        local ok_listen = ok_bind and bound and server:listen(1, function() end)
        server:close()
        if ok_bind and not ok_listen then
            return false
        end
    end
    return true
end

local function get_free_port(start_port)
    for port = start_port, start_port + 50 do
        if is_port_free(port) then
            return port
        end
    end
    return start_port
end

local function folder_has_php(dir)
    for name, kind in vim.fs.dir(dir) do
        if kind == "file" and name:match("%.php$") then
            return true
        end
    end
    return false
end

local function get_current_file()
    local path = vim.api.nvim_buf_get_name(0)
    if path == "" then
        path = vim.fn.expand("%:p")
    else
        path = vim.fn.fnamemodify(path, ":p")
    end
    return vim.fn.fnamemodify(path, ":h"), vim.fn.fnamemodify(path, ":t")
end

local function serve_html()
    local dir_raw, file = get_current_file()
    local dir = vim.fn.shellescape(dir_raw)
    local open_cmd = vim.fn.has("mac") == 1 and "open" or "xdg-open"
    local stamp = os.time()

    if folder_has_php(dir_raw) and vim.fn.executable("php") == 1 then
        local port = get_free_port(8000)
        local url = vim.fn.shellescape(string.format("http://127.0.0.1:%d/%s?t=%d", port, file, stamp))
        return string.format(
            "(sleep 0.5 && %s %s >/dev/null 2>&1) & exec php -S 127.0.0.1:%d -t %s",
            open_cmd,
            url,
            port,
            dir
        )
    end

    if vim.fn.executable("live-server") == 1 then
        local port = get_free_port(8080)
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
        local port = get_free_port(5500)
        local url = vim.fn.shellescape(string.format("http://127.0.0.1:%d/%s?t=%d", port, file, stamp))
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
