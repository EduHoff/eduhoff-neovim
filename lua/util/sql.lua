local M = {}

local active_connections = {}

M.DB_ENGINES = {
    { id = "mariadb", label = "1. MariaDB", default_port = "3306" },
    { id = "mysql", label = "2. MySQL", default_port = "3306" },
    { id = "postgres", label = "3. PostgreSQL", default_port = "5432" },
    { id = "oracle", label = "4. Oracle Database", default_port = "1521" },
    { id = "sqlite", label = "5. SQLite", default_port = "" },
}

local MYSQL_SYSTEM_DBS = {
    information_schema = true,
    performance_schema = true,
    mysql = true,
    sys = true,
}

local function clear_prompt()
    vim.api.nvim_echo({}, false, {})
    vim.cmd("redraw")
end

local function show_float(title, lines)
    if not lines or #lines == 0 then
        vim.notify("No results found.", vim.log.levels.WARN)
        return
    end

    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].bufhidden = "wipe"

    local max_w = #title + 4
    for _, line in ipairs(lines) do
        if #line > max_w then
            max_w = #line
        end
    end

    local width = math.min(math.max(max_w + 4, 36), math.floor(vim.o.columns * 0.8))
    local height = math.min(#lines, math.floor(vim.o.lines * 0.7))

    local win = vim.api.nvim_open_win(buf, true, {
        relative = "editor",
        width = width,
        height = height,
        row = math.floor((vim.o.lines - height) / 2),
        col = math.floor((vim.o.columns - width) / 2),
        style = "minimal",
        border = "rounded",
        title = " " .. title .. " ",
        title_pos = "center",
    })

    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf, silent = true })
    vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = buf, silent = true })
    return win
end

function M.get_conn_key()
    local root = vim.fs.root(0, { ".git" })
    if root and root ~= "" then
        return root
    end
    local path = vim.api.nvim_buf_get_name(0)
    if path ~= "" then
        return vim.fn.fnamemodify(path, ":p:h")
    end
    return vim.fn.getcwd()
end

function M.resolve_client(engine)
    if engine == "mariadb" then
        if vim.fn.executable("mariadb") == 1 then
            return "mariadb"
        elseif vim.fn.executable("mysql") == 1 then
            return "mysql"
        end
    elseif engine == "mysql" then
        if vim.fn.executable("mysql") == 1 then
            return "mysql"
        elseif vim.fn.executable("mariadb") == 1 then
            return "mariadb"
        end
    elseif engine == "postgres" then
        return vim.fn.executable("psql") == 1 and "psql" or nil
    elseif engine == "oracle" then
        if vim.fn.executable("sql") == 1 then
            return "sql"
        elseif vim.fn.executable("sqlplus") == 1 then
            return "sqlplus"
        end
    elseif engine == "sqlite" then
        return vim.fn.executable("sqlite3") == 1 and "sqlite3" or nil
    end
    return nil
end

function M.format_conn_label(conn)
    if conn.engine == "sqlite" then
        return string.format("sqlite (%s)", conn.db_path)
    end
    local db_part = (conn.database and conn.database ~= "") and ("/" .. conn.database) or " (no database)"
    return string.format("%s (%s@%s:%s%s)", conn.engine, conn.user, conn.host, conn.port, db_part)
end

local function is_listable_server(conn)
    return conn and (conn.engine == "mariadb" or conn.engine == "mysql" or conn.engine == "postgres")
end

local function build_base_cmd(conn, opts)
    opts = opts or {}
    local bin = M.resolve_client(conn.engine)
    if not bin then
        return nil, "Client for " .. tostring(conn.engine) .. " is not installed."
    end

    if conn.engine == "mariadb" or conn.engine == "mysql" then
        local timeout = opts.timeout and (" --connect-timeout=" .. opts.timeout) or ""
        local flags = opts.flags and (" " .. opts.flags) or ""
        local db_arg = ""
        if opts.include_db and conn.database and conn.database ~= "" then
            db_arg = " " .. vim.fn.shellescape(conn.database)
        end

        return string.format(
            "MYSQL_PWD=%s %s%s%s -h %s -P %s -u %s%s",
            vim.fn.shellescape(conn.password or ""),
            bin,
            timeout,
            flags,
            vim.fn.shellescape(conn.host),
            vim.fn.shellescape(conn.port),
            vim.fn.shellescape(conn.user),
            db_arg
        ), nil
    end

    if conn.engine == "postgres" then
        local timeout = opts.timeout and ("PGCONNECT_TIMEOUT=" .. opts.timeout .. " ") or ""
        local flags = opts.flags and (" " .. opts.flags) or ""
        local db_name = opts.db_override
            or ((conn.database and conn.database ~= "") and conn.database or "postgres")

        return string.format(
            "PGPASSWORD=%s %s%s%s -h %s -p %s -U %s -d %s",
            vim.fn.shellescape(conn.password or ""),
            timeout,
            bin,
            flags,
            vim.fn.shellescape(conn.host),
            vim.fn.shellescape(conn.port),
            vim.fn.shellescape(conn.user),
            vim.fn.shellescape(db_name)
        ), nil
    end

    return nil, "Unsupported database engine: " .. tostring(conn.engine)
end

local function run_meta_query(conn, query, opts)
    opts = opts or {}
    local cmd
    local tab = vim.fn.shellescape("\t")

    if conn.engine == "mariadb" or conn.engine == "mysql" then
        local base, err = build_base_cmd(conn, {
            timeout = 2,
            flags = "-N -B",
            include_db = opts.include_db ~= false,
        })
        if not base then
            return nil, err
        end
        cmd = base .. " -e " .. vim.fn.shellescape(query)
    elseif conn.engine == "postgres" then
        local base, err = build_base_cmd(conn, {
            timeout = 2,
            flags = "-w -t -A -F " .. tab,
            db_override = opts.db_override,
        })
        if not base then
            return nil, err
        end
        cmd = base .. " -c " .. vim.fn.shellescape(query)
    elseif conn.engine == "sqlite" then
        local bin = M.resolve_client("sqlite")
        if not bin then
            return nil, "SQLite client (sqlite3) is not installed."
        end
        cmd = string.format(
            "%s -separator %s %s %s",
            bin,
            tab,
            vim.fn.shellescape(conn.db_path),
            vim.fn.shellescape(query)
        )
    elseif conn.engine == "oracle" then
        local bin = M.resolve_client("oracle")
        if not bin then
            return nil, "Oracle client (sql/sqlplus) is not installed."
        end
        local connect_str = string.format("%s/%s@%s:%s/%s", conn.user, conn.password or "", conn.host, conn.port, conn.database)
        local script = "SET HEADING OFF FEEDBACK OFF PAGESIZE 0 COLSEP '\t'\n" .. query .. "\nEXIT;\n"
        cmd = string.format("printf %s | %s -s %s", vim.fn.shellescape(script), bin, vim.fn.shellescape(connect_str))
    else
        return nil, "Unsupported database engine: " .. tostring(conn.engine)
    end

    local res = vim.system({ "sh", "-c", cmd }, { text = true }):wait()
    if res.code ~= 0 then
        local err_msg = vim.trim((res.stderr and res.stderr ~= "") and res.stderr or (res.stdout or ""))
        return nil, err_msg
    end

    local rows = {}
    for _, line in ipairs(vim.split(res.stdout or "", "\n", { trimempty = true })) do
        local trimmed = vim.trim(line)
        if trimmed ~= "" then
            table.insert(rows, trimmed)
        end
    end
    return rows, nil
end

local function prompt_input(prompt_text, default_val)
    clear_prompt()
    local suffix = (default_val and default_val ~= "") and (" [" .. default_val .. "]") or ""
    local ok, val = pcall(vim.fn.input, prompt_text .. suffix .. ": ")
    clear_prompt()
    if not ok or val == nil then
        return nil
    end
    val = vim.trim(val)
    if val == "" then
        return default_val or ""
    end
    return val
end

local function prompt_choice(lines, footer)
    clear_prompt()
    local text = table.concat(lines, "\n") .. "\n" .. (footer or "Choice: ")
    local ok, raw = pcall(vim.fn.input, text)
    clear_prompt()
    if not ok or not raw then
        return nil
    end
    raw = vim.trim(raw)
    if raw == "" then
        return nil
    end
    return tonumber(raw)
end

local function prompt_list(lines)
    clear_prompt()
    local choice = vim.fn.inputlist(lines)
    clear_prompt()
    return choice
end

function M.fetch_server_databases(conn)
    if conn.engine == "mariadb" or conn.engine == "mysql" then
        local rows, err = run_meta_query(conn, "SHOW DATABASES;", { include_db = false })
        if not rows then
            return nil, err
        end
        local dbs = {}
        for _, db in ipairs(rows) do
            if not MYSQL_SYSTEM_DBS[db] then
                table.insert(dbs, db)
            end
        end
        table.sort(dbs)
        return dbs, nil
    end

    if conn.engine == "postgres" then
        return run_meta_query(
            conn,
            "SELECT datname FROM pg_database WHERE datistemplate = false ORDER BY datname;",
            { db_override = "postgres" }
        )
    end

    return nil, "Database listing is not supported for " .. tostring(conn.engine)
end

function M.create_database_on_server(conn, db_name)
    if conn.engine == "mariadb" or conn.engine == "mysql" then
        local base, err = build_base_cmd(conn, { timeout = 2 })
        if not base then
            return false, err
        end
        local safe = db_name:gsub("`", "``")
        local sql = string.format("CREATE DATABASE IF NOT EXISTS `%s`;", safe)
        local out = vim.fn.system(base .. " -e " .. vim.fn.shellescape(sql) .. " 2>&1")
        if vim.v.shell_error ~= 0 then
            return false, vim.trim(out)
        end
        return true, nil
    end

    if conn.engine == "postgres" then
        local base, err = build_base_cmd(conn, { timeout = 2, flags = "-w -v ON_ERROR_STOP=1", db_override = "postgres" })
        if not base then
            return false, err
        end
        local safe = db_name:gsub('"', '""')
        local sql = string.format('CREATE DATABASE "%s";', safe)
        local out = vim.fn.system(base .. " -c " .. vim.fn.shellescape(sql) .. " 2>&1")
        if vim.v.shell_error ~= 0 then
            return false, vim.trim(out)
        end
        return true, nil
    end

    return false, "Creating databases is not supported for " .. tostring(conn.engine)
end

local function prompt_and_create_database(base_conn)
    if base_conn.engine == "sqlite" then
        local db_file = prompt_input("New SQLite database file", "database.db")
        if not db_file or db_file == "" then
            return nil
        end
        return {
            engine = "sqlite",
            db_path = vim.fn.expand(db_file),
        }
    end

    local db_name = prompt_input("New database name", nil)
    if not db_name or db_name == "" then
        vim.notify("Database creation cancelled.", vim.log.levels.WARN)
        return nil
    end

    local ok, err = M.create_database_on_server(base_conn, db_name)
    if not ok then
        vim.notify("Failed to create database:\n" .. (err or "Unknown error"), vim.log.levels.ERROR)
        return nil
    end

    vim.notify("Database '" .. db_name .. "' created.", vim.log.levels.INFO)
    local next_conn = vim.deepcopy(base_conn)
    next_conn.database = db_name
    return next_conn
end

local function pick_or_create_database(base_conn)
    local dbs, err = M.fetch_server_databases(base_conn)
    if not dbs then
        vim.notify("Failed to list databases:\n" .. (err or "Connection failed"), vim.log.levels.ERROR)
        return nil
    end

    local menu = {
        string.format("Databases on %s@%s:%s:", base_conn.user, base_conn.host, base_conn.port),
        "0. [+ Create new database]",
    }
    for i, db in ipairs(dbs) do
        table.insert(menu, string.format("%d. %s", i, db))
    end

    local no_db_idx = nil
    if base_conn.engine == "mariadb" or base_conn.engine == "mysql" then
        no_db_idx = #dbs + 1
        table.insert(menu, string.format("%d. [No database]", no_db_idx))
    end

    local choice = prompt_choice(menu, "Select database (0 = create, Enter = cancel): ")
    if choice == nil then
        return nil
    end

    if choice == 0 then
        return prompt_and_create_database(base_conn)
    end

    if choice >= 1 and choice <= #dbs then
        local next_conn = vim.deepcopy(base_conn)
        next_conn.database = dbs[choice]
        return next_conn
    end

    if no_db_idx and choice == no_db_idx then
        local next_conn = vim.deepcopy(base_conn)
        next_conn.database = ""
        return next_conn
    end

    return nil
end

function M.discover_local_connections()
    local found = {}
    local local_servers = {}
    local root = M.get_conn_key()

    local sqlite_files = vim.fs.find(function(name)
        return name:match("%.db$") or name:match("%.sqlite$") or name:match("%.sqlite3$")
    end, { path = root, type = "file", limit = 5 })

    for _, file in ipairs(sqlite_files) do
        table.insert(found, {
            label = "SQLite: " .. vim.fn.fnamemodify(file, ":~:."),
            conn = { engine = "sqlite", db_path = file },
        })
    end

    local probes = {}
    if M.resolve_client("postgres") then
        table.insert(probes, {
            engine = "postgres",
            host = "127.0.0.1",
            port = "5432",
            user = os.getenv("USER") or "postgres",
            password = "",
            title = "PostgreSQL",
        })
    end

    local my_bin = M.resolve_client("mariadb") or M.resolve_client("mysql")
    if my_bin then
        local my_engine = (my_bin == "mariadb") and "mariadb" or "mysql"
        table.insert(probes, {
            engine = my_engine,
            host = "127.0.0.1",
            port = "3306",
            user = os.getenv("USER") or "root",
            password = "",
            title = my_engine,
        })
    end

    for _, probe in ipairs(probes) do
        local base = {
            engine = probe.engine,
            host = probe.host,
            port = probe.port,
            user = probe.user,
            password = probe.password,
        }
        local dbs = M.fetch_server_databases(base)
        if dbs then
            table.insert(local_servers, base)
            for _, db in ipairs(dbs) do
                local c = vim.deepcopy(base)
                c.database = db
                table.insert(found, {
                    label = string.format("%s: %s (%s@%s:%s)", probe.title, db, base.user, base.host, base.port),
                    conn = c,
                })
            end
        end
    end

    return found, local_servers
end

local function prompt_engine()
    local labels = {}
    for _, engine in ipairs(M.DB_ENGINES) do
        table.insert(labels, engine.label)
    end

    local choice = prompt_list(vim.list_extend({ "Select database engine:" }, labels))
    if choice < 1 or choice > #M.DB_ENGINES then
        return nil
    end
    return M.DB_ENGINES[choice]
end

local function prompt_manual_connection()
    local engine = prompt_engine()
    if not engine then
        vim.notify("Database connection cancelled.", vim.log.levels.WARN)
        return nil
    end

    if engine.id == "sqlite" then
        local db_file = prompt_input("SQLite database file path", "database.db")
        if not db_file or db_file == "" then
            vim.notify("SQLite database path is required.", vim.log.levels.WARN)
            return nil
        end
        return {
            engine = "sqlite",
            db_path = vim.fn.expand(db_file),
        }
    end

    local host = prompt_input("Host / URL", "127.0.0.1")
    if not host then
        return nil
    end

    local port = prompt_input("Port", engine.default_port)
    if not port then
        return nil
    end

    local user = prompt_input("Username", os.getenv("USER") or "root")
    if not user or user == "" then
        vim.notify("Username is required.", vim.log.levels.WARN)
        return nil
    end

    clear_prompt()
    local ok_pwd, password = pcall(vim.fn.inputsecret, "Password (Enter for none): ")
    clear_prompt()
    if not ok_pwd then
        return nil
    end

    local base_conn = {
        engine = engine.id,
        host = host,
        port = port,
        database = "",
        user = user,
        password = password or "",
    }

    if engine.id == "oracle" then
        local service = prompt_input("Service / SID", nil)
        if not service or service == "" then
            vim.notify("Service name is required for Oracle.", vim.log.levels.WARN)
            return nil
        end
        base_conn.database = service
        return base_conn
    end

    return pick_or_create_database(base_conn)
end

function M.select_connection()
    local key = M.get_conn_key()
    local current = active_connections[key]
    local detected, local_servers = M.discover_local_connections()
    local create_target = is_listable_server(current) and current or local_servers[1]

    local conn
    if current or #detected > 0 then
        local options = {}
        local menu = { "Select database:" }

        if create_target then
            table.insert(menu, string.format("0. [+ Create new database on %s]", create_target.engine))
        else
            table.insert(menu, "0. [+ Create new SQLite database]")
        end

        if is_listable_server(current) then
            table.insert(options, {
                kind = "switch_current",
                label = string.format("[Switch database on %s@%s:%s]", current.user, current.host, current.port),
            })
        end

        for _, item in ipairs(detected) do
            table.insert(options, {
                kind = "direct",
                label = item.label,
                conn = item.conn,
            })
        end

        table.insert(options, {
            kind = "manual",
            label = "[Manual connection...]",
        })

        for i, opt in ipairs(options) do
            table.insert(menu, string.format("%d. %s", i, opt.label))
        end

        local choice = prompt_choice(menu, "Select (0 = create, Enter = cancel): ")
        if choice == nil then
            return nil
        end

        if choice == 0 then
            conn = prompt_and_create_database(create_target or { engine = "sqlite" })
        elseif choice >= 1 and choice <= #options then
            local selected = options[choice]
            if selected.kind == "switch_current" then
                conn = pick_or_create_database(current)
            elseif selected.kind == "direct" then
                conn = selected.conn
            elseif selected.kind == "manual" then
                conn = prompt_manual_connection()
            end
        end
    else
        conn = prompt_manual_connection()
    end

    if not conn then
        return nil
    end

    active_connections[key] = conn
    vim.notify("Active SQL connection: " .. M.format_conn_label(conn), vim.log.levels.INFO)
    return conn
end

function M.get_or_prompt_connection()
    local conn = active_connections[M.get_conn_key()]
    if conn then
        return conn
    end
    return M.select_connection()
end

local function ensure_database_selected(conn)
    if (conn.engine == "mariadb" or conn.engine == "mysql") and (not conn.database or conn.database == "") then
        local updated = pick_or_create_database(conn)
        if not updated or not updated.database or updated.database == "" then
            return nil
        end
        active_connections[M.get_conn_key()] = updated
        return updated
    end
    return conn
end

local function fetch_tables(conn)
    local query
    if conn.engine == "mariadb" or conn.engine == "mysql" then
        query = "SHOW TABLES;"
    elseif conn.engine == "postgres" then
        query = "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;"
    elseif conn.engine == "sqlite" then
        query = "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name;"
    elseif conn.engine == "oracle" then
        query = "SELECT table_name FROM user_tables ORDER BY table_name;"
    else
        return nil, "Unsupported database engine: " .. tostring(conn.engine)
    end

    return run_meta_query(conn, query)
end

function M.list_databases()
    local conn = M.get_or_prompt_connection()
    if not conn then
        return
    end

    if conn.engine == "sqlite" then
        show_float("SQLite Database", { conn.db_path })
        return
    end

    if conn.engine == "oracle" then
        local rows, err = run_meta_query(conn, "SELECT username FROM all_users ORDER BY username;")
        if not rows then
            vim.notify("Failed to list schemas:\n" .. (err or "Unknown error"), vim.log.levels.ERROR)
            return
        end
        show_float("Schemas (oracle)", rows)
        return
    end

    local dbs, err = M.fetch_server_databases(conn)
    if not dbs then
        vim.notify("Failed to list databases:\n" .. (err or "Unknown error"), vim.log.levels.ERROR)
        return
    end

    show_float("Databases (" .. conn.engine .. ")", dbs)
end

function M.list_tables()
    local conn = M.get_or_prompt_connection()
    if not conn then
        return
    end

    conn = ensure_database_selected(conn)
    if not conn then
        return
    end

    local tables, err = fetch_tables(conn)
    if not tables then
        vim.notify("Failed to list tables:\n" .. (err or "Unknown error"), vim.log.levels.ERROR)
        return
    end

    local title = conn.engine == "sqlite"
        and ("Tables (" .. vim.fn.fnamemodify(conn.db_path, ":t") .. ")")
        or ("Tables (" .. conn.database .. ")")
    show_float(title, tables)
end

function M.inspect_table_columns()
    local conn = M.get_or_prompt_connection()
    if not conn then
        return
    end

    conn = ensure_database_selected(conn)
    if not conn then
        return
    end

    local tables, err = fetch_tables(conn)
    if not tables then
        vim.notify("Failed to list tables:\n" .. (err or "Unknown error"), vim.log.levels.ERROR)
        return
    end
    if #tables == 0 then
        vim.notify("No tables found.", vim.log.levels.WARN)
        return
    end

    local menu = { "Select table to inspect columns:" }
    for i, tbl in ipairs(tables) do
        table.insert(menu, string.format("%d. %s", i, tbl))
    end

    local choice = prompt_choice(menu, "Table number (Enter = cancel): ")
    if not choice or choice < 1 or choice > #tables then
        return
    end

    local table_name = tables[choice]
    local safe_name = table_name:gsub("'", "''")
    local query

    if conn.engine == "mariadb" or conn.engine == "mysql" then
        query = string.format(
            "SELECT COLUMN_NAME, COLUMN_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = '%s' ORDER BY ORDINAL_POSITION;",
            safe_name
        )
    elseif conn.engine == "postgres" then
        query = string.format(
            "SELECT column_name, data_type FROM information_schema.columns WHERE table_schema = 'public' AND table_name = '%s' ORDER BY ordinal_position;",
            safe_name
        )
    elseif conn.engine == "sqlite" then
        query = string.format("SELECT name, type FROM pragma_table_info('%s');", safe_name)
    elseif conn.engine == "oracle" then
        query = string.format(
            "SELECT column_name, data_type FROM user_tab_columns WHERE table_name = UPPER('%s') ORDER BY column_id;",
            safe_name
        )
    end

    local rows, qerr = run_meta_query(conn, query)
    if not rows then
        vim.notify("Failed to inspect columns:\n" .. (qerr or "Unknown error"), vim.log.levels.ERROR)
        return
    end

    local parsed = {}
    local max_col = 0
    for _, row in ipairs(rows) do
        local col, col_type = row:match("^([^\t]+)\t*(.*)$")
        col = vim.trim(col or row)
        col_type = vim.trim(col_type or "")
        if #col > max_col then
            max_col = #col
        end
        table.insert(parsed, { col = col, col_type = col_type })
    end

    local formatted = {}
    for _, item in ipairs(parsed) do
        local pad = string.rep(" ", (max_col - #item.col) + 4)
        table.insert(formatted, item.col .. pad .. item.col_type)
    end

    show_float("Columns: " .. table_name, formatted)
end

function M.capture_visual_lines()
    local mode = vim.fn.mode()
    if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
        return nil
    end
    local start_line = vim.fn.line("v")
    local end_line = vim.fn.line(".")
    if start_line > end_line then
        start_line, end_line = end_line, start_line
    end
    return vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)
end

function M.get_inline_sql_lines()
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local cur = vim.api.nvim_win_get_cursor(0)[1]
    local total = #lines
    if total == 0 then
        return {}
    end

    local delim_start = nil
    for i = cur, 1, -1 do
        local d = lines[i]:match("^%s*[Dd][Ee][Ll][Ii][Mm][Ii][Tt][Ee][Rr]%s+(%S+)")
        if d then
            if d ~= ";" then
                delim_start = i
            end
            break
        end
    end

    if delim_start then
        local delim_end = total
        for i = delim_start + 1, total do
            local d = lines[i]:match("^%s*[Dd][Ee][Ll][Ii][Mm][Ii][Tt][Ee][Rr]%s+(%S+)")
            if d == ";" then
                delim_end = i
                break
            end
        end
        if cur <= delim_end then
            return vim.list_slice(lines, delim_start, delim_end)
        end
    end

    local start_line = cur
    while start_line > 1 do
        local prev = vim.trim(lines[start_line - 1])
        if prev:match(";%s*$") or prev:match("^%s*[Dd][Ee][Ll][Ii][Mm][Ii][Tt][Ee][Rr]%s+") then
            break
        end
        start_line = start_line - 1
    end

    local end_line = cur
    while end_line < total do
        local curr = vim.trim(lines[end_line])
        if curr:match(";%s*$") then
            break
        end
        end_line = end_line + 1
    end

    return vim.list_slice(lines, start_line, end_line)
end

function M.write_temp_sql(lines)
    local tmp_path = vim.fn.tempname() .. ".sql"
    local f = io.open(tmp_path, "w")
    if not f then
        vim.notify("Failed to create temporary SQL file.", vim.log.levels.ERROR)
        return nil
    end
    f:write(table.concat(lines, "\n") .. "\n")
    f:close()
    return tmp_path
end

function M.build_exec_command(conn, sql_file)
    local esc_sql = vim.fn.shellescape(sql_file)

    if conn.engine == "mariadb" or conn.engine == "mysql" then
        local base, err = build_base_cmd(conn, { flags = "--table", include_db = true })
        if not base then
            vim.notify(err, vim.log.levels.ERROR)
            return nil
        end
        return base .. " < " .. esc_sql
    end

    if conn.engine == "postgres" then
        local base, err = build_base_cmd(conn)
        if not base then
            vim.notify(err, vim.log.levels.ERROR)
            return nil
        end
        return base .. " -f " .. esc_sql
    end

    if conn.engine == "oracle" then
        local bin = M.resolve_client("oracle")
        if not bin then
            vim.notify("Oracle client (sql/sqlplus) is not installed.", vim.log.levels.ERROR)
            return nil
        end
        local connect_str = string.format("%s/%s@%s:%s/%s", conn.user, conn.password or "", conn.host, conn.port, conn.database)
        return string.format("%s -s %s @%s", bin, vim.fn.shellescape(connect_str), esc_sql)
    end

    if conn.engine == "sqlite" then
        local bin = M.resolve_client("sqlite")
        if not bin then
            vim.notify("SQLite client (sqlite3) is not installed.", vim.log.levels.ERROR)
            return nil
        end
        return string.format("sqlite3 -header -table %s < %s", vim.fn.shellescape(conn.db_path), esc_sql)
    end

    vim.notify("Unsupported database engine: " .. tostring(conn.engine), vim.log.levels.ERROR)
    return nil
end

function M.execute_sql(mode)
    local visual_lines = M.capture_visual_lines()
    local lines

    if mode == "prompt" then
        local first_label = visual_lines and "1. Run selection" or "1. Run script"
        local choice = prompt_list({
            "SQL Mode (Enter = #1):",
            first_label,
            "2. Run inline",
        })
        if choice == 0 or choice == 1 then
            lines = visual_lines or vim.api.nvim_buf_get_lines(0, 0, -1, false)
        elseif choice == 2 then
            lines = M.get_inline_sql_lines()
        else
            return nil
        end
    elseif mode == "selection" then
        lines = visual_lines or vim.api.nvim_buf_get_lines(0, 0, -1, false)
    elseif mode == "cursor" then
        lines = M.get_inline_sql_lines()
    else
        lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    end

    local joined = vim.trim(table.concat(lines, "\n"))
    if joined == "" then
        vim.notify("No SQL statement to execute.", vim.log.levels.WARN)
        return nil
    end

    local conn = M.get_or_prompt_connection()
    if not conn then
        return nil
    end

    local sql_file = M.write_temp_sql(lines)
    if not sql_file then
        return nil
    end

    vim.notify("Running SQL on " .. M.format_conn_label(conn) .. "...", vim.log.levels.INFO)
    return M.build_exec_command(conn, sql_file)
end

return M
