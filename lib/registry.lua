--- Registry of tools exposed by the plugin. Values decide how the metatable
--- below resolves the tool on first access:
---   * `true`  -> a dedicated module loaded via `require(<key>)`
---     (e.g. `toolchain`, `west`, `gnuarmemb`).
---   * table   -> a `zephyr` (GNU) variant alias over the shared `toolchain`
---     module (see `ZephyrSdk.VariantSpec`), one per SDK cross-compiler target.
---   * string  -> shorthand for `{ target = <string>, family = "zephyr" }`.
---
--- The tool name doubles as the `ZEPHYR_TOOLCHAIN_VARIANT` mental model:
--- arch names (arm, aarch64, …) are the `zephyr` GNU variant (with the SDK's LLVM
--- added by the `llvm = true` option), while `gnuarmemb` is a standalone,
--- option-less variant tool of its own.
---@type ToolRegistry
local M = {
    ["arm"] = {
        name = "arm",
        description = "ARM toolchain from GNU Zephyr SDK toolchain",
    },
    ["zephyr-sdk"] = {
        name = "zephyr",
        description = "Full GNU Zephyr SDK toolchain",
    },
    ["gnuarmemb"] = {
        name = "gnuarmemb",
        description = "The ARM GNU Embedded toolchain compatible with most Zephyr installations",
        versions = { "16.2.rel1" },
    },
    ["west"] = {
        name = "west",
        description = "West - Zephyr's meta tool for working in workspaces",
        versions = { "1.5.0" },
    },
}

--- Filter a table using a predicate function
---
---@generic T
---@param fn fun(value: T): boolean (function) Function
---@param t  table<any, T>          (table) Table
---@return T[] : Table of filtered values
local function tbl_filter(fn, t)
    ---@cast t table<any, any>

    local rettab = {} ---@type table<any, any>
    for _, entry in pairs(t) do
        if fn(entry) then
            rettab[#rettab + 1] = entry
        end
    end
    return rettab
end
---@param key string
---@return (ToolDescriptor | ToolDescriptor[])[]
M.get_matching = function(key)
    local strings = require('strings')
    return tbl_filter(function(tool)
        if strings.has_prefix(t.name, key) then
            return true
        end
        return false
    end, self)
end

return M
