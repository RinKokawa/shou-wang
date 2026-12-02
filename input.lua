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
local hat = { u = "dpup", d = "dpdown", l = "dpleft", r = "dpright" }
local buttons = { [1] = "a", [2] = "b", [4] = "y", [6] = "rightshoulder", [8] = "start" }

-- Controllers without an SDL mapping report raw hat directions and button indices.
function input.bindUnmapped()
    function love.joystickhat(joy, index, direction)
        local button = hat[direction]
        if index == 1 and button and not joy:isGamepad() then
            love.gamepadpressed(joy, button)
        end
    end
    function love.joystickpressed(joy, index)
        local button = buttons[index]
        if button and not joy:isGamepad() then love.gamepadpressed(joy, button) end
    end
end

function input.bind(dispatch, hudActionAt)
    function love.keypressed(key, _, isrepeat)
        if not isrepeat then dispatch(keys[key]) end
    end
    function love.gamepadpressed(_, button)
        dispatch(pad[button])
    end
    input.bindUnmapped()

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
