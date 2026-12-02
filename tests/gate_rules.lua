-- Run from the repository root with Lua 5.1+.
local rules = require("rules")

rules.reset()
assert(rules.state().phase == "deploy")
rules.click(0, 7)
assert(rules.state().phase == "deploy", "water must reject deployment")

rules.click(3, 4)
assert(rules.state().phase == "move")
rules.primary()
assert(rules.state().phase == "act")
rules.cancel()
assert(rules.state().phase == "move", "an unconfirmed action can be undone")
rules.primary()
rules.primary()
local afterShield = rules.state()
assert(afterShield.phase == "select")
local threats = {}
for _, unit in ipairs(afterShield.units) do
    if unit.side == "enemy" then threats[unit.id] = unit.target end
end
assert(threats.raider1 == nil and threats.raider2 ~= nil, "only the shield target loses its attack")
rules.endTurn()
local nextTurn = rules.state()
assert(nextTurn.turn == 2 and nextTurn.gateHp == 3)
local homeHit = false
for _, home in ipairs(nextTurn.homes) do
    if home.hp < home.maxHp then homeHit = true end
end
assert(homeHit, "the other raider still attacks")
rules.endTurn()
rules.endTurn()
assert(rules.state().phase == "won" and rules.state().gateHp == 1)

rules.primary()
assert(rules.state().phase == "deploy")
rules.primary()
for _ = 1, 3 do rules.endTurn() end
assert(rules.state().phase == "lost" and rules.state().gateHp == 0)
rules.primary()
assert(rules.state().phase == "deploy" and rules.state().gateHp == 3)
print("Gate battle passed deployment, rollback, attack order, defense, defeat, and restart.")
