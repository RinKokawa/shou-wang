local scene

local function openTitle()
    scene = require("painted_title").new(function()
        scene = require("battle").new(openTitle)
    end)
end

function love.load(args)
    for _, flag in ipairs(args or {}) do
        if flag == "--watergate" then
            scene = require("watergate").new()
            return
        end
    end

    openTitle()
    require("input").bindUnmapped()
end

function love.draw()
    scene:draw()
end

function love.update(dt)
    scene:update(dt)
end

function love.keypressed(key, scancode, repeated)
    if key == "f1" or key == "f2" then
        if not repeated and love.system.getOS() ~= "Android" then
            love.window.updateMode(key == "f1" and 768 or 864, 576, {fullscreen = false})
        end
    else
        scene:keypressed(key, scancode, repeated)
    end
end

function love.gamepadpressed(joy, button)
    scene:gamepadpressed(joy, button)
end

function love.mousepressed(x, y, button, isTouch)
    scene:mousepressed(x, y, button, isTouch)
end

function love.touchpressed(id, x, y)
    scene:touchpressed(id, x, y)
end
