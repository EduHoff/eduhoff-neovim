local function uses_raw_start()
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local has_start = false
    local has_main = false

    for _, line in ipairs(lines) do
        if line:match("^%s*_start%s*:") then
            has_start = true
        elseif line:match("^%s*main%s*:") then
            has_main = true
        end
    end

    return has_start and not has_main
end

local function get_gcc_flags()
    if uses_raw_start() then
        return { "-g", "-nostdlib", "-no-pie" }
    end
    return { "-g", "-no-pie" }
end

local function run()
    if vim.fn.executable("gcc") ~= 1 then
        vim.notify("No assembler toolchain found ('gcc' is not installed).", vim.log.levels.ERROR)
        return nil
    end

    local file_raw = vim.fn.expand("%:p")
    if file_raw == "" then
        vim.notify("No file to assemble.", vim.log.levels.ERROR)
        return nil
    end

    local file = vim.fn.shellescape(file_raw)
    local out = "/tmp/nvim_asm_single_run"
    local flags = table.concat(get_gcc_flags(), " ")

    return string.format("gcc %s %s -o %s && %s", flags, file, out, out)
end

local function build_debug()
    local dap = require("dap")

    if vim.fn.executable("gcc") ~= 1 then
        vim.notify("No assembler toolchain found ('gcc' is not installed).", vim.log.levels.ERROR)
        return dap.ABORT
    end

    local file_raw = vim.fn.expand("%:p")
    if file_raw == "" then
        vim.notify("No file to assemble.", vim.log.levels.ERROR)
        return dap.ABORT
    end

    local out = "/tmp/nvim_asm_debug"
    local cmd = { "gcc" }
    vim.list_extend(cmd, get_gcc_flags())
    vim.list_extend(cmd, { file_raw, "-o", out })

    vim.notify("Assembling debug binary with gcc...", vim.log.levels.INFO)
    local output = vim.fn.systemlist(cmd)
    if vim.v.shell_error ~= 0 then
        vim.notify("Assembly failed:\n" .. table.concat(output, "\n"), vim.log.levels.ERROR)
        return dap.ABORT
    end

    return out
end

return {
    name = "linux_x86_64",
    run = run,
    build_debug = build_debug,
}
