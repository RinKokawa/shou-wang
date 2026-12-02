local view = require("viewport")
local input = {}

local keys = {
    up = "up", down = "down", left = "left", right = "right",
    ["return"] = "confirm", kpenter = "confirm", space = "confirm", z = "confirm",
    escape = "cancel", x = "cancel", acback = "cancel",
    f1 = "preview43", f2 = "preview32", f3 = "debug",
}
local pad = {
    dpup = "up", dpdown = "down", dpleft = "left", dpright = "right",
    a = "confirm", b = "cancel",
}
local hat = { u = "up", d = "down", l = "left", r = "right" }
local buttons = { "confirm", "cancel" }

function input.bind(dispatch, hudActionAt)
    function love.keypressed(key, _, isrepeat)
        if not isrepeat then dispatch(keys[key]) end
    end
    function love.gamepadpressed(_, button)
        dispatch(pad[button])
    end
    -- A generic, unmapped joystick may only supply a POV hat and button numbers.
    function love.joystickhat(joy, index, direction)
        if not joy:isGamepad() and index == 1 then dispatch(hat[direction]) end
    end
    function love.joystickpressed(joy, button)
        if not joy:isGamepad() then dispatch(buttons[button]) end
    end

    local function point(sx, sy)
        local wx, wy = view:screenToWorld(sx, sy)
        if not wx then return end
        local action = hudActionAt(wx, wy)
        if action then dispatch(action) else dispatch("confirm", wx, wy) end
    end
    function love.mousepressed(x, y, button, istouch)
        if button == 1 and not istouch then point(x, y) end
    end
    function love.touchpressed(_, x, y)
        point(x, y)
    end
end

return input
