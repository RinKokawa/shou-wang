local rules = require("campaign")
local preferences = require("preferences")
local Battle = {}
Battle.__index = Battle

local W,H,TW,TH = 1280,960,143,71.5
local ox,oy = 643,204
local g=love.graphics
local art={"ground","ground-grass","ground-tracks","paving","paving-worn","water","water-shallow","wall","gate","house","willow","shield","bow","raider"}
local marks={"deployment","selected","threat-target","threat-arrow-ne","threat-arrow-nw","threat-arrow-se","threat-arrow-sw"}
local propSize={wall={110,72,15},gate={180,146,18},house={112,108,12},willow={101,110,9}}
local roles={shield="藤牌手",bow="弓手",raider="袭营者"}
local skills={shield="盾推 · 击退一格",bow="射击 · 射程三格",raider="进攻 · 依序行动"}
local phases={deploy="部署阶段",select="我方行动",move="选择位置",act="选择目标",won="守城成功",lost="城门失守"}
local actions={deploy="确认部署",select="选择单位",move="确认位置",act="执行行动",won="重新布阵",lost="重新布阵"}
local palette={paper="f1ead5",gold="e1c781",muted="cacbbc",ink="263431",mint="adcebc",white="ffffff"}
local paletteCache={}
local function color(hex,a)
    hex=palette[hex] or hex
    local c=paletteCache[hex]
    if not c then
        c={tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
        paletteCache[hex]=c
    end
    g.setColor(c[1],c[2],c[3],a or 1)
end
local function rect(mode,x,y,w,h,col,alpha)
    color(col,alpha); g.rectangle(mode,x,y,w,h)
end
local function line(x,y,bx,by,col,width,alpha)
    color(col,alpha); g.setLineWidth(width or 1); g.line(x,y,bx,by)
end
local function polygon(points,col,alpha)
    color(col,alpha); g.polygon("fill",points)
end
local function diamond(mode,x,y,w,h,col,alpha,width)
    color(col,alpha); g.setLineWidth(width or 1)
    g.polygon(mode,x,y-h/2,x+w/2,y,x,y+h/2,x-w/2,y)
end
local function ellipse(mode,x,y,rx,ry,col,alpha,width)
    color(col,alpha); g.setLineWidth(width or 1); g.ellipse(mode,x,y,rx,ry)
end
local function same(a,b) return a and b and a.x==b.x and a.y==b.y end
local function find(items,p)
    for _,v in ipairs(items) do if same(v,p) then return v end end
end
local function iso(x,y) return ox+(x-y)*TW/2,oy+(x+y)*TH/2 end
local function viewport()
    local w,h=g.getDimensions()
    local scale=math.min(w/W,h/H)
    return (w-W*scale)/2,(h-H*scale)/2,scale
end
local function image(path)
    local i=g.newImage(path,{mipmaps=true}); i:setFilter("linear","linear"); i:setMipmapFilter("linear"); return i
end
function Battle.new(onTitle, resume)
    if resume then
        if not rules.resume() then return nil end
    else rules.reset() end
    local self=setmetatable({images={},fonts={},onTitle=onTitle,axisX=0,axisY=0,axisTime=0},Battle)
    self.images.paper=image("assets/battle/ui/paper.png")
    for _,k in ipairs(art) do self.images[k]=image("assets/battle/art/"..k..".png") end
    for _,k in ipairs(marks) do self.images[k]=image("assets/battle/markers/"..k..".png") end
    self.cells={}
    for sum=0,14 do
        for y=0,7 do
            local x=sum-y
            if x>=0 and x<8 then
                local px,py=iso(x,y)
                table.insert(self.cells,{x=x,y=y,px=px,py=py})
            end
        end
    end
    return self
end
function Battle:font(size,serif)
    local key=tostring(size)..(serif and "s" or "r")
    if not self.fonts[key] then
        self.fonts[key]=g.newFont(serif and "assets/battle/fonts/title.otf" or "assets/battle/fonts/game.otf",size)
    end
    g.setFont(self.fonts[key]); return self.fonts[key]
end
function Battle:text(str,x,y,size,col,serif,width,align)
    self:font(size,serif); color(col or "paper")
    if width then g.printf(str,x,y,width,align or "left") else g.print(str,x,y) end
end
function Battle:blit(key,x,y,w,h,flip,alpha)
    local i=self.images[key]; local iw,ih=i:getDimensions(); color("white",alpha)
    if flip then g.draw(i,x+w,y,0,-w/iw,h/ih) else g.draw(i,x,y,0,w/iw,h/ih) end
end
function Battle:fitBounds(key,x,y,w,h,off)
    local iw,ih=self.images[key]:getDimensions()
    local scale=math.min(w/iw,h/ih)
    local width,height=iw*scale,ih*scale
    return x-width/2,y+off-height,width,height
end
function Battle:fit(key,x,y,w,h,off,flip,alpha)
    local left,top,width,height=self:fitBounds(key,x,y,w,h,off)
    self:blit(key,left,top,width,height,flip,alpha)
    return top
end
local function actorWidth(kind) return kind=="shield" and 85 or 88 end
function Battle:marker(key,x,y,z)
    z=z or 1
    self:blit(key,x-TW*z/2,y-TH*z/2,TW*z,TH*z)
end
-- Rows 3–6 of the gate approach, indexed by zero-based board coordinates.
local earthRows = {".g......", "g.t.t.tg", ".gt.t...", "..g..g.."}
local earthTiles = {g = "ground-grass", t = "ground-tracks"}
local terrainFill = {paving = "677269", ground = "8e8270", water = "3e5957"}
-- Wind leaves quieter patches between ripples along the main moat.
local waveOpacity = {.55, .15, .88, .43, .12, .63, .95, .30}
function Battle:tile(c)
    local kind = rules.terrainAt(c.x,c.y)
    local x,y = c.px,c.py
    local tile = kind
    if kind == "paving" and ((c.x + 3*c.y) % 7 == 0 or (c.x == 6 and c.y == 2)) then
        tile = "paving-worn"
    elseif kind == "ground" then
        local row = earthRows[c.y - 2] or ""
        tile = earthTiles[row:sub(c.x + 1, c.x + 1)] or kind
    elseif kind == "water" and c.y == 6 then
        tile = "water-shallow"
    end
    diamond("fill", x, y, TW + .7, TH + .35, terrainFill[kind])
    local opacity = tile == "water" and waveOpacity[c.x + 1] or 1
    self:blit(tile, x - TW/2 - .35, y - TH/2 - .175, TW + .7, TH + .35, false, opacity)
    if kind == "ground" then diamond("line", x, y, TW, TH, "413428", .40, 1.4) end
end
function Battle:side(c)
    local water=rules.terrainAt(c.x,c.y)=="water"
    for _,d in ipairs({-1,1}) do
        if (d==1 and c.x==7) or (d==-1 and c.y==7) then
            local ax,ay,bx,by=c.px+d*TW/2,c.py,c.px,c.py+TH/2
            local col=water and (d==1 and "334e49" or "243e3d") or (d==1 and "625b40" or "4e4c38")
            polygon({ax,ay,bx,by,bx,by+27,ax,ay+27},col)
            line(ax,ay+25,bx,by+25,"101b1a",3,.56)
            if not water then
                for j=0,11 do
                    local r=(c.x*17+c.y*3+j*131)%179/179
                    local tx,ty=ax+(bx-ax)*r,ay+(by-ay)*r+3+((c.x*19+c.y*81+j*113)%213/213)*18
                    line(tx,ty,tx-d*(2+j%8),ty+(2+j%8)/2,"d4c18d",1,.12)
                end
            end
        end
    end
end
function Battle:ground()
    self:blit("paper",0,0,W,H)
    local cx,cy=iso(3.5,3.5)
    for i=8,1,-1 do diamond("fill",cx,cy+29,TW*8+i*5,TH*8+i*5,"0b1317",.055) end
    for _,c in ipairs(self.cells) do self:side(c) end
    for _,c in ipairs(self.cells) do self:tile(c) end
end
function Battle:prop(c,s)
    local key=rules.propAt(c.x,c.y)
    if not key then return end
    local p=propSize[key]; local x,y=c.px,c.py
    local home=key=="house" and find(s.homes,c)
    if home and home.hp==0 then
        diamond("fill",x,y,78,39,"58513c")
        for i=0,7 do
            local tx,ty=x+math.cos(i*37)*24,y+math.sin(i*119)*10
            polygon({tx-7,ty,tx+4,ty-5,tx+9,ty-1,tx,ty+3},"706850")
        end
        return
    end
    ellipse("fill",x+1,y+6,p[1]*.37,p[1]*.12,"1e2217",.25)
    local top=self:fit(key,x,y,p[1],p[2],p[3],key=="gate" or (key=="house" and c.x==1))
    if key=="gate" then
        rect("fill",x-28,top-28,56,26,"293c37")
        rect("line",x-28,top-28,56,26,"c7c197")
        self:text("城门",x-28,top-27,18,"paper",false,56,"center")
    end
end
function Battle:actor(u,x,y,ghost)
    local foe=u.side=="enemy"
    ellipse("fill",x,y+8,30,11,ghost and "f4cf6b" or "1a231c",ghost and .17 or .38)
    ellipse("line",x,y+8,30,11,foe and "b76851" or (ghost and "ebcf81" or "8db4a1"),1,2)
    local flip=foe and u.target and iso(u.target.x,u.target.y)>x
    local top=self:fit(u.kind,x,y,actorWidth(u.kind),91,12,flip,u.acted and .72 or 1)
    if not ghost then
        local total=u.maxHp*17-3
        rect("fill",x-total/2-3,top-12,total+6,11,"202a27")
        for i=0,u.maxHp-1 do rect("fill",x-total/2+i*17,top-9,14,5,i<u.hp and (foe and "ef9172" or "a8d3bc") or "5e6659") end
    end
    if foe then
        local tx,ty=x-20,y+6
        local p={tx-10,ty-11,tx+10,ty-11,tx+11,ty+5,tx,ty+13,tx-11,ty+5}
        polygon(p,"a44c35"); color("f6c2a0"); g.setLineWidth(1.5); g.polygon("line",p)
        self:text(tostring(u.order),tx-12,ty-12,17,"paper",true,24,"center")
    end
end
function Battle:board(s)
    if self.groundCache then
        color("white"); g.draw(self.groundCache)
    else
        -- All terrain is static during this encounter. Cache the complete ground plane.
        self.groundCache=g.newCanvas(W,H)
        g.push("all"); g.setCanvas(self.groundCache); g.origin(); g.setScissor(); g.clear(0,0,0,0)
        self:ground(); g.setCanvas(); g.pop()
        color("white"); g.draw(self.groundCache)
    end
    local ended=s.phase=="won" or s.phase=="lost"
    if s.phase=="deploy" or s.phase=="move" or s.phase=="act" then
        for _,p in ipairs(s.valid) do
            local x,y=iso(p.x,p.y)
            if s.phase=="act" then
                diamond("fill",x,y,TW-4,TH-2,"cb6c48",.26)
                diamond("line",x,y,TW-4,TH-2,"f2b079",1,2)
            else self:marker("deployment",x,y) end
        end
    end
    for _,u in ipairs(s.units) do
        if u.target then self:marker("threat-target",iso(u.target.x,u.target.y)) end
    end
    if not ended then self:marker("selected",iso(s.cursor.x,s.cursor.y)) end
    for _,c in ipairs(self.cells) do
        self:prop(c,s)
        local u=find(s.units,c)
        if u then self:actor(u,c.px,c.py) end
        if s.phase=="deploy" and same(s.cursor,c) and find(s.valid,c) then
            self:actor({kind="shield",side="ally"},c.px,c.py,true)
        end
    end
    for _,u in ipairs(s.units) do
        if u.target then
            local t=u.target; local a,b=iso(u.x,u.y); local tx,ty=iso(t.x,t.y)
            local d=t.x>u.x and "se" or t.x<u.x and "nw" or t.y>u.y and "sw" or "ne"
            self:marker("threat-arrow-"..d,a+(tx-a)*.62,b+(ty-b)*.62+12,.79)
        end
    end
    if not ended then self:marker("selected",iso(s.cursor.x,s.cursor.y)) end
end
local function inside(x,y,hit)
    return x>=hit.x and y>=hit.y and x<hit.x+hit.w and y<hit.y+hit.h
end
function Battle:button(id,label,shortcut,x,y,w,primary)
    local h=primary and 52 or 45
    self.hits[#self.hits+1]={id=id,x=x,y=y,w=w,h=h}
    rect("fill",x,y,w,h,primary and "d8c38b" or "29383a")
    g.setLineWidth(1)
    rect("line",x,y,w,h,primary and "f0d795" or "767d6a")
    local cy=y+h/2; local cx=x+25
    ellipse(primary and "fill" or "line",cx,cy,13,13,primary and "33362b" or "d9d6c2")
    self:text(shortcut,cx-13,cy-12,16,primary and "f0dfa9" or "d9d6c2",false,26,"center")
    self:text(label,x+42,y+(primary and 9 or 8),primary and 22 or 19,primary and "28271d" or "d9d6c2",false,w-47,"center")
end
function Battle:hud(s)
    local ended=s.phase=="won" or s.phase=="lost"
    self.hits={}
    line(38,77,1242,77,"9d9b78",1,.34)
    rect("fill",38,25,34,34,"a24f39")
    rect("line",39,26,32,32,"c8815c")
    self:text("守",38,23,24,"paper",true,34,"center")
    self:text("永昌堡",86,16,31,"paper",true)
    line(207,31,199,53,"b9b59b",1,.55)
    self:text("第一关 · 城门外",224,25,21,"d3d3c4")
    diamond("line",1050,43,17,17,"b7a775",1,2)
    self:text("回合",1074,26,21,"muted")
    self:text(string.format("%02d",s.turn),1136,12,36,"paper",true)
    self:text("/ 03",1194,26,22,"muted")
    line(40,114,69,114,"gold",3)
    self:text(phases[s.phase],79,99,20,"gold")
    self:text("守住城门",39,128,56,"paper",true)
    self:text(s.phase=="won" and "来敌已退，城门守住了" or s.phase=="lost" and "重新布阵，再守一局" or "撑过三回合",41,203,23,"muted")
    rect("line",1080,102,45,45,"8e8868",.8)
    color("d0c598"); g.setLineWidth(1.8)
    g.line(1085,119,1119,119,1110,113,1107,108,1097,108,1094,113,1085,119)
    g.line(1090,121,1090,140,1114,140,1114,121)
    g.line(1098,140,1098,132,1100,129,1104,129,1106,132,1106,140)
    self:text("城门耐久",1135,99,21,"d0cebd")
    for i=1,s.gateMax do rect("fill",1135+(i-1)*35,138,31,7,i<=s.gateHp and "ccba82" or "5f6259") end

    local chosen
    for _,u in ipairs(s.units) do if u.id==s.selected then chosen=u end end
    local under=find(s.units,s.cursor)
    local kind=s.phase=="deploy" and "shield" or (chosen or under or {}).kind or "shield"
    local role=s.phase=="deploy" and "待部署" or kind=="raider" and "敌方" or "守军"
    rect("fill",40,769,94,101,"323e36"); rect("line",40,769,94,101,"96916e")
    g.push("all")
    local vx,vy,scale=viewport()
    g.setScissor(vx+41*scale,vy+770*scale,92*scale,99*scale)
    local iw,ih=self.images[kind]:getDimensions(); local ratio=math.min(111/iw,157/ih)
    self:blit(kind,87-iw*ratio/2,774,iw*ratio,ih*ratio); g.pop()
    line(41,770,55,770,"gold",3); line(41,770,41,784,"gold",3)
    diamond("fill",158,784,11,11,"86b3a6")
    self:text(role,171,770,18,"mint")
    self:text(roles[kind],152,795,34,"paper",true)
    self:text(skills[kind],153,844,20,"muted")
    if preferences.hints then self:text(s.hint,635,767,21,"e2e1d0",false,606,"right") end
    self:button("primary",actions[s.phase],"A",1058,818,183,true)
    if s.phase=="move" or s.phase=="act" then self:button("cancel","返回","B",931,822,113) end
    if s.phase=="move" or s.phase=="act" or s.phase=="select" then
        self:button("endTurn","结束回合","Y",s.phase=="select" and 895 or 768,822,148)
    end

    line(38,900,1242,900,"bab38b",1,.38)
    polygon({43,929,64,929,57,941,36,941},"b39c62")
    self:text(s.phase=="deploy" and "可部署" or s.phase=="act" and "可攻击" or "可移动",74,917,19,"muted")
    polygon({186,929,207,929,200,941,179,941},"885347")
    for i=0,2 do line(180+i*7,940,188+i*7,930,"d9947c",2) end
    self:text("敌方攻击",218,917,19,"muted")
    self.hits[#self.hits+1]={id="pause",x=884,y=902,w=92,h=57}
    self:text("菜单",902,917,19,"muted")
    if not ended then
        rect("line",1010,922,27,22,"b1baa9")
        self:text("R",1010,920,16,"muted",false,27,"center")
        self:text("切换",1049,917,19,"muted")
        self.hits[#self.hits+1]={id="cycle",x=994,y=902,w=122,h=57}
    end
    rect("fill",1152,923,8,22,"aeb6a8"); rect("fill",1145,930,22,8,"aeb6a8")
    self:text("选格",1182,917,19,"muted")
end
local menuEntries={{"resume","继续守城"},{"reset","重新布阵"},{"title","返回标题"}}
function Battle:menu()
    rect("fill",0,0,W,H,"0d1719",.78)
    rect("fill",403,270,474,401,"23332f")
    g.setLineWidth(1.5); rect("line",403,270,474,401,"968968")
    self:text("守城暂停",403,302,41,"paper",true,474,"center")
    self.hits={}
    for i,row in ipairs(menuEntries) do
        local y=391+(i-1)*70; local selected=self.paused==i
        rect("fill",465,y,350,53,selected and "d8c38b" or "30403b")
        self:text(row[2],465,y+7,25,selected and "28271d" or "paper",false,350,"center")
        self.hits[#self.hits+1]={id=row[1],x=465,y=y,w=350,h=53}
    end
end
function Battle:draw()
    local vx,vy,scale=viewport(); if scale<=0 then return end
    g.push("all"); g.origin(); g.setScissor(); g.clear(.04,.07,.08,1)
    g.setScissor(vx,vy,W*scale,H*scale); g.translate(vx,vy); g.scale(scale)
    local s=rules.state()
    self:board(s); self:hud(s)
    if self.paused then self:menu() end
    g.pop()
end
function Battle:command(which)
    if which=="pause" then
        if self.paused then self.paused=nil else self.paused=1 end
        return
    end
    if self.paused then
        if which=="primary" then which=menuEntries[self.paused][1] end
        if which=="cancel" or which=="resume" then self.paused=nil
        elseif which=="reset" then rules.reset(); self.paused=nil
        elseif which=="title" then self.onTitle() end
        return
    end
    local s=rules.state()
    if which=="cancel" and (s.phase=="deploy" or s.phase=="select" or s.phase=="lost" or s.phase=="won") then
        self.paused=1
    elseif rules[which] then rules[which]() end
end
function Battle:direction(dx,dy)
    if self.paused then
        self.paused=((self.paused-1+dy+dx)%#menuEntries)+1
    else rules.moveCursor(dx,dy) end
end
local keyDirs={up={0,-1},right={1,0},down={0,1},left={-1,0},w={0,-1},d={1,0},s={0,1},a={-1,0}}
local keyActs={["return"]="primary",kpenter="primary",space="primary",z="primary",escape="cancel",x="cancel",acback="cancel",backspace="cancel",tab="cycle",e="endTurn",y="endTurn",p="pause"}
function Battle:keypressed(key,_,repeated)
    local d=keyDirs[key]
    if d then self:direction(d[1],d[2])
    elseif keyActs[key] and not repeated then self:command(keyActs[key]) end
end
local padDirs={dpup={0,-1},dpright={1,0},dpdown={0,1},dpleft={-1,0}}
local padActs={a="primary",b="cancel",y="endTurn",rightshoulder="cycle",start="pause",back="pause"}
function Battle:gamepadpressed(_,b)
    local d=padDirs[b]
    if d then self:direction(d[1],d[2])
    elseif padActs[b] then self:command(padActs[b]) end
end
function Battle:update(dt)
    rules.update(dt)
    if not preferences.stick then return end
    local dx,dy=0,0
    for _,j in ipairs(love.joystick.getJoysticks()) do
        if j:isGamepad() then
            local sx,sy=j:getGamepadAxis("leftx"),j:getGamepadAxis("lefty")
            if math.abs(sx)>.59 or math.abs(sy)>.59 then
                if math.abs(sx)>math.abs(sy) then dx=sx>0 and 1 or -1 else dy=sy>0 and 1 or -1 end
                break
            end
        end
    end
    self.axisTime=self.axisTime-dt
    if dx~=0 or dy~=0 then
        if dx~=self.axisX or dy~=self.axisY or self.axisTime<=0 then
            self:direction(dx,dy); self.axisTime=.20
        end
    end
    self.axisX,self.axisY=dx,dy
end
function Battle:pickActor(x,y,s)
    if s.phase~="select" and s.phase~="act" then return end
    -- Match painter's order when one unit's body overlaps the tile behind it.
    for i=#self.cells,1,-1 do
        local cell=self.cells[i]
        local u=find(s.units,cell)
        if u then
            local _,top,w,h=self:fitBounds(u.kind,cell.px,cell.py,actorWidth(u.kind),91,12)
            if math.abs(x-cell.px)<=math.max(12,w*.36) and y>=top+h*.12 and y<=top+h*.88 then
                if find(s.valid,cell) then return u end
                return
            end
        end
    end
end
function Battle:press(px,py)
    local vx,vy,scale=viewport(); if scale<=0 then return end
    local x,y=(px-vx)/scale,(py-vy)/scale
    if x<0 or y<0 or x>=W or y>=H then return end
    for _,hit in ipairs(self.hits or {}) do
        if inside(x,y,hit) then self:command(hit.id); return end
    end
    if self.paused then return end
    local unit=self:pickActor(x,y,rules.state())
    if unit then rules.click(unit.x,unit.y); return end
    local mx,my=x-ox,y-oy
    rules.click(math.floor(mx/TW+my/TH+.5),math.floor(my/TH-mx/TW+.5))
end
function Battle:mousepressed(x,y,b,touch)
    if b==1 and not touch then self:press(x,y) end
end
function Battle:touchpressed(_,x,y) self:press(x,y) end
return Battle
