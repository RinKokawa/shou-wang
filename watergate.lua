local view = require("viewport")
local scene = require("scene")
local input = require("input")
local hud = require("hud")
local Title = require("title")
local menu
local Watergate = {}
local debugOn = false
local previews = { preview43 = 768, preview32 = 864 }

local function resize()
    if view:resize(love.graphics.getDimensions()) and not menu then hud.resize() end
end

local function enterWatergate()
    scene.load()
    hud.load()
    if view.canvas then hud.resize() end
    menu = nil
end

local function dispatch(action, ...)
    if not action then return end
    if previews[action] then
        if love.system.getOS() ~= "Android" then
            love.window.updateMode(previews[action], 576, { fullscreen = false })
            resize()
        end
    elseif menu then
        menu:act(action, ...)
    elseif action == "debug" then
        debugOn = not debugOn
    else
        scene:act(action, ...)
    end
end

function Watergate.new()
    love.graphics.setDefaultFilter("nearest", "nearest")
    menu = Title.new(enterWatergate)
    love.resize = resize
    resize()
    input.bind(dispatch, function(x, y)
        if not menu then return hud.actionAt(scene, x, y) end
    end)
    return Watergate
end

function Watergate:update(dt)
    if menu then menu:update(dt) else scene.update(dt) end
end

function Watergate:draw()
    if not view.canvas then return end
    if menu then menu:draw(); return end
    view:drawWorld(scene.draw)
    hud.draw(scene, debugOn)
end

return Watergate
