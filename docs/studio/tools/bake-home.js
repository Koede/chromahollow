// Paints the red accents of the walk home: node bake-home.js   (run after bake-gray.js: it reads art/level.png)
// Gray Hollow stays colorless in the main game. On the walk home, after the Red Kingdom, a little red is
// back: roofs and doors, the frayed bell rope, small flowers in the grass, berries on the last tree.
// Everything is placed from godot/level.json's geometry (houses, the bell tower, the yard, the last
// tree), so a longer village needs no change here: bake again. The accents are one overlay the width
// of the level, drawn over the gray level picture, plus a list of the cloths the game moves in the
// wind (washing lines, a torn flag on the bell tower, the red cloth tied where Sable fell).
const fs=require("fs"),path=require("path"),zlib=require("zlib");
const B=require("./bake-lib")();
const {S,atlas,writePNG,root,outDir}=B;
const {makeFB,pack,hash}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/level.json"),"utf8"));
const G=level.ground,TOP=level.top,W=level.width,VIEW_H=180,Hh=VIEW_H-TOP;

/* the gray level picture, to take the shape of the roofs and doors from (our own writer's PNGs: 8-bit RGBA, no filter) */
function readPNG(file){
  const b=fs.readFileSync(file);let p=8,w=0,h=0;const idat=[];
  while(p<b.length){const n=b.readUInt32BE(p),t=b.toString("latin1",p+4,p+8);
    if(t==="IHDR"){w=b.readUInt32BE(p+8);h=b.readUInt32BE(p+12)}else if(t==="IDAT")idat.push(b.subarray(p+8,p+8+n));
    p+=12+n}
  const raw=zlib.inflateSync(Buffer.concat(idat)),px=new Uint8Array(w*h*4);
  for(let y=0;y<h;y++)raw.copy(px,y*w*4,y*(w*4+1)+1,(y+1)*(w*4+1));
  return {w,h,px};
}
const lvl=readPNG(path.join(outDir,"level.png"));
if(lvl.w!==W||lvl.h!==Hh)throw new Error("art/level.png does not match level.json: bake-gray.js first");
const out=makeFB(0,TOP,W,Hh,1),px8=new Uint8Array(out.d.buffer);
const lumaAt=(x,y)=>{const i=((y-TOP)*W+x)*4;return lvl.px[i+3]?(lvl.px[i]*.299+lvl.px[i+1]*.587+lvl.px[i+2]*.114)/255:-1};

/* the red of the first stripe, in a ramp of its own (this is the color she took, not the Red Kingdom's blood) */
const STOPS=[[0,[34,6,6]],[.25,[112,22,18]],[.45,[168,40,31]],[.65,[229,69,58]],[.85,[255,128,118]],[1,[255,200,190]]];
function ramp(v){v=Math.max(0,Math.min(1,v));for(let i=1;i<STOPS.length;i++)if(v<=STOPS[i][0]){const [v0,c0]=STOPS[i-1],[v1,c1]=STOPS[i],u=(v-v0)/(v1-v0);return c0.map((c,k)=>Math.round(c+(c1[k]-c)*u))}return STOPS[STOPS.length-1][1]}
const RED_D=[112,22,18],RED_M=[168,40,31],RED_L=[229,69,58],RED_P=[255,144,136];
function put(x,y,c){x=Math.round(x);y=Math.round(y);if(x<0||x>=W||y<TOP||y>=VIEW_H)return;const i=((y-TOP)*W+x)*4;px8[i]=c[0];px8[i+1]=c[1];px8[i+2]=c[2];px8[i+3]=255}
/* repaint what the gray picture has inside a shape, in red, a little lifted so dark gray reads as red */
function recolor(inside,x0,y0,x1,y1,lift){
  let n=0;
  for(let y=Math.max(TOP,Math.floor(y0));y<=Math.min(VIEW_H-1,Math.ceil(y1));y++)for(let x=Math.max(0,Math.floor(x0));x<=Math.min(W-1,Math.ceil(x1));x++){
    if(!inside(x,y))continue;const l=lumaAt(x,y);if(l<0)continue;
    put(x,y,ramp(l+lift));n++;
  }
  return n;
}
const inPoly=(pts)=>(x,y)=>{let c=false;for(let i=0,j=pts.length-1;i<pts.length;j=i++){const [xi,yi]=pts[i],[xj,yj]=pts[j];if((yi>y+.5)!==(yj>y+.5)&&x+.5<(xj-xi)*(y+.5-yi)/(yj-yi)+xi)c=!c}return c};
const inRect=(x0,y0,w,h)=>(x,y)=>x>=x0&&x<x0+w&&y>=y0&&y<y0+h;

const cloths=[];
const houses=[];
level.solids.forEach(([x,top,w,kind],n)=>{
  if(kind==="house"){
    const eave=top+11,tight=level.solids.some(s=>s[0]+s[2]===x&&s[1]<top),l0=tight?0:-6,l1=tight?0:7;
    /* the roof, and its door */
    const roof=[[x+l0,eave+2],[x+l1,top],[x+w-7,top],[x+w+6,eave+2]];
    recolor(inPoly(roof),x+l0-1,top,x+w+7,eave+3,.16);
    const dx=x+Math.round(w*(.4+hash(n,60)*.12));
    recolor(inRect(dx,G-20,11,20),dx,G-20,dx+11,G,.2);
    houses.push({x,top,w,n});
  }else if(kind==="tower"){
    /* the belfry's roof, the door at the foot, the frayed rope, and a torn flag on the peak */
    const roof=[[x-5,top-51],[x+w/2,top-70],[x+w+5,top-51]];
    recolor(inPoly(roof),x-5,top-71,x+w+5,top-50,.18);
    recolor(inRect(Math.round(x+w/2-7),G-22,14,22),x+w/2-7,G-22,x+w/2+7,G,.2);
    const bx=x+w/2,by=top-48;
    for(let k=5;k<=13;k++)put(bx,by+k,k%3===0?RED_D:RED_M);
    put(bx-1,by+14,RED_M);put(bx+1,by+15,RED_L);put(bx,by+16,RED_L);
    cloths.push({kind:"flag",x:bx,y:top-70,pole:15,dir:1,len:15,w:5,torn:true});
  }
});
/* washing lines across the lanes between standing walls: where two houses (or a house and the tower)
   face each other across a gap of 14 to 70 px */
const walls=level.solids.filter(s=>s[3]==="house"||s[3]==="tower").sort((a,b)=>a[0]-b[0]);
for(let i=0;i+1<walls.length;i++){
  const a=walls[i],b=walls[i+1],gap=b[0]-(a[0]+a[2]),y=Math.max(a[1],b[1])+16;
  if(gap<14||gap>70||y>G-30)continue;
  cloths.push({kind:"line",x0:a[0]+a[2],x1:b[0],y0:y,y1:y+2,hang:[.22,.5,.78],drop:[10,13,9]});
}
/* the yard: the red cloth is tied to the fence post nearest where Sable fell */
{
  const [y0]=level.yard,post=y0+14*Math.round((level.sable-y0)/14),h=15+hash(post,60)*5;
  cloths.push({kind:"tied",x:post+1,y:Math.round(G-h+2),len:34,dir:-1});
  /* a red rag on every third post of the fence, so the yard is red all along */
  for(let x=y0,k=0;x<=level.yard[1];x+=14,k++){
    if(x===post||k%3!==1)continue;
    cloths.push({kind:"rag",x:x+1,y:Math.round(G-(15+hash(x,60)*5)+1),len:6,dir:k%2?1:-1});
  }
}
/* a red pennant tied to every lantern post, below the lamp, streaming away from it */
for(const x of level.lanterns)cloths.push({kind:"rag",x:x,y:G-24,len:9,dir:-1,wide:3});
/* small flowers in the grass: a few here and there along the open ground, never on a pit or a wall */
{
  const blocked=x=>level.pits.some(p=>x>p[0]-6&&x<p[1]+6)||level.solids.some(s=>x>s[0]-4&&x<s[0]+s[2]+4);
  let n=0;
  for(let x=24;x<W-24;x+=34+Math.round(hash(x,71)*52)){
    if(blocked(x))continue;
    const k=1+Math.round(hash(x,72)*2);
    for(let j=0;j<k;j++){
      const fx=x+j*4+Math.round(hash(x+j,73)*3),h=2+Math.round(hash(fx,74)*2);
      if(blocked(fx))continue;
      put(fx,G-h,hash(fx,75)>.5?RED_L:RED_M);put(fx-1,G-h-1,RED_M);put(fx+1,G-h-1,RED_M);put(fx,G-h-2,hash(fx,76)>.6?RED_P:RED_L);n++;
    }
  }
  console.log("flowers:",n);
}
/* berries on the last tree: small red clusters on the canopy's own branches (not the trunk), spaced apart */
{
  const tx=level.spark+28,cand=[];
  for(let y=G-68;y<G-33;y++)for(let x=tx-26;x<=tx+26;x++){const l=lumaAt(x,y);if(l>=0&&Math.abs(x-tx)>=5)cand.push([x,y,hash(x,y+9)])}
  cand.sort((a,b)=>a[2]-b[2]);
  const pick=[];
  for(const c of cand){if(pick.length>=12)break;if(pick.every(p=>Math.hypot(p[0]-c[0],p[1]-c[1])>=4))pick.push(c)}
  for(const [x,y] of pick){put(x,y+2,RED_L);put(x+1,y+2,RED_L);put(x,y+3,RED_M);put(x+1,y+3,RED_M);put(x,y+1,RED_D)}
  console.log("berries:",pick.length);
}
writePNG("home_accents.png",W,Hh,out.d);
atlas.home={accents:{file:"home_accents.png",w:W,h:Hh,top:TOP},cloths,cloth_at:cloths.find(c=>c.kind==="tied")};
B.saveAtlas();
console.log("painted the walk home:",cloths.map(c=>c.kind).join(", "));
