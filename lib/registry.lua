--- Registry of tools exposed by the plugin: listing metadata plus the available versions,
--- either static or fetched on demand.

local M = {}
local H = {}

---@return BackendListVersionsResult
H.fetch_zephyr_sdk_versions = function ()
    return { versions = require('zephyr').list_versions(), aliases = { lts = "0.17.0" } }
end

---@type table<string, ToolDescriptor>
M.tool_registry = {
    ["arm"] = {
        name = "arm",
        description = "ARM toolchain from GNU Zephyr SDK toolchain",
        versions = H.fetch_zephyr_sdk_versions
    },
    ["zephyr"] = {
        name = "zephyr",
        description = "Full GNU Zephyr SDK toolchain",
        versions = H.fetch_zephyr_sdk_versions
    },
    ["gnuarmemb"] = {
        name = "gnuarmemb",
        description = "The ARM GNU Embedded toolchain compatible with most Zephyr installations",
        versions = { versions = { "13.3.rel1", "14.3.rel1", "15.3.rel2", "16.2.rel1" } }
    },
    ["west"] = {
        name = "west",
        description = "West - Zephyr's meta tool for working in workspaces",
        versions = { versions = { "1.5.0" } }
    }
}

local os_map = { darwin = "macos", linux = "linux", windows = "windows" }
--- Returns the current OS name lowercased, normalized to Zephyr SDK naming
--- (macOS reports as "darwin" via RUNTIME.osType but SDK assets use "macos").
---@return string
function M.os()
    local os = RUNTIME.osType:lower()
    return os_map[os] or os
end

local arch_map = { amd64 = "x86_64", arm64 = "aarch64", x86_64 = "x86_64", aarch64 = "aarch64" }
function M.arch()
    return arch_map[RUNTIME.archType]
end

---@param key string?
---@return { name: string, description?: string } []
M.get_matching_names = function (key)
    local strings = require('strings')
    local tools = key
        and H.tbl_filter(function (tool)
            if strings.has_prefix(tool.name, key) then
                return true
            end
            return false
        end, M.tool_registry) or M.tool_registry
    return H.list_map(function (t) return { name = t.name, description = t.description } end, tools)
end
---@generic T, R
---@param fn fun(T): R Function
---@param t  T         list
---@return R[]: list of transformed values
H.list_map = function (fn, t)
    local rettab = {} ---@type R[]
    for _, v in pairs(t) do
        rettab[#rettab + 1] = fn(v)
    end
    return rettab
end
--- Filter a table using a predicate function
---
---@generic T
---@param fn fun(value: T): boolean (function) Function
---@param t  table<any, T>          (table) Table
---@return T[] : Table of filtered values
H.tbl_filter = function (fn, t)
    ---@cast t table<any, any>

    local rettab = {} ---@type table<any, any>
    for _, entry in pairs(t) do
        if fn(entry) then
            rettab[#rettab + 1] = entry
        end
    end
    return rettab
end
return M
