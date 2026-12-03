local function get_package_name()
    local lines = vim.api.nvim_buf_get_lines(0, 0, 50, false)
    for _, line in ipairs(lines) do
        local pkg = line:match("^%s*package%s+([%w_.]+)%s*;")
        if pkg then
            return pkg
        end
    end
    return nil
end

local function get_fqcn()
    local class_name = vim.fn.expand("%:t:r")
    local pkg = get_package_name()
    return pkg and (pkg .. "." .. class_name) or class_name
end

local function get_method_under_cursor()
    local cursor_line = vim.fn.line(".")
    for lnum = cursor_line, 1, -1 do
        local line = vim.fn.getline(lnum)
        local method = line:match("void%s+([%w_]+)%s*%(")
        if method then
            return method
        end
    end
    return nil
end

local function resolve_source_root(file_dir, pkg)
    if not pkg then
        return file_dir
    end
    local suffix = "/" .. pkg:gsub("%.", "/")
    if file_dir:sub(-#suffix) == suffix then
        return file_dir:sub(1, -#suffix - 1)
    end
    return file_dir
end

local function run_javac()
    if vim.fn.executable("javac") ~= 1 or vim.fn.executable("java") ~= 1 then
        vim.notify("JDK (javac/java) is not installed.", vim.log.levels.ERROR)
        return nil
    end

    local file_path = vim.fn.expand("%:p")
    local file_dir = vim.fn.expand("%:p:h")
    local pkg = get_package_name()
    local fqcn = get_fqcn()
    local src_root = resolve_source_root(file_dir, pkg)

    local work_dir = file_dir
    local out_dir = vim.fn.stdpath("cache") .. "/javac"
    if vim.fn.fnamemodify(src_root, ":t") == "src" then
        work_dir = vim.fn.fnamemodify(src_root, ":h")
        out_dir = work_dir .. "/bin"
    end

    return string.format(
        "cd %s && mkdir -p %s && javac -d %s -sourcepath %s %s && java -cp %s %s",
        vim.fn.shellescape(work_dir),
        vim.fn.shellescape(out_dir),
        vim.fn.shellescape(out_dir),
        vim.fn.shellescape(src_root),
        vim.fn.shellescape(file_path),
        vim.fn.shellescape(out_dir),
        vim.fn.shellescape(fqcn)
    )
end

local function run_java_test(single_method)
    local class_name = vim.fn.expand("%:t:r")
    local fqcn = get_fqcn()
    local method = single_method and get_method_under_cursor() or nil

    if single_method and not method then
        vim.notify("No test method found above cursor.", vim.log.levels.WARN)
        return nil
    end

    local maven_root = vim.fs.root(0, { "pom.xml" })
    if maven_root then
        local mvn = vim.fn.executable(maven_root .. "/mvnw") == 1 and "./mvnw"
            or (vim.fn.filereadable(maven_root .. "/mvnw") == 1 and "sh ./mvnw" or "mvn")
        local target = method and (class_name .. "#" .. method) or class_name
        return string.format(
            "cd %s && %s test -Dtest=%s",
            vim.fn.shellescape(maven_root),
            mvn,
            vim.fn.shellescape(target)
        )
    end

    local gradle_root = vim.fs.root(0, { "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts" })
    if gradle_root then
        local gradle = vim.fn.executable(gradle_root .. "/gradlew") == 1 and "./gradlew"
            or (vim.fn.filereadable(gradle_root .. "/gradlew") == 1 and "sh ./gradlew" or "gradle")
        local target = method and (fqcn .. "." .. method) or fqcn
        return string.format(
            "cd %s && %s test --tests %s",
            vim.fn.shellescape(gradle_root),
            gradle,
            vim.fn.shellescape(target)
        )
    end

    vim.notify("Tests require a Maven (pom.xml) or Gradle (build.gradle) project.", vim.log.levels.WARN)
    return nil
end

return {
    name = "java",
    filetypes = { "java" },
    lsp = "jdtls",
    treesitter = { "java" },
    runner = {
        run = run_javac,
        test_file = function() return run_java_test(false) end,
        test_cursor = function() return run_java_test(true) end,
    },
}
