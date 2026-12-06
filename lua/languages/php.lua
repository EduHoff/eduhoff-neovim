local web_util = require("util.web")

local function serve_php()
    if vim.fn.executable("php") ~= 1 then
        vim.notify("PHP is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local dir_raw, file = web_util.get_current_file()
    return web_util.php_server_cmd(dir_raw, file, 8000, os.time())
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
