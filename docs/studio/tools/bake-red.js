// Bakes the Red Kingdom's figures: node bake-red.js   (the stage itself is painted by bake-red-stage.js)
// War beasts, the bolt thrower, the banner bearer, the beast keeper, and Iris with her first stripe.
// After baking beastr_ or thrower_, run godot/tools/redden_foes.py: it turns their dark ink red.
// Clip lengths match the timings in godot/sim.gd, one frame per game tick.
const B=require("./bake-lib")();
const {S,sel,pix,atlas,bake,bakeFrames,packFrames,makeClip,poseOf,Z}=B;
const {MODELS,renderParts,state,pick,lookFrom,STRIDE,TUNE0,clamp,SPAN,merge}=S;
B.setRed(true); /* the whole Red Kingdom is red: figures too, in the ramp's darkest and palest reds (Iris is baked below with setRed off) */
const only=process.argv[2]||""; /* node bake-red.js beast   bakes just the clips whose name starts with "beast" */
const want=prefix=>!only||prefix.startsWith(only)||only.startsWith(prefix);

const paleEye=Object.assign({},pix,{stance:2}),redEye=Object.assign({},pix,{stance:3});
const INK={silhouette:1},REAL=pick(sel,"real");

/* ---------- shape models: a clip is a list of [ticks, pose] keys, like the rig's ---------- */
function modelClip(name,keys,start,draw,o){
  o=o||{};
  const tl=makeClip(keys,start,o.loop),n=Math.round(tl.total);
  bakeFrames(name,n,(t,light)=>{
    const model=draw(poseOf(tl,o.loop?t%tl.total:Math.min(t,tl.total-.01)),t);
    const sp=renderParts(model,o.pix||paleEye,{light,real:o.real||INK});
    return {col:sp.col,W:sp.W,H:sp.H,eye:model.eye,mark:o.mark?o.mark(model):null};
  },o);
}

/* ---------- the war beast ---------- */
const bp=MODELS.beastPose,st=MODELS.beastStride;
/* the four legs at a point in the stride: the diagonal pairs move together */
const stride=(ph,k,more,gallop)=>{
  const a=st(ph,k),b=st(ph+(gallop?.12:.5),k),c=st(ph+.5,k),d=st(ph+(gallop?.62:0),k);
  return bp(Object.assign({fa:a.fore[0],fe:a.fore[1],ba:b.fore[0],be:b.fore[1],fl:c.hind[0],fk:c.hind[1],bl:d.hind[0],bk:d.hind[1]},more));
};
function beastClips(prefix,red){
  const draw=(P,t)=>MODELS.beast(P,t,{red});
  /* every clip carries the tip of the near horn as its mark */
  const C=(name,keys,start,o)=>modelClip(prefix+name,keys,start,draw,Object.assign({mark:m=>m.horn},o));
  const rest=bp({}),breath=bp({c:.16,head:.14,w:.42});
  C("rest",[[48,rest],[48,breath]],null,{loop:1});
  C("walk",[0,1,2,3,4,5].map(i=>[8,stride(i/6,.8,{head:.1,y:i%3===1?-1:0})]),null,{loop:1});
  /* the tell: its head goes down and it rakes the ground twice. Then it comes. */
  const low=bp({head:.95,lean:.12,c:.25}),rakeBack=bp({head:1,lean:.14,c:.28,fa:-.6,fe:-.15}),rakeUp=bp({head:.9,lean:.1,c:.22,fa:.4,fe:-.75});
  const coil=bp({head:1,lean:.2,c:.55,fa:.2,fe:-.2,fl:.6,fk:-1.2,bl:.52,bk:-1.14,flare:.4});
  C("tell",[[12,low],[7,rakeUp],[8,rakeBack],[7,rakeUp],[8,rakeBack],[10,coil]],rest);
  const charge=[0,1,2,3,4].map(i=>[4,stride(i/5,1.5,{head:.82,lean:.1+(i===2?.06:0),flare:1,y:i===3?-3:0,air:i===3?1:0},true)]);
  C("charge",charge,null,{loop:1});
  const brace=bp({fa:.75,fe:.1,ba:.66,be:.1,fl:.85,fk:-1.35,bl:.76,bk:-1.26,lean:-.2,head:.05,c:.35,flare:.5});
  C("skid",[[9,brace],[15,bp({fa:.4,fe:0,ba:.34,be:0,fl:.6,fk:-1.05,bl:.5,bk:-1,lean:-.1,c:.2,head:.2})],[16,rest]],stride(.2,1.5,{head:.82,lean:.1,flare:1},true));
  /* up close it hooks upward with the horns */
  const dip=bp({head:1,c:.34,lean:.16});
  const hook=bp({head:-1,lean:-.24,fa:.35,fe:-.5,ba:.25,be:-.4,y:-3,flare:.6});
  C("toss_tell",[[22,dip]],rest);
  C("toss",[[4,hook],[3,hook]],dip);
  C("toss_recover",[[10,bp({head:-.5,lean:-.1})],[16,rest]],hook);
  /* parried, or run into a wall: it rears, sits back and shakes its head clear. A parry holds the
     picture on the horns meeting her shield, and almost every one meets a charge, as every wall
     does: so it rears up out of a stride of the charge (frame 5 of its loop), not out of rest */
  const rear=bp({head:-.9,lean:-.36,y:-4,fa:.9,fe:-1.15,ba:.7,be:-1,fl:.1,fk:-.5,bl:0,bk:-.45,flare:.7});
  const sit=bp({c:.9,lean:-.26,head:.5,fl:.9,fk:-1.5,bl:.8,bk:-1.45,fa:.2,fe:0,ba:.12,be:0});
  C("stagger",[[10,rear],[14,sit],[10,Object.assign({},sit,{head:.8})],[10,Object.assign({},sit,{head:.3})],[10,Object.assign({},sit,{head:.75})],[18,rest]],poseOf(makeClip(charge,null,true),5));
  /* struck by the axe: its head is thrown up and back and it gives a step, then it is back on
     its feet where it stood (the rules do not move it) */
  const jolt=bp({head:-.6,lean:-.14,x:-3,fa:.45,fe:-.2,ba:.3,be:-.15,flare:.6,w:-.2,c:.1});
  const step=bp({head:-.3,lean:-.06,x:-5,fa:-.2,fe:-.55,ba:.2,be:-.1,fl:.5,fk:-1,flare:.3});
  C("hit",[[4,jolt],[5,step],[9,rest]],rest);
  /* it goes down on its knees and stays where it fell */
  const down=bp({c:1.2,head:1.05,lean:.22,fa:.9,fe:-1.9,ba:.8,be:-1.8,fl:1,fk:-1.7,bl:.9,bk:-1.65,w:-.1});
  C("die",[[12,rear],[26,down],[32,Object.assign({},down,{lean:.26})]],rest);
}
if(want("beast_"))beastClips("beast_",false);
if(want("beastr_"))beastClips("beastr_",true);

/* ---------- the bolt thrower ---------- */
if(want("thrower_")){
  const tp=MODELS.throwerPose,draw=(P,t)=>MODELS.thrower(P,t),wreck=(P,t)=>MODELS.thrower(P,t,{dead:1});
  const C=(name,keys,start,o,fn)=>modelClip("thrower_"+name,keys,start,fn||draw,Object.assign({real:REAL,mark:m=>m.muzzle},o));
  C("idle",[[32,tp({w:.3})],[32,tp({w:-.3})]],null,{loop:1});
  /* three pulls on the winch: the arms come back a third each time */
  C("wind",[[12,tp({c:.34,w:2})],[6,tp({c:.3,w:2.2})],[12,tp({c:.68,w:4.2})],[6,tp({c:.64,w:4.4})],[12,tp({c:1,w:6.3})],[6,tp({c:1,w:6.3})]],tp({w:0}));
  C("loose",[[2,tp({c:-.2,w:6.3,shield:0,x:-2})],[3,tp({c:-.1,w:6.3,shield:0,x:-1})]],tp({c:1,w:6.3}));
  C("settle",[[26,tp({c:0,w:6.6,shield:0})]],tp({c:-.1,w:6.3,shield:0,x:-1}));
  /* its own bolt comes back: the engine rocks up on the tail of its sledge and the husk is thrown
     off the crank, then climbs back to it. Whatever bolt lay on the stock is knocked away; the
     next is on it when the engine is at rest again, as after a shot. */
  C("stagger",[[5,tp({rot:.26,x:-3,flare:1,c:-.15,w:.7,shield:0})],[9,tp({rot:.2,x:-4,flare:1,w:1.1,shield:0})],[8,tp({x:-2,flare:.85,w:1.3,shield:0})],[4,tp({rot:.05,x:-1.5,flare:.6,w:1.2,shield:0})],[14,tp({w:.3,shield:0})]],tp({w:0}));
  C("wreck",[[10,tp({c:-.2,lean:.3,shield:0,x:-1})],[14,tp({c:-.2,lean:1,shield:0})],[16,tp({c:-.2,lean:1,shield:0})]],tp({shield:0}),null,wreck);
  const sp=renderParts(MODELS.bolt(),paleEye,{light:B.LIGHT_R,real:INK});
  const W=Math.ceil(SPAN.w),H=Math.ceil(SPAN.h);
  packFrames("bolt",[sp.col],W,H,SPAN.ox,SPAN.oy,{});
  packFrames("bolt_L",[sp.col],W,H,SPAN.ox,SPAN.oy,null,null,true);
}

/* ---------- the banner bearer ---------- */
const iris=lookFrom(sel,state.tune);
/* The bearer is the thief of the red, and is drawn wholly in it, backlit: a body of dark blood with
   a thick rim of the brightest red along every edge that faces the light, a near-black line all
   round, and the banner, in the banner's own #e5453a, the one bright mass. It stands out of a red sky
   as a dark shape edged with red. Only the spearhead and the eye stay pale. The gray set (bearerg_) has the very same lightness in the game's gray, so
   that the red can be drained out of the whole body and the gray be what is left. */
const {PALETTES,RAMPS,colorCache}=MODELS.colorTables;
const BLOOD="#0b0304 #70101a #d4302a #f24c3e #ffc8bc";
PALETTES.push(["Blood","The bearer's red.",BLOOD]);
const bloodPalette=PALETTES.length-1;
S.STANCES.push(["Rose","#ffe1d8"]);
const roseEye=S.STANCES.length-1;
function bearerRamps(fn){
  const keep=Object.assign({},RAMPS),body=[.06,.2,.4,.55,.8];
  const hex=l=>{const v=Math.round(l*255).toString(16).padStart(2,"0");return "#"+v+v+v};
  const set=(names,ls)=>names.forEach(n=>{RAMPS[n]=ls.map(hex).join(" ")});
  set(Object.keys(RAMPS),body);
  set(["face"],[.02,.04,.06,.09,.13]);
  set(["shield"],[.8,.87,.93,.97,1]);
  colorCache.clear();
  /* the bearer has its own red and its own gray: the stage's ramp, where there is one, is kept off it */
  const stageRed=B.setRed||(()=>{});
  stageRed(false);
  try{fn()}finally{Object.assign(RAMPS,keep);colorCache.clear();stageRed(true)}
}
const bearerLook=Object.assign({},iris,{real:Object.assign({},iris.real,{tall:1.5,bulk:iris.real.bulk*1.12}),hood:3,hair:0,cloak:6,scarf:0,legs:0,
  noAxe:true,noShield:true,noScarf:true,noSheath:true,tune:Object.assign({},TUNE0,{detail:4}),stripes:0});
function bearerClips(prefix,look,names,pixel){
  const banner=(poseFn,t)=>MODELS.bannerSim(look,poseFn,t);
  /* every clip carries the mark of the pale spearhead, whose middle stands 3 px past the end of the
     pole: the glint that warns of the thrust is drawn there */
  const C=(name,keys,start,o)=>{if(!names||names.includes(name))bake(prefix+name,look,keys,start,Object.assign({pix:pixel,cloth:banner,mark:(P,lk)=>B.headMark(P,lk,3)},o))};
  const BR=merge({hold:"banner",fa:.55,fe:1.15,w:3.0,ba:-.1,be:.5,lean:.04,c:.1});
  C("rest",[[50,BR],[50,Object.assign({},BR,{c:.17,w:3.05,head:.06})]],null,{loop:1});
  C("walk",STRIDE.map(s=>[14,Object.assign({},BR,{fl:s.fl*.5,fk:s.fk*.5,bl:s.bl*.5,bk:s.bk*.5,lean:.1,w:3.0+s.fl*.08})]),null,{loop:1,vel:.55});
  /* the pole comes down level like a lance, the pale head forward: this one can be turned aside */
  const couch=Object.assign({},BR,{fa:-.55,fe:1.95,w:1.57,lean:-.1,c:.32,ba:.7,be:1.2,head:.1});
  const couch2=Object.assign({},couch,{fa:-.75,lean:-.16,c:.38});
  const lunge=Object.assign({},BR,{fa:1.45,fe:.05,w:1.57,lean:.55,c:.5,fl:.9,bl:-.7,ba:.9,be:.4});
  /* the pole is level on the frame the game glints it (23 frames before it lands), then creeps on */
  C("thrust_windup",[[18,couch],[22,couch2]],BR);
  C("thrust",[[3,lunge,1],[3,lunge]],couch2);
  C("thrust_recover",[[12,lunge],[24,BR]],lunge);
  /* the banner goes up and back, and the whole cloth opens overhead: this one cannot be turned aside */
  const high=Object.assign({},BR,{fa:3.0,fe:.4,w:3.75,lean:-.2,c:.25,ba:2.6,be:.5,head:-.1});
  const high2=Object.assign({},high,{w:3.95,lean:-.28,fa:3.15});
  const over=Object.assign({},BR,{fa:1.9,fe:.2,w:2.2,lean:.25,c:.4,ba:1.6,be:.3});
  const low=Object.assign({},BR,{fa:.85,fe:.1,w:1.15,lean:.6,c:.62,fl:.8,bl:-.6,ba:.7,be:.3});
  /* the cloth is open overhead on the frame the game warns of it along the ground */
  C("sweep_windup",[[25,high],[21,high2]],BR);
  C("sweep",[[6,over,1],[6,low,1],[4,low]],high2);
  C("sweep_recover",[[14,low],[26,BR]],low);
  C("again",[[5,high],[21,high2]],lunge);
  const reel=Object.assign({},BR,{fa:2.6,fe:.5,w:3.5,lean:-.4,head:-.3,c:.3,ba:-1,be:.2});
  /* a parry holds the picture on the pole meeting her shield, on the first frame of the thrust
     (couch2), and the reel is thrown back from there */
  C("stagger",[[8,reel],[46,Object.assign({},reel,{lean:-.46,head:-.24})],[16,BR]],couch2);
  /* at half its strength it drives the pole into the ground and stands behind it */
  const lifted=Object.assign({},BR,{fa:1.9,fe:1.5,w:3.14,c:0,lean:-.08,ba:1.7,be:1.5});
  const planted=Object.assign({},BR,{fa:.9,fe:1.3,w:3.14,c:.3,lean:.06,ba:.8,be:1.3});
  C("plant",[[18,lifted],[6,planted],[36,planted]],BR);
  /* it dies on its knees with the banner still standing */
  const knees=Object.assign({},BR,{c:1,lean:.3,head:.5,fa:1.1,fe:1.4,w:3.1,fl:1.3,fk:-1.6,bl:-.2,bk:-1.5,ba:.9,be:1.3});
  C("die",[[16,reel],[34,knees],[70,Object.assign({},knees,{head:.62,lean:.34})]],BR);
}
/* a near-black line all round (the same pixels as the house outline, which softens it on the lit
   side), a one-pixel rim of light on the lit edge and a faint one on the far edge (highlight 7) */
const backlit={outline:1,highlight:7};
const redBearer=Object.assign({},pix,{palette:bloodPalette,stance:roseEye},backlit),grayBearer=Object.assign({},pix,{stance:2},backlit);
/* the cloth is the banner's own red, the brightest red there is, whatever the look says */
if(want("bearer_"))bearerRamps(()=>bearerClips("bearer_",Object.assign({},bearerLook,{bannerColor:S.STRIPE[0]}),null,redBearer));
/* once the red has left the cloth */
if(want("bearerg_"))bearerRamps(()=>bearerClips("bearerg_",Object.assign({},bearerLook,{bannerGray:true}),["die"],grayBearer));

/* ---------- the beast keeper: the one person left out here ---------- */
if(want("herd_")){
  const look=Object.assign({},iris,{real:Object.assign({},iris.real,{tall:1.06,bulk:iris.real.bulk*.95}),hood:6,hair:3,cloak:4,scarf:0,legs:0,sword:7,
    noAxe:true,noShield:true,noScarf:true,noSheath:true,tune:Object.assign({},TUNE0,{detail:4}),stripes:0});
  const C=(name,keys,start,o)=>bake("herd_"+name,look,keys,start,Object.assign({trail:false},o));
  /* stooped over a herding stick, looking at the ground */
  const HR=merge({hold:"sword",c:.28,lean:.24,head:.32,fa:.3,fe:.25,w:.06,ba:.1,be:.5});
  C("rest",[[46,HR],[44,Object.assign({},HR,{c:.34,head:.38})]],null,{loop:1});
  const up=Object.assign({},HR,{head:-.12,lean:.12,c:.2});
  C("look",[[20,up],[40,up]],HR);
  /* without a word: head down, one foot raking the ground twice, then a step aside.
     It is how the beasts move, and it is all the teaching there is. */
  const bow=Object.assign({},HR,{head:.75,lean:.62,c:.5,fa:.5,fe:.4});
  const rake=Object.assign({},bow,{fl:-.5,fk:-.5}),rake2=Object.assign({},bow,{fl:.45,fk:-.9});
  const aside=Object.assign({},HR,{lean:-.2,c:.55,fl:.8,fk:-1,bl:-.5,bk:-.3,head:-.05,fa:-.4,fe:.6,w:.9});
  C("show",[[22,bow],[8,rake2],[9,rake],[8,rake2],[9,rake],[14,bow],[10,aside],[24,aside],[22,up],[24,HR]],up);
}

/* ---------- Iris with her first stripe: red, for the red she took ---------- */
if(want("iris1_")){
  B.setRed(false); /* she stays gray: the only gray thing there */
  state.stripes=1;
  const look=lookFrom(sel,state.tune);
  state.stripes=0;
  require("./iris-clips")(B,"iris1_",look,true);
}

B.saveAtlas();
console.log("atlas now holds",Object.keys(atlas.clips).length,"clips");
