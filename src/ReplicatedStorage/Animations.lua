local module = {}

module["LeftTurn"] = "rbxassetid://102843770732826"
module["RightTurn"] = "rbxassetid://98427709343611"

module.GetAnimation = function(name: string)
    return module[name]
end

return module