local function find_cargo_toml()
    local buf_dir = vim.fn.expand("%:p:h")
    if buf_dir == "" then
        buf_dir = vim.fn.getcwd()
    end
    return vim.fs.find("Cargo.toml", {
        path = buf_dir,
        upward = true,
        type = "file",
    })[1]
end

local function get_cargo_root()
    local manifest = find_cargo_toml()
    if manifest then
        return vim.fn.fnamemodify(manifest, ":h")
    end
    return vim.fn.getcwd()
end

local function find_nearest_test()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local lines = vim.api.nvim_buf_get_lines(0, 0, row, false)
    for i = #lines, 1, -1 do
        local fn_name = lines[i]:match("^%s*async%s+fn%s+([%w_]+)")
            or lines[i]:match("^%s*fn%s+([%w_]+)")
        if fn_name then
            for j = math.max(1, i - 3), i - 1 do
                if lines[j]:match("#%[.*test.*%]") then
                    return fn_name
                end
            end
        end
    end
    return ""
end

local function build_cargo_binary(is_test)
    local dap = require("dap")
    local manifest = find_cargo_toml()
    if not manifest then
        vim.notify("Cargo.toml não encontrado.", vim.log.levels.ERROR)
        return dap.ABORT
    end

    local cmd = is_test
        and { "cargo", "test", "--no-run", "--message-format=json", "--manifest-path", manifest }
        or { "cargo", "build", "--message-format=json", "--manifest-path", manifest }

    vim.notify(
        is_test and "Compilando testes (cargo test --no-run)..." or "Compilando binário (cargo build)...",
        vim.log.levels.INFO
    )
    local output = vim.fn.systemlist(cmd)
    if vim.v.shell_error ~= 0 then
        vim.notify("Erro ao compilar:\n" .. table.concat(output, "\n"), vim.log.levels.ERROR)
        return dap.ABORT
    end

    local bins = {}
    for _, line in ipairs(output) do
        local ok, msg = pcall(vim.json.decode, line)
        if ok and type(msg) == "table" and msg.reason == "compiler-artifact" and type(msg.executable) == "string" then
            local is_test_bin = msg.profile and msg.profile.test == true
            if (is_test and is_test_bin) or (not is_test and not is_test_bin) then
                local target = msg.target or {}
                local kind = (target.kind and target.kind[1]) or "bin"
                table.insert(bins, {
                    name = target.name or vim.fn.fnamemodify(msg.executable, ":t"),
                    kind = kind,
                    src_path = target.src_path,
                    executable = msg.executable,
                })
            end
        end
    end

    if #bins == 0 then
        vim.notify("Nenhum executável encontrado após a compilação.", vim.log.levels.ERROR)
        return dap.ABORT
    end

    if #bins == 1 then
        return bins[1].executable
    end

    local current_file = vim.fn.expand("%:p")
    for _, b in ipairs(bins) do
        if b.src_path and vim.fn.fnamemodify(b.src_path, ":p") == current_file then
            return b.executable
        end
    end

    local choices = { "Escolha o executável para debug:" }
    for i, b in ipairs(bins) do
        table.insert(choices, string.format("%d. %s (%s)", i, b.name, b.kind))
    end
    local idx = vim.fn.inputlist(choices)
    if idx >= 1 and idx <= #bins then
        return bins[idx].executable
    end
    return dap.ABORT
end

return {
    name = "rust",
    lsp = "rust_analyzer",
    treesitter = { "rust" },
    dap = "codelldb",
    formatter = "cargo fmt",
    dap_configurations = {
        {
            name = "Debug: Rust test (cargo test)",
            type = "codelldb",
            request = "launch",
            program = function()
                return build_cargo_binary(true)
            end,
            cwd = get_cargo_root,
            stopOnEntry = false,
            args = function()
                local default = find_nearest_test()
                local filter = vim.fn.input("Filtro do teste (vazio = todos): ", default)
                if filter ~= "" then
                    return { filter, "--nocapture", "--test-threads=1" }
                end
                return { "--nocapture", "--test-threads=1" }
            end,
        },
        {
            name = "Debug: Rust binary (cargo build)",
            type = "codelldb",
            request = "launch",
            program = function()
                return build_cargo_binary(false)
            end,
            cwd = get_cargo_root,
            stopOnEntry = false,
        },
    },
    runner = {
        run = "cargo run",
        test_cursor = function()
            return "cargo test " .. vim.fn.expand("<cword>") .. " -- --nocapture"
        end,
        test_file = function()
            local mod_name = vim.fn.expand("%:t:r")
            if mod_name == "main" or mod_name == "lib" then
                return "cargo test -- --nocapture"
            end
            return "cargo test " .. mod_name .. " -- --nocapture"
        end,
    },
    lsp_settings = {
        ["rust-analyzer"] = {
            check = {
                command = "clippy",
                extraArgs = {
                    "--",
                    "-D", "clippy::correctness",
                    "-W", "clippy::suspicious",
                    "-W", "clippy::complexity",
                    "-W", "clippy::perf",
                    "-W", "clippy::style",
                    "-W", "clippy::pedantic",

                    "-D", "clippy::unwrap_used",
                    "-D", "clippy::get_unwrap",
                    "-D", "clippy::panic_in_result_fn",
                    "-D", "clippy::let_underscore_must_use",
                    "-D", "clippy::exit",
                    "-W", "clippy::panic",
                    "-W", "clippy::infinite_loop",

                    "-W", "clippy::indexing_slicing",
                    "-W", "clippy::mem_forget",
                    "-W", "clippy::clone_on_ref_ptr",
                    "-W", "clippy::rc_buffer",

                    "-W", "clippy::undocumented_unsafe_blocks",
                    "-W", "clippy::lossy_float_literal",

                    "-W", "clippy::if_then_some_else_none",
                    "-W", "clippy::empty_drop",
                    "-W", "clippy::unnecessary_self_imports",
                    "-W", "clippy::allow_attributes_without_reason",

                    "-W", "clippy::dbg_macro",
                    "-W", "clippy::todo",
                    "-W", "clippy::unimplemented",

                    "-A", "clippy::missing_errors_doc",
                    "-A", "clippy::missing-panics-doc",
                    "-A", "clippy::too_many_lines",
                },
            },
        },
    },
}
