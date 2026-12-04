vim.lsp.config("emmet_language_server", {
    filetypes = {
        "css",
        "html",
        "htmlangular",
        "javascriptreact",
        "less",
        "php",
        "sass",
        "scss",
        "typescriptreact",
    },
})

return {
    name = "web_emmet",
    lsp = "emmet_language_server",
    treesitter = {},
}
