return {
    name = "rust",
    lsp = "rust_analyzer",
    treesitter = { "rust" },
    dap = "codelldb",
    formatter = "cargo fmt",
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
                    "-W", "clippy::pedantic",
                    "-W", "clippy::implicit_clone",
                    "-W", "clippy::redundant_clone",
                    "-W", "clippy::missing_const_for_fn",
                    "-A", "clippy::unused_async",
                    "-A", "clippy::missing_errors_doc",
                    "-A", "clippy::missing_panics_doc",
                    "-A", "clippy::too_many_lines",
                    "-A", "clippy::too_many_arguments",
                    "-A", "clippy::similar_names",
                    "-A", "clippy::must_use_candidate",
                    "-A", "clippy::module_name_repetitions",
                    "-A", "clippy::match_same_arms",
                    "-A", "clippy::expect_used",
                    "-F", "clippy::unwrap_used",
                    "-D", "clippy::panic",
                    "-D", "clippy::indexing_slicing",
                    "-D", "clippy::clone_on_ref_ptr",
                    "-D", "clippy::rc_buffer",
                    "-D", "clippy::rc_mutex",
                    "-D", "clippy::wildcard_imports",
                },
            },
        },
    },
}
