local sql = require("util.sql")

vim.api.nvim_create_user_command("SqlConnect", function()
    sql.select_connection()
end, { desc = "Set or switch active SQL database connection" })

vim.keymap.set("n", "<leader>sd", sql.list_databases, { desc = "SQL: List databases" })
vim.keymap.set("n", "<leader>st", sql.list_tables, { desc = "SQL: List tables" })
vim.keymap.set("n", "<leader>sc", sql.inspect_table_columns, { desc = "SQL: Inspect table columns" })
vim.keymap.set("n", "<leader>sx", sql.select_connection, { desc = "SQL: Change connection" })

return {
    name = "sql",
    filetypes = { "sql" },
    lsp = nil,
    treesitter = { "sql" },
    runner = {
        run = function()
            return sql.execute_sql("prompt")
        end,
        test_file = function()
            return sql.execute_sql("selection")
        end,
        test_cursor = function()
            return sql.execute_sql("cursor")
        end,
    },
}
