return {
    name = "Docker",
    priority = 40,
    markers = {
        "compose.yml",
        "compose.yaml",
        "docker-compose.yml",
        "docker-compose.yaml",
        "Dockerfile",
    },
    filetypes = { "dockerfile", "yaml.docker-compose" },
    get_actions = function(root_dir)
        if vim.fn.executable("docker") ~= 1 then
            vim.notify("Docker is not installed.", vim.log.levels.ERROR)
            return {}
        end

        local actions = {}
        local has_compose = false
        for _, name in ipairs({ "compose.yml", "compose.yaml", "docker-compose.yml", "docker-compose.yaml" }) do
            if vim.fn.filereadable(root_dir .. "/" .. name) == 1 then
                has_compose = true
                break
            end
        end

        if has_compose then
            table.insert(actions, { label = "docker compose up", cmd = "docker compose up" })
            table.insert(actions, { label = "docker compose up --build", cmd = "docker compose up --build" })
            table.insert(actions, { label = "docker compose up -d", cmd = "docker compose up -d" })
            table.insert(actions, { label = "docker compose down", cmd = "docker compose down" })
            table.insert(actions, { label = "docker compose logs -f", cmd = "docker compose logs -f" })
        end

        if vim.fn.filereadable(root_dir .. "/Dockerfile") == 1 then
            local image = vim.fn.fnamemodify(root_dir, ":t"):lower():gsub("[^%w_%-]", "-")
            table.insert(actions, {
                label = "docker build -t " .. image .. " .",
                cmd = "docker build -t " .. vim.fn.shellescape(image) .. " .",
            })
            table.insert(actions, {
                label = "docker run --rm -it " .. image,
                cmd = "docker run --rm -it " .. vim.fn.shellescape(image),
            })
        end

        return actions
    end,
}
