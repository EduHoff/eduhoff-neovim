local BUILD_MARKERS = {
    "pom.xml",
    "build.gradle",
    "build.gradle.kts",
    "settings.gradle",
    "settings.gradle.kts",
    ".project",
    ".classpath",
}

local function get_package_name(bufnr)
    local lines = vim.api.nvim_buf_get_lines(bufnr or 0, 0, 50, false)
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

local function has_build_system(root_dir)
    for _, marker in ipairs(BUILD_MARKERS) do
        if vim.fn.filereadable(root_dir .. "/" .. marker) == 1 then
            return true
        end
    end
    return false
end

local function detect_source_paths(root_dir, bufnr)
    root_dir = root_dir:gsub("/+$", "")
    local paths = {}

    if vim.fn.isdirectory(root_dir .. "/src/main/java") == 1 then
        table.insert(paths, "src/main/java")
        if vim.fn.isdirectory(root_dir .. "/src/test/java") == 1 then
            table.insert(paths, "src/test/java")
        end
        return paths
    end

    if vim.fn.isdirectory(root_dir .. "/src") == 1 then
        table.insert(paths, "src")
    end
    if vim.fn.isdirectory(root_dir .. "/test") == 1 then
        table.insert(paths, "test")
    end

    if #paths > 0 then
        return paths
    end

    if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
        local buf_name = vim.api.nvim_buf_get_name(bufnr)
        if buf_name ~= "" then
            local file_dir = vim.fn.fnamemodify(buf_name, ":p:h")
            local pkg = get_package_name(bufnr)
            local abs_src = resolve_source_root(file_dir, pkg):gsub("/+$", "")

            if abs_src == root_dir then
                return { "." }
            elseif abs_src:sub(1, #root_dir + 1) == root_dir .. "/" then
                return { abs_src:sub(#root_dir + 2) }
            end
        end
    end

    return { "." }
end

local function build_unmanaged_settings(root_dir, bufnr)
    return {
        project = {
            sourcePaths = detect_source_paths(root_dir, bufnr),
            outputPath = "bin",
            referencedLibraries = {
                "lib/**/*.jar",
                "libs/**/*.jar",
            },
        },
    }
end

local function setup_jdtls_unmanaged()
    vim.lsp.config("jdtls", {
        before_init = function(params, config)
            local root_dir = config.root_dir
            if not root_dir or has_build_system(root_dir) then
                return
            end

            local java_settings = build_unmanaged_settings(root_dir, vim.api.nvim_get_current_buf())

            config.settings = vim.tbl_deep_extend("force", config.settings or {}, {
                java = java_settings,
            })
            params.initializationOptions = params.initializationOptions or {}
            params.initializationOptions.settings = vim.tbl_deep_extend(
                "force",
                params.initializationOptions.settings or {},
                { java = java_settings }
            )
        end,
    })

    local attach_group = vim.api.nvim_create_augroup("jdtls_unmanaged_attach", { clear = true })
    vim.api.nvim_create_autocmd("LspAttach", {
        group = attach_group,
        callback = function(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            if not client or client.name ~= "jdtls" then
                return
            end

            local root_dir = client.config.root_dir
            if not root_dir or has_build_system(root_dir) then
                return
            end

            local buf_group = vim.api.nvim_create_augroup("jdtls_unmanaged_buf_" .. args.buf, { clear = true })
            vim.api.nvim_create_autocmd("BufWritePost", {
                group = buf_group,
                buffer = args.buf,
                callback = function()
                    if has_build_system(root_dir) then
                        return
                    end

                    local updated = build_unmanaged_settings(root_dir, args.buf)
                    local current = ((client.config.settings or {}).java or {}).project or {}

                    if not vim.deep_equal(current.sourcePaths, updated.project.sourcePaths) then
                        client.config.settings = vim.tbl_deep_extend("force", client.config.settings or {}, {
                            java = updated,
                        })
                        client:notify("workspace/didChangeConfiguration", {
                            settings = client.config.settings,
                        })
                    end
                end,
            })
        end,
    })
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

setup_jdtls_unmanaged()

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
