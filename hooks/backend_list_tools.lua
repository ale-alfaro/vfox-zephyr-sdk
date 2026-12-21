local function tbl_flatten(arr)
    local result = {}

    local function flatten(arr)
        local n = #arr
        for i = 1, n do
            local v = arr[i]
            if type(v) == "table" then
                flatten(v)
            elseif v then
                table.insert(result, v)
            end
        end
    end

    flatten(arr)
    return result
end
---@param _ctx { }
---@return BackendListSearchToolsResult
function PLUGIN:BackendListTools(_ctx)
    return { tools = tbl_flatten(registry) }
end
