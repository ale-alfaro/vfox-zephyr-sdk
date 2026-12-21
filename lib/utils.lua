---@class Utils
local M = require("utils._core")

M._submodules = { inspect = true, fs = true, sh = true, net = true, store = true, semver = true }

M._mise_submods = { strings = true, file = true, http = true, cmd = true }
-- These are for loading runtime modules in the vim namespace lazily.
setmetatable(M, {
    ---@param t table<any, any>
    __index = function (t, key)
        if M._submodules[key] then
            t[key] = require("utils." .. key)
            return t[key]
        elseif M._mise_submods[key] then
            t[key] = require(key)
            return t[key]
        end
    end
})
local os_map = { darwin = "macos", linux = "linux", windows = "windows" }
--- Returns the current OS name lowercased, normalized to Zephyr SDK naming
--- (macOS reports as "darwin" via RUNTIME.osType but SDK assets use "macos").
---@return string
function M.os()
    local os = RUNTIME.osType:lower()
    return os_map[os] or os
end

--- Date of the last commit touching a plugin source file, for tools whose versions carry no
--- upstream release date. Empty when git or the history is unavailable.
---@param rel_path string Path relative to the plugin root, e.g. "lib/west.lua"
---@return string RFC 3339 date
function M.plugin_source_date(rel_path)
    return M.sh.exec(
        { "git", "-C", RUNTIME.pluginDirPath, "log", "-1", "--format=%cI", "--", rel_path }, { silent = true }
    )
end

local arch_map = { amd64 = "x86_64", arm64 = "aarch64", x86_64 = "x86_64", aarch64 = "aarch64" }
function M.arch()
    return arch_map[RUNTIME.archType]
end
---@return string
local function get_platform_exe_suffix()
    return RUNTIME.osType:lower() == "windows" and ".exe" or ""
end

local function get_platform_archive_suffix()
    return RUNTIME.osType:lower() == "windows" and ".zip" or ".tar.gz"
end

local function lua_pattern_escape(value)
    local str = tostring(value or "")
    return str.gsub(str:gsub("([%.%(%)%[%]%%%^%$%*%+%-%?])", "%%%1"), "%%", "")
end

M.platform_create_string = function (template, opts)
    template = lua_pattern_escape(template)
    opts = opts or {}
    local mappings = M.tbl_extend("force", {
        ["{os}"] = M.os(),
        ["{arch}"] = M.arch(),
        ["{ext}"] = (opts.exttype == "archive") and get_platform_archive_suffix() or get_platform_exe_suffix()
    }, opts.override or {}
    )
    template = string.gsub(template, "({%w+})", mappings)
    return template
end
-- Common version string operations
M.normalize_version = function (version)
    -- Remove 'v' prefix if present
    version = version:gsub("^v", "")

    -- Remove pre-release suffixes
    local parts = M.strings.split(version, "-")
    return parts[1]
end
--- Print Lua objects in command line
---
---@param print_fn? fun(any): any number of objects to be printed each on separate line.
---@param ...       any           Any number of objects to be printed each on separate line.
M.put = function (print_fn, ...)
    local objects = {}
    local inspect = M.inspect
    -- Not using `{...}` because it removes `nil` input
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        table.insert(objects, inspect(v))
    end
    if print_fn then
        print_fn(table.concat(objects, "\n"))
    else
        print(table.concat(objects, "\n"))
    end
    return ...
end
---@param ... any Any number of objects to be printed each on separate line.
M.err = function (...)
    M.put(require("log").error, "ERROR: ", ...)
end
---@param ... any Any number of objects to be printed each on separate line.
M.wrn = function (...)
    M.put(require("log").warn, ...)
end
---@param ... any Any number of objects to be printed each on separate line.
M.dbg = function (...)
    M.put(require("log").debug, ...)
end
---@param ... any Any number of objects to be printed each on separate line.
M.inf = function (...)
    M.put(require("log").info, ...)
end
---@param msg string Any number of objects to be printed each on separate line.
---@param ... any    Any number of objects to be printed each on separate line.
M.fatal = function (msg, ...)
    M.err(...)
    error("FATAL:" .. msg)
end

--- Split a version string into numeric parts
return M
