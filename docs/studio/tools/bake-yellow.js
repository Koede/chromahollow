// Paints the Golden Sanctum from godot/yellow.json: node bake-yellow.js
// A tower of arcaded halls, one above the next, in a ramp of yellows from near-black umber to pale
// cream (bake-lib's yellowen), under a great lens in the sky. Dead halls are painted in the lower half
// of the ramp and lit halls in the upper half, each hall twice, and the game lays the lit picture over
// the dead one as that hall's own lamps light (see _paint_tower in main.gd). Nothing here flashes, and
// nothing is a glow: light is a dithered pattern, as the light system's beams are.
//   sky   one tall gradient, bright at the top of the tower and dark at its foot, with the great lens
//   far   spires and a distant arcade, in haze
//   mid   machinery: gears, pipes, hanging cages (what the arches show)
//   tiers each hall's arcade, dead and lit: the picture is painted from the level's own floors, so it
//         stands where the collisions are
//   mass  the tile the stone under every floor is drawn from, dead and lit
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,sel,colors,atlas,gray,hazed,writePNG,root,yellowen}=B;
const {makeFB,painter,repaint,hash,fill,poly,oval,pack,mix,clamp}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/yellow.json"),"utf8"));
/* What the game shows is 384 by 216 (main.gd VIEW), drawn on art made for 320 by 180, so the camera rests 36 px above the art's top
   (REST_Y) and climbs from there to the level's top. */
const VIEW_W=384,VIEW_H=216,REST_Y=180-VIEW_H,W=level.width,G=level.ground,TOP=level.top;
const TRAVEL=W-VIEW_W,RISE=REST_Y-TOP;   // how far the camera slides across and climbs
const stage={};
const save=(name,fb,more)=>{repaint(fb.d,fb.w,colors);yellowen(fb.d);writePNG("yellow_"+name+".png",fb.w,fb.h,fb.d);stage[name]=Object.assign({file:"yellow_"+name+".png",w:fb.w,h:fb.h},more)};
const clear=(fb,pts)=>fill(fb,poly(pts),0);   // cut a shape out of a picture: what is behind it shows

/* ---------- shapes shared by every layer ---------- */
/* A pointed arch, bottom y yb, from x to x+w, its point at yt: two arcs of radius w, each centred on the other side */
function archPts(x,yb,w,yt){
  const ys=yt+w*Math.sin(Math.PI/3),pts=[[x,yb],[x,ys]];
  for(let a=180;a>=120;a-=6)pts.push([x+w+w*Math.cos(a*Math.PI/180),ys-w*Math.sin(a*Math.PI/180)]);
  for(let a=60;a>=0;a-=6)pts.push([x+w*Math.cos(a*Math.PI/180),ys-w*Math.sin(a*Math.PI/180)]);
  pts.push([x+w,ys],[x+w,yb]);
  return pts;
}
/* a toothed wheel with a hollow in it, a hub and spokes */
function gear(P,cx,cy,r,teeth,tone,void_,spokes){
  const pts=[];
  for(let i=0;i<teeth*4;i++){const a=i/(teeth*4)*Math.PI*2,k=(i%4<2)?r:r*.88;pts.push([cx+Math.cos(a)*k,cy+Math.sin(a)*k])}
  P.poly(pts,tone);
  P.oval(cx,cy,r*.68,r*.68,void_);
  for(let i=0;i<spokes;i++){const a=i/spokes*Math.PI*2+.3;P.cap([cx,cy],[cx+Math.cos(a)*r*.7,cy+Math.sin(a)*r*.7],r*.06,r*.05,tone)}
  P.oval(cx,cy,r*.2,r*.2,tone);P.oval(cx,cy,r*.09,r*.09,void_);
}
/* a lens set in rings: the world's own sign */
function lensRings(P,cx,cy,r,tones,spokes){
  tones.forEach((t,k)=>{const rr=r*(1-k/tones.length*.9);P.oval(cx,cy,rr,rr,t)});
  for(let i=0;i<spokes;i++){const a=i/spokes*Math.PI*2;P.line(cx+Math.cos(a)*r*.18,cy+Math.sin(a)*r*.18,cx+Math.cos(a)*r*.96,cy+Math.sin(a)*r*.96,tones[0])}
}

/* ---------- the sky: bright at the top of the tower, dark at its foot, with the great lens ---------- */
{
  const slide=.015,H=Math.ceil(VIEW_H+RISE*.5),w=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,w,H,1),P=painter(fb);
  P.grad(0,H,[.97,.9,.8,.68,.55,.43,.33,.25].map(gray));
  /* the great lens, low in the sky at the foot of the tower and high in it at the top */
  for(const [cx,cy,r] of [[250,H-90,46],[96,70,30]]){
    for(const [k,t] of [[2.6,.05],[1.9,.07],[1.45,.1],[1.15,.14]])P.light(oval([cx,cy],r*k,r*k),"#ffffff",t);
    lensRings(P,cx,cy,r,[gray(.5),gray(.78),gray(.62),gray(.92),gray(.7),gray(1)],16);
  }
  /* bands of high cloud, dithered rather than blurred */
  for(let i=0;i<10;i++){const x=hash(i,3)*w,y=hash(i,4)*H,wd=60+hash(i,5)*120;P.dith(oval([x,y],wd,2+hash(i,6)*4),gray(.7),.18)}
  save("sky",fb,{slide,tall:H});
}

/* ---------- far: spires and an arcade, hardly more than shapes in the haze ---------- */
{
  const slide=.22,vslide=.12,ext=Math.ceil(RISE*vslide),w=VIEW_W+Math.ceil(TRAVEL*slide)+2,H=VIEW_H+ext,fb=makeFB(0,0,w,H,1),P=painter(fb);
  const tone=gray(.34),dark=gray(.2),base=H-6;
  for(let x=-20,i=0;x<w;i++){
    const wd=14+hash(i,1)*16,h=70+hash(i,2)*(H-90);
    P.rect(x,base-h,wd,h+8,tone);P.rect(x-3,base-h,wd+6,4,dark);
    P.poly([[x,base-h],[x+wd/2,base-h-wd*1.1],[x+wd,base-h]],tone);       // a spire
    P.oval(x+wd/2,base-h*.62,wd*.3,wd*.3,dark);                            // and its lens
    x+=wd+14+hash(i,3)*50;
  }
  /* an arcade along the foot of them */
  for(let x=0;x<w;x+=34){P.rect(x,base-26,34,34,tone);clear(fb,archPts(x+6,base+8,22,base-22))}
  P.rect(0,base-30,w,5,dark);
  hazed(fb,.42,gray(.5));
  save("far",fb,{slide,vslide,ext});
}

/* ---------- mid: the works behind the arches ---------- */
{
  const slide=.5,vslide=.3,ext=Math.ceil(RISE*vslide),w=VIEW_W+Math.ceil(TRAVEL*slide)+2,H=VIEW_H+ext,fb=makeFB(0,0,w,H,1),P=painter(fb);
  const tone=gray(.27),void_=gray(.12),pale=gray(.36);
  /* upright pipes with flanges, and the catwalks laid across them */
  for(let x=20,i=0;x<w;i++){
    P.rect(x,0,5,H,tone);P.line(x+4,0,x+4,H,pale);
    for(let y=14+hash(i,1)*30;y<H;y+=44+hash(i,2)*30){P.rect(x-2,y,9,5,void_);P.line(x-2,y,x+6,y,pale)}
    x+=60+hash(i,3)*150;
  }
  for(let y=40,j=0;y<H;y+=70+hash(j++,4)*40){
    const x0=hash(j,5)*w*.9,l=100+hash(j,6)*260;
    P.rect(x0,y,l,3,tone);P.line(x0,y,x0+l,y,pale);
    for(let x=x0+6;x<x0+l;x+=14)P.line(x,y+3,x+4,y+9,void_);
  }
  /* great wheels, half hidden */
  for(let i=0;i<22;i++){
    const r=34+hash(i,11)*52,cx=hash(i,12)*w,cy=hash(i,13)*H;
    gear(P,cx,cy,r,10+Math.floor(hash(i,14)*8),i%3?tone:gray(.31),void_,5+Math.floor(hash(i,15)*4));
  }
  /* cages hung from chains, each with a lamp that was never lit */
  for(let i=0;i<14;i++){
    const x=hash(i,21)*w,y=20+hash(i,22)*(H-80),ln=20+hash(i,23)*50;
    P.line(x,y-ln,x,y,pale);
    P.rect(x-6,y,12,16,tone);P.rect(x-4,y+3,8,10,void_);P.rect(x-7,y-2,14,3,pale);
  }
  hazed(fb,.18,gray(.45));
  save("mid",fb,{slide,vslide,ext});
}

/* ---------- the halls: one arcaded gallery over each floor, dead and lit ---------- */
/* A hall's floor is where the level has one: the ground for the Forecourt, and for each long plateau its top. */
const floors=level.solids.filter(s=>s[2]>=1000).sort((a,b)=>a[0]-b[0]);
const halls=[{x0:0,x1:floors[0][0],F:G,name:"forecourt"}];
floors.forEach((s,i)=>halls.push({x0:s[0],x1:s[0]+s[2],F:s[1],name:["reflectory","works","lenswalk"][i]||"hall"+i}));
const WALL=212,PITCH=104,PIER=30,BAY=PITCH-PIER;
const TONES={
  dead:{wall:.2,course:.15,pier:.31,pierL:.44,pierD:.14,cornice:.34,corniceL:.5,glass:.3,glassHi:.4,mull:.11,pipe:.3,pipeL:.42,rim:.4},
  lit:{wall:.5,course:.4,pier:.66,pierL:.9,pierD:.36,cornice:.7,corniceL:.96,glass:.9,glassHi:1,mull:.32,pipe:.62,pipeL:.9,rim:.96}
};
function hall(h,lit){
  const T=TONES[lit?"lit":"dead"],g=gray,w=h.x1-h.x0,F=h.F,top=F-WALL-4,fb=makeFB(h.x0,top,w,WALL+8,1),P=painter(fb);
  const lens=h.name==="lenswalk",wallTop=lens?F-96:F-WALL;      // the roof deck has only a parapet: the rest is sky
  /* the wall, with its courses */
  P.rect(h.x0,wallTop,w,F-wallTop,g(T.wall));
  for(let y=wallTop+8,r=0;y<F;y+=12,r++){
    P.line(h.x0,y,h.x1-1,y,g(T.course));
    for(let x=h.x0+(r%2)*13;x<h.x1;x+=26)P.line(x,y,x,y+11,g(T.course));
  }
  /* bays: an arch cut through the wall (the works show behind it), or a lens-window of glass */
  const bays=Math.floor(w/PITCH);
  for(let i=0;i<bays;i++){
    const bx=h.x0+i*PITCH+PIER/2+(w-bays*PITCH)/2,yb=F-34,yt=lens?F-92:F-WALL+30;
    if(lens)continue;
    const pts=archPts(bx,yb,BAY,yt),glazed=hash(i+Math.round(h.x0),7)>.62;
    if(glazed){
      P.poly(pts,g(T.glass));
      /* a bar of paler glass up the middle, panes, and a rose of rings in the point */
      const cx=bx+BAY/2,ys=yt+BAY*Math.sin(Math.PI/3);
      P.rect(cx-6,yt+8,12,yb-yt-8,g(T.glassHi));
      for(let y=yt+34;y<yb;y+=26)P.line(bx,y,bx+BAY,y,g(T.mull));
      P.line(cx,yt+4,cx,yb,g(T.mull));
      P.oval(cx,ys-8,12,12,g(T.mull));P.oval(cx,ys-8,9,9,g(T.glassHi));P.oval(cx,ys-8,4,4,g(T.mull));
      if(lit)for(const [dx,k] of [[-10,.07],[10,.07]])P.dith(oval([cx+dx,ys+30],BAY*.8,70),g(1),k);
    }else clear(fb,pts);
    /* the arch's own lip */
    for(let k=1;k<pts.length-2;k++)P.line(pts[k][0],pts[k][1],pts[k+1][0],pts[k+1][1],g(T.rim));
  }
  /* piers between them, with a capital and a foot */
  for(let i=0;i<=bays;i++){
    const px=h.x0+i*PITCH+(w-bays*PITCH)/2-PIER/2;
    if(px+PIER<h.x0||px>h.x1)continue;
    P.rect(px,wallTop+4,PIER,F-wallTop-4,g(T.pier));
    P.rect(px,wallTop+4,3,F-wallTop-4,g(T.pierL));P.rect(px+PIER-5,wallTop+4,5,F-wallTop-4,g(T.pierD));
    P.rect(px-3,wallTop+4,PIER+6,7,g(T.pier));P.line(px-3,wallTop+4,px+PIER+2,wallTop+4,g(T.pierL));
    P.rect(px-3,F-9,PIER+6,9,g(T.pier));P.line(px-3,F-9,px+PIER+2,F-9,g(T.pierL));
  }
  /* the cornice with its teeth */
  P.rect(h.x0,wallTop-3,w,7,g(T.cornice));P.line(h.x0,wallTop-3,h.x1-1,wallTop-3,g(T.corniceL));
  for(let x=h.x0+2;x<h.x1;x+=8)P.rect(x,wallTop+4,4,3,g(T.cornice));
  /* a dado of panels along the foot, and a brass pipe with flanges and a dial */
  P.rect(h.x0,F-34,w,34,g(T.pier));P.line(h.x0,F-34,h.x1-1,F-34,g(T.pierL));
  for(let x=h.x0+6;x<h.x1-20;x+=36){P.line(x,F-28,x+24,F-28,g(T.course));P.line(x,F-10,x+24,F-10,g(T.course));P.line(x,F-28,x,F-10,g(T.course));P.line(x+24,F-28,x+24,F-10,g(T.course))}
  P.rect(h.x0,F-42,w,4,g(T.pipe));P.line(h.x0,F-42,h.x1-1,F-42,g(T.pipeL));
  for(let x=h.x0+40;x<h.x1;x+=140+Math.floor(hash(x,9)*60)){P.rect(x,F-45,6,10,g(T.pipe));P.line(x,F-45,x+5,F-45,g(T.pipeL))}
  for(let x=h.x0+220;x<h.x1;x+=420){P.oval(x,F-52,6,6,g(T.pipe));P.oval(x,F-52,4,4,g(lit?.96:.24));P.line(x,F-52,x+2,F-55,g(T.mull))}
  if(lens){
    /* the roof deck: a balustrade of small lenses against the sky, and a spire with a ring on it now and then */
    P.rect(h.x0,F-98,w,6,g(T.cornice));P.line(h.x0,F-98,h.x1-1,F-98,g(T.corniceL));
    for(let x=h.x0+10;x<h.x1;x+=22){P.rect(x,F-92,10,58,g(T.pier));P.oval(x+5,F-70,3.5,3.5,g(T.glass))}
    for(let x=h.x0+260,i=0;x<h.x1-120;i++){
      if(x>4170&&x<4750){x=4750;continue}                                  // the Keeper's roof: nothing stands in front of the fight
      const hh=110+hash(i,3)*70;
      P.rect(x,F-98-hh,18,hh+4,g(T.pier));P.rect(x-4,F-98-hh,26,5,g(T.cornice));
      P.poly([[x,F-98-hh],[x+9,F-98-hh-26],[x+18,F-98-hh]],g(T.pier));
      P.oval(x+9,F-98-hh*.55,11,11,g(T.pier));P.oval(x+9,F-98-hh*.55,8,8,g(T.glass));P.oval(x+9,F-98-hh*.55,3,3,g(T.mull));
      x+=240+hash(i,4)*160;
    }
  }
  repaint(fb.d,fb.w,colors);yellowen(fb.d);
  const name=`yellow_${h.name}_${lit?"lit":"dead"}.png`;
  writePNG(name,fb.w,fb.h,fb.d);
  return {file:name,w:fb.w,h:fb.h};
}
stage.tiers=halls.map(h=>({name:h.name,x:h.x0,w:h.x1-h.x0,floor:h.F,top:h.F-WALL-4,dead:hall(h,false),lit:hall(h,true)}));

/* ---------- the stone under every floor, as a tile ---------- */
function massTile(lit){
  const T=lit?{base:.38,joint:.28,hi:.5,lo:.3}:{base:.14,joint:.08,hi:.2,lo:.11},fb=makeFB(0,0,64,64,1),P=painter(fb);
  P.rect(0,0,64,64,gray(T.base));
  for(let r=0;r<4;r++){
    const y=r*16;
    for(let b=0;b<2;b++){
      const x0=b*32+(r%2)*16,tone=hash(r*2+b,5)>.5?T.hi:T.lo;
      // a block that runs past the right edge comes back in at the left, so the tile has no seam when laid side by side
      for(const x of x0+32>64?[x0,x0-64]:[x0]){
        P.rect(x+1,y+1,30,14,gray(tone*.5+T.base*.5));
        P.line(x,y,x+31,y,gray(T.joint));P.line(x,y,x,y+15,gray(T.joint));
        for(let k=0;k<3;k++)P.dot(x+4+hash(r*8+b*3+k,6)*22,y+4+hash(r*8+b*3+k,7)*8,gray(T.hi));
      }
    }
  }
  repaint(fb.d,fb.w,colors);yellowen(fb.d);
  const name=`yellow_mass_${lit?"lit":"dead"}.png`;
  writePNG(name,fb.w,fb.h,fb.d);
  return {file:name,w:64,h:64};
}
stage.mass={dead:massTile(false),lit:massTile(true)};
stage.wall=WALL;

atlas.yellow=stage;
B.saveAtlas();
console.log("painted the Golden Sanctum:",Object.keys(stage).join(", "));
