// Paints what stands and moves in the Drowned Cathedral: node bake-blue-things.js
//   blue_stone_N.png  the floor, walls, pool beds, spouts, altar and dock, laid out from godot/blue.json,
//                     in pieces 2048 px wide (some phones take no wider texture)
//   blue_*.png        strips of frames: water, falls, ice, the Keeper's wave and tears, bells, the boat and
//                     ferryman, the bell-ringer, and the four sea things
// Painted in grays by the art guide's painter, rimmed and outlined, then put through the blue ramp.
// godot/blue_art.gd draws them; the atlas entry is "blue_art".
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,colors,atlas,gray:g,writePNG,root,bluen}=B;
const {makeFB,painter,repaint,hash,oval,poly,pack,mix}=S;
const lv=JSON.parse(fs.readFileSync(path.join(root,"godot/blue.json"),"utf8"));
const out={};

/* ---------- finishing: a rim of light along every upper edge, then an ink line round the whole figure ---------- */
function finish(fb,rim,ink){
  const {d,w,h}=fb,src=d.slice(),R=pack(g(rim)),K=pack(g(ink));
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const i=y*w+x;
    if(src[i]){if(rim&&(y===0||!src[i-w]))d[i]=R}
    else if((x>0&&src[i-1])||(x<w-1&&src[i+1])||(y>0&&src[i-w])||(y<h-1&&src[i+w]))d[i]=K;
  }
}
/* a strip of frames fw x fh; (ox,oy) is the point in a frame that the game places */
function strip(name,fw,fh,ox,oy,frames,o){
  o=o||{};
  const all=new Uint32Array(fw*frames.length*fh);
  frames.forEach((draw,k)=>{
    const fb=makeFB(0,0,fw,fh,1);draw(painter(fb),ox,oy);
    repaint(fb.d,fb.w,colors);
    if(o.lift){for(let i=0;i<fb.d.length;i++)if(fb.d[i])fb.d[i]=mix(fb.d[i],pack("#ffffff"),o.lift)}
    if(o.rim!==undefined)finish(fb,o.rim,o.ink===undefined?.03:o.ink);
    bluen(fb.d);
    for(let y=0;y<fh;y++)all.set(fb.d.subarray(y*fw,(y+1)*fw),y*fw*frames.length+k*fw);
  });
  const file="blue_"+name+".png";
  writePNG(file,fw*frames.length,fh,all);
  out[name]={file,fw,fh,n:frames.length,ox,oy};
}
const range=(n,f)=>Array.from({length:n},(_,i)=>f(i));

/* ---------- the stone ---------- */
{
  const G=lv.ground,TOP=lv.top,WIDTH=lv.width,DEEP=G+240,H=DEEP-TOP,fb=makeFB(0,TOP,WIDTH,H,1),P=painter(fb);
  /* courses of dressed stone inside a box: staggered joints, each block a shade of its own, the lit lip of each */
  function masonry(x0,y0,w,h,base,seed){
    P.rect(x0,y0,w,h,g(base));
    for(let y=y0,r=0;y<y0+h;r++){
      const ch=r?11:9,hh=Math.min(ch,y0+h-y);
      for(let x=x0-((r*13+seed)%24),i=0;x<x0+w;i++){
        const bw=18+Math.floor(hash(r*31+i,seed)*16),a=Math.max(x0,x),b=Math.min(x0+w,x+bw),k=hash(i*7+r,seed+3);
        if(b>a){
          const fade=Math.max(0,(y-G)/300),t=Math.max(.04,base+(k-.5)*.07-fade*.16);
          P.rect(a,y,b-a,hh,g(t));
          P.rect(a,y,b-a,1,g(t+.06));
          P.rect(a,y+hh-1,b-a,1,g(t*.45));
          if(x>x0)P.rect(a,y,1,hh,g(t*.45));
          if(k>.86&&b-a>8)P.line(a+4,y+2,a+4+hash(i,seed+5)*7,y+hh-3,g(t*.5));
          if(k<.1&&b-a>8)P.dith(oval([(a+b)/2,y+hh/2],(b-a)/3,hh/3),g(t+.1),.5);
        }
        x+=bw;
      }
      y+=ch;
    }
  }
  /* the coping: the worn lip she walks on */
  function coping(x0,y,w){
    P.rect(x0,y,w,1,g(.66));P.rect(x0,y+1,w,2,g(.42));P.rect(x0,y+3,w,1,g(.1));
    for(let x=x0+9;x<x0+w-4;x+=19+((x*7)%23)){P.rect(x,y,1,3,g(.14));if(hash(x,9)>.6)P.rect(x+3,y,4,1,g(.3))}
    for(let x=x0+5;x<x0+w-3;x+=11){if(hash(x,11)>.72){const l=2+hash(x,12)*6;P.line(x,y+4,x,y+4+l,g(.34));P.dot(x,y+5+l,g(.46),1)}}
  }
  const holes=(lv.pits||[]).map(p=>[p[0],p[1],null]).concat(lv.basins.map(b=>[b.x0,b.x1,b.bed])).sort((a,b)=>a[0]-b[0]);
  let x=0;
  for(const [a,b,bed] of holes.concat([[WIDTH,WIDTH,null]])){
    if(a>x){
      masonry(x,G,a-x,DEEP-G,.2,x%97);coping(x,G,a-x);
      /* the edges of the run, where it drops into water */
      if(x>0)P.rect(x,G,2,DEEP-G,g(.34));
      if(a<WIDTH)P.rect(a-2,G,2,DEEP-G,g(.1));
    }
    x=Math.max(x,b);
  }
  for(const b of lv.basins){
    const w=b.x1-b.x0;
    /* the back of the well: deeper stone, faintly jointed */
    for(let y=G+4;y<b.bed;y+=14){P.rect(b.x0+2,y,w-4,1,g(.09));for(let xx=b.x0+8+((y/14|0)%2)*11;xx<b.x1-4;xx+=22)P.rect(xx,y,1,13,g(.09))}
    masonry(b.x0,b.bed,w,DEEP-b.bed,.17,b.x0%89);
    P.rect(b.x0,b.bed,w,1,g(.4));
    for(let xx=b.x0+6;xx<b.x1-8;xx+=17+((xx*3)%19)){const k=hash(xx,21);
      if(k>.62)P.poly([[xx,b.bed],[xx+3,b.bed-3-k*3],[xx+8,b.bed]],g(.24));
      else if(k<.3)for(let j=0;j<3;j++)P.line(xx+j*2,b.bed,xx+j*2+(hash(xx,j)-.5)*6,b.bed-7-hash(xx+j,22)*14,g(.3));}
  }
  /* walls and plateaus; a slick one is wet and seamless-faced, so it cannot be held */
  for(const s of lv.solids||[]){
    const [sx,sy,sw,kind]=s,bottom=s.length>4?s[4]:G,h=bottom-sy,hang=bottom<G-.5;
    if(h<=0)continue;
    masonry(sx,sy,sw,h,.21,sx%83);
    for(let xx=sx+5;xx<sx+sw-3;xx+=9+((xx*5)%11)){
      const y0=sy+4+hash(xx,31)*Math.max(1,h-30),l=8+hash(xx,32)*34;
      P.line(xx,y0,xx,Math.min(bottom-1,y0+l),g(kind==="slick"?.36:.26));
      P.dot(xx,Math.min(bottom-1,y0+l),g(.62),1);
    }
    coping(sx,sy,sw);
    P.rect(sx,sy,2,h,g(.38));P.rect(sx+sw-3,sy,3,h,g(.08));
    if(hang){
      P.rect(sx,bottom-3,sw,3,g(.12));
      for(let xx=sx+4;xx<sx+sw-3;xx+=8){const l=3+hash(xx,33)*9;P.poly([[xx-2,bottom],[xx+3,bottom],[xx+.5,bottom+l]],g(.17));if(l>9)P.dot(xx,bottom+l+2,g(.6),1)}
    }
  }
  /* the falls' spouts: a stone head in the dark with an open mouth */
  const spout=(cx,y,w)=>{
    P.rect(cx-w/2-5,y-9,w+10,9,g(.24));P.rect(cx-w/2-5,y-9,w+10,1,g(.5));P.rect(cx-w/2-7,y-12,w+14,3,g(.3));P.rect(cx-w/2-7,y-12,w+14,1,g(.55));
    P.rect(cx-w/2,y-2,w,4,g(.05));P.rect(cx-w/2-2,y+2,w+4,1,g(.36));
    P.dot(cx-w/2-2,y-6,g(.62),1);P.dot(cx+w/2+1,y-6,g(.62),1);
  };
  for(const f of lv.falls||[])spout(f.x+f.w/2,f.top,f.w);
  for(const d of lv.drips||[])spout(d.x,G-196,10);
  /* the altar: two steps, a table with a hanging cloth, candlesticks gone cold */
  {const a=lv.altar;
    masonry(a-18,G-10,64,10,.28,5);coping(a-18,G-10,64);
    masonry(a-12,G-30,52,20,.3,7);
    P.rect(a-16,G-36,60,6,g(.44));P.rect(a-16,G-36,60,1,g(.72));
    P.poly([[a-2,G-30],[a+30,G-30],[a+28,G-12],[a+21,G-16],[a+14,G-11],[a+7,G-16],[a,G-12]],g(.36));
    P.rect(a+12,G-27,4,12,g(.56));P.rect(a+9,G-24,10,3,g(.56));
    for(const cx of [a-13,a+40]){P.rect(cx,G-46,2,10,g(.5));P.rect(cx-2,G-37,6,1,g(.5));P.rect(cx,G-50,2,4,g(.3))}
  }
  /* small drowned things along the floor, low enough never to read as something in the way */
  const lanterns=lv.lanterns||[],busy=[[lv.lesson.x-30,lv.lesson.puddle[1]+40],[lv.ringer-24,lv.ringer+30],[lv.altar-40,lv.altar+60],[lv.arena[0],lv.arena[1]]];
  for(let xx=900,i=0;xx<WIDTH-40;i++){
    xx+=60+Math.floor(hash(i,41)*110);
    if(holes.some(h=>xx>h[0]-24&&xx<h[1]+24)||(lv.solids||[]).some(s=>xx>s[0]-20&&xx<s[0]+s[2]+20)||lanterns.some(l=>Math.abs(xx-l)<26)||busy.some(r=>xx>r[0]&&xx<r[1]))continue;
    const k=i%4;
    if(k===0){P.poly([[xx-7,G],[xx-4,G-4],[xx+1,G-3],[xx+4,G-6],[xx+9,G]],g(.23));P.line(xx-4,G-4,xx+1,G-3,g(.4))}
    else if(k===1){P.line(xx-8,G-2,xx+7,G-1,g(.34));P.rect(xx+6,G-4,3,3,g(.38))}
    else if(k===2){for(let j=0;j<4;j++)P.line(xx+j*3,G-1,xx+j*3+(hash(i,j)-.5)*5,G-5-hash(j,i)*8,g(.28))}
    else{P.oval(xx,G-3,4,3,g(.26));P.rect(xx-2,G-4,1,1,g(.08));P.rect(xx+1,G-4,1,1,g(.08))}
  }
  repaint(fb.d,fb.w,colors);bluen(fb.d);
  const pieces=[],PW=2048;
  for(let x0=0,n=0;x0<WIDTH;x0+=PW,n++){
    const w=Math.min(PW,WIDTH-x0),px=new Uint32Array(w*H);
    for(let y=0;y<H;y++)px.set(fb.d.subarray(y*WIDTH+x0,y*WIDTH+x0+w),y*w);
    const file="blue_stone_"+n+".png";writePNG(file,w,H,px);pieces.push({file,x:x0,w});
  }
  out.stone={top:TOP,h:H,pieces};
}

/* ---------- water ---------- */
/* the surface: a 64 px run that joins itself end to end, eight frames of a slow swell */
strip("surface",64,8,0,3,range(8,f=>P=>{
  for(let x=0;x<64;x++){
    const a=x/64*Math.PI*2,p=f/8*Math.PI*2;
    const y=Math.round(3+Math.sin(a*3+p)*1.1+Math.sin(a*5-p)*.7);
    P.rect(x,y,1,1,g(Math.sin(a*7+p*2)>.55?.96:.72));
    P.rect(x,y+1,1,2,g(.5));
    if((x+f)%2===0)P.rect(x,y+3,1,1,g(.45));
  }
}));
/* light moving down in the water: threads of a net of light, sparse, over the game's flat tint */
strip("ripple",64,48,0,0,range(8,f=>P=>{
  for(let i=0;i<22;i++){
    const x=(hash(i,51)*64+f*8*(i%2?1:-1)+128)%64,y=4+hash(i,52)*42,l=3+hash(i,53)*8;
    const yy=Math.round(y+Math.sin(f/8*Math.PI*2+i)*1.5),t=.75-y/48*.35;
    for(let k=0;k<l;k++)P.rect((x+k)%64,yy+(k>l/2?1:0),1,1,g(t));
  }
}));
/* a fall: 16 x 32, repeated down its height, running */
strip("fall",16,32,0,0,range(4,f=>P=>{
  P.rect(1,0,14,32,g(.46));P.rect(3,0,10,32,g(.52));
  for(let i=0;i<14;i++){const x=1+Math.floor(hash(i,61)*13),y=(hash(i,62)*32+f*8)%32,l=4+hash(i,63)*9,t=.68+hash(i,64)*.3;
    P.rect(x,y,1,l,g(t));if(y+l>32)P.rect(x,0,1,y+l-32,g(t));}
}));
strip("icefall",16,32,0,0,[P=>{
  P.rect(0,0,16,32,g(.78));P.rect(1,0,2,32,g(.97));P.rect(11,0,3,32,g(.66));P.rect(15,0,1,32,g(.5));
  for(let i=0;i<5;i++){const y=hash(i,65)*28,x=3+hash(i,66)*8;P.line(x,y,x+3,y+4,g(.92));P.line(x+3,y+4,x+2,y+7,g(.62))}
}]);
/* the slab she freezes: whole, then cracked, then nearly gone */
strip("slab",36,12,2,1,range(3,f=>P=>{
  P.poly([[2,1],[34,1],[33,5],[28,6],[24,9],[21,6],[14,6],[11,8],[8,5],[3,5]],g(.8));
  P.rect(2,1,32,1,g(1));P.rect(4,3,9,1,g(.94));P.rect(20,3,6,1,g(.94));
  if(f>0){P.line(10,1,13,5,g(.25));P.line(25,1,22,6,g(.25))}
  if(f>1){P.line(17,1,18,6,g(.2));P.line(5,2,8,5,g(.25));P.line(30,1,28,5,g(.25))}
}));
/* the Keeper's wave, running to the right: four frames of water, then the same held in ice */
const crest=(P,f,ice)=>{
  const t=ice?.78:.5,c=Math.sin(f/4*Math.PI*2);
  P.poly([[2,32],[8,24],[13,14],[19,8+c],[27,6+c],[32,10+c],[33,15],[29,13],[25,14],[24,19],[27,26],[30,32]],g(t));
  P.poly([[9,32],[14,22],[19,15],[22,16],[20,24],[21,32]],g(t-.14));
  P.line(8,24,19,8+c,g(.95));P.line(19,8+c,28,6+c,g(1));P.line(28,6+c,33,12,g(.95));
  for(let i=0;i<5;i++){const x=8+hash(i,71)*20,y=16+hash(i,72)*14;P.line(x,y,x+2,y-4,g(ice?.95:.72))}
  if(!ice)for(let i=0;i<6;i++)P.dot((28+i*3+f*2)%36,3+hash(i,73)*11,g(.92),1);
};
strip("wave",36,32,18,32,range(4,f=>P=>crest(P,f,false)).concat([P=>crest(P,0,true)]));
/* a column of tears: 32 wide, repeated down; drops falling close, more air than water at its edges */
strip("tears",32,40,16,0,range(4,f=>P=>{
  P.dith(poly([[8,0],[24,0],[24,40],[8,40]]),g(.55),.5);
  P.rect(13,0,6,40,g(.62));
  for(let i=0;i<22;i++){const x=1+Math.floor(hash(i,81)*30),y=(hash(i,82)*40+f*10)%40,l=3+hash(i,83)*7,t=x>8&&x<24?.95:.7;
    P.rect(x,y,1,l,g(t));P.rect(x,Math.min(39,y+l),1,1,g(1));if(y+l>40)P.rect(x,0,1,y+l-40,g(t));}
}));

/* ---------- bells ---------- */
/* frames 0-4 swing left to right, dull; 5-9 the same, lit (an open gate's bell). The point is the middle of the bell. */
strip("bell",30,30,15,14,range(10,k=>P=>{
  const sw=(k%5-2)*2,lit=k>=5,t=lit?.72:.34;
  const X=(x,y)=>[15+x+sw*(y+9)/16,14+y];
  P.rect(14,3,2,4,g(.3));
  P.poly([X(-2,-9),X(2,-9),X(4,-6),X(4,0),X(7,5),X(-7,5),X(-4,0),X(-4,-6)],g(t));
  P.poly([X(1,-8),X(4,-5),X(4,0),X(6,4),X(2,4)],g(t-.12));
  P.line(...X(-3,-6),...X(-3,0),g(t+.24));
  P.line(...X(-7,4),...X(7,4),g(t+.2));P.line(...X(-4,-3),...X(4,-3),g(t-.14));
  P.rect(14+sw*1.1,20,2,3,g(t-.1));
  if(lit)P.dot(X(-2,-5)[0],X(-2,-5)[1],g(1),1);
}),{rim:0,ink:.04,lift:.28});

/* the Keeper's veil on the altar: folded and pale, then the blue waiting in it once it has fallen. The point is where it rests. */
strip("veil",34,16,17,14,[0,1].map(f=>(P,ox,oy)=>{
  P.poly([[ox-12,oy],[ox-11,oy-4],[ox-5,oy-7],[ox+2,oy-6],[ox+8,oy-8],[ox+12,oy-3],[ox+15,oy],[ox+9,oy-1],[ox+3,oy]],g(f?.62:.8));
  P.line(ox-8,oy-3,ox-1,oy-5,g(f?.4:.55));P.line(ox+1,oy-2,ox+9,oy-5,g(f?.4:.55));
  if(f){P.oval(ox+1,oy-6,3,3,g(.86));P.dot(ox,oy-7,g(1),2)}
}),{rim:.96,ink:.08});

/* ---------- people ---------- */
/* a hooded, long-cloaked figure; `arm` is where the near hand is, from the feet; lean tips the shoulders */
function cloaked(P,ox,oy,arm,o){
  o=o||{};const l=o.lean||0,sit=o.sit||0,top=oy-30+sit;
  P.poly([[ox-7,oy],[ox-5,oy-9],[ox-5+l,oy-19+sit],[ox-2+l,oy-23+sit],[ox+4+l,oy-22+sit],[ox+5+l,oy-17+sit],[ox+4,oy-8],[ox+7,oy],[ox+3,oy-2],[ox,oy],[ox-3,oy-2]],g(.2));
  P.line(ox-3+l,oy-17+sit,ox-4,oy-3,g(.11));P.line(ox+2+l,oy-15+sit,ox+3,oy-3,g(.11));P.line(ox-1+l,oy-12+sit,ox-1,oy-3,g(.3));
  P.poly([[ox-5+l,oy-22+sit],[ox-4+l,oy-28+sit],[ox+l,top],[ox+5+l,oy-27+sit],[ox+6+l,oy-22+sit],[ox+1+l,oy-20+sit]],g(.26));
  P.oval(ox+3+l,oy-24+sit,2.6,3,g(.05));P.dot(ox+4+l,oy-25+sit,g(.95),1);
  P.line(ox-4+l,oy-27+sit,ox+l,top,g(.42));
  const sx=ox+2+l,sy=oy-18+sit,hx=ox+arm[0],hy=oy+arm[1];
  P.cap([sx,sy],[(sx+hx)/2+1,(sy+hy)/2+2],2,1.6,g(.27));P.cap([(sx+hx)/2+1,(sy+hy)/2+2],[hx,hy],1.6,1,g(.3));
  P.rect(hx-1,hy-1,2,2,g(.74));
}
/* the bell-ringer: 0-1 waiting (breathing), 2 reaching for the rope, 3 hauling it, 4 pointing at the water, 5 stooped to touch it */
strip("ringer",44,44,18,40,[
  [[7,-9],{}],[[7,-10],{lean:.4}],[[9,-28],{lean:1}],[[8,-16],{lean:2,sit:2}],[[17,-15],{lean:1}],[[16,-2],{lean:6,sit:7}]
].map(([arm,o])=>(P,ox,oy)=>cloaked(P,ox,oy,arm,o)),{rim:.82,lift:.3});
/* the boat: clinker planks, a high prow to the right and a lamp at the stern; the point is the middle of its gunwale */
function boat(P,ox,oy){
  P.poly([[ox-27,oy],[ox+24,oy],[ox+30,oy-6],[ox+28,oy+1],[ox+21,oy+8],[ox-20,oy+8],[ox-26,oy+3]],g(.24));
  P.line(ox-27,oy,ox+25,oy,g(.62));P.line(ox-25,oy+3,ox+26,oy+3,g(.12));P.line(ox-22,oy+5,ox+23,oy+5,g(.36));
  for(let x=ox-18;x<ox+22;x+=9)P.dot(x,oy+2,g(.5),1);
  P.line(ox+24,oy,ox+30,oy-6,g(.55));
}
strip("boat",64,20,32,8,[(P,ox,oy)=>boat(P,ox,oy)],{rim:.6,ink:.03,lift:.18});
/* the ferryman, standing at the stern with his long oar: 0 waiting, 1-6 one stroke of it. The point is his feet. */
const STROKE=[[-9,9,6,-20],[-4,11,5,-19],[-8,10,6,-17],[-14,9,7,-16],[-17,5,8,-18],[-16,0,8,-20],[-12,4,7,-21]];
strip("ferryman",56,56,30,42,STROKE.map(([bx,by,hx,hy],k)=>(P,ox,oy)=>{
  const lean=k===0?0:(k<4?k-1:5-k);
  cloaked(P,ox,oy,[hx,hy],{lean});
  const dx=ox+bx,dy=oy+by,tx=ox+hx+(hx-bx)*.45,ty=oy+hy+(hy-by)*.45;
  P.line(dx,dy,tx,ty,g(.46));P.cap([dx,dy],[dx+(tx-dx)*.14,dy+(ty-dy)*.14],2,1,g(.38));
  P.rect(ox+hx-1,oy+hy-1,2,2,g(.74));
}),{rim:.78,lift:.3});

/* ---------- the sea things ----------
   Each faces right. Frames: 0-3 idle, 4-7 moving, 8-9 the cue (the blow lands 21 frames on), 10-11 the blow,
   12 struck, 13-16 dying. */
const POSES=[["idle",0],["idle",1],["idle",2],["idle",3],["walk",0],["walk",1],["walk",2],["walk",3],["cue",0],["cue",1],["strike",0],["strike",1],["hurt",0],["die",0],["die",1],["die",2],["die",3]];
function sea(name,fw,fh,ox,oy,draw){
  strip(name,fw,fh,ox,oy,POSES.map(([p,i])=>(P,X,Y)=>draw(P,X,Y,p,i)),{rim:.78,lift:.24});
}
sea("crab",44,32,22,30,(P,ox,oy,p,i)=>{
  const die=p==="die"?i:0,cue=p==="cue",hit=p==="strike",hurt=p==="hurt";
  const sink=die*1.5,bob=p==="idle"&&(i===1||i===2)?1:0,dx=hurt?-2:0,y=oy+sink-bob;
  /* legs: three a side, stepping in turn */
  for(let s=-1;s<=1;s+=2)for(let j=0;j<3;j++){
    const up=p==="walk"&&((i+j+(s>0?1:0))%4<2)?2:0,spread=die*1.5;
    const kx=ox+dx+s*(7+j*3+spread),ky=y-7+j+die*2;
    P.line(ox+dx+s*(4+j*2),y-6,kx,ky-up,g(.3));P.line(kx,ky-up,kx+s*2,oy-up,g(.24));
  }
  /* the shell: a low dome, ridged and barnacled */
  P.poly([[ox-10+dx,y-5],[ox-8+dx,y-11],[ox-3+dx,y-14+die],[ox+4+dx,y-14+die],[ox+9+dx,y-11],[ox+11+dx,y-5],[ox+6+dx,y-3],[ox-6+dx,y-3]],g(.34));
  P.line(ox-6+dx,y-11,ox+6+dx,y-12,g(.46));P.line(ox-9+dx,y-5,ox+10+dx,y-5,g(.18));
  for(const [bx,by] of [[-5,-9],[2,-10],[-1,-7]]){P.oval(ox+bx+dx,y+by,1.5,1.2,g(.56));P.dot(ox+bx+dx,y+by,g(.14),1)}
  if(die<2){P.line(ox+4+dx,y-13,ox+5+dx,y-17,g(.3));P.line(ox+8+dx,y-12,ox+10+dx,y-15,g(.3));P.rect(ox+4+dx,y-18,2,2,g(1));P.rect(ox+10+dx,y-16,2,2,g(1))}
  /* claws: raised and open for the cue, shut and thrust out for the blow */
  for(let s=-1;s<=1;s+=2){
    const front=s>0,cx=ox+dx+s*(13+die)+(hit&&front?5+i:0)-(cue&&front?2:0),cy=y-7-(cue?10+i:0)+(die?die*2:0)-(hit&&front?2:0);
    P.cap([ox+dx+s*8,y-7],[cx-s*2,cy+1],2,1.5,g(.3));
    const open=cue?3:(hit?0:1.5);
    P.oval(cx,cy,3.5,3,g(front?.46:.36));
    P.poly([[cx+s*1,cy-2],[cx+s*7,cy-open-1],[cx+s*3,cy]],g(front?.52:.4));
    P.poly([[cx+s*1,cy+2],[cx+s*6,cy+open],[cx+s*3,cy]],g(front?.44:.34));
  }
});
sea("eel",64,32,32,30,(P,ox,oy,p,i)=>{
  const die=p==="die"?i:0,cue=p==="cue",hit=p==="strike",hurt=p==="hurt";
  const lunge=cue?-6:(hit?8+i*2:(hurt?-4:0)),phase=p==="walk"?i*Math.PI/2:(p==="idle"?i*Math.PI/2:i);
  const amp=die?Math.max(0,2-die):(cue?3:(hit?.6:1.8)),n=14,pts=[];
  for(let k=0;k<=n;k++){const u=k/n;pts.push([ox+10-u*30+lunge*(1-u*.6),oy-7+Math.sin(phase-u*6)*amp*(.4+u)+die*1.6])}
  for(let k=n-1;k>=0;k--){const u=k/n;P.cap(pts[k+1],pts[k],Math.max(.6,3.4*(1-u-1/n)+.6),3.4*(1-u)+.6,g(.32))}
  for(let k=1;k<n-2;k+=2){P.line(pts[k][0],pts[k][1]-3,pts[k+1][0],pts[k+1][1]-6+k*.2,g(.5));P.dot(pts[k][0],pts[k][1]+1,g(.6),1)}
  const [hx,hy]=pts[0],gape=cue?3:(hit?4:0);
  P.poly([[hx-2,hy-4],[hx+5,hy-4-gape*.4],[hx+10,hy-1-gape],[hx+2,hy],[hx-2,hy]],g(.4));
  P.poly([[hx-2,hy],[hx+2,hy],[hx+9,hy+1+gape],[hx+3,hy+3+gape*.4],[hx-2,hy+3]],g(.28));
  if(gape){for(const k of [4,7]){P.dot(hx+k,hy-gape*.7,g(1),1);P.dot(hx+k,hy+gape*.8,g(1),1)}}
  if(die<2)P.rect(hx+2,hy-3,2,2,g(1));
});
sea("jellyfish",48,56,24,52,(P,ox,oy,p,i)=>{
  const die=p==="die"?i:0,cue=p==="cue",hit=p==="strike",hurt=p==="hurt";
  const beat=p==="idle"||p==="walk"?[0,1,2,1][i]:0;
  const rx=(cue?12+i:(hit?9:9+beat*.7))+die*1.6,ry=(cue?11:(hit?8:10-beat*.7))*(1-die*.2);
  const cx=ox+(hurt?-3:0),cy=oy-24-beat+die*5;
  /* the tendrils first, then the bell over them */
  for(let k=0;k<6;k++){
    const x0=cx-rx*.75+k*rx*.3,len=(hit?20+i*2:13+(k%2)*5)*(1-die*.22);
    let px=x0,py=cy+2;
    for(let r=2;r<=len;r+=2){const x=x0+Math.sin(i*1.6+k*1.3-r*.35)*(hit?2.6:1.4)+(hit?(k-2.5)*r*.12:0),y=cy+2+r;
      P.line(px,py,x,y,g(k%2?.5:.66));px=x;py=y}
    if(cue||hit)P.dot(px,py,g(1),2);
  }
  const dome=[];for(let a=180;a<=360;a+=15)dome.push([cx+rx*Math.cos(a*Math.PI/180),cy+ry*Math.sin(a*Math.PI/180)]);
  for(let k=4;k>=-4;k--)dome.push([cx+rx*k/4,cy+(k%2?3:1)]);
  P.poly(dome,g(cue?.56:.38));
  P.oval(cx,cy-ry*.42,rx*.45,ry*.32,g(cue?.86:.55));
  for(const s of [-.5,0,.5])P.line(cx+rx*s,cy-ry*.6,cx+rx*s*1.3,cy-1,g(cue?.7:.48));
  P.oval(cx-rx*.45,cy-ry*.55,1.5,2,g(.9));
});
sea("angler",72,56,32,52,(P,ox,oy,p,i)=>{
  const die=p==="die"?i:0,cue=p==="cue",hit=p==="strike",hurt=p==="hurt";
  const breathe=p==="idle"&&(i===1||i===2)?1:0,step=p==="walk"?[0,1,0,-1][i]:0;
  const dx=hit?5+i:(hurt?-3:(cue?-2:0)),x=ox+dx,y=oy+die*2+step*.5;
  const gape=hit?12:(cue?5+i:(die?3:2));
  /* tail */
  P.poly([[x-15,y-13],[x-27,y-21-step*2],[x-23,y-12],[x-27,y-4+step*2],[x-15,y-9]],g(.3));
  for(const k of [-6,0,6])P.line(x-16,y-11,x-25,y-12+k,g(.46));
  /* body: a great head with the jaw hung under it */
  P.poly([[x-18,y-11],[x-14,y-20-breathe],[x-5,y-25-breathe],[x+6,y-23-breathe],[x+16,y-17-gape*.5],[x+4,y-12],[x-6,y-8],[x-16,y-8]],g(.3));
  P.poly([[x-16,y-10],[x-6,y-9],[x+4,y-12],[x+17,y-12+gape*.5],[x+12,y-3+gape*.2],[x,y-1],[x-12,y-3]],g(.22));
  P.poly([[x+4,y-12],[x+16,y-17-gape*.5],[x+17,y-12+gape*.5]],g(.04));
  for(let k=0;k<4;k++){const tx=x+7+k*3;P.poly([[tx-1,y-13-gape*.5*(k/3)-1],[tx+1,y-13-gape*.5*(k/3)-1],[tx,y-10-gape*.3*(k/3)]],g(.95));
    P.poly([[tx-1,y-11+gape*.5*(k/3)+1],[tx+1,y-11+gape*.5*(k/3)+1],[tx,y-14+gape*.3*(k/3)+1]],g(.9))}
  /* spines, fins, skin */
  for(let k=0;k<4;k++)P.line(x-12+k*5,y-20-k,x-15+k*5,y-27-k*1.5,g(.44));
  P.poly([[x-7,y-9],[x-12,y+1-die*2],[x-2,y-4]],g(.38));P.line(x-7,y-9,x-11,y,g(.52));
  for(let k=0;k<9;k++)P.dot(x-13+hash(k,91)*16,y-20+hash(k,92)*11,g(.46),1);
  if(die<2){P.oval(x+4,y-18,2.5,2.5,g(.96));P.rect(x+4+(cue?1:0),y-19,1,2,g(.05))}
  else P.line(x+2,y-18,x+6,y-18,g(.55));
  /* the stalk and its lure: it burns for the whole of the cue */
  const lx=x+17-die*2,ly=Math.min(y-3,y-36+(p==="idle"?[0,1,2,1][i]:0)+die*11);
  P.line(x-2,y-25-breathe,x+6,y-34+die*5,g(.5));P.line(x+6,y-34+die*5,x+13,ly-3,g(.5));P.line(x+13,ly-3,lx,ly,g(.5));
  P.oval(lx,ly+1,cue?3.5:2.2,cue?3.5:2.2,g(die>1?.4:(cue?1:.86)));
});

atlas.blue_art=out;
B.saveAtlas();
console.log("painted the Drowned Cathedral's things:",Object.keys(out).join(", "));
