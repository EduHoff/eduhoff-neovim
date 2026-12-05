local function first_executable(candidates)
    for _, bin in ipairs(candidates) do
        if vim.fn.executable(bin) == 1 then
            return bin
        end
    end
    return nil
end

local function shell_arg(arg)
    if arg == "" or arg:match("[^%w_%-./=,:+]") then
        return vim.fn.shellescape(arg)
    end
    return arg
end

local function shell_join(argv)
    local escaped = {}
    for i, arg in ipairs(argv) do
        escaped[i] = shell_arg(arg)
    end
    return table.concat(escaped, " ")
end

local function get_build_paths(tag)
    local cache_dir = vim.fn.stdpath("cache") .. "/asm"
    vim.fn.mkdir(cache_dir, "p")
    return cache_dir .. "/nvim_asm_" .. tag .. ".o", cache_dir .. "/nvim_asm_" .. tag
end

local function uses_raw_start(lines)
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

local function detect_syntax(lines, ext)
    if vim.b.asm_syntax == "nasm" or vim.b.asm_syntax == "gas" then
        return vim.b.asm_syntax
    end
    if vim.bo.filetype == "nasm" then
        return "nasm"
    end
    if vim.bo.filetype == "gas" then
        return "gas"
    end

    local gas_score = 0
    local nasm_score = 0

    for _, line in ipairs(lines) do
        local l = line:lower()
        if not l:match("^%s*$") and not l:match("^%s*[#;]") and not l:match("^%s*//") then
            if l:match("^%s*%.globl%s")
                or l:match("^%s*%.global%s")
                or l:match("^%s*%.section%s")
                or l:match("^%s*%.text%s*$")
                or l:match("^%s*%.data%s*$")
                or l:match("^%s*%.bss%s*$")
                or l:match("^%s*%.intel_syntax")
                or l:match("^%s*%.att_syntax")
                or l:match("^%s*%.asciz%s")
                or l:match("^%s*%.ascii%s")
                or l:match("^%s*%.string%s")
                or l:match("^%s*%.quad%s")
                or l:match("^%s*%.cfi_")
                or l:match("%%[er]?[abcd]x%f[%W]")
                or l:match("%%[er]?[sb]p%f[%W]")
                or l:match("%%[er]?[sd]i%f[%W]")
                or l:match("%%r[89]%f[%W]")
                or l:match("%%r1[0-5]%f[%W]")
            then
                gas_score = gas_score + 1
            end

            if l:match("^%s*section%s+%.")
                or l:match("^%s*global%s+[%w_]")
                or l:match("^%s*extern%s+[%w_]")
                or l:match("^%s*bits%s+64")
                or l:match("^%s*default%s+rel")
                or l:match("^%s*%%define%s")
                or l:match("^%s*%%macro%s")
                or l:match("^%s*%%include%s")
                or l:match("%s+res[bwdq]%s+")
                or l:match("^%s*[%w_]+:?%s+d[bwdq]%s+")
                or l:match("^%s*d[bwdq]%s+")
            then
                nasm_score = nasm_score + 1
            end
        end
    end

    if nasm_score > gas_score then
        return "nasm"
    end
    if gas_score > nasm_score then
        return "gas"
    end

    if ext == "s" or ext == "S" then
        return "gas"
    end
    return first_executable({ "nasm", "yasm" }) and "nasm" or "gas"
end

local function build_gas_steps(file_raw, ext, raw_start, obj, out)
    local cc = first_executable({ "gcc", "clang" })
    if cc then
        local lang = (ext == "S") and "assembler-with-cpp" or "assembler"
        local cmd = { cc, "-g", "-no-pie", "-Wl,-z,noexecstack" }
        if raw_start then
            table.insert(cmd, "-nostdlib")
        end
        vim.list_extend(cmd, { "-x", lang, file_raw, "-o", out })
        return { cmd }, cc
    end

    if ext == "S" then
        vim.notify("Preprocessed assembly (.S) requires 'gcc' or 'clang'.", vim.log.levels.ERROR)
        return nil
    end

    if not raw_start then
        vim.notify("Linking 'main' (libc) requires 'gcc' or 'clang'.", vim.log.levels.ERROR)
        return nil
    end

    if vim.fn.executable("as") == 1 and vim.fn.executable("ld") == 1 then
        return {
            { "as", "-g", file_raw, "-o", obj },
            { "ld", "-z", "noexecstack", obj, "-o", out },
        }, "as + ld"
    end

    vim.notify("No GAS toolchain found ('gcc', 'clang', or 'as' + 'ld').", vim.log.levels.ERROR)
    return nil
end

local function build_nasm_steps(file_raw, raw_start, obj, out)
    local asm_step, asm_name
    if vim.fn.executable("nasm") == 1 then
        asm_step = { "nasm", "-f", "elf64", "-g", "-F", "dwarf", file_raw, "-o", obj }
        asm_name = "nasm"
    elseif vim.fn.executable("yasm") == 1 then
        asm_step = { "yasm", "-f", "elf64", "-g", "dwarf2", file_raw, "-o", obj }
        asm_name = "yasm"
    else
        vim.notify("NASM syntax detected, but neither 'nasm' nor 'yasm' is installed.", vim.log.levels.ERROR)
        return nil
    end

    local link_step, linker
    if raw_start then
        linker = first_executable({ "ld", "gcc", "clang" })
        if linker == "ld" then
            link_step = { "ld", "-z", "noexecstack", obj, "-o", out }
        elseif linker then
            link_step = { linker, "-nostdlib", "-no-pie", "-Wl,-z,noexecstack", obj, "-o", out }
        else
            vim.notify("No linker found ('ld', 'gcc', or 'clang') for NASM object.", vim.log.levels.ERROR)
            return nil
        end
    else
        linker = first_executable({ "gcc", "clang" })
        if linker then
            link_step = { linker, "-no-pie", "-Wl,-z,noexecstack", obj, "-o", out }
        else
            vim.notify("Linking 'main' in NASM requires 'gcc' or 'clang'.", vim.log.levels.ERROR)
            return nil
        end
    end

    return { asm_step, link_step }, asm_name .. " + " .. linker
end

local function build_steps(file_raw, obj, out)
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local ext = vim.fn.fnamemodify(file_raw, ":e")
    local raw_start = uses_raw_start(lines)
    local syntax = detect_syntax(lines, ext)

    if syntax == "nasm" then
        return build_nasm_steps(file_raw, raw_start, obj, out)
    end
    return build_gas_steps(file_raw, ext, raw_start, obj, out)
end

local function run()
    local file_raw = vim.fn.expand("%:p")
    if file_raw == "" then
        vim.notify("No file to assemble.", vim.log.levels.ERROR)
        return nil
    end

    local obj, out = get_build_paths("run")
    local steps = build_steps(file_raw, obj, out)
    if not steps then
        return nil
    end

    local parts = {}
    for _, step in ipairs(steps) do
        table.insert(parts, shell_join(step))
    end
    table.insert(parts, shell_arg(out))

    return table.concat(parts, " && ")
end

local function build_debug()
    local dap = require("dap")

    local file_raw = vim.fn.expand("%:p")
    if file_raw == "" then
        vim.notify("No file to assemble.", vim.log.levels.ERROR)
        return dap.ABORT
    end

    local obj, out = get_build_paths("debug")
    local steps, toolchain = build_steps(file_raw, obj, out)
    if not steps then
        return dap.ABORT
    end

    vim.notify("Assembling debug binary with " .. toolchain .. "...", vim.log.levels.INFO)
    for _, step in ipairs(steps) do
        local output = vim.fn.systemlist(step)
        if vim.v.shell_error ~= 0 then
            vim.notify("Assembly failed:\n" .. table.concat(output, "\n"), vim.log.levels.ERROR)
            return dap.ABORT
        end
    end

    return out
end

return {
    name = "linux_x86_64",
    run = run,
    build_debug = build_debug,
}
