local scene
local campaign = require("campaign")

local function openTitle()
    campaign.leave()
    scene = require("painted_title").new(function(resume)
        local battle = require("battle").new(openTitle, resume)
        if battle then scene = battle else openTitle() end
    end, campaign.available())
end

function love.focus(focused) if not focused then campaign.flush() end end
function love.quit() campaign.flush() end

function love.load(args)
    for _, flag in ipairs(args or {}) do
        if flag == "--watergate" then
            scene = require("watergate").new()
            return
        end
    end

    require("preferences").load()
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
