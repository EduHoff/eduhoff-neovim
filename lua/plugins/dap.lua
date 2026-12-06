return {
    {
        "mfussenegger/nvim-dap",
        dependencies = {
            "williamboman/mason.nvim",
            "jay-babu/mason-nvim-dap.nvim",
            "rcarriga/nvim-dap-ui",
            "nvim-neotest/nvim-nio",
            "theHamsta/nvim-dap-virtual-text",
        },
        keys = {
            { "<F5>",       function() require("dap").continue() end,          desc = "Debug: Start / Continue" },
            { "<F10>",      function() require("dap").step_over() end,         desc = "Debug: Step Over" },
            { "<S-F10>",    function() require("dap").step_back() end,         desc = "Debug: Step Back (if supported)" },
            { "<F11>",      function() require("dap").step_into() end,         desc = "Debug: Step Into" },
            { "<F12>",      function() require("dap").step_out() end,          desc = "Debug: Step Out" },

            { "<leader>Db", function() require("dap").toggle_breakpoint() end, desc = "Debug: Toggle Breakpoint" },
            { "<leader>DB", function()
                require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
            end, desc = "Debug: Conditional Breakpoint" },
            { "<leader>Dc", function() require("dap").continue() end,          desc = "Debug: Start / Continue" },
            { "<leader>Dp", function() require("dap").step_back() end,         desc = "Debug: Step Back (if supported)" },
            { "<leader>Dg", function() require("dap").goto_() end,             desc = "Debug: Jump to Cursor Line" },
            { "<leader>Df", function() require("dap").restart_frame() end,     desc = "Debug: Restart Current Function" },
            { "<leader>Dr", function() require("dap").restart() end,           desc = "Debug: Restart Session" },
            { "<leader>Dt", function() require("dap").terminate() end,         desc = "Debug: Terminate" },
            { "<leader>Du", function() require("dapui").toggle() end,          desc = "Debug: Toggle UI" },

            {
                "<leader>De",
                function() require("dapui").eval() end,
                mode = { "n", "v" },
                desc = "Debug: Eval Variable / Selection",
            },
            {
                "<leader>Ds",
                function()
                    require("dapui").float_element("scopes", {
                        enter = true,
                        width = math.floor(vim.o.columns * 0.8),
                        height = math.floor(vim.o.lines * 0.8),
                        position = "center",
                    })
                end,
                desc = "Debug: Float Scopes (Full View)",
            },
        },
        config = function()
            local languages = require("languages")
            local debuggers = {}
            for _, lang in ipairs(languages) do
                if lang.dap then
                    table.insert(debuggers, lang.dap)
                end
            end

            local dap = require("dap")
            local dapui = require("dapui")

            dapui.setup({
                render = {
                    max_type_length = 0,
                    max_value_lines = 100,
                },
                layouts = {
                    {
                        elements = {
                            { id = "scopes", size = 0.45 },
                            { id = "watches", size = 0.20 },
                            { id = "stacks", size = 0.20 },
                            { id = "breakpoints", size = 0.15 },
                        },
                        size = math.max(48, math.floor(vim.o.columns * 0.30)),
                        position = "left",
                    },
                    {
                        elements = {
                            { id = "repl", size = 0.5 },
                            { id = "console", size = 0.5 },
                        },
                        size = math.max(10, math.floor(vim.o.lines * 0.25)),
                        position = "bottom",
                    },
                },
                floating = {
                    max_height = 0.8,
                    max_width = 0.8,
                    border = "rounded",
                    mappings = {
                        close = { "q", "<Esc>" },
                    },
                },
            })

            vim.api.nvim_create_autocmd("FileType", {
                pattern = { "dapui_scopes", "dapui_watches", "dapui_stacks", "dapui_hover", "dap-repl" },
                callback = function(args)
                    vim.schedule(function()
                        if vim.api.nvim_buf_is_valid(args.buf) then
                            for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
                                vim.wo[win].wrap = true
                                vim.wo[win].linebreak = true
                            end
                        end
                    end)
                end,
            })

            require("nvim-dap-virtual-text").setup({
                virt_text_pos = "eol",
                commented = true,
            })

            require("mason-nvim-dap").setup({
                ensure_installed = debuggers,
                handlers = {},
            })

            for _, lang in ipairs(languages) do
                if lang.dap_configurations then
                    local filetypes = lang.filetypes or { lang.name }
                    for _, ft in ipairs(filetypes) do
                        dap.configurations[ft] = lang.dap_configurations
                    end
                end
            end

            dap.listeners.before.attach.dapui_config = function() dapui.open() end
            dap.listeners.before.launch.dapui_config = function() dapui.open() end
            dap.listeners.before.event_terminated.dapui_config = function() dapui.close() end
            dap.listeners.before.event_exited.dapui_config = function() dapui.close() end

            vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DiagnosticError" })
            vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DiagnosticWarn" })
            vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DiagnosticOk", linehl = "Visual" })
        end,
    },
}
