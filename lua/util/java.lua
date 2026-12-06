local M = {}

function M.get_package_name(bufnr)
    local lines = vim.api.nvim_buf_get_lines(bufnr or 0, 0, 50, false)
    for _, line in ipairs(lines) do
        local pkg = line:match("^%s*package%s+([%w_.]+)%s*;")
        if pkg then
            return pkg
        end
    end
    return nil
end

function M.get_fqcn(bufnr)
    local target_buf = bufnr or 0
    local buf_name = vim.api.nvim_buf_get_name(target_buf)
    local class_name = buf_name ~= "" and vim.fn.fnamemodify(buf_name, ":t:r") or vim.fn.expand("%:t:r")
    local pkg = M.get_package_name(target_buf)
    return pkg and (pkg .. "." .. class_name) or class_name
end

function M.get_method_under_cursor()
    local cursor_line = vim.fn.line(".")
    for lnum = cursor_line, 1, -1 do
        local line = vim.fn.getline(lnum)
        local method = line:match("void%s+([%w_]+)%s*%(")
        if method then
            return method
        end
    end
    return nil
end

function M.resolve_source_root(file_dir, pkg)
    if not pkg then
        return file_dir
    end
    local suffix = "/" .. pkg:gsub("%.", "/")
    if file_dir:sub(-#suffix) == suffix then
        return file_dir:sub(1, -#suffix - 1)
    end
    return file_dir
end

return M
