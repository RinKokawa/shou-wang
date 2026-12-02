local g = love.graphics
local view = require("viewport")
local hud, ui = {}, {}
local ART_SCALE, MARGIN = 3, 7
local font, fontSize

function hud.load()
    for _, name in ipairs({"title", "hint_idle", "hint_move"}) do
        ui[name] = g.newImage("assets/ui/" .. name .. ".png")
    end
end

function hud.resize()
    local size = math.max(1, math.floor(8 * view.scale + 0.5))
    if size ~= fontSize then font, fontSize = g.newFont(size), size end
end

local function hintLayout(scene)
    local hint = scene.moves and ui.hint_move or ui.hint_idle
    return hint, MARGIN, view.height - MARGIN - hint:getHeight() / ART_SCALE
end

-- Hit-test the same core-anchored strip that is drawn; the B region starts at
-- x=120 in the 3x move hint PNG. Outside the strip, the press goes to the grid.
function hud.actionAt(scene, x, y)
    local hint, hx, hy = hintLayout(scene)
    if x >= hx and x < hx + hint:getWidth() / ART_SCALE and y >= hy and y < view.height - MARGIN then
        if scene.moves and x >= hx + 120 / ART_SCALE then return "cancel" end
        return "confirm"
    end
end

local function drawImage(image, x, y)
    local sx, sy = view:worldToScreen(x, y)
    local s = view.scale / ART_SCALE
    g.draw(image, sx, sy, 0, s, s)
end

local function box(x, y, w, h)
    local sx, sy = view:worldToScreen(x, y)
    g.rectangle("fill", sx, sy, w * view.scale, h * view.scale)
end

function hud.draw(scene, debugOn)
    g.setColor(1, 1, 1, 1)
    drawImage(ui.title, MARGIN, MARGIN)
    drawImage(hintLayout(scene))
    if not debugOn then return end

    local cw, ch = view.coreW, view.height
    g.setColor(0.49, 0.88, 0.82)
    box(0, 0, cw, 1)
    box(0, ch - 1, cw, 1)
    box(0, 1, 1, ch - 2)
    box(cw - 1, 1, 1, ch - 2)
    g.setColor(0.065, 0.115, 0.13, 0.96)
    box(MARGIN, 38, cw - 2 * MARGIN, 16)
    local info = ("WIN %dx%d   CANVAS %dx%d   SCALE %.3fx   CELL %d:%d   GUARD %d:%d"):format(
        view.windowW, view.windowH, view.canvasW, ch, view.scale,
        scene.col, scene.row, scene.guard.col, scene.guard.row)
    local sx, sy = view:worldToScreen(MARGIN, 46)
    g.setColor(0.85, 1, 0.93)
    g.setFont(font)
    g.printf(info, math.floor(sx + 0.5), math.floor(sy - font:getHeight() / 2 + 0.5),
             (cw - 2 * MARGIN) * view.scale, "center")
end

return hud
