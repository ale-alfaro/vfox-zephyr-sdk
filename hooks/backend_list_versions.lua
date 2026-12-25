--- Returns a list of available Zephyr SDK versions
--- Documentation: https://mise.jdx.dev/backend-plugin-development.html#backendlistversions

---@param ctx BackendListVersionsCtx
---@return BackendListVersionsResult
function PLUGIN:BackendListVersions(ctx)
    local registry = require("registry")
    local tool_info = registry.tool_registry[ctx.tool]
    if not tool_info then
        error("Tool info " .. ctx.tool .. " not found in registry")
    end
    if type(tool_info.versions) == 'table' then
        return tool_info.versions
    elseif type(tool_info.versions) == 'function' then
        return tool_info.versions()
    else
        error("Unknown type for versions field of tool " .. ctx.tool)
    end
end
