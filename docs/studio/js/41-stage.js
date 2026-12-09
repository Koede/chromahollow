/* =================== stage =================== */
const IRIS_X=58,SABLE_X=101,MARGIN=6;
const FULL={x:0,y:0,w:160,h:90},CLOSE={x:22,y:5,w:114,h:83.3};

function lookFrom(sel,tune){
  return {real:pick(sel,"real"),hood:sel.hood,hair:sel.hair,eye:sel.eye,cloak:sel.cloak,scarf:sel.scarf,legs:sel.legs,sword:sel.sword,axe:sel.axe,shield:sel.shield,buddy:sel.buddy,tune,stripes:state.stripes};
}
/* Sable shares the art style but is taller and broader, and never wears the trophies */
const sableLook=look=>Object.assign({},look,{real:Object.assign({},look.real,{bulk:look.real.bulk*1.2,tall:1.12}),tune:TUNE0,buddy:0,stripes:0});
function pixFrom(sel,maxS){
  const res=pick(sel,"res");
  return {s:Math.min(res.s,maxS||8),smooth:res.smooth,levels:pick(sel,"depth"),shadow:sel.shadow,highlight:sel.highlight,glow:sel.glow,outline:sel.outline,palette:sel.palette,stance:state.stance};
}

/* a framebuffer covering the view plus room for the camera to shake */
function viewFB(view,s,margin){
  const m=margin===undefined?MARGIN:margin;
  const ox=Math.floor((view.x-m)*s)/s,oy=Math.floor((view.y-m)*s)/s;
  return makeFB(ox,oy,view.x+view.w+m-ox,view.y+view.h+m-oy,s);
}
/* shapes given relative to a figure's feet, snapped to the same pixels as its sprite */
function drawShapesAt(fb,list,x,y){
  const offX=Math.round((x-fb.ox)*fb.s)/fb.s,offY=Math.round((y-fb.oy)*fb.s)/fb.s;
  for(const tr of list)scan(tr.shape,fb.s,offX,offY,fb.w,fb.h,(p,i,j)=>{if((BAYER[j&3][i&3]+.5)/16<tr.dither)fb.d[p]=tr.color});
}
const flat=(sprite,color)=>Object.assign({},sprite,{col:sprite.col.map(c=>c?color:0)});

/* the reel and the looping moves run on round, so the cloth carries straight over the seam */
const clothTime=(tl,tm)=>tl.segs[0].m0&&(tl.loopMove==="reel"||tl.loopMove==="idle"||tl.loopMove==="run")?((tm%tl.total)+tl.total)%tl.total:clamp(tm,0,tl.total-.01);
/* Iris's scarf and cloak, simulated through the last two seconds of the timeline (before it starts she stands still) */
function clothAlong(tl,look,t){
  return simulateCloth(look,tm=>{
    const u=clothTime(tl,tm),Q=poseAt(tl,tl.segs[segmentAt(tl,u)],u);
    return {P:Q,x:IRIS_X+Q.x,y:GROUND+Q.y};
  },t);
}
function sableCloth(tl,look,t){
  return simulateCloth(sableLook(look),tm=>{
    const u=clothTime(tl,tm),Q=sablePose(tl,u).P;
    /* Sable faces left on screen; this is their own, mirrored stage */
    return {P:Q,x:Q.x-SABLE_X,y:GROUND+Q.y};
  },t,true);
}
function composeFight(view,tl,time,sel,maxS){
  const look=lookFrom(sel,state.tune),pix=pixFrom(sel,maxS),colors=colorsFor(pix.palette,pix.levels),s=pix.s;
  const eyeHex=STANCES[state.stance][1],eye=pack(eyeHex);
  const impact=tl.impact,step=60/tl.feel.fps;
  const t=Math.floor((time%tl.total)/step)*step;
  const index=segmentAt(tl,t),seg=tl.segs[index],P=poseAt(tl,seg,t);
  const fb=viewFB(view,s);

  const last=tl.events.filter(e=>e.kind!=="s"&&t>=e.t&&t-e.t<24).pop();
  const cam={x:0,y:0,zoom:1,tilt:0};
  if(last){
    const decay=Math.max(0,1-(t-last.t)/14);
    if(impact.shake){cam.x=(hash(time|0,1)-.5)*2*impact.shake*decay;cam.y=(hash(time|0,2)-.5)*2*impact.shake*decay}
    if(impact.zoom)cam.zoom=1+impact.zoom*decay;
    if(impact.tilt){cam.tilt=impact.tilt*decay;cam.zoom=1+decay*.08}
  }

  const scene=sceneLayers(sel.back,s,colors);
  drawLayer(fb,scene.back);
  weather(fb,sel.back,time,colors,false);

  /* where each contact happens, so effects and their flash of light agree */
  const M=metrics(look.real,look.tune),bursts=[];
  for(const e of tl.events){
    const d=t-e.t;
    if(e.kind==="s"||d<0||d>=22)continue;
    const before=Math.max(0,e.t-.1),Q=poseAt(tl,tl.segs[segmentAt(tl,before)],before);
    let cx=SABLE_X-6,cy=GROUND-24+Q.y*.5;
    if(e.kind==="p"){cx=IRIS_X+Q.x+11;cy=GROUND+Q.y-M.H*.58}
    if(e.kind==="u"){cx=IRIS_X+Q.x+3;cy=GROUND+Q.y-M.H*.5}
    bursts.push({cx:Math.round(cx),cy:Math.round(cy),d,feet:IRIS_X+Q.x});
  }
  const lights=lightsAt(sel,time);
  for(const b of bursts)if(b.d<12&&sel.hit!==9)lights.push(lamp(b.cx,b.cy,2.2*(1-b.d/12),34));
  lightPass(fb,lights,state.tune.dark,colors,sel.glow===15);
  lampObjects(fb,lights,time,colors);

  const sable=sablePose(tl,t),sx=SABLE_X-sable.P.x,ix=IRIS_X+P.x;
  const sSprite=renderSprite(sable.P,sableLook(look),pix,{time:t+40,sable:true,cloth:sableCloth(tl,look,t),flash:sable.flash,light:lightFor(lights,sx,GROUND+sable.P.y-22,true)});
  const light=lightFor(lights,ix,GROUND+P.y-22);
  const iSprite=renderSprite(P,look,pix,{time:t,flash:last&&last.kind==="u"&&t-last.t<4,light,cloth:clothAlong(tl,look,t)});
  castShadow(fb,sel.cast,sSprite,sx,sable.P.y,lights,true,time);
  if(P.alpha>.5)castShadow(fb,sel.cast,iSprite,ix,P.y,lights,false,time);
  blit(fb,sSprite,sx,GROUND+sable.P.y,true);

  /* afterimages: flat shapes in the stance color, thinning with age */
  const echo=P.ghost||sel.trail===10&&(seg.trail||seg.move==="dodge")||sel.hit===7&&last;
  if(echo){
    const black=eyeHex==="#000000";
    for(let i=3;i>0;i--){
      const back=t-i*4;
      if(back<0)continue;
      const Q=poseAt(tl,tl.segs[segmentAt(tl,back)],back);
      const ghost=renderSprite(Q,look,pix,{time:back,light,cloth:clothAlong(tl,look,back)});
      const tone=mix(black?colors.ink:eye,colors.t("#6d6890"),.35+i*.16);
      blit(fb,flat(ghost,tone),IRIS_X+Q.x-(sel.hit===7?i*3:0),GROUND+Q.y,false,.78-i*.17);
    }
  }
  if(look.buddy){
    const friend=renderParts(buildCompanion(look.buddy,t),pix,{light,real:{}});
    blit(fb,friend,IRIS_X+P.x*.4,GROUND+(look.buddy===5?0:P.y*.4));
    if(look.buddy===4)glow(fb,IRIS_X+P.x*.4-19,GROUND+P.y*.4-33,13,eye,.34);
  }
  blit(fb,iSprite,ix,GROUND+P.y,false,clamp(P.alpha));
  const samples=trailSamples(tl,index,t,look);
  if(samples)drawShapesAt(fb,trailShapes(sel.trail,samples,eye,colors),ix,GROUND+P.y);

  if(scene.front)drawLayer(fb,scene.front);
  weather(fb,sel.back,time,colors,true);

  if(sel.glow){
    const bloom=colors.t("#efe6d4");
    for(const l of lights)if(!l.sky)lampBloom(fb,sel.glow,l.x,l.y,l.color?pack(l.color):bloom,l.i);
    if(P.alpha>.5){
      const at=q=>[ix+q[0],GROUND+P.y+q[1]];
      const trail=[];
      for(let i=1;i<6;i++){const back=Math.max(0,t-i*2.5),q=eyeAt(poseAt(tl,tl.segs[segmentAt(tl,back)],back),look);trail.push([IRIS_X+q[0]-i*.6,GROUND+q[1]])}
      const q=swingPoint(P,look,false);
      drawGlows(fb,sel.glow,{eye:at(iSprite.body.eye),shield:P.shield?at(iSprite.body.shield):null,parry:last&&last.kind==="p",trail,
        weapon:P.hold==="reach"?null:[[IRIS_X+q.base[0],GROUND+q.base[1]],[IRIS_X+q.tip[0],GROUND+q.tip[1]]],
        stripes:iSprite.body.stripePts.map(p=>({at:at(p.at),band:p.band}))},eyeHex,time,state.stripes);
    }
  }
  for(const b of bursts)effect(fb,sel.hit,b.d/22,b.cx,b.cy,colors,eye,b.feet);
  return {fb,cam,seg,smooth:pix.smooth,body:iSprite.body};
}

/* ---- putting the picture on a canvas ---- */
const surfaces=new Map();
function toCanvas(fb,own){
  let c=own?null:surfaces.get(fb.w+"x"+fb.h);
  if(!c){c=make(fb.w,fb.h);if(!own)surfaces.set(fb.w+"x"+fb.h,c)}
  c.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(fb.d.buffer),fb.w,fb.h),0,0);
  return c;
}
/* image: {canvas,ox,oy,s,w,h,cam,smooth} */
const imageOf=(frame,own)=>({canvas:toCanvas(frame.fb,own),ox:frame.fb.ox,oy:frame.fb.oy,s:frame.fb.s,w:frame.fb.w,h:frame.fb.h,cam:frame.cam,smooth:frame.smooth});
function present(target,image,view,filter,time){
  const g=target.getContext("2d"),ppu=target.width/view.w,cam=image.cam;
  g.setTransform(1,0,0,1,0,0);
  g.globalAlpha=1;
  g.fillStyle=INK;
  g.fillRect(0,0,target.width,target.height);
  g.imageSmoothingEnabled=!!image.smooth;
  if(cam){
    const cx=target.width/2,cy=target.height/2;
    g.translate(cx+cam.x*ppu,cy+cam.y*ppu);
    g.rotate(cam.tilt);
    g.scale(cam.zoom,cam.zoom);
    g.translate(-cx,-cy);
  }
  g.drawImage(image.canvas,(image.ox-view.x)*ppu,(image.oy-view.y)*ppu,image.w/image.s*ppu,image.h/image.s*ppu);
  screenFilter(g,target,filter,time,ppu/image.s);
}
function drawFight(canvas,view,tl,time,sel,maxS){
  const frame=composeFight(view,tl,time,sel,maxS);
  present(canvas,imageOf(frame),view,sel.filter,time);
  return frame;
}
/* k is how many screen pixels one art pixel covers */
function screenFilter(g,canvas,n,time,k){
  if(!n)return;
  const W=canvas.width,H=canvas.height,u=Math.max(3,Math.round(k));
  g.setTransform(1,0,0,1,0,0);
  if(n===1){g.fillStyle="rgba(0,0,0,.3)";const line=Math.max(1,Math.round(u/4));for(let x=0;x<W;x+=u)g.fillRect(x,0,line,H);for(let y=0;y<H;y+=u)g.fillRect(0,y,W,line)}
  if(n===2){g.fillStyle="rgba(0,0,0,.34)";for(let y=0;y<H;y+=u)g.fillRect(0,y,W,Math.ceil(u/2.4))}
  if(n===3){g.fillStyle="rgba(0,0,0,.42)";const c=Math.max(1,Math.round(u/4));for(let y=0;y<H;y+=u)for(let x=0;x<W;x+=u){g.fillRect(x,y,c,c);g.fillRect(x+u-c,y,c,c);g.fillRect(x,y+u-c,c,c);g.fillRect(x+u-c,y+u-c,c,c);g.fillRect(x,y,u,1)}}
  if(n===4){const v=g.createRadialGradient(W/2,H/2,H*.3,W/2,H/2,W*.65);v.addColorStop(0,"rgba(5,3,10,0)");v.addColorStop(1,"rgba(5,3,10,.82)");g.fillStyle=v;g.fillRect(0,0,W,H)}
  if(n===5){const f=Math.floor(time/4);for(let i=0;i<W*H/(u*u*46);i++){g.fillStyle=i%2?"rgba(255,250,235,.16)":"rgba(0,0,0,.24)";g.fillRect(Math.floor(hash(i,f)*W/u)*u,Math.floor(hash(f,i)*H/u)*u,u,u)}}
  if(n===6){g.globalCompositeOperation="lighter";g.globalAlpha=.26;g.imageSmoothingEnabled=true;g.filter="blur("+Math.round(W/150)+"px) brightness(.9)";g.drawImage(canvas,0,0);g.filter="none";g.globalAlpha=1;g.globalCompositeOperation="source-over"}
  if(n===7){g.fillStyle="#040308";g.fillRect(0,0,W,H*.11);g.fillRect(0,H*.89,W,H*.11)}
}
