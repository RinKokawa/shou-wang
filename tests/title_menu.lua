-- Staged as main.lua by verify.ps1 -Menu. Two real app processes share only
-- their unique test identity, never the player's preferences or checkpoint.
require('game')
local C=require('campaign')
local prefs=require('preferences')
local loadGame,updateGame=love.load,love.update
local task, expectQuit
local quitGame=love.quit
function love.quit()
    assert(expectQuit,'menu exited before affirmative confirmation')
    quitGame()
end
local function wait(n) for _=1,n do coroutine.yield() end end
local function pad(key) love.gamepadpressed(nil,key) end
local function key(k) love.keypressed(k,k,false) end
local function frame(name)
    local done=false
    love.graphics.captureScreenshot(function(im)
        local f=assert(io.open(love.filesystem.getSource()..'/actual-'..name..'.png','wb'))
        f:write(im:encode('png'):getString()); f:close(); done=true
    end)
    repeat wait(1) until done
end
local function snapshot(t)
    if type(t)~='table' then return tostring(t) end
    local fields={}
    for k,v in pairs(t) do fields[#fields+1]=k..'='..snapshot(v) end
    table.sort(fields); return '{'..table.concat(fields,';')..'}'
end
local function first()
    assert(not C.available()); key('f1'); wait(2); frame('menu-4x3'); key('f2'); wait(2)
    frame('menu-3x2')
    -- Disabled Continue and background clicks must not start a new game.
    local function tap(x,y)
        love.touchpressed(1,x*864/1800,y*576/1200,0,0,1); wait(22)
    end
    tap(200,438); tap(1200,600); assert(not C.available())
    pad('dpdown'); pad('a') -- skip disabled Continue; open Settings
    pad('a'); assert(not prefs.hints)
    tap(200,500); assert(not prefs.stick); frame('menu-settings'); pad('b')
    pad('dpup'); key('return'); wait(24); assert(C.available())
    pad('a'); pad('a'); pad('a'); pad('y'); assert(C.state().turn==2)
    pad('a'); pad('dpright'); pad('a'); assert(C.state().phase=='act')
    pad('dpleft'); love.focus(false)
    assert(love.filesystem.write('expected.txt',snapshot(C.state())))
    pad('start'); pad('dpdown'); pad('dpdown'); pad('a') -- return to title
    pad('dpup'); pad('a'); pad('b') -- new game -> cancel overwrite
    assert(C.available()); pad('dpup'); pad('a'); pad('a') -- quit -> cancel
    pad('a'); pad('dpdown'); expectQuit=true; pad('a') -- quit -> confirm
    print('PASS: four title actions, settings, touch, save, safe cancel and quit')
    wait(4); error('exit confirmation did not close the game')
end
local function second()
    assert(C.available() and not prefs.hints and not prefs.stick)
    pad('a'); wait(24) -- Continue is initially focused with a save
    assert(snapshot(C.state())==love.filesystem.read('expected.txt'),'cold resume differs')
    pad('b'); local s=C.state(); assert(s.phase=='move' and s.units[1].x==3 and s.units[1].y==4,'move undo lost')
    pad('start'); pad('dpdown'); pad('dpdown'); pad('a')
    pad('dpup'); pad('a'); pad('dpdown'); pad('a'); wait(24)
    assert(C.state().phase=='deploy' and C.state().turn==1,'overwrite did not reset battle')
    pad('a'); for _=1,3 do pad('y') end
    assert((C.state().phase=='won' or C.state().phase=='lost') and not C.available())
    love.filesystem.remove('expected.txt');love.filesystem.remove('menu-settings-v1.txt')
    print('PASS: settings and full battle resume across processes, move undo, overwrite, completed save cleared')
    expectQuit=true; love.event.quit(0)
end
function love.load(args)
    assert(args[2]:match('^watchpost%-menu%-test%-')); love.filesystem.setIdentity(args[2]); loadGame({})
    task=coroutine.create(args[1]=='first' and first or second)
end
function love.update()
    updateGame(1/60)
    if coroutine.status(task)~='dead' then local ok,err=coroutine.resume(task); assert(ok,debug.traceback(task,tostring(err))) end
end
function love.errorhandler(msg) print(debug.traceback(msg)); return function() return 1 end end
