local M = {}

local OS_MAP = {
    Linux = "linux",
    Darwin = "darwin",
    Windows_NT = "windows",
}

local ARCH_MAP = {
    x86_64 = "x86_64",
    amd64 = "x86_64",
    AMD64 = "x86_64",
    aarch64 = "aarch64",
    arm64 = "aarch64",
}

local function detect_target()
    if vim.b.asm_target and vim.b.asm_target ~= "" then
        return vim.b.asm_target
    end

    local uv = vim.uv or vim.loop
    local uname = uv.os_uname()
    local os_name = OS_MAP[uname.sysname] or uname.sysname:lower()
    local arch = ARCH_MAP[uname.machine] or uname.machine:lower()

    return os_name .. "_" .. arch
end

function M.resolve()
    local target = detect_target()
    local ok, mod = pcall(require, "assemblers." .. target)
    if not ok then
        vim.notify(
            string.format("No assembler configured for target '%s' (lua/assemblers/%s.lua).", target, target),
            vim.log.levels.ERROR
        )
        return nil
    end
    return mod
end

return M
