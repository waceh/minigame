(() => {
'use strict';
const $ = id => document.getElementById(id);
const svg = $('pitch');
const NS = 'http://www.w3.org/2000/svg';
const formations = {
 '4-3-3': [[['LW','9'],['ST','10'],['RW','7']],[['CM','8'],['CM','6'],['CM','11']],[['LB','3'],['CB','4'],['CB','5'],['RB','2']]],
 '4-4-2': [[['ST','9'],['ST','10']],[['LM','11'],['CM','8'],['CM','6'],['RM','7']],[['LB','3'],['CB','4'],['CB','5'],['RB','2']]],
 '4-2-3-1': [[['ST','9']],[['LW','11'],['CAM','10'],['RW','7']],[['CDM','8'],['CDM','6']],[['LB','3'],['CB','4'],['CB','5'],['RB','2']]],
 '3-5-2': [[['ST','9'],['ST','10']],[['LM','11'],['CM','8'],['CDM','6'],['CM','7'],['RM','2']],[['CB','3'],['CB','4'],['CB','5']]],
 '3-4-3': [[['LW','11'],['ST','9'],['RW','10']],[['LM','8'],['CM','6'],['CM','7'],['RM','2']],[['CB','3'],['CB','4'],['CB','5']]],
 '5-3-2': [[['ST','9'],['ST','10']],[['CM','8'],['CM','6'],['CM','7']],[['LWB','11'],['CB','3'],['CB','4'],['CB','5'],['RWB','2']]]
};
function lineup(formation) {
 const rows = formations[formation];
 return [...rows.flatMap((row,r) => row.map(([role,number],i) => ({name:role,role,number,x:80+(i+1)*520/(row.length+1),y:175+r*(525/(rows.length-1))}))),{name:'GK',role:'GK',number:'1',x:340,y:815}];
}
function benchDefaults(){return ['GK','DF','DF','MF','MF','FW','FW'].map((role,i)=>({name:`교체 ${i+1}`,role,number:String([12,13,14,15,16,17,18][i])}));}
function defaults(){return {title:'나의 베스트 일레븐',formation:'4-3-3',color:'#c8f36a',opponents:false,names:true,players:lineup('4-3-3'),arrows:[],bench:benchDefaults(),notes:''};}
let state=defaults(), selected=-1, tool='move', gesture=null;
try { const saved=JSON.parse(localStorage.getItem('squadboard-v1')); if(saved && formations[saved.formation] && /^#[0-9a-f]{6}$/i.test(saved.color) && typeof saved.title==='string' && Array.isArray(saved.players) && saved.players.length===11 && saved.players.every(p=>Number.isFinite(p.x)&&Number.isFinite(p.y)&&typeof p.name==='string'&&typeof p.role==='string') && Array.isArray(saved.arrows)) state={...state,...saved}; } catch {}
function normalize(){
 state.players.forEach((p,i)=>{p.number=validNumber(p.number)?String(Number(p.number)):lineup(state.formation)[i].number;});
 if(!Array.isArray(state.bench)||state.bench.length!==7||!state.bench.every(b=>b&&typeof b.name==='string'))state.bench=benchDefaults();
 state.bench.forEach((b,i)=>{b.number=validNumber(b.number)?String(Number(b.number)):String(12+i);b.role=typeof b.role==='string'?b.role:'';});
 state.arrows=state.arrows.filter(a=>a&&['x1','y1','x2','y2'].every(k=>Number.isFinite(a[k]))).map(a=>({...a,kind:a.kind==='pass'?'pass':'run'}));
 if(typeof state.notes!=='string')state.notes='';
}
normalize();
// 전술 슬롯 3개: 현재 보드는 squadboard-v1, 나머지는 squadboard-slots-v1에 보관
let slot=0,slots=[null,null,null];
try{const s=JSON.parse(localStorage.getItem('squadboard-slots-v1'));if(s&&Array.isArray(s.slots)&&s.slots.length===3){slots=s.slots;slot=[0,1,2].includes(s.active)?s.active:0;}}catch{}
function saveSlots(){slots[slot]=JSON.parse(JSON.stringify(state));try{localStorage.setItem('squadboard-slots-v1',JSON.stringify({active:slot,slots}));}catch{}}
function switchSlot(n){if(n===slot||playing)return;saveSlots();slot=n;const next=slots[n];state=defaults();if(next&&formations[next.formation]&&Array.isArray(next.players)&&next.players.length===11)state={...state,...next};else state.title=`전술 ${'ABC'[n]}`;normalize();selected=-1;$('editor').hidden=true;render();save();}
function save(){try{localStorage.setItem('squadboard-v1',JSON.stringify(state));saveSlots();$('save-status').textContent='● 이 기기에 자동 저장';}catch{$('save-status').textContent='저장 공간을 사용할 수 없습니다';}}
function el(tag,attrs={},text){const n=document.createElementNS(NS,tag);Object.entries(attrs).forEach(([k,v])=>n.setAttribute(k,v));if(text!==undefined)n.textContent=text;return n;}
function field(){
 svg.replaceChildren();svg.append(el('rect',{width:680,height:920,fill:'#254d36'}));
 for(let y=0;y<920;y+=92)svg.append(el('rect',{x:0,y,width:680,height:46,fill:'#2c573e'}));
 const lines=el('g',{fill:'none',stroke:'#c3d7c0','stroke-opacity':'.65','stroke-width':2});
 for(const a of [{x:24,y:24,width:632,height:872},{x:184,y:24,width:312,height:140},{x:258,y:24,width:164,height:55},{x:184,y:756,width:312,height:140},{x:258,y:841,width:164,height:55}])lines.append(el('rect',a));
 lines.append(el('path',{d:'M24 460H656 M304 24V9H376V24 M304 896V911H376V896 M274 164 A79 79 0 0 0 406 164 M274 756 A79 79 0 0 1 406 756'}));
 lines.append(el('circle',{cx:340,cy:460,r:79}));svg.append(lines);
 for(const y of [126,460,794])svg.append(el('circle',{cx:340,cy:y,r:3,fill:'#c3d7c0'}));
 const defs=el('defs');const marker=el('marker',{id:'arrowhead',viewBox:'0 0 10 10',refX:9,refY:5,markerWidth:6,markerHeight:6,orient:'auto-start-reverse'});marker.append(el('path',{d:'M0 0L10 5L0 10Z',fill:'#ffe5a0'}));defs.append(marker);const pm=el('marker',{id:'passhead',viewBox:'0 0 10 10',refX:9,refY:5,markerWidth:6,markerHeight:6,orient:'auto-start-reverse'});pm.append(el('path',{d:'M0 0L10 5L0 10Z',fill:'#ffffff'}));defs.append(pm);svg.append(defs);
}
function arrow(a,preview=false){const pass=a.kind==='pass';return el('path',{d:`M${a.x1} ${a.y1}L${a.x2} ${a.y2}`,fill:'none',stroke:pass?'#ffffff':'#ffe5a0','stroke-width':pass?3:4,'stroke-linecap':'round','stroke-dasharray':pass?'2 9':preview?'9 6':'none','stroke-opacity':preview?.7:1,'marker-end':pass?'url(#passhead)':'url(#arrowhead)','pointer-events':'none'});}
function token(p,i,opponent=false){const g=el('g',{transform:`translate(${p.x} ${p.y})`,class:opponent?'opponent':'player',...(opponent?{}:{'data-player':i,tabindex:0,role:'button','aria-label':`${p.name}, ${p.number}번. 선택 후 방향키로 이동`})});
 if(!opponent&&selected===i)g.append(el('circle',{r:31,fill:'none',stroke:'#f1ffd6','stroke-width':2,'stroke-dasharray':'4 4'}));
 g.append(el('circle',{cy:3,r:25,fill:'#0a1a15','fill-opacity':'.3'}));g.append(el('circle',{r:24,fill:opponent?'#ec826a':p.role==='GK'?'#f4cc76':state.color,stroke:'#f3ffe2','stroke-opacity':'.6','stroke-width':1.5}));g.append(el('text',{'text-anchor':'middle',y:6,fill:'#15241b','font-size':18,'font-weight':800,'font-family':'sans-serif'},p.number));
 if(state.names){const label=el('text',{'text-anchor':'middle',y:45,fill:'#fff','font-size':13,'font-family':'sans-serif',stroke:'#173021','stroke-width':4,'paint-order':'stroke', 'stroke-linejoin':'round'},p.name);g.append(label);}return g;
}
let playing=null;
function renderPitch(){field();state.arrows.forEach(a=>svg.append(arrow(a)));if(state.opponents)lineup(state.formation).forEach((p,i)=>svg.append(token({...p,x:680-p.x,y:920-p.y},i,true)));state.players.forEach((p,i)=>svg.append(token(playing&&playing.pos[i]?{...p,...playing.pos[i]}:p,i)));
 if(playing&&playing.ball){const b=el('g',{transform:`translate(${playing.ball.x} ${playing.ball.y})`,'pointer-events':'none'});b.append(el('circle',{r:9,fill:'#fff',stroke:'#15241b','stroke-width':2}));b.append(el('circle',{r:3,fill:'#15241b'}));svg.append(b);}}
// ▶ 전술 재생: 침투 화살표는 출발점 근처 선수를 끝점까지 달리게 하고, 패스 화살표는 순서대로 공을 보낸다
function playTactic(){
 if(playing)return;const runs=[],passes=state.arrows.filter(a=>a.kind==='pass');
 for(const a of state.arrows.filter(a=>a.kind!=='pass')){let best=-1,d=60;state.players.forEach((p,i)=>{const dd=Math.hypot(p.x-a.x1,p.y-a.y1);if(dd<d&&!runs.some(r=>r.i===i)){d=dd;best=i;}});if(best>=0)runs.push({i:best,a});}
 if(!runs.length&&!passes.length){$('save-status').textContent='먼저 화살표를 그려 주세요 (선수 근처에서 시작)';return;}
 const runDur=1400,passDur=700,total=Math.max(runDur,passes.length*passDur)+500;playing={pos:{},ball:null};$('play').disabled=true;const t0=performance.now();
 const ease=t=>t<.5?2*t*t:1-Math.pow(-2*t+2,2)/2;
 (function frame(now){const t=now-t0;playing.pos={};
  for(const r of runs){const k=ease(Math.min(1,t/runDur)),p=state.players[r.i];playing.pos[r.i]={x:p.x+(r.a.x2-r.a.x1)*k,y:p.y+(r.a.y2-r.a.y1)*k};}
  const pi=Math.floor(t/passDur);if(passes.length&&pi<passes.length){const a=passes[pi],k=ease((t%passDur)/passDur);playing.ball={x:a.x1+(a.x2-a.x1)*k,y:a.y1+(a.y2-a.y1)*k};}else if(passes.length){const a=passes[passes.length-1];playing.ball={x:a.x2,y:a.y2};}
  renderPitch();
  if(t<total)requestAnimationFrame(frame);else setTimeout(()=>{playing=null;$('play').disabled=false;renderPitch();},900);
 })(t0);
}
function validNumber(value){return /^\d{1,2}$/.test(String(value)) && Number(value)>=1 && Number(value)<=99;}
function updateNumber(input,i){
 const valid=validNumber(input.value);
 input.setCustomValidity(valid?'':'등번호는 1~99 사이의 정수로 입력해 주세요.');
 input.setAttribute('aria-invalid',String(!valid));
 if(!valid)return;
 state.players[i].number=String(Number(input.value));
 if(selected===i && input!==$('player-number')){$('player-number').value=state.players[i].number;$('player-number').setCustomValidity('');$('player-number').setAttribute('aria-invalid','false');}
 const rosterInput=$('roster').querySelector(`[data-number="${i}"]`);
 if(rosterInput && rosterInput!==input)rosterInput.value=state.players[i].number;
 renderPitch();save();
}
function finishNumber(input,i){
 if(!validNumber(input.value)){input.reportValidity();input.value=state.players[i].number;}
 else input.value=state.players[i].number;
 input.setCustomValidity('');input.setAttribute('aria-invalid','false');
}
function renderRoster(){const list=$('roster');list.replaceChildren();state.players.forEach((p,i)=>{
 const row=document.createElement('div');row.className='roster-row'+(selected===i?' selected':'');
 const number=document.createElement('input');number.className='roster-number';number.type='number';number.min='1';number.max='99';number.step='1';number.inputMode='numeric';number.value=p.number;number.dataset.number=i;number.setAttribute('aria-label',`${p.name} 등번호`);
 number.oninput=()=>updateNumber(number,i);number.onblur=()=>finishNumber(number,i);
 const b=document.createElement('button');b.className='roster-player';b.setAttribute('aria-label',`${p.name} 선수 편집`);
 for(const [c,t] of [['roster-name',p.name],['roster-role',p.role]]){const span=document.createElement('span');span.className=c;span.textContent=t;b.append(span);}b.onclick=()=>select(i);row.append(number,b);list.append(row);
});}
function select(i){selected=i;if($('bench'))renderBench();$('editor').hidden=false;$('player-number').setCustomValidity('');$('player-number').setAttribute('aria-invalid','false');$('player-name').value=state.players[i].name;$('player-number').value=state.players[i].number;$('player-role').value=state.players[i].role;renderPitch();renderRoster();}
function renderBench(){const list=$('bench');list.replaceChildren();state.bench.forEach((b,i)=>{
 const row=document.createElement('div');row.className='bench-row';
 const num=document.createElement('input');num.className='bench-number';num.type='number';num.min='1';num.max='99';num.value=b.number;num.setAttribute('aria-label',`교체 ${i+1} 등번호`);num.oninput=()=>{if(validNumber(num.value)){b.number=String(Number(num.value));save();}};
 const name=document.createElement('input');name.maxLength=24;name.value=b.name;name.setAttribute('aria-label',`교체 ${i+1} 이름`);name.oninput=()=>{b.name=name.value;save();};
 const swap=document.createElement('button');swap.type='button';swap.textContent='⇄';swap.title='선택한 선발 선수와 교체';swap.setAttribute('aria-label',`${b.name} 선발 투입`);swap.disabled=selected<0;
 swap.onclick=()=>{if(selected<0)return;const p=state.players[selected];const out={name:p.name,number:p.number,role:p.role};p.name=b.name;p.number=b.number;if(b.role)p.role=b.role;state.bench[i]=out;$('save-status').textContent=`교체: ${out.name} ↔ ${p.name}`;select(selected);save();};
 row.append(num,name,swap);list.append(row);});}
function render(){ $('notes').value=state.notes;document.querySelectorAll('[data-slot]').forEach(b=>b.setAttribute('aria-selected',String(Number(b.dataset.slot)===slot)));renderBench(); $('team-name').value=state.title;$('board-title').textContent=state.title||'나의 스쿼드';$('formation').value=state.formation;$('formation-badge').textContent=state.formation;$('team-color').value=state.color;$('opponents').checked=state.opponents;$('names').checked=state.names;renderPitch();renderRoster();}
function point(e){const pt=new DOMPoint(e.clientX,e.clientY).matrixTransform(svg.getScreenCTM().inverse());return {x:Math.max(28,Math.min(652,pt.x)),y:Math.max(30,Math.min(870,pt.y))};}
svg.addEventListener('pointerdown',e=>{if(e.button!==0)return;const pos=point(e);if(playing)return;if(tool==='arrow'||tool==='pass'){gesture={type:'arrow',kind:tool==='pass'?'pass':'run',start:pos,last:pos};}else{const g=e.target.closest('[data-player]');if(!g)return;const i=Number(g.dataset.player);select(i);gesture={type:'player',i,dx:state.players[i].x-pos.x,dy:state.players[i].y-pos.y};}svg.setPointerCapture(e.pointerId);e.preventDefault();});
svg.addEventListener('pointermove',e=>{if(!gesture)return;const pos=point(e);if(gesture.type==='player'){const p=state.players[gesture.i];p.x=Math.max(35,Math.min(645,pos.x+gesture.dx));p.y=Math.max(40,Math.min(860,pos.y+gesture.dy));renderPitch();}else{gesture.last=pos;renderPitch();svg.append(arrow({x1:gesture.start.x,y1:gesture.start.y,x2:pos.x,y2:pos.y,kind:gesture.kind},true));}});
function end(cancel=false){if(!gesture)return;if(gesture.type==='arrow'&&!cancel){const {start,last}=gesture;if(Math.hypot(start.x-last.x,start.y-last.y)>15)state.arrows.push({x1:start.x,y1:start.y,x2:last.x,y2:last.y,kind:gesture.kind});}gesture=null;renderPitch();save();}
svg.addEventListener('pointerup',()=>end());svg.addEventListener('pointercancel',()=>end(true));
svg.addEventListener('keydown',e=>{const g=e.target.closest('[data-player]');if(!g)return;const i=Number(g.dataset.player);if(e.key==='Enter'||e.key===' '){e.preventDefault();select(i);$('player-name').focus();}const d={ArrowLeft:[-5,0],ArrowRight:[5,0],ArrowUp:[0,-5],ArrowDown:[0,5]}[e.key];if(d){e.preventDefault();const p=state.players[i];p.x=Math.max(35,Math.min(645,p.x+d[0]));p.y=Math.max(40,Math.min(860,p.y+d[1]));renderPitch();svg.querySelector(`[data-player="${i}"]`).focus();save();}});
$('team-name').oninput=e=>{state.title=e.target.value;$('board-title').textContent=state.title||'나의 스쿼드';save();};
$('formation').onchange=e=>{const fresh=lineup(e.target.value);state.players=fresh.map((p,i)=>({...state.players[i],x:p.x,y:p.y,role:p.role}));state.formation=e.target.value;selected=-1;$('editor').hidden=true;render();save();};
$('team-color').oninput=e=>{state.color=e.target.value;renderPitch();save();};
for(const key of ['opponents','names'])$(key).onchange=e=>{state[key]=e.target.checked;renderPitch();save();};
for(const [id,key] of [['player-name','name'],['player-role','role']])$(id).oninput=e=>{if(selected<0)return;state.players[selected][key]=e.target.value;renderPitch();renderRoster();save();};
$('player-number').oninput=e=>{if(selected>=0)updateNumber(e.target,selected);};
$('player-number').onblur=e=>{if(selected>=0)finishNumber(e.target,selected);};
document.querySelectorAll('[data-tool]').forEach(b=>b.onclick=()=>{tool=b.dataset.tool;document.querySelectorAll('[data-tool]').forEach(n=>n.classList.toggle('active',n===b));svg.style.cursor=tool!=='move'?'crosshair':'';});
$('undo').onclick=()=>{state.arrows.pop();renderPitch();save();};
$('clear-arrows').onclick=()=>{if(!state.arrows.length||!confirm('화살표를 모두 지울까요?'))return;state.arrows=[];renderPitch();save();};
$('play').onclick=playTactic;
$('notes').oninput=e=>{state.notes=e.target.value;save();};
document.querySelectorAll('[data-slot]').forEach(b=>b.onclick=()=>switchSlot(Number(b.dataset.slot)));
$('reset').onclick=()=>{if(!confirm('선수 이름과 배치를 포함한 보드를 초기화할까요?'))return;state=defaults();selected=-1;$('editor').hidden=true;render();save();};
$('export').onclick=async()=>{
 const button=$('export');button.disabled=true;button.textContent='이미지 만드는 중…';
 try{const clone=svg.cloneNode(true);clone.setAttribute('xmlns',NS);clone.querySelectorAll('[tabindex]').forEach(n=>{n.removeAttribute('tabindex');n.removeAttribute('class');});const source=new Blob([new XMLSerializer().serializeToString(clone)],{type:'image/svg+xml;charset=utf-8'});const url=URL.createObjectURL(source);try{const image=new Image();image.src=url;await image.decode();const canvas=document.createElement('canvas');canvas.width=1360;canvas.height=2010;const ctx=canvas.getContext('2d');ctx.fillStyle='#191f1b';ctx.fillRect(0,0,1360,2010);ctx.fillStyle='#f0f4ef';ctx.font='bold 44px sans-serif';ctx.fillText(state.title||'나의 스쿼드',48,75,1260);ctx.fillStyle=state.color;ctx.font='24px sans-serif';ctx.fillText(`SQUADBOARD  /  ${state.formation}`,48,126);if(state.notes.trim()){ctx.fillStyle='#c9d4c4';ctx.font='22px sans-serif';ctx.fillText(state.notes.replace(/\s+/g,' ').slice(0,80),520,126,800);}ctx.drawImage(image,0,170,1360,1840);const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/png'));if(!blob)throw Error('export');const download=URL.createObjectURL(blob);const a=document.createElement('a');a.href=download;a.download='squadboard.png';a.click();setTimeout(()=>URL.revokeObjectURL(download),1000);}finally{URL.revokeObjectURL(url);}}catch{$('save-status').textContent='이미지 저장에 실패했습니다. 다시 시도해 주세요.';}finally{button.disabled=false;button.textContent='↓ 이미지 저장';}
};
render();
})();
