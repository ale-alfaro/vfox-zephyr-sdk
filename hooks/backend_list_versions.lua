--- Returns a list of available Zephyr SDK versions
--- Documentation: https://mise.jdx.dev/backend-plugin-development.html#backendlistversions

---@param ctx BackendListVersionsCtx
---@return BackendListVersionsResult
function PLUGIN:BackendListVersions(ctx)
    local registry = require("registry")
    local tool_info = registry[ctx.tool]
    if not tool_info then
        error("Tool info " .. ctx.tool .. " not found in registry")
    end
    if type(tool_info.versions) == 'table' then
        return { versions = tool_info.versions }
    end
    local ok, tool = pcall(require, tool_info.name)
    if not ok then
        error("Tool " .. tool_info.name .. " could not be found in plugin")
    end
    if not tool.list_versions then
        error("Tool has no list_versions function")
    end
    return tool.list_versions()
end
