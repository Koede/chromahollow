// Paints the blue accents of Gray Hollow: node bake-home-blue.js   (writes art/home_accents_blue.png and atlas.home_blue)
// Once the blue is hers, a little blue is back in the village, as the red came back on the walk home: a pane of blue glass in a
// window of every house, in the bell tower's belfry, and under its sill a thin line of water running down the wall; still
// puddles in the lanes by the doors; and small blue flowers in the grass. Everything is placed from godot/level.json's geometry
// (houses, the bell tower, the pits), exactly as bake-home.js places the red, so a longer village needs only a new bake.
// The accents are one overlay the width of the level, drawn over the gray picture (and over the red accents) once she owns blue.
// Since 2026-12-29 these accents are felt: ../figures/village.py home. This file is kept for its placing.
if(process.env.OLD_PIXELS!=="1"){console.error("The blue accents are felt now: docs/studio/figures/village.py home");process.exit(1)}
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,atlas,writePNG,root}=B;
const {makeFB,hash}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/level.json"),"utf8"));
const G=level.ground,TOP=level.top,W=level.width,VIEW_H=180,Hh=VIEW_H-TOP;
const out=makeFB(0,TOP,W,Hh,1),px8=new Uint8Array(out.d.buffer);
const put=(x,y,c)=>{x=Math.round(x);y=Math.round(y);if(x<0||x>=W||y<TOP||y>=VIEW_H)return;const i=((y-TOP)*W+x)*4;px8[i]=c[0];px8[i+1]=c[1];px8[i+2]=c[2];px8[i+3]=255};
const rect=(x,y,w,h,c)=>{for(let j=0;j<h;j++)for(let i=0;i<w;i++)put(x+i,y+j,c)};
/* the blue of the second stripe, in a few values */
const B_D=[16,38,92],B_M=[36,86,176],B_L=[72,140,235],B_P=[190,222,255],FRAME=[14,16,22];
const blocked=x=>level.pits.some(p=>x>p[0]-6&&x<p[1]+6)||level.solids.some(s=>x>s[0]-4&&x<s[0]+s[2]+4);

/* a pane of blue glass in a dark frame, with a glint in its corner and a sill under it */
function pane(x,y,w,h){
  rect(x-1,y-1,w+2,h+2,FRAME);rect(x,y,w,h,B_M);rect(x,y,w,1,B_L);rect(x,y+h-1,w,1,B_D);
  put(x+1,y+1,B_P);put(x+1,y+2,B_L);
  rect(x-2,y+h+1,w+4,1,B_D);
}
let panes=0;
level.solids.forEach(([x,top,w,kind],n)=>{
  if(kind==="house"){
    /* the window sits in the wall under the eave, off to one side of the door */
    const wx=x+Math.round(w*(.14+hash(n,160)*.12)),wy=top+16+Math.round(hash(n,161)*4);
    pane(wx,wy,7,8);panes++;
    if(w>=46){pane(x+w-Math.round(w*.26),wy,7,8);panes++}
    /* a puddle in the lane at the door, reflecting a little of the sky */
    const px=x+Math.round(w*.5)+Math.round(hash(n,162)*8);
    if(!blocked(px)||true)puddle(px,12+Math.round(hash(n,163)*6),n);
  }else if(kind==="tower"){
    /* the belfry's window, a blue pane high in the tower, and a thin line of water running from its sill to the foot */
    const bx=Math.round(x+w/2-3),by=top-30;
    pane(bx,by,7,10);panes++;
    for(let y=by+12;y<G-1;y++)if((y+Math.floor(y/9))%4!==3)put(bx+3,y,y%7===0?B_P:B_L);
    puddle(Math.round(x+w/2)+2,22,n+400);
  }
});
function puddle(cx,w,seed){
  const y=G-1;
  for(let i=-Math.floor(w/2);i<=Math.floor(w/2);i++){
    const edge=Math.abs(i)>w/2-3;
    put(cx+i,y,edge?B_D:B_M);put(cx+i,y+1,B_D);
    if(!edge&&hash(i+seed,164)>.62)put(cx+i,y,B_L);
  }
  put(cx-Math.floor(w/4),y,B_P);put(cx-Math.floor(w/4)+1,y,B_P);
}
/* small blue flowers in the grass, a few here and there along the open ground (never on a pit or a wall) */
let flowers=0;
for(let x=40;x<W-24;x+=38+Math.round(hash(x,171)*58)){
  if(blocked(x))continue;
  const k=1+Math.round(hash(x,172)*2);
  for(let j=0;j<k;j++){
    const fx=x+j*4+Math.round(hash(x+j,173)*3),h=2+Math.round(hash(fx,174)*2);
    if(blocked(fx))continue;
    put(fx,G-h,hash(fx,175)>.5?B_L:B_M);put(fx-1,G-h-1,B_M);put(fx+1,G-h-1,B_M);put(fx,G-h-2,hash(fx,176)>.6?B_P:B_L);flowers++;
  }
}
writePNG("home_accents_blue.png",W,Hh,out.d);
atlas.home_blue={accents:{file:"home_accents_blue.png",w:W,h:Hh,top:TOP}};
B.saveAtlas();
console.log("painted the blue accents:",panes,"panes,",flowers,"flowers");
