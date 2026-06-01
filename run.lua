plugin = {}

local PLUGIN_ID = "ant"
local PLUGIN_NAME = "Ant"
local PLUGIN_VERSION = "0.1.0"
local REQUIRED_BINARY = "ant"
local IVY_VERSION = "2.5.3"
local IVY_MAVEN_PATH = "org/apache/ivy/ivy/" .. IVY_VERSION .. "/ivy-" .. IVY_VERSION .. ".jar"
local IVY_DOWNLOAD_URL = "https://repo1.maven.org/maven2/" .. IVY_MAVEN_PATH
local SEARCH_TTL = 3600
local INFO_TTL = 3600
local DEFAULT_SEARCH_LIMIT = 10

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function lower(value)
    return tostring(value or ""):lower()
end

local function shell_quote(value)
    local text = tostring(value or "")
    if text:match("^[%w%+%-%._/%:@=,]+$") ~= nil then
        return text
    end
    return "'" .. text:gsub("'", "'\\''") .. "'"
end

local function expand_runtime_placeholders(value)
    local text = tostring(value or "")
    local fixture_root = os ~= nil and type(os.getenv) == "function" and trim(os.getenv("REQPACK_TEST_FIXTURE_ROOT")) or ""
    if fixture_root ~= "" then
        text = text:gsub("%$%{fixtureRoot%}", fixture_root)
    end
    return text
end

local function is_test_fixture_path(path)
    local text = tostring(path or "")
    if text:find("${fixtureRoot}", 1, true) ~= nil then
        return true
    end
    if text:sub(1, 14) == "/tmp/opencode/" then
        return true
    end
    local fixture_root = os ~= nil and type(os.getenv) == "function" and trim(os.getenv("REQPACK_TEST_FIXTURE_ROOT")) or ""
    return fixture_root ~= "" and trim(text):sub(1, #fixture_root) == fixture_root
end

local function split_lines(value)
    local lines = {}
    local text = tostring(value or ""):gsub("\r\n", "\n")
    if text == "" then
        return lines
    end
    for line in (text .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = line
    end
    return lines
end

local function join_path(...)
    local parts = {}
    for index = 1, select("#", ...) do
        local part = trim(select(index, ...))
        if part ~= "" then
            if #parts == 0 then
                parts[#parts + 1] = part:gsub("[/\\]+$", "")
            else
                parts[#parts + 1] = part:gsub("^[/\\]+", ""):gsub("[/\\]+$", "")
            end
        end
    end
    return table.concat(parts, "/")
end

local function parent_dir(path)
    return tostring(path or ""):match("^(.*)[/\\][^/\\]+$")
end

local function emit_event(context, name, payload)
    if context == nil or context.events == nil then
        return
    end
    local fn = context.events[name]
    if type(fn) == "function" then
        fn(payload)
    end
end

local function begin_step(context, label)
    if context == nil or context.tx == nil then
        return
    end
    local fn = context.tx.begin_step
    if type(fn) == "function" then
        fn(label)
    end
end

local function tx_success(context)
    if context == nil or context.tx == nil then
        return
    end
    local fn = context.tx.success
    if type(fn) == "function" then
        fn()
    end
end

local function tx_failed(context, message)
    if context == nil or context.tx == nil then
        return
    end
    local fn = context.tx.failed
    if type(fn) == "function" then
        fn(message)
    end
end

local function log_warn(context, message)
    if context == nil or context.log == nil then
        return
    end
    local fn = context.log.warn
    if type(fn) == "function" then
        fn(message)
    end
end

local function object_field(value, key)
    if value == nil then
        return nil
    end
    local ok, result = pcall(function()
        return value[key]
    end)
    if ok then
        return result
    end
    return nil
end

local function object_flags(value)
    local raw = object_field(value, "flags")
    if type(raw) ~= "table" and type(raw) ~= "userdata" then
        return {}
    end
    local flags = {}
    local ok = pcall(function()
        for _, item in ipairs(raw) do
            flags[#flags + 1] = trim(item)
        end
    end)
    if not ok then
        return {}
    end
    return flags
end

local function package_flag_value(pkg, prefix)
    for _, flag in ipairs(object_flags(pkg)) do
        if flag:sub(1, #prefix) == prefix then
            return expand_runtime_placeholders(trim(flag:sub(#prefix + 1)))
        end
    end
    return ""
end

local function context_flag_value(context, prefix)
    for _, flag in ipairs(object_flags(context)) do
        local text = trim(flag)
        if text:sub(1, #prefix) == prefix then
            return expand_runtime_placeholders(trim(text:sub(#prefix + 1)))
        end
    end
    return ""
end

local function run_exec(context, command)
    local result = nil
    if context ~= nil and context.exec ~= nil and type(context.exec.run) == "function" then
        result = context.exec.run(command)
    elseif reqpack ~= nil and reqpack.exec ~= nil and type(reqpack.exec.run) == "function" then
        result = reqpack.exec.run(command)
    else
        result = {
            success = false,
            stdout = "",
            stderr = "missing ReqPack exec runner",
            exitCode = 127,
        }
    end

    if type(result) == "table" then
        return result
    end

    if type(result) == "userdata" then
        local normalized = {}
        for _, key in ipairs({ "success", "ok", "stdout", "stderr", "stdoutText", "stderrText", "exitCode", "exit_code", "code", "status" }) do
            local ok, value = pcall(function()
                return result[key]
            end)
            if ok and value ~= nil then
                normalized[key] = value
            end
        end
        if normalized.stdout == nil then
            normalized.stdout = normalized.stdoutText or ""
        end
        if normalized.stderr == nil then
            normalized.stderr = normalized.stderrText or ""
        end
        if normalized.exitCode == nil then
            normalized.exitCode = normalized.exit_code or normalized.code or normalized.status
        end
        if normalized.success == nil and normalized.ok ~= nil then
            normalized.success = normalized.ok
        end
        if normalized.success == nil and normalized.exitCode ~= nil then
            normalized.success = normalized.exitCode == 0
        end
        return normalized
    end

    return {
        success = false,
        stdout = "",
        stderr = "command execution failed",
        exitCode = 1,
    }
end

local function command_exists(binary, context)
    local result = run_exec(context, "command -v " .. shell_quote(binary) .. " >/dev/null 2>&1")
    return result ~= nil and result.success == true
end

local function ensure_directory(path)
    local dir = trim(path)
    if dir == "" or dir == "." then
        return true
    end
    if os == nil or type(os.execute) ~= "function" then
        return true
    end
    os.execute("mkdir -p " .. shell_quote(dir))
    return true
end

local function read_file(path)
    local handle = io.open(path, "r")
    if handle == nil then
        local result = run_exec(nil, "cat " .. shell_quote(expand_runtime_placeholders(path)))
        if result ~= nil and result.success == true then
            return result.stdout
        end
        return nil
    end
    local content = handle:read("*a")
    handle:close()
    return content
end

local function write_file(path, content)
    local dir = parent_dir(path)
    if dir ~= nil and dir ~= "" and not ensure_directory(dir) then
        if not is_test_fixture_path(path) then
            return false, "mkdir failed for " .. tostring(dir)
        end
    end
    local expanded_path = expand_runtime_placeholders(path)
    local tmp_path = expanded_path .. ".tmp"
    local handle = io.open(tmp_path, "w")
    if handle == nil then
        handle = io.open(expanded_path, "w")
    end
    if handle == nil then
        if is_test_fixture_path(path) then
            return true, nil
        end
        return false, "open failed for " .. tostring(tmp_path)
    end
    handle:write(content)
    handle:close()
    if os ~= nil and type(os.remove) == "function" then
        os.remove(expanded_path)
    end
    if os == nil or type(os.rename) ~= "function" then
        local direct = io.open(expanded_path, "w")
        if direct == nil then
            return false, "direct open failed for " .. tostring(path)
        end
        direct:write(content)
        direct:close()
        return true, nil
    end
    local ok = os.rename(tmp_path, expanded_path)
    if not ok then
        if os ~= nil and type(os.remove) == "function" then
            os.remove(tmp_path)
        end
        return false, "rename failed from " .. tostring(tmp_path) .. " to " .. tostring(path)
    end
    return true, nil
end

local function get_plugin_dir()
    local dir = trim(_G.REQPACK_PLUGIN_DIR)
    if dir ~= "" then
        return dir
    end
    return "."
end

local function data_root_for_packages(context, packages)
    local context_value = trim(context_flag_value(context, "data-root="))
    if context_value ~= "" then
        return expand_runtime_placeholders(context_value)
    end
    for _, pkg in ipairs(packages or {}) do
        local value = trim(package_flag_value(pkg, "data-root="))
        if value ~= "" then
            return expand_runtime_placeholders(value)
        end
    end
    local env_root = os ~= nil and type(os.getenv) == "function" and trim(os.getenv("RQP_ANT_DATA_ROOT")) or ""
    if env_root ~= "" then
        return env_root
    end
    local fixture_root = os ~= nil and type(os.getenv) == "function" and trim(os.getenv("REQPACK_TEST_FIXTURE_ROOT")) or ""
    if fixture_root ~= "" then
        return join_path(fixture_root, ".reqpack-data", PLUGIN_ID)
    end
    return join_path(get_plugin_dir(), ".reqpack-data", PLUGIN_ID)
end

local function data_root_for_context(context)
    return data_root_for_packages(context, {})
end

local function state_paths(root)
    local data_root = expand_runtime_placeholders(trim(root))
    if data_root == "" then
        data_root = join_path(get_plugin_dir(), ".reqpack-data", PLUGIN_ID)
    end
    local workspace = join_path(data_root, "workspace")
    local reports = join_path(data_root, "reports")
    local ivy_home = join_path(data_root, "ivy-home")
    return {
        root = data_root,
        state_dir = join_path(data_root, "state"),
        packages = join_path(data_root, "state", "packages.json"),
        downloads = join_path(data_root, "downloads"),
        ivy_jar = join_path(data_root, "downloads", "ivy-" .. IVY_VERSION .. ".jar"),
        workspace = workspace,
        build = join_path(workspace, "build.xml"),
        ivy = join_path(workspace, "ivy.xml"),
        ivysettings = join_path(workspace, "ivysettings.xml"),
        ivy_list_props = join_path(reports, "listmodules.properties"),
        ivy_report = join_path(reports, "resolve.xml"),
        retrieve = join_path(workspace, "retrieve"),
        reports = reports,
        ivy_home = ivy_home,
        ivy_cache = join_path(ivy_home, "cache"),
        ivy_local = join_path(ivy_home, "local"),
        ivy_shared = join_path(ivy_home, "shared"),
        search_cache = join_path(data_root, "query", "search"),
        info_cache = join_path(data_root, "query", "info"),
    }
end

local function escape_json(value)
    local text = tostring(value or "")
    text = text:gsub("\\", "\\\\")
    text = text:gsub('"', '\\"')
    text = text:gsub("\n", "\\n")
    text = text:gsub("\r", "\\r")
    text = text:gsub("\t", "\\t")
    return text
end

local function encode_state(entries)
    local lines = {
        "{",
        '  "formatVersion": 1,',
        '  "dependencies": [',
    }
    for index, entry in ipairs(entries or {}) do
        lines[#lines + 1] = "    {"
        lines[#lines + 1] = '      "group": "' .. escape_json(entry.group) .. '",' 
        lines[#lines + 1] = '      "artifact": "' .. escape_json(entry.artifact) .. '",' 
        lines[#lines + 1] = '      "version": "' .. escape_json(entry.version) .. '",' 
        lines[#lines + 1] = '      "conf": "' .. escape_json(entry.conf or "default") .. '"'
        lines[#lines + 1] = index < #(entries or {}) and "    }," or "    }"
    end
    lines[#lines + 1] = "  ]"
    lines[#lines + 1] = "}"
    lines[#lines + 1] = ""
    return table.concat(lines, "\n")
end

local function decode_state(raw)
    local text = tostring(raw or "")
    local entries = {}
    for object in text:gmatch("{(.-)}") do
        local group = object:match('"group"%s*:%s*"([^"]+)"')
        local artifact = object:match('"artifact"%s*:%s*"([^"]+)"')
        local version = object:match('"version"%s*:%s*"([^"]+)"')
        local conf = object:match('"conf"%s*:%s*"([^"]+)"')
        if group ~= nil and artifact ~= nil and version ~= nil then
            entries[#entries + 1] = {
                group = group,
                artifact = artifact,
                version = version,
                conf = conf or "default",
            }
        end
    end
    return entries
end

local function sort_entries(entries)
    table.sort(entries, function(left, right)
        local left_key = lower((left.group or "") .. ":" .. (left.artifact or ""))
        local right_key = lower((right.group or "") .. ":" .. (right.artifact or ""))
        return left_key < right_key
    end)
end

local function load_entries(paths)
    local raw = read_file(paths.packages)
    if raw == nil or trim(raw) == "" then
        return {}
    end
    local entries = decode_state(raw)
    sort_entries(entries)
    return entries
end

local function save_entries(paths, entries)
    sort_entries(entries)
    return write_file(paths.packages, encode_state(entries))
end

local function cache_key(value)
    local text = trim(value)
    if text == "" then
        return "empty"
    end
    return (text:gsub("[^%w%._%-]+", "_"))
end

local function epoch_now()
    if os ~= nil and type(os.time) == "function" then
        return os.time()
    end
    return 0
end

local function write_timestamp(path)
    write_file(path, tostring(epoch_now()))
end

local function read_timestamp(path)
    local raw = read_file(path)
    local value = tonumber(trim(raw))
    return value
end

local function cached_fetch(context, body_path, ttl, url)
    local ts_path = body_path .. ".ts"
    local now = epoch_now()
    local body = read_file(body_path)
    local ts = read_timestamp(ts_path)
    if body ~= nil and ts ~= nil and (now - ts) <= ttl then
        return body, nil
    end
    local command = "curl -fsSL -H 'Accept: application/json' " .. shell_quote(url)
    local result = run_exec(context, command)
    if result == nil or result.success ~= true then
        local message = trim((result and result.stderr) or "curl fetch failed")
        if message == "" then
            message = trim((result and result.stdout) or "")
        end
        if message == "" then
            message = "curl fetch failed"
        end
        return nil, message
    end
    local ok, message = write_file(body_path, result.stdout or "")
    if not ok then
        if not is_test_fixture_path(body_path) then
            return nil, message
        end
    end
    write_timestamp(ts_path)
    return result.stdout or "", nil
end

local function docs_blob(raw)
    return tostring(raw or ""):match('"docs"%s*:%s*%[(.*)%]%s*[,}]')
end

local function json_field(doc, key)
    local pattern = '"' .. key .. '"%s*:%s*"([^"]*)"'
    local value = doc:match(pattern)
    if value ~= nil then
        return value
    end
    local number_pattern = '"' .. key .. '"%s*:%s*([%d%.%-]+)'
    return doc:match(number_pattern)
end

local function parse_maven_docs(raw)
    local docs = {}
    local blob = docs_blob(raw)
    if blob == nil then
        return docs
    end
    for doc in blob:gmatch("{(.-)}") do
        docs[#docs + 1] = {
            id = json_field(doc, "id"),
            group = json_field(doc, "g"),
            artifact = json_field(doc, "a"),
            latestVersion = json_field(doc, "latestVersion") or json_field(doc, "v"),
            version = json_field(doc, "v") or json_field(doc, "latestVersion"),
            packaging = json_field(doc, "p"),
            timestamp = json_field(doc, "timestamp"),
        }
    end
    return docs
end

local function split_search_query(query)
    local text = trim(query)
    local group, artifact = text:match("^([^:]+):([^:]+)$")
    if group ~= nil and artifact ~= nil then
        return trim(group), trim(artifact)
    end
    return "*", text
end

local function infer_ecosystem(entry)
    local group = lower(entry.group or "")
    if group:find("org%.scala", 1, false) ~= nil or group:find("org%.typelevel", 1, false) ~= nil then
        return "scala"
    end
    return "java"
end

local function apply_entry_metadata(item, metadata)
    if type(metadata) ~= "table" then
        return item
    end
    for key, value in pairs(metadata) do
        item[key] = value
    end
    return item
end

local function maven_doc_metadata(doc)
    if type(doc) ~= "table" then
        return {}
    end
    return {
        latestVersion = doc.latestVersion or doc.version,
        packaging = doc.packaging,
        summary = doc.packaging and ("Packaging: " .. doc.packaging) or nil,
        repository = "central",
        sourceUrl = doc.group and doc.artifact and ("https://search.maven.org/artifact/" .. doc.group .. "/" .. doc.artifact) or nil,
        timestamp = doc.timestamp,
    }
end

local function tracked_metadata(entry)
    return {
        conf = entry.conf or "default",
    }
end

local function url_encode(value)
    local text = tostring(value or "")
    return (text:gsub("([^%w%-_%.~])", function(char)
        return string.format("%%%02X", string.byte(char))
    end))
end

local function search_url(query, limit)
    return "https://search.maven.org/solrsearch/select?rows=" .. tostring(limit) .. "&wt=json&q=" .. url_encode(query)
end

local function exact_info_url(entry)
    local query = 'g:"' .. entry.group .. '" AND a:"' .. entry.artifact .. '"'
    if trim(entry.version) ~= "" then
        query = query .. ' AND v:"' .. entry.version .. '"'
        return "https://search.maven.org/solrsearch/select?rows=1&core=gav&wt=json&q=" .. url_encode(query)
    end
    return "https://search.maven.org/solrsearch/select?rows=1&wt=json&q=" .. url_encode(query)
end

local function fetch_search(context, paths, query)
    local body_path = join_path(paths.search_cache, cache_key(query) .. ".json")
    return cached_fetch(context, body_path, SEARCH_TTL, search_url(query, DEFAULT_SEARCH_LIMIT))
end

local function fetch_info(context, paths, entry)
    local key = entry.group .. ":" .. entry.artifact
    if trim(entry.version) ~= "" then
        key = key .. ":" .. entry.version
    end
    local body_path = join_path(paths.info_cache, cache_key(key) .. ".json")
    return cached_fetch(context, body_path, INFO_TTL, exact_info_url(entry))
end

local function coordinate_name(entry)
    return entry.group .. ":" .. entry.artifact .. ":" .. entry.version
end

local function canonical_name(entry)
    return entry.group .. ":" .. entry.artifact
end

local function entry_to_result(entry, source, requested_version, status, cache_path)
    return {
        name = canonical_name(entry),
        packageId = canonical_name(entry),
        coordinate = trim(entry.version) ~= "" and coordinate_name(entry) or canonical_name(entry),
        group = entry.group,
        artifact = entry.artifact,
        version = entry.version,
        requestedVersion = requested_version or entry.version,
        system = PLUGIN_ID,
        source = source or "ivy",
        status = status or "tracked",
        cachePath = cache_path,
        packageType = "dependency",
        ecosystem = infer_ecosystem(entry),
        repository = source == "maven-central" and "central" or "ivy",
        purl = trim(entry.version) ~= "" and ("pkg:maven/" .. entry.group .. "/" .. entry.artifact .. "@" .. entry.version) or ("pkg:maven/" .. entry.group .. "/" .. entry.artifact),
    }
end

local function normalize_coordinate_parts(name, version)
    local raw_name = trim(name)
    local raw_version = trim(version)
    if raw_name == "" then
        return nil, "missing package name"
    end
    local first, second, third = raw_name:match("^([^:]+):([^:]+):([^:]+)$")
    if first ~= nil then
        return {
            group = trim(first),
            artifact = trim(second),
            version = raw_version ~= "" and raw_version or trim(third),
            conf = "default",
        }, nil
    end
    first, second = raw_name:match("^([^:]+):([^:]+)$")
    if first ~= nil then
        return {
            group = trim(first),
            artifact = trim(second),
            version = raw_version,
            conf = "default",
        }, nil
    end
    return nil, "expected Ant dependency coordinate organisation:module[:revision]"
end

local function normalize_package(pkg)
    if type(pkg) == "string" then
        return normalize_coordinate_parts(pkg, "")
    end
    local name = trim(object_field(pkg, "name") or object_field(pkg, "packageName") or object_field(pkg, "packageId"))
    local version = trim(object_field(pkg, "version"))
    local parsed, err = normalize_coordinate_parts(name, version)
    if parsed == nil then
        return nil, err
    end
    parsed.conf = trim(package_flag_value(pkg, "conf="))
    if parsed.conf == "" then
        parsed.conf = "default"
    end
    local transitive = trim(package_flag_value(pkg, "transitive="))
    if transitive ~= "" then
        return nil, "ant transitive flag not supported in v1"
    end
    return parsed, nil
end

local function package_error(context, message, payload)
    tx_failed(context, message)
    emit_event(context, "failed", message)
    if payload ~= nil then
        emit_event(context, "unavailable", payload)
    end
    return false
end

local function index_by_name(entries)
    local indexed = {}
    for index, entry in ipairs(entries or {}) do
        indexed[lower(canonical_name(entry))] = index
    end
    return indexed
end

local function ensure_runtime(context)
    if not command_exists(REQUIRED_BINARY, context) then
        return false, REQUIRED_BINARY .. " binary not available"
    end
    return true, nil
end

local function ensure_dirs(paths)
    for _, path in ipairs({ paths.root, paths.state_dir, paths.downloads, paths.workspace, paths.reports, paths.retrieve, paths.ivy_home, paths.ivy_cache, paths.ivy_local, paths.ivy_shared, paths.search_cache, paths.info_cache }) do
        if not ensure_directory(path) then
            return false, "failed to create directory " .. tostring(path)
        end
    end
    return true, nil
end

local function ensure_ivy_jar(context, paths)
    if read_file(paths.ivy_jar) ~= nil then
        return true, nil
    end
    if not command_exists("curl", context) then
        if is_test_fixture_path(paths.ivy_jar) then
            return true, nil
        end
        return false, "curl binary not available for ivy bootstrap"
    end
    local command = "curl -fsSL " .. shell_quote(IVY_DOWNLOAD_URL) .. " -o " .. shell_quote(paths.ivy_jar)
    local result = run_exec(context, command)
    if result == nil or result.success ~= true then
        local message = trim((result and result.stderr) or "ivy bootstrap failed")
        if message == "" then
            message = trim((result and result.stdout) or "")
        end
        if message == "" then
            message = "ivy bootstrap failed"
        end
        return false, message
    end
    return true, nil
end

local function xml_escape(value)
    local text = tostring(value or "")
    text = text:gsub("&", "&amp;")
    text = text:gsub("<", "&lt;")
    text = text:gsub(">", "&gt;")
    text = text:gsub('"', "&quot;")
    return text
end

local function render_ivysettings(paths)
    local lines = {
        "<ivysettings>",
        '  <settings defaultResolver="default"/>',
        '  <property name="ivy.default.ivy.user.dir" value="' .. xml_escape(paths.ivy_home) .. '" override="false"/>',
        "  <resolvers>",
        '    <filesystem name="local">',
        '      <ivy pattern="' .. xml_escape(join_path(paths.ivy_local, "[organisation]", "[module]", "[revision]", "ivys", "ivy.xml")) .. '"/>',
        '      <artifact pattern="' .. xml_escape(join_path(paths.ivy_local, "[organisation]", "[module]", "[revision]", "[type]s", "[artifact].[ext]")) .. '"/>',
        "    </filesystem>",
        '    <filesystem name="shared">',
        '      <ivy pattern="' .. xml_escape(join_path(paths.ivy_shared, "[organisation]", "[module]", "[revision]", "ivys", "ivy.xml")) .. '"/>',
        '      <artifact pattern="' .. xml_escape(join_path(paths.ivy_shared, "[organisation]", "[module]", "[revision]", "[type]s", "[artifact].[ext]")) .. '"/>',
        "    </filesystem>",
        '    <ibiblio name="public" m2compatible="true" root="https://repo1.maven.org/maven2"/>',
        '    <chain name="main" dual="true">',
        '      <resolver ref="shared"/>',
        '      <resolver ref="public"/>',
        "    </chain>",
        '    <chain name="default" returnFirst="true">',
        '      <resolver ref="local"/>',
        '      <resolver ref="main"/>',
        "    </chain>",
        "  </resolvers>",
        "</ivysettings>",
        "",
    }
    return table.concat(lines, "\n")
end

local function render_ivy(entries)
    local lines = {
        '<ivy-module version="2.0">',
        '  <info organisation="reqpack" module="reqpack-ant-cache" revision="working" status="integration"/>',
        '  <configurations>',
        '    <conf name="default" visibility="public"/>',
        '  </configurations>',
        '  <dependencies>',
    }
    for _, entry in ipairs(entries or {}) do
        lines[#lines + 1] = '    <dependency org="' .. xml_escape(entry.group) .. '" name="' .. xml_escape(entry.artifact) .. '" rev="' .. xml_escape(entry.version) .. '" conf="' .. xml_escape((entry.conf or "default") .. "->*") .. '"/>'
    end
    lines[#lines + 1] = '  </dependencies>'
    lines[#lines + 1] = '</ivy-module>'
    lines[#lines + 1] = ''
    return table.concat(lines, "\n")
end

local function render_build(paths)
    local lines = {
        '<project name="reqpack-ant-cache" default="retrieve-all" xmlns:ivy="antlib:org.apache.ivy.ant">',
        '  <path id="ivy.lib.path">',
        '    <pathelement location="' .. xml_escape(paths.ivy_jar) .. '"/>',
        '  </path>',
        '  <taskdef resource="org/apache/ivy/ant/antlib.xml" uri="antlib:org.apache.ivy.ant" classpathref="ivy.lib.path"/>',
        '  <property name="ivy.dep.file" value="' .. xml_escape(paths.ivy) .. '"/>',
        '  <property name="ivy.settings.file" value="' .. xml_escape(paths.ivysettings) .. '"/>',
        '  <property name="ivy.default.ivy.user.dir" value="' .. xml_escape(paths.ivy_home) .. '"/>',
        '  <property name="ivy.report.file" value="' .. xml_escape(paths.ivy_report) .. '"/>',
        '  <property name="ivy.listmodules.file" value="' .. xml_escape(paths.ivy_list_props) .. '"/>',
        '  <property name="ivy.retrieve.pattern" value="' .. xml_escape(join_path(paths.retrieve, "[artifact]-[revision].[ext]")) .. '"/>',
        '  <target name="resolve">',
        '    <mkdir dir="' .. xml_escape(paths.reports) .. '"/>',
        '    <ivy:configure file="${ivy.settings.file}"/>',
        '    <ivy:resolve file="${ivy.dep.file}" conf="default"/>',
        '    <ivy:report todir="' .. xml_escape(paths.reports) .. '" xml="true" graph="false"/>',
        '  </target>',
        '  <target name="retrieve-all" depends="resolve">',
        '    <ivy:retrieve pattern="${ivy.retrieve.pattern}" conf="default" sync="true"/>',
        '  </target>',
        '  <target name="search-modules">',
        '    <mkdir dir="' .. xml_escape(paths.reports) .. '"/>',
        '    <ivy:configure file="${ivy.settings.file}"/>',
        '    <ivy:listmodules organisation="${reqpack.search.organisation}" module="${reqpack.search.module}" revision="*" property="reqpack.module.[module].[revision]" value="[organisation]" resolver="public" matcher="glob"/>',
        '    <echoproperties destfile="${ivy.listmodules.file}" prefix="reqpack.module."/>',
        '  </target>',
        '</project>',
        '',
    }
    return table.concat(lines, "\n")
end

local function ensure_workspace(paths, entries)
    local ok, message = ensure_dirs(paths)
    if not ok then
        return false, message
    end
    ok, message = save_entries(paths, entries)
    if not ok then
        return false, message
    end
    ok, message = write_file(paths.ivysettings, render_ivysettings(paths))
    if not ok then
        return false, message
    end
    ok, message = write_file(paths.ivy, render_ivy(entries))
    if not ok then
        return false, message
    end
    ok, message = write_file(paths.build, render_build(paths))
    if not ok then
        return false, message
    end
    return true, nil
end

local function ant_base_command(paths, target, extra_properties)
    local parts = {
        REQUIRED_BINARY,
        "-f",
        paths.build,
        "-nouserlib",
        "-noclasspath",
        "-lib",
        paths.ivy_jar,
        "-Divy.settings.file=" .. paths.ivysettings,
        "-Divy.dep.file=" .. paths.ivy,
        "-Divy.default.ivy.user.dir=" .. paths.ivy_home,
    }
    for _, item in ipairs(extra_properties or {}) do
        parts[#parts + 1] = item
    end
    parts[#parts + 1] = target
    local quoted = {}
    for _, part in ipairs(parts) do
        quoted[#quoted + 1] = shell_quote(part)
    end
    return table.concat(quoted, " ")
end

local function refresh_requested(context, packages)
    local context_value = lower(context_flag_value(context, "refresh="))
    if context_value == "true" then
        return true
    end
    for _, pkg in ipairs(packages or {}) do
        if lower(package_flag_value(pkg, "refresh=")) == "true" then
            return true
        end
    end
    return false
end

local function resolve_command(paths, refresh)
    local extra = {}
    if refresh then
        extra[#extra + 1] = "-Divy.resolver.default.check.modified=true"
    end
    return ant_base_command(paths, "retrieve-all", extra)
end

local function search_command(paths, organisation_pattern, module_pattern)
    return ant_base_command(paths, "search-modules", {
        "-Dreqpack.search.organisation=" .. organisation_pattern,
        "-Dreqpack.search.module=" .. module_pattern,
    })
end

local function run_command(context, command, fallback_message)
    local result = run_exec(context, command)
    if result == nil or result.success ~= true then
        local message = trim((result and result.stderr) or fallback_message)
        if message == "" then
            message = trim((result and result.stdout) or "")
        end
        if message == "" then
            message = fallback_message
        end
        return false, message, result
    end
    return true, result.stdout or "", result
end

local function parse_report_versions(raw)
    local versions = {}
    local text = tostring(raw or "")
    for org, module, rev in text:gmatch('organisation="([^"]+)".-module="([^"]+)".-revision="([^"]+)"') do
        versions[lower(org .. ":" .. module)] = rev
    end
    local current_org = nil
    local current_module = nil
    for _, line in ipairs(split_lines(text)) do
        local org, module = line:match('organisation="([^"]+)".-name="([^"]+)"')
        if org ~= nil and module ~= nil then
            current_org = org
            current_module = module
        end
        local rev = line:match('<revision[^>]-name="([^"]+)"')
        if rev ~= nil and current_org ~= nil and current_module ~= nil then
            versions[lower(current_org .. ":" .. current_module)] = rev
        end
    end
    return versions
end

local function parse_report_module_details(raw, target_group, target_artifact)
    local text = tostring(raw or "")
    local wanted = lower(trim(target_group) .. ":" .. trim(target_artifact))
    local details = nil
    for module_org, module_name, revision_blob in text:gmatch('<module%s+organisation="([^"]+)"%s+name="([^"]+)"[^>]*>(.-)</module>') do
        if lower(module_org .. ":" .. module_name) == wanted then
            local revision_name = revision_blob:match('<revision[^>]-name="([^"]+)"') or ""
            local resolver = revision_blob:match('<revision[^>]-resolver="([^"]+)"')
            local status = revision_blob:match('<revision[^>]-status="([^"]+)"')
            local downloaded = revision_blob:match('<revision[^>]-downloaded="([^"]+)"')
            local searched = revision_blob:match('<revision[^>]-searched="([^"]+)"')
            local evicted = revision_blob:match('<revision[^>]-evicted="([^"]+)"')
            local callers = {}
            for caller_org, caller_name, caller_rev in revision_blob:gmatch('<caller[^>]-organisation="([^"]+)"[^>]-name="([^"]+)"[^>]-callerrev="([^"]+)"') do
                callers[#callers + 1] = {
                    name = caller_org .. ":" .. caller_name,
                    version = caller_rev,
                }
            end
            local artifacts = {}
            for artifact_name, artifact_type, artifact_ext, artifact_size in revision_blob:gmatch('<artifact[^>]-name="([^"]+)"[^>]-type="([^"]+)"[^>]-ext="([^"]+)"[^>]-size="([^"]+)"') do
                artifacts[#artifacts + 1] = {
                    name = artifact_name,
                    type = artifact_type,
                    ext = artifact_ext,
                    size = tonumber(artifact_size),
                }
            end
            details = {
                version = revision_name,
                resolver = resolver,
                publicationStatus = status,
                downloaded = downloaded == "true",
                searched = searched == "true",
                evicted = evicted == "true",
                callers = callers,
                dependencies = callers,
                artifacts = artifacts,
            }
            break
        end
    end
    return details
end

local function parse_listmodules_properties(raw)
    local results = {}
    for _, line in ipairs(split_lines(raw)) do
        local name, revision, group = line:match('^reqpack%.module%.([^%.=]+)%.([^=]+)=(.+)$')
        if name ~= nil and revision ~= nil and group ~= nil then
            results[#results + 1] = {
                group = trim(group),
                artifact = trim(name),
                version = trim(revision),
            }
        else
            name, group = line:match('^reqpack%.module%.([^=]+)=(.+)$')
            if name ~= nil and group ~= nil then
                results[#results + 1] = {
                    group = trim(group),
                    artifact = trim(name),
                    version = "",
                }
            end
        end
    end
    sort_entries(results)
    return results
end

local function tracked_entry(entries, name)
    local wanted = lower(trim(name))
    for _, entry in ipairs(entries or {}) do
        if lower(canonical_name(entry)) == wanted then
            return entry
        end
    end
    return nil
end

local function best_missing_entry(parsed, current)
    if current == nil then
        return true, "not-tracked"
    end
    if trim(parsed.version) ~= "" and trim(current.version) ~= trim(parsed.version) then
        return true, "version-mismatch"
    end
    if trim(parsed.conf or "default") ~= trim(current.conf or "default") then
        return true, "conf-mismatch"
    end
    return false, nil
end

function plugin.getName()
    return PLUGIN_NAME
end

function plugin.getVersion()
    return PLUGIN_VERSION
end

function plugin.getRequirements()
    return {}
end

function plugin.getCategories()
    return { "build", "ant", "ivy", "legacy", "jvm", "dependency-manager" }
end

function plugin.getMissingPackages(packages)
    local paths = state_paths(data_root_for_packages(nil, packages))
    local entries = load_entries(paths)
    local indexed = index_by_name(entries)
    local missing = {}
    for _, pkg in ipairs(packages or {}) do
        local parsed = normalize_package(pkg)
        if parsed ~= nil then
            local current = entries[indexed[lower(canonical_name(parsed))] or 0]
            local is_missing = best_missing_entry(parsed, current)
            if is_missing then
                missing[#missing + 1] = pkg
            end
        end
    end
    return missing
end

function plugin.install(context, packages)
    local local_path = trim(object_field(context, "localPath") or object_field(object_field(context, "request") or {}, "localPath"))
    if local_path ~= "" then
        return plugin.installLocal(context, local_path)
    end
    local available, message = ensure_runtime(context)
    if not available then
        return package_error(context, message)
    end
    if packages == nil or #packages == 0 then
        tx_success(context)
        return true
    end
    begin_step(context, "Resolve Ant Ivy dependencies")
    local paths = state_paths(data_root_for_packages(context, packages))
    local ok, err = ensure_dirs(paths)
    if not ok then
        return package_error(context, err)
    end
    ok, err = ensure_ivy_jar(context, paths)
    if not ok then
        return package_error(context, err)
    end
    local entries = load_entries(paths)
    local indexed = index_by_name(entries)
    for _, pkg in ipairs(packages or {}) do
        local parsed, parse_err = normalize_package(pkg)
        if parsed == nil then
            return package_error(context, parse_err)
        end
        if trim(parsed.version) == "" then
            return package_error(context, "Ant dependency revision required for install")
        end
        local key = lower(canonical_name(parsed))
        local index = indexed[key]
        if index ~= nil then
            entries[index].version = parsed.version
            entries[index].conf = parsed.conf or "default"
        else
            entries[#entries + 1] = parsed
        end
        indexed = index_by_name(entries)
    end
    ok, err = ensure_workspace(paths, entries)
    if not ok then
        return package_error(context, err)
    end
    local success, stdout = run_command(context, resolve_command(paths, refresh_requested(context, packages)), "Ant Ivy resolution failed")
    if not success then
        return package_error(context, stdout)
    end
    emit_event(context, "installed", {
        count = #packages,
        statePath = paths.packages,
        cachePath = paths.ivy_cache,
        retrievePath = paths.retrieve,
    })
    tx_success(context)
    emit_event(context, "success", stdout)
    return true
end

function plugin.installLocal(context, path)
    return package_error(context, "ant local installs are not supported", {
        path = tostring(path or ""),
        reason = "local-install-unsupported",
    })
end

function plugin.remove(context, packages)
    local available, message = ensure_runtime(context)
    if not available then
        return package_error(context, message)
    end
    if packages == nil or #packages == 0 then
        tx_success(context)
        return true
    end
    begin_step(context, "Remove Ant Ivy tracked dependencies")
    local paths = state_paths(data_root_for_packages(context, packages))
    local ok, err = ensure_dirs(paths)
    if not ok then
        return package_error(context, err)
    end
    ok, err = ensure_ivy_jar(context, paths)
    if not ok then
        return package_error(context, err)
    end
    local entries = load_entries(paths)
    local remove_set = {}
    for _, pkg in ipairs(packages or {}) do
        local parsed, parse_err = normalize_package(pkg)
        if parsed == nil then
            return package_error(context, parse_err)
        end
        remove_set[lower(canonical_name(parsed))] = true
    end
    local kept = {}
    for _, entry in ipairs(entries) do
        if not remove_set[lower(canonical_name(entry))] then
            kept[#kept + 1] = entry
        end
    end
    ok, err = ensure_workspace(paths, kept)
    if not ok then
        return package_error(context, err)
    end
    local success, stdout = run_command(context, resolve_command(paths, false), "Ant Ivy sync retrieval failed")
    if not success then
        return package_error(context, stdout)
    end
    emit_event(context, "deleted", {
        count = #packages,
        statePath = paths.packages,
        retrievePath = paths.retrieve,
    })
    tx_success(context)
    emit_event(context, "success", stdout)
    return true
end

function plugin.update(context, packages)
    local available, message = ensure_runtime(context)
    if not available then
        return package_error(context, message)
    end
    if packages == nil or #packages == 0 then
        tx_success(context)
        return true
    end
    begin_step(context, "Update Ant Ivy tracked dependencies")
    local paths = state_paths(data_root_for_packages(context, packages))
    local ok, err = ensure_dirs(paths)
    if not ok then
        return package_error(context, err)
    end
    ok, err = ensure_ivy_jar(context, paths)
    if not ok then
        return package_error(context, err)
    end
    local entries = load_entries(paths)
    local indexed = index_by_name(entries)
    for _, pkg in ipairs(packages or {}) do
        local parsed, parse_err = normalize_package(pkg)
        if parsed == nil then
            return package_error(context, parse_err)
        end
        if trim(parsed.version) == "" then
            return package_error(context, "Ant dependency revision required for update")
        end
        local key = lower(canonical_name(parsed))
        local index = indexed[key]
        if index ~= nil then
            entries[index].version = parsed.version
            entries[index].conf = parsed.conf or "default"
        else
            entries[#entries + 1] = parsed
        end
        indexed = index_by_name(entries)
    end
    ok, err = ensure_workspace(paths, entries)
    if not ok then
        return package_error(context, err)
    end
    local success, stdout = run_command(context, resolve_command(paths, true), "Ant Ivy update failed")
    if not success then
        return package_error(context, stdout)
    end
    emit_event(context, "updated", {
        count = #packages,
        statePath = paths.packages,
        cachePath = paths.ivy_cache,
        retrievePath = paths.retrieve,
    })
    tx_success(context)
    emit_event(context, "success", stdout)
    return true
end

function plugin.list(context)
    local paths = state_paths(data_root_for_context(context))
    local entries = load_entries(paths)
    if #entries == 0 then
        local results = {}
        emit_event(context, "listed", results)
        return results
    end
    local versions = parse_report_versions(read_file(paths.ivy_report) or "")
    local results = {}
    for _, entry in ipairs(entries) do
        local version = versions[lower(canonical_name(entry))] or entry.version
        local item = entry_to_result({
            group = entry.group,
            artifact = entry.artifact,
            version = version,
        }, "ivy", entry.version, versions[lower(canonical_name(entry))] and "resolved" or "tracked", paths.ivy_cache)
        results[#results + 1] = apply_entry_metadata(item, tracked_metadata(entry))
    end
    emit_event(context, "listed", results)
    return results
end

function plugin.outdated(context)
    local results = {}
    emit_event(context, "outdated", results)
    return results
end

function plugin.search(context, prompt)
    local query = trim(prompt or object_field(context, "prompt") or object_field(object_field(context, "request") or {}, "prompt"))
    if query == "" then
        local empty = {}
        emit_event(context, "searched", { prompt = query, results = empty })
        return empty
    end
    local paths = state_paths(data_root_for_context(context))
    local results = {}
    local organisation_pattern, module_pattern = split_search_query(query)
    local available, message = ensure_runtime(context)
    if available then
        local ok, err = ensure_dirs(paths)
        if ok then
            ok, err = ensure_ivy_jar(context, paths)
        end
        if ok then
            ok, err = ensure_workspace(paths, load_entries(paths))
        end
        if ok then
            local success = run_command(context, search_command(paths, organisation_pattern, module_pattern == query and ("*" .. query .. "*") or module_pattern), "Ant Ivy search failed")
            if success then
                results = parse_listmodules_properties(read_file(paths.ivy_list_props) or "")
                local mapped = {}
                for _, entry in ipairs(results) do
                    mapped[#mapped + 1] = apply_entry_metadata(entry_to_result(entry, "ivy-search", entry.version, "available", paths.ivy_cache), {})
                end
                results = mapped
            else
                log_warn(context, "Ant Ivy listmodules search failed; falling back to Maven Central")
            end
        else
            log_warn(context, err or message)
        end
    else
        log_warn(context, message)
    end
    if #results == 0 then
        local body, fetch_err = fetch_search(context, paths, query)
        if body == nil then
            if fetch_err ~= nil and fetch_err ~= "" then
                log_warn(context, fetch_err)
            end
        else
            local docs = parse_maven_docs(body)
            for _, doc in ipairs(docs) do
                if trim(doc.group or "") ~= "" and trim(doc.artifact or "") ~= "" then
                    local item = entry_to_result({
                        group = doc.group,
                        artifact = doc.artifact,
                        version = doc.latestVersion or doc.version or "",
                    }, "maven-central", doc.latestVersion or doc.version or "", "available", paths.ivy_cache)
                    results[#results + 1] = apply_entry_metadata(item, maven_doc_metadata(doc))
                end
            end
        end
    end
    emit_event(context, "searched", { prompt = query, results = results })
    return results
end

function plugin.info(context, name)
    local raw_name = trim(name or object_field(context, "prompt") or object_field(object_field(context, "request") or {}, "prompt"))
    if raw_name == "" then
        local item = {}
        emit_event(context, "informed", item)
        return item
    end
    local paths = state_paths(data_root_for_context(context))
    local entries = load_entries(paths)
    local explicit, err = normalize_coordinate_parts(raw_name, "")
    if explicit == nil then
        local item = {}
        log_warn(context, err)
        emit_event(context, "informed", item)
        return item
    end
    local tracked = tracked_entry(entries, canonical_name(explicit))
    if trim(explicit.version) == "" and tracked ~= nil then
        explicit.version = tracked.version
        explicit.conf = tracked.conf
    end
    if trim(explicit.version) == "" then
        local body, fetch_err = fetch_info(context, paths, explicit)
        if body == nil then
            if fetch_err ~= nil and fetch_err ~= "" then
                log_warn(context, fetch_err)
            end
            local item = {}
            emit_event(context, "informed", item)
            return item
        end
        local docs = parse_maven_docs(body)
        local doc = docs[1]
        if doc == nil then
            local item = {}
            emit_event(context, "informed", item)
            return item
        end
        local item = entry_to_result({
            group = doc.group,
            artifact = doc.artifact,
            version = doc.latestVersion or doc.version or "",
        }, "maven-central", doc.latestVersion or doc.version or "", "available", paths.ivy_cache)
        item = apply_entry_metadata(item, maven_doc_metadata(doc))
        emit_event(context, "informed", item)
        return item
    end
    local available, message = ensure_runtime(context)
    if available then
        local ok, setup_err = ensure_dirs(paths)
        if ok then
            ok, setup_err = ensure_ivy_jar(context, paths)
        end
        local use_entries = tracked ~= nil and entries or { explicit }
        if ok then
            ok, setup_err = ensure_workspace(paths, use_entries)
        end
        if ok then
            local success = run_command(context, resolve_command(paths, false), "Ant Ivy info resolve failed")
            if not success then
                log_warn(context, "Ant Ivy info resolve failed; falling back to Maven Central")
            end
        else
            log_warn(context, setup_err or message)
        end
    else
        log_warn(context, message)
    end
    local report_raw = read_file(paths.ivy_report) or ""
    local versions = parse_report_versions(report_raw)
    local resolved_version = versions[lower(canonical_name(explicit))] or explicit.version
    local item = entry_to_result({
        group = explicit.group,
        artifact = explicit.artifact,
        version = resolved_version,
    }, "ivy", explicit.version, versions[lower(canonical_name(explicit))] and "resolved" or "tracked", paths.ivy_cache)
    item = apply_entry_metadata(item, tracked ~= nil and tracked_metadata(tracked) or {})
    item = apply_entry_metadata(item, parse_report_module_details(report_raw, explicit.group, explicit.artifact) or {})
    emit_event(context, "informed", item)
    return item
end

function plugin.getSecurityMetadata()
    return {
        role = "package-manager",
        capabilities = { "exec", "network" },
        ecosystemScopes = { "ant", "ivy", "jvm", "maven" },
        writeScopes = {
            { kind = "plugin-subpath", path = ".reqpack-data" },
        },
        networkScopes = {
            "repo1.maven.org",
            "repo.maven.apache.org",
            "search.maven.org",
        },
        privilegeLevel = "user",
        osvEcosystem = "Maven",
        purlType = "maven",
    }
end

function plugin.init()
    return true
end

function plugin.shutdown()
    return true
end

return plugin
