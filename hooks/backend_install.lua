---@param ctx BackendInstallCtx
---@return BackendInstallResult
function PLUGIN:BackendInstall(ctx)
    local ok, tool = pcall(require, ctx.tool)
    if not ok or not tool then
        error("Tool " .. ctx.tool .. "not found")
    end
    if not tool.install then
        error("Tool has no install function")
    end
    require('log').debug("Preparing to install tool: ", ctx.tool)
    tool.install(ctx)
    return {}
end
