local layout = require('assets.title.painted.layout')
local prefs = require('preferences')
local g = love.graphics
local Title = {}
Title.__index = Title

local WIDTH, HEIGHT, GAP = 412, 86, 14
local hold, fade = .08, .24
local pages = {
    home={{'new','开始游戏'},{'continue','继续游戏'},{'settings','设置'},{'quit','退出游戏'}},
    settings={{'hints','战斗提示'},{'stick','左摇杆移动'},{'back','返回'}},
    overwrite={{'back','取消'},{'replace','重新开始'}},
    quit={{'back','取消'},{'exit','退出游戏'}},
}
local headings={settings='设置', overwrite='覆盖当前战局？', quit='退出游戏？'}
local function viewport()
    local w,h=g.getDimensions()
    if w<=0 or h<=0 then return end
    local visible=math.max(layout.worldHeight*4/3,math.min(layout.worldWidth,w*layout.worldHeight/h))
    local scale=math.min(w/visible,h/layout.worldHeight)
    local left,top=(w-visible*scale)/2,(h-layout.worldHeight*scale)/2
    return scale,(w-layout.worldWidth*scale)/2,top,left,visible*scale
end

function Title.new(onStart, hasSave)
    local self=setmetatable({layers={},onStart=onStart,hasSave=hasSave,page='home',index=hasSave and 2 or 1,
        font=g.newFont('assets/battle/fonts/menu.otf',35),small=g.newFont('assets/battle/fonts/menu.otf',24)},Title)
    for _,layer in ipairs(layout.layers) do
        if layer.id=='start' then self.x,self.y=layer.x,layer.y
        else
            local img=g.newImage('assets/title/painted/'..layer.id..'.png',{mipmaps=true})
            img:setFilter('linear','linear'); img:setMipmapFilter('linear')
            self.layers[#self.layers+1]={img,layer.x,layer.y}
        end
    end
    return self
end
function Title:enabled(i) return self.page~='home' or i~=2 or self.hasSave end
function Title:rowY(i) return self.y+(self.page=='home' and 0 or 64)+(i-1)*(HEIGHT+GAP) end
function Title:move(step)
    if self.elapsed then return end
    local count=#pages[self.page]
    repeat self.index=(self.index-1+step)%count+1 until self:enabled(self.index)
end
function Title:back()
    if self.elapsed then return end
    if self.page=='home' then self.page,self.index='quit',1
    else self.index=({settings=3,overwrite=1,quit=4})[self.page]; self.page='home' end
end
function Title:activate()
    if self.elapsed or not self:enabled(self.index) then return end
    local id=pages[self.page][self.index][1]
    if id=='settings' or id=='quit' then self.page,self.index=id,1
    elseif id=='new' and self.hasSave then self.page,self.index='overwrite',1
    elseif id=='new' or id=='replace' or id=='continue' then self.elapsed,self.resume=0,id=='continue'
    elseif id=='back' then self:back()
    elseif id=='exit' then love.event.quit()
    else prefs.toggle(id) end
end
function Title:update(dt)
    if self.elapsed then
        self.elapsed=self.elapsed+dt
        if self.elapsed>=hold+fade and self.onStart then
            local enter=self.onStart; self.onStart=nil; enter(self.resume)
        end
    elseif prefs.stick then
        local dir=0
        for _,pad in ipairs(love.joystick.getJoysticks()) do
            if pad:isGamepad() then
                local y=pad:getGamepadAxis('lefty')
                if math.abs(y)>.6 then dir=y>0 and 1 or -1; break end
            end
        end
        if dir~=self.stickDir and dir~=0 then self:move(dir) end
        self.stickDir=dir
    end
end
function Title:keypressed(key,_,repeated)
    if repeated then return end
    if key=='up' or key=='w' then self:move(-1)
    elseif key=='down' or key=='s' then self:move(1)
    elseif key=='return' or key=='kpenter' or key=='space' or key=='z' then self:activate()
    elseif key=='escape' or key=='x' or key=='backspace' or key=='acback' then self:back() end
end
function Title:gamepadpressed(_,b)
    if b=='dpup' then self:move(-1) elseif b=='dpdown' then self:move(1)
    elseif b=='a' then self:activate() elseif b=='b' or b=='back' then self:back() end
end
function Title:pressAt(px,py)
    local s,origin,top,left,w=viewport()
    if not s or self.elapsed or px<left or px>=left+w then return end
    local x,y=(px-origin)/s,(py-top)/s
    if x<self.x or x>=self.x+WIDTH then return end
    for i=1,#pages[self.page] do
        local row=self:rowY(i)
        if y>=row and y<row+HEIGHT and self:enabled(i) then self.index=i; self:activate(); return end
    end
end
function Title:mousepressed(x,y,b,touch) if b==1 and not touch then self:pressAt(x,y) end end
function Title:touchpressed(_,x,y) self:pressAt(x,y) end

function Title:draw()
    local s,origin,top,left,w=viewport(); if not s then return end
    g.push('all'); g.origin(); g.clear(.047,.067,.078,1)
    g.setScissor(left,top,w,layout.worldHeight*s); g.translate(origin,top); g.scale(s)
    g.setColor(1,1,1,1)
    for _,layer in ipairs(self.layers) do g.draw(layer[1],layer[2],layer[3]) end
    local x=self.x
    if headings[self.page] then
        g.setColor(.09,.12,.13,.9); g.rectangle('fill',x,self.y,WIDTH,58)
        g.setFont(self.font); g.setColor(.95,.85,.66); g.print(headings[self.page],x+20,self.y+4)
    end
    for i,row in ipairs(pages[self.page]) do
        local y=self:rowY(i); local selected=self.index==i; local enabled=self:enabled(i)
        if selected then g.setColor(.21,.18,.15,.96) else g.setColor(.075,.10,.13,.88) end
        g.rectangle('fill',x,y,WIDTH,HEIGHT)
        if selected then
            g.setColor(.90,.76,.52); g.rectangle('fill',x,y,5,HEIGHT)
            g.polygon('fill',x+23,y+35,x+23,y+51,x+33,y+43)
        end
        if enabled then g.setColor(.96,.91,.81) else g.setColor(.64,.65,.62) end
        g.setFont(self.font); g.print(row[2],x+48,y+(HEIGHT-self.font:getHeight())/2)
        local detail
        if not enabled then detail='暂无存档'
        elseif row[1]=='hints' or row[1]=='stick' then detail=prefs[row[1]] and '开' or '关' end
        if detail then g.setFont(self.small); g.printf(detail,x,y+(HEIGHT-self.small:getHeight())/2,WIDTH-22,'right') end
    end
    if self.elapsed and self.elapsed>hold then
        local t=math.min(1,(self.elapsed-hold)/fade); g.setColor(0,0,0,t*t*(3-2*t))
        g.rectangle('fill',0,0,layout.worldWidth,layout.worldHeight)
    end
    g.pop()
end
return Title
