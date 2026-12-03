local function is_port_free(port)
    local uv = vim.uv or vim.loop
    for _, host in ipairs({ "0.0.0.0", "127.0.0.1" }) do
        local server = uv.new_tcp()
        if not server then
            return false
        end
        local ok_bind = server:bind(host, port)
        local ok_listen = ok_bind and server:listen(1, function() end)
        server:close()
        if not ok_listen then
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

local function serve_php()
    if vim.fn.executable("php") ~= 1 then
        vim.notify("PHP is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local dir = vim.fn.shellescape(vim.fn.expand("%:p:h"))
    local file = vim.fn.expand("%:t")
    local open_cmd = vim.fn.has("mac") == 1 and "open" or "xdg-open"
    local port = get_free_port(8000)
    local url = vim.fn.shellescape(string.format("http://127.0.0.1:%d/%s", port, file))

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
