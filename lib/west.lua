--- Template for the west shim script.
local M = {}
--- Dependencies are populated by `uv add --script -r requirements-west.in` at install time.
local PYTHON_VERSION = "3.12.4"
local REQUIRES_PYTHON = string.format('# requires-python = "==%s"', PYTHON_VERSION)
local WEST_SCRIPT_SHEBANG = [[#!/usr/bin/env -S uv run --script]]
-- The guard matters on macOS: multiprocessing spawns by default and re-imports this script in children.
local WEST_SCRIPT_MAIN = { "", "from west.app.main import main", "", 'if __name__ == "__main__":', "    main()", "" }

--- Filter a table using a predicate function
---
---@generic T
---@param fn fun(value: T): boolean (function) Function
---@param t  T[]                    (list): list
---@return T[] : Table of filtered values
local function list_filter(fn, t)
    ---@cast t table<any, any>

    local rettab = {} ---@type table<any, any>
    for _, entry in ipairs(t) do
        if fn(entry) then
            rettab[#rettab + 1] = entry
        end
    end
    return rettab
end
--- Checks if a table is a list (array-like, indexed by consecutive integers starting from 1).
---@param t table
---@return boolean
local function islist(t)
    if type(t) ~= "table" then
        return false
    end
    local count = 0
    for _ in pairs(t) do
        count = count + 1
    end
    for i = 1, count do
        if t[i] == nil then
            return false
        end
    end
    return true
end

--- Extends a list-like table with the values of another list-like table.
---
--- NOTE: This mutates dst!
---
---@generic T: table
---@param dst T     List which will be modified and appended to
---@param src table List from which values will be inserted
---@return T dst
local function list_extend(dst, src)
    for i = 1, #src do
        table.insert(dst, src[i])
    end
    return dst
end

--- Generates and installs the west shim script into the mise install path.
--- Uses `uv add --script -r requirements-west.in` to resolve and inline all
--- Python dependencies (including platform markers) at install time.
---@param ctx BackendInstallCtx The mise-provided install context
function M.install(ctx)
    ---@type log
    local log = require("log")
    ---@type cmd
    local cmd = require("cmd")
    ---@type strings
    local strings = require("strings")
    ---@type file
    local file = require("file")

    local install_path = ctx.install_path
    local opts = ctx.options or {} ---@as WestToolOptions
    local requirement_files = { file.join_path(RUNTIME.pluginDirPath, "scripts", "requirements-west.in") }
    if islist(opts.additional_requirements) then
        requirement_files = list_extend(requirement_files, opts.additional_requirements)
    elseif type(opts.additional_requirements) == 'string' then
        requirement_files[#requirement_files + 1] = opts.additional_requirements
    end
    local plugin_west = file.join_path(RUNTIME.pluginDirPath, "bin", "west")
    if not file.exists(plugin_west) then
        local requirement_flags = "-r " .. strings.join(list_filter(function (req)
                    if not file.exists(req) then
                        log.warn("Could'nt find requirement" .. req)
                        return false
                    end
                    return true
                end, requirement_files), " -r ")

        cmd.exec(strings.join({
                "uv",
                "init",
                "--script",
                plugin_west,
                "--python",
                PYTHON_VERSION
            }, " "))
        -- Let uv resolve deps from requirements-west.in and write them into the inline metadata
        cmd.exec(strings.join({
                "uv",
                "add",
                "--script",
                plugin_west,
                requirement_flags
            }, " "))
        local edited = { WEST_SCRIPT_SHEBANG }
        local contents = file.read(plugin_west) ---@type string
        for _, line in ipairs(strings.split(contents, "\n")) do
            if string.find(line, "^#") then
                edited[#edited + 1] = line:gsub("^# requires%-python = .*", REQUIRES_PYTHON)
            end
        end
        local content = strings.join(list_extend(edited, WEST_SCRIPT_MAIN), "\n")
        local fp = io.open(plugin_west, "w")
        if not fp then
            error("Could not open file for writing")
        end
        fp:write(content)
        fp:close()
        log.debug("wrote to west script " .. plugin_west)
        cmd.exec(strings.join({
                "uv",
                "lock",
                "--script",
                plugin_west
            }, " "))
        cmd.exec(strings.join({
                "chmod",
                "+x",
                plugin_west
            }, " "))
        log.info("Created new plugin west shim based on requiement " .. plugin_west)
    end
    -- Link, not move: the shim is tracked in the plugin, and a rename fails across filesystems.
    file.mkdir(file.join_path(install_path, "bin"))
    local installation_west = file.join_path(install_path, "bin", "west")
    file.symlink(plugin_west, installation_west)
    file.symlink(plugin_west .. ".lock", installation_west .. ".lock")
    log.info("Linked west shim " .. plugin_west .. " to " .. installation_west)
end

return M
