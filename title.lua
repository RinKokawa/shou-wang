local g = love.graphics
local view = require("viewport")
local layout = require("assets.title.layout")
local DENSITY, HOLD, FADE = 3, 0.08, 0.24
local Title = {}
Title.__index = Title

function Title.new(onStart)
    local images = {}
    for _, name in ipairs({"skyline", "titlemark", "start", "start_pressed"}) do
        local image = g.newImage("assets/title/" .. name .. ".png")
        local filter = name == "skyline" and "nearest" or "linear"
        image:setFilter(filter, filter)
        images[name] = image
    end
    -- layout.lua is relative to the full skyline; the viewport uses the core origin.
    local artX = (view.coreW - images.skyline:getWidth()) / 2
    local function drawBackdrop()
        g.setColor(1, 1, 1, 1)
        g.draw(images.skyline, artX, 0)
    end
    return setmetatable({images = images, artX = artX, onStart = onStart, drawBackdrop = drawBackdrop}, Title)
end

function Title:position(name)
    return self.artX + layout[name].x, layout[name].y
end

function Title:act(action, wx, wy)
    if action ~= "confirm" or self.elapsed ~= nil then return end
    if wx ~= nil then
        local x, y = self:position("start")
        local w, h = self.images.start:getDimensions()
        w, h = w / DENSITY, h / DENSITY
        local pad = math.max(0, (24 - h) / 2) -- minimum touch target height
        if wx < x or wx >= x + w or wy < y - pad or wy >= y + h + pad then return end
    end
    self.elapsed = 0
end

function Title:update(dt)
    if self.elapsed == nil or not self.onStart then return end
    self.elapsed = self.elapsed + dt
    if self.elapsed >= HOLD + FADE then
        local enter = self.onStart
        self.onStart = nil
        enter()
    end
end

function Title:drawOverlay(name, image)
    local sx, sy = view:worldToScreen(self:position(name))
    local s = view.scale / DENSITY
    g.draw(image, sx, sy, 0, s, s)
end

function Title:draw()
    view:drawWorld(self.drawBackdrop)
    self:drawOverlay("titlemark", self.images.titlemark)
    self:drawOverlay("start", self.elapsed and self.images.start_pressed or self.images.start)
    if self.elapsed and self.elapsed > HOLD then
        local t = math.min(1, (self.elapsed - HOLD) / FADE)
        g.setColor(0, 0, 0, t * t * (3 - 2 * t))
        g.rectangle("fill", view.left, view.top, view.visibleW * view.scale, view.height * view.scale)
        g.setColor(1, 1, 1, 1)
    end
end

return Title
