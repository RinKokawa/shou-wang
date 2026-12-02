local layout = require("assets.title.painted.layout")

local Title = {}
Title.__index = Title

local worldWidth, worldHeight = layout.worldWidth, layout.worldHeight
local coreWidth = worldHeight * 4 / 3
local holdTime, fadeTime = 0.08, 0.24

local function viewport()
    local w, h = love.graphics.getDimensions()
    if w <= 0 or h <= 0 then return end
    local visible = math.max(coreWidth, math.min(worldWidth, w * worldHeight / h))
    local scale = math.min(w / visible, h / worldHeight)
    local left, top = (w - visible * scale) / 2, (h - worldHeight * scale) / 2
    return {
        scale = scale, left = left, top = top,
        width = visible * scale, height = worldHeight * scale,
        origin = left - (worldWidth - visible) * scale / 2,
    }
end

local function loadImage(name)
    local image = love.graphics.newImage("assets/title/painted/" .. name .. ".png", {mipmaps = true})
    image:setFilter("linear", "linear")
    image:setMipmapFilter("linear")
    return image
end

function Title.new(onStart)
    assert(type(onStart) == "function", "Title.new expects a callback to enter the game")
    local images, button = {}, nil
    for _, layer in ipairs(layout.layers) do
        images[layer.id] = loadImage(layer.id)
        if layer.id == "start" then button = layer end
    end
    assert(button, "Title layout requires a start button")
    images.start_pressed = loadImage("start_pressed")
    return setmetatable({images = images, button = button, onStart = onStart}, Title)
end

function Title:activate()
    if not self.finished and self.elapsed == nil then self.elapsed = 0 end
    return true
end

function Title:update(dt)
    if self.elapsed == nil or self.finished then return end
    self.elapsed = self.elapsed + dt
    if self.elapsed >= holdTime + fadeTime then
        self.finished = true
        self.onStart()
    end
end

function Title:keypressed(key, _, isRepeat)
    if key == "return" or key == "kpenter" or key == "space" or key == "z" then
        if not isRepeat then self:activate() end
        return true
    end
    return false
end

function Title:gamepadpressed(_, button)
    if button == "a" then return self:activate() end
    return false
end

function Title:pressAt(px, py)
    local v = viewport()
    if not v or px < v.left or px >= v.left + v.width or py < v.top or py >= v.top + v.height then
        return false
    end
    local width, height = self.images.start:getDimensions()
    local x, y = (px - v.origin) / v.scale, (py - v.top) / v.scale
    local left, top = self.button.x, self.button.y
    local extra = math.max(0, (90 - height) / 2)
    if x >= left and x < left + width and y >= top - extra and y < top + height + extra then
        return self:activate()
    end
    return false
end

function Title:mousepressed(x, y, button, isTouch)
    if button == 1 and not isTouch then return self:pressAt(x, y) end
    return false
end

function Title:touchpressed(_, x, y)
    return self:pressAt(x, y)
end

function Title:draw()
    local g = love.graphics
    local v = viewport()
    if not v then return end
    g.push("all")
    g.origin()
    g.setScissor()
    g.setColor(0.047, 0.067, 0.078, 1)
    g.rectangle("fill", 0, 0, g.getDimensions())
    g.setScissor(v.left, v.top, v.width, v.height)
    g.setColor(1, 1, 1, 1)
    for _, layer in ipairs(layout.layers) do
        local image = self.images[layer.id]
        if layer.id == "start" and self.elapsed then image = self.images.start_pressed end
        g.draw(image, v.origin + layer.x * v.scale, v.top + layer.y * v.scale, 0, v.scale, v.scale)
    end
    if self.elapsed and self.elapsed > holdTime then
        local t = math.min(1, (self.elapsed - holdTime) / fadeTime)
        g.setColor(0, 0, 0, t * t * (3 - 2 * t))
        g.rectangle("fill", v.left, v.top, v.width, v.height)
    end
    g.pop()
end

return Title
