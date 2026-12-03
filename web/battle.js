(() => {
  'use strict';
  const $ = id => document.getElementById(id);
  const stage = $('stage');
  const board = $('map');
  const ctx = board.getContext('2d');
  const R = window.BattleRules;
  const W = 1280, H = 960, tileW = 143, tileH = 71.5;
  const origin = {x: 643, y: 204};
  const steps = ['ne','nw','se','sw'];
  const artNames = ['ground','ground-grass','ground-tracks','paving','paving-worn','water','wall','gate','house','willow','shield','bow','raider'];
  const markNames = ['deployment','selected','threat-target',...steps.map(s=>'threat-arrow-'+s)];
  const cache = {};
  const file = key => '../assets/battle/' + (artNames.includes(key) ? 'art/' : 'markers/') + key + '.png';
  const loc = (x,y) => ({x: origin.x+(x-y)*tileW/2, y: origin.y+(x+y)*tileH/2});
  const cells = [];
  for(let sum=0;sum<15;sum++) for(let y=0;y<8;y++) {
    const x=sum-y;
    if(x>=0 && x<8) cells.push({x,y,p:loc(x,y)});
  }

  function polygon(points,fill,stroke,width=1) {
    ctx.beginPath();
    points.forEach(([x,y],i)=>i?ctx.lineTo(x,y):ctx.moveTo(x,y));
    ctx.closePath();
    if(fill) {ctx.fillStyle=fill;ctx.fill();}
    if(stroke) {ctx.lineWidth=width;ctx.strokeStyle=stroke;ctx.stroke();}
  }
  function diamond(p,w,h,fill,stroke,width) {
    polygon([[p.x,p.y-h/2],[p.x+w/2,p.y],[p.x,p.y+h/2],[p.x-w/2,p.y]],fill,stroke,width);
  }
  function shapeRect(x,y,w,h,fill) {ctx.fillStyle=fill;ctx.fillRect(x,y,w,h);}
  function line(x,y,x2,y2,color,w) {ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(x2,y2);ctx.strokeStyle=color;ctx.lineWidth=w;ctx.stroke();}
  function imageAt(key,x,y,w,h) {
    const image=cache[key];
    if(image) ctx.drawImage(image,x,y,w,h);
  }
  function spriteBounds(key,p,maxWidth,maxHeight,footOffset=11) {
    const img=cache[key]; if(!img) return null;
    const scale=Math.min(maxWidth/img.width,maxHeight/img.height);
    const w=img.width*scale,h=img.height*scale;
    return {x:p.x-w/2,y:p.y+footOffset-h,w,h};
  }
  function drawSprite(key,p,bounds,flipped=false) {
    if(!bounds) return null;
    const {x,y,w,h}=bounds,img=cache[key];
    if(flipped) { ctx.save();ctx.translate(p.x,0);ctx.scale(-1,1);ctx.drawImage(img,-w/2,y,w,h);ctx.restore(); }
    else ctx.drawImage(img,x,y,w,h);
    return bounds;
  }
  function fitImage(key,p,maxWidth,maxHeight,footOffset=11,flipped=false) {
    return drawSprite(key,p,spriteBounds(key,p,maxWidth,maxHeight,footOffset),flipped);
  }
  function actorBounds(kind,p) {return spriteBounds(kind,p,kind==='shield'?85:88,91,12);}
  function circle(x,y,rx,ry,fill,stroke,width=1) {
    ctx.beginPath();ctx.ellipse(x,y,rx,ry,0,0,Math.PI*2);
    if(fill) {ctx.fillStyle=fill;ctx.fill();}
    if(stroke) {ctx.strokeStyle=stroke;ctx.lineWidth=width;ctx.stroke();}
  }
  function textureBackground() {
    const bg=document.createElement('canvas'); bg.width=W;bg.height=H;
    const c=bg.getContext('2d');
    const grad=c.createRadialGradient(638,415,30,630,470,819);
    grad.addColorStop(0,'#394941');grad.addColorStop(.55,'#283732');grad.addColorStop(.86,'#19292a');grad.addColorStop(1,'#152127');
    c.fillStyle=grad;c.fillRect(0,0,W,H);
    let n=1647865; function rand(){n=(n*1664525+1013904223)>>>0;return n/4294967296;}
    // Subtle paper grain, cut once and reused for every frame.
    for(let i=0;i<59000;i++){
      c.fillStyle=rand()>.5?'rgba(237,228,183,.031)':'rgba(4,18,22,.07)';
      const gx=rand()*W,gy=rand()*H;c.fillRect(gx,gy,rand()*2.9+.4,rand()*1.2+.4);
    }
    // Faint contours recede behind the stone board.
    [[-140,522,1],[1420,468,1.2],[1090,1150,1.2]].forEach(([cx,cy,size],cluster)=>{
      c.save();c.translate(cx,cy);c.scale(1,size*.55);c.rotate(cluster===1?-.38:.29);
      for(let ring=0;ring<25;ring++){
        const r=116+ring*16;c.beginPath();
        for(let k=0;k<=230;k++){const t=k/230*Math.PI*2;
          const rr=r*(1+.17*Math.sin(3*t+.25)+.07*Math.sin(8*t-.8)) + 5*Math.sin(5*t+ring*.09);
          const x=rr*Math.cos(t),y=rr*Math.sin(t);
          k?c.lineTo(x,y):c.moveTo(x,y);
        }
        c.strokeStyle=ring%5===0?'rgba(166,169,134,.10)':'rgba(166,169,134,.055)';
        c.lineWidth=ring%5===0?1.5:1;c.stroke();
      }
      c.restore();
    });
    const dark=c.createLinearGradient(0,0,0,H);
    dark.addColorStop(0,'rgba(8,18,21,.34)');dark.addColorStop(.23,'rgba(8,18,21,0)');dark.addColorStop(.72,'rgba(8,18,21,0)');dark.addColorStop(1,'rgba(8,18,21,.50)');
    c.fillStyle=dark;c.fillRect(0,0,W,H);
    return bg;
  }
  const background=textureBackground();
  function boardSides({x,y,p}) {
    const isWater=R.terrainAt(x,y)==='water';
    const depth=27;
    for (const sign of [-1,1]) {
      if((sign===1&&x!==7)||(sign===-1&&y!==7)) continue;
      const left=[p.x+sign*tileW/2,p.y],right=[p.x,p.y+tileH/2];
      const bottomR=[right[0],right[1]+depth],bottomL=[left[0],left[1]+depth];
      const colors=isWater ? ['#334e49','#243e3d'] : ['#625b40','#4e4c38'];
      polygon([left,right,bottomR,bottomL],colors[sign===1?0:1],'#273530',1.5);
      for(let j=0;j<12;j++){
        const r=(x*17+y*3+j*131)%179 / 179;
        const h=(x*19+y*81+j*113)%213 / 213;
        const sx=left[0]+(right[0]-left[0])*r,sy=left[1]+(right[1]-left[1])*r+3+h*18;
        line(sx,sy,sx-sign*(2+j%8),sy+(2+j%8)/2,'rgba(212,193,141,.12)',1);
      }
      line(left[0],left[1]+depth-2,right[0],right[1]+depth-2,'rgba(8,21,22,.56)',4);
    }
  }
  // Rows 3–6 of the gate approach. Unmarked soil lets the deployment overlay read clearly.
  const earthRows = ['.g......', 'g.t.t.tg', '.gt.t...', '..g..g..'];
  const earthTiles = {g: 'ground-grass', t: 'ground-tracks'};
  function tileGround({x,y,p}) {
    const kind=R.terrainAt(x,y);
    if (kind !== 'water') {
      let tile = kind;
      if (kind === 'paving' && ((x + 3*y) % 7 === 0 || (x === 6 && y === 2))) tile = 'paving-worn';
      if (kind === 'ground') tile = earthTiles[earthRows[y - 3]?.[x]] || kind;
      ctx.save();
      diamond(p,tileW+.7,tileH+.35,kind === 'paving' ? '#677269' : '#8e8270');
      ctx.clip();
      imageAt(tile,p.x-tileW/2-.35,p.y-tileH/2-.175,tileW+.7,tileH+.35);
      ctx.restore();
      if (kind === 'ground') diamond(p,tileW,tileH,null,'rgba(65,52,40,.40)',1.4);
      return;
    }
    diamond(p,tileW+1,tileH+1,'#3c6a60');
    ctx.save();
    if((x*3+y*7)%5===0) {
      ctx.translate(p.x,0);ctx.scale(-1,1);imageAt(kind,-tileW/2-0.5,p.y-tileH/2-.25,tileW+1,tileH+.5);
    } else imageAt(kind,p.x-tileW/2-.5,p.y-tileH/2-.25,tileW+1,tileH+.5);
    ctx.restore();
    const tint=(x*41+y*53)%11;
    diamond(p,tileW,tileH,tint>7?'rgba(247,205,118,.075)':'rgba(21,44,44,'+(.025+.006*tint)+')','rgba(46,48,35,.64)',1.45);
    line(p.x-tileW/2+.8,p.y+.2,p.x,p.y-tileH/2+.5,'rgba(235,221,163,.22)',1);
  }
  function marker(name,p,scale=1) {
    const w=tileW*scale,h=tileH*scale;
    imageAt(name,p.x-w/2,p.y-h/2,w,h);
  }
  function baseLabel(p,text) {
    ctx.font='500 18px "Noto Sans CJK SC", "Microsoft YaHei", sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';
    const w=ctx.measureText(text).width+18,h=26;
    shapeRect(p.x-w/2,p.y-h/2,w,h,'#293c37');ctx.strokeStyle='#c7c197';ctx.lineWidth=1.2;ctx.strokeRect(p.x-w/2,p.y-h/2,w,h);
    ctx.fillStyle='#eee7cc';ctx.fillText(text,p.x,p.y);
  }
  const propSizes={gate:[180,146,18],wall:[110,72,15],house:[112,108,12],willow:[101,110,9]};
  function drawProp(c,S) {
    const {x,y,p}=c,prop=R.propAt(x,y);
    if(!prop) return;
    if(prop==='house' && S.homes.some(h=>h.x===x&&h.y===y&&h.hp===0)){
      diamond(p,78,39,'#58513c','#746c52',2);
      for(let i=0;i<8;i++){const fx=p.x+Math.cos(i*37)*24,fy=p.y+Math.sin(i*119)*10;polygon([[fx-7,fy],[fx+4,fy-5],[fx+9,fy-1],[fx,fy+3]],'#706850','#3c4237');}
      return;
    }
    const [w,h,off]=propSizes[prop];
    circle(p.x+1,p.y+6,w*.37,w*.12,'rgba(30,34,23,.25)');
    const bounds=fitImage(prop,p,w,h,off,prop==='gate'||(prop==='house'&&x===1));
    if(prop==='gate' && bounds) baseLabel({x:p.x,y:bounds.y-15},'城门');
  }
  function hpBar(x,y,hp,max,enemy) {
    const w=14,gap=3,full=max*w+(max-1)*gap;
    shapeRect(x-full/2-3,y-3,full+6,11,'#202a27');
    for(let i=0;i<max;i++) shapeRect(x-full/2+i*(w+gap),y,w,5,i<hp?(enemy?'#ef9172':'#a8d3bc'):'#5e6659');
  }
  function actor(u,p,ghost=false) {
    const foe=u.side==='enemy';
    circle(p.x,p.y+8,30,11,ghost?'rgba(244,207,107,.17)':'rgba(26,35,28,.38)',foe?'#b76851':(ghost?'#ebcf81':'#8db4a1'),2);
    ctx.save();if(u.acted && !foe) ctx.globalAlpha=.72;
    const faceRight=foe && u.target && loc(u.target.x,u.target.y).x>p.x;
    const prop=drawSprite(u.kind,p,actorBounds(u.kind,p),faceRight);
    ctx.restore();if(!prop) return;
    if(!ghost) hpBar(p.x,prop.y-9,u.hp,u.maxHp,foe);
    if(foe) {
      const bx=p.x-20,by=p.y+6;
      polygon([[bx-10,by-11],[bx+10,by-11],[bx+11,by+5],[bx,by+13],[bx-11,by+5]],'#a44c35','#f6c2a0',1.5);
      ctx.font='bold 17px Georgia, serif';ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillStyle='#fff4dd';ctx.fillText(String(u.order||1),bx,by);
    }
  }
  function threatDir(u,t) {
    return t.x>u.x?'se':t.x<u.x?'nw':t.y>u.y?'sw':'ne';
  }
  function drawMap(S) {
    ctx.drawImage(background,0,0);
    const center=loc(3.5,3.5);
    ctx.save();ctx.shadowBlur=36;ctx.shadowOffsetY=21;ctx.shadowColor='#0b1317';
    diamond({x:center.x,y:center.y+19},tileW*8-7,tileH*8-5,'#28342f');ctx.restore();
    cells.forEach(boardSides);cells.forEach(tileGround);
    const enemies=S.units.filter(u=>u.side==='enemy' && u.target);
    const cursor=S.cursor,pick=loc(cursor.x,cursor.y);
    if(['deploy','move','act'].includes(S.phase)) for(const a of S.valid) {
      const pt=loc(a.x,a.y);
      if(S.phase==='act') {
        diamond(pt,tileW-4,tileH-2,'rgba(203,108,72,.26)','#f2b079',2.5);
      } else marker('deployment',pt);
    }
    enemies.forEach(u=>marker('threat-target',loc(u.target.x,u.target.y)));
    if(!['won','lost'].includes(S.phase)) marker('selected',pick);
    cells.forEach(c=>{
      drawProp(c,S);
      const u=S.units.find(q=>q.x===c.x&&q.y===c.y);
      if(u) actor(u,c.p);
      if(S.phase==='deploy' && c.x===cursor.x && c.y===cursor.y && S.valid.some(q=>q.x===c.x && q.y===c.y)) actor({kind:'shield',side:'ally'},c.p,true);
    });
    enemies.forEach(u=>{
      const a=loc(u.x,u.y),b=loc(u.target.x,u.target.y);
      const p={x:a.x+(b.x-a.x)*.62,y:a.y+(b.y-a.y)*.62+12};
      marker('threat-arrow-'+threatDir(u,u.target),p,.79);
    });
    if(!['won','lost'].includes(S.phase)) marker('selected',pick);
  }
  const roleNames={shield:'藤牌手',bow:'弓手',raider:'袭营者'};
  const abilities={shield:'盾推 · 击退一格',bow:'射击 · 射程三格',raider:'进攻 · 依序行动'};
  const phaseLabels={deploy:'部署阶段',select:'我方行动',move:'选择位置',act:'选择目标',won:'守城成功',lost:'城门失守'};
  const primaryLabels={deploy:'确认部署',select:'选择单位',move:'确认位置',act:'执行行动',won:'重新布阵',lost:'重新布阵'};
  function drawHud(S) {
    $('turn').textContent=String(S.turn).padStart(2,'0');$('phase').textContent=phaseLabels[S.phase];
    $('objective').textContent=S.phase==='won'?'来敌已退，城门守住了':S.phase==='lost'?'重新布阵，再守一局':'撑过三回合';
    $('durability-bars').replaceChildren(...Array.from({length:S.gateMax},(_,i)=>{
      const bar=document.createElement('i');if(i>=S.gateHp)bar.className='lost';return bar;
    }));
    const hovered=S.units.find(u=>u.x===S.cursor.x && u.y===S.cursor.y);
    const chosen=S.units.find(u=>u.id===S.selected);
    const kind=S.phase==='deploy'?'shield':(chosen||hovered||{kind:'shield'}).kind;
    $('portrait').src=file(kind);
    $('role').textContent=S.phase==='deploy'?'待部署':kind==='raider'?'敌方':'守军';
    $('name').textContent=roleNames[kind];$('skill').textContent=abilities[kind];
    $('hint').textContent=S.hint;
    $('ok-label').textContent=primaryLabels[S.phase];
    $('end').hidden=!['select','move','act'].includes(S.phase);
    $('back').hidden=!['move','act'].includes(S.phase);
    $('cycle').hidden=['won','lost'].includes(S.phase);
    $('key-gold').textContent=S.phase==='deploy'?'可部署':S.phase==='act'?'可攻击':'可移动';
  }
  function render(){drawMap(R.state);drawHud(R.state);}
  function action(fn,...args){R[fn](...args);render();}
  function fit(){
    const scale=Math.min(window.innerWidth/W,window.innerHeight/H);
    stage.style.transform='scale('+scale+')';stage.style.left=((window.innerWidth-W*scale)/2)+'px';stage.style.top=((window.innerHeight-H*scale)/2)+'px';
  }
  const directions={ArrowUp:[0,-1],ArrowRight:[1,0],ArrowDown:[0,1],ArrowLeft:[-1,0],w:[0,-1],d:[1,0],s:[0,1],a:[-1,0]};
  document.addEventListener('keydown',e=>{
    const key=e.key.length===1?e.key.toLowerCase():e.key;
    if(directions[key]){e.preventDefault();action('moveCursor',...directions[key]);return;}
    const act=({Enter:'primary',' ':'primary',Escape:'cancel',Backspace:'cancel',Tab:'cycle',e:'endTurn',y:'endTurn'})[key];
    if(act){e.preventDefault();if(!e.repeat) action(act);}
  });
  function pickSoldier(px,py,S) {
    if(S.phase!=='select' && S.phase!=='act') return null;
    for(let i=cells.length-1;i>=0;i--) {
      const {x,y,p}=cells[i];
      const unit=S.units.find(u=>u.x===x && u.y===y);
      if(!unit) continue;
      const b=actorBounds(unit.kind,p);
      if(!b || Math.abs(px-p.x)>Math.max(12,b.w*.36) || py<b.y+b.h*.12 || py>b.y+b.h*.88) continue;
      // A front figure hides any soldiers behind it. Keep normal tile picking for other actions.
      const eligible=S.phase==='select' ? unit.side==='ally'&&!unit.acted :
        unit.side==='enemy'&&S.valid.some(t=>t.x===x&&t.y===y);
      return eligible ? unit : null;
    }
    return null;
  }
  board.addEventListener('click',e=>{
    const box=board.getBoundingClientRect(),px=(e.clientX-box.left)*W/box.width,py=(e.clientY-box.top)*H/box.height;
    const unit=pickSoldier(px,py,R.state);
    if(unit) {action('click',unit.x,unit.y);return;}
    const mx=px-origin.x,my=py-origin.y;
    const x=Math.floor(mx/tileW+my/tileH+.5),y=Math.floor(my/tileH-mx/tileW+.5);
    if(x>=0&&y>=0&&x<8&&y<8) action('click',x,y);
  });
  $('ok').onclick=()=>action('primary'); $('back').onclick=()=>action('cancel'); $('end').onclick=()=>action('endTurn'); $('cycle').onclick=()=>action('cycle');
  let previous=new Set(),last=0;
  function gamepad(now){
    let pad;
    try {pad=Array.from(navigator.getGamepads?.()||[]).find(Boolean);} catch {}
    const active=new Set();
    if(pad){
      const down=i=>pad.buttons[i]?.pressed;
      const codes=[[0,'primary'],[1,'cancel'],[3,'endTurn'],[5,'cycle'],[12,'up'],[13,'down'],[14,'left'],[15,'right']];
      codes.forEach(([i,key])=>{if(down(i))active.add(key);});
      if(pad.axes[0]>.6)active.add('right');if(pad.axes[0]<-.6)active.add('left');if(pad.axes[1]>.6)active.add('down');if(pad.axes[1]<-.6)active.add('up');
      const movement={up:[0,-1],right:[1,0],down:[0,1],left:[-1,0]};
      for(const key of active){
        if(movement[key] && (!previous.has(key)||now-last>175)){action('moveCursor',...movement[key]);last=now;break;}
        if(!movement[key]&&!previous.has(key)) action(key);
      }
    }
    previous=active;requestAnimationFrame(gamepad);
  }
  window.addEventListener('resize',fit);fit();
  Promise.all([...artNames,...markNames].map(key=>new Promise(resolve=>{
    const img=new Image();
    img.onload=()=>{cache[key]=img;resolve();};img.onerror=()=>resolve();img.src=file(key);
  }))).then(()=>{render();window.battleReady=true;});
  requestAnimationFrame(gamepad);
})();
