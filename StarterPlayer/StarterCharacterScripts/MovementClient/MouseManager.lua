local manager = {}

manager.AllowPositionHandling = false

manager.CurrentState = "NONE"

manager.GetMouseState = function() return manager.CurrentState end

return manager