// Bakes the other worlds' foes as shaded sprite sheets, in the art guide's renderer and each
// world's own color: node docs/studio/tools/bake-foes.js [id ...]
// Then: godot --headless --path godot --import
//
// Each foe is one sheet (godot/art/foe_<id>.png, and _L lit from behind) holding all its
// animations; the atlas entry's "anim" says where each one starts and how long it is, and
// godot/foe_art.gd picks the frame from the foe's state. Long reaches, smoke, drips and other
// things that leave the body are drawn over the sprite by foe_art.gd, not baked.
const B=require("./bake-lib")();
const {S,bakeFrames,atlas,saveAtlas,dropClips,pix,yellowColor}=B;
const {renderParts,builder,ribbon,oval,SPAN}=S;

/* ------------------------------------------------------------------ colors */
/* each world's body color, the same as foe_art.gd's BODY */
const BODY={red:[168,18,23],purple:[107,46,173],green:[20,117,43],blue:[26,77,184],orange:[209,92,10],
  vermilion:[184,51,18],amber:[194,128,10],lime:[107,153,13],teal:[8,120,112],indigo:[64,51,163],magenta:[173,20,117]};
const blend=(a,b,u)=>a.map((c,k)=>Math.round(c+(b[k]-c)*u));
function ramp(world){
  if(world==="yellow")return v=>yellowColor(Math.min(1,v*1.18+.03));
  const c=BODY[world],K=[0,0,0],W=[255,250,245];
  const stops=[[0,blend(c,K,.88)],[.1,blend(c,K,.68)],[.22,blend(c,K,.34)],[.36,c],[.52,blend(c,W,.2)],[.7,blend(c,W,.46)],[.86,blend(c,W,.62)],[1,blend(c,W,.72)]];
  return v=>{
    /* everything but the ink line is lifted a step, so a figure stands off a backdrop of its own color */
    v=Math.max(0,Math.min(1,v<.08?v:v*1.28+.035));
    for(let i=1;i<stops.length;i++)if(v<=stops[i][0]){const [a,x]=stops[i-1],[b,y]=stops[i];return blend(x,y,(v-a)/(b-a))}
    return stops[stops.length-1][1];
  };
}
const rgba=c=>(255<<24|c[2]<<16|c[1]<<8|c[0])>>>0;
function recolor(col,R){
  const seen=new Map();
  for(let i=0;i<col.length;i++){
    const p=col[i];if(!p)continue;
    let q=seen.get(p);
    if(q===undefined){q=rgba(R(((p&255)*.299+((p>>8)&255)*.587+((p>>16)&255)*.114)/255));seen.set(p,q)}
    col[i]=q;
  }
}

/* ------------------------------------------------------------------ small math */
const lerp=(a,b,u)=>a+(b-a)*u;
const lv=(a,b,u)=>a.map((x,k)=>lerp(x,b[k],u));
const add=(a,b)=>[a[0]+b[0],a[1]+b[1]];
const polar=(p,a,r)=>[p[0]+Math.cos(a)*r,p[1]+Math.sin(a)*r];
const ease=u=>1-(1-u)*(1-u);
const TAU=Math.PI*2;

/* ------------------------------------------------------------------ the animations */
const ANIMS=[["rest",4],["walk",8],["windup",6],["strike",4],["recover",4],["stagger",4],["die",8],["launch",4]];
const PLAN=[],ANIM={};
for(const [name,n] of ANIMS){ANIM[name]=[PLAN.length,n];for(let i=0;i<n;i++)PLAN.push({a:name,i,n,u:n>1?i/(n-1):0,c:i/n})}

/* ------------------------------------------------------------------ parts */
/* a builder plus the helpers every figure uses; T places the finished pose */
function kit(T){
  const b=builder({sq:1,rot:0},null,T,null);
  let count=0;
  const part=(m,o)=>b.part(m,Object.assign({group:"g"+(count++),sw:1},o));
  const poly=(m,pts,o)=>{part(m,o);b.pol(pts)};
  const limb=(m,pts,r0,r1,o)=>{part(m,o);for(let i=1;i<pts.length;i++){const a=(i-1)/(pts.length-1),c=i/(pts.length-1);b.cap(pts[i-1],pts[i],lerp(r0,r1,a),lerp(r0,r1,c))}};
  const ball=(m,p,rx,ry,o)=>{part(m,o);b.ell(p,rx,ry===undefined?rx:ry)};
  const rib=(m,pts,w0,w1,o)=>{part(m,o);b.pol(ribbon(pts,t=>lerp(w0,w1,t)).outline)};
  return {b,part,poly,limb,ball,rib};
}

/* ------------------------------------------------------------------ weapons */
/* each draws from the hand h along the angle a (0 ahead, -PI/2 up) and returns where its head is */
const WEAPONS={
  none:(k,h)=>h,
  pike(k,h,a){const tip=polar(h,a,27);k.limb("wood",[polar(h,a,-16),tip],.9,.9);const n=a+Math.PI/2;
    k.poly("blade",[polar(tip,n,2.4),polar(tip,a,8),polar(tip,n,-2.4),polar(tip,a,-1)]);return polar(tip,a,4)},
  lance(k,h,a){const tip=polar(h,a,30);k.limb("wood",[polar(h,a,-20),tip],1.1,1.1);const n=a+Math.PI/2;
    k.poly("blade",[polar(tip,n,2.6),polar(tip,a,12),polar(tip,n,-2.6),polar(tip,a,-2)]);k.poly("cloak",[polar(tip,a,-3),add(polar(tip,a,-4),[-7,5]),add(polar(tip,a,-10),[-3,6]),polar(tip,a,-7)]);return polar(tip,a,6)},
  maul(k,h,a,o){const len=o.len||24,head=polar(h,a,len),n=a+Math.PI/2,w=o.w||6,d=o.d||4.5;k.limb("wood",[polar(h,a,-8),head],1.3,1.3);
    k.poly("metal",[polar(polar(head,n,w),a,-d),polar(polar(head,n,w),a,d),polar(polar(head,n,-w),a,d),polar(polar(head,n,-w),a,-d)],{sw:1.6});
    k.b.mcap(-1,polar(head,n,w*.5),polar(head,n,-w*.5),1);
    if(o.rust)for(const [u,v] of [[-.5,.4],[.3,-.3],[.6,.6],[-.2,-.7]])k.b.mell(-2,polar(polar(head,n,u*w),a,v*d),1.4,1.4);return head},
  needle(k,h,a){const tip=polar(h,a,24);k.limb("wrap",[polar(h,a,-9),polar(h,a,-15),add(polar(h,a,-12),[0,-9]),add(polar(h,a,-7),[0,-12])],.5,.5,{sw:0,line:false});
    k.poly("shield",[polar(polar(h,a,-7),a+Math.PI/2,1.3),tip,polar(polar(h,a,-7),a-Math.PI/2,1.3)]);k.ball("ink",polar(h,a,-5),.7,.7,{sw:0,line:false});return tip},
  barb(k,h,a){const tip=polar(h,a,18);k.rib("wood",[polar(h,a,-2),polar(h,a+.12,9),tip],6,1,{sw:1.2});
    for(const [r,s] of [[5,-1],[9,1],[13,-1]]){const p=polar(h,a,r);k.poly("wrap",[polar(p,a,-1.5),polar(polar(p,a+s*1.3,6),a,1),polar(p,a,1.8)])}return tip},
  staff(k,h,a){const tip=polar(h,a,24);k.limb("wood",[polar(h,a,-12),polar(h,a,6)],1,1);k.limb("metal",[polar(h,a,4),tip],2.2,2.6);
    for(const r of [6,14,21])k.limb("shield",[polar(polar(h,a,r),a+Math.PI/2,2.8),polar(polar(h,a,r),a-Math.PI/2,2.8)],.6,.6,{sw:0});k.ball("glass",tip,3,3);return tip},
  cane(k,h,a){const tip=polar(h,a,20);k.limb("ink",[polar(h,a,-3),tip],1,1);k.ball("shield",polar(h,a,-4),2,2);k.ball("shield",tip,1.3,1.3);return tip},
  scythe(k,h,a){const top=polar(h,a,28);k.limb("wood",[polar(h,a,-18),top],1.1,1.1);
    const f=a+Math.PI/2;k.rib("blade",[top,polar(polar(top,f,10),a,3),polar(polar(top,f,19),a,-3),polar(polar(top,f,24),a,-11)],6,.6,{sw:1.4});return polar(polar(top,f,14),a,0)},
  ladle(k,h,a){const tip=polar(h,a,24);k.limb("wood",[polar(h,a,-10),tip],1,1);k.poly("metal",[add(tip,[-6,-1]),add(tip,[6,-1]),add(tip,[4,4]),add(tip,[0,6]),add(tip,[-4,4])],{sw:1.3});
    k.ball("glass",add(tip,[0,-1]),4.5,1.5,{sw:0});return tip},
  boathook(k,h,a){const tip=polar(h,a,28);k.limb("wood",[polar(h,a,-16),tip],1.1,1.1);
    k.rib("metal",[tip,polar(tip,a,6),add(polar(tip,a,4),[2,6]),add(polar(tip,a,-2),[0,6])],3,1);k.ball("shield",polar(tip,a,7),1,1);return polar(tip,a,4)},
  shears(k,h,a,o){const open=(o.open||0)*.5+.08;const tips=[];for(const s of [-1,1]){const t=polar(h,a+s*open,30);tips.push(t);
      k.poly("blade",[polar(h,a+Math.PI/2,s*4.4),polar(h,a+s*(open+.16),15),t,polar(h,a+s*open*.4,10),h],{sw:1.6});k.limb("wood",[h,polar(h,a+Math.PI+s*.45,11)],1.4,1.8)}
    k.ball("shield",h,1.6,1.6);return [(tips[0][0]+tips[1][0])/2,(tips[0][1]+tips[1][1])/2]},
  poker(k,h,a){const tip=polar(h,a,30);k.limb("metal",[polar(h,a,-14),tip],1.4,1.2);k.limb("shield",[polar(h,a,20),tip],1.6,1.8);
    k.limb("shield",[polar(h,a,24),add(polar(h,a,25),polar([0,0],a-Math.PI/2,6))],1.3,.6);k.ball("glass",tip,2.4,2.4);return tip},
  brazier(k,h,a,o){const pot=polar(h,a,15),f=o.frame||0;k.limb("metal",[h,lv(h,pot,.5),pot],.7,.7,{sw:0,line:false});
    k.poly("tunic",[add(pot,[-6,-1]),add(pot,[6,-1]),add(pot,[4,6]),add(pot,[-4,6])],{sw:1.4});k.limb("metal",[add(pot,[-6,-1]),add(pot,[6,-1])],1,1);
    k.poly("shield",[add(pot,[-4,-2]),add(pot,[-2,-8-(f%2)*2]),add(pot,[0,-4]),add(pot,[2+(f%3)-1,-11+(f%2)*3]),add(pot,[4,-2])],{sw:0});
    k.ball("glass",add(pot,[0,-3]),2,1.8,{sw:0,line:false});return add(pot,[0,-3])},
  bell(k,h){k.limb("wood",[h,add(h,[0,3])],1,1);k.poly("metal",[add(h,[-2,3]),add(h,[2,3]),add(h,[4,8]),add(h,[5,11]),add(h,[-5,11]),add(h,[-4,8])],{sw:1.4});k.ball("ink",add(h,[0,12]),1.2,1.2,{sw:0});return add(h,[0,8])},
  broken(k,h,a){k.limb("wood",[polar(h,a,-3),h],1.2,1.2);const n=a+Math.PI/2;
    k.poly("metal",[polar(h,n,2),polar(polar(h,a,13),n,1.6),polar(h,a,9),polar(polar(h,a,11),n,-2),polar(h,n,-2)]);k.b.mell(-2,polar(h,a,5),1.2,1.2);return polar(h,a,11)},
  knife(k,h,a){const n=a+Math.PI/2,tip=polar(h,a,12);k.poly("glass",[polar(h,n,1.6),polar(polar(h,a,6),n,1.6),tip,polar(h,n,-1.6)]);return tip},
  clippers(k,h,a){for(const s of [-1,1]){k.poly("blade",[h,polar(h,a+s*.35,12),polar(h,a+s*.08,4)]);k.limb("wood",[h,polar(h,a+Math.PI+s*.5,5)],.8,1)}return polar(h,a,10)},
  gaff(k,h,a){const tip=polar(h,a,18);k.limb("wood",[polar(h,a,-10),tip],.9,.9);k.rib("metal",[tip,polar(tip,a,4),add(polar(tip,a,1),[1,4]),add(polar(tip,a,-3),[0,3])],2.4,.8);return tip},
  ring(k,h,a){const c=polar(h,a,7);const pts=[];for(let i=0;i<=14;i++)pts.push(polar(c,i*TAU/14,6));k.limb("shield",pts,1,1,{sw:.6});
    k.limb("metal",[add(c,[-6,0]),add(c,[6,0])],.6,.6,{sw:0});k.limb("metal",[add(c,[0,-6]),add(c,[0,6])],.6,.6,{sw:0});return c},
  saber(k,h,a){const tip=polar(h,a,19),n=a+Math.PI/2;k.poly("glass",[polar(h,n,1.4),polar(polar(h,a,14),n,1),tip,polar(h,n,-1)]);k.limb("shield",[polar(h,n,3.4),polar(h,n,-3.4)],.9,.9);return tip},
  hook(k,h,a,o){const len=o.len===undefined?12:o.len,end=polar(h,a,len),mid=add(lv(h,end,.5),[0,3]);
    for(let i=0;i<=6;i++){const u=i/6,p=u<.5?lv(h,mid,u*2):lv(mid,end,u*2-1);k.ball(i%2?"metal":"shield",p,1.2,1,{sw:0})}
    k.rib("blade",[end,polar(end,a,5),add(polar(end,a,6),[0,5]),add(polar(end,a,1),[0,7])],3.4,.8,{sw:1.2});return add(polar(end,a,4),[0,3])},
  fist(k,h,a,o){const r=o.r||6;k.ball(o.m||"skin",h,r,r*.9,{sw:1.4});for(const u of [-.5,0,.5])k.b.mcap(-1,add(h,[r*.3,u*r]),add(h,[r*.85,u*r]),.5);return h},
  claw(k,h,a,o){k.ball(o.m||"skin",h,2.6,2.6);for(const s of [-.55,0,.55])k.rib(o.m||"skin",[h,polar(h,a+s,5),polar(h,a+s*.5,9)],2,.4,{sw:0});return polar(h,a,6)},
  paw(k,h){k.ball("skin",h,2.4,2.4);return h},
  bandage(k,h,a,o){k.ball("skin",h,2.2,2.2);const f=o.frame||0;k.rib("wrap",[h,add(h,[3,4]),add(h,[1+(f%2),10]),add(h,[4,15])],2.6,1,{sw:0});return add(h,[2,0])}
};

/* ------------------------------------------------------------------ faces, painted pixel by pixel */
/* set(dx, dy, color) is relative to the middle of the face; ink is the feature color on that head */
const FACES={
  red(set,c){set(-1,-2,c.ink);set(0,-1,c.ink);set(4,-2,c.ink);set(3,-1,c.ink);set(0,0,c.glow);set(3,0,c.glow);for(let x=0;x<4;x++)set(x,3,x%2?c.ink:c.glow)},
  blue(set,c){set(-1,0,c.ink);set(0,0,c.ink);set(3,0,c.ink);set(4,0,c.ink);set(0,1,c.glow);set(3,1,c.glow);set(3,3,c.glow);set(3,4,c.glow)},
  purple(set,c){set(-1,-1,c.glow);set(0,-1,c.glow);set(-1,0,c.glow);set(0,0,c.ink);set(3,-1,c.glow);set(3,0,c.ink);[[0,3],[1,2],[2,3],[3,2]].forEach(p=>set(p[0],p[1],c.ink))},
  green(set,c){set(0,-1,c.ink);set(0,0,c.ink);set(0,1,c.glow);set(3,-1,c.ink);set(3,0,c.glow);for(let x=0;x<4;x++)set(x,3,c.ink)},
  orange(set,c){set(-1,0,c.ink);set(0,-1,c.ink);set(1,0,c.ink);set(3,0,c.ink);set(4,-1,c.ink);set(5,0,c.ink);set(0,2,c.ink);set(1,3,c.ink);set(2,3,c.ink);set(3,3,c.ink);set(4,2,c.ink);set(-2,2,c.mid);set(-1,2,c.mid)},
  vermilion(set,c){for(const x of [-1,3]){set(x,-1,c.glow);set(x+1,-1,c.glow);set(x-1,0,c.glow);set(x+2,0,c.glow);set(x,1,c.glow);set(x+1,1,c.glow);set(x,0,c.ink);set(x+1,0,c.ink)}for(let x=0;x<4;x++)set(x,4,c.ink)},
  amber(set,c){for(const x of [-1,3]){set(x,0,c.ink);set(x+1,1,c.ink);set(x+2,0,c.ink)}set(1,3,c.ink);set(2,3,c.ink)},
  lime(set,c){for(const x of [-1,3]){set(x,-1,c.glow);set(x+1,-1,c.glow);set(x,0,c.glow);set(x+1,0,c.ink)}set(-1,2,c.ink);set(0,3,c.ink);set(1,3,c.glow);set(2,3,c.glow);set(3,3,c.ink);set(4,2,c.ink)},
  teal(set,c){set(0,0,c.ink);set(3,0,c.ink);set(0,-2,c.ink);set(3,-2,c.ink);set(1,3,c.ink);set(2,3,c.ink);set(3,3,c.ink)},
  indigo(set,c){set(0,-2,c.glow);set(0,-1,c.ink);set(3,-2,c.glow);set(3,-1,c.ink);set(1,2,c.ink);set(2,2,c.ink);set(1,3,c.ink);set(2,3,c.ink)},
  magenta(set,c){set(0,-1,c.ink);set(0,0,c.ink);set(3,-1,c.ink);set(3,0,c.ink);set(0,2,c.glow);set(0,3,c.ink);set(1,3,c.ink);set(2,3,c.ink);set(3,2,c.ink)},
  eyes(set,c){set(1,0,c.glow);set(4,0,c.glow)},
  visor(set,c){set(0,0,c.glow);set(1,0,c.glow);set(4,0,c.glow)},
  none(){}
};

/* ------------------------------------------------------------------ heads */
/* each draws a head of radius r at p, and returns {face: where the face's middle is, dark: is it in shadow} */
const HEADS={
  bare(k,p,r,o){k.ball(o.m||"skin",p,r,r*1.05,{sw:1.2});return {face:add(p,[-.5,0])}},
  helm(k,p,r,o){
    if(o.crest)k.rib("cloak",[add(p,[1,-r]),add(p,[-4,-r-4]),add(p,[-9,-r-1]),add(p,[-12,-r+5])],4,1.2);
    k.ball("metal",p,r,r*1.05,{sw:1.4});
    if(o.horns)for(const s of [-1,1])k.rib("shield",[add(p,[s*(r-1),-2]),add(p,[s*(r+4),-5]),add(p,[s*(r+4),-11])],3.2,.6);
    k.poly("metal",[add(p,[-r-1.4,-1.6]),add(p,[r+1.6,-1.6]),add(p,[r+.6,-r*.4]),add(p,[-r-.4,-r*.4])]);
    k.poly("ink",[add(p,[-r*.45,-1]),add(p,[r+.2,-1]),add(p,[r-.2,r*.75]),add(p,[0,r*.9])],{sw:0});
    if(o.plume)k.rib("wrap",[add(p,[0,-r]),add(p,[-5,-r-3]),add(p,[-10,-r+1]),add(p,[-13,-r+7])],3.6,.8);
    return {face:add(p,[-.5,1.2]),dark:true}},
  hood(k,p,r,o){
    k.poly(o.m||"cloak",[add(p,[-r-2,r+2]),add(p,[-r-1.4,-r*.5]),add(p,[-r*.6,-r-1]),add(p,[-1,-r-(o.peak===undefined?3:o.peak)]),add(p,[r*.8,-r*.9]),add(p,[r+1.6,-r*.2]),add(p,[r+1,r+1]),add(p,[0,r+2.6])],{sw:1.5});
    k.ball(o.face||"face",add(p,[1.2,.6]),r*.82,r*.92,{sw:0});
    return {face:add(p,[-.4,.6]),dark:!o.face}},
  wrap(k,p,r,o){k.ball("skin",p,r,r*1.05,{sw:1.2});
    for(const y of [-r*.75,r*.72])k.b.mcap({m:MAT_("wrap"),lv:-1},add(p,[-r,y+1]),add(p,[r,y-1]),.8);
    k.rib("wrap",[add(p,[-r+1,-r*.5]),add(p,[-r-4,0]),add(p,[-r-5,r+3])],2.4,.8);
    return {face:add(p,[-.5,0])}},
  cap(k,p,r,o){k.ball(o.m||"skin",p,r,r*1.05,{sw:1.2});
    k.poly("boot",[add(p,[-r-1,-r*.45]),add(p,[-r,-r-2]),add(p,[r*.6,-r-2.6]),add(p,[r+.6,-r*.6])],{sw:1.3});
    k.limb("boot",[add(p,[r*.4,-r*.55]),add(p,[r+4,-r*.4])],1.1,.8);
    if(o.badge)k.ball("shield",add(p,[1,-r-.6]),1.2,1.2,{sw:0});
    return {face:add(p,[-.5,.8])}},
  mask(k,p,r,o){k.ball("tunic",p,r,r*1.05,{sw:1.2});k.poly("mask",[add(p,[-1,-r]),add(p,[r,-r*.55]),add(p,[r+.4,r*.35]),add(p,[r*.3,r]),add(p,[-1,r*.7])],{sw:0});
    if(o.hat){k.limb("ink",[add(p,[-r-3,-r+1]),add(p,[r+4,-r+1])],1.2,1.2);k.poly("tunic",[add(p,[-r+.5,-r]),add(p,[-r,-r-13]),add(p,[r,-r-13]),add(p,[r-.5,-r])],{sw:1.6});
      k.limb("shield",[add(p,[-r+1,-r-2.4]),add(p,[r-1,-r-2.4])],.9,.9,{sw:0})}
    return {face:add(p,[-1,0])}},
  stump(k,p,r){k.poly("wood",[add(p,[-r,r+1]),add(p,[-r-1,-r*.3]),add(p,[-r+1,-r-2]),add(p,[-1,-r+1]),add(p,[1,-r-3]),add(p,[r*.6,-r+1]),add(p,[r+1,-r-1]),add(p,[r+1.4,r*.4]),add(p,[r*.3,r+2])],{sw:1.5});
    return {face:add(p,[-.5,.6])}},
  soot(k,p,r){k.ball("wrap",p,r,r*1.05,{sw:1.2});k.poly("tunic",[add(p,[-r-.5,-r*.35]),add(p,[-r*.4,-r-1.6]),add(p,[r*.7,-r-1]),add(p,[r+.6,-r*.3])],{sw:1});return {face:add(p,[-.5,0])}},
  starhat(k,p,r){k.ball("skin",p,r,r*1.05,{sw:1.2});
    k.poly("cloak",[add(p,[-r-4,-r*.4]),add(p,[r+4,-r*.4]),add(p,[r*.6,-r-2]),add(p,[0,-r-12]),add(p,[-6,-r-18]),add(p,[-r*.8,-r-2])],{sw:1.6});
    const s=add(p,[0,-r-6]);k.limb("glass",[add(s,[-2,0]),add(s,[2,0])],.7,.7,{sw:0,line:false});k.limb("glass",[add(s,[0,-2]),add(s,[0,2])],.7,.7,{sw:0,line:false});
    return {face:add(p,[-.5,.8])}},
  souwester(k,p,r){k.ball("skin",p,r,r*1.05,{sw:1.2});
    k.poly("tunic",[add(p,[-r-4,1]),add(p,[-r,-r*.6]),add(p,[-r*.5,-r-2.4]),add(p,[r*.6,-r-2]),add(p,[r+1,-r*.5]),add(p,[r+3.5,-r*.25]),add(p,[-r,-r*.2])],{sw:1.4});
    return {face:add(p,[-.5,.6])}},
  lamp(k,p,r){k.ball("glass",p,r,r*1.1,{sw:1.4});return {face:add(p,[-.5,0])}}
};
const MAT_=name=>S.MAT[name];

/* ------------------------------------------------------------------ the humanoid */
/* A spec says how big, how built and what it wears and carries. Hands are [x, y, angle] from the
   shoulder, at rest, at the top of the wind-up and at the end of the blow. */
function humanoid(o,f){
  const H=o.h,w=o.w,{a,u,c}=f;
  const build=o.build||"stand";
  /* how the body moves in this frame */
  let dip=0,lean=0,headBack=0,step=0,lift=0,rot=0,lunge=0,tuck=0,fwd=0,bob=0;
  const R=o.rest,U=o.up,X=o.out;
  let hand=R.slice(),open=0,len=o.hookRest;
  if(a==="rest"){bob=Math.sin(c*TAU)*.7;open=.5}
  if(a==="walk"){step=c;bob=-Math.abs(Math.sin(c*TAU))*1.3;hand=add3(R,[Math.sin(c*TAU)*1.4,0,Math.sin(c*TAU)*.06]);open=.4}
  if(a==="windup"){const e=ease(u);hand=lv(R,U,e);lean=-3*e;dip=1.6*e;open=lerp(.5,1,e);len=o.hookRest===undefined?undefined:lerp(12,7,e)}
  if(a==="strike"){const e=[.7,1.05,1,1][f.i];hand=lv(U,X,e);lean=4.5*Math.min(1,e);dip=2;lunge=4;open=1-Math.min(1,e);len=o.hookRest===undefined?undefined:[24,34,34,30][f.i]}
  if(a==="recover"){hand=lv(X,R,u);lean=lerp(4,0,u);dip=lerp(2,0,u);lunge=lerp(4,0,u);open=u*.5;len=o.hookRest===undefined?undefined:lerp(28,12,u)}
  if(a==="stagger"){const e=[1,.8,.55,.3][f.i];lean=-5*e;headBack=2.5*e;dip=2*e;hand=add3(R,[-5*e,-6*e,-.7*e]);open=e}
  if(a==="die"){const e=u;dip=Math.min(1,e*2.2)*H*.2;rot=-Math.pow(Math.max(0,e-.2)/.8,1.4)*Math.PI/2*(o.fallDir||1);lean=-4*Math.min(1,e*2);headBack=2*e;
    hand=add3(R,[-4*e,8*e,.9*e]);open=1}
  if(a==="launch"){rot=-.5-u*1.9;tuck=1;hand=add3(R,[-4,-7,-.9]);open=1}

  const floats=build==="float";
  const hipY=-H*({robe:.34,bent:.34,roots:.34,round:.28,reverse:.4,tall:.42}[build]||.4)+dip;
  const shY=-H*(o.shoulder||.7)+dip*1.5+bob+(build==="bent"?H*.05:0);
  const hunch=(o.hunch||0);
  const hip=[0,hipY],sh=[lean+hunch,shY];
  const r=o.headR||Math.max(4,Math.round(H*.105));
  const head=[sh[0]+(o.neck===undefined?1.5:o.neck)+lean*.3-headBack,shY-r-1.2+(o.headDrop||0)+Math.abs(headBack)*.4];

  /* feet */
  const stride=o.stride===undefined?w*.75:o.stride,spread=o.spread===undefined?w*.55:o.spread;
  const foot=side=>{
    const ph=step*TAU+(side>0?0:Math.PI);
    let x=side*spread+(a==="walk"?Math.cos(ph)*stride*.8:0)+(side>0?lunge:0),y=a==="walk"?-Math.max(0,-Math.sin(ph))*3:0;
    if(tuck){x=side*3-3;y=-H*.16-side*2}
    return [x,y];
  };

  const make=T=>{
    const k=kit(T);
    const J={H,w,sh,hip,head,r,f,hand:[sh[0]+hand[0],sh[1]+hand[1]],ang:hand[2]};
    const armW=o.armW||1.9,legW=o.legW||2.3;
    const elbow=(s,h,bend)=>{const m=lv(s,h,.5),dx=h[0]-s[0],dy=h[1]-s[1],l=Math.hypot(dx,dy)||1,want=o.reach||H*.3;
      const q=Math.sqrt(Math.max(0,want*want/4-l*l/4))*(bend||1);return [m[0]-dy/l*q*(dx>=0?-1:1),m[1]+Math.abs(dx)/l*q]};
    const arm=(s,h,m,base)=>{const e=elbow(s,h);k.limb(m,[s,e],armW*1.15,armW,{base});k.limb(o.sleeve||m,[e,h],armW,armW*.8,{base,sw:1.2})};
    const leg=(side,base)=>{
      const F=foot(side),A=[hip[0]+side*w*.3,hip[1]];
      const rev=build==="reverse";
      const K=[lv(A,F,.5)[0]+(rev?-4:2.2)+(tuck?5:0)+(build==="bent"?-side*w*.35:0),lv(A,F,.5)[1]-(tuck?2:0)];
      const m=o.legM||"pants";
      if(rev){const An=[F[0]+2,F[1]-H*.14];k.limb(m,[A,K,An,F],legW*1.2,legW*.7,{base});k.limb(m,[F,add(F,[5,0])],1.2,.8,{base});return}
      if(build==="roots"){k.rib("wood",[A,K,add(F,[0,-1])],legW*2.6,legW*1.4,{base});for(const [dx,dy] of [[6,0],[-4,0],[3,-3]])k.rib("wood",[add(F,[0,-3]),add(F,[dx*.5,-1]),add(F,[dx,dy*.3])],2,.5,{base,sw:.6});return}
      k.limb(m,[A,K,add(F,[0,-2])],legW*1.15,legW*.85,{base,sw:1.1});
      k.poly(o.bootM||"boot",[add(F,[-2.6,-3.4]),add(F,[1.4,-3.4]),add(F,[2,-2]),add(F,[4.6,-1.4]),add(F,[5,.6]),add(F,[-2.8,.6])],{base});
    };
    if(o.back)o.back(k,J);
    /* the far arm, and the far leg */
    if(!o.noFarArm){
      const fs=[sh[0]-w*.55,sh[1]+2];
      let fh=o.twoHand?polar(J.hand,J.ang,-7):[fs[0]+(o.farHand?o.farHand[0]:-2)+(a==="walk"?-Math.sin(c*TAU)*2:0)-(a==="strike"?4:0),fs[1]+(o.farHand?o.farHand[1]:H*.24)-(a==="stagger"?5:0)];
      arm(fs,fh,o.armM||o.bodyM||"cloak",1);
    }
    const hidden=build==="robe"||floats||o.noLegs;
    if(!hidden){leg(-1,1);leg(1,2)}
    /* the trunk */
    const m=o.bodyM||"cloak";
    if(o.body)o.body(k,J);
    else if(build==="robe"){
      const sway=a==="walk"?Math.sin(c*TAU)*2:a==="rest"?Math.sin(c*TAU):0,hw=o.hem||w*1.25,y=-1+(tuck?-6:0);
      const hem=[];for(let i=0;i<=6;i++){const x=hw-i*hw/3;hem.push([x+(i%2?-sway:sway*.4)-lunge*.2,y-(i%2?3:0)])}
      k.poly(m,[[sh[0]-w*.8,sh[1]],[sh[0],sh[1]-2.5],[sh[0]+w*.8,sh[1]],[sh[0]+w*.85,lerp(sh[1],0,.45)],...hem,[sh[0]-w*.95,lerp(sh[1],0,.45)]],{sw:1.8});
      for(const x of [-.45,.2,.7])k.b.mline(-1,[[sh[0]+x*w*.6,sh[1]+7],[x*hw*.7+sway*.5,y-4]],.6);
      if(!o.noFeet){k.ball("boot",[spread,-1],3,1.6);k.ball("boot",[-spread,-1],2.6,1.5)}
    }else if(build==="float"){
      const sway=Math.sin(c*TAU)*2;
      k.poly(m,[[sh[0]-w*.8,sh[1]],[sh[0],sh[1]-2.5],[sh[0]+w*.8,sh[1]],[w*.7,hipY],[2+sway,-6],[-3+sway*1.6,-1],[-4+sway,-8],[-w*.9,hipY+2]],{sw:1.8});
      k.limb("glass",[[sh[0]-w*.7,sh[1]+H*.18],[sh[0]+w*.7,sh[1]+H*.2]],.9,.9,{sw:0});
    }else if(build==="round"){
      const cy=lerp(sh[1],hipY,.58),ry=(hipY-sh[1])*.72+2+(a==="rest"?bob*.5:0);
      k.ball(m,[lerp(sh[0],0,.5),cy],w*1.12,ry,{sw:3});
      k.ball(m,[sh[0],sh[1]+3],w*.75,5,{sw:2});
    }else{
      const hipW=o.hipW||w*.62;
      k.poly(m,[[sh[0]-w,sh[1]+1],[sh[0]-w*.45,sh[1]-2.4],[sh[0]+w*.5,sh[1]-2.4],[sh[0]+w,sh[1]+1],[hip[0]+hipW,hip[1]+2.6],[hip[0]-hipW,hip[1]+2.6]],{sw:Math.max(1.4,w*.22)});
      if(o.belt!==false){k.limb("boot",[[-hipW,hipY-.6],[hipW,hipY-.6]],1.3,1.3,{sw:0});k.ball("shield",[1,hipY-.6],1.3,1.3,{sw:0})}
    }
    if(o.front)o.front(k,J);
    /* the head */
    const hs=HEADS[o.head||"bare"](k,head,r,o.headO||{});
    if(o.hat)o.hat(k,J);
    /* the near arm and what it holds */
    const ns=[sh[0]+w*.45,sh[1]+2];
    let nh=J.hand;
    const wep=o.weapon||"paw",opts=Object.assign({},o.weaponO||{},{open,len,frame:f.i});
    let mark;
    if(wep==="shield"){
      arm(ns,nh,o.armM||m,2);
      const x=nh[0]+2,top=-H*.86+dip+(a==="windup"?-2*u:0),tall=H*.8;
      const tilt=a==="stagger"?-5*(1-u):a==="die"?-6*u:0;
      k.poly("metal",[[x-4+tilt,top+2],[x+tilt,top-1],[x+6+tilt,top+2],[x+6,top+tall-6],[x+1,top+tall],[x-4,top+tall-5]],{sw:2.4});
      k.limb("shield",[[x+1+tilt,top+3],[x+1,top+tall-7]],.8,.8,{sw:0});
      k.ball("cloak",[x+1+tilt*.5,top+tall*.4],3,4,{sw:0});k.ball("shield",[x+1+tilt*.5,top+tall*.4],1.2,1.2,{sw:0});
      mark=[x+6,top+3];
    }else{
      /* a hand of its own lies over its arm; anything held lies under the hand that holds it */
      if(["fist","claw","bandage","paw"].includes(wep)){arm(ns,nh,o.armM||m,2);mark=WEAPONS[wep](k,nh,J.ang,opts)}
      else{mark=WEAPONS[wep](k,nh,J.ang,opts);arm(ns,nh,o.armM||m,2);k.ball(o.handM||"skin",nh,1.9,1.9,{sw:0})}
    }
    if(o.shoulders)o.shoulders(k,J);
    if(o.over)o.over(k,J);
    return {parts:k.b.parts,mark,face:hs.face,dark:hs.dark,hand:nh,J};
  };
  /* rotate about the feet (or the middle, in the air), then set the lowest point on the ground */
  const air=a==="launch",pv=air?[0,-H*.5]:[-w*.6,0];
  const cr=Math.cos(rot),sr=Math.sin(rot);
  let shift=[0,floats&&a!=="die"?-4+Math.sin(c*TAU)*1.6:0];
  const spin=p=>{const dx=p[0]-pv[0],dy=p[1]-pv[1];return [pv[0]+dx*cr-dy*sr,pv[1]+dx*sr+dy*cr]};
  return finish(make,spin,shift,a==="die"&&rot!==0,o);
}
const add3=(a,b)=>[a[0]+b[0],a[1]+b[1],a[2]+b[2]];

/* builds once to find the lowest point when the figure is falling, then builds it where it belongs */
function finish(make,spin,shift,ground,o){
  let lift=0;
  if(ground){
    let low=-1e9;
    make(p=>{const q=spin(p);if(q[1]>low)low=q[1];return q});
    lift=-Math.min(low,14)-1;
    if(low<0)lift=0;
  }
  const T=p=>{const q=spin(p);return [q[0]+shift[0],q[1]+shift[1]+lift]};
  const m=make(T);
  m.T=T;
  return m;
}

/* ------------------------------------------------------------------ one frame */
function frame(spec,f,light){
  const R=ramp(spec.world);
  const m=spec.make?spec.make(f):humanoid(spec,f);
  const eye=m.T(add(m.face||[0,-spec.h*.8],[2,0]));
  const sp=renderParts({parts:m.parts,eyeShapes:[],eyeZ:m.parts.length,eye},pix,{light,real:{}});
  const col=Uint32Array.from(sp.col),W=sp.W,Ht=sp.H;
  recolor(col,R);
  const c={ink:rgba(R(.04)),glow:rgba(R(.98)),mid:rgba(R(.5))};
  const put=(p,color)=>{const i=Math.floor(p[0]+SPAN.ox),j=Math.floor(p[1]+SPAN.oy);if(i>=0&&j>=0&&i<W&&j<Ht)col[j*W+i]=color};
  const set=(at,dx,dy,color)=>put(m.T([Math.round(at[0])+dx+.5,Math.round(at[1])+dy+.5]),color);
  if(m.face&&spec.face!=="none"){
    const faceName=spec.face||spec.world;
    const colors=m.dark?{ink:c.glow,glow:c.glow,mid:c.mid}:c;
    const fa=add(m.face,[-1,0]);
    (FACES[faceName]||FACES.eyes)((dx,dy,color)=>set(fa,dx,dy,color),colors);
  }
  if(spec.pixels)spec.pixels((at,dx,dy,color)=>set(at,dx,dy,color),c,m,f);
  return {col,W,H:Ht,eye,mark:m.T(m.mark||[0,-spec.h*.6])};
}

/* ------------------------------------------------------------------ the foes */
const DESIGNS=require("./foe-designs")({S,kit,finish,HEADS,WEAPONS,FACES,lerp,lv,add,polar,ease,TAU});

const only=process.argv.slice(2);
for(const [id,spec] of Object.entries(DESIGNS)){
  if(only.length&&!only.includes(id))continue;
  const name="foe_"+id;
  delete atlas.clips[name];
  bakeFrames(name,PLAN.length,(t,light)=>frame(spec,PLAN[t],light),{more:{anim:ANIM},below:spec.below});
}
saveAtlas();
