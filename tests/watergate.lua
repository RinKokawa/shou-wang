-- Windows / LÖVE 11.5 integration test, staged by verify.ps1.
function love.errorhandler(msg)
    print(debug.traceback(msg)); return function() return 1 end
end
require("game")
local scene, view, grid = require("scene"), require("viewport"), require("grid")
local ffi = require("ffi")
ffi.cdef[[
    typedef struct SDL_Joystick SDL_Joystick;
    int SDL_SetHint(const char *name, const char *value);
    int SDL_JoystickAttachVirtual(int type, int axes, int buttons, int hats);
    int SDL_IsGameController(int index);
    SDL_Joystick *SDL_JoystickOpen(int index);
    int SDL_JoystickSetVirtualButton(SDL_Joystick *, int button, unsigned char state);
    void SDL_JoystickClose(SDL_Joystick *);
    int SDL_JoystickDetachVirtual(int index);
]]
local sdl = ffi.load("SDL2")
local function wait(n) for _ = 1, n do coroutine.yield() end end

local function capture(name)
    local frame
    love.graphics.captureScreenshot(function(image) frame = image end)
    for _ = 1, 120 do if frame then break end; wait(1) end
    assert(frame, "no rendered frame: " .. name)
    local out = assert(io.open(love.filesystem.getSource() .. "/actual-" .. name .. ".png", "wb"))
    out:write(frame:encode("png"):getString()); out:close()
    return frame
end

local function compare(actual, ref, label, tolerance)
    local w, h = ref:getDimensions()
    assert(actual:getWidth() == w and actual:getHeight() == h, "wrong capture size: " .. label)
    local worst = 0
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            local r,g,b = actual:getPixel(x,y)
            local u,v,z = ref:getPixel(x,y)
            worst = math.max(worst, math.abs(r-u), math.abs(g-v), math.abs(b-z))
        end
    end
    worst = math.floor(worst * 255 + 0.5)
    print(("%s: %dx%d, max RGB difference = %d/255"):format(label, w, h, worst))
    assert(worst <= tolerance, "pixel mismatch: " .. label)
end

local function preset(key, w)
    love.event.push("keypressed", key, key, false); wait(4)
    assert(view.windowW == w and view.windowH == 576 and view.scale == 2)
end

local function landed(name, tileScreenX)
    assert(not scene.moves and not scene.walk and scene.col == 12 and scene.row == 9)
    assert(scene.guard.col == scene.col and scene.guard.row == scene.row)
    local x,y = view:worldToScreen(grid.cellXY(12,9))
    assert(x == tileScreenX and y == 288, "wrong landing tile on screen")
    local frame = capture(name)
    local function pixel(dx, dy, sprite, u, v)
        local r,g,b = frame:getPixel(x + dx * 2, y + dy * 2)
        local a,e,f = love.image.newImageData("assets/sprites/" .. sprite .. ".png"):getPixel(u,v)
        assert(r == a and g == e and b == f, sprite .. " not drawn at the landing tile")
    end
    pixel(1, 1, "cursor", 1, 1)        -- opaque gold corner
    pixel(8, -9, "guard_s", 12, 8)     -- helmet above the cell's top edge
    return frame
end

local sawBridgeWalk = false
local function verify(startWith)
    -- SDL virtual GAMECONTROLLER with standard mappings. Go through the real
    -- SDL -> love.gamepadpressed -> input.lua route, not scene:act directly.
    -- updateMode may recreate a non-foreground Win32 window during the test.
    sdl.SDL_SetHint("SDL_JOYSTICK_ALLOW_BACKGROUND_EVENTS", "1")
    local index = sdl.SDL_JoystickAttachVirtual(1,6,15,0)
    assert(index >= 0 and sdl.SDL_IsGameController(index) ~= 0)
    local pad = sdl.SDL_JoystickOpen(index); assert(pad ~= nil); wait(4)
    local function tap(b)
        assert(sdl.SDL_JoystickSetVirtualButton(pad,b,1) == 0); wait(3)
        assert(sdl.SDL_JoystickSetVirtualButton(pad,b,0) == 0); wait(3)
    end
    local A, B, DOWN, LEFT = 0, 1, 12, 13
    preset("f1", 768); local titleCore = capture("title-4x3")
    assert(love.window.updateMode(1000,576)); love.resize(); wait(3)
    love.event.push("mousepressed", 1,200,1,false,1) -- letterbox
    local px,py = view:worldToScreen(184,120) -- guard cell, not the start button
    love.event.push("touchpressed", 1,px,py,0,0,1)
    love.event.push("touchreleased", 1,px,py,0,0,0)
    love.event.push("keypressed", "return","return",true) -- key repeat must not start
    tap(LEFT); wait(24)
    preset("f2", 864); local titleWide = capture("title-3x2")
    local coreCrop = love.image.newImageData(768,576)
    coreCrop:paste(titleWide, 0,0, 48,0, 768,576)
    compare(titleCore, coreCrop, "title: F1 vs F2 core", 2)
    local r,g,b = titleWide:getPixel(700,300)
    local u,v,z = love.image.newImageData("assets/title/skyline.png"):getPixel(350,150)
    assert(r == u and g == v and b == z, "title skyline not drawn")

    local bx,by = view:worldToScreen(60,88) -- inside the button after the resize
    if startWith == "pad" then assert(sdl.SDL_JoystickSetVirtualButton(pad,A,1) == 0)
    elseif startWith == "mouse" then love.event.push("mousepressed", bx,by,1,false,1)
    elseif startWith == "touch" then love.event.push("touchpressed", 1,bx,by,0,0,1)
    else love.event.push("keypressed", "return","return",false) end
    wait(2)
    local pressed = capture("title-pressed")
    local x,y = view:worldToScreen(19,83)
    assert(math.abs(pressed:getPixel(x,y) - titleWide:getPixel(x,y)) > 0.04, "missing pressed art")
    if startWith == "pad" then assert(sdl.SDL_JoystickSetVirtualButton(pad,A,0) == 0) end
    love.event.push("keypressed", "return","return",false) -- during transition; must not select guard
    wait(24)
    assert(not scene.moves and scene.col == 12 and scene.row == 7)
    print("PASS: title -> watergate via " .. startWith .. ", no action leaked to the field")

    -- Allow 2/255 for possible driver rounding on alpha-blended pixels.
    assert(love.window.updateMode(1152,864)); love.resize(); wait(4)
    compare(capture("idle-4x3"), love.image.newImageData("reference/watergate-4x3.png"), "idle 4:3", 2)
    tap(A)
    local count = 0; for _ in pairs(scene.moves) do count = count + 1 end
    assert(count == 11 and not scene.moves[grid.key(11,7)])
    tap(LEFT); tap(A) -- water beside the bridge
    assert(scene.moves and not scene.walk and scene.guard.col == 12 and scene.guard.row == 7)
    tap(B); assert(not scene.moves and scene.col == 12 and scene.row == 7)
    tap(A); tap(DOWN); tap(DOWN)
    assert(scene.moves[grid.key(12,9)].dist == 2 and scene.col == 12 and scene.row == 9)
    assert(love.window.updateMode(1296,864)); love.resize(); wait(4)
    compare(capture("preview-3x2"), love.image.newImageData("reference/watergate-3x2.png"), "preview 3:2", 2)
    wait(3); tap(A)
    for _ = 1, 180 do if not scene.walk then break end; wait(1) end
    assert(sawBridgeWalk, "missing two-step walk")
    preset("f1", 768); local core = landed("landed-4x3", 352)
    preset("f2", 864); local wide = landed("landed-3x2", 400)
    local crop = love.image.newImageData(768,576)
    crop:paste(wide, 0,0, 48,0, 768,576)
    compare(core, crop, "landed F1 vs F2 core", 0)
    preset("f1", 768); assert(scene.col == 12 and scene.row == 9 and scene.guard.row == 9)

    local function touch(x,y)
        local sx,sy = view:worldToScreen(x,y)
        love.event.push("touchpressed", 1,sx,sy,0,0,1); wait(2)
        love.event.push("touchreleased", 1,sx,sy,0,0,0); wait(2)
    end
    for _, wh in ipairs({{1000,576}, {768,700}, {811,576}, {1280,960}, {1620,1080}}) do
        assert(love.window.updateMode(wh[1],wh[2])); love.resize(); wait(3)
        touch(184,152); assert(scene.moves) -- center of landed guard's cell
        if view.left > 0 or view.top > 0 then
            love.event.push("mousepressed", 1,1,1,false,1); wait(2)
            assert(scene.moves and scene.col == 12 and scene.row == 9)
        end
        touch(57,272); assert(not scene.moves and scene.row == 9) -- B in lower-left hint
    end
    assert(not grid.reachable({col=13,row=12}, scene.enemy, 3)[grid.key(13,13)])
    sdl.SDL_JoystickClose(pad); assert(sdl.SDL_JoystickDetachVirtual(index) == 0)
    print("PASS: pad select/down/down/commit, blocked water & enemy, landing, F1/F2, touch select/cancel")
    love.event.quit(0)
end

local loadGame, updateGame = love.load, love.update
local task
function love.load(args)
    loadGame(args)
    task = coroutine.create(function() verify(args[1] or "pad") end)
end
function love.update()
    if scene.walk and not sawBridgeWalk then
        local p = scene.walk.path
        assert(#p == 3)
        for i, node in ipairs(p) do assert(node.col == 12 and node.row == 6 + i) end
        sawBridgeWalk = true
    end
    updateGame(1/60) -- deterministic pressed/fade/walk frames, even during PNG encoding
    if coroutine.status(task) ~= "dead" then
        local ok, msg = coroutine.resume(task)
        if not ok then error(debug.traceback(task, msg)) end
    end
end
