---@param ctx BackendSearchToolsCtx
---@return BackendListSearchToolsResult
function PLUGIN:BackendSearchTools(ctx)
    local registry = require("registry")

    return { tools = registry.get_matching(ctx.query) }
end
