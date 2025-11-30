local GUI = script.Parent

local beep = false

while task.wait(0.5) do
	if beep then
		script.Parent.Visible = false
		beep = false
	else
		script.Parent.Visible = true
		beep = true
	end
end