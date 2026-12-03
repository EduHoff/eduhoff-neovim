local function read_file(path)
    local f = io.open(path, "r")
    if not f then
        return ""
    end
    local content = f:read("*a")
    f:close()
    return content or ""
end

local function get_mvn_cmd(root_dir)
    local mvnw = root_dir .. "/mvnw"
    if vim.fn.executable(mvnw) == 1 then
        return "./mvnw"
    elseif vim.fn.filereadable(mvnw) == 1 then
        return "sh ./mvnw"
    end
    return "mvn"
end

local function get_current_fqcn()
    if vim.bo.filetype ~= "java" then
        return nil
    end
    local class_name = vim.fn.expand("%:t:r")
    for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, 50, false)) do
        local pkg = line:match("^%s*package%s+([%w_.]+)%s*;")
        if pkg then
            return pkg .. "." .. class_name
        end
    end
    return class_name
end

return {
    name = "Maven",
    filetypes = { "java", "xml" },
    markers = { "pom.xml" },
    get_actions = function(root_dir)
        local mvn = get_mvn_cmd(root_dir)
        local pom = read_file(root_dir .. "/pom.xml")
        local is_spring_boot = pom:find("spring%-boot") ~= nil

        local actions = {}

        if is_spring_boot then
            table.insert(actions, {
                label = "Spring Boot: Run (spring-boot:run)",
                cmd = mvn .. " spring-boot:run",
            })
        end

        local fqcn = get_current_fqcn()
        if fqcn then
            table.insert(actions, {
                label = "Run current class (" .. fqcn .. ")",
                cmd = mvn .. " compile org.codehaus.mojo:exec-maven-plugin:java -Dexec.mainClass=" .. vim.fn.shellescape(fqcn),
            })
        end

        table.insert(actions, { label = "Test (mvn test)", cmd = mvn .. " test" })
        table.insert(actions, { label = "Package (mvn package)", cmd = mvn .. " package" })
        table.insert(actions, { label = "Clean & Package (skip tests)", cmd = mvn .. " clean package -DskipTests" })
        table.insert(actions, { label = "Compile (mvn compile)", cmd = mvn .. " compile" })

        return actions
    end,
}
