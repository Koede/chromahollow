// Bakes Gray Hollow: node bake-gray.js            (everything)
//                     node bake-gray.js sable stage   (only those parts: iris, sable, husk, keeper, fx, stage)
// Iris, Sable, the husks, the bell keeper (once as it comes, once with its bell split), the hit
// effects and the stage itself, drawn by the art guide's own renderer from the picks in
// ../build.json and the layout in godot/level.json.
// One frame per game tick (60 a second), so the game shows exactly what the guide shows.
// Since 2026-12-29 Gray Hollow is felt and card (../figures/game.py, village.py, sparks.py, thread.py). This file still holds
// the keys of every move, and ../figures/dump-game.js reads them from it; run by itself it would put the old pictures back.
if(require.main===module&&process.env.OLD_PIXELS!=="1"){
  console.error("Gray Hollow is felt and card now: see docs/studio/figures/README.md. (OLD_PIXELS=1 bakes the old pictures over it.)");
  process.exit(1);
}
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")(),B_=B;
const {S,sel,pix,colors,atlas,bake,Z,gray,hazed,scaled,writePNG,root,makeClip,poseOf}=B;
const {state,pick,merge,STRIDE,lookFrom,sableLook,makeFB,painter,repaint,house,bellTower,tree,column,gravestone,rubble,tufts,effect,pack,BAYER,hash,C,rect,oval,poly,capsule,SABLE_REST,clamp,TUNE0,mix,lamp,lightPass,moon,cloud,stars,mountain,pointedArch,windowPane,ringFill}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/level.json"),"utf8"));
const pack_=(name,frames,W,H,ox,oy,more)=>B.packFrames(name,frames,W,H,ox,oy,more);
const stage={};
const only=process.argv.slice(2),want=part=>!only.length||only.includes(part);
/* where the head of whatever a figure swings is, each frame, measured from its feet: the game
   puts the glint, the bell's ring and the bell's dust there */
const head=B.headMark;
/* A parry holds the picture on the blow meeting her shield (the game keeps the attacker on the
   frame of its swing before the one that lands), and then shows its reeling. So every reeling
   clip begins from that very frame of the swing, and is thrown back from it into the reel. */
const contact=(keys,start,frame)=>poseOf(makeClip(keys,start),frame);

/* ---------- Iris: without the axe, and with it ---------- */
const iris=lookFrom(sel,state.tune);
const H=pick(sel,"heavy"),IDLE0=Z(pick(sel,"idle")[0][1]);
if(want("iris")){
require("./iris-clips")(B,"iris_",iris,true);
require("./iris-clips")(B,"iris0_",Object.assign({},iris,{noAxe:true}),false);
  const bare=Object.assign({},iris,{noAxe:true});
/* Kneeling to the axe (iris0_kneel, above) and then iris_lift: she rises with it, keeps it in her hands
   for a quiet moment, slings it on her back, and regains her composure. Its beats are the sim's
   (PICKUP_* in godot/sim.gd, one frame per tick): they are read from there and the keys below are
   stretched to fit, so the clip is always exactly as long as the game holds her. */
  const simConst=name=>{
    const m=fs.readFileSync(path.join(root,"godot/sim.gd"),"utf8").match(new RegExp("^const "+name+" := (\\d+)","m"));
    if(!m)throw new Error("godot/sim.gd has no 'const "+name+" := <number>'");
    return +m[1];
  };
  const fit=(total,keys)=>{let weight=0,at=0,done=0;for(const k of keys)weight+=k[0];
    return keys.map(([w,p])=>{at+=w;const end=Math.round(total*at/weight),d=end-done;done=end;return [d,p]})};
  if(atlas.clips.iris0_kneel.n!==simConst("PICKUP_LIFT"))throw new Error("iris0_kneel is "+atlas.clips.iris0_kneel.n+" frames; PICKUP_LIFT in godot/sim.gd is "+simConst("PICKUP_LIFT"));
  const axeIn=o=>Z(Object.assign({hold:"axe"},o));
  /* she rises: the hand closes on it, the axe swings round into both hands against her chest */
  const rise=fit(simConst("PICKUP_RISE"),[
    [8,axeIn({c:.98,lean:.72,fa:1,fe:.1,w:.68,head:.38})],
    [22,axeIn({c:.6,lean:.4,fa:.7,fe:1.3,ba:.6,be:1.4,w:1.75,head:.36})],
    [14,axeIn({c:.22,lean:.04,fa:.75,fe:2.15,ba:.65,be:2.2,w:2.95,head:.12})]]);
  /* the quiet moment: she looks at the blade (a breath in), bows her head to the haft (out), a second
     slow breath, and is still. The breath is her crouch rising and falling a pixel or so. */
  const held=fit(simConst("PICKUP_HOLD"),[
    [26,axeIn({c:.1,lean:0,fa:.78,fe:2.2,ba:.68,be:2.25,w:3,head:-.1})],
    [26,axeIn({c:.12,lean:0,fa:.78,fe:2.2,ba:.68,be:2.25,w:3,head:-.12})],
    [30,axeIn({c:.27,lean:.05,fa:.58,fe:2.55,ba:.5,be:2.6,w:3.2,head:.52})],
    [26,axeIn({c:.14,lean:.03,fa:.6,fe:2.52,ba:.52,be:2.57,w:3.18,head:.46})],
    [48,axeIn({c:.25,lean:.05,fa:.58,fe:2.55,ba:.5,be:2.6,w:3.2,head:.5})]]);
  /* the sling: it goes back over her shoulder, to rest behind her head. The first frame after it the
     hand is empty and the axe is on her back (the rig draws it there whenever she holds no weapon). */
  const sling=fit(simConst("PICKUP_SLING"),[[1,axeIn({c:.2,lean:-.02,fa:.7,fe:2.3,ba:.6,be:2,w:3.75,head:.2})]]);
  /* her composure: the empty hand comes straight down and the sword is at her side again; she is
     still a moment, head bowed; then she breathes in, shoulders back and head up, and settles into
     the stance she plays in (the first pose of the idle) */
  const compose=fit(simConst("PICKUP_COMPOSE"),[
    [12,Z({hold:"reach",c:.24,lean:.09,head:.34,fa:.3,fe:.5})],
    [14,Z({c:.26,lean:.1,head:.34,fa:.3,fe:.5})],
    [16,Z({c:.05,lean:-.03,head:-.06,fa:.45,fe:.8})],
    [24,IDLE0]]);
  /* it begins as iris0_kneel ends: down on one knee, the hand on the haft */
  bake("iris_lift",Object.assign({},iris,{runScarf:true}),[].concat(rise,held,sling,compose),axeIn({c:.98,lean:.72,fa:.95,fe:.1,w:.5,head:.4}));
  /* on the bell tower beside Sable: she sits, arms round her knees, and looks up at the moon.
     30 ticks to sit (sim.gd SIT_DOWN; the game plays it backward to stand), then the long quiet */
  const sat=Z({fl:1.85,fk:-2.1,bl:1.7,bk:-2,c:0,lean:.15,head:-.32,fa:.9,fe:1.2,ba:.8,be:1,w:-.3});
  bake("iris0_sit",bare,[[12,Z({c:.75,lean:.35,head:.1,fa:.6,fe:.9,w:.2})],[18,sat]],IDLE0);
  /* when the color has taken Sable: down on her knees, hunched, her hands to her face, her head
     bowed, shuddering. 24 ticks down (sim.gd SOB.down; the game plays them backward, slower, to
     rise), then the weeping, two breaths caught to each 120-tick turn. Her scarf and cloak go
     slack and settle as she goes down, and stay so */
  const sobA=Z({c:1,lean:.35,head:.8,fa:.9,fe:1.9,ba:.7,be:1.6,w:-.6}),sobB=Z({c:1.07,lean:.54,head:1,fa:1,fe:2,ba:.8,be:1.7,w:-.6});
  const slack=k=>(poseFn,t)=>{
    const sim=S.simulateCloth(bare,poseFn,t,false),u=clamp(k(t));
    return {swing:sim.swing*(1-u)+.02*u,tails:sim.tails.map(pts=>{
      let seg=0;for(let i=1;i<pts.length;i++)seg+=Math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]);seg/=Math.max(1,pts.length-1);
      /* hanging from the knot down her back, and what is left of it lying on the ground behind her */
      const hang=[pts[0]];for(let i=1;i<pts.length;i++){const [x,y]=hang[i-1];hang.push(y+seg<=-1?[x-.15*seg,y+seg]:[x-seg,-1])}
      const out=pts.map((q,i)=>[q[0]+(hang[i][0]-q[0])*u,q[1]+(hang[i][1]-q[1])*u]);
      out.wave=(pts.wave||[]).map(w=>w*(1-u)*.3);return out})};
  };
  bake("iris0_sob",bare,[[10,Z({c:.7,lean:.3,head:.45,fa:.6,fe:1.2,w:-.3})],[14,sobA]],IDLE0,{cloth:slack(t=>t/22)});
  /* the instant the red flash takes Sable (before she goes down, see iris0_sob): she is on her feet
     and does not understand. Her head jerks up and round, back and low again, her body starting
     away from where he was, her hands half up, and the game turns her to face each way in turn
     (main.gd SOB_LOOK / SOB_TURN). 72 ticks; it ends in the idle pose that iris0_sob begins from */
  const jerk=(head,lean,fa)=>Z({c:0,lean,head,fa,fe:.7,ba:.3,be:.6,w:.35});
  bake("iris0_search",bare,[[3,jerk(-.55,-.16,.9)],[7,jerk(-.5,-.14,.9)],[4,jerk(.25,.12,.5)],[7,jerk(.2,.1,.5)],[3,jerk(-.65,-.2,1)],[7,jerk(-.6,-.18,1)],[3,jerk(.3,.16,.4)],[8,jerk(.25,.14,.4)],[3,jerk(-.5,-.12,.8)],[8,jerk(-.45,-.1,.8)],[4,jerk(.1,.1,.4)],[6,jerk(.05,.06,.3)],[8,IDLE0]],IDLE0)
  bake("iris0_sobbing",bare,[[4,sobB],[10,sobA],[4,sobB],[34,sobA],[4,sobB],[10,sobA],[4,sobB],[50,sobA]],sobA,{loop:1,cloth:slack(()=>1)});
  bake("iris0_sat",bare,[[65,sat],[66,Object.assign({},sat,{head:-.38,lean:.12})]],sat,{loop:1,twist:2*69.115/131});
}

/* ---------- Sable ---------- */
/* Sable's training swing is the very swing Iris will make with the axe: the same key poses, at
   Sable's slower pace. "She uses the exact move she learned to survive." */
const sable=sableLook(iris),SR=merge(SABLE_REST);
const raise=Z(H[1][1]),raise2=Z(H[2][1]),chop=Z(H[3][1]),chopHold=Z(H[4][1]);
const stagger=merge({hold:"axe",fa:3,fe:.5,ba:-1.2,be:0,w:3.6,lean:-.45,head:-.3,c:.3});
if(want("sable")){
  const C_=(name,keys,start,more)=>bake("sable_"+name,sable,keys,start,Object.assign({sable:1,coat:1},more));
  C_("rest",[[50,Object.assign({},SR,{c:.17})],[50,Object.assign({},SR,{c:.07})]],null,{loop:1});
  C_("walk",STRIDE.map(s=>[9,Object.assign({},SR,{fl:s.fl*.55,fk:s.fk*.6,bl:s.bl*.55,bk:s.bk*.6,lean:.12})]),null,{loop:1,vel:.7});
  /* the axe finishes its rise 28 ticks in, and that is the cue: its edge catches the light, it
     draws back a last hand's width, and comes down 20 ticks later */
  C_("windup",[[28,raise],[20,raise2]],SR,{mark:head});
  const strike=[[4,chop,1],[2,chopHold]];
  C_("strike",strike,raise2);
  C_("recover",[[12,chopHold],[28,SR]],chopHold);
  C_("stagger",[[8,stagger],[33,Object.assign({},stagger,{lean:-.5,head:-.36})],[14,SR]],contact(strike,raise2,2));
  /* between swings Sable turns her cuts aside with the haft: this is how she is shown the parry */
  const guard=merge({hold:"axe",fa:1.7,fe:1.25,ba:1.35,be:1.15,w:2.5,lean:-.06,c:.24});
  C_("guard",[[4,guard],[8,Object.assign({},guard,{lean:-.12,w:2.62})],[6,SR]],SR,{trail:false});

  /* ----- before the yard: Sable runs the village roofs ahead of Iris, sits with her on the bell
     tower, fights the field husks beside her and walks on with her to the yard. Iris's own run,
     leap and cling. In the village his axe is slung on his back; he draws it to fight, slings it
     again after, and draws it once more when the training begins ----- */
  const back=Object.assign({},sable,{axeOnBack:1}),V=(name,keys,start,more)=>bake("sable_"+name,back,keys,start,Object.assign({sable:1,coat:1},more));
  const free=p=>Object.assign(Z(p),{hold:"none"}),VR=Object.assign({},SR,{hold:"none",fa:.2,fe:.3,w:0});
  const withLift=p=>Object.assign(free(p),{lift:p.y||0});
  const runK=pick(sel,"run"),J=pick(sel,"jump"),run=[],vrun=[];
  for(let r=0;r<4;r++)for(const k of runK){run.push([7,Object.assign(Z(k[1]),{hold:"axe",fa:SR.fa,fe:SR.fe,w:SR.w})]);vrun.push([7,free(k[1])])}
  C_("run",run,null,{loop:1,vel:2.6});  /* the axe in his hand, in the field */
  V("vrun",vrun,null,{loop:1,vel:2.6});
  V("vrest",[[50,Object.assign({},VR,{c:.17})],[50,Object.assign({},VR,{c:.07})]],null,{loop:1});
  V("vwalk",STRIDE.map(s=>[9,Object.assign({},VR,{fl:s.fl*.55,fk:s.fk*.6,bl:s.bl*.55,bk:s.bk*.6,lean:.12})]),null,{loop:1,vel:.7});
  V("air",[[10,withLift(J[1][1])],[11,withLift(J[2][1])],[10,withLift(J[3][1])]],withLift(J[0][1]),{lift:1,vel:1.2});
  V("land",[[4,free(J[4][1])],[8,VR]],free(J[3][1]));
  const cling=merge({hold:"none",air:1,lean:.16,head:-.12,fa:2.35,fe:.25,ba:1.5,be:.7,fl:1.15,fk:-1.7,bl:.5,bk:-1.25,w:-.5,flare:.35});
  V("cling",[[14,Object.assign({},cling,{fa:2.2,fl:1.05})],[14,cling]],cling,{loop:1});
  /* sitting on the tower, one knee up, propped on a hand, his face to the moon. 30 ticks to sit
     down (the game plays them backward to stand) */
  const seat=Object.assign({},VR,{fl:1.75,fk:-1.7,bl:1.5,bk:-.15,c:0,lean:-.08,head:-.38,ba:-.7,be:.1,fa:1.2,fe:.9});
  V("sit",[[14,Object.assign({},VR,{c:.7,lean:.3,ba:-.3})],[16,seat]],VR);
  V("sat",[[65,seat],[66,Object.assign({},seat,{head:-.44,lean:-.1})]],seat,{loop:1});
  /* the axe off his back: a hand over his shoulder to its haft, up over his head, down to his
     stance. 30 ticks (sim.gd MATE_DRAW; backward, it goes on his back again) */
  const reach=Object.assign({},VR,{fa:-2.4,fe:-.4,lean:.12,head:.1});
  V("draw",[[8,reach],[1,Object.assign({},reach,{hold:"axe",w:3.56})],[10,Object.assign({},SR,{fa:2.9,fe:.3,lean:-.1,w:3.9})],[11,SR]],VR);
  /* the start of the training: his arm out across her way. Wait. 70 ticks (sim.gd INTRO.block) */
  const block=Object.assign({},VR,{fa:1.55,fe:.05,ba:.2,be:.4,lean:-.04,head:.05});
  V("block",[[10,block],[60,Object.assign({},block,{fa:1.5,head:.08})]],VR);
  /* his blows at a husk: the training swing, quicker. 24 ticks up, 4 down, 24 back (sim.gd MATE_SWING) */
  C_("ally_windup",[[14,raise],[10,raise2]],SR);
  C_("ally_strike",[[3,chop,1],[1,chopHold]],raise2);
  C_("ally_recover",[[8,chopHold],[16,SR]],chopHold);
}

/* ---------- husks: hollow ink shapes of the villagers, one pale eye ---------- */
const paleEye=Object.assign({},pix,{stance:2});
const huskLook=Object.assign({},iris,{real:{heads:4.8,bulk:.85,face:"shadow",detail:1,silhouette:1,paleBlade:1,tall:.92},hood:3,cloak:7,scarf:4,sword:1,tune:TUNE0,noAxe:true,noShield:true,noScarf:true,stripes:0});
if(want("husk")){
  const HI=merge({c:.5,lean:.5,head:.3,fa:.15,fe:.3,w:.2,ba:.1,be:.3}),o={pix:paleEye};
  const B=(name,keys,start,more)=>bake("husk_"+name,huskLook,keys,start,Object.assign({},o,more));
  B("rest",[[40,HI],[40,Object.assign({},HI,{c:.58,head:.38})]],null,{loop:1});
  B("walk",STRIDE.map(s=>[12,Object.assign({},HI,{fl:s.fl*.5,fk:s.fk*.5,bl:s.bl*.5,bk:s.bk*.5})]),null,{loop:1,vel:.7});
  const back=Object.assign({},HI,{fa:-1.2,fe:1.6,w:1.2,lean:.2,c:.62}),stab=Object.assign({},HI,{fa:1.5,fe:.05,w:1.57,lean:.8,c:.6,fl:.9,bl:-.7});
  /* the mark is the tip of the pale knife it draws back: the game glints there before the blow */
  B("windup",[[13,back],[21,Object.assign({},back,{lean:.12,fa:-1.35})]],HI,{mark:head});
  const strike=[[4,stab,1],[2,stab]];
  B("strike",strike,back);
  B("recover",[[12,stab],[22,HI]],stab);
  const reel=Object.assign({},HI,{lean:-.4,head:-.4,fa:-.6,ba:-1,c:.3});
  B("stagger",[[8,reel],[28,Object.assign({},reel,{lean:-.46})],[14,HI]],contact(strike,back,1));
  const fall=Object.assign({},HI,{c:1.15,lean:.95,head:.5,fa:.1,fe:.1,w:.1});
  B("die",[[8,reel],[12,fall],[20,fall]],HI,{alpha:(t,n)=>clamp((n-2-t)/24)});
  /* thrown up by the rising cut: a loop of one whole tumble backward, limbs thrown out, the knife
     loose in its hand. Drawn tick by tick rather than from keys, so the turn runs on through the
     loop's seam. It is shown in the air, so nothing under its feet is cut away. */
  const tumble=tm=>Object.assign(merge(HI),{air:1,c:0,lean:-.2,head:-.4,rot:-2*Math.PI*tm/16,
    fa:2.3+.5*Math.sin(tm*.79),fe:.3,w:3.4+.9*Math.sin(tm*.79+1),ba:-1.7+.5*Math.sin(tm*.79+2),be:.4,
    fl:1+.45*Math.sin(tm*.79+.5),fk:-.9,bl:-.5+.45*Math.cos(tm*.79),bk:-.7,x:0,y:0});
  const launchedFn=tm=>({P:tumble(tm),x:0,y:S.GROUND-120});
  B_.bakeFrames("husk_launched",16,(t,light)=>{
    const sp=S.renderSprite(tumble(t),huskLook,paleEye,{time:t,light,cloth:S.simulateCloth(huskLook,launchedFn,t,false)});
    return {col:sp.col,W:sp.W,H:sp.H,eye:sp.body.eye};
  },{loop:1,below:30});
  /* struck down: it hits the ground and bounces once, lies flat on its back, and gets up. The rig
     turns about the middle of the body, so o.drop lays the turned body down onto the ground. */
  const flat=Object.assign({},HI,{air:1,rot:-1.57,c:0,lean:0,head:-.2,fa:2.4,fe:.2,w:2.9,ba:-.7,be:.3,fl:.15,fk:-.15,bl:-.1,bk:-.2});
  const DOWN=t=>t<1?10+6*t:t<6?16-3*Math.sin(Math.PI*(t-1)/5):t<28?16:t<32?16-10*(t-28)/4:Math.max(0,6-6*(t-32)/3);
  B("downed",[[1,Object.assign({},flat,{rot:-1.3,fa:2,ba:-.3})],[2,Object.assign({},flat,{rot:-1.45,fa:2.7,ba:-1})],[3,flat],
    [22,Object.assign({},flat,{head:-.1,fa:2.3})],[4,Object.assign({},HI,{c:.9,lean:.95,head:.2,rot:-.35,fa:.4,w:.5,ba:.2})],[4,HI]],
    Object.assign({},HI,{air:1,rot:-1,fa:2,w:3,lean:-.3}),{drop:DOWN});
}
/* the bell keeper: a hunched husk that carries the village's cracked bell and swings it like a flail.
   The bell is the one pale thing on it, so the swing reads at a glance. */
const keeperLook=Object.assign({},huskLook,{real:{heads:5.8,bulk:1.5,face:"shadow",detail:1,silhouette:1,tall:1.4}});
/* Every clip carries the mark of the bell's mouth, so the game can find the bell in any pose
   (its ring, and the dust from its crack). */
function keeperClips(prefix,look){
  const KR=merge({hold:"bell",c:.45,lean:.55,head:.35,fa:.25,fe:.2,w:.12,ba:.3,be:.45}),o={pix:paleEye,mark:head};
  const B=(name,keys,start,more)=>bake(prefix+name,look,keys,start,Object.assign({},o,more));
  B("rest",[[50,KR],[50,Object.assign({},KR,{c:.53,head:.42,w:.2})]],null,{loop:1});
  B("walk",STRIDE.map(s=>[14,Object.assign({},KR,{fl:s.fl*.42,fk:s.fk*.45,bl:s.bl*.42,bk:s.bk*.45,w:.12+s.fl*.25})]),null,{loop:1,vel:.5});
  const up=Object.assign({},KR,{fa:2.9,fe:.5,w:3.5,lean:.1,head:.1,c:.3,ba:2.3,be:.6}),held=Object.assign({},up,{lean:-.12,w:3.85,fa:3.1,c:.22});
  const slam=Object.assign({},KR,{fa:.8,fe:.15,w:.5,lean:.8,c:.72,fl:.85,bl:-.65,ba:.6,be:.3});
  /* it lifts the bell (44 ticks), the bell tolls at the top, and it comes down 20 ticks later:
     the same beat as Sable's axe, so the yard has already taught it */
  B("windup",[[44,up],[20,held]],KR);
  const strike=[[4,slam,1],[3,slam]];
  B("strike",strike,held);
  B("recover",[[16,slam],[34,KR]],slam);
  /* the second blow of a pair: up again from where the first landed (24 ticks), and the same 20 */
  B("again",[[24,up],[20,held]],slam);
  const reel=Object.assign({},KR,{lean:-.38,head:-.42,fa:-.5,fe:.3,w:.4,ba:-1,c:.35});
  B("stagger",[[8,reel],[56,Object.assign({},reel,{lean:-.46,head:-.36})],[16,KR]],contact(strike,held,2));
  const fall=Object.assign({},KR,{c:1.2,lean:1,head:.55,fa:.5,fe:.1,ba:.2,be:.1,w:1.2});
  B("die",[[12,reel],[22,fall],[56,fall]],KR,{alpha:(t,n)=>clamp((n-4-t)/36)});
}
if(want("keeper")){
  keeperClips("keeper_",keeperLook);
  /* the same clips once it is half down: the crack torn wide, and a split running up the bell */
  keeperClips("keeperc_",Object.assign({},keeperLook,{bellCrack:1}));
}

/* ---------- effects ---------- */
/* the picked hit effect is drawn at every contact, as in the guide: a hit, a parry, a blow taken */
if(want("fx"))for(const [name,n] of [["fx_hit",sel.hit],["fx_parry",sel.hit],["fx_hurt",sel.hit]]){
  const frames=[];
  for(let d=0;d<22;d++){const fb=makeFB(-40,-40,80,80,1);effect(fb,n,d/22,0,0,colors,colors.bone,0);frames.push(fb.d)}
  pack_(name,frames,80,80,40,40,{});
}

/* the plunge's bounce: a flat crescent bursting from the blade's tip, its open side down over what
   was struck, and two short sparks off its ends. Bone and ink only. */
if(want("fx")){
  const frames=[],N=8;
  for(let d=0;d<N;d++){
    const fb=makeFB(-24,-16,48,28,1),t=d/(N-1),r=4+t*15,level=t<.45?1:clamp(1-(t-.45)*1.9);
    const arc=[],m=16;
    for(let i=0;i<=m;i++){const a=Math.PI*(1.12+.76*i/m),w=(4.2-2.4*t)*Math.sin(Math.PI*i/m)+.6;arc.push([Math.cos(a)*(r+w*.5),Math.sin(a)*(r+w*.5)*.5])}
    for(let i=m;i>=0;i--){const a=Math.PI*(1.12+.76*i/m),w=(4.2-2.4*t)*Math.sin(Math.PI*i/m)+.6;arc.push([Math.cos(a)*(r-w*.5),Math.sin(a)*(r-w*.5)*.5])}
    const paint=(sh,c)=>level>=1?S.fill(fb,sh,c):S.stipple(fb,sh,c,level);
    paint(poly(arc),colors.bone);
    for(const s of [-1,1]){const x0=s*(r*.8+1),y0=1+t*2;paint(capsule([x0,y0],[x0+s*(3+t*4),y0+2+t*3],.7,.3),t<.3?colors.bone:colors.ink)}
    if(d<2)S.fill(fb,oval([0,0],2.2-d,1.4),colors.bone);
    frames.push(fb.d);
  }
  pack_("fx_bounce",frames,48,28,24,16,{});
}
/* the air chop landing: a low fan of dust thrown out both ways along the ground and two cracks
   running from where the axe went in. Its origin is on the ground line. Bone and ink only. */
if(want("fx")){
  const frames=[],N=14;
  for(let d=0;d<N;d++){
    const fb=makeFB(-48,-20,96,30,1),t=d/(N-1),out=1-Math.pow(1-t,2.2),level=t<.4?1:clamp(1-(t-.4)*1.55);
    const paint=(sh,c,l)=>{const v=Math.min(level,l===undefined?1:l);if(v>=1)S.fill(fb,sh,c);else if(v>0)S.stipple(fb,sh,c,v)};
    for(const s of [-1,1])for(let k=0;k<5;k++){
      const x=s*(4+k*7.5)*(.35+.65*out),y=-1-(2.2+k*.9)*Math.sin(Math.PI*Math.min(1,t*1.25))*(1-k*.12),rad=(3.6-k*.45)*(1-.35*t)+.4;
      paint(oval([x,y],rad*1.25,rad*.8),k%2?colors.t("#8f8f8f"):colors.bone,1-k*.12);
    }
    /* the cracks stay a little longer than the dust */
    const cl=clamp(1-(t-.6)*2.2),grow=Math.min(1,t*4);
    for(const s of [-1,1]){
      const pts=[[0,0],[s*4,2],[s*7,1.4],[s*11,3.2],[s*15,2.6],[s*19,4.4]].slice(0,1+Math.ceil(5*grow));
      for(let i=1;i<pts.length;i++){const sh=capsule(pts[i-1],pts[i],.6,.5);if(cl>=1)S.fill(fb,sh,colors.ink);else if(cl>0)S.stipple(fb,sh,colors.ink,cl)}
    }
    frames.push(fb.d);
  }
  pack_("fx_slam",frames,96,30,48,20,{});
}

/* the bell's toll, drawn for anyone playing without sound: a ring that takes exactly as long to
   spread as the blow takes to land (the bell tolls 20 ticks before it comes down, and arrives 3
   ticks into the swing) */
if(want("fx")){
  const frames=[],N=20+3,R=58,pale=colors.t("#bdb7d4");
  for(let d=0;d<N;d++){
    const fb=makeFB(-64,-64,128,128,1),t=(d+1)/N,r=6+t*R,fade=1-t*.7;
    ringFill(fb,0,0,Math.max(0,r-5),Math.max(0,r-1.6),pale,fade*.22);
    ringFill(fb,0,0,Math.max(0,r-1.6),r,colors.bone,fade*.85);
    frames.push(fb.d);
  }
  pack_("fx_toll",frames,128,128,64,64,{});
}

/* ---------- the backdrop, in layers that slide at different speeds ---------- */
/* The picked palette is hard black and white, so depth is carried by haze: the farther a layer,
   the more it fades toward the moonlit mist, and the play layer in front stays ink black. */
const VIEW_W=384,VIEW_H=180,TRAVEL=level.width-VIEW_W;
function saveLayer(name,fb,slide){repaint(fb.d,fb.w,colors);writePNG(name+".png",fb.w,fb.h,fb.d);stage[name]={file:name+".png",w:fb.w,h:fb.h,slide}}
const G=level.ground;
/* The village grew on 2026-12-09 (Sable's rooftop race, 410 px, and the lake at its left, 100 px):
   everything placed by hand from the field on moved this far right with it, and half as far on the
   middle layer, which slides at half speed. */
const GREW=1010;
if(want("stage")){
  /* the sky: dark overhead, pale where the mist lies, one huge moon. It is taller than the screen
     because the camera follows her up the bell tower. */
  const slide=.015,rise=24,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,-rise,W,VIEW_H+rise,1),P=painter(fb),S2=scaled(P,2,0,-rise);
  P.grad(-rise,G,[.02,.03,.05,.08,.13,.21,.31,.41,.48,.52].map(gray));
  stars(S2,170,40,7);
  const mx=236,my=60,mr=42;
  moon(P,mx,my,mr);
  cloud(P,150,84,92,5,gray(.3),gray(.4));cloud(P,236,40,58,3.2,gray(.24));cloud(P,20,56,70,4.4,gray(.22),gray(.3));
  repaint(fb.d,fb.w,colors);
  /* moonlight on the mist, in the stepped dithered bands of the picked scene lighting */
  lightPass(fb,[lamp(mx,my,1.25*state.tune.power,330)],state.tune.dark,colors,sel.glow===15);
  writePNG("sky.png",fb.w,fb.h,fb.d);
  stage.sky={file:"sky.png",w:fb.w,h:fb.h,slide,rise};
}
if(want("stage")){
  /* far: mountains and a long ridge, almost lost in the haze */
  const slide=.22,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb);
  for(const [cx,top,half] of [[70,92,70],[118,80,64],[286,72,84],[344,84,66],[400,96,50],[520,100,60],[640,78,80],[700,90,62],[800,98,54]])mountain(P,cx,top,half,G+4,"#353050","#47416a");
  for(let i=0;i<14;i++){const x=hash(i,91)*W,y=G-22+hash(i,92)*14;P.veil(oval([x,y],40+hash(i,93)*50,2.4+hash(i,94)*2.4),gray(.5),.7)}
  hazed(fb,.82);
  const ridgeFb=makeFB(0,0,W,VIEW_H,1),R=painter(ridgeFb),pts=[[0,VIEW_H]];
  for(let x=0;x<=W;x+=5)pts.push([x,G-14-11*(.5+.5*Math.sin(x*.031+2))-8*hash(Math.floor(x/22),5)]);
  pts.push([W,VIEW_H]);R.poly(pts,C.d2);
  for(let i=0;i<70;i++){const x=hash(i,31)*W,w=8+hash(i,32)*10,y=G-12-hash(i,33)*10;R.poly([[x,y+16],[x,y],[x+w/2,y-5-hash(i,34)*7],[x+w,y],[x+w,y+16]],C.d2)}
  hazed(ridgeFb,.7);
  for(let i=0;i<fb.d.length;i++)if(ridgeFb.d[i])fb.d[i]=ridgeFb.d[i];
  saveLayer("far",fb,slide);
}
if(want("stage")){
  /* middle: the rest of the village and the old stones, gray shapes behind the play layer */
  const slide=.5,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb);
  const at=(k,x)=>scaled(P,k,x,G-74*k);
  for(let i=0;i<13;i++){const x=6+i*52+hash(i,3)*14,hh=13+(i*7)%9;house(at(1.5,x),{x:0,base:74,w:15+(i%3)*3,h:hh,roof:9+(i%3)*2,lit:i===2||i===5?[0]:[],windows:[[.4,.3]]})}
  house(at(1.7,462+GREW/2),{x:0,base:74,w:20,h:24,roof:13,chimney:.7,lit:[],windows:[[.3,.2],[.3,.6]]});
  for(let i=0;i<11;i++){const x=520+GREW/2+i*37+hash(i,9)*18,len=16+hash(i,10)*16;P.cap([x,G],[x+1,G-len],1.8,1.2,C.d2);tree(P,x+1,G-len,(hash(i,11)-.5)*.5,len*.6,1.2,3,C.d2,i*7+3)}
  /* a broken arcade where the ruins begin, and the wall of the guardian's court */
  for(let i=0;i<7;i++){const x=900+GREW/2+i*46,h=62+hash(i,13)*26,gone=i===2||i===5;column(P,x,G,10,gone?h*.5:h,gone);if(!gone&&i<6&&i!==1&&i!==4)P.poly(pointedArch(x+10,G-h-2,36,30).concat([[x+50,G-h-12],[x+6,G-h-12]]),C.m2)}
  /* this wall stands behind the bell keeper, so it is kept pale: the keeper is pure ink */
  const WALL_FAR=gray(.33);
  const cw=1230+GREW/2;
  /* the wall is masonry, not a slab: courses of dressed stone in two values, a lit top edge, a crumbling
     skirt where it meets the ground, and the arches are shadowed recesses with a dark back wall */
  const crest=[[0,G-96],[8,G-108],[20,G-98],[32,G-112],[50,G-99],[70,G-116],[92,G-100],[116,G-110],[132,G-97],[154,G-106],[170,G-96]].map(([x,y])=>[cw+x,y]);
  P.rect(cw,G-96,170,96,WALL_FAR);
  P.poly(crest.concat([[cw+170,G-90],[cw,G-90]]),WALL_FAR);
  for(let y=G-116,r=0;y<G;y+=6,r++){
    for(let x=cw+((r&1)?7:0),k=0;x<cw+170;x+=14,k++){
      const t=hash(r*31+k,17);
      if(t<.28)P.rect(x+1,y+1,12,5,gray(.3));else if(t>.8)P.rect(x+1,y+1,12,5,gray(.37));
      P.line(x,y,x,y+5,gray(.26));
    }
    P.line(cw,y,cw+169,y,gray(.27));
  }
  /* lit along the top of every crown of the broken wall */
  for(let i=1;i<crest.length;i++)P.line(crest[i-1][0],crest[i-1][1],crest[i][0],crest[i][1],gray(.46));
  P.dith(rect(cw,G-96,170,10),gray(.38),.5);
  /* the foot of the wall fades into the dark behind the court's ground, and its two ends crumble */
  P.dith(rect(cw,G-20,170,8),gray(.28),.5);P.dith(rect(cw,G-12,170,12),gray(.22),.6);
  for(let i=0;i<12;i++){const y=Math.floor(G-96+hash(i,41)*90);for(let k=0;k<2+hash(i,42)*3;k++){fb.d[(y+k)*fb.w+cw]=0;fb.d[(y+3+k)*fb.w+cw+169]=0}}
  for(let i=0;i<3;i++){
    P.poly(pointedArch(cw+16+i*52,G-74,30,74),"#000001");
  }
  for(let i=0;i<fb.d.length;i++)if((fb.d[i]&0xffffff)===0x010000)fb.d[i]=pack(gray(.14));
  for(let i=0;i<3;i++){
    const ax=cw+16+i*52;
    P.dith(rect(ax+2,G-74,26,30),gray(.2),.35);P.dith(rect(ax+2,G-44,26,44),gray(.18),.3);
    P.line(ax,G-60,ax,G-1,gray(.2));P.line(ax+29,G-60,ax+29,G-1,gray(.4));
  }
  hazed(fb,.5);
  saveLayer("mid",fb,slide);
}

/* ---------- Gray Hollow, one long strip the level is played on ---------- */
/* the studio's houses and towers are drawn small and far; this paints them k times larger */
if(want("stage")){
  const W=level.width,TOP=level.top,Hh=VIEW_H-TOP,fb=makeFB(0,TOP,W,Hh,1),P=painter(fb);
  /* Walls she passes in front of are gray, not black, so she and the husks always read against them. */
  const WALL=gray(.36),SHADE=gray(.3),BEAM=gray(.08),ROOF=gray(.17),RIM=gray(.62),STONE=gray(.38),JOINT=gray(.29),LIT=gray(.5);
  const pane=(x,y,lit)=>{
    P.rect(x-1,y-1,7,9,BEAM);
    if(lit){P.rect(x,y,5,7,gray(.86));P.rect(x,y,5,2,gray(.7))}else{P.rect(x,y,5,7,gray(.1));P.line(x+1,y+5,x+3,y+2,gray(.3))}
    P.line(x+2,y,x+2,y+6,BEAM);P.line(x,y+3,x+4,y+3,BEAM);P.rect(x-2,y+8,9,1,gray(.44));
  };
  /* a timber house. Its roof is hipped, with a flat ridge she can walk: the ridge is the collision line. */
  function building(x,top,w,n){
    const eave=top+11;
    P.rect(x,eave,w,G-eave,WALL);P.rect(x,eave,Math.round(w*.24),G-eave,SHADE);
    /* posts and rails, none of them quite true */
    const posts=[0,Math.round(w*(.3+hash(n,1)*.1)),Math.round(w*(.62+hash(n,2)*.1)),w-1];
    for(const bx of posts)P.line(x+bx,eave,x+bx+(hash(n,bx)>.6?1:0),G,BEAM);
    for(let y=eave+22+Math.round(hash(n,3)*6),f=0;y<G-10;y+=30+Math.round(hash(n,f+4)*8),f++){
      P.line(x,y,x+w-1,y+(hash(n,f)>.5?1:0),BEAM);
      if(f%2===0)P.line(x+posts[1],y,x+posts[2],y-20,BEAM);else P.line(x+posts[2],y,x+w-1,y-18,BEAM);
    }
    for(let y=eave+7,f=0;y<G-24;y+=30,f++){
      if(hash(n,f+10)>.25)pane(x+Math.round(w*.12)+Math.round(hash(n,f+20)*4),y,(f+n)%3===0);
      if(hash(n,f+30)>.4)pane(x+Math.round(w*.72)-Math.round(hash(n,f+40)*5),y+Math.round(hash(n,f+50)*4),(f+n)%4===1);
    }
    const dx=x+Math.round(w*(.4+hash(n,60)*.12));
    P.rect(dx,G-20,11,20,BEAM);P.rect(dx+2,G-18,7,18,gray(.16));P.dot(dx+7,G-9,RIM);
    /* the roof: shingle courses falling away from the ridge to eaves that overhang the walls.
       Where the house stands against something taller, the roof runs straight into that wall. */
    const tight=level.solids.some(s=>s[0]+s[2]===x&&s[1]<top),l0=tight?0:-6,l1=tight?0:7;
    P.poly([[x+l0,eave+2],[x+l1,top],[x+w-7,top],[x+w+6,eave+2]],ROOF);
    for(let r=1;r<4;r++){const y=top+r*3,in_=7-r*4.2;for(let sx=x+(tight?1:in_)+(r%2)*2;sx<x+w-in_-2;sx+=5)P.line(sx,y,sx+2,y,gray(.28))}
    P.line(x+l1,top,x+w-8,top,RIM);P.line(x+w-7,top,x+w+6,eave+2,gray(.44));P.line(x+l0,eave+2,x+w+6,eave+2,BEAM);
  }
  function chimney(x,top,w,roofTop){
    P.rect(x,top+2,w,roofTop-top-2,STONE);P.rect(x,top+2,3,roofTop-top-2,SHADE);
    for(let y=top+6;y<roofTop;y+=4)P.line(x,y,x+w-1,y,JOINT);
    P.rect(x-1,top,w+2,3,ROOF);P.line(x-1,top,x+w,top,RIM);
  }
  function tower(x,top,w){
    P.rect(x,top+4,w,G-top-4,STONE);P.rect(x,top+4,Math.round(w*.26),G-top-4,SHADE);
    for(let y=top+8,r=0;y<G;y+=6,r++){P.line(x,y,x+w-1,y,JOINT);for(let sx=x+3+(r%2)*5;sx<x+w-1;sx+=10)P.line(sx,y,sx,y+5,JOINT)}
    P.line(x+w-1,top+4,x+w-1,G,LIT);P.line(x,top+4,x,G,BEAM);
    for(const wy of [top+34,top+92,top+150]){P.poly(pointedArch(x+w/2-4,wy,8,14),BEAM)}
    P.rect(x+w/2-7,G-22,14,22,BEAM);P.poly(pointedArch(x+w/2-7,G-30,14,12),BEAM);
    /* the standing ledge, then the open belfry above it */
    P.rect(x-4,top,w+8,5,ROOF);P.line(x-4,top,x+w+3,top,RIM);P.line(x-4,top+4,x+w+3,top+4,BEAM);
    /* tall enough that she stands under its roof, not through it */
    for(const px of [x+1,x+w-4]){P.rect(px,top-52,3,52,STONE);P.line(px+2,top-52,px+2,top-1,LIT)}
    P.poly([[x-5,top-51],[x+w/2,top-70],[x+w+5,top-51]],ROOF);P.line(x+w/2,top-70,x+w+5,top-51,RIM);P.line(x-5,top-51,x+w+4,top-51,BEAM);
    /* the belfry is empty: a bare yoke, and a rope that ends in a fray. The village's bell is
       somewhere else now, and she will meet it. */
    const bx=x+w/2,by=top-48;
    P.rect(bx-6,by,12,2,BEAM);P.rect(bx-1,by+2,2,3,BEAM);
    P.line(bx,by+5,bx,by+13,gray(.5));P.dot(bx-1,by+14,gray(.5));P.dot(bx+1,by+15,gray(.5));P.dot(bx,by+16,gray(.44));
  }
  function brokenWall(x,top,w){
    P.rect(x,top+2,w,G-top-2,STONE);P.rect(x,top+2,5,G-top-2,SHADE);
    for(let y=top+7;y<G;y+=6)P.line(x,y,x+w-1,y,JOINT);
    P.line(x+w-1,top+2,x+w-1,G,LIT);P.line(x,top,x+w-1,top,RIM);P.line(x,top+1,x+w-1,top+1,ROOF);
    rubble(P,x-8,G+1,w+16,C.m1,C.h1,x);
  }
  const path_=(...pts)=>pts;
  const at=(k,x)=>scaled(P,k,x,G-74*k); /* the studio pieces stand on y=74 */

  /* behind the things she touches: trees, stones, fences, the old columns */
  for(const [x0,len,seed] of [[556,22,3],[660,24,4],[772,30,9],[858,22,13],[1010,28,21],[1396,26,25],[2420,18,33]]){const x=x0+GREW;P.cap([x,G],[x+2,G-len],2.4,1.6,C.d2);tree(P,x+2,G-len,.12*(seed%3-1),len*.55,1.5,3,C.d2,seed,C.m2)}
  /* what a village leaves in its fields: a well, a cart with one wheel, a hay rack, marker posts */
  {
    const wx=700+GREW;P.rect(wx,G-9,18,9,STONE);P.line(wx,G-9,wx+17,G-9,RIM);for(let y=G-6;y<G;y+=3)P.line(wx,y,wx+17,y,JOINT);
    P.rect(wx+1,G-26,2,17,BEAM);P.rect(wx+15,G-26,2,17,BEAM);P.poly([[wx-3,G-25],[wx+9,G-32],[wx+21,G-25]],ROOF);P.line(wx+9,G-32,wx+21,G-25,RIM);P.line(wx+9,G-25,wx+9,G-13,gray(.5));
    const cx=806+GREW;P.poly([[cx,G-9],[cx+26,G-11],[cx+28,G-6],[cx+2,G-4]],SHADE);P.line(cx,G-9,cx+26,G-11,RIM);P.cap([cx+26,G-10],[cx+40,G-17],.8,.6,BEAM);
    P.oval(cx+8,G-4,5,5,BEAM);P.oval(cx+8,G-4,2.6,2.6,SHADE);
    const hx=920+GREW;for(const px of [hx,hx+22]){P.cap([px,G],[px+2,G-22],1,.8,BEAM)}P.line(hx+1,G-18,hx+23,G-18,BEAM);P.line(hx+1,G-10,hx+23,G-10,BEAM);
    for(let i=0;i<7;i++)P.line(hx+3+i*3,G-18,hx+2+i*3+hash(i,7)*2,G-11-hash(i,8)*3,gray(.34));
    for(const [px,h] of [[962+GREW,12],[1612+GREW,14],[1806+GREW,11]]){P.rect(px,G-h,2,h,SHADE);P.line(px,G-h,px+1,G-h,RIM)}
  }
  rubble(P,830+GREW,G+1,22,C.m1,C.h1,19);
  const [y0,y1]=level.yard;
  for(let x=y0;x<=y1;x+=14){const h=15+hash(x,60)*5;P.rect(x,G-h,2.4,h,C.m2);P.line(x,G-h,x+2,G-h,C.h1);if(x+14<=y1){P.line(x+2,G-h*.75,x+14,G-h*.72,C.m1);P.line(x+2,G-h*.4,x+14,G-h*.42,C.m1)}}
  for(const [x,w,h,broken] of [[1420,11,58,1],[1548,12,74,0],[1700,11,66,1],[1790,12,46,1],[1960,13,80,0],[1988,12,40,1]])column(P,x+GREW,G,w,h,broken,[STONE,SHADE,LIT]);
  rubble(P,1556+GREW,G+1,26,C.m1,C.h1,31);rubble(P,1766+GREW,G+1,30,C.m1,C.h1,37);rubble(P,1950+GREW,G+1,18,C.m1,C.h1,41);
  /* the broken court: standing stones in a ring, the floor cracked where the bell has fallen for years */
  const [a0,a1]=level.arena;
  for(const [x,h,broken] of [[a0+4,96,0],[a0+36,58,1],[a0+150,110,0],[a0+182,70,1],[a1-60,64,1],[a1-24,100,0]])column(P,x,G,13,h,broken,[STONE,SHADE,LIT]);
  /* one great arch still stands over the way in: a frame to pass under */
  P.poly(pointedArch(a0+14,G-132,152,132),STONE);
  P.poly(pointedArch(a0+26,G-118,128,118),"#000001");
  for(let i=0;i<fb.d.length;i++)if((fb.d[i]&0xffffff)===0x010000)fb.d[i]=0;
  for(let y=G-96;y<G;y+=12){P.line(a0+14,y,a0+25,y,JOINT);P.line(a0+154,y,a0+165,y,JOINT)}
  P.line(a0+165,G-90,a0+165,G,LIT);
  rubble(P,a0+60,G+1,34,C.m1,C.h1,53);rubble(P,a1-110,G+1,30,C.m1,C.h1,59);
  /* past it, the last tree, where the first drop of red waits */
  P.cap([level.spark+24,G],[level.spark+28,G-38],3.2,2,BEAM);tree(P,level.spark+28,G-38,-.3,22,1.9,4,BEAM,77,C.m2);

  /* lantern posts: where she comes back to. The game lights them */
  for(const x of level.lanterns){
    P.cap([x,G],[x,G-30],1.1,.9,BEAM);P.cap([x,G-30],[x+5,G-32],.8,.8,BEAM);
    P.rect(x+2,G-31,6,7,BEAM);P.rect(x+3,G-30,4,5,gray(.2));P.poly([[x+1,G-31],[x+5,G-35],[x+9,G-31]],BEAM);P.rect(x+3,G-24,4,1,BEAM);
  }
  /* what she climbs and stands on */
  level.solids.forEach(([x,top,w,kind],n)=>{
    if(kind==="house")building(x,top,w,n);
    else if(kind==="tower")tower(x,top,w);
    else if(kind==="wall")brokenWall(x,top,w);
  });
  level.solids.forEach(([x,top,w,kind])=>{
    if(kind!=="chimney")return;
    const under=level.solids.find(s=>s[3]==="house"&&x>=s[0]&&x<=s[0]+s[2]);
    chimney(x,top,w,under?under[1]:G);
  });
  /* ledges: planks on posts */
  for(const [x,y,w] of level.platforms){
    for(const px of [x+4,x+w-5]){P.rect(px,y+3,2,G-y-3,SHADE);P.line(px+1,y+3,px+1,G,BEAM)}
    P.line(x+5,y+14,x+w-5,y+4,SHADE);
    P.rect(x,y,w,4,ROOF);P.line(x,y,x+w-1,y,RIM);P.line(x,y+3,x+w-1,y+3,BEAM);
    for(let px=x+9;px<x+w-3;px+=11)P.line(px,y+1,px,y+3,BEAM);
  }
  /* the ground, with its pits */
  const solid=[];let from=0;
  for(const [p0,p1] of level.pits){solid.push([from,p0]);from=p1}
  solid.push([from,W]);
  const deep=VIEW_H-G;
  for(const [x0,x1] of solid){
    /* moonlit at the top, where her shadow falls, and darker toward the bottom of the screen */
    P.rect(x0,G,x1-x0,deep,gray(.2));
    P.rect(x0,G,x1-x0,12,gray(.33));
    P.dith(rect(x0,G+12,x1-x0,5),gray(.33),.5);
    for(let i=0;i<(x1-x0)*.5;i++){
      const x=x0+2+hash(i,x0+3)*(x1-x0-8),y=G+3+hash(i,x0+4)*(deep-6),w=3+hash(i,x0+5)*6,top=y<G+13;
      P.rect(x,y,Math.min(w,x1-x-1),2+hash(i,x0+6)*2,top?[gray(.38),gray(.3),gray(.36)][i%3]:[gray(.27),gray(.16),gray(.24)][i%3]);
      if(i%4===0)P.line(x,y,Math.min(x+w,x1-1),y,gray(top?.45:.32));
    }
    P.line(x0,G,x1-1,G,RIM);P.line(x0,G+1,x1-1,G+1,gray(.44));
    tufts(P,x0+2,x1-2,G+.4,gray(.3),Math.round((x1-x0)/26),x0+90,4);
  }
  for(const [p0,p1] of level.pits){
    const pw=p1-p0;
    P.rect(p0,G,pw,deep,"#020203");
    /* the far wall: cobbles lit by what light falls in, fading to black by a dozen rows down */
    P.rect(p0,G+2,pw,3,gray(.25));
    P.dith(rect(p0,G+5,pw,4),gray(.2),.5);
    P.dith(rect(p0,G+9,pw,4),gray(.15),.45);
    P.dith(rect(p0,G+13,pw,6),gray(.1),.35);
    for(let r=0;r<4;r++){const y=G+3+r*3;P.line(p0,y,p1-1,y,r<2?gray(.32):gray(.18));for(let x=p0+3+((r&1)*5);x<p1-2;x+=10)P.line(x,y,x,y+2,gray(.07))}
    /* the cut walls either side, stone courses lit on the near edge and shaded on the far one */
    for(let y=G+2,r=0;y<G+24;y+=4,r++){
      const a=Math.max(.05,.3-r*.04),b=Math.max(.04,.2-r*.03);
      P.rect(p0,y,5,3,gray(a));P.line(p0,y+3,p0+4,y+3,gray(.04));P.line(p0+3+(r&1),y,p0+3+(r&1),y+2,gray(.06));
      P.rect(p1-5,y,5,3,gray(b));P.line(p1-5,y+3,p1-1,y+3,gray(.03));P.line(p1-4-(r&1),y,p1-4-(r&1),y+2,gray(.05));
    }
    P.rect(p0+5,G,1,26,gray(.03));P.rect(p1-6,G,1,26,gray(.02));
    /* the lip catches the moon, and the earth overhangs just under it */
    P.rect(p0-3,G,6,2,RIM);P.rect(p1-3,G,6,2,gray(.5));
    P.line(p0-3,G+2,p0+3,G+2,gray(.3));P.line(p1-3,G+2,p1+2,G+2,gray(.25));
    P.line(p0-1,G+3,p0+4,G+3,gray(.05));P.line(p1-2,G+3,p1+3,G+3,gray(.05));
    /* at the bottom: rubble, and a few planks of what once bridged it */
    for(let i=0;i<9;i++){const x=p0+4+hash(i,601)*(pw-12),y=VIEW_H-3-hash(i,602)*3,w=3+hash(i,603)*5;P.rect(x,y,w,2,gray(.1+hash(i,604)*.1));P.line(x,y,x+w-1,y,gray(.24))}
    P.line(p0+14,VIEW_H-2,p0+34,VIEW_H-7,gray(.2));P.line(p0+14,VIEW_H-3,p0+34,VIEW_H-8,gray(.11));
    P.line(p0+30,VIEW_H-2,p0+58,VIEW_H-5,gray(.17));P.line(p0+30,VIEW_H-3,p0+58,VIEW_H-6,gray(.09));
    P.line(p0+34,VIEW_H-8,p0+36,VIEW_H-5,gray(.1));
    P.dith(rect(p0+6,VIEW_H-9,pw-12,9),gray(.12),.22);
    /* loose stones on the ground at the rim, as a tell */
    for(const [x,w] of [[p0-9,2],[p0-6,3],[p0-13,2],[p1+4,3],[p1+8,2],[p1+6,2]]){P.rect(x,G-1,w,1,gray(.4));P.dot(x,G-2,gray(.3))}
  }
  /* the lake at the village's left, where the ferryman will come one day: still gray water a little
     under the ground line, a muddy bank down to it, and a jetty out over it, which is the only floor
     there (the rules stop her at its end). At the end a mooring post, and an empty boat on its rope. */
  if(level.lake){
    const [l0,l1]=level.lake,[j0,j1]=level.jetty||level.lake,WS=G+7;
    for(let y=G-1;y<VIEW_H;y++)for(let x=Math.max(0,l0);x<l1;x++)fb.d[(y-TOP)*fb.w+x]=0;
    P.rect(l0,WS,l1-l0,VIEW_H-WS,gray(.25));
    /* lighter at the far shore, where the sky lies on it, falling to dark water below: its own value band,
       not the pavement's */
    P.rect(l0,WS,l1-l0,5,gray(.46));P.dith(rect(l0,WS+5,l1-l0,6),gray(.38),.5);P.dith(rect(l0,WS+11,l1-l0,8),gray(.31),.35);
    P.dith(rect(l0,WS,l1-l0,5),gray(.54),.35);
    P.line(l0,WS,l1-1,WS,gray(.6));
    for(let i=0;i<22;i++){const x=l0+hash(i,501)*(l1-l0-8),y=WS+3+Math.floor(hash(i,502)*(VIEW_H-WS-5)),w=2+hash(i,503)*7;P.line(x,y,Math.min(l1-1,x+w),y,i%3?gray(.37):gray(.47))}
    /* the moon's road on the water, broken into dashes */
    for(let y=WS+2,k=0;y<VIEW_H;y+=2,k++){const w=6-k*.25,x=l0+30+hash(k,504)*10;if(w>1)P.line(x,y,x+w,y,gray(.7))}
    /* the bank: mud down to the water, a few stones at its foot */
    P.poly([[l1,G],[l1+3,G],[l1+3,VIEW_H],[l1-9,VIEW_H],[l1-6,WS+2],[l1-2,G+3]],gray(.2));
    P.line(l1-2,G+3,l1-6,WS+2,gray(.33));P.dot(l1-7,WS+1,gray(.38));P.dot(l1-4,WS+4,gray(.3));
    /* the jetty: planks at the ground line on posts that stand in the water */
    for(const px of [j0+1,j0+20,j0+39,j1-4])if(px<j1){P.rect(px,G+3,2,VIEW_H-G-3,BEAM);P.line(px+1,WS,px+1,WS+1,gray(.4))}
    P.line(j0+2,G+4,j0+20,G+12,SHADE);P.line(j0+21,G+4,j0+39,G+12,SHADE);
    P.rect(j0,G,j1-j0,3,ROOF);P.line(j0,G,j1-1,G,RIM);P.line(j0,G+2,j1-1,G+2,BEAM);
    for(let px=j0+5;px<j1-2;px+=6)P.line(px,G,px,G+2,BEAM);
    /* the planks catch the moon, and the water under the posts is dark where they shade it */
    for(let px=j0+1,k=0;px<j1-1;px+=6,k++)P.line(px,G+1,Math.min(px+4,j1-2),G+1,k%2?gray(.3):gray(.4));
    for(const px of [j0+1,j0+20,j0+39,j1-4])if(px<j1){P.rect(px-2,WS+1,6,3,gray(.12));P.dith(rect(px-3,WS+4,8,4),gray(.14),.4)}
    /* a lantern hung from the mooring post, and its short road of light on the water */
    P.rect(j0+2,G-12,3,4,gray(.12));P.rect(j0+3,G-11,1,2,gray(.8));P.dot(j0+3,G-14,BEAM);
    P.dith(rect(j0-6,G-17,17,12),gray(.5),.1);
    P.line(j0+3,WS+2,j0+3,WS+3,gray(.7));P.line(j0+2,WS+5,j0+4,WS+5,gray(.55));P.line(j0+3,WS+8,j0+3,WS+8,gray(.5));
    /* the mooring post at the end, and the empty boat on its rope, riding low */
    P.rect(j0-1,G-13,3,VIEW_H-G+13,BEAM);P.line(j0,G-13,j0+1,G-13,RIM);
    const bx=l0+6,bw=Math.max(18,j0-bx-6);
    P.poly([[bx,WS-3],[bx+bw,WS-4],[bx+bw-3,WS+3],[bx+4,WS+3]],gray(.12));
    P.line(bx,WS-3,bx+bw,WS-4,gray(.62));P.line(bx+1,WS-2,bx+bw-1,WS-3,gray(.3));P.line(bx+4,WS+3,bx+bw-3,WS+3,gray(.3));
    P.line(bx+Math.round(bw*.45),WS-3,bx+Math.round(bw*.45),WS+1,gray(.3));
    P.line(bx+bw,WS-4,j0-1,G-9,gray(.42));
  }
  repaint(fb.d,fb.w,colors);
  writePNG("level.png",fb.w,fb.h,fb.d);
  stage.level={file:"level.png",w:fb.w,h:fb.h,top:TOP};
}
/* in front of everything: dark stones and grass along the bottom edge of the screen, sliding by
   faster than the ground she walks on. The picked backdrop keeps dark shapes in front of the fighters. */
if(want("stage")){
  const slide=1.35,H=30,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,VIEW_H-H,W,H,1),P=painter(fb),P2=scaled(P,2,0,0),k="#0c0a13",k2="#171322";
  for(let x=30+hash(0,301)*120,i=0;x<W;i++){
    const w=26+hash(i,302)*40;
    S.rubble(P2,x/2,VIEW_H/2+1.5,w/2,k,k2,300+i*7);
    S.tufts(P2,(x-10)/2,(x+w+10)/2,VIEW_H/2,k,5+Math.round(hash(i,303)*5),310+i,5);
    x+=w+150+hash(i,304)*190;
  }
  saveLayer("fore",fb,slide);stage.fore.top=VIEW_H-H;
}
/* a lit lantern head with its halo of dots, drawn over a post when she lights it */
if(want("stage")){
  const R=17,fb=makeFB(-R,-R,R*2,R*2,1),bone=pack("#f3ecdd"),warm=pack("#cfc6c0");
  for(let j=0;j<fb.h;j++)for(let i=0;i<fb.w;i++){const d=Math.hypot(i+.5-R,j+.5-R);if(d<R&&(BAYER[j&3][i&3]+.5)/16<(1-d/R)*.62)fb.d[j*fb.w+i]=warm}
  const P=painter(fb);P.rect(-2,-3,4,5,"#f3ecdd");P.rect(-2,-3,4,2,"#d8cfbe");
  repaint(fb.d,fb.w,colors);
  writePNG("lantern.png",fb.w,fb.h,fb.d);
  atlas.lantern={file:"lantern.png",w:fb.w,h:fb.h};
}
/* the axe where it fell: the same double-bit, lying in the dirt, the moon along its edges */
if(want("stage")){
  const fb=makeFB(0,0,34,12,1),P=painter(fb),dark="#0a0a0a",edge="#e8e8e8",mid="#8a8a8a";
  P.cap([3,9],[26,7],1,.9,dark);P.line(3,8,25,6,mid);
  P.poly([[24,1],[31,2],[33,6],[31,11],[25,10],[27,6]],dark);P.poly([[23,2],[18,3],[17,8],[22,11],[21,6]],dark);
  P.line(24,1,31,2,edge);P.line(31,2,33,6,edge);P.line(18,3,23,2,edge);P.line(17,8,18,3,mid);P.line(33,6,31,11,mid);
  P.dot(22,6,mid);P.dot(26,6,mid);
  repaint(fb.d,fb.w,colors);
  writePNG("axe.png",fb.w,fb.h,fb.d);
  atlas.axe={file:"axe.png",w:fb.w,h:fb.h};
}

atlas.gray=Object.assign(atlas.gray||{},stage);
atlas.impact=pick(sel,"impact");
atlas.colors={ink:"#"+(colors.ink&0xffffff).toString(16).padStart(6,"0").replace(/(..)(..)(..)/,"$3$2$1"),bone:"#"+(colors.bone&0xffffff).toString(16).padStart(6,"0").replace(/(..)(..)(..)/,"$3$2$1")};
for(const old of ["sky","far","mid","level","lanternAt"])delete atlas[old];
B.saveAtlas();
console.log("atlas now holds",Object.keys(atlas.clips).length,"clips");
