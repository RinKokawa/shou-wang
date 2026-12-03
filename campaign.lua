-- The gate encounter is deterministic. Store decisions plus the cursor at each
-- decision, so even cancelling a half-finished move works after a cold start.
local rules = require('rules')
local C = setmetatable({}, {__index = rules})
local file = 'gate-v1.save'
local history, dirty, delay
local commands = {p='primary', b='cancel', e='endTurn'}
local function ended() local p=rules.state().phase; return p=='won' or p=='lost' end
local function read()
    if not love.filesystem.getInfo(file, 'file') then return end
    local data = love.filesystem.read(file)
    if not data then return end
    local log,x,y = data:match('^gate1\n([pbe0-7]*)@([0-7])([0-7])\n$')
    if not log or #log%3~=0 then return end
    for i=1,#log,3 do
        if not log:sub(i,i+2):match('^[pbe][0-7][0-7]$') then return end
    end
    return log,tonumber(x),tonumber(y)
end
local function position(x,y)
    local p=rules.state().cursor
    rules.moveCursor(x-p.x,y-p.y)
end
function C.available() return read()~=nil end
function C.flush()
    if not history or not dirty then return end
    local ok,err
    if ended() then
        ok = not love.filesystem.getInfo(file) or love.filesystem.remove(file)
    else
        local pos=rules.state().cursor
        ok,err=love.filesystem.write(file, 'gate1\n'..table.concat(history)..'@'..pos.x..pos.y..'\n')
    end
    if ok then dirty=false else print('Cannot save gate progress: '..tostring(err)); delay=2 end
end
function C.update(dt)
    if dirty and history then delay=delay-dt; if delay<=0 then C.flush() end end
end
function C.leave() C.flush(); history=nil; dirty=false end
function C.reset()
    rules.reset(); history={}; dirty=true; delay=0; C.flush()
end
function C.resume()
    local log,x,y=read(); if not log then return false end
    rules.reset(); history={}; dirty=false
    for i=1,#log,3 do
        local step=log:sub(i,i+2)
        position(tonumber(step:sub(2,2)),tonumber(step:sub(3,3)))
        rules[commands[step:sub(1,1)]]()
        if ended() then history=nil; love.filesystem.remove(file); return false end
        history[#history+1]=step
    end
    position(x,y); return true
end
local function decide(key)
    if ended() then if key=='p' then C.reset() end; return end
    local pos=rules.state().cursor
    history[#history+1]=key..pos.x..pos.y
    rules[commands[key]](); dirty=true; delay=0; C.flush()
end
function C.primary() decide('p') end
function C.cancel() decide('b') end
function C.endTurn() decide('e') end
function C.moveCursor(dx,dy) rules.moveCursor(dx,dy); dirty=true; delay=.35 end
function C.cycle() rules.cycle(); dirty=true; delay=.35 end
function C.click(x,y)
    if x>=0 and x<8 and y>=0 and y<8 and not ended() then position(x,y); C.primary() end
end
return C
