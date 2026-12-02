local languages = require("languages")

local function run_language_action(action)
    local ft = vim.bo.filetype
    local target_lang = nil

    for _, lang in ipairs(languages) do
        local filetypes = lang.filetypes or { lang.name }
        if vim.tbl_contains(filetypes, ft) then
            target_lang = lang
            break
        end
    end

    if not target_lang or not target_lang.runner or not target_lang.runner[action] then
        vim.notify("No '" .. action .. "' command configured for " .. ft, vim.log.levels.WARN)
        return
    end

    if vim.bo.modified and vim.bo.buftype == "" then
        vim.cmd("silent! update")
    end

    local cmd = target_lang.runner[action]
    if type(cmd) == "function" then
        cmd = cmd()
    end

    vim.cmd("botright 15split | terminal " .. cmd)
end

vim.keymap.set("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Close current buffer" })

vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, { desc = "Show error/warning under cursor" })
vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code actions (auto-import, quick fix)" })
vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" })
vim.keymap.set("n", "<leader>fm", function()
vim.lsp.buf.format({ async = true })
end, { desc = "Format current buffer" })

vim.keymap.set("n", "<leader>tr", function() run_language_action("run") end, { desc = "Run project or file" })
vim.keymap.set("n", "<leader>tt", function() run_language_action("test_cursor") end, { desc = "Run test under cursor" })
vim.keymap.set("n", "<leader>tm", function() run_language_action("test_file") end, { desc = "Run tests in current file/module" })
