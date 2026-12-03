function love.conf(t)
    t.version = "11.5"
    t.identity = "watchpost-grid"
    t.window.title = "守·望"
    t.window.icon = "assets/icon.png"
    t.window.width = 768
    t.window.height = 576
    local android = love._os == "Android"
    t.window.resizable = not android
    t.window.fullscreen = android
    t.window.fullscreentype = "desktop"
    t.window.highdpi = true
    -- Render and receive pointer events in drawable pixels, including on Android.
    t.window.usedpiscale = false
    t.window.msaa = 0
    t.modules.audio = false
    t.modules.physics = false
end
