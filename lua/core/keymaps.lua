local languages = require("languages")

local function get_current_language()
    local ft = vim.bo.filetype
    for _, lang in ipairs(languages) do
        local filetypes = lang.filetypes or { lang.name }
        if vim.tbl_contains(filetypes, ft) then
            return lang
        end
    end
    return nil
end

local function run_language_action(action)
    local ft = vim.bo.filetype
    local target_lang = get_current_language()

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

local function format_code()
    local target_lang = get_current_language()

    if target_lang and target_lang.formatter then
        if vim.bo.modified and vim.bo.buftype == "" then
            vim.cmd("silent! update")
        end

        local cmd = target_lang.formatter
        if type(cmd) == "function" then
            cmd = cmd()
        end

        local output = vim.fn.system(cmd)
        if vim.v.shell_error == 0 then
            vim.cmd("checktime")
            vim.notify("Formatted with: " .. cmd, vim.log.levels.INFO)
        else
            vim.notify("Format failed:\n" .. output, vim.log.levels.ERROR)
        end
        return
    end

    vim.lsp.buf.format({ async = true })
end

vim.keymap.set("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Close current buffer" })

vim.keymap.set("n", "<leader>d", vim.diagnostic.open_float, { desc = "Show error/warning under cursor" })
vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code actions (auto-import, quick fix)" })
vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" })
vim.keymap.set("n", "<leader>fm", format_code, { desc = "Format current buffer or project" })

vim.keymap.set("n", "<leader>tr", function() run_language_action("run") end, { desc = "Run project or file" })
vim.keymap.set("n", "<leader>tt", function() run_language_action("test_cursor") end, { desc = "Run test under cursor" })
vim.keymap.set("n", "<leader>tm", function() run_language_action("test_file") end, { desc = "Run tests in current file/module" })

vim.keymap.set("n", "<leader>ts", "<cmd>botright 15split | lcd %:p:h | terminal<cr><cmd>startinsert<cr>", { desc = "Open terminal at current file dir" })
vim.keymap.set("n", "<leader>tS", "<cmd>botright 15split | terminal<cr><cmd>startinsert<cr>", { desc = "Open terminal at project root" })
