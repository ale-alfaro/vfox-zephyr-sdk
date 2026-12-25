---@param ctx BackendSearchToolsCtx
---@return BackendListSearchToolsResult
function PLUGIN:BackendSearchTools(ctx)
    return { tools = require("registry").get_matching_names(ctx.query) }
end
