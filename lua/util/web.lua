local M = {}

function M.is_port_free(port)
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

function M.get_free_port(start_port)
    for port = start_port, start_port + 50 do
        if M.is_port_free(port) then
            return port
        end
    end
    return start_port
end

function M.get_current_file()
    local path = vim.api.nvim_buf_get_name(0)
    if path == "" then
        path = vim.fn.expand("%:p")
    else
        path = vim.fn.fnamemodify(path, ":p")
    end
    return vim.fn.fnamemodify(path, ":h"), vim.fn.fnamemodify(path, ":t")
end

function M.open_cmd()
    return vim.fn.has("mac") == 1 and "open" or "xdg-open"
end

function M.build_url(port, file, stamp)
    return string.format("http://127.0.0.1:%d/%s?t=%d", port, file, stamp or os.time())
end

function M.php_server_cmd(dir_raw, file, start_port, stamp)
    local port = M.get_free_port(start_port or 8000)
    local dir = vim.fn.shellescape(dir_raw)
    local url = vim.fn.shellescape(M.build_url(port, file, stamp))
    return string.format(
        "(sleep 0.5 && %s %s >/dev/null 2>&1) & exec php -S 127.0.0.1:%d -t %s",
        M.open_cmd(),
        url,
        port,
        dir
    )
end

return M
