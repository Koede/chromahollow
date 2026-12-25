// Paints the Red Kingdom from godot/red.json: node bake-red-stage.js
// A battlefield in a ramp of reds, from near-black blood to pale rose (bake-lib's redden), under a pale disc of a sun. The layers slide at different
// speeds; the last one, "blood", is only shown once the red has come back.
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,sel,colors,atlas,gray,hazed,scaled,writePNG,root,redden}=B;
const {makeFB,painter,repaint,lightPass,lamp,state,hash,rect,oval,poly,capsule,pack,tree,tufts,rubble,BAYER,C,mix,clamp}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/red.json"),"utf8"));
const VIEW_W=384,VIEW_H=180,TRAVEL=level.width-VIEW_W,G=level.ground,TOP=level.top;
const FOG=gray(.64);
const stage={};
/* where things stand, read from the level: the field, the bearer and the gate */
const FIELD=level.field,BOSS=level.foes.find(f=>f.kind==="bearer").x,FRONT0=BOSS-470,FRONT1=BOSS+330,SPREAD=level.width/3920;
const save=(name,fb,more)=>{repaint(fb.d,fb.w,colors);redden(fb.d);stage[name]=Object.assign(B.writeStrip("red_"+name,fb),more)};

/* ---------- the sky: fog, and a sun with no warmth in it ---------- */
{
  const slide=.015,rise=24,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,-rise,W,VIEW_H+rise,1),P=painter(fb);
  P.grad(-rise,G,[.3,.36,.43,.5,.56,.61,.64,.66].map(gray));
  const sx=74,sy=58;
  for(const [r,t] of [[58,.03],[40,.04],[27,.06],[19,.08]])P.light(oval([sx,sy],r,r),"#ffffff",t);
  P.oval(sx,sy,12,12,gray(.93));P.oval(sx,sy,10,10,"#ffffff");
  /* banks of fog lying across it */
  for(let i=0;i<9;i++){const x=hash(i,3)*W,y=40+hash(i,4)*70,w=50+hash(i,5)*90;P.veil(oval([x,y],w,2.2+hash(i,6)*3),gray(.7),.5)}
  /* carrion birds, far off, turning */
  for(let i=0;i<7;i++){const x=180+hash(i,11)*120,y=22+hash(i,12)*44;P.line(x-2,y-1,x,y,gray(.2));P.line(x,y,x+2,y-1.4,gray(.2))}
  repaint(fb.d,fb.w,colors);
  lightPass(fb,[lamp(sx,sy,1.3*state.tune.power,170)],state.tune.dark*.4,colors,sel.glow===15);
  redden(fb.d);
  writePNG("red_sky.png",fb.w,fb.h,fb.d);
  stage.sky={file:"red_sky.png",w:fb.w,h:fb.h,slide,rise};
}

/* ---------- shapes of a war, reused at every distance ---------- */
/* a siege tower: timber and hides on wheels */
function siegeTower(P,x,base,w,h,tone,dark){
  const top=base-h;
  P.poly([[x,base],[x+w*.12,top],[x+w*.88,top],[x+w,base]],tone);
  for(let y=top+h*.18;y<base-4;y+=h*.2)P.line(x+w*.1,y,x+w*.9,y,dark);
  P.line(x+w*.3,top,x+w*.22,base,dark);P.line(x+w*.7,top,x+w*.78,base,dark);
  P.rect(x+w*.06,top-h*.07,w*.88,h*.07,dark);
  P.poly([[x+w*.12,top-h*.07],[x+w*.5,top-h*.2],[x+w*.88,top-h*.07]],tone);
  P.poly([[x+w*.36,top+h*.26],[x+w*.64,top+h*.26],[x+w*.64,top+h*.44],[x+w*.36,top+h*.44]],dark);
}
/* a throwing engine with its arm up, or lying broken */
function engine(P,x,base,s,tone,broken){
  P.poly([[x-9*s,base],[x-6*s,base-9*s],[x+6*s,base-9*s],[x+9*s,base]],tone);
  if(broken){P.cap([x-2*s,base-9*s],[x+15*s,base-3*s],1.1*s,.7*s,tone);P.cap([x+15*s,base-3*s],[x+19*s,base],.8*s,.6*s,tone)}
  else{P.cap([x+4*s,base-8*s],[x-10*s,base-27*s],1.2*s,.7*s,tone);P.cap([x-10*s,base-27*s],[x-12*s,base-19*s],.5*s,.5*s,tone);P.poly([[x-14*s,base-19*s],[x-10*s,base-19*s],[x-11*s,base-15*s],[x-13.4*s,base-15*s]],tone)}
  P.oval(x-6*s,base-1.5*s,2.6*s,2.6*s,tone);P.oval(x+6*s,base-1.5*s,2.6*s,2.6*s,tone);
}
/* a standard: a pole and a rag that no longer has a color */
function standard(P,x,base,h,tone,rag,seed){
  P.cap([x,base],[x+hash(seed,1)*2-1,base-h],.8,.6,tone);
  const y=base-h+2,l=7+hash(seed,2)*8,d=hash(seed,3)*4;
  P.poly([[x+.6,y],[x+l,y+1+d*.3],[x+l-2,y+4+d*.5],[x+l*.6,y+5+d],[x+l*.5,y+8+d],[x+.6,y+9]],rag);
}
/* stakes driven in crossed, against a charge */
function stakes(P,x0,x1,base,h,tone,seed){
  for(let x=x0,i=0;x<x1;x+=5+hash(i,seed)*4,i++){
    const lean=(i%2?1:-1)*(.3+hash(i,seed+1)*.3),hh=h*(.7+hash(i,seed+2)*.5);
    P.cap([x,base],[x+lean*hh,base-hh],.9,.3,tone);
  }
}
function wagon(P,x,base,tone,dark,seed){
  P.poly([[x,base-5],[x+24,base-7],[x+26,base-3],[x+2,base-1]],tone);
  P.poly([[x+2,base-7],[x+9,base-16],[x+13,base-8]],tone);
  P.oval(x+6,base-2.5,4,4,dark);P.oval(x+6,base-2.5,2,2,tone);
  if(hash(seed,1)>.5){P.oval(x+21,base-3,4,4,dark);P.oval(x+21,base-3,2,2,tone)}
  else P.cap([x+19,base-1],[x+30,base-9],.6,.5,dark);
}

/* ---------- far: the other side's siege line, hardly more than shapes in the fog ---------- */
{
  const slide=.22,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb),tone=C.d2,dark=C.d1;
  const pts=[[0,VIEW_H]];
  for(let x=0;x<=W;x+=6)pts.push([x,G-8-5*(.5+.5*Math.sin(x*.021+1))-4*hash(Math.floor(x/30),7)]);
  pts.push([W,VIEW_H]);P.poly(pts,tone);
  for(let i=0,n=Math.round(W/150);i<n;i++){const x=40+i*W/n+hash(i,21)*30;if(i%3===1)siegeTower(P,x,G-8,20,54+hash(i,22)*20,tone,dark);else engine(P,x,G-9,1.5,tone,i%2===0)}
  for(let i=0;i<Math.round(W/26);i++){const x=hash(i,31)*W;standard(P,x,G-9,16+hash(i,32)*14,tone,tone,i)}
  stakes(P,0,W,G-9,7,tone,41);
  hazed(fb,.74,FOG);
  /* The bearer's banner, far off, is not painted here: a layer that slides cannot show it from the
     siege tower and then hide it at the front. That speck of red is left to the game to draw. */
  save("far",fb,{slide});
}

/* ---------- middle: what was left where it stopped ---------- */
{
  const slide=.5,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb),tone=C.d2,dark=C.ink;
  for(let i=0;i<Math.round(W/63);i++){
    const x=hash(i,51)*W,k=hash(i,52);
    if(k<.3)wagon(P,x,G,tone,dark,i);
    else if(k<.5)engine(P,x,G,1.9,tone,hash(i,53)>.4);
    else if(k<.62)siegeTower(P,x,G,26,70+hash(i,54)*24,tone,dark);
    else standard(P,x,G,26+hash(i,55)*20,tone,C.m1,i+90);
  }
  stakes(P,0,W,G,12,tone,61);
  for(let i=0;i<14;i++){const x=hash(i,71)*W,len=14+hash(i,72)*12;P.cap([x,G],[x+1,G-len],1.6,1,tone);tree(P,x+1,G-len,(hash(i,73)-.5)*.6,len*.6,1.1,3,tone,i*5+2)}
  hazed(fb,.46,FOG);
  save("mid",fb,{slide});
  /* the same layer once the red is back: stained where it stands (blood running from the top edge of
     every wagon, engine, tower and standard), with the dead lying along its ground line. It is painted
     over the finished picture in the blood's own colors, so the ramp does not touch them. */
  {
    const old=makeFB(0,0,W,VIEW_H,1);old.d.set(fb.d);
    const Q=painter(old),WET="#ff4a44",MID="#c4222a",SOAK="#240407",SHEEN="#ffd2cb",DEAD="#0b0204",BONE="#e7b4ae";
    const at=(x,y)=>x>=0&&x<W&&y>=0&&y<VIEW_H&&old.d[y*W+x];
    const dot=(x,y,c)=>{x=Math.round(x);y=Math.round(y);if(at(x,y))old.d[y*W+x]=pack(c)};
    for(let x=2;x<W-2;x+=5+Math.floor(hash(x,601)*6)){
      let y=0;while(y<G&&!at(x,y))y++;
      if(y>=G-3)continue;
      const len=5+Math.floor(hash(x,602)*16),wet=hash(x,603)>.5;
      for(let k=0;k<len;k++){dot(x,y+k,k<len*.6?(wet?WET:MID):SOAK);if(k%5===2)dot(x-1,y+k,SOAK)}
      dot(x,y+len,wet?WET:MID);dot(x,y+len+1,SHEEN);
    }
    for(let i=0;i<40;i++){
      const x=20+hash(i,611)*(W-40),dir=hash(i,612)>.5?1:-1,X=k=>x+dir*k;
      for(let k=-12;k<18;k++)for(let dy=0;dy<2;dy++)if(hash(k+i,dy+613)<.7)Q.dot(X(k),G-dy,hash(k,i)>.4?SOAK:MID,1);
      Q.cap([X(0),G-2],[X(9),G-2.4],2,1.8,DEAD);Q.oval(X(-2.4),G-2.6,1.9,1.9,DEAD);
      Q.cap([X(9),G-2],[X(15),G-1],1.3,1.1,DEAD);Q.line(X(-4),G-3.6,X(-1),G-4.8,BONE);
    }
    stage.mid_old=Object.assign(B.writeStrip("red_mid_old",old),{slide});
  }
}

/* ---------- the ground she marches over ---------- */
const EARTH=gray(.3),EARTH_D=gray(.22),MUD=gray(.17),PLANK=gray(.36),PLANK_D=gray(.26),INKY=gray(.06),RIM=gray(.66),LIT=gray(.5),HIDE=gray(.42);
{
  const W=level.width,Hh=VIEW_H-TOP,fb=makeFB(0,TOP,W,Hh,1),P=painter(fb),deep=VIEW_H-G;
  const solids=level.solids;
  /* behind what she touches */
  /* the keeper's post: a lean-to, a rail with chains that hold nothing */
  {
    const x=level.herder[0];
    P.poly([[x-46,G],[x-44,G-30],[x-14,G-22],[x-12,G]],EARTH_D);P.poly([[x-48,G-29],[x-10,G-19],[x-9,G-22],[x-47,G-33]],PLANK);
    P.line(x-48,G-33,x-10,G-22,RIM);
    for(const px of [x+26,x+58]){P.rect(px,G-20,2,20,PLANK_D);P.line(px,G-20,px+1,G-20,RIM)}
    P.rect(x+24,G-17,38,2,PLANK_D);P.line(x+24,G-17,x+61,G-17,LIT);
    for(const cx of [x+33,x+44,x+53])for(let k=0;k<4;k++)P.dot(cx+(k%2),G-14+k*3,gray(.8));
  }
  /* shields and spears left standing where their owners stopped */
  const roadAt=x=>{let f=G;for(const s of solids)if(x>=s[0]&&x<=s[0]+s[2]&&s[1]<f&&s[3]==="plateau")f=s[1];return f};
  for(let i=0;i<Math.round(70*SPREAD*1.3);i++){
    const x=180+hash(i,81)*(W-360),base=roadAt(x);
    if(solids.some(s=>s[3]!=="plateau"&&x>s[0]-24&&x<s[0]+s[2]+24))continue;
    if(level.pits.some(p=>x>p[0]-6&&x<p[1]+6))continue;
    const k=hash(i,82);
    if(k<.5){const l=16+hash(i,83)*16,lean=(hash(i,84)-.5)*.5;P.cap([x,base],[x+lean*l,base-l],.6,.4,PLANK_D);P.poly([[x+lean*l-1.4,base-l],[x+lean*l,base-l-4.4],[x+lean*l+1.4,base-l]],gray(.7))}
    else if(k<.72){P.poly([[x-4,base],[x-5,base-6],[x-1,base-9],[x+4,base-7],[x+5,base]],EARTH_D);P.line(x-5,base-6,x-1,base-9,LIT)}
    else if(k<.86)standard(P,x,base,34+hash(i,85)*16,INKY,gray(.44),i+200);
    else rubble(P,x-8,base+1,16,EARTH_D,LIT,i+7);
  }
  stakes(P,560,700,G,13,PLANK_D,91);stakes(P,1765,1900,G,12,PLANK_D,93);stakes(P,FIELD[0]+20,FIELD[0]+120,124,13,PLANK_D,95);
  /* the standards before the front: a long row of them, every one gone gray */
  for(let x=FRONT0;x<FRONT1;x+=38)standard(P,x,roadAt(x),58+hash(x,5)*10,INKY,gray(.5),x);

  /* raised ground, held up with planks; the trenches are what lies between */
  function plateau(x,top,w){
    P.rect(x,top,w,G-top+deep,EARTH);
    for(let i=0;i<w*.5;i++){const px=x+2+hash(i,x+1)*(w-6),py=top+6+hash(i,x+2)*(G-top+deep-9);P.rect(px,py,2+hash(i,x+3)*5,1.6,hash(i,x+4)>.5?EARTH_D:gray(.34))}
    P.rect(x,top,w,3,gray(.42));P.line(x,top,x+w-1,top,RIM);
    /* plank walls on the trench sides, and a line of sandbags along each lip */
    for(const fx of [x,x+w-5]){
      for(let py=top+4;py<G;py+=1)P.line(fx,py,fx+4,py,(Math.floor(py/7)+Math.floor(fx))%2?PLANK:PLANK_D);
      P.rect(fx,top+3,5,1,INKY);P.rect(fx,G-9,5,1,INKY);P.line(fx+(fx===x?0:4),top+3,fx+(fx===x?0:4),G,INKY);
    }
    for(let bx=x+1;bx<x+w-7;bx+=9)if(bx<x+26||bx>x+w-34){P.oval(bx+4,top-2,4.6,2.6,gray(.38));P.line(bx+1,top-3.4,bx+7,top-3.4,LIT);P.line(bx,top,bx+8,top,INKY)}
  }
  function palisade(x,top,w){
    /* a tall palisade is dark and pale logs by turns, counted from its first log so that it looks
       the same wherever it stands, and is bound twice; a low one is all pale logs, bound once */
    const tall=G-top>60;
    for(let lx=x,i=0;lx<x+w;lx+=4,i++){P.rect(lx,top+2,4,G-top-2,tall&&i%2===0?PLANK_D:PLANK);P.line(lx,top+2,lx,G,INKY)}
    P.line(x+w-1,top+2,x+w-1,G,LIT);P.rect(x-1,top,w+2,3,gray(.2));P.line(x-1,top,x+w,top,RIM);
    for(let lx=x;lx<x+w;lx+=4)P.poly([[lx,top],[lx+2,top-5],[lx+4,top]],PLANK_D);
    P.rect(x-1,top+16,w+2,2,INKY);if(tall)P.rect(x-1,G-22,w+2,2,INKY);
  }
  function cart(x,top,w){
    P.rect(x,top+3,w,G-top-9,PLANK_D);P.rect(x,top,w,4,PLANK);P.line(x,top,x+w-1,top,RIM);
    for(let lx=x+5;lx<x+w;lx+=6)P.line(lx,top+4,lx,G-7,INKY);
    P.oval(x+7,G-6,6,6,INKY);P.oval(x+7,G-6,3.4,3.4,PLANK_D);P.oval(x+w-7,G-6,6,6,INKY);P.oval(x+w-7,G-6,3.4,3.4,PLANK_D);
  }
  function tower(x,top,w){
    P.rect(x,top+4,w,G-top-4,HIDE);
    for(let py=top+10,r=0;py<G-8;py+=17,r++){P.rect(x,py,w,2,INKY);P.line(x+(r%2?6:w-7),py,x+(r%2?w-7:6),py+17,PLANK_D)}
    for(const fx of [x,x+w-4]){P.rect(fx,top+4,4,G-top-4,PLANK_D);P.line(fx,top+4,fx,G,INKY)}
    P.line(x+w-1,top+4,x+w-1,G,LIT);
    for(let i=0;i<10;i++){const px=x+6+hash(i,x)*(w-14),py=top+12+hash(i,x+1)*(G-top-30);P.rect(px,py,3+hash(i,x+2)*5,1,gray(.34))}
    P.rect(x-3,top,w+6,5,gray(.2));P.line(x-3,top,x+w+2,top,RIM);P.line(x-3,top+4,x+w+2,top+4,INKY);
    P.oval(x+10,G-5,6,6,INKY);P.oval(x+10,G-5,3,3,PLANK_D);P.oval(x+w-10,G-5,6,6,INKY);P.oval(x+w-10,G-5,3,3,PLANK_D);
    /* the drawbridge it never let down */
    P.rect(x+w-2,top+8,3,34,PLANK);P.line(x+w+1,top+8,x+w+1,top+41,RIM);
  }
  /* the rampart at the back of the front, with a way through that is shut */
  function rampart(x,top,w){
    P.rect(x-6,TOP,w+12,G-TOP,gray(.26));
    for(let py=TOP+6,r=0;py<124;py+=9,r++){P.line(x-6,py,x+w+5,py,INKY);for(let lx=x-6+(r%2)*6;lx<x+w+6;lx+=12)P.line(lx,py,lx,py+8,gray(.2))}
    P.line(x+w+5,TOP,x+w+5,124,LIT);P.line(x-6,TOP,x-6,124,INKY);
  }
  for(const [x,top,w,kind] of solids){
    if(kind==="plateau")plateau(x,top,w);
  }
  for(const [i,[x,top,w,kind]] of solids.entries()){
    if(i===level.field_gate)continue;
    if(kind==="palisade")palisade(x,top,w);
    else if(kind==="cart")cart(x,top,w);
    else if(kind==="tower")tower(x,top,w);
    else if(kind==="gate")rampart(x,top,w);
  }
  /* lantern posts, standing on whatever is under them */
  const floorAt=x=>{let f=G;for(const s of solids)if(x>=s[0]&&x<=s[0]+s[2]&&s[1]<f&&s[3]==="plateau")f=s[1];return f};
  stage.lanternY=level.lanterns.map(floorAt);
  for(const x of level.lanterns){
    const f=floorAt(x);
    P.cap([x,f],[x,f-30],1.1,.9,INKY);P.cap([x,f-30],[x+5,f-32],.8,.8,INKY);
    P.rect(x+2,f-31,6,7,INKY);P.rect(x+3,f-30,4,5,gray(.2));P.poly([[x+1,f-31],[x+5,f-35],[x+9,f-31]],INKY);P.rect(x+3,f-24,4,1,INKY);
  }
  /* the open ground: churned mud, duckboards in the trenches */
  const ground=[];let from=0;
  for(const [p0,p1] of level.pits){ground.push([from,p0]);from=p1}
  ground.push([from,W]);
  const onPlateau=x=>solids.some(s=>s[3]==="plateau"&&x>=s[0]&&x<s[0]+s[2]);
  for(const [x0,x1] of ground){
    for(let x=x0;x<x1;x++){
      if(onPlateau(x))continue;
      for(let y=G;y<VIEW_H;y++){const d=y-G;fb.d[(y-TOP)*fb.w+x]=pack(d<2?gray(.4):d<11?((BAYER[y&3][x&3]+.5)/16<.3?gray(.3):gray(.24)):MUD)}
    }
    for(let i=0;i<(x1-x0)*.4;i++){
      const x=x0+2+hash(i,x0+13)*(x1-x0-8),y=G+3+hash(i,x0+14)*(deep-6);
      if(onPlateau(x))continue;
      P.rect(x,y,3+hash(i,x0+15)*7,1.4,hash(i,x0+16)>.6?gray(.4):gray(.14));
    }
    for(let x=x0;x<x1;x++)if(!onPlateau(x))fb.d[(G-TOP)*fb.w+x]=pack(RIM);
  }
  /* duckboards along the trench floors */
  for(const [a,b] of [[1180,1300],[1420,1640]])for(let x=a+6;x<b-8;x+=10){P.rect(x,G,8,2,PLANK);P.line(x,G,x+7,G,RIM);P.line(x+8,G,x+9,G,INKY)}
  tufts(P,60,460,G+.4,gray(.3),9,97,4);
  /* the pit, with what waits in it */
  for(const [p0,p1] of level.pits){
    P.rect(p0,G,p1-p0,deep,"#020203");P.rect(p0-1,G,3,deep,INKY);P.rect(p1-2,G,3,deep,INKY);
    for(let x=p0+5;x<p1-3;x+=7){P.poly([[x-1.6,VIEW_H],[x,G+7+hash(x,3)*6],[x+1.6,VIEW_H]],gray(.3));P.dot(x,G+7+hash(x,3)*6,gray(.8))}
  }
  repaint(fb.d,fb.w,colors);
  redden(fb.d);
  stage.level=Object.assign(B.writeStrip("red_level",fb),{top:TOP});

  /* ---------- the old blood: only seen once the red has come back ----------
     Not puddles: the whole field remembers. The ground is soaked dark and wet-bright where it is
     freshest, the dead lie where they fell (soldiers, beasts), weapons stand in the ground, blood
     runs down every wall, tower and post, with drag marks and hands on the timber. Three tones,
     none of them in the ground's ramp: wet (the brightest saturated red), soaked (nearly black)
     and a pale sheen where it is wet. */
  const blood=makeFB(0,TOP,W,Hh,1),BP=painter(blood);
  const WET="#ff4a44",MID="#c4222a",SOAK="#240407",SHEEN="#ffd2cb",DEAD="#2b0509",BONE="#c98a88";
  const R1=pack(WET),R2=pack(MID),R3=pack(SOAK),R4=pack(SHEEN);
  const onArt=(x,y)=>x>=0&&x<W&&y>=0&&y<blood.h&&fb.d[y*W+x];
  const put=(x,y,c,any)=>{x=Math.round(x);y=Math.round(y)-TOP;if(x>=0&&x<W&&y>=0&&y<blood.h&&(any||fb.d[y*W+x]))blood.d[y*W+x]=c};
  const surface=x=>{let f=G;for(const s of solids)if(x>=s[0]&&x<s[0]+s[2]&&s[1]<f&&(s[3]==="plateau"||s[3]==="cart"))f=s[1];return f};
  const clear=(x,m)=>!level.pits.some(p=>x>p[0]-m&&x<p[1]+m)&&!solids.some(s=>s[3]!=="plateau"&&s[3]!=="cart"&&x>s[0]-m&&x<s[0]+s[2]+m);
  /* ground soaked: a dark dithered stain with a wet-bright rim on its upper edge and a sheen or two */
  const soak=(cx,cy,rx,ry)=>{
    /* a pool: a ragged filled body of dark wet blood (its edge wobbles with the angle, so no two are the
       same oval), thinning to a dither at the rim, one thin lit lip along the top and a sheen on it */
    const ph=hash(cx,cy)*6.283,a1=.18+hash(cx,5)*.16,a2=.1+hash(cy,7)*.14;
    for(let y=-ry-1;y<=ry+1;y++)for(let x=-rx-1;x<=rx+1;x++){
      const ang=Math.atan2(y/ry,x/rx),wob=1+a1*Math.sin(ang*3+ph)+a2*Math.sin(ang*5+ph*2),d=((x*x)/(rx*rx)+(y*y)/(ry*ry))/(wob*wob);
      if(d>=1)continue;
      if(d<.62||(BAYER[(cy+y)&3][(cx+x)&3]+.5)/16<(1-d)*2.6)put(cx+x,cy+y,R3);
    }
    for(let x=-rx;x<=rx;x++){
      const t=(x/rx);if(Math.abs(t)>.8)continue;
      const y=-Math.round(ry*Math.sqrt(1-t*t)*.78);
      put(cx+x,cy+y,hash(x,cx)>.5?R2:R3);if(Math.abs(t)<.5&&hash(x,cx+3)>.4)put(cx+x,cy+y+1,R2);
    }
    if(rx>6)put(cx+Math.round((hash(cx,1)-.5)*rx*.8),cy-Math.round(ry*.4),R1);
    if(rx>12)put(cx+Math.round((hash(cx,2)-.5)*rx),cy-Math.round(ry*.45),R4);
  };
  const streak=(x,y,len,wet)=>{for(let k=0;k<len;k++){const c=k<len*.6?(wet?R2:R3):R3;put(x,y+k,c);put(x+1,y+k,k<len*.6?R3:R3);if(k%7===3)put(x-1,y+k,R3)}put(x,y+len,R2);put(x+1,y+len,R3);put(x,y+len+1,wet?R1:R2)};
  /* spatter thrown across: arcs of drops, the pale sheen on some */
  const spatter=(x,y,dir,n)=>{n=Math.ceil(n*.6);for(let i=0;i<n;i++){const t=i/n,px=x+dir*t*(8+hash(x,i)*16),py=y-Math.sin(t*Math.PI)*(3+hash(i,x)*7)+t*4;put(px,py,hash(i,x+3)>.35?R1:R2);if(i%4===0)put(px+dir,py,R3)}};
  /* a fallen soldier, lying along the ground: helmet and armor edges pale, the rest dark, a stain under */
  const soldier=(x,f,dir,seed)=>{
    soak(x+dir*8,f+2,16+Math.round(hash(seed,1)*8),3);
    const X=k=>x+dir*k;
    BP.cap([X(0),f-2.6],[X(13),f-3.4],3,2.6,DEAD);          /* torso */
    BP.oval(X(-3.5),f-3.6,2.7,2.7,DEAD);                    /* head */
    BP.line(X(-5.8),f-4.6,X(-1.6),f-6.2,BONE);              /* helmet rim */
    BP.cap([X(13),f-3],[X(22),f-1.4],2,1.6,DEAD);           /* legs */
    BP.cap([X(13),f-3.6],[X(24),f-4.6],1.7,1.4,DEAD);
    BP.cap([X(2),f-4.6],[X(8),f-7.6],1.5,1.2,DEAD);         /* an arm thrown up */
    BP.cap([X(8),f-7.6],[X(12),f-6.4],1.2,1,DEAD);
    for(let k=2;k<12;k+=3)put(X(k),f-5.7,BONE,1);           /* armor plates catching the light */
    if(hash(seed,2)>.4){BP.cap([X(-8),f-.8],[X(-8)+dir*(-2),f-14],.5,.4,DEAD);put(X(-8)-dir*2,f-14,BONE,1)} /* a broken spear in the ground */
    for(let k=0;k<5;k++)put(X(-6+k*5),f-.3,R1,1);
  };
  /* a fallen war beast: a heap with the horns still up */
  const carcass=(x,f,dir,seed)=>{
    soak(x,f+2,24,3);
    BP.cap([x-dir*8,f-5],[x+dir*10,f-6],6.5,5.5,DEAD);
    BP.oval(x+dir*16,f-3.6,4.3,3.6,DEAD);
    BP.cap([x+dir*17,f-6],[x+dir*22,f-12],.9,.5,BONE);BP.cap([x+dir*15,f-6],[x+dir*17,f-13],.9,.5,BONE);
    BP.cap([x-dir*14,f-3],[x-dir*22,f-1],2,1.6,DEAD);
    for(let k=0;k<6;k++)put(x-dir*8+dir*k*3,f-10.5+hash(k,seed),BONE,1);
    spatter(x,f-8,dir,8);
  };
  /* the ground, soaked: the whole length of the field, thicker toward the front */
  for(let i=0;i<Math.round(260*SPREAD);i++){
    const x=Math.round(120+hash(i,301)*(W-180));
    if(!clear(x,8))continue;
    if(hash(i,309)>.3+.55*(1-Math.min(1,Math.abs(x-BOSS)/6000)))continue; /* thinner the farther from the banner, and never crowded even close to it */
    const f=surface(x),k=hash(i,302);
    if(k<.55)soak(x,f+3+Math.round(hash(i,303)*6),6+Math.round(hash(i,304)*18),2+Math.round(hash(i,305)*3));
    else if(k<.8)spatter(x,f-1-Math.round(hash(i,307)*3),hash(i,308)>.5?1:-1,10);
    else soak(x,f+1,3+Math.round(hash(i,306)*4),1);
  }
  /* those who fell, and the beasts that fell with them */
  for(let i=0;i<Math.round(46*SPREAD);i++){
    const x=Math.round(210+hash(i,311)*(W-300));
    if(!clear(x,28))continue;
    const f=surface(x),dir=hash(i,312)>.5?1:-1;
    if(hash(i,313)>.82)carcass(x,f,dir,i);else soldier(x,f,dir,i);
  }
  /* heaps: where the fighting was thickest, several lying across one another */
  /* spaced enough that neighboring heaps' dithered pools never run into each other */
  for(const hx of [640,1180,1760,2290,3100,3900,4600,5500,6300,7100,7800,BOSS-420,BOSS-210,BOSS-40,BOSS+130]){
    if(!clear(hx,26))continue;
    const f=surface(hx);
    for(let j=0;j<4;j++)soldier(hx+j*7-10,f-(j%2?2:0),j%2?1:-1,hx+j*13);
    carcass(hx+34,f,-1,hx);
  }
  /* blood down every wall: the banks of the trenches, the palisades, the towers, the carts, the rampart; hands on the timber */
  for(const [x,top,w,kind] of solids){
    /* looser than one streak per 16px, so a long wall does not turn into a picket of even stripes */
    const n=Math.max(1,Math.round(w/26));
    for(let k=0;k<n;k++){
      const sx=x+2+Math.round(hash(k,x+5)*(w-5)),len=8+Math.round(hash(k,x+6)*Math.min(40,G-top-8));
      streak(sx,top+3+Math.round(hash(k,x+7)*5),len,hash(k,x+8)>.5);
    }
    if(kind==="plateau")for(const fx of [x+1,x+w-3])for(let k=0;k<4;k++)streak(fx+k%2*2,top+4+Math.round(hash(fx,k)*8),10+Math.round(hash(k,fx)*16),k%2===0);
    if(kind==="tower"||kind==="palisade"||kind==="gate")for(let k=0;k<3;k++){
      const hx=x+4+Math.round(hash(k,x+9)*(w-12)),hy=top+16+Math.round(hash(x,k+9)*Math.min(50,G-top-24));
      for(const [dx,dy] of [[0,0],[1,0],[2,0],[3,1],[0,1],[1,1],[2,1],[-1,2],[0,2],[1,2],[2,2],[0,3],[1,3],[2,3]])put(hx+dx,hy+dy,R2);
      for(let d=0;d<8;d++)put(hx+1,hy+4+d,d<5?R2:R1);
    }
    /* drag marks along the foot of a wall: something was hauled away */
    if(kind==="plateau"||kind==="cart")for(let d=0;d<w*.6;d++)put(x+4+d,G-1-((d/9)|0)%2,hash(d,x)>.3?R3:R2);
  }
  /* the stakes in the pit and the siege line's ground, the front above all */
  for(const [p0,p1] of level.pits)for(let x=p0+5;x<p1-3;x+=7){const y=G+7+hash(x,3)*6;put(x,y,R1);put(x,y+1,R1);put(x-1,y+2,R2);put(x+1,y+3,R2);put(x,y+4,R3)}
  /* this band already carries the general ground stains above (they thicken toward the banner too),
     so it adds only a modest amount more, not a second coat over the same ground */
  for(let i=0;i<40;i++){const x=Math.round(BOSS-280+hash(i,401)*430);if(!clear(x,6))continue;const f=surface(x);if(hash(i,405)>.7)soldier(x,f,hash(i,406)>.5?1:-1,i+500);else soak(x,f+3+Math.round(hash(i,402)*5),7+Math.round(hash(i,403)*18),2+Math.round(hash(i,404)*3))}
  /* the standards of the front, soaked to the rags */
  for(let x=FRONT0;x<FRONT1;x+=38){const base=roadAt(x),top=base-(58+hash(x,5)*10);for(let k=0;k<10;k++)put(x+1+(k%3),top+3+k,k<6?R2:R3,1);for(let k=0;k<4;k++)streak(x+3+k%2,top+10+k,12+k*4,k%2===0)}
  stage.blood=Object.assign(B.writeStrip("red_blood",blood),{top:TOP});
}

/* ---------- the shut ways, drawn by the game over the stage until she opens them ---------- */
function patch(name,w,h,paintClosed,paintOpen,ox,oy){
  for(const [suffix,paint] of [["",paintClosed],["_open",paintOpen]]){
    const fb=makeFB(0,0,w,h,1),P=painter(fb);
    paint(P);repaint(fb.d,fb.w,colors);redden(fb.d);
    writePNG("red_"+name+suffix+".png",fb.w,fb.h,fb.d);
  }
  stage[name]={file:"red_"+name+".png",open:"red_"+name+"_open.png",w,h,ox:ox||0,oy:oy||0};
}
/* the mark of a sealed way: bound with pale cord, knotted over a pale disc */
function sealMark(P,cx,cy,r){
  P.oval(cx,cy,r,r,gray(.85));P.oval(cx,cy,r-1.4,r-1.4,gray(.2));
  P.line(cx-r+1,cy+r-1,cx+r-1,cy-r+1,gray(.85));P.line(cx-r+2,cy+r-1,cx+r-1,cy-r+2,gray(.85));
}
/* the gate through the rampart, as tall as the wall she fought in front of (drawn from y=40 to the plateau) */
patch("gate",32,84,P=>{
  P.rect(0,0,32,84,gray(.2));P.rect(3,4,26,80,PLANK_D);
  for(let x=3;x<29;x+=5)P.line(x,4,x,83,INKY);
  P.rect(3,20,26,3,INKY);P.rect(3,58,26,3,INKY);P.poly([[3,4],[16,-2],[29,4]],gray(.2));
  for(const y of [30,44,50])P.line(1,y,31,y+((y/2)%2?3:-3),gray(.8));
  sealMark(P,16,40,6);
},P=>{
  P.rect(0,0,32,84,gray(.2));P.rect(3,4,26,80,"#020203");
  P.poly([[3,4],[9,6],[10,83],[3,83]],PLANK_D);P.poly([[29,4],[24,7],[23,83],[29,83]],PLANK_D);
  P.line(9,6,10,83,RIM);P.line(4,30,8,33,gray(.8));P.line(25,46,29,43,gray(.8));
},6,84);
/* the kennel door in the trench wall, and what is behind it */
patch("kennel",26,26,P=>{
  P.rect(0,0,26,26,PLANK_D);for(let x=0;x<26;x+=5)P.line(x,0,x,25,INKY);
  P.rect(0,0,26,2,INKY);P.rect(0,12,26,2,INKY);
  P.line(0,6,25,19,gray(.8));P.line(0,19,25,6,gray(.8));
  sealMark(P,13,13,5);
},P=>{
  P.rect(0,0,26,26,"#020203");P.rect(0,0,26,2,INKY);P.rect(0,0,2,26,PLANK_D);P.rect(24,0,2,26,PLANK_D);
  /* small face plates on pegs: the young ones never wore them out */
  for(const [x,y,s] of [[5,6,1],[11,5,.8],[17,7,.9],[8,14,.7],[15,15,.8]]){P.dot(x+1,y-2,gray(.5));P.poly([[x,y],[x+5*s,y+1*s],[x+6*s,y+3*s],[x+2*s,y+4*s],[x-.6,y+2.4*s]],gray(.8));P.dot(x+2,y+1,"#020203")}
  P.line(3,22,22,22,gray(.4));for(const x of [5,10,15,20])P.oval(x,23.5,1.6,1.2,gray(.5));
});

/* a plank door in a wall, the two the climb added: the shed, and the council tower with its bill */
const door=P=>{
  P.rect(0,0,24,40,gray(.2));P.rect(2,3,20,37,PLANK);for(let x=6;x<22;x+=5)P.line(x,3,x,39,INKY);
  P.rect(2,10,20,2,INKY);P.rect(2,30,20,2,INKY);for(const x of [3,8,13,18]){P.dot(x,10,gray(.6));P.dot(x,30,gray(.6))}
  P.line(0,0,23,0,RIM);P.oval(18,21,1.6,1.6,gray(.75));
};
const room=P=>{P.rect(0,0,24,40,gray(.3));P.rect(2,2,20,38,"#020203");P.line(0,0,23,0,RIM);P.line(2,3,2,39,PLANK_D)};
patch("shed",24,40,P=>{door(P);sealMark(P,11,20,5)},P=>{
  room(P);
  /* a cold brazier on three legs, and a cairn of stones */
  P.poly([[4,29],[13,29],[11,33],[6,33]],gray(.5));P.line(4,29,13,29,gray(.8));P.line(6,33,4,39,gray(.4));P.line(11,33,13,39,gray(.4));P.line(8,33,8,39,gray(.4));
  P.oval(18,37,4,3,gray(.45));P.oval(17,32,3,2.6,gray(.55));P.oval(18,28,2,2,gray(.65));
},12,40);
patch("playbill",24,40,P=>{door(P);sealMark(P,11,20,5)},P=>{
  room(P);
  P.poly([[5,8],[13,8],[11,13],[15,17],[19,16],[19,26],[5,26]],gray(.82));P.dot(12,8,gray(.4));
  for(const y of [12,15,19,22])P.line(7,y,y<18?10:17,y,gray(.3));
},12,40);
/* the palisade at the field's far end, until the last wave is down */
{
  const s=level.solids[level.field_gate],w=s[2]+2,h=level.ground-24-s[1];
  const fb=makeFB(0,0,w,h+5,1),P=painter(fb);
  for(let lx=1,i=0;lx<w-1;lx+=4,i++){P.rect(lx,7,4,h-2,i%2?PLANK:PLANK_D);P.line(lx,7,lx,h+4,INKY);P.poly([[lx,7],[lx+2,0],[lx+4,7]],PLANK_D);P.dot(lx+2,1,RIM)}
  for(let y=20;y<h;y+=48){P.rect(0,y,w,3,INKY);P.line(0,y,w-1,y,gray(.5))}
  P.line(w-2,7,w-2,h+4,LIT);
  repaint(fb.d,fb.w,colors);redden(fb.d);writePNG("red_fieldgate.png",fb.w,fb.h,fb.d);
  stage.fieldgate={file:"red_fieldgate.png",w:fb.w,h:fb.h};
}

/* ---------- in front of everything: stakes and stones along the bottom edge of the screen ---------- */
{
  const slide=1.35,H=34,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,VIEW_H-H,W,H,1),P=painter(fb),P2=scaled(P,2,0,0),k="#0c0a13",k2="#171322";
  for(let x=60+hash(0,501)*140,i=0;x<W;i++){
    const w=24+hash(i,502)*36;
    if(i%3===1)stakes(P,x,x+w,VIEW_H+2,17+hash(i,505)*8,k,520+i);
    else rubble(P2,x/2,VIEW_H/2+1.5,w/2,k,k2,500+i*7);
    tufts(P2,(x-8)/2,(x+w+8)/2,VIEW_H/2,k,4+Math.round(hash(i,503)*4),510+i,4);
    x+=w+170+hash(i,504)*200;
  }
  save("fore",fb,{slide,top:VIEW_H-H});
}

atlas.red=stage;
B.saveAtlas();
console.log("painted the Red Kingdom:",Object.keys(stage).join(", "));
