---@param _ctx { }
---@return BackendListSearchToolsResult
function PLUGIN:BackendListTools(_ctx)
    return { tools = require("registry").get_matching_names() }
end
