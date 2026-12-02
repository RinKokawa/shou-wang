-- World (0, 0) is the top-left of the core, not the top-left of the Canvas.
local view = { coreW = 384, wideW = 432, height = 288 }
local g = love.graphics

function view:resize(w, h)
    if w <= 0 or h <= 0 then return false end
    self.windowW, self.windowH = w, h
    self.visibleW = math.max(self.coreW, math.min(self.wideW, w * self.height / h))
    self.scale = math.min(w / self.coreW, h / self.height)
    self.left = math.max(0, (w - self.wideW * self.scale) / 2)
    self.top = math.max(0, (h - self.height * self.scale) / 2)
    self.coreX = (w - self.coreW * self.scale) / 2

    -- The visible width is continuous. Round only the backing texture up to an
    -- even width: its world origin stays integral and the two edges are symmetric.
    local canvasW = 2 * math.ceil(self.visibleW / 2)
    if not self.canvas or self.canvasW ~= canvasW then
        if self.canvas then self.canvas:release() end
        self.canvas = g.newCanvas(canvasW, self.height, { dpiscale = 1, msaa = 0 })
        self.canvas:setFilter("nearest", "nearest")
    end
    self.canvasW = canvasW
    self.canvasLeft = (self.coreW - canvasW) / 2
    return true
end

function view:worldToScreen(x, y)
    return self.coreX + x * self.scale, self.top + y * self.scale
end

function view:screenToWorld(x, y)
    -- Half-open bounds: a press in a letterbox bar is never clamped to a cell.
    if not self.canvas or x < self.left or x >= self.windowW - self.left or
       y < self.top or y >= self.windowH - self.top then return nil end
    return (x - self.coreX) / self.scale, (y - self.top) / self.scale
end

function view:drawWorld(draw)
    g.setCanvas(self.canvas)
    g.clear(0, 0, 0, 1)
    g.push()
    g.translate(-self.canvasLeft, 0)
    draw()
    g.pop()
    g.setCanvas()

    g.clear(0.035, 0.047, 0.063, 1)
    g.setColor(1, 1, 1, 1)
    local x, y = self:worldToScreen(self.canvasLeft, 0)
    -- At intermediate ratios the surplus (<1 texel per side) is off-window.
    g.draw(self.canvas, x, y, 0, self.scale, self.scale)
end

return view
