local function read_file(path)
    local f = io.open(path, "r")
    if not f then
        return ""
    end
    local content = f:read("*a")
    f:close()
    return content or ""
end

local function get_gradle_cmd(root_dir)
    local gradlew = root_dir .. "/gradlew"
    if vim.fn.executable(gradlew) == 1 then
        return "./gradlew"
    elseif vim.fn.filereadable(gradlew) == 1 then
        return "sh ./gradlew"
    end
    return "gradle"
end

return {
    name = "Gradle",
    filetypes = { "java", "groovy", "kotlin" },
    markers = { "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts" },
    get_actions = function(root_dir)
        local gradle = get_gradle_cmd(root_dir)
        local build_script = read_file(root_dir .. "/build.gradle") .. "\n" .. read_file(root_dir .. "/build.gradle.kts")
        local is_spring_boot = build_script:find("spring%-boot") ~= nil
            or build_script:find("org%.springframework%.boot") ~= nil

        local actions = {}

        if is_spring_boot then
            table.insert(actions, {
                label = "Spring Boot: Run (bootRun)",
                cmd = gradle .. " bootRun",
            })
        else
            table.insert(actions, {
                label = "Run (gradle run)",
                cmd = gradle .. " run",
            })
        end

        table.insert(actions, { label = "Test (gradle test)", cmd = gradle .. " test" })
        table.insert(actions, { label = "Build (gradle build)", cmd = gradle .. " build" })
        table.insert(actions, { label = "Clean & Build", cmd = gradle .. " clean build" })
        table.insert(actions, { label = "Assemble (skip tests)", cmd = gradle .. " assemble" })

        return actions
    end,
}
