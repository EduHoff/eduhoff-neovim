local VENV_DIRS = { ".venv", "venv", "env", ".env" }

local function find_python_bin(start_dir)
    local active_venv = vim.env.VIRTUAL_ENV
    if active_venv and active_venv ~= "" then
        local bin = active_venv .. "/bin/python"
        if vim.fn.executable(bin) == 1 then
            return bin
        end
    end

    local search_dir = (start_dir and start_dir ~= "") and start_dir or vim.fn.expand("%:p:h")
    local matches = vim.fs.find(VENV_DIRS, {
        path = search_dir,
        upward = true,
        type = "directory",
        limit = 5,
    })

    for _, dir in ipairs(matches) do
        local bin = dir .. "/bin/python"
        if vim.fn.executable(bin) == 1 then
            return bin
        end
    end

    return vim.fn.executable("python3") == 1 and "python3" or "python"
end

local function setup_pyright_venv()
    vim.lsp.config("pyright", {
        before_init = function(params, config)
            local root_dir = config.root_dir or vim.fn.expand("%:p:h")
            local python_bin = find_python_bin(root_dir)

            if python_bin:find("/", 1, true) then
                config.settings = vim.tbl_deep_extend("force", config.settings or {}, {
                    python = { pythonPath = python_bin },
                })
                params.initializationOptions = params.initializationOptions or {}
                params.initializationOptions.settings = vim.tbl_deep_extend(
                    "force",
                    params.initializationOptions.settings or {},
                    { python = { pythonPath = python_bin } }
                )
            end
        end,
    })
end

setup_pyright_venv()

return {
    name = "python",
    lsp = "pyright",
    treesitter = { "python" },
    dap = "python",
    formatter = function()
        return "ruff format " .. vim.fn.shellescape(vim.fn.expand("%:p"))
    end,
    runner = {
        run = function()
            local py = vim.fn.shellescape(find_python_bin(vim.fn.expand("%:p:h")))
            return py .. " " .. vim.fn.shellescape(vim.fn.expand("%:p"))
        end,
        test_cursor = function()
            local py = vim.fn.shellescape(find_python_bin(vim.fn.expand("%:p:h")))
            local file = vim.fn.shellescape(vim.fn.expand("%:p"))
            local word = vim.fn.shellescape(vim.fn.expand("<cword>"))
            return py .. " -m pytest " .. file .. " -k " .. word .. " -s"
        end,
        test_file = function()
            local py = vim.fn.shellescape(find_python_bin(vim.fn.expand("%:p:h")))
            return py .. " -m pytest " .. vim.fn.shellescape(vim.fn.expand("%:p")) .. " -s"
        end,
    },
    lsp_settings = {
        python = {
            analysis = {
                autoSearchPaths = true,
                useLibraryCodeForTypes = true,
                diagnosticMode = "workspace",
            },
        },
    },
}
