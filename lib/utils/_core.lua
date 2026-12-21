local M = {}

---@alias Utils.validate.Validator
--- | type
--- | 'callable'
--- | (type | 'callable')[]
--- | fun(v: any): boolean, string?

local type_aliases = { b = "boolean", c = "callable", f = "function", n = "number", s = "string", t = "table" }
--- Returns true if object `f` can be called as a function.
---
---@param f? any Any object
---@return boolean `true` if `f` is callable, else `false`
local function is_callable(f)
    if type(f) == "function" then
        return true
    end
    local m = getmetatable(f)
    if m == nil then
        return false
    end
    return type(rawget(m, "__call")) == "function"
end

---@nodoc
---@class Utils.validate.Spec
---@field [1]  any                      Argument value
---@field [2]  Utils.validate.Validator Argument validator
---@field [3]? boolean | string         Optional flag or error message

local function is_type(val, t)
    return type(val) == t or (t == "callable" and is_callable(val))
end
---@param param_name   string
---@param val          any
---@param validator    Utils.validate.Validator
---@param message?     string                   "Expected" message
---@param allow_alias? boolean                  Allow short type names: 'n', 's', 't', 'b', 'f', 'c'
---@return string?
local function is_valid(param_name, val, validator, message, allow_alias)
    if type(validator) == "string" then
        local expected = allow_alias and type_aliases[validator] or validator

        if not expected then
            return string.format("invalid type name: %s", validator)
        end

        if not is_type(val, expected) then
            return ("%s: expected %s, got %s"):format(param_name, message or expected, type(val))
        end
    elseif is_callable(validator) then
        -- Check user-provided validation function
        local valid, opt_msg = validator(val)
        if not valid then
            local err_msg = ("%s: expected %s, got %s"):format(param_name, message or "?", tostring(val))
            err_msg = opt_msg and ("%s. Info: %s"):format(err_msg, opt_msg) or err_msg

            return err_msg
        end
    elseif type(validator) == "table" then
        for _, t in ipairs(validator) do
            local expected = allow_alias and type_aliases[t] or t
            if not expected then
                return string.format("invalid type name: %s", t)
            end

            if is_type(val, expected) then
                return -- success
            end
        end

        -- Normalize validator types for error message
        if allow_alias then
            for i, t in ipairs(validator) do
                validator[i] = type_aliases[t] or t
            end
        end

        return string.format("%s: expected %s, got %s", param_name, table.concat(validator, "|"), type(val))
    else
        return string.format("invalid validator: %s", tostring(validator))
    end
end

--- Validate function arguments.
---
--- This function has two valid forms:
---
--- 1. `Utils.validate(name, value, validator[, optional][, message])`
---
---     Validates that argument {name} with value {value} satisfies
---     {validator}. If {optional} is given and is `true`, then {value} may be
---     `nil`. If {message} is given, then it is used as the expected type in the
---     error message.
---
---     Example:
---
---     ```lua
---       function Utils.startswith(s, prefix)
---         Utils.validate('s', s, 'string')
---         Utils.validate('prefix', prefix, 'string')
---         -- ...
---       end
---     ```
---
--- Examples with explicit argument values (can be run directly):
---
--- ```lua
--- Utils.validate('arg1', {'foo'}, 'table')
---    --> NOP (success)
--- Utils.validate('arg2', 'foo', 'string')
---    --> NOP (success)
---
--- Utils.validate('arg1', 1, 'table')
---    --> error('arg1: expected table, got number')
---
--- Utils.validate('arg1', 3, function(a) return (a % 2) == 0 end, 'even number')
---    --> error('arg1: expected even number, got 3')
--- ```
---
--- If multiple types are valid they can be given as a list.
---
--- ```lua
--- Utils.validate('arg1', {'foo'}, {'table', 'string'})
--- Utils.validate('arg2', 'foo', {'table', 'string'})
--- -- NOP (success)
---
--- Utils.validate('arg1', 1, {'string', 'table'})
--- -- error('arg1: expected string|table, got number')
--- ```
---
---@note `validator` set to a value returned by |lua-type()| provides the
--- best performance.
---
---@param name      string                   Argument name
---@param value     any                      Argument value
---@param validator Utils.validate.Validator :
---   - (`string|string[]`): Any value that can be returned from |lua-type()| in addition to
---     `'callable'`: `'boolean'`, `'callable'`, `'function'`, `'nil'`, `'number'`, `'string'`, `'table'`,
---     `'thread'`, `'userdata'`.
---   - (`fun(val:any): boolean, string?`) A function that returns a boolean and an optional
---     string message.
---@param optional? boolean                  Parameter is optional (may be omitted or nil)
---@param message?  string                   message when validation fails
---@overload fun(name: string, val: any, validator: Utils.validate.Validator, message: string)
---@overload fun(spec: table<string, [any, Utils.validate.Validator, boolean | string]>)
M.validate = function (name, value, validator, optional, message)
    local err_msg ---@type string?
    if validator then -- Form 1
        -- Check validator as a string first to optimize the common case.
        local ok = (type(value) == validator) or (value == nil and optional == true)
        if not ok then
            local msg = type(optional) == "string" and optional or message --[[@as string?]]
            -- Check more complicated validators
            err_msg = is_valid(name, value, validator, msg, false)
        end
    else
        error("invalid arguments")
    end

    if err_msg then
        error(err_msg, 2)
    end
end
---@generic T
---@param x T | T[]
---@return T[]
function M.ensure_list(x)
    if type(x) == "table" then
        return x
    end
    return { x }
end

--- Return a list of all keys used in a table.
--- However, the order of the return table of keys is not guaranteed.
---
---@see From https://github.com/premake/premake-core/blob/master/src/base/table.lua
---
---@generic T
---@param t table<T, any> (table) Table
---@return T[] : List of keys
function M.tbl_keys(t)
    M.validate("t", t, "table")
    ---@cast t table<any, any>

    local keys = {}
    for k in pairs(t) do
        table.insert(keys, k)
    end
    return keys
end

--- Return a list of all values used in a table.
--- However, the order of the return table of values is not guaranteed.
---
---@generic T
---@param t table<any, T> (table) Table
---@return T[] : List of values
function M.tbl_values(t)
    M.validate("t", t, "table")

    local values = {}
    for _, v in pairs(
        t --[[@as table<any,any>]]
    ) do
        table.insert(values, v)
    end
    return values
end
--- Applies function `fn` to all values of table `t`, in `pairs()` iteration order (which is not
--- guaranteed to be stable, even when the data doesn't change).

---@generic K, V
---@param fn fun(value: V): any Function
---@param t  table<K, V>        Table
---@return table<K, any> Table of transformed values
M.tbl_map = function (fn, t)
    local rettab = {}
    for k, v in pairs(t) do
        rettab[k] = fn(v)
    end
    return rettab
end
---@generic T
---@param fn fun(value: T): any Function
---@param t  T[]                list
---@return table<any>: list of transformed values
function M.list_map(fn, t)
    ---@cast t table<any, any>
    local rettab = {} ---@type table<any, any>
    for _, v in ipairs(t) do
        rettab[#rettab + 1] = fn(v)
    end
    return rettab
end

---@param t table List-like table
---@return table Flattened copy of the given list-like table
function M.tbl_flatten(arr)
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

--- Filter a table using a predicate function
---
---@generic T
---@param fn fun(value: T): boolean (function) Function
---@param t  T[]                    (list): list
---@return T[] : Table of filtered values
function M.list_filter(fn, t)
    ---@cast t table<any, any>

    local rettab = {} ---@type table<any, any>
    for _, entry in ipairs(t) do
        if fn(entry) then
            rettab[#rettab + 1] = entry
        end
    end
    return rettab
end
---@class M.tbl_contains.Opts
---@inlinedoc
---
--- `value` is a function reference to be checked (default false)
---@field predicate? boolean

--- Checks if a table contains a given value, specified either directly or via
--- a predicate that is checked for each value.
---
--- Example:
---
---
--- M.tbl_contains({ 'a', { 'b', 'c' } }, function(v)
---   return M.deep_equal(v, { 'b', 'c' })
--- end, { predicate = true })
---
---
---
---@see M.tbl_contains
---
---@param t     table               Table to check
---@param value any                 Value to compare or predicate function reference
---@param opts? M.tbl_contains.Opts Keyword arguments |kwargs|:
---@return boolean `true` if `t` contains `value`
function M.tbl_contains(t, value, opts)
    ---@cast t table<any, any>

    local pred ---@type fun(v: any): boolean?
    if opts and opts.predicate then
        M.validate("value", value, "callable")
        pred = value
    else
        pred = function (v)
            return v == value
        end
    end

    for _, v in pairs(t) do
        if pred(v) then
            return true
        end
    end
    return false
end
--- Enumerates key-value pairs of a table, ordered by key.
---
---@see Based on https://github.com/premake/premake-core/blob/master/src/base/table.lua
---
---@generic T: table, K, V
---@param t T Dict-like table
---@return fun(table: table<K, V>, index?: K): K, V # |for-in| iterator over sorted keys and their values
---@return T
function M.spairs(t, fsort)
    M.validate("t", t, "table")
    ---@cast t table<any, any>

    -- collect the keys
    local keys = {} ---@type string[]
    for k in pairs(t) do
        table.insert(keys, k)
    end
    if fsort then
        fsort(keys)
    else
        table.sort(keys)
    end

    -- Return the iterator function.
    local i = 0
    return function()
        i = i + 1
        if keys[i] then
            return keys[i], t[keys[i]]
        end
    end,
        t
end
--- Checks if a table is empty.
---
---@see https://github.com/premake/premake-core/blob/master/src/base/table.lua
---
---@param t table Table to check
---@return boolean `true` if `t` is empty
function M.tbl_isempty(t)
    M.validate("t", t, "table")
    return next(t) == nil
end

--- We only merge empty tables or tables that are not list-like (indexed by consecutive integers
--- starting from 1)
local function can_merge(v)
    return type(v) == "table" and (M.tbl_isempty(v) or not M.islist(v))
end

--- Recursive worker for tbl_extend
---@param behavior    'error' | 'keep' | 'force' | fun(key: any, prev_value: any?, value: any): any
---@param deep_extend boolean
---@param ...         table<any, any>
local function tbl_extend_rec(behavior, deep_extend, ...)
    local ret = {} ---@type table<any, any>

    for i = 1, select("#", ...) do
        local tbl = select(i, ...) --[[@as table<any,any>]]
        if tbl then
            for k, v in pairs(tbl) do
                if deep_extend and can_merge(v) and can_merge(ret[k]) then
                    ret[k] = tbl_extend_rec(behavior, true, ret[k], v)
                elseif type(behavior) == "function" then
                    ret[k] = behavior(k, ret[k], v)
                elseif behavior ~= "force" and ret[k] ~= nil then
                    if behavior == "error" then
                        error("key found in more than one map: " .. k)
                    end -- Else behavior is "keep".
                else
                    ret[k] = v
                end
            end
        end
    end

    return ret
end

---@param behavior    MergeTableBehavior
---@param deep_extend boolean
---@param ...         table<any, any>
local function tbl_extend(behavior, deep_extend, ...)
    if behavior ~= "error" and behavior ~= "keep" and behavior ~= "force" and type(behavior) ~= "function" then
        error('invalid "behavior": ' .. tostring(behavior))
    end

    local nargs = select("#", ...)

    if nargs < 2 then
        error(("wrong number of arguments (given %d, expected at least 3)"):format(1 + nargs))
    end

    for i = 1, nargs do
        M.validate("after the second argument", select(i, ...), "table")
    end

    return tbl_extend_rec(behavior, deep_extend, ...)
end

--- Merges two or more tables.
---
---
---@param behavior MergeTableBehavior Decides what to do if a key is found in more than one map:
---@param ...      table              Two or more tables
---@return table : Merged table
function M.tbl_extend(behavior, ...)
    return tbl_extend(behavior, false, ...)
end

--- Merges recursively two or more tables.
---
--- Only values that are empty tables or tables that are not |lua-list|s (indexed by consecutive
--- integers starting from 1) are merged recursively. This is useful for merging nested tables
--- like default and user configurations where lists should be treated as literals (i.e., are
--- overwritten instead of merged).
---
---
---@generic T1: table
---@generic T2: table
---@param behavior MergeTableBehavior
---@param ...      T2                 Two or more tables
---@return T1 | T2 (table) Merged table
function M.tbl_deep_extend(behavior, ...)
    return tbl_extend(behavior, true, ...)
end
--- Checks if a table is a list (array-like, indexed by consecutive integers starting from 1).
---@param t table
---@return boolean
function M.islist(t)
    if type(t) ~= "table" then
        return false
    end
    local count = 0
    for _ in pairs(t) do
        count = count + 1
    end
    for i = 1, count do
        if t[i] == nil then
            return false
        end
    end
    return true
end

--- Extends a list-like table with the values of another list-like table.
---
--- NOTE: This mutates dst!
---
---@generic T: table
---@param dst    T        List which will be modified and appended to
---@param src    table    List from which values will be inserted
---@param start  integer? Start index on src. Defaults to 1
---@param finish integer? Final index on src. Defaults to `#src`
---@return T dst
function M.list_extend(dst, src, start, finish)
    M.validate("dst", dst, "table")
    M.validate("src", src, "table")
    M.validate("start", start, "number", true)
    M.validate("finish", finish, "number", true)
    for i = start or 1, finish or #src do
        table.insert(dst, src[i])
    end
    return dst
end

return M
