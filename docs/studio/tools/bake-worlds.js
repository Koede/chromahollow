// Paints nine worlds that had flat placeholder art: node bake-worlds.js [world ...]
//   the six leaning mixed colors (vermilion, amber, lime, teal, indigo, magenta), the Verdant Overgrowth
//   (green), the Amber Hearth (orange) and the Violet Hospice (purple). Each gets four pictures, laid out from the world's own json:
//     sky    a gradient with the world's sign in it
//     far    the horizon, in haze
//     mid    what stands behind the road
//     level  the road itself: floor, pits, blocks and ledges, and the things that stand on it
//   Everything is painted in grays by the art guide's own painter and then put through the world's
//   ramp (near-black to pale, the hue pulled toward the world's color the way bake-yellow does it).
//   What moves or changes in play (rust walls, combs, curtains, springs, barges, stars, vines,
//   seeds, wicks, gates) is not here: main.gd still draws those on top.
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,colors,atlas,gray,hazed,writePNG,root}=B;
const {makeFB,painter,repaint,hash,fill,poly,oval}=S;
const only=process.argv.slice(2);

/* what the game shows is 384 by 216 on pictures made for 320 by 180 (see bake-yellow.js): the camera rests 36 px above the art's top */
const VIEW_W=384;
const g=gray;

/* ---------- the ramps: near-black to pale, one hue each ---------- */
const RAMPS={
  vermilion:[[0,[11,3,1]],[.1,[38,9,3]],[.22,[74,19,7]],[.34,[116,32,12]],[.46,[160,48,20]],[.58,[203,70,32]],[.7,[230,116,74]],[.82,[243,168,132]],[.92,[250,208,184]],[1,[254,236,224]]],
  amber:[[0,[11,6,0]],[.1,[38,22,2]],[.22,[76,44,4]],[.34,[120,72,8]],[.46,[166,104,14]],[.58,[212,142,26]],[.7,[236,180,68]],[.82,[246,208,120]],[.92,[251,230,176]],[1,[255,246,222]]],
  lime:[[0,[6,10,1]],[.1,[22,34,3]],[.22,[48,70,8]],[.34,[82,112,14]],[.46,[122,156,22]],[.58,[164,198,38]],[.7,[196,224,84]],[.82,[220,238,140]],[.92,[238,248,190]],[1,[250,254,228]]],
  teal:[[0,[0,9,9]],[.1,[2,32,32]],[.22,[6,64,64]],[.34,[12,102,100]],[.46,[20,142,138]],[.58,[34,182,174]],[.7,[88,212,200]],[.82,[148,230,220]],[.92,[198,244,238]],[1,[232,252,250]]],
  indigo:[[0,[4,2,12]],[.1,[16,10,40]],[.22,[34,22,78]],[.34,[56,38,122]],[.46,[82,58,168]],[.58,[116,90,208]],[.7,[158,134,232]],[.82,[196,178,244]],[.92,[222,212,250]],[1,[244,240,254]]],
  magenta:[[0,[12,1,9]],[.1,[40,5,30]],[.22,[78,12,60]],[.34,[122,20,94]],[.46,[168,32,130]],[.58,[208,52,164]],[.7,[230,106,196]],[.82,[242,162,222]],[.92,[250,208,240]],[1,[254,238,250]]],
  green:[[0,[2,10,3]],[.1,[8,34,12]],[.22,[18,68,28]],[.34,[32,106,46]],[.46,[50,146,66]],[.58,[76,184,90]],[.7,[126,212,134]],[.82,[173,230,176]],[.92,[212,244,212]],[1,[240,252,240]]],
  purple:[[0,[7,3,11]],[.1,[22,12,34]],[.22,[42,24,64]],[.34,[66,40,98]],[.46,[94,60,134]],[.58,[126,88,170]],[.7,[164,128,200]],[.82,[198,170,224]],[.92,[224,206,240]],[1,[244,236,252]]],
  orange:[[0,[12,5,0]],[.1,[40,16,1]],[.22,[80,34,3]],[.34,[124,54,6]],[.46,[170,80,10]],[.58,[216,112,18]],[.7,[240,150,56]],[.82,[247,190,110]],[.92,[252,222,168]],[1,[255,242,216]]]
};
function ramp(name){
  const R=RAMPS[name];
  return v=>{v=Math.max(0,Math.min(1,v));for(let i=1;i<R.length;i++)if(v<=R[i][0]){const [v0,c0]=R[i-1],[v1,c1]=R[i],u=(v-v0)/(v1-v0);return c0.map((c,k)=>Math.round(c+(c1[k]-c)*u))}return R[R.length-1][1]};
}
function tint(d,color){
  const bytes=new Uint8Array(d.buffer,d.byteOffset,d.length*4),cache=new Map();
  for(let i=0;i<d.length;i++){
    if(!bytes[i*4+3])continue;
    const r=bytes[i*4],gg=bytes[i*4+1],b=bytes[i*4+2],key=r<<16|gg<<8|b;
    let c=cache.get(key);
    if(!c){c=color((r*.299+gg*.587+b*.114)/255);cache.set(key,c)}
    bytes[i*4]=c[0];bytes[i*4+1]=c[1];bytes[i*4+2]=c[2];
  }
}
const clear=(fb,pts)=>fill(fb,poly(pts),0);
const archPts=(x,yb,w,yt)=>{const ys=yt+w*Math.sin(Math.PI/3),pts=[[x,yb],[x,ys]];for(let a=180;a>=120;a-=6)pts.push([x+w+w*Math.cos(a*Math.PI/180),ys-w*Math.sin(a*Math.PI/180)]);for(let a=60;a>=0;a-=6)pts.push([x+w*Math.cos(a*Math.PI/180),ys-w*Math.sin(a*Math.PI/180)]);pts.push([x+w,ys],[x+w,yb]);return pts};
const roundArch=(x,yb,w,yt)=>{const r=w/2,pts=[[x,yb],[x,yt+r]];for(let a=180;a<=360;a+=10)pts.push([x+r+r*Math.cos(a*Math.PI/180),yt+r+r*Math.sin(a*Math.PI/180)]);pts.push([x+w,yb]);return pts};
const gear=(P,cx,cy,r,teeth,tone,void_)=>{const pts=[];for(let i=0;i<teeth*4;i++){const a=i/(teeth*4)*Math.PI*2,k=(i%4<2)?r:r*.88;pts.push([cx+Math.cos(a)*k,cy+Math.sin(a)*k])}P.poly(pts,tone);P.oval(cx,cy,r*.66,r*.66,void_);for(let i=0;i<6;i++){const a=i/6*Math.PI*2+.3;P.cap([cx,cy],[cx+Math.cos(a)*r*.7,cy+Math.sin(a)*r*.7],r*.06,r*.05,tone)}P.oval(cx,cy,r*.2,r*.2,tone)};

/* ---------- every world's own character ---------- */
/* sky(P,w,H,R): the sky's bands and sign. far/mid(P,w,H): the layers. floor: its tone and texture. prop(P,x,G,i): what stands on the road. */
const WORLDS={};

WORLDS.vermilion={
  sky:[.16,.22,.3,.4,.5,.6],
  skyDeco(P,w,H){ // a low red sun behind smoke
    P.oval(w*.7,H-60,34,34,g(.9));P.light(oval([w*.7,H-60],70,70),"#ffffff",.12);
    for(let i=0;i<14;i++){const x=hash(i,3)*w,y=hash(i,4)*H*.8,wd=50+hash(i,5)*110;P.dith(oval([x,y],wd,3+hash(i,6)*5),g(.2),.4)}
  },
  far(P,w,H){ // chimney stacks and a crane, in smoke
    const base=H-4,tone=g(.28),dark=g(.18);
    for(let x=-10,i=0;x<w;i++){const wd=12+hash(i,1)*14,h=50+hash(i,2)*90;P.poly([[x,base],[x+3,base-h],[x+wd-3,base-h],[x+wd,base]],tone);P.rect(x+2,base-h-3,wd-4,4,dark);
      for(let y=base-h+14;y<base;y+=18)P.rect(x+1,y,wd-2,2,dark);
      if(hash(i,7)>.5)P.dith(oval([x+wd/2+8,base-h-18],14,10),g(.34),.5);
      x+=wd+16+hash(i,3)*46}
    for(let x=60;x<w;x+=330){P.rect(x,base-120,4,120,dark);P.rect(x-36,base-120,90,3,dark);P.line(x,base-120,x+46,base-96,dark);P.line(x+46,base-96,x+46,base-70,dark)}
    P.rect(0,base-5,w,10,dark);
  },
  mid(P,w,H){ // girders, gantries, big wheels
    const tone=g(.26),void_=g(.12),pale=g(.36);
    for(let x=20,i=0;x<w;i++){P.rect(x,0,6,H,tone);P.line(x+5,0,x+5,H,pale);for(let y=10+hash(i,1)*20;y<H;y+=30){P.line(x,y,x+6,y+14,void_);P.line(x+6,y,x,y+14,void_)}x+=70+hash(i,3)*160}
    for(let i=0;i<7;i++)gear(P,hash(i,12)*w,60+hash(i,13)*80,26+hash(i,11)*34,10+Math.floor(hash(i,14)*6),i%2?tone:g(.3),void_);
    for(let y=36,j=0;y<H-20;y+=44+hash(j++,4)*30){const x0=hash(j,5)*w*.8,l=90+hash(j,6)*220;P.rect(x0,y,l,4,tone);P.line(x0,y,x0+l,y,pale);for(let x=x0+4;x<x0+l;x+=12)P.line(x,y+4,x+6,y+12,void_)}
  },
  floor(P,x0,x1,y,depth){ // riveted plates
    P.rect(x0,y,x1-x0,depth,g(.15));P.rect(x0,y,x1-x0,3,g(.46));P.rect(x0,y+3,x1-x0,1,g(.08));
    for(let x=x0;x<x1;x+=40){P.line(x,y+4,x,y+depth,g(.1));for(const yy of[y+8,y+depth-6])P.dot(x+4,yy,g(.32),1)}
    for(let yy=y+16;yy<y+depth;yy+=14)P.line(x0,yy,x1,yy,g(.11));
    for(let x=x0+7;x<x1;x+=29+((x*7)%13))P.dith(oval([x,y+14],6,3),g(.3),.5);
  },
  block:"iron",
  prop(P,x,G,i){ const k=i%3;
    if(k===0){P.rect(x,G-26,12,26,g(.24));P.rect(x-1,G-28,14,4,g(.34));P.line(x+1,G-24,x+1,G,g(.34));P.rect(x,G-14,12,2,g(.14))} // a drum
    else if(k===1){P.rect(x,G-44,5,44,g(.22));P.rect(x-14,G-44,34,4,g(.3));P.line(x-14,G-44,x+20,G-44,g(.42));P.rect(x+14,G-40,2,16,g(.16))} // a post and a gallows arm
    else{P.poly([[x-8,G],[x-4,G-12],[x+10,G-14],[x+16,G]],g(.2));P.line(x-4,G-12,x+10,G-14,g(.36))} // a heap of scrap
  }
};

WORLDS.amber={
  sky:[.2,.28,.38,.5,.62,.72],
  skyDeco(P,w,H){P.oval(w*.3,H-90,28,28,g(.95));for(const [k,t] of[[2.6,.06],[1.9,.08],[1.4,.12]])P.light(oval([w*.3,H-90],28*k,28*k),"#ffffff",t);
    for(let i=0;i<9;i++)P.dith(oval([hash(i,3)*w,hash(i,4)*H*.7],60+hash(i,5)*90,3),g(.76),.2)},
  far(P,w,H){ // a colonnade under vaults, in honey haze
    const base=H-4,tone=g(.3),dark=g(.2);
    for(let x=0;x<w;x+=64){P.rect(x,base-90,10,90,tone);P.rect(x-2,base-92,14,5,dark)}
    for(let x=0;x<w;x+=64)P.poly(archPts(x+10,base-90,54,base-130),tone),P.rect(x+10,base-92,54,4,tone);
    P.rect(0,base-6,w,10,dark);
    for(let x=32;x<w;x+=190)P.oval(x,base-150-hash(x,2)*20,16,22,g(.38)); // reliquary domes
  },
  mid(P,w,H){ // niches holding jars of resin, drips
    const tone=g(.27),void_=g(.12),pale=g(.4);
    for(let x=10,i=0;x<w;i++){const wd=44+hash(i,1)*20;P.rect(x,10,wd,H-10,tone);P.rect(x+7,40,wd-14,H-60,void_);P.poly(roundArch(x+7,70,wd-14,40),void_);
      for(let sh=70;sh<H-30;sh+=44){P.rect(x+7,sh+24,wd-14,3,pale);const jx=x+12+hash(i+sh,2)*(wd-34);P.rect(jx,sh+8,10,16,g(.42));P.oval(jx+5,sh+8,5,2,pale);P.dith(oval([jx+5,sh+16],4,6),g(.62),.5)}
      for(let d=0;d<3;d++){const dx=x+8+hash(i,d+9)*(wd-16);P.line(dx,H*.3,dx,H*.3+20+hash(i,d)*50,g(.5))}
      x+=wd+14+hash(i,3)*30}
  },
  floor(P,x0,x1,y,depth){
    P.rect(x0,y,x1-x0,depth,g(.17));P.rect(x0,y,x1-x0,3,g(.52));
    for(let x=x0;x<x1;x+=36){P.line(x,y+3,x,y+depth,g(.11))}
    for(let yy=y+13;yy<y+depth;yy+=13)P.line(x0,yy,x1,yy,g(.12));
    for(let x=x0+20;x<x1;x+=130+((x*5)%40)){P.oval(x,y+2,18,3,g(.68));P.dith(oval([x,y+7],20,5),g(.5),.4)} // resin pools
  },
  block:"stone",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-34,10,34,g(.3));P.rect(x-3,G-36,16,4,g(.4));P.rect(x-3,G-4,16,4,g(.4));P.oval(x+5,G-42,6,8,g(.62));P.dith(oval([x+5,G-38],4,10),g(.8),.4)} // a pillar with a drop of resin on it
    else if(k===1){P.rect(x,G-18,24,18,g(.28));P.oval(x+12,G-20,12,5,g(.5));P.oval(x+12,G-20,9,3,g(.8));P.line(x,G-18,x+23,G-18,g(.44))} // a jar, amber on top
    else{P.poly([[x,G],[x+3,G-30],[x+9,G-8],[x+14,G-40],[x+19,G-6],[x+24,G]],g(.5));P.dith(oval([x+12,G-10],14,10),g(.74),.4)} // a frozen splash
  }
};

WORLDS.lime={
  sky:[.2,.3,.42,.54,.66,.74],
  skyDeco(P,w,H){for(let i=0;i<10;i++){const x=hash(i,3)*w,y=20+hash(i,4)*H*.55;P.dith(oval([x,y],40+hash(i,5)*80,4+hash(i,6)*4),g(.8),.22)};P.oval(w*.78,60,16,16,g(1));P.light(oval([w*.78,60],50,50),"#ffffff",.12)},
  far(P,w,H){ // terraced hills
    const base=H-4,tone=g(.3),dark=g(.2);
    for(let L=0;L<3;L++){const step=26+L*8,y0=base-80+L*26;
      for(let x=-20;x<w;x+=60+hash(L*9+x,1)*50){const wd=50+hash(L*7+x,2)*60;P.rect(x,y0-hash(L*5+x,3)*30,wd,H,L===1?tone:g(.26+L*.04));P.rect(x,y0-hash(L*5+x,3)*30,wd,2,g(.42))}}
    P.rect(0,base-4,w,10,dark);
  },
  mid(P,w,H){ // stepped walls, with tufts and trailing growth
    const tone=g(.27),void_=g(.12),pale=g(.4);
    for(let x=0,i=0;x<w;i++){const wd=70+hash(i,1)*80,h=60+hash(i,2)*60;P.rect(x,H-h,wd,h,tone);P.rect(x,H-h,wd,3,pale);
      for(let r=H-h+14;r<H;r+=16)P.line(x,r,x+wd,r,void_);
      for(let k=0;k<5;k++){const tx=x+hash(i*5+k,4)*wd;P.line(tx,H-h,tx+(hash(k,5)-.5)*3,H-h+10+hash(i+k,6)*30,pale)}
      for(let k=0;k<8;k++){const tx=x+hash(i*9+k,7)*wd;P.poly([[tx-3,H-h],[tx,H-h-8-hash(k,8)*6],[tx+3,H-h]],pale)}
      x+=wd+hash(i,3)*30}
  },
  floor(P,x0,x1,y,depth){
    P.rect(x0,y,x1-x0,depth,g(.15));P.rect(x0,y,x1-x0,4,g(.5));P.rect(x0,y+4,x1-x0,2,g(.3));
    for(let x=x0;x<x1;x+=8){const h=2+hash(x,1)*5;P.poly([[x,y],[x+2,y-h],[x+4,y]],g(.46))}
    for(let yy=y+14;yy<y+depth;yy+=14)P.line(x0,yy,x1,yy,g(.1));
    for(let x=x0+10;x<x1;x+=44)P.line(x,y+6,x+3,y+depth,g(.1));
  },
  block:"moss",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-30,4,30,g(.24));for(let y=G-28;y<G;y+=7){P.poly([[x+4,y],[x+13,y-4],[x+8,y+3]],g(.44));P.poly([[x,y+3],[x-9,y-1],[x-4,y+6]],g(.4))}} // a stalk with leaves
    else if(k===1){P.oval(x+10,G-4,12,10,g(.24));P.oval(x+10,G-6,10,6,g(.36));for(let j=0;j<4;j++)P.dot(x+3+j*5,G-12,g(.58),2)} // a mound with bloom
    else{P.rect(x,G-20,3,20,g(.2));P.rect(x+10,G-14,3,14,g(.2));P.poly([[x-6,G-20],[x+5,G-34],[x+16,G-20]],g(.34));P.line(x-6,G-20,x+16,G-20,g(.48))} // a trellis
  }
};

WORLDS.teal={
  sky:[.18,.26,.36,.48,.6,.7],
  skyDeco(P,w,H){P.oval(w*.5,70,22,22,g(.95));for(const [k,t] of[[3,.05],[2,.08],[1.4,.12]])P.light(oval([w*.5,70],22*k,22*k),"#ffffff",t);
    for(let i=0;i<8;i++)P.dith(oval([hash(i,3)*w,30+hash(i,4)*H*.5],50+hash(i,5)*70,3),g(.74),.2)},
  far(P,w,H){ // low islands on a still sea
    const base=H-4,tone=g(.3),dark=g(.2);
    P.rect(0,base-40,w,60,g(.34));for(let y=base-36;y<base;y+=5)P.line(0,y,w,y,g(.3));
    for(let x=10,i=0;x<w;i++){const wd=60+hash(i,1)*120,h=14+hash(i,2)*26;P.poly([[x,base-38],[x+wd*.2,base-38-h],[x+wd*.55,base-38-h*.7],[x+wd*.8,base-38-h*.4],[x+wd,base-38]],dark);x+=wd+40+hash(i,3)*120}
    P.rect(0,base-4,w,10,dark);
  },
  mid(P,w,H){ // pilings, rope, a drowned jetty
    const tone=g(.27),void_=g(.12),pale=g(.4);
    for(let x=14,i=0;x<w;i++){const h=60+hash(i,1)*70;P.rect(x,H-h,6,h,tone);P.rect(x-2,H-h,10,4,pale);P.line(x+1,H-h,x+1,H,pale);
      if(hash(i,2)>.4){const x2=x+30+hash(i,4)*40;P.rect(x2,H-h+10,6,h-10,tone);P.rect(x,H-h+8,x2-x+6,3,tone);for(let k=0;k<6;k++)P.line(x+k*((x2-x)/5),H-h+8,x+k*((x2-x)/5),H-h+22,void_)}
      for(let r=0;r<3;r++)P.oval(x+3,H-h+16+r*14,5,2,void_);
      x+=34+hash(i,3)*110}
    for(let y=H-18;y<H;y+=5)P.line(0,y,w,y,g(.16));
  },
  floor(P,x0,x1,y,depth){ // wet planks and shell
    P.rect(x0,y,x1-x0,depth,g(.15));P.rect(x0,y,x1-x0,3,g(.48));
    for(let x=x0;x<x1;x+=26){P.line(x,y+3,x,y+depth,g(.09))}
    for(let yy=y+12;yy<y+depth;yy+=12)P.line(x0,yy,x1,yy,g(.11));
    for(let x=x0+14;x<x1;x+=60+((x*3)%30)){P.dot(x,y+5,g(.5),2);P.line(x-3,y+4,x+4,y+4,g(.58))}
  },
  pit:"water",
  block:"plank",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-30,5,30,g(.22));P.line(x+4,G-30,x+4,G,g(.36));P.rect(x-2,G-33,9,3,g(.36))} // a mooring post
    else if(k===1){P.poly([[x-4,G-8],[x,G-20],[x+10,G-20],[x+14,G-8]],g(.3));P.rect(x-4,G-8,18,8,g(.22));P.line(x-4,G-8,x+14,G-8,g(.42))} // a boat on its side
    else{for(let j=0;j<5;j++){const rx=x+j*4;P.line(rx,G,rx+(j-2)*2,G-18-hash(j+x,3)*14,g(.4))}} // reeds
  }
};

WORLDS.indigo={
  sky:[.05,.1,.18,.26,.34,.42],
  skyDeco(P,w,H){for(let i=0;i<120;i++){const x=hash(i,3)*w,y=hash(i,4)*H*.9,h=hash(i,5);P.dot(x,y,g(h>.85?1:h>.5?.8:.6),1);if(h>.96){P.dot(x-1,y,g(.7));P.dot(x+1,y,g(.7));P.dot(x,y-1,g(.7));P.dot(x,y+1,g(.7))}}
    P.oval(w*.25,56,24,24,g(.95));P.oval(w*.25+9,52,22,22,g(.05));// a thin moon
    for(let k=0;k<3;k++)P.dith(oval([w*.6,H*.35+k*8],w*.4,12),g(.5),.12)},
  far(P,w,H){ // domes on a ridge
    const base=H-4,tone=g(.26),dark=g(.16);
    for(let x=10,i=0;x<w;i++){const r=16+hash(i,1)*22;P.rect(x,base-r*1.1,r*2,r*1.1+6,tone);P.oval(x+r,base-r*1.1,r,r,tone);P.rect(x+r-1,base-r*2.3,2,10,dark);P.rect(x+r-2,base-r*1.1-r*.2,4,r*.8,dark);x+=r*2+30+hash(i,3)*90}
    P.rect(0,base-5,w,10,dark);
  },
  mid(P,w,H){ // telescopes, rings and a great arc
    const tone=g(.25),void_=g(.1),pale=g(.4);
    for(let x=30,i=0;x<w;i++){const a=-.7+hash(i,1)*.5,L=50+hash(i,2)*40,bx=x,by=H-4;
      P.poly([[bx-12,by],[bx,by-30],[bx+12,by]],tone);const ex=bx+Math.cos(a-1.2)*L,ey=by-30+Math.sin(a-1.2)*L;P.cap([bx,by-30],[ex,ey],4,5,tone);P.oval(ex,ey,5,5,void_);P.line(bx,by-30,ex,ey,pale);x+=100+hash(i,3)*170}
    for(let k=0;k<3;k++){const cx=hash(k,7)*w,r=60+hash(k,8)*40;for(let a=200;a<340;a+=2){const px=cx+Math.cos(a*Math.PI/180)*r,py=H-4+Math.sin(a*Math.PI/180)*r*.9;P.dot(px,py,g(.34),2)}}
  },
  floor(P,x0,x1,y,depth){ // marble with an inlaid star band
    P.rect(x0,y,x1-x0,depth,g(.15));P.rect(x0,y,x1-x0,3,g(.5));
    for(let x=x0;x<x1;x+=48)P.line(x,y+3,x,y+depth,g(.1));
    for(let yy=y+14;yy<y+depth;yy+=14)P.line(x0,yy,x1,yy,g(.11));
    for(let x=x0+24;x<x1;x+=96){P.poly([[x,y+6],[x+3,y+12],[x+9,y+12],[x+4,y+16],[x+6,y+22],[x,y+18],[x-6,y+22],[x-4,y+16],[x-9,y+12],[x-3,y+12]],g(.36))}
  },
  block:"stone",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-34,8,34,g(.25));P.rect(x-4,G-36,16,4,g(.36));P.poly([[x-2,G-36],[x+4,G-52],[x+10,G-36]],g(.3));P.dot(x+4,G-44,g(.9),2)} // a lamp pillar, a star in it
    else if(k===1){P.poly([[x,G],[x+4,G-18],[x+8,G]],g(.28));P.rect(x-6,G-22,20,4,g(.36));P.oval(x+4,G-26,6,6,g(.5));P.line(x+4,G-26,x+16,G-40,g(.42))} // a small instrument
    else{P.rect(x,G-12,22,12,g(.26));P.rect(x+3,G-18,16,6,g(.3));P.dot(x+11,G-20,g(.8),2)} // a plinth with a star
  }
};

WORLDS.magenta={
  sky:[.12,.18,.26,.36,.46,.55],
  skyDeco(P,w,H){ // a painted sky, drawn on cloth: stage lights
    for(let k=0;k<4;k++){const x=w*(.15+k*.22);P.poly([[x,H],[x-60,0],[x+60,0]],g(.5));P.dith(poly([[x,H],[x-60,0],[x+60,0]]),g(.9),.12)}
    for(let i=0;i<10;i++)P.dith(oval([hash(i,3)*w,hash(i,4)*H*.6],50+hash(i,5)*70,4),g(.6),.18)},
  far(P,w,H){ // painted flats of a distant city, and the folds of a curtain
    const base=H-4,tone=g(.28),dark=g(.18);
    for(let x=0,i=0;x<w;i++){const wd=18+hash(i,1)*30,h=40+hash(i,2)*70;P.rect(x,base-h,wd,h,tone);for(let y=base-h+8;y<base;y+=10)for(let xx=x+3;xx<x+wd-3;xx+=7)if(hash(xx+y,5)>.5)P.rect(xx,y,3,4,g(.42));x+=wd+hash(i,3)*14}
    P.rect(0,base-5,w,10,dark);
  },
  mid(P,w,H){ // tiers of boxes and hanging cloth
    const tone=g(.26),void_=g(.11),pale=g(.4);
    for(let x=0,i=0;x<w;i++){const wd=46+hash(i,1)*30;P.rect(x,0,wd,H,tone);
      for(let k=0;k<wd;k+=5)P.line(x+k,0,x+k+(k%10?1:-1),H,k%10?void_:pale);
      P.poly([[x,0],[x+wd,0],[x+wd/2,24+hash(i,2)*14]],g(.36));
      for(let by=60+hash(i,3)*20;by<H-30;by+=56){P.rect(x+6,by,wd-12,28,void_);P.rect(x+4,by-3,wd-8,3,pale);P.rect(x+4,by+28,wd-8,4,pale)}
      x+=wd+hash(i,4)*18}
  },
  floor(P,x0,x1,y,depth){ // stage boards, footlights
    P.rect(x0,y,x1-x0,depth,g(.16));P.rect(x0,y,x1-x0,3,g(.52));
    for(let x=x0;x<x1;x+=22)P.line(x,y+3,x,y+depth,g(.09));
    for(let x=x0+10;x<x1;x+=44)P.line(x,y+3,x+((x*7)%5)-2,y+depth,g(.12));
    for(let x=x0+16;x<x1;x+=88){P.rect(x-4,y-3,8,4,g(.4));P.dot(x,y-5,g(.95),2)}
  },
  block:"stone",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-30,24,30,g(.26));P.rect(x+3,G-27,18,24,g(.14));P.rect(x-2,G-31,28,3,g(.4))} // a trunk
    else if(k===1){P.rect(x,G-44,3,44,g(.2));P.poly([[x+3,G-44],[x+24,G-38],[x+3,G-20]],g(.36));P.line(x+3,G-44,x+24,G-38,g(.5))} // a banner on a pole
    else{P.oval(x+7,G-18,7,8,g(.4));P.poly([[x,G],[x+3,G-16],[x+11,G-16],[x+14,G]],g(.28));P.rect(x+4,G-26,6,4,g(.5))} // a bust on a stand, its mask
  }
};

WORLDS.green={
  sky:[.1,.17,.26,.36,.46,.54],
  skyDeco(P,w,H){for(let k=0;k<6;k++){const x=hash(k,3)*w;P.poly([[x,0],[x-24,H],[x+24,H]],g(.5));P.dith(poly([[x,0],[x-24,H],[x+24,H]]),g(.8),.1)} // light through leaves
    for(let i=0;i<14;i++)P.dith(oval([hash(i,4)*w,hash(i,5)*60],40+hash(i,6)*50,8),g(.16),.5)},
  far(P,w,H){ // huge trunks and their crowns
    const base=H-4,tone=g(.26),dark=g(.15);
    for(let x=-10,i=0;x<w;i++){const wd=22+hash(i,1)*26,top=hash(i,2)*30;P.poly([[x-8,base],[x+4,base-40],[x+4,top],[x+wd-4,top],[x+wd-4,base-40],[x+wd+8,base]],tone);
      for(let y=top+10;y<base-30;y+=14)P.line(x+6+hash(y,4)*8,y,x+wd-8,y+8,dark);x+=wd+24+hash(i,3)*60}
    for(let i=0;i<22;i++)P.oval(hash(i,6)*w,hash(i,7)*34,36+hash(i,8)*30,16+hash(i,9)*10,dark);
    P.rect(0,base-4,w,10,dark);
  },
  mid(P,w,H){ // hanging vines and fern
    const tone=g(.26),void_=g(.11),pale=g(.42);
    for(let x=4,i=0;x<w;i++){const L=40+hash(i,1)*110;P.line(x,0,x+(hash(i,2)-.5)*8,L,pale);
      for(let y=10;y<L;y+=9){P.poly([[x,y],[x+8,y+3],[x+1,y+6]],tone);P.poly([[x,y+4],[x-7,y+8],[x,y+10]],void_)}
      x+=8+hash(i,3)*26}
    for(let x=0,i=0;x<w;i++){const h=24+hash(i,4)*40;for(let k=-3;k<=3;k++)P.line(x,H-4,x+k*8,H-4-h+Math.abs(k)*6,tone);x+=30+hash(i,5)*60}
  },
  floor(P,x0,x1,y,depth){ // soil under moss, roots
    P.rect(x0,y,x1-x0,depth,g(.12));P.rect(x0,y,x1-x0,5,g(.44));
    for(let x=x0;x<x1;x+=6){const h=2+hash(x,2)*5;P.poly([[x,y+1],[x+2,y-h],[x+5,y+1]],g(.52))}
    for(let x=x0+8;x<x1;x+=38){P.line(x,y+5,x+7,y+14,g(.2));P.line(x+7,y+14,x+4,y+depth,g(.18))}
    for(let x=x0+14;x<x1;x+=21)P.dot(x,y+10+hash(x,3)*12,g(.2),1);
  },
  block:"moss",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.poly([[x-10,G],[x-2,G-14],[x+4,G-8],[x+12,G-22],[x+18,G]],g(.2));P.line(x-2,G-14,x+4,G-8,g(.4))} // a root arch
    else if(k===1){for(let j=0;j<3;j++){const sx=x+j*7;P.rect(sx,G-10-j*3,3,10+j*3,g(.3));P.oval(sx+1,G-11-j*3,5,3,g(.5))}} // toadstools
    else{P.rect(x,G-12,16,12,g(.2));P.oval(x+8,G-12,9,3,g(.42));P.line(x+2,G-6,x+14,G-4,g(.14))} // a stump
  }
};

WORLDS.orange={
  sky:[.12,.2,.3,.42,.54,.64],
  skyDeco(P,w,H){P.oval(w*.5,H-40,40,28,g(.9));for(const [k,t] of[[2.4,.07],[1.8,.1],[1.3,.14]])P.light(oval([w*.5,H-40],40*k,28*k),"#ffffff",t);
    for(let i=0;i<14;i++)P.dith(oval([hash(i,3)*w,hash(i,4)*H*.8],40+hash(i,5)*100,3+hash(i,6)*4),g(.18),.4)},
  far(P,w,H){ // kiln stacks and a chimney-wood, in smoke
    const base=H-4,tone=g(.27),dark=g(.17);
    for(let x=0,i=0;x<w;i++){const wd=30+hash(i,1)*24,h=44+hash(i,2)*70;P.poly([[x,base],[x+5,base-h],[x+wd-5,base-h],[x+wd,base]],tone);P.rect(x+5,base-h-4,wd-10,5,dark);P.poly(archPts(x+wd/2-7,base,14,base-26),dark);P.dith(oval([x+wd/2,base-h-16],12,12),g(.34),.4);x+=wd+10+hash(i,3)*50}
    P.rect(0,base-5,w,10,dark);
  },
  mid(P,w,H){ // brick arches with banked fires, and the cooling stacks between them
    const tone=g(.26),void_=g(.1),pale=g(.4);
    for(let x=10,i=0;x<w;i++){const wd=70+hash(i,1)*40,h=90+hash(i,2)*50;P.rect(x,H-h,wd,h,tone);P.rect(x-3,H-h,wd+6,4,pale);
      for(let r=H-h+10;r<H;r+=10){P.line(x,r,x+wd,r,void_);for(let c=x+((r/10|0)%2)*8;c<x+wd;c+=16)P.line(c,r,c,r+9,void_)}
      const ax=x+wd/2-14;P.poly(roundArch(ax,H,28,H-60),void_);P.poly(roundArch(ax+5,H,18,H-48),g(.62));P.dith(oval([ax+14,H-6],12,14),g(.9),.4);
      x+=wd+30+hash(i,3)*70}
  },
  floor(P,x0,x1,y,depth){ // fire brick
    P.rect(x0,y,x1-x0,depth,g(.16));P.rect(x0,y,x1-x0,3,g(.5));
    for(let yy=y+4,r=0;yy<y+depth;yy+=10,r++){P.line(x0,yy,x1,yy,g(.1));for(let x=x0+(r%2)*10;x<x1;x+=20)P.line(x,yy,x,yy+9,g(.1))}
    for(let x=x0+9;x<x1;x+=57+((x*3)%25)){P.dot(x,y+6,g(.3),2);P.dith(oval([x,y+14],8,4),g(.28),.5)} // soot
  },
  block:"brick",
  prop(P,x,G,i){const k=i%3;
    if(k===0){P.rect(x,G-28,20,28,g(.24));P.poly(roundArch(x+4,G,12,G-18),g(.1));P.rect(x-2,G-30,24,4,g(.36));P.dith(oval([x+10,G-5],6,6),g(.72),.5)} // a small kiln, a glow in it
    else if(k===1){P.rect(x,G-16,26,16,g(.22));P.rect(x-2,G-18,30,3,g(.34));for(let j=0;j<3;j++)P.rect(x+3+j*8,G-26,6,10,g(.28))} // bricks on a rack
    else{P.rect(x,G-40,6,40,g(.22));P.rect(x-3,G-44,12,5,g(.34));P.dith(oval([x+3,G-52],6,8),g(.2),.5)} // a flue
  }
};

WORLDS.purple={
  sky:[.08,.13,.2,.28,.36,.44],
  skyDeco(P,w,H){ // a veiled moon over the sickhouse, thin cloud
    P.oval(w*.7,58,20,20,g(.92));for(const [k,t] of[[3,.05],[2,.08],[1.4,.1]])P.light(oval([w*.7,58],20*k,20*k),"#ffffff",t);
    for(let i=0;i<9;i++)P.dith(oval([hash(i,3)*w,30+hash(i,4)*H*.55],50+hash(i,5)*90,3+hash(i,6)*3),g(.56),.25);
    for(let i=0;i<50;i++)P.dot(hash(i,8)*w,hash(i,9)*H*.5,g(.7),1)},
  far(P,w,H){ // the hospice's long roofs and its bell-less towers, lit windows here and there
    const base=H-4,tone=g(.27),dark=g(.17),lit=g(.7);
    for(let x=-10,i=0;x<w;i++){const wd=60+hash(i,1)*70,h=34+hash(i,2)*42;
      P.rect(x,base-h,wd,h,tone);P.poly([[x-3,base-h],[x+wd/2,base-h-16-hash(i,4)*10],[x+wd+3,base-h]],dark);
      for(let xx=x+7;xx<x+wd-8;xx+=13){P.poly(roundArch(xx,base-h+24,6,base-h+8),dark);if(hash(xx,5)>.72)P.rect(xx+1,base-h+13,4,10,lit)}
      if(hash(i,7)>.6){const tx=x+wd-14;P.rect(tx,base-h-46,14,46,tone);P.poly([[tx-2,base-h-46],[tx+7,base-h-64],[tx+16,base-h-46]],dark);P.oval(tx+7,base-h-34,3,3,lit)}
      x+=wd+hash(i,3)*26}
    P.rect(0,base-5,w,10,dark);
  },
  mid(P,w,H){ // the ward wall: tall round windows, hanging linen, drip stands and iron beds under them
    const tone=g(.25),void_=g(.1),pale=g(.4),linen=g(.5);
    for(let x=0,i=0;x<w;i++){const wd=88+(i%3)*10;
      P.rect(x,26,11,H-26,tone);P.rect(x-2,26,15,5,pale);P.line(x+10,31,x+10,H,void_);
      P.poly(archPts(x+11,62,wd-11,26),tone);P.poly(roundArch(x+22,H-46,wd-33,48),void_);
      P.line(x+22+(wd-33)/2,56,x+22+(wd-33)/2,H-46,tone);for(let y=78;y<H-46;y+=18)P.line(x+22,y,x+wd-11,y,tone);
      if(hash(i,2)>.45){const cx=x+18+hash(i,3)*24,cw=18+hash(i,4)*16,len=52+hash(i,5)*46;P.line(x+11,46,x+wd,46,pale);
        P.poly([[cx,46],[cx+cw,46],[cx+cw+4,46+len],[cx+cw*.6,46+len-7],[cx+cw*.3,46+len],[cx-3,46+len-5]],g(.36));
        for(let k=4;k<cw;k+=6)P.line(cx+k,48,cx+k+1,46+len-8,g(.28))}
      const bx=x+24,by=H-10;
      if(i%2===0){P.rect(bx,by-12,40,6,linen);P.rect(bx+2,by-15,11,4,g(.62));P.rect(bx-3,by-24,3,24,tone);P.rect(bx+40,by-16,3,16,tone);P.line(bx,by-6,bx+40,by-6,void_)}
      else{P.rect(bx+14,by-46,2,46,pale);P.line(bx+8,by-46,bx+22,by-46,pale);P.oval(bx+9,by-39,4,6,g(.46));P.line(bx+9,by-33,bx+16,by-6,g(.36));P.line(bx+8,by,bx+22,by,pale)}
      x+=wd}
    P.rect(0,H-10,w,12,void_);
  },
  floor(P,x0,x1,y,depth){ // old tile, scrubbed pale at the lip, a drain channel
    P.rect(x0,y,x1-x0,depth,g(.16));P.rect(x0,y,x1-x0,3,g(.56));P.rect(x0,y+3,x1-x0,1,g(.08));
    for(let yy=y+4,r=0;yy<y+depth;yy+=9,r++){P.line(x0,yy,x1,yy,g(.1));for(let x=x0+(r%2)*9;x<x1;x+=18){P.line(x,yy,x,yy+8,g(.1));if(hash(x,r)>.86)P.rect(x+1,yy+1,16,7,g(.22))}}
  },
  block:"stone",
  prop(P,x,G,i){const k=i%4;
    if(k===0){P.rect(x,G-42,2,42,g(.4));P.line(x-6,G-42,x+8,G-42,g(.4));P.oval(x-4,G-35,3.4,5,g(.62));P.line(x-4,G-30,x+2,G-14,g(.44));P.line(x-6,G,x+8,G,g(.4))} // a drip stand
    else if(k===1){P.rect(x-12,G-13,36,5,g(.5));P.rect(x-10,G-16,10,4,g(.66));P.rect(x-15,G-23,3,23,g(.3));P.rect(x+24,G-16,3,16,g(.3));P.line(x-12,G-8,x+24,G-8,g(.14))} // a cot
    else if(k===2){P.rect(x,G-20,18,20,g(.26));P.rect(x-1,G-22,20,3,g(.44));P.line(x+2,G-12,x+15,G-12,g(.14));P.rect(x+3,G-28,4,6,g(.56));P.rect(x+10,G-26,5,4,g(.46))} // a medicine chest with bottles
    else{P.poly([[x,G],[x+2,G-11],[x+16,G-11],[x+18,G]],g(.32));P.oval(x+9,G-11,8,2.6,g(.52));P.dith(oval([x+9,G-13],6,3),g(.72),.4)} // a basin
  }
};

/* ---------- laying a world out from its json ---------- */
function bakeWorld(name){
  const W=WORLDS[name],lvPath=path.join(root,"godot",name+".json"),lv=JSON.parse(fs.readFileSync(lvPath,"utf8"));
  const G=lv.ground,TOP=lv.top,WIDTH=lv.width,color=ramp(name),entry={};
  const save=(layer,fb,more)=>{repaint(fb.d,fb.w,colors);tint(fb.d,color);entry[layer]=Object.assign(B.writeStrip(name+"_"+layer,fb),more)};
  /* the world may reach higher than the pictures were made for: the sky, far and mid layers stand that much taller */
  const up=Math.max(0,-200-TOP);
  /* sky */
  {const slide=.015,H=204+up,w=VIEW_W+Math.ceil((WIDTH-VIEW_W)*slide)+2,fb=makeFB(0,0,w,H,1),P=painter(fb);
    P.grad(0,H,W.sky.map(g));W.skyDeco(P,w,H);save("sky",fb,{slide,rise:24+up})}
  /* far and mid: one tile each, laid side by side (main.gd tiles them), so the edges meet */
  for(const [layer,slide,tone] of [["far",.22,.42],["mid",.5,.18]]){
    const H=180+up,w=Math.max(VIEW_W+8,1200),fb=makeFB(0,0,w,H,1),P=painter(fb);
    W[layer](P,w,H);
    if(layer==="far")hazed(fb,tone,g(.5));else hazed(fb,tone,g(.4));
    /* make the tile seamless: the first 24 columns are laid again over the last 24, faded in */
    const d=fb.d,seam=24;for(let y=0;y<H;y++)for(let x=0;x<seam;x++){const a=d[y*w+x],b=d[y*w+(w-seam+x)];if(a&&b&&x<seam)d[y*w+(w-seam+x)]=(x/seam>((y*7+x*3)%16)/16)?a:b}
    save(layer,fb,{slide,up})}
  /* the level: the floor, the pits, blocks and ledges, and the things that stand on the road */
  {
    const depth=G-TOP+40,fb=makeFB(0,TOP,WIDTH,depth,1),P=painter(fb);
    const pits=lv.pits||[],inPit=x=>pits.some(p=>x>p[0]-16&&x<p[1]+16);
    /* a wall a gate or a vein opens in play is not painted in */
    const opens=new Set((lv.gates||[]).map(x=>x.solid));
    const blocks=(lv.solids||[]).filter((s,i)=>s[3]!=="gate"&&!opens.has(i)).map(s=>({x:s[0],y:s[1],w:s[2],kind:s[3],bottom:s.length>4?s[4]:G}));
    const inBlock=x=>blocks.some(b=>x>b.x-24&&x<b.x+b.w+24);
    /* the floor, in runs between the pits */
    let x0=0;for(const p of pits.concat([[WIDTH,WIDTH]])){if(p[0]>x0)W.floor(P,x0,Math.min(p[0],WIDTH),G,40);x0=p[1]}
    /* each pit: its walls and its dark (water in the lagoon) */
    for(const p of pits){
      P.rect(p[0],G,p[1]-p[0],40,g(.03));
      P.rect(p[0]-1,G,2,40,g(.34));P.rect(p[1]-1,G,2,40,g(.34));
      if(W.pit==="water"){P.rect(p[0],G+6,p[1]-p[0],34,g(.2));for(let x=p[0];x<p[1];x+=6)P.line(x,G+6+(x%12?0:1),x+4,G+6,g(.5));for(let y=G+14;y<G+40;y+=8)P.dith(oval([(p[0]+p[1])/2,y],(p[1]-p[0])/2,2),g(.34),.4)}
      else for(let x=p[0]+4;x<p[1]-2;x+=7)P.poly([[x,G+40],[x+3,G+26+hash(x,2)*8],[x+6,G+40]],g(.12));
    }
    /* blocks: a tall block is a wall, a plateau a ledge to stand on; a gate (a shut way) is drawn in play */
    for(const b of blocks){
      const h=b.bottom-b.y,tall=b.kind==="slick"||b.kind==="wall",hang=b.bottom<G-.5;
      const baseTone=tall?.2:.22;
      P.rect(b.x,b.y,b.w,h,g(baseTone));
      P.rect(b.x,b.y,b.w,3,g(.52));P.rect(b.x,b.y+3,b.w,1,g(.1));
      if(b.kind==="slick"){for(let y=b.y;y<b.bottom;y+=18)P.line(b.x,y,b.x+b.w,y+4,g(.5));P.rect(b.x+b.w-2,b.y,2,h,g(.6));P.rect(b.x,b.y,2,h,g(.3))}
      else{
        for(let y=b.y+8,r=0;y<b.bottom;y+=12,r++){P.line(b.x,y,b.x+b.w,y,g(.13));for(let x=b.x+(r%2)*10;x<b.x+b.w;x+=22)P.line(x,y,x,y+11,g(.13))}
        P.rect(b.x,b.y,2,h,g(.34));P.rect(b.x+b.w-3,b.y,3,h,g(.1));
        if(W.block==="moss"||name==="lime")for(let x=b.x;x<b.x+b.w;x+=5)P.poly([[x,b.y],[x+2,b.y-2-hash(x,2)*4],[x+4,b.y]],g(.5));
        if(b.kind==="bridge"){P.rect(b.x,b.y-3,b.w,5,g(.4));for(let x=b.x;x<b.x+b.w;x+=16)P.rect(x,b.y+2,3,Math.min(10,h),g(.14))}
      }
      if(hang){P.poly([[b.x,b.bottom],[b.x+b.w,b.bottom],[b.x+b.w-4,b.bottom+4],[b.x+4,b.bottom+4]],g(.12));for(let x=b.x+4;x<b.x+b.w-2;x+=10)P.line(x,b.bottom,x+1,b.bottom+4+hash(x,3)*6,g(.3))}
    }
    /* thin ledges */
    for(const f of (lv.platforms||[])){const [x,y,w]=f;P.rect(x,y,w,4,g(.42));P.rect(x,y,w,1,g(.62));P.rect(x,y+4,w,2,g(.14));for(let k=x+4;k<x+w;k+=14)P.rect(k,y+4,2,6,g(.2))}
    /* what stands on the road: spaced along it, clear of pits, blocks and the lanterns */
    const lanterns=lv.lanterns||[],arena=lv.arena||[1e9,1e9];
    for(let x=60,i=0;x<WIDTH-60;i++){
      x+=120+hash(i,9)*170;
      const near=lanterns.some(l=>Math.abs(x-l)<44)||(x>arena[0]-20&&x<arena[1]+20&&x>arena[0]-20&&false);
      if(inPit(x)||inBlock(x)||near||x>WIDTH-90)continue;
      W.prop(P,x,G,i);
    }
    save("level",fb,{top:TOP});
  }
  atlas[name]=entry;
  console.log("painted",name.padEnd(10),Object.keys(entry).join(", "));
}
for(const name of Object.keys(WORLDS))if(!only.length||only.includes(name))bakeWorld(name);
B.saveAtlas();
