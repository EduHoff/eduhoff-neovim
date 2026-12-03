return {
    name = "CMake",
    priority = 10,
    markers = { "CMakeLists.txt" },
    filetypes = { "c", "cpp" },
    get_actions = function(root_dir)
        local actions = {
            {
                label = "cmake: Configure (export compile_commands.json)",
                cmd = "cmake -B build -DCMAKE_EXPORT_COMPILE_COMMANDS=ON && ln -sf build/compile_commands.json compile_commands.json",
            },
            {
                label = "cmake: Build all",
                cmd = "cmake --build build",
            },
        }

        local cmake_file = root_dir .. "/CMakeLists.txt"
        if vim.fn.filereadable(cmake_file) == 1 then
            for _, line in ipairs(vim.fn.readfile(cmake_file)) do
                local target = line:match("^%s*add_executable%s*%(([%w_%-]+)")
                if target then
                    table.insert(actions, {
                        label = "cmake: Build & Run -> " .. target,
                        cmd = string.format("cmake --build build --target %s && ./build/%s", target, target),
                    })
                end
            end
        end

        table.insert(actions, { label = "cmake: Clean", cmd = "cmake --build build --target clean" })
        return actions
    end,
}
