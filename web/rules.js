/* First encounter. Coordinates refer to cells on the board, independent of screen projection. */
globalThis.BattleRules = (() => {
  const SIZE = 8;
  const GATE = { x: 3, y: 2 };
  const HOUSES = [{ x: 1, y: 1 }, { x: 3, y: 0 }, { x: 6, y: 2 }];
  const TREES = [{ x: 0, y: 0 }, { x: 0, y: 5 }, { x: 7, y: 6 }];
  const DEPLOY = [
    { x: 2, y: 3 }, { x: 3, y: 4 }, { x: 4, y: 3 },
    { x: 4, y: 4 }, { x: 3, y: 5 }, { x: 4, y: 5 }
  ];
  const directions = [[0, -1], [-1, 0], [1, 0], [0, 1]];
  const names = { shield: '藤牌手', bow: '弓手', raider: '来敌' };
  let s;
  let beforeMove = null;

  const same = (a, b) => a && b && a.x === b.x && a.y === b.y;
  const distance = (a, b) => Math.abs(a.x - b.x) + Math.abs(a.y - b.y);
  const position = ({ x, y }) => ({ x, y });
  const inside = (x, y) => Number.isInteger(x) && Number.isInteger(y) && x >= 0 && y >= 0 && x < SIZE && y < SIZE;
  const unitAt = (p) => s.units.find(unit => same(unit, p));
  const selectedUnit = () => s.units.find(unit => unit.id === s.selected);
  const readyUnits = () => s.units.filter(unit => unit.side === 'ally' && !unit.acted);
  const enemies = () => s.units.filter(unit => unit.side === 'enemy');

  function propAt(x, y) {
    const p = { x, y };
    if (same(p, GATE)) return 'gate';
    if (y === 2 && x >= 0 && x <= 5) return 'wall';
    if (HOUSES.some(h => same(h, p))) return 'house';
    if (TREES.some(t => same(t, p))) return 'willow';
    return null;
  }

  function terrainAt(x, y) {
    if (y === 7 || (y === 6 && x < 2)) return 'water';
    if (y <= 2 || x === 3 || (y === 3 && x >= 2 && x <= 6)) return 'paving';
    return 'ground';
  }

  function walkable(p) {
    return inside(p.x, p.y) && terrainAt(p.x, p.y) !== 'water' && !propAt(p.x, p.y) && !unitAt(p);
  }

  function neighbors(p) {
    return directions.map(([dx, dy]) => ({ x: p.x + dx, y: p.y + dy }));
  }

  // Every visited cell records its first step, which both move previews and enemy planning use.
  function reachable(start, limit) {
    const path = [{ ...position(start), steps: 0, first: position(start) }];
    const seen = new Set([start.x + ',' + start.y]);
    for (let i = 0; i < path.length; i++) {
      const cell = path[i];
      if (cell.steps >= limit) continue;
      for (const next of neighbors(cell)) {
        const key = next.x + ',' + next.y;
        if (seen.has(key) || !walkable(next)) continue;
        seen.add(key);
        path.push({ ...next, steps: cell.steps + 1, first: cell.steps === 0 ? next : cell.first });
      }
    }
    return path;
  }

  function validCells() {
    if (s.phase === 'deploy') return DEPLOY;
    if (s.phase === 'select') return readyUnits().map(position);
    const unit = selectedUnit();
    if (!unit) return [];
    if (s.phase === 'move') {
      return reachable(unit, unit.kind === 'shield' ? 2 : 3).map(position);
    }
    if (s.phase === 'act') {
      const range = unit.kind === 'shield' ? 1 : 3;
      return enemies().filter(enemy => distance(enemy, unit) <= range).map(position);
    }
    return [];
  }

  function makeUnit(id, kind, x, y, extras = {}) {
    return {
      id, kind, side: kind === 'raider' ? 'enemy' : 'ally', x, y,
      hp: 2, maxHp: 2, acted: false, ...extras
    };
  }

  function reset() {
    beforeMove = null;
    s = {
      phase: 'deploy', turn: 1, maxTurns: 3, cursor: { x: 3, y: 4 }, selected: 'shield',
      gateHp: 3, gateMax: 3, homes: HOUSES.map(h => ({ ...h, hp: 2, maxHp: 2 })),
      units: [
        makeUnit('bow', 'bow', 2, 4),
        makeUnit('raider1', 'raider', 3, 3, { order: 1, target: { ...GATE } }),
        makeUnit('raider2', 'raider', 6, 3, { order: 2, target: { x: 6, y: 2 } })
      ],
      hint: '在金色地格部署藤牌手。'
    };
  }

  function finish(phase, hint) {
    s.phase = phase;
    s.selected = null;
    s.hint = hint;
    beforeMove = null;
  }

  function victoryCheck() {
    if (s.gateHp <= 0) {
      finish('lost', '城门失守。重新布阵，再守一次。');
      return true;
    }
    if (!enemies().length) {
      finish('won', '来敌已退，城门守住了。');
      return true;
    }
    return false;
  }

  function selectNext(hint) {
    beforeMove = null;
    s.phase = 'select';
    s.selected = null;
    const next = readyUnits()[0];
    if (next) s.cursor = position(next);
    s.hint = hint || (next ? '选择守军行动。' : '守军行动完毕，可结束回合。');
  }

  function chooseUnit(unit) {
    s.phase = 'move';
    s.selected = unit.id;
    s.cursor = position(unit);
    beforeMove = position(unit);
    s.hint = unit.kind === 'shield' ? '移动至多两格，再以盾击退相邻敌人。' : '移动至多三格，再射击三格内的敌人。';
  }

  function endAction(message) {
    const unit = selectedUnit();
    unit.acted = true;
    if (victoryCheck()) return;
    selectNext(message + (readyUnits().length ? ' 请选择另一名守军。' : ' 可结束回合。'));
  }

  function attack(unit, enemy) {
    enemy.hp--;
    if (enemy.hp <= 0) {
      s.units = s.units.filter(other => other !== enemy);
      endAction('已击退一名来敌。');
      return;
    }
    if (unit.kind === 'shield') {
      const behind = { x: enemy.x * 2 - unit.x, y: enemy.y * 2 - unit.y };
      if (walkable(behind)) Object.assign(enemy, behind);
      enemy.target = null;
      endAction('盾击打断了敌方攻势。');
    } else {
      endAction('弓手命中，敌军受伤。');
    }
  }

  function primary() {
    const p = s.cursor;
    const target = unitAt(p);
    if (s.phase === 'won' || s.phase === 'lost') return reset();
    if (s.phase === 'deploy') {
      if (!DEPLOY.some(cell => same(cell, p))) {
        s.hint = '藤牌手只能部署在金色地格。';
        return;
      }
      const shield = makeUnit('shield', 'shield', p.x, p.y);
      s.units.unshift(shield);
      chooseUnit(shield);
      return;
    }
    if (s.phase === 'select') {
      if (target?.side === 'ally' && !target.acted) return chooseUnit(target);
      s.hint = readyUnits().length ? '选择尚未行动的守军。' : '守军行动完毕，可结束回合。';
      return;
    }
    const unit = selectedUnit();
    if (s.phase === 'move') {
      if (!validCells().some(cell => same(cell, p))) {
        s.hint = '选择可达地格，或在原地确认。';
        return;
      }
      Object.assign(unit, position(p));
      s.phase = 'act';
      const targets = validCells();
      if (!targets.length) {
        s.hint = '范围内没有目标。确认待命，或返回重选位置。';
        return;
      }
      s.cursor = targets.reduce((best, cell) => distance(cell, unit) < distance(best, unit) ? cell : best);
      s.hint = unit.kind === 'shield' ? '选择相邻敌人盾击，或在脚下格待命。' : '选择三格内的敌人射击，或在脚下格待命。';
      return;
    }
    if (s.phase === 'act') {
      if (same(p, unit)) return endAction(names[unit.kind] + '原地待命。');
      if (target && validCells().some(cell => same(cell, p))) return attack(unit, target);
      s.hint = '请选择范围内的敌人，或在脚下格待命。';
    }
  }

  function cancel() {
    if (s.phase === 'act') {
      const unit = selectedUnit();
      Object.assign(unit, beforeMove);
      chooseUnit(unit);
    } else if (s.phase === 'move') {
      const unit = selectedUnit();
      selectNext('选择守军行动。');
      s.cursor = position(unit);
    } else if (s.phase === 'deploy') {
      s.cursor = { x: 3, y: 4 };
      s.hint = '在金色地格部署藤牌手。';
    }
  }

  function planEnemy(enemy) {
    const buildings = [GATE, ...s.homes.filter(home => home.hp > 0)];
    let adjacent = buildings.find(building => distance(enemy, building) === 1);
    if (!adjacent) {
      const routes = reachable(enemy, SIZE * SIZE);
      const route = routes.find(cell => buildings.some(building => distance(cell, building) === 1));
      if (route && route.steps) Object.assign(enemy, route.first);
      adjacent = buildings.find(building => distance(enemy, building) === 1);
    }
    const ally = s.units.find(unit => unit.side === 'ally' && distance(enemy, unit) === 1);
    enemy.target = adjacent || ally ? position(adjacent || ally) : null;
  }

  function endTurn() {
    if (!['select', 'move', 'act'].includes(s.phase)) return;
    const hits = [];
    for (const enemy of enemies()) {
      const target = enemy.target;
      if (!target) continue;
      if (same(target, GATE)) {
        s.gateHp = Math.max(0, s.gateHp - 1);
        hits.push('城门受损');
        continue;
      }
      const home = s.homes.find(h => h.hp > 0 && same(h, target));
      if (home) {
        home.hp--;
        hits.push(home.hp ? '民居受损' : '民居损毁');
        continue;
      }
      const ally = unitAt(target);
      if (ally?.side === 'ally') {
        ally.hp--;
        hits.push(names[ally.kind] + '受伤');
        if (ally.hp <= 0) s.units = s.units.filter(other => other !== ally);
      }
    }
    if (victoryCheck()) return;
    if (s.turn === s.maxTurns) return finish('won', '三轮已过，城门仍在。');
    s.turn++;
    for (const enemy of enemies()) planEnemy(enemy);
    for (const ally of s.units.filter(unit => unit.side === 'ally')) ally.acted = false;
    selectNext(hits.length ? [...new Set(hits)].join('，') + '。选择守军行动。' : '敌方攻势落空。选择守军行动。');
  }

  function moveCursor(dx, dy) {
    if (['won', 'lost'].includes(s.phase)) return;
    const x = s.cursor.x + dx;
    const y = s.cursor.y + dy;
    if (inside(x, y)) s.cursor = { x, y };
  }

  function click(x, y) {
    if (!inside(x, y) || ['won', 'lost'].includes(s.phase)) return;
    s.cursor = { x, y };
    primary();
  }

  function cycle() {
    const choices = validCells();
    if (!choices.length) return;
    const index = choices.findIndex(cell => same(cell, s.cursor));
    s.cursor = position(choices[(index + 1) % choices.length]);
  }

  reset();
  return {
    get state() { return { ...s, valid: validCells() }; },
    reset, terrainAt, propAt, moveCursor, click, primary, cancel, cycle, endTurn
  };
})();
