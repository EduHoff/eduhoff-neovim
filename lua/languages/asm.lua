local assemblers = require("assemblers")

vim.filetype.add({
    extension = {
        s = "asm",
        S = "asm",
        asm = "asm",
    },
})

for _, ft in ipairs({ "gas", "nasm", "vmasm" }) do
    pcall(vim.treesitter.language.register, "asm", ft)
end

local function run_asm()
    local assembler = assemblers.resolve()
    if not assembler or not assembler.run then
        return nil
    end
    return assembler.run()
end

local function build_asm_debug()
    local dap = require("dap")
    local assembler = assemblers.resolve()
    if not assembler or not assembler.build_debug then
        vim.notify("Active assembler does not support debug builds.", vim.log.levels.ERROR)
        return dap.ABORT
    end
    if vim.bo.modified and vim.fn.expand("%:p") ~= "" then
        vim.cmd("silent write")
    end
    return assembler.build_debug()
end

local function get_current_dir()
    local dir = vim.fn.expand("%:p:h")
    if dir == "" then
        return vim.fn.getcwd()
    end
    return dir
end

return {
    name = "asm",
    filetypes = { "asm", "gas", "nasm", "vmasm" },
    lsp = "asm_lsp",
    treesitter = { "asm" },
    dap = "codelldb",
    dap_configurations = {
        {
            name = "Debug: Assembly (current file)",
            type = "codelldb",
            request = "launch",
            program = build_asm_debug,
            cwd = get_current_dir,
            stopOnEntry = false,
        },
        {
            name = "Debug: Assembly (stop on entry)",
            type = "codelldb",
            request = "launch",
            program = build_asm_debug,
            cwd = get_current_dir,
            stopOnEntry = true,
        },
    },
    runner = {
        run = run_asm,
    },
}
