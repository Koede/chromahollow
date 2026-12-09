/* =================== page =================== */
const $=id=>document.getElementById(id);
let stageLine,clock=0,cards=[];

function button(parent,label,onClick,cls){
  const b=el("button",cls||"btn",label);
  b.type="button";
  b.addEventListener("click",onClick);
  $(parent).appendChild(b);
  return b;
}
const moveButtons={},speedButtons={};
for(const key in MOVE_NAMES)moveButtons[key]=button("moves",MOVE_NAMES[key],()=>{state.move=key;rebuildStage()});
for(const [v,label] of [[1,"1x"],[.5,"Half"],[.2,"Slow"],[0,"Pause"]])speedButtons[v]=button("speeds",label,()=>{state.speed=v;marks()});
button("speeds","Step",()=>{state.speed=0;clock+=60/stageLine.feel.fps;marks();drawStage()});
const stanceButtons=STANCES.map((s,i)=>{
  const b=button("stances","",()=>{state.stance=i;changed()},"sw");
  b.style.setProperty("--eye",s[1]);b.title=s[0];b.setAttribute("aria-label",s[0]+" eye");
  return b;
});
const stripeButtons=[0,1,2,3,4].map(n=>button("stripes",String(n),()=>{state.stripes=n;changed()}));
const LOOKS=[
 ["Hollow Ink",{}],
 ["Handheld",{real:2,res:1,depth:3,shadow:0,highlight:0,glow:0,cast:1,outline:1,palette:12,filter:1,feel:2,trail:3,hit:2}],
 ["Storybook",{real:7,res:5,shadow:3,highlight:1,glow:2,cast:1,outline:4,palette:17,feel:5,trail:2,hit:14,back:7}],
 ["Anime",{real:15,res:5,shadow:2,highlight:3,glow:4,cast:2,outline:1,feel:4,trail:2,hit:11,impact:3,eye:3,scarf:1}],
 ["Gothic",{real:17,res:5,shadow:11,highlight:2,glow:10,cast:3,outline:4,palette:5,filter:4,feel:3,trail:1,hit:5,impact:2,back:6,cloak:7,hood:3}],
 ["Puppet Play",{real:14,res:5,shadow:0,highlight:10,glow:9,cast:7,outline:0,palette:11,trail:7,hit:9,back:15}],
 ["Realist",{real:21,res:6,shadow:11,highlight:2,glow:2,cast:2,outline:4,feel:0,trail:5,hit:5,back:7}]
];
for(const [name,over] of LOOKS)button("presets",name,()=>{state.sel={...DEFAULT_SEL,...over};state.tune={...TUNE0};changed(true)});
button("presets","Surprise me",()=>{for(const c of CATS)state.sel[c.key]=Math.floor(Math.random()*c.items.length);changed(true)});

const GROUPS=["Look","Pixels","Light","Combat","World","Fine-tune","My build"];
const groupButtons=Object.fromEntries(GROUPS.map(name=>[name,button("groups",name,()=>{
  state.group=name;
  const first=CATS.find(c=>c.group===name);
  state.cat=first?first.key:null;
  showPanel();
})]));

function showCats(){
  const row=$("cats");
  row.replaceChildren();
  const list=CATS.filter(c=>c.group===state.group);
  row.hidden=!list.length;
  for(const c of list){
    const b=button("cats",c.title+" ",()=>{state.cat=c.key;showPanel()});
    b.appendChild(el("small","",String(c.items.length)));
    b.setAttribute("aria-pressed",String(state.cat===c.key));
  }
}

/* ---- the little pictures on the cards ---- */
function cardView(view){
  if(view==="stage"||view==="rig")return FULL;
  if(view==="anim"||view==="cast")return CLOSE;
  if(view==="head")return {x:0,y:0,w:28,h:28};
  if(view==="orbit"||view==="glow")return {x:-28,y:-56,w:56,h:62};
  return {x:-30,y:-58,w:60,h:67};
}
function cardCanvas(view){
  const v=cardView(view),w=view==="stage"||view==="rig"?640:view==="anim"||view==="cast"?456:360;
  return make(w,Math.round(w*v.h/v.w));
}
/* a slice of a backdrop behind a lone figure standing at stage x */
function portraitBack(view,at,back,pix,colors){
  const fb=viewFB({x:at+view.x,y:GROUND+view.y,w:view.w,h:view.h},pix.s,0);
  drawLayer(fb,sceneLayers(back,pix.s,colors).back);
  return fb;
}
function drawStill(card){
  const c=card.cat,sel={...state.sel,[c.key]:card.index},canvas=card.canvas;
  if(c.view==="stage"){
    drawFight(canvas,FULL,buildTimeline("idle",sel),12,sel,2);
    return;
  }
  const look=lookFrom(sel,state.tune),pix=pixFrom(sel,4),colors=colorsFor(pix.palette,pix.levels);
  let P=merge(pick(sel,"idle")[0][1]);
  if(c.view==="sword")P=merge({fa:1.5,fe:.4,w:2.3});
  if(c.view==="axe")P=merge({hold:"axe",fa:1.2,fe:.5,w:2.7,ba:.8,be:.7});
  if(c.view==="shield")P=merge({shield:1,ba:1.5,be:.5,fa:-.4,w:.2,c:.3});
  const sprite=renderSprite(P,look,pix,{time:20}),body=sprite.body;
  let view=cardView(c.view);
  if(c.view==="head"){const w=clamp(body.M.headR*4.8,17,44);view={x:body.head[0]-w*.52,y:body.head[1]-w*.46,w,h:w}}
  if(c.view==="axe")view={x:-26,y:-62,w:60,h:67};
  const scenic=c.key==="palette"||c.key==="depth";
  const x=scenic?IRIS_X:80,fb=portraitBack(view,x,scenic?sel.back:15,pix,colors);
  if(!scenic&&c.view!=="head")castShadow(fb,1,sprite,x,0,[],false,0);
  if(look.buddy&&c.view==="body")blit(fb,renderParts(buildCompanion(look.buddy,20),pix,{light:STUDIO_LIGHT(),real:{}}),x,GROUND);
  blit(fb,sprite,x,GROUND);
  if(c.view==="head"||c.key==="res"||c.key==="eye")glow(fb,x+body.eye[0],GROUND+body.eye[1],5,pack(STANCES[state.stance][1]),.5);
  present(canvas,imageOf({fb,smooth:pix.smooth}),{x:x+view.x,y:GROUND+view.y,w:view.w,h:view.h},0,0);
}

/* cards that move: how long their loop is and how often it changes */
const LOOPS={anim:{step:4},cast:{period:240,step:8},rig:{period:240,step:8},orbit:{period:192,step:8},glow:{period:96,step:6}};
function composeCard(card,sel,time){
  const view=card.cat.view;
  if(view==="anim")return composeFight(CLOSE,card.line,time,sel,2);
  if(view==="rig")return composeFight(FULL,card.line,time,sel,2);
  if(view==="cast")return composeFight(CLOSE,card.line,time,{...sel,lights:2},2);
  const look=lookFrom(sel,state.tune),pix=pixFrom(sel,2),colors=colorsFor(pix.palette,pix.levels);
  const angle=time/192*TAU-2.4,lx=Math.cos(angle),ly=Math.sin(angle),box=cardView(view),x=80;
  const light=view==="orbit"?lightFor([sky(lx*120,-22+ly*120,1.15)],0,-22):lightFor([sky(80,-110,.55)],0,-22);
  const P=merge(view==="glow"?{shield:1,ba:1.2,be:.6,w:1.9,fa:.6}:pick(sel,"idle")[0][1]);
  const sprite=renderSprite(P,look,pix,{time,light}),body=sprite.body;
  const fb=portraitBack(box,x,15,pix,colors);
  if(view==="glow"){const night=colors.t("#0c0a14");for(let i=0;i<fb.d.length;i++)fb.d[i]=mix(fb.d[i],night,.78)}
  blit(fb,sprite,x,GROUND);
  if(view==="orbit"){
    const px=x+lx*23,py=GROUND-24+ly*27;
    glow(fb,px,py,9,colors.t("#f6eedc"),.7);
    fill(fb,star(px,py,3.4,.7),colors.bone);
    fill(fb,oval([px,py],1.3),colors.t("#ffffff"));
  }else{
    const at=q=>[x+q[0],GROUND+q[1]],q=swingPoint(P,look,false);
    const trail=[1,2,3,4,5].map(i=>[x+body.eye[0]-i*1.8,GROUND+body.eye[1]+Math.sin(time/9+i)*.5]);
    if(sel.glow===11||DITHER_GLOWS.has(sel.glow)){
      lampObjects(fb,[{x:x+17,y:GROUND-46,mark:"lantern"}],time,colors);
      if(sel.glow===11)glow(fb,x+17,GROUND-46,16,colors.t("#f6eedc"),.7);
      else lampBloom(fb,sel.glow,x+17,GROUND-46,colors.t("#f6eedc"),2.2);
    }
    drawGlows(fb,sel.glow,{eye:at(body.eye),shield:at(body.shield),parry:time%96<30,trail,weapon:[at(q.base),at(q.tip)],stripes:body.stripePts.map(p=>({at:at(p.at),band:p.band}))},STANCES[state.stance][1],time,state.stripes);
  }
  return {fb,smooth:pix.smooth,view:{x:x+box.x,y:GROUND+box.y,w:box.w,h:box.h}};
}
function drawMoving(card,sel,time){
  const frame=composeCard(card,sel,time);
  return {image:imageOf(frame,true),view:frame.view||(card.cat.view==="rig"?FULL:CLOSE),time};
}

/* draw a few cards per tick, only the ones on screen */
function drawCards(now){
  let budget=14;
  const started=performance.now();
  for(const card of cards){
    const box=card.canvas.getBoundingClientRect();
    if(box.bottom<0||box.top>innerHeight)continue;
    const loop_=LOOPS[card.cat.view];
    if(!loop_){
      if(card.dirty){drawStill(card);card.dirty=false}
    }else{
      const sel={...state.sel,[card.cat.key]:card.index};
      if(!card.line)card.line=buildTimeline(card.cat.move||"idle",sel);
      const frame=Math.floor((now%(loop_.period||card.line.total))/loop_.step);
      let shot=card.frames.get(frame);
      if(!shot&&budget>0){
        budget--;
        shot=drawMoving(card,sel,frame*loop_.step);
        card.frames.set(frame,shot);
      }
      if(shot&&card.shown!==frame){present(card.canvas,shot.image,shot.view,sel.filter,shot.time);card.shown=frame}
    }
    if(performance.now()-started>40)break;
  }
}

function showPanel(){
  const panel=$("panel");
  panel.replaceChildren();
  cards=[];
  showCats();
  for(const name of GROUPS)groupButtons[name].setAttribute("aria-pressed",String(name===state.group));
  if(state.group==="Fine-tune")return showTune(panel);
  if(state.group==="My build")return showBuild(panel);
  const c=CAT[state.cat];
  if(c.move){state.move=c.move;rebuildStage()}
  panel.appendChild(el("h2","",c.title));
  panel.appendChild(el("p","muted",c.note));
  const grid=el("div","grid");
  if(c.view==="stage"||c.view==="rig")grid.classList.add("wide");
  c.items.forEach((item,i)=>{
    const b=el("button","card");
    b.type="button";
    const canvas=cardCanvas(c.view);
    canvas.setAttribute("aria-hidden","true");
    const label=el("strong");
    label.appendChild(el("i","",c.code+String(i+1).padStart(2,"0")));
    label.append(item[0]);
    b.append(canvas,label,el("small","",item[1]));
    b.setAttribute("aria-pressed",String(state.sel[c.key]===i));
    b.addEventListener("click",()=>{
      state.sel[c.key]=i;
      if(c.move)state.move=c.move;
      for(const card of cards)card.button.setAttribute("aria-pressed",String(card.index===i));
      clock=0;
      rebuildStage();
      save();
      note();
    });
    grid.appendChild(b);
    cards.push({button:b,canvas,index:i,cat:c,dirty:true,frames:new Map(),line:null,shown:-1});
  });
  panel.appendChild(grid);
  const order=CATS.map(x=>x.key),next=CATS[order.indexOf(c.key)+1];
  const nb=el("button","btn next",next?"Next: "+next.title:"See my build");
  nb.type="button";
  nb.addEventListener("click",()=>{
    if(next){state.cat=next.key;state.group=next.group}else{state.group="My build";state.cat=null}
    showPanel();
    $("groups").scrollIntoView({block:"start"});
  });
  panel.appendChild(nb);
}

function showTune(panel){
  panel.appendChild(el("h2","","Fine-tune body and light"));
  panel.appendChild(el("p","muted","The body sliders adjust whichever realism style you picked. The last two set the mood of the scene."));
  const box=el("div","sliders");
  const show=(key,v)=>key==="detail"?(v<0?"Auto":String(v)):Math.round(v*100)+"%";
  for(const [key,label,min,max] of TUNES){
    const row=el("label"),input=el("input"),out=el("span","",show(key,state.tune[key]));
    Object.assign(input,{type:"range",id:"tune-"+key,min,max,step:key==="detail"?1:.05,value:state.tune[key]});
    input.addEventListener("input",()=>{state.tune={...state.tune,[key]:Number(input.value)};out.textContent=show(key,state.tune[key]);rebuildStage();save();note()});
    row.append(el("span","",label),input,out);
    box.appendChild(row);
  }
  const reset=el("button","btn","Reset sliders");
  reset.type="button";
  reset.addEventListener("click",()=>{state.tune={...TUNE0};changed(true)});
  box.appendChild(reset);
  panel.appendChild(box);
}
function buildText(){
  const lines=["Chroma Hollow build"];
  for(const c of CATS){const i=state.sel[c.key];lines.push(c.code+String(i+1).padStart(2,"0")+" "+c.title+": "+c.items[i][0])}
  lines.push("Eye: "+STANCES[state.stance][0]+", scarf stripes: "+state.stripes);
  const tuned=TUNES.filter(([key])=>state.tune[key]!==TUNE0[key]).map(([key,label])=>label+" "+state.tune[key]);
  if(tuned.length)lines.push("Sliders: "+tuned.join(", "));
  return lines.join("\n");
}
function showBuild(panel){
  panel.appendChild(el("h2","","My build"));
  panel.appendChild(el("p","muted","Copy this and send it to Claude to put it in the game."));
  const copy=el("button","btn next","Copy my build");
  copy.type="button";
  const out=el("textarea");
  out.id="out";out.readOnly=true;out.hidden=true;out.setAttribute("aria-label","Your build as text");
  copy.addEventListener("click",async()=>{
    try{await navigator.clipboard.writeText(buildText());copy.textContent="Copied"}
    catch(e){out.hidden=false;out.value=buildText();out.select();copy.textContent="Select and copy below"}
  });
  const table=el("table");
  for(const c of CATS){
    const tr=el("tr"),i=state.sel[c.key];
    const cell=el("td"),link=el("button","btn",c.code+String(i+1).padStart(2,"0")+" "+c.items[i][0]);
    link.type="button";
    link.addEventListener("click",()=>{state.group=c.group;state.cat=c.key;showPanel()});
    cell.appendChild(link);
    tr.append(el("td","",c.title),cell);
    table.appendChild(tr);
  }
  panel.append(copy,out,table);
}

function note(){
  const s=pick(state.sel,"res").s,real=pick(state.sel,"real");
  const detail=state.tune.detail<0?real.detail:state.tune.detail;
  let text="";
  if(s<1&&(detail>=3||real.heads>=5.4))text="At "+CAT.res.items[state.sel.res][0]+" the face and fine detail of this style mostly disappear. Try 59 px or more.";
  else if(s>=2&&detail>=3)text="Detailed and large: the most drawing work per animation frame.";
  $("note").textContent=text;
}
function marks(){
  for(const key in moveButtons)moveButtons[key].setAttribute("aria-pressed",String(state.move===key));
  for(const v in speedButtons)speedButtons[v].setAttribute("aria-pressed",String(state.speed===Number(v)));
  stanceButtons.forEach((b,i)=>b.setAttribute("aria-pressed",String(i===state.stance)));
  stripeButtons.forEach((b,i)=>b.setAttribute("aria-pressed",String(i===state.stripes)));
  /* the page takes its one color from her eye, as the world does */
  document.documentElement.style.setProperty("--accent",state.stance>=3?STANCES[state.stance][1]:"#f3ecdd");
}
function rebuildStage(){
  if(stageLine&&stageLine.loopMove!==state.move)clock=0;
  stageLine=buildTimeline(state.move,state.sel);
  marks();
  drawStage();
}
function drawStage(){
  const frame=drawFight($("stage"),FULL,stageLine,clock,state.sel,4);
  const text=state.move==="reel"?MOVE_NAMES[frame.seg.move]:MOVE_NAMES[state.move];
  const caption=$("caption");
  if(caption.textContent!==text)caption.textContent=text;
}
function changed(rebuildPanel){
  save();
  rebuildStage();
  note();
  if(rebuildPanel)showPanel();
  else for(const card of cards){card.dirty=true;card.frames.clear();card.line=null;card.shown=-1}
}

/* drag on the stage to place a light */
let dragging=false;
function placeLight(ev){
  const box=$("stage").getBoundingClientRect();
  state.lightX=clamp((ev.clientX-box.left)/box.width)*160;
  state.lightY=clamp((ev.clientY-box.top)/box.height)*90;
  if(state.sel.lights!==DRAG_RIG){
    state.sel.lights=DRAG_RIG;
    save();
    if(state.cat==="lights")for(const card of cards)card.button.setAttribute("aria-pressed",String(card.index===DRAG_RIG));
  }
  drawStage();
}
$("stage").addEventListener("pointerdown",ev=>{dragging=true;$("stage").setPointerCapture(ev.pointerId);placeLight(ev)});
$("stage").addEventListener("pointermove",ev=>{if(dragging)placeLight(ev)});
for(const type of ["pointerup","pointercancel"])$("stage").addEventListener(type,()=>{dragging=false});

load();
rebuildStage();
showPanel();
note();

const still=matchMedia("(prefers-reduced-motion: reduce)").matches;
if(still){state.speed=0;clock=20;marks();drawStage()}
let previous=performance.now(),cardClock=0,tick=0;
function loop(now){
  const passed=now-previous;
  if(passed>=32){
    previous=now;
    const ticks=Math.min(passed,100)*.06;
    clock+=ticks*state.speed;
    if(!still)cardClock+=ticks;
    if(state.speed)drawStage();
    if(tick++%2===0)drawCards(still?20:cardClock);
  }
  requestAnimationFrame(loop);
}
requestAnimationFrame(loop);
