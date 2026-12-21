local M = {}

---@param ctx BackendListVersionsCtx
---@return BackendListVersionsResult
M.list_versions = function (ctx)
    return require('zephyr').list_versions()
end
--- Generates and installs the west shim script into the mise install path.
--- Uses `uv add --script -r requirements-west.in` to resolve and inline all
--- Python dependencies (including platform markers) at install time.
---@param ctx BackendInstallCtx The mise-provided install context
function M.install(ctx)
    local patched = ctx
    patched.options = patched.options or {}
    patched.options.target = 'arm-zephyr-eabi'
    return require('zephyr').install(patched)
end
return M
