-- Grid coordinates start at zero. Screen projection and input are handled by main.lua.
local R = {}
local size = 8
local function cell(x, y) return {x = x, y = y} end
local function copy(p) return cell(p.x, p.y) end
local function moveTo(object, p) object.x, object.y = p.x, p.y end
local function same(a, b) return a and b and a.x == b.x and a.y == b.y end
local function distance(a, b) return math.abs(a.x-b.x) + math.abs(a.y-b.y) end
local function inside(x, y)
  return x == math.floor(x) and y == math.floor(y) and x >= 0 and y >= 0 and x < size and y < size
end

local gate = cell(3, 2)
local houses = {cell(1,1), cell(3,0), cell(6,2)}
local trees = {cell(0,0), cell(0,5), cell(7,6)}
local deploy = {cell(2,3), cell(3,4), cell(4,3), cell(4,4), cell(3,5), cell(4,5)}
local directions = {cell(0,-1), cell(-1,0), cell(1,0), cell(0,1)}
local names = {shield = '藤牌手', bow = '弓手', raider = '来敌'}
local s, beforeMove

local function findAt(list, p)
  for _, item in ipairs(list) do if same(item, p) then return item end end
end

local function selectedUnit()
  for _, unit in ipairs(s.units) do if unit.id == s.selected then return unit end end
end

local function sideUnits(side, readyOnly)
  local result = {}
  for _, unit in ipairs(s.units) do
    if unit.side == side and (not readyOnly or not unit.acted) then table.insert(result, unit) end
  end
  return result
end

local function positions(list)
  local result = {}
  for i, p in ipairs(list) do result[i] = copy(p) end
  return result
end

function R.propAt(x, y)
  local p = cell(x,y)
  if same(p, gate) then return 'gate' end
  if y == 2 and x >= 0 and x <= 5 then return 'wall' end
  if findAt(houses, p) then return 'house' end
  if findAt(trees, p) then return 'willow' end
end

function R.terrainAt(x, y)
  if y == 7 or (y == 6 and x < 2) then return 'water' end
  if y <= 2 or x == 3 or (y == 3 and x >= 2 and x <= 6) then return 'paving' end
  return 'ground'
end

local function walkable(p)
  return inside(p.x,p.y) and R.terrainAt(p.x,p.y) ~= 'water'
    and not R.propAt(p.x,p.y) and not findAt(s.units,p)
end

-- First-step pointers also let enemy movement reuse the preview path search.
local function reachable(start, limit)
  local routes = {{x=start.x,y=start.y,steps=0,first=copy(start)}}
  local seen = {[start.y*size+start.x]=true}
  local i=1
  while i <= #routes do
    local current = routes[i]
    if current.steps < limit then
      for _, delta in ipairs(directions) do
        local nextCell = cell(current.x+delta.x,current.y+delta.y)
        local key = nextCell.y*size + nextCell.x
        if not seen[key] and walkable(nextCell) then
          seen[key] = true
          table.insert(routes, {x=nextCell.x, y=nextCell.y, steps=current.steps+1,
            first=current.steps==0 and nextCell or current.first})
        end
      end
    end
    i=i+1
  end
  return routes
end

local function validCells()
  if s.phase == 'deploy' then return deploy end
  if s.phase == 'select' then return positions(sideUnits('ally',true)) end
  local unit = selectedUnit()
  if not unit then return {} end
  if s.phase == 'move' then return positions(reachable(unit,unit.kind=='shield' and 2 or 3)) end
  local result = {}
  if s.phase == 'act' then
    local range = unit.kind=='shield' and 1 or 3
    for _, e in ipairs(sideUnits('enemy')) do
      if distance(e,unit) <= range then table.insert(result, copy(e)) end
    end
  end
  return result
end

local function makeUnit(id, kind, x, y, order, target)
  return {id=id, kind=kind, side=kind=='raider' and 'enemy' or 'ally', x=x, y=y,
    hp=2, maxHp=2, acted=false, order=order, target=target}
end

function R.reset()
  beforeMove=nil
  s={phase='deploy', turn=1, maxTurns=3, cursor=cell(3,4), selected='shield', gateHp=3, gateMax=3,
    homes=positions(houses), units={
      makeUnit('bow','bow',2,4),
      makeUnit('raider1','raider',3,3,1,copy(gate)),
      makeUnit('raider2','raider',6,3,2,cell(6,2))},
    hint='在金色地格部署藤牌手。'}
  for _, house in ipairs(s.homes) do house.hp, house.maxHp = 2,2 end
end

local function finish(phase,hint)
  s.phase, s.selected, s.hint, beforeMove = phase, nil, hint, nil
end

local function victoryCheck()
  if s.gateHp <= 0 then
    finish('lost','城门失守。重新布阵，再守一次。')
    return true
  end
  if #sideUnits('enemy') == 0 then
    finish('won','来敌已退，城门守住了。')
    return true
  end
  return false
end

local function selectNext(hint)
  beforeMove, s.phase, s.selected = nil,'select',nil
  local nextUnit=sideUnits('ally',true)[1]
  if nextUnit then s.cursor=copy(nextUnit) end
  s.hint=hint or (nextUnit and '选择守军行动。' or '守军行动完毕，可结束回合。')
end

local function chooseUnit(unit)
  s.phase, s.selected, s.cursor, beforeMove = 'move',unit.id,copy(unit),copy(unit)
  s.hint=unit.kind=='shield' and '移动至多两格，再以盾击退相邻敌人。' or '移动至多三格，再射击三格内的敌人。'
end

local function endAction(hint)
  selectedUnit().acted=true
  if not victoryCheck() then
    selectNext(hint .. (#sideUnits('ally',true)>0 and ' 请选择另一名守军。' or ' 可结束回合。'))
  end
end

local function removeUnit(unit)
  for i, other in ipairs(s.units) do
    if other==unit then table.remove(s.units,i); return end
  end
end

local function attack(unit, enemy)
  enemy.hp=enemy.hp-1
  if enemy.hp<=0 then
    removeUnit(enemy)
    endAction('已击退一名来敌。')
  elseif unit.kind=='shield' then
    local behind=cell(enemy.x*2-unit.x,enemy.y*2-unit.y)
    if walkable(behind) then moveTo(enemy,behind) end
    enemy.target=nil
    endAction('盾击打断了敌方攻势。')
  else
    endAction('弓手命中，敌军受伤。')
  end
end

function R.primary()
  local p=s.cursor
  local target=findAt(s.units,p)
  if s.phase=='won' or s.phase=='lost' then R.reset(); return end
  if s.phase=='deploy' then
    if not findAt(deploy,p) then s.hint='藤牌手只能部署在金色地格。'; return end
    local shield=makeUnit('shield','shield',p.x,p.y)
    table.insert(s.units,1,shield)
    chooseUnit(shield)
  elseif s.phase=='select' then
    if target and target.side=='ally' and not target.acted then chooseUnit(target); return end
    s.hint=#sideUnits('ally',true)>0 and '选择尚未行动的守军。' or '守军行动完毕，可结束回合。'
  elseif s.phase=='move' then
    if not findAt(validCells(),p) then s.hint='选择可达地格，或在原地确认。'; return end
    local unit=selectedUnit()
    moveTo(unit,p)
    s.phase='act'
    local targets=validCells()
    if #targets==0 then s.hint='范围内没有目标。确认待命，或返回重选位置。'; return end
    local best=targets[1]
    for _, candidate in ipairs(targets) do
      if distance(candidate,unit)<distance(best,unit) then best=candidate end
    end
    s.cursor=copy(best)
    s.hint=unit.kind=='shield' and '选择相邻敌人盾击，或在脚下格待命。' or '选择三格内的敌人射击，或在脚下格待命。'
  elseif s.phase=='act' then
    local unit=selectedUnit()
    if same(p,unit) then endAction(names[unit.kind] .. '原地待命。')
    elseif target and findAt(validCells(),p) then attack(unit,target)
    else s.hint='请选择范围内的敌人，或在脚下格待命。' end
  end
end

function R.cancel()
  if s.phase=='act' then
    local unit=selectedUnit()
    moveTo(unit,beforeMove)
    chooseUnit(unit)
  elseif s.phase=='move' then
    local unit=selectedUnit()
    selectNext('选择守军行动。')
    s.cursor=copy(unit)
  elseif s.phase=='deploy' then
    s.cursor,s.hint=cell(3,4),'在金色地格部署藤牌手。'
  end
end

local function adjacentTo(cellPos, list)
  for _, object in ipairs(list) do
    if distance(cellPos,object)==1 then return object end
  end
end

local function planEnemy(enemy)
  local buildings={gate}
  for _, home in ipairs(s.homes) do if home.hp>0 then table.insert(buildings,home) end end
  local target=adjacentTo(enemy,buildings)
  if not target then
    for _, path in ipairs(reachable(enemy,size*size)) do
      if adjacentTo(path,buildings) then
        if path.steps>0 then moveTo(enemy,path.first) end
        break
      end
    end
    target=adjacentTo(enemy,buildings)
  end
  target=target or adjacentTo(enemy,sideUnits('ally'))
  enemy.target=target and copy(target) or nil
end

function R.endTurn()
  if s.phase~='select' and s.phase~='move' and s.phase~='act' then return end
  local hits, knownHits={},{}
  local function record(hit)
    if not knownHits[hit] then table.insert(hits,hit); knownHits[hit]=true end
  end
  for _, enemy in ipairs(sideUnits('enemy')) do
    local target=enemy.target
    if target then
      local home=findAt(s.homes,target)
      local ally=findAt(s.units,target)
      if same(target,gate) then
        s.gateHp=math.max(0,s.gateHp-1)
        record('城门受损')
      elseif home and home.hp>0 then
        home.hp=home.hp-1
        record(home.hp>0 and '民居受损' or '民居损毁')
      elseif ally and ally.side=='ally' then
        ally.hp=ally.hp-1
        record(names[ally.kind] .. '受伤')
        if ally.hp<=0 then removeUnit(ally) end
      end
    end
  end
  if victoryCheck() then return end
  if s.turn==s.maxTurns then finish('won','三轮已过，城门仍在。'); return end
  s.turn=s.turn+1
  for _, enemy in ipairs(sideUnits('enemy')) do planEnemy(enemy) end
  for _, ally in ipairs(sideUnits('ally')) do ally.acted=false end
  selectNext(#hits>0 and (table.concat(hits,'，') .. '。选择守军行动。') or '敌方攻势落空。选择守军行动。')
end

function R.moveCursor(dx,dy)
  if s.phase=='won' or s.phase=='lost' then return end
  local x,y=s.cursor.x+dx,s.cursor.y+dy
  if inside(x,y) then s.cursor=cell(x,y) end
end

function R.click(x,y)
  if not inside(x,y) or s.phase=='won' or s.phase=='lost' then return end
  s.cursor=cell(x,y)
  R.primary()
end

function R.cycle()
  local choices=validCells()
  if #choices==0 then return end
  local nextIndex=1
  for i, p in ipairs(choices) do
    if same(p,s.cursor) then nextIndex=(i%#choices)+1; break end
  end
  s.cursor=copy(choices[nextIndex])
end

function R.state()
  local view={}
  for k,v in pairs(s) do view[k]=v end
  view.valid=validCells()
  return view
end

R.reset()
return R
