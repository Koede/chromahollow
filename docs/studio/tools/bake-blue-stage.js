// Paints the Drowned Cathedral's backdrop from godot/blue.json: node bake-blue-stage.js
// The cathedral is drowned: everything is in a ramp of blues, from near-black deep water to pale foam (bake-lib's bluen), seen
// through still water with shafts of light coming down from a surface far above. Three layers slide at different speeds and,
// unlike the gray ones the world used to borrow (tiled and tinted), run the whole length of the level: the sky is the water
// itself, the far layer a fogged arcade, the middle a nave of pointed arches and piers with chains, bells and veils hanging in
// it. The floor, the stone, the water in the pools and everything that moves are still drawn by the game from the level file.
const fs=require("fs"),path=require("path");
const B=require("./bake-lib")();
const {S,sel,colors,atlas,gray,hazed,writePNG,root,bluen}=B;
const {makeFB,painter,repaint,lightPass,lamp,state,hash,oval,poly,pack,C}=S;
const level=JSON.parse(fs.readFileSync(path.join(root,"godot/blue.json"),"utf8"));
const VIEW_W=384,VIEW_H=180,TRAVEL=level.width-VIEW_W,G=level.ground;
const FOG=gray(.5);
const stage={};
const save=(name,fb,more)=>{repaint(fb.d,fb.w,colors);bluen(fb.d);writePNG("blue_"+name+".png",fb.w,fb.h,fb.d);stage[name]=Object.assign({file:"blue_"+name+".png",w:fb.w,h:fb.h},more)};

/* ---------- the sky: the water itself, lighter toward the surface, with shafts of light coming down ---------- */
{
  const slide=.015,rise=24,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,-rise,W,VIEW_H+rise,1),P=painter(fb);
  P.grad(-rise,G,[.5,.42,.34,.27,.2,.15,.1,.07].map(gray));
  /* the shafts: slanted ribbons of pale light, each a stack of thin washes so that its edges are soft */
  for(let i=0;i<11;i++){
    const x=hash(i,3)*W,w=10+hash(i,4)*22,lean=34+hash(i,5)*30,t=.05+hash(i,6)*.05;
    for(const [k,u] of [[1.6,.4],[1.15,.7],[.7,1]]){
      const hw=w*k*.5;
      P.light(poly([[x-hw,-rise],[x+hw,-rise],[x+hw-lean,G],[x-hw-lean,G]]),"#ffffff",t*u);
    }
  }
  /* motes drifting in the water, and the shine of the surface far above along the top edge */
  for(let i=0;i<90;i++){const x=hash(i,11)*W,y=-rise+hash(i,12)*(G+rise);P.dot(x,y,gray(.3+hash(i,13)*.3))}
  for(let x=0;x<W;x+=3){const y=-rise+2+Math.sin(x*.07)*1.2+hash(x,14)*1.5;P.dot(x,y,gray(.62+hash(x,15)*.2))}
  repaint(fb.d,fb.w,colors);
  lightPass(fb,[lamp(W*.5,-rise,.7*state.tune.power,260)],state.tune.dark*.35,colors,sel.glow===15);
  bluen(fb.d);
  writePNG("blue_sky.png",fb.w,fb.h,fb.d);
  stage.sky={file:"blue_sky.png",w:fb.w,h:fb.h,slide,rise};
}

/* ---------- shapes of a drowned church ---------- */
/* a pointed arch: the opening between two piers, as a polygon from its springing line up to its apex */
function archPts(x0,x1,spring,apex,n){
  const pts=[[x0,spring+400],[x0,spring]],w=x1-x0;
  for(let i=1;i<n;i++){const u=i/n,k=Math.sin(u*Math.PI/2);pts.push([x0+w*.5*(1-Math.cos(u*Math.PI/2)),spring-(spring-apex)*k*k*.96])}
  pts.push([x0+w*.5,apex]);
  for(let i=n-1;i>=1;i--){const u=i/n,k=Math.sin(u*Math.PI/2);pts.push([x1-w*.5*(1-Math.cos(u*Math.PI/2)),spring-(spring-apex)*k*k*.96])}
  pts.push([x1,spring],[x1,spring+400]);
  return pts;
}
/* a pier: a shaft with a capital and a base, and a rib running up into the vault */
function pier(P,x,base,top,w,tone,dark,lit){
  P.rect(x-w/2,top,w,base-top,tone);
  P.rect(x-w/2,top,1,base-top,lit);P.rect(x+w/2-1,top,1,base-top,dark);
  P.rect(x-w/2-1.5,top-3,w+3,3,tone);P.rect(x-w/2-1.5,top-3,w+3,1,lit);
  P.rect(x-w/2-1.5,base-4,w+3,4,tone);P.rect(x-w/2-1.5,base-4,w+3,1,lit);
  for(let y=top+10;y<base-8;y+=14)P.line(x-w/2,y,x+w/2-1,y,dark);
}
/* a hanging chain with a bell at its end, as a bell-ringer would leave it */
function chainBell(P,x,top,len,tone,dark){
  for(let y=top;y<top+len;y+=2)P.dot(x+(Math.floor((y-top)/2)%2),y,dark);
  const by=top+len;
  P.poly([[x-2.2,by],[x+2.2,by],[x+4.4,by+8],[x-4.4,by+8]],tone);P.rect(x-4.4,by+8,8.8,1,dark);P.dot(x,by+9.5,dark);
}
/* a veil of cloth hung from a beam and drifting in the current: a strip narrowing toward its foot */
function veil(P,x,top,len,w,tone,seed){
  const pts=[[x-w/2,top],[x+w/2,top]],n=7;
  for(let i=1;i<=n;i++){const u=i/n,sway=Math.sin(u*2.2+seed)*3.2*u,ww=w*(1-u*.45);pts.push([x+sway+ww/2,top+len*u])}
  for(let i=n;i>=1;i--){const u=i/n,sway=Math.sin(u*2.2+seed)*3.2*u,ww=w*(1-u*.45);pts.push([x+sway-ww/2,top+len*u])}
  P.poly(pts,tone);
}
/* a row of drowned pews: low backs with a gap between each */
function pews(P,x0,x1,base,tone,dark){
  for(let x=x0,i=0;x<x1;x+=11+hash(i,91)*5,i++){
    const h=7+hash(i,92)*3;
    P.rect(x,base-h,7,h,tone);P.rect(x,base-h,7,1,dark);P.rect(x+6,base-h,1,h,dark);
  }
}

/* ---------- far: an arcade in the fog, hardly more than shapes ---------- */
{
  const slide=.22,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb),tone=gray(.18),dark=gray(.1);
  const bay=58;
  P.rect(0,G-6,W,VIEW_H-G+6,tone);
  for(let x=0,i=0;x<W+bay;x+=bay,i++){
    const top=G-96-hash(i,21)*18;
    pier(P,x,G-6,top,9,tone,dark,gray(.24));
    P.poly(archPts(x+5,x+bay-5,top,top-30-hash(i,22)*6,9),tone);
    P.poly(archPts(x+13,x+bay-13,top+2,top-18-hash(i,22)*4,9),gray(.07));   /* the dark of the aisle behind the arch */
    if(i%4===2){const cx=x+bay/2;P.oval(cx,top-36,10,10,tone);P.oval(cx,top-36,7,7,gray(.14));for(let a=0;a<8;a++)P.line(cx,top-36,cx+Math.cos(a*Math.PI/4)*7,top-36+Math.sin(a*Math.PI/4)*7,tone)}   /* a rose window */
  }
  hazed(fb,.7,FOG);
  save("far",fb,{slide});
}

/* ---------- middle: the nave she passes through: piers and arches, chains and bells, veils, pews ---------- */
{
  const slide=.5,W=VIEW_W+Math.ceil(TRAVEL*slide)+2,fb=makeFB(0,0,W,VIEW_H,1),P=painter(fb),tone=gray(.27),dark=gray(.14),lit=gray(.4);
  const bay=96;
  for(let x=0,i=0;x<W+bay;x+=bay,i++){
    const top=26+hash(i,51)*8;
    /* the wall between two piers, an arch cut in it, and the dark of the nave beyond */
    P.poly(archPts(x+7,x+bay-7,top+22,top-10,11),gray(.13));
    P.poly(archPts(x+9,x+bay-9,top+22,top-6,11),gray(.09));
    /* a window high up, its tracery barred, a little light coming through it */
    if(i%3!==1){
      const cx=x+bay/2;
      P.poly(archPts(cx-9,cx+9,top-14,top-44,8),gray(.13));
      P.light(poly([[cx-9,top-14],[cx+9,top-14],[cx+11,G],[cx-11,G]]),"#ffffff",.04);
      P.line(cx,top-44,cx,top-14,gray(.07));P.line(cx-9,top-26,cx+9,top-26,gray(.07));
    }
    pier(P,x,G,top,11,tone,dark,lit);
    /* ribs fanning out of each capital */
    P.line(x,top-3,x+bay*.28,top-22,dark);P.line(x,top-3,x-bay*.28,top-22,dark);
    /* what hangs in the nave */
    const k=hash(i,52);
    if(k<.4)chainBell(P,x+bay*.5,top-8,34+hash(i,53)*40,tone,dark);
    else if(k<.7)veil(P,x+bay*.5,top-8,50+hash(i,54)*40,9,gray(.22),i);
    if(hash(i,55)>.45)pews(P,x+14,x+bay-14,G,gray(.2),gray(.1));
  }
  P.rect(0,G-2,W,VIEW_H-G+2,gray(.1));
  hazed(fb,.34,FOG);
  save("mid",fb,{slide});
}

atlas.blue=stage;
B.saveAtlas();
console.log("painted the Drowned Cathedral's backdrop:",Object.keys(stage).join(", "));
