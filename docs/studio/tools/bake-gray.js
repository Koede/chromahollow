// Bakes Gray Hollow: node bake-gray.js            (everything)
//                     node bake-gray.js sable stage   (only those parts: iris, sable, husk, keeper, fx, stage)
// Iris, Sable, the husks, the bell keeper (once as it comes, once with its bell split), the hit
// effects and the stage itself, drawn by the art guide's own renderer from the picks in
// ../build.json and the layout in godot/level.json.
// One frame per game tick (60 a second), so the game shows exactly what the guide shows.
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
/* kneeling to the axe, lifting it, slinging it on her back */
  const bare=Object.assign({},iris,{noAxe:true});
  const kneel=Z({c:.98,lean:.72,fa:.95,fe:.1,w:.5,head:.32}),lift=Z({hold:"axe",fa:2.5,fe:.6,ba:2.2,be:.6,w:3.3,lean:-.08,c:.2}),look_=Z({hold:"axe",fa:1.5,fe:.5,ba:1.2,be:.5,w:2.4,head:.25,c:.2});
  bake("iris_lift",iris,[[14,look_],[26,look_],[12,lift],[14,Z(H[0][1])],[10,IDLE0]],Object.assign({},kneel,{hold:"axe"}));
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
    ringFill(fb,0,0,Math.max(0,r-9),Math.max(0,r-2.2),pale,fade*.3);
    ringFill(fb,0,0,Math.max(0,r-2.2),r,colors.bone,fade);
    frames.push(fb.d);
  }
  pack_("fx_toll",frames,128,128,64,64,{});
}

/* ---------- the backdrop, in layers that slide at different speeds ---------- */
/* The picked palette is hard black and white, so depth is carried by haze: the farther a layer,
   the more it fades toward the moonlit mist, and the play layer in front stays ink black. */
const VIEW_W=320,VIEW_H=180,TRAVEL=level.width-VIEW_W;
function saveLayer(name,fb,slide){repaint(fb.d,fb.w,colors);writePNG(name+".png",fb.w,fb.h,fb.d);stage[name]={file:name+".png",w:fb.w,h:fb.h,slide}}
const G=level.ground;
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
  for(let i=0;i<9;i++){const x=6+i*52+hash(i,3)*14,hh=13+(i*7)%9;house(at(1.5,x),{x:0,base:74,w:15+(i%3)*3,h:hh,roof:9+(i%3)*2,lit:i===2||i===5?[0]:[],windows:[[.4,.3]]})}
  house(at(1.7,462),{x:0,base:74,w:20,h:24,roof:13,chimney:.7,lit:[],windows:[[.3,.2],[.3,.6]]});
  for(let i=0;i<11;i++){const x=520+i*37+hash(i,9)*18,len=16+hash(i,10)*16;P.cap([x,G],[x+1,G-len],1.8,1.2,C.d2);tree(P,x+1,G-len,(hash(i,11)-.5)*.5,len*.6,1.2,3,C.d2,i*7+3)}
  /* a broken arcade where the ruins begin, and the wall of the guardian's court */
  for(let i=0;i<7;i++){const x=900+i*46,h=62+hash(i,13)*26,gone=i===2||i===5;column(P,x,G,10,gone?h*.5:h,gone);if(!gone&&i<6&&i!==1&&i!==4)P.poly(pointedArch(x+10,G-h-2,36,30).concat([[x+50,G-h-12],[x+6,G-h-12]]),C.m2)}
  /* this wall stands behind the bell keeper, so it is kept pale: the keeper is pure ink */
  const WALL_FAR=gray(.33);
  P.rect(1230,G-96,170,96,WALL_FAR);
  for(let i=0;i<3;i++)P.poly(pointedArch(1246+i*52,G-74,30,74),"#000001");
  P.poly([[1230,G-96],[1238,G-108],[1250,G-98],[1262,G-112],[1280,G-99],[1300,G-116],[1322,G-100],[1346,G-110],[1362,G-97],[1384,G-106],[1400,G-96]],WALL_FAR);
  for(let y=G-84;y<G;y+=12)P.line(1230,y,1399,y,gray(.27));
  for(let i=0;i<fb.d.length;i++)if((fb.d[i]&0xffffff)===0x010000)fb.d[i]=0; /* the arches are holes */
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
  for(const [x,len,seed] of [[556,22,3],[660,24,4],[772,30,9],[858,22,13],[1010,28,21],[1396,26,25],[2420,18,33]]){P.cap([x,G],[x+2,G-len],2.4,1.6,C.d2);tree(P,x+2,G-len,.12*(seed%3-1),len*.55,1.5,3,C.d2,seed,C.m2)}
  /* what a village leaves in its fields: a well, a cart with one wheel, a hay rack, marker posts */
  {
    const wx=700;P.rect(wx,G-9,18,9,STONE);P.line(wx,G-9,wx+17,G-9,RIM);for(let y=G-6;y<G;y+=3)P.line(wx,y,wx+17,y,JOINT);
    P.rect(wx+1,G-26,2,17,BEAM);P.rect(wx+15,G-26,2,17,BEAM);P.poly([[wx-3,G-25],[wx+9,G-32],[wx+21,G-25]],ROOF);P.line(wx+9,G-32,wx+21,G-25,RIM);P.line(wx+9,G-25,wx+9,G-13,gray(.5));
    const cx=806;P.poly([[cx,G-9],[cx+26,G-11],[cx+28,G-6],[cx+2,G-4]],SHADE);P.line(cx,G-9,cx+26,G-11,RIM);P.cap([cx+26,G-10],[cx+40,G-17],.8,.6,BEAM);
    P.oval(cx+8,G-4,5,5,BEAM);P.oval(cx+8,G-4,2.6,2.6,SHADE);
    const hx=920;for(const px of [hx,hx+22]){P.cap([px,G],[px+2,G-22],1,.8,BEAM)}P.line(hx+1,G-18,hx+23,G-18,BEAM);P.line(hx+1,G-10,hx+23,G-10,BEAM);
    for(let i=0;i<7;i++)P.line(hx+3+i*3,G-18,hx+2+i*3+hash(i,7)*2,G-11-hash(i,8)*3,gray(.34));
    for(const [px,h] of [[962,12],[1612,14],[1806,11]]){P.rect(px,G-h,2,h,SHADE);P.line(px,G-h,px+1,G-h,RIM)}
  }
  rubble(P,830,G+1,22,C.m1,C.h1,19);
  const [y0,y1]=level.yard;
  for(let x=y0;x<=y1;x+=14){const h=15+hash(x,60)*5;P.rect(x,G-h,2.4,h,C.m2);P.line(x,G-h,x+2,G-h,C.h1);if(x+14<=y1){P.line(x+2,G-h*.75,x+14,G-h*.72,C.m1);P.line(x+2,G-h*.4,x+14,G-h*.42,C.m1)}}
  for(const [x,w,h,broken] of [[1420,11,58,1],[1548,12,74,0],[1700,11,66,1],[1790,12,46,1],[1960,13,80,0],[1988,12,40,1]])column(P,x,G,w,h,broken,[STONE,SHADE,LIT]);
  rubble(P,1556,G+1,26,C.m1,C.h1,31);rubble(P,1766,G+1,30,C.m1,C.h1,37);rubble(P,1950,G+1,18,C.m1,C.h1,41);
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
    P.rect(p0,G,p1-p0,deep,"#020203");
    P.rect(p0-1,G,3,deep,BEAM);P.rect(p1-2,G,3,deep,BEAM);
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
