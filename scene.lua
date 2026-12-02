local g = love.graphics
local level = require("level")
local grid = require("grid")
local scene = {
    col = level.guard[1], row = level.guard[2], -- cursor
    guard = { col = level.guard[1], row = level.guard[2] },
    enemy = { col = level.enemy[1], row = level.enemy[2] },
}
local RANGE, STEP_TIME = 3, 0.13
local directions = { up = {0, -1}, down = {0, 1}, left = {-1, 0}, right = {1, 0} }
local chunks, sprites = {}, {}

function scene.load()
    for r = 0, 2 do
        for c = 0, 2 do
            local image = g.newImage(("assets/chunks/r%dc%d.png"):format(r, c))
            chunks[#chunks + 1] = { image, grid.mapLeft + c * image:getWidth(), r * image:getHeight() }
        end
    end
    for _, name in ipairs({"guard_s", "raider_n", "shadow", "move", "cursor"}) do
        sprites[name] = g.newImage("assets/sprites/" .. name .. ".png")
    end
end

-- Idle -> select the guard -> preview reachable tiles -> confirm and walk.
-- Cancel only backs out of the preview; no action can interrupt a committed walk.
function scene:act(action, wx, wy)
    if self.walk then return end
    local d = directions[action]
    if d then
        local first, last = grid.visibleColumns()
        self.col = math.max(first, math.min(last, self.col + d[1]))
        self.row = math.max(0, math.min(grid.rows - 1, self.row + d[2]))
    elseif action == "cancel" then
        self.moves = nil
        self.col, self.row = self.guard.col, self.guard.row
    elseif action == "confirm" then
        if wx then
            local col, row = grid.cellAt(wx, wy)
            if not col then return end
            self.col, self.row = col, row
        end
        if not self.moves then
            if self.col == self.guard.col and self.row == self.guard.row then
                self.moves = grid.reachable(self.guard, self.enemy, RANGE)
            end
            return
        end
        local dest = self.moves[grid.key(self.col, self.row)]
        if not dest or dest.dist == 0 then return end
        local path, node = {}, dest
        while node do
            path[node.dist + 1] = node
            node = node.prev
        end
        self.moves = nil
        self.walk = { path = path, elapsed = 0 }
    end
end

function scene.update(dt)
    local walk = scene.walk
    if not walk then return end
    walk.elapsed = walk.elapsed + dt
    if walk.elapsed >= (#walk.path - 1) * STEP_TIME then
        local dest = walk.path[#walk.path]
        scene.guard.col, scene.guard.row = dest.col, dest.row
        scene.walk = nil
    end
end

local function guardPosition()
    local walk = scene.walk
    if not walk then return scene.guard.col, scene.guard.row end
    local progress = walk.elapsed / STEP_TIME
    local i = math.min(math.floor(progress) + 1, #walk.path - 1)
    local a, b, t = walk.path[i], walk.path[i + 1], progress - (i - 1)
    return a.col + (b.col - a.col) * t, a.row + (b.row - a.row) * t
end

local function feet(col, row)
    local x, y = grid.cellXY(col, row)
    return math.floor(x + level.tile / 2 + 0.5), math.floor(y + level.tile - 3 + 0.5)
end

function scene.draw()
    g.setColor(1, 1, 1, 1)
    for _, chunk in ipairs(chunks) do g.draw(chunk[1], chunk[2], chunk[3]) end
    if scene.moves then
        for _, node in pairs(scene.moves) do g.draw(sprites.move, grid.cellXY(node.col, node.row)) end
    end

    local gx, gy = feet(guardPosition())
    local ex, ey = feet(scene.enemy.col, scene.enemy.row)
    g.draw(sprites.shadow, gx - 8, gy - 10)
    g.draw(sprites.shadow, ex - 8, ey - 10)
    -- Both character PNGs have their foot anchor at (12,30).
    if gy > ey then g.draw(sprites.raider_n, ex - 12, ey - 30) end
    g.draw(sprites.guard_s, gx - 12, gy - 30)
    if gy <= ey then g.draw(sprites.raider_n, ex - 12, ey - 30) end
    g.draw(sprites.cursor, grid.cellXY(scene.col, scene.row))
end

return scene
