local M = require("semver")
local semver_pattern = "^v([0-9]+%.[0-9]+%.[0-9]+)$"
local semver_prerelease_pattern = "^v([0-9]+%.[0-9]+%.[0-9]+)%-(%w+)$"

---@param version     string
---@param constraints ReleasesConstraints
---@return boolean
function M.check_version(version, constraints)
    Utils.validate("version", version, "string")
    Utils.validate("constraints", constraints, "table")
    local pattern = constraints.prereleases and semver_prerelease_pattern or semver_pattern
    local semver = version:match(pattern) or ""
    if semver == "" then
        return false
    end
    if constraints.version then
        local min, max = constraints.version.min, constraints.version.max

        if min and Utils.semver.compare(semver, min) < 0 then
            return false
        end
        if max and Utils.semver.compare(semver, max) > 0 then
            return false
        end
    end
    return true
end

M.sort = function (versions)
    Utils.validate("versions", versions, Utils.islist)
    table.sort(versions, function (a, b)
        return Utils.semver.compare(a, b) < 0
    end)
    return versions
end

return M
