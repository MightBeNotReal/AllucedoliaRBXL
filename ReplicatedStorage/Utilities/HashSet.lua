local HashSet = {}
setmetatable(HashSet, {
    __call = function (cls, ...)
        return cls.New(...)
    end
})

function HashSet.New ()
    local _reverse_set = {}
    local _hashset = {}

    local mt = {__index = function(t, key) return _reverse_set[key] end,
                __newindex = function(t, key, value) return end,
                __len = function(t) return #_hashset end,
                __iter = function(t)
                    local i = 0
                    return function()
                        i += 1
                        if i > #_hashset then return nil end
                        return i, _hashset[i]
                    end
                end}
    
    local t = {}

    function t:Add (value)
        if _reverse_set[value] then
            return
        else
            _hashset[#_hashset + 1] = value
            _reverse_set[value] = true
        end
    end

    function t:Find (value)
        for i = 1, #_hashset do
            if _hashset[i] == value then return true end
        end
        return false
    end

    function t:Remove (value)
        for i = 1, #_hashset do
            if _hashset[i] == value then
                local _ = table.remove(_hashset, i)
                _reverse_set[_] = nil
                return _
            end
        end
        return nil
    end

    return setmetatable(t, mt)
end

return HashSet