// Paints the Red Kingdom from godot/red.json: node bake-red-stage.js
// A battlefield in pale fog under a white sun, drained of its red. The layers slide at different
// speeds; the last one, "blood", is only shown once the red has come back.
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,sel,colors,atlas,gray,hazed,scaled,writePNG,root}=B;
const {makeFB,painter,repaint,lightPass,lamp,state,hash,rect,oval,poly,capsule,pack,tree,tufts,rubble,BAYER,C,mix,clamp}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/red.json"),"utf8"));
const VIEW_W=320,VIEW_H=180,TRAVEL=level.width-VIEW_W,G=level.ground,TOP=level.top;
const FOG=gray(.64);
const stage={};
const save=(name,fb,more)=>{repaint(fb.d,fb.w,colors);writePNG("red_"+name+".png",fb.w,fb.h,fb.d);stage[name]=Object.assign({file:"red_"+name+".png",w:fb.w,h:fb.h},more)};

/* ---------- the sky: fog, and a sun with no warmth in it ---------- */
{
  const slide=.015,rise=24,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,-rise,W,VIEW_H+rise,1),P=painter(fb);
  P.grad(-rise,G,[.3,.36,.43,.5,.56,.61,.64,.66].map(gray));
  const sx=74,sy=58;
  for(const [r,t] of [[58,.07],[40,.09],[27,.12],[19,.16]])P.light(oval([sx,sy],r,r),"#ffffff",t);
  P.oval(sx,sy,12,12,gray(.93));P.oval(sx,sy,10,10,"#ffffff");
  /* banks of fog lying across it */
  for(let i=0;i<9;i++){const x=hash(i,3)*W,y=40+hash(i,4)*70,w=50+hash(i,5)*90;P.veil(oval([x,y],w,2.2+hash(i,6)*3),gray(.7),.5)}
  /* carrion birds, far off, turning */
  for(let i=0;i<7;i++){const x=180+hash(i,11)*120,y=22+hash(i,12)*44;P.line(x-2,y-1,x,y,gray(.2));P.line(x,y,x+2,y-1.4,gray(.2))}
  repaint(fb.d,fb.w,colors);
  lightPass(fb,[lamp(sx,sy,1.3*state.tune.power,170)],state.tune.dark*.4,colors,sel.glow===15);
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
  for(let i=0;i<9;i++){const x=40+i*W/9+hash(i,21)*30;if(i%3===1)siegeTower(P,x,G-8,20,54+hash(i,22)*20,tone,dark);else engine(P,x,G-9,1.5,tone,i%2===0)}
  for(let i=0;i<60;i++){const x=hash(i,31)*W;standard(P,x,G-9,16+hash(i,32)*14,tone,tone,i)}
  stakes(P,0,W,G-9,7,tone,41);
  hazed(fb,.74,FOG);
  /* The bearer's banner, far off, is not painted here: a layer that slides cannot show it from the
     siege tower and then hide it at the front. That speck of red is left to the game to draw. */
  save("far",fb,{slide});
}

/* ---------- middle: what was left where it stopped ---------- */
{
  const slide=.5,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb),tone=C.d2,dark=C.ink;
  for(let i=0;i<34;i++){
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
  for(let i=0;i<70;i++){
    const x=180+hash(i,81)*(W-360),base=G;
    if(solids.some(s=>x>s[0]-4&&x<s[0]+s[2]+4))continue;
    if(level.pits.some(p=>x>p[0]-6&&x<p[1]+6))continue;
    const k=hash(i,82);
    if(k<.5){const l=16+hash(i,83)*16,lean=(hash(i,84)-.5)*.5;P.cap([x,base],[x+lean*l,base-l],.6,.4,PLANK_D);P.poly([[x+lean*l-1.4,base-l],[x+lean*l,base-l-4.4],[x+lean*l+1.4,base-l]],gray(.7))}
    else if(k<.72){P.poly([[x-4,base],[x-5,base-6],[x-1,base-9],[x+4,base-7],[x+5,base]],EARTH_D);P.line(x-5,base-6,x-1,base-9,LIT)}
    else if(k<.86)standard(P,x,base,34+hash(i,85)*16,INKY,gray(.44),i+200);
    else rubble(P,x-8,base+1,16,EARTH_D,LIT,i+7);
  }
  stakes(P,560,700,G,13,PLANK_D,91);stakes(P,1765,1900,G,12,PLANK_D,93);stakes(P,2540,2640,G,13,PLANK_D,95);
  /* the standards before the front: a long row of them, every one gone gray */
  for(let x=2800;x<3600;x+=38)standard(P,x,x>2960&&x<3540?124:G,58+hash(x,5)*10,INKY,gray(.5),x);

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
  for(const [x,top,w,kind] of solids){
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
  writePNG("red_level.png",fb.w,fb.h,fb.d);
  stage.level={file:"red_level.png",w:fb.w,h:fb.h,top:TOP};

  /* ---------- the old blood: only seen once the red has come back ---------- */
  const blood=makeFB(0,TOP,W,Hh,1),R1=pack("#e5453a"),R2=pack("#a8281f"),R3=pack("#6e1712");
  const put=(x,y,c)=>{x=Math.round(x);y=Math.round(y)-TOP;if(x>=0&&x<W&&y>=0&&y<blood.h&&fb.d[y*W+x])blood.d[y*W+x]=c};
  const pool=(cx,cy,rx,ry,seed)=>{for(let y=-ry;y<=ry;y++)for(let x=-rx;x<=rx;x++){const d=(x*x)/(rx*rx)+(y*y)/(ry*ry);if(d<1&&(BAYER[(cy+y)&3][(cx+x)&3]+.5)/16<1.25-d)put(cx+x,cy+y,d<.4?R2:R3)}};
  const streak=(x,y,len,c)=>{for(let k=0;k<len;k++)put(x+(hash(x,k)>.8?1:0),y+k,k<len*.5?c:R3)};
  const surface=x=>{let f=G;for(const s of solids)if(x>=s[0]&&x<s[0]+s[2]&&s[1]<f&&(s[3]==="plateau"||s[3]==="cart"))f=s[1];return f};
  for(let i=0;i<150;i++){
    const x=Math.round(200+hash(i,301)*(W-260));
    if(level.pits.some(p=>x>p[0]-8&&x<p[1]+8))continue;
    const f=surface(x),k=hash(i,302);
    if(k<.5)pool(x,f+3+Math.round(hash(i,303)*5),6+Math.round(hash(i,304)*13),2+Math.round(hash(i,305)*2),i);
    else if(k<.75)for(let d=0;d<5;d++)put(x+hash(i,d)*16-8,f+1+hash(d,i)*4,R1);
    else pool(x,f+1,3+Math.round(hash(i,306)*4),1,i);
  }
  /* down the plank walls of the trenches, down the tower, on the stakes in the pit */
  for(const [x,top,w,kind] of solids){
    if(kind==="plateau")for(const fx of [x+1,x+w-3])for(let n=0;n<3;n++)streak(fx+n%2*2,top+4+Math.round(hash(fx,n)*6),8+Math.round(hash(n,fx)*12),R2);
    if(kind==="tower")for(let n=0;n<7;n++)streak(x+6+Math.round(hash(n,x)*(w-12)),top+10+Math.round(hash(x,n)*40),14+Math.round(hash(n,7)*26),n%2?R2:R1);
    if(kind==="palisade")for(let n=0;n<3;n++)streak(x+2+n*4,top+4,10+n*5,R2);
  }
  for(const [p0,p1] of level.pits)for(let x=p0+5;x<p1-3;x+=7){const y=G+7+hash(x,3)*6;put(x,y,R1);put(x,y+1,R1);put(x-1,y+2,R2);put(x+1,y+3,R2);put(x,y+4,R3)}
  /* the most of it where the front was */
  for(let i=0;i<46;i++){const x=Math.round(3030+hash(i,401)*360);pool(x,124+3+Math.round(hash(i,402)*5),7+Math.round(hash(i,403)*16),2+Math.round(hash(i,404)*2),i)}
  writePNG("red_blood.png",blood.w,blood.h,blood.d);
  stage.blood={file:"red_blood.png",w:blood.w,h:blood.h,top:TOP};
}

/* ---------- the shut ways, drawn by the game over the stage until she opens them ---------- */
function patch(name,w,h,paintClosed,paintOpen){
  for(const [suffix,paint] of [["",paintClosed],["_open",paintOpen]]){
    const fb=makeFB(0,0,w,h,1),P=painter(fb);
    paint(P);repaint(fb.d,fb.w,colors);
    writePNG("red_"+name+suffix+".png",fb.w,fb.h,fb.d);
  }
  stage[name]={file:"red_"+name+".png",open:"red_"+name+"_open.png",w,h};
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
});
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
