local function get_current_language()
    local languages = require("languages")
    local ft = vim.bo.filetype
    for _, lang in ipairs(languages) do
        local filetypes = lang.filetypes or { lang.name }
        if vim.tbl_contains(filetypes, ft) then
            return lang
        end
    end
    return nil
end

local function get_current_dir()
    local buf_dir = vim.fn.expand("%:p:h")
    if buf_dir ~= "" and vim.fn.isdirectory(buf_dir) == 1 then
        return buf_dir
    end
    return vim.fn.getcwd()
end

local function find_project_builder()
    local builders = require("builders")
    local ft = vim.bo.filetype
    for _, builder in ipairs(builders) do
        if not builder.filetypes or vim.tbl_contains(builder.filetypes, ft) then
            local root_dir = vim.fs.root(0, builder.markers)
            if root_dir then
                return builder, root_dir
            end
        end
    end
    return nil, nil
end

local function save_if_modified()
    if vim.bo.modified and vim.bo.buftype == "" then
        vim.cmd("silent! update")
    end
end

local function open_runner_terminal(cmd, cwd)
    vim.cmd("botright 15split")
    if cwd and cwd ~= "" then
        vim.cmd("lcd " .. vim.fn.fnameescape(cwd))
    end
    vim.cmd("terminal " .. cmd)
    local buf = vim.api.nvim_get_current_buf()

    vim.api.nvim_create_autocmd("BufWinLeave", {
        buffer = buf,
        once = true,
        callback = function()
            vim.schedule(function()
                if not vim.api.nvim_buf_is_valid(buf) then
                    return
                end
                if #vim.fn.win_findbuf(buf) == 0 then
                    local job_id = vim.b[buf].terminal_job_id
                    if job_id then
                        pcall(vim.fn.jobstop, job_id)
                    end
                    pcall(vim.api.nvim_buf_delete, buf, { force = true })
                end
            end)
        end,
    })
end

local function run_project_builder(builder, root_dir)
    local actions = builder.get_actions(root_dir)
    if not actions or #actions == 0 then
        vim.notify("No build targets found for " .. builder.name, vim.log.levels.WARN)
        return
    end

    vim.ui.select(actions, {
        prompt = builder.name .. " (" .. vim.fn.fnamemodify(root_dir, ":t") .. "):",
        format_item = function(item)
            return item.label
        end,
    }, function(choice)
        if not choice then
            return
        end
        save_if_modified()
        open_runner_terminal(choice.cmd, root_dir)
    end)
end

local function run_language_action(action)
    if action == "run" then
        local builder, root_dir = find_project_builder()
        if builder and root_dir then
            run_project_builder(builder, root_dir)
            return
        end
    end

    local ft = vim.bo.filetype
    local target_lang = get_current_language()

    if not target_lang or not target_lang.runner or not target_lang.runner[action] then
        vim.notify("No '" .. action .. "' command configured for " .. ft, vim.log.levels.WARN)
        return
    end

    save_if_modified()

    local cmd = target_lang.runner[action]
    if type(cmd) == "function" then
        cmd = cmd()
    end

    if not cmd then
        return
    end

    open_runner_terminal(cmd, get_current_dir())
end

local function open_error_float(title, content)
    local lines = vim.split(content, "\n", { plain = true })
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"

    local width = math.min(math.floor(vim.o.columns * 0.8), 100)
    local height = math.min(#lines + 2, math.floor(vim.o.lines * 0.6))

    local win = vim.api.nvim_open_win(buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = math.floor((vim.o.lines - height) / 2),
        col = math.floor((vim.o.columns - width) / 2),
        style = "minimal",
        border = "rounded",
        title = " " .. title .. " (q / <Esc> to close) ",
        title_pos = "center",
    })

    vim.wo[win].wrap = true
    vim.wo[win].linebreak = true

    local function close()
        if vim.api.nvim_win_is_valid(win) then
            vim.api.nvim_win_close(win, true)
        end
    end

    vim.keymap.set("n", "q", close, { buffer = buf, silent = true })
    vim.keymap.set("n", "<Esc>", close, { buffer = buf, silent = true })
end

local function format_code()
    local target_lang = get_current_language()

    if target_lang and target_lang.formatter then
        save_if_modified()

        local cmd = target_lang.formatter
        if type(cmd) == "function" then
            cmd = cmd()
        end

        if not cmd then
            return
        end

        local full_cmd = "cd " .. vim.fn.shellescape(get_current_dir()) .. " && " .. cmd
        local output = vim.fn.system(full_cmd)
        if vim.v.shell_error == 0 then
            vim.cmd("checktime")
            vim.notify("Formatted with: " .. cmd, vim.log.levels.INFO)
        else
            open_error_float("Format failed: " .. cmd, output)
        end
        return
    end

    vim.lsp.buf.format({ async = true })
end

local function open_diagnostic_float()
    local _, winid = vim.diagnostic.open_float({
        focusable = true,
        border = "rounded",
    })
    if winid and vim.api.nvim_win_is_valid(winid) then
        vim.api.nvim_set_current_win(winid)
    end
end

local function go_to_definition()
    if #vim.lsp.get_clients({ bufnr = 0 }) > 0 then
        vim.lsp.buf.definition()
    else
        vim.notify("No active LSP client attached to current buffer", vim.log.levels.WARN)
    end
end

local saved_layout = nil
local function toggle_window_zoom()
    if #vim.api.nvim_tabpage_list_wins(0) <= 1 then
        saved_layout = nil
        return
    end

    if saved_layout then
        vim.cmd(saved_layout)
        saved_layout = nil
        return
    end

    local win = vim.api.nvim_get_current_win()
    local prev_h = vim.api.nvim_win_get_height(win)
    local prev_w = vim.api.nvim_win_get_width(win)
    local layout_before = vim.fn.winrestcmd()

    vim.cmd("wincmd _ | wincmd |")

    if vim.api.nvim_win_get_height(win) == prev_h and vim.api.nvim_win_get_width(win) == prev_w then
        if vim.bo.buftype == "terminal" then
            vim.cmd("resize 15")
        else
            vim.cmd("wincmd =")
        end
    else
        saved_layout = layout_before
    end
end

vim.keymap.set("n", "<leader>bc", "<cmd>bdelete<cr>", { desc = "Close current buffer" })

vim.keymap.set("n", "<leader>dd", open_diagnostic_float, { desc = "Diagnostics: Show & focus float" })
vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, { desc = "Code actions (auto-import, quick fix)" })
vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" })
vim.keymap.set("n", "<leader>fm", format_code, { desc = "Format current buffer or project" })
vim.keymap.set("n", "<leader>gd", go_to_definition, { desc = "Go to definition" })

vim.keymap.set({ "n", "v" }, "<leader>tr", function() run_language_action("run") end, { desc = "Run project or file" })
vim.keymap.set("n", "<leader>tt", function() run_language_action("test_cursor") end, { desc = "Run test under cursor" })
vim.keymap.set("n", "<leader>tm", function() run_language_action("test_file") end, { desc = "Run tests in current file/module" })

vim.keymap.set("n", "<leader>ts", "<cmd>botright 15split | lcd %:p:h | terminal<cr><cmd>startinsert<cr>", { desc = "Open terminal at current file dir" })
vim.keymap.set("n", "<leader>tS", "<cmd>botright 15split | terminal<cr><cmd>startinsert<cr>", { desc = "Open terminal at project root" })

vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

vim.keymap.set({ "n", "t" }, "<C-h>", "<C-\\><C-n><C-w>h", { desc = "Move to left window" })
vim.keymap.set({ "n", "t" }, "<C-j>", "<C-\\><C-n><C-w>j", { desc = "Move to lower window" })
vim.keymap.set({ "n", "t" }, "<C-k>", "<C-\\><C-n><C-w>k", { desc = "Move to upper window" })
vim.keymap.set({ "n", "t" }, "<C-l>", "<C-\\><C-n><C-w>l", { desc = "Move to right window" })

vim.keymap.set({ "n", "t" }, "<C-Up>", "<cmd>resize +4<cr>", { desc = "Increase window height" })
vim.keymap.set({ "n", "t" }, "<C-Down>", "<cmd>resize -4<cr>", { desc = "Decrease window height" })
vim.keymap.set({ "n", "t" }, "<C-Left>", "<cmd>vertical resize -4<cr>", { desc = "Decrease window width" })
vim.keymap.set({ "n", "t" }, "<C-Right>", "<cmd>vertical resize +4<cr>", { desc = "Increase window width" })

vim.keymap.set({ "n", "t" }, "<A-f>", toggle_window_zoom, { desc = "Toggle window zoom (fullscreen)" })
vim.keymap.set("n", "<leader>tf", toggle_window_zoom, { desc = "Toggle window zoom (fullscreen)" })
