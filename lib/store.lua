local file = require("file")
local json = require("json")
local M = {}

local CACHE_TTL = 12 * 60 * 60 -- 12 hours in seconds

--- Cached versions, refetched once older than CACHE_TTL. A failed fetch falls back to the stale cache.
---@param store_name string
---@param fetch_fn   fun(): Version[]?
---@return Version[]
function M.fetch_versions(store_name, fetch_fn)
    local path = file.join_path(RUNTIME.cacheDirPath or RUNTIME.pluginDirPath, store_name .. "_versions_store.json")
    local stat = file.stat(path)
    if stat and os.time() - (stat.modified or 0) < CACHE_TTL then
        return json.decode(file.read(path))
    end

    local versions = fetch_fn()
    if not versions then
        require("log").warn("Could not fetch versions online for " .. store_name)
        return stat and json.decode(file.read(path)) or {}
    end

    local f = assert(io.open(path, "w"))
    f:write(json.encode(versions))
    f:close()
    return versions
end

return M
