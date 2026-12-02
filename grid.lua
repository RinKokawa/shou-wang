-- level.lua uses zero-based cells on the full 432px map. Keep the engine's
-- core-relative world origin: shift the map (art AND grid) once, not on resize.
local level = require("level")
local view = require("viewport")
local grid = { mapLeft = (view.coreW - view.wideW) / 2, cols = #level.rows[1], rows = #level.rows }
local x0, y0, tile = grid.mapLeft + level.originX, level.originY, level.tile

function grid.cellXY(col, row)
    return x0 + col * tile, y0 + row * tile
end

function grid.cellAt(x, y)
    local col, row = math.floor((x - x0) / tile), math.floor((y - y0) / tile)
    if col >= 0 and col < grid.cols and row >= 0 and row < grid.rows then return col, row end
end

function grid.visibleColumns()
    local width = view.visibleW or view.coreW
    local left = (view.coreW - width) / 2
    return math.max(0, math.ceil((left - x0) / tile)),
           math.min(grid.cols - 1, math.floor((left + width - x0) / tile) - 1)
end

function grid.key(col, row)
    return row * grid.cols + col
end

local function passable(col, row, enemy)
    local line = level.rows[row + 1]
    return line and col >= 0 and line:sub(col + 1, col + 1) == "." and
           not (col == enemy.col and row == enemy.row)
end

-- The preview and the actual walk use the same bounded flood fill. Each node
-- keeps its predecessor so the guard follows the legal route, not a diagonal.
local neighbors = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}}
function grid.reachable(guard, enemy, range)
    local start = { col = guard.col, row = guard.row, dist = 0 }
    local queue, head = {start}, 1
    local seen = { [grid.key(start.col, start.row)] = start }
    while head <= #queue do
        local node = queue[head]
        head = head + 1
        if node.dist < range then
            for _, d in ipairs(neighbors) do
                local c, r = node.col + d[1], node.row + d[2]
                local id = grid.key(c, r)
                if not seen[id] and passable(c, r, enemy) then
                    local nextNode = { col = c, row = r, dist = node.dist + 1, prev = node }
                    seen[id], queue[#queue + 1] = nextNode, nextNode
                end
            end
        end
    end
    return seen
end

return grid
