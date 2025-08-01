local manager = {}

manager.AllowPositionHandling = true

manager.CurrentState = "NONE"

manager.GetMouseState = function() return manager.CurrentState end

return manager