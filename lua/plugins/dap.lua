local languages = require("languages")

local debuggers = {}
for _, lang in ipairs(languages) do
    if lang.dap then
        table.insert(debuggers, lang.dap)
    end
end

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
            { "<F11>",      function() require("dap").step_into() end,         desc = "Debug: Step Into" },
            { "<F12>",      function() require("dap").step_out() end,          desc = "Debug: Step Out" },
            { "<leader>Db", function() require("dap").toggle_breakpoint() end, desc = "Debug: Toggle Breakpoint" },
            { "<leader>DB", function()
                require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: "))
            end, desc = "Debug: Conditional Breakpoint" },
            { "<leader>Dc", function() require("dap").continue() end,          desc = "Debug: Start / Continue" },
            { "<leader>Dt", function() require("dap").terminate() end,         desc = "Debug: Terminate" },
            { "<leader>Du", function() require("dapui").toggle() end,          desc = "Debug: Toggle UI" },
        },
        config = function()
            local dap = require("dap")
            local dapui = require("dapui")

            dapui.setup()
            require("nvim-dap-virtual-text").setup()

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
