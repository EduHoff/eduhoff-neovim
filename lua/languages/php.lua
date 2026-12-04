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

local function get_current_file()
    local path = vim.api.nvim_buf_get_name(0)
    if path == "" then
        path = vim.fn.expand("%:p")
    else
        path = vim.fn.fnamemodify(path, ":p")
    end
    return vim.fn.fnamemodify(path, ":h"), vim.fn.fnamemodify(path, ":t")
end

local function serve_php()
    if vim.fn.executable("php") ~= 1 then
        vim.notify("PHP is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local dir_raw, file = get_current_file()
    local dir = vim.fn.shellescape(dir_raw)
    local open_cmd = vim.fn.has("mac") == 1 and "open" or "xdg-open"
    local port = get_free_port(8000)
    local url = vim.fn.shellescape(string.format("http://127.0.0.1:%d/%s?t=%d", port, file, os.time()))

    return string.format(
        "(sleep 0.5 && %s %s >/dev/null 2>&1) & exec php -S 127.0.0.1:%d -t %s",
        open_cmd,
        url,
        port,
        dir
    )
end

return {
    name = "php",
    filetypes = { "php" },
    lsp = "intelephense",
    treesitter = { "php", "phpdoc" },
    runner = {
        run = serve_php,
    },
}
