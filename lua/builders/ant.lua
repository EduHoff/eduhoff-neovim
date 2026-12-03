return {
    name = "Ant",
    filetypes = { "java", "xml" },
    markers = { "build.xml" },
    get_actions = function(root_dir)
        local actions = {}
        local f = io.open(root_dir .. "/build.xml", "r")
        if not f then
            return { { label = "Default target (ant)", cmd = "ant" } }
        end

        local content = f:read("*a") or ""
        f:close()

        local default_target = content:match("<project[^>]-default%s*=%s*[\"']([^\"']+)[\"']")
        table.insert(actions, {
            label = default_target and ("Default (" .. default_target .. ")") or "Default target (ant)",
            cmd = "ant",
        })

        local seen = {}
        for target in content:gmatch("<target[^>]-name%s*=%s*[\"']([^\"']+)[\"']") do
            if not target:match("^%-") and not seen[target] then
                seen[target] = true
                table.insert(actions, {
                    label = "ant " .. target,
                    cmd = "ant " .. vim.fn.shellescape(target),
                })
            end
        end

        return actions
    end,
}
