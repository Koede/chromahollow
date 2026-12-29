// Writes the pose of every frame of Gray Hollow's clips (Iris, Sable, the husks, the bell keeper), so that game.py can
// draw them again on the same ticks: node dump-game.js out.json
// It runs tools/bake-gray.js itself, with the drawing taken out: the keys stay in one place.
const fs=require("fs"),path=require("path");
const libPath=require.resolve("../tools/bake-lib"),lib=require(libPath),out={};
const round=v=>typeof v==="number"?Math.round(v*1000)/1000:v,no=()=>{};
require.cache[libPath].exports=function(){
  const B=lib(),{S}=B;
  const keep=(P,more)=>{const f={};for(const k in P)f[k]=round(P[k]);return Object.assign(f,more)};
  B.writePNG=B.packFrames=B.saveAtlas=B.dropClips=no;B.writeStrip=(name,fb)=>({file:name+".png",w:fb.w,h:fb.h});
  B.bake=(name,look,keys,start,o)=>{
    o=o||{};
    const tl=B.makeClip(keys,start,o.loop,o.move),n=Math.round(tl.total),frames=[];
    const wrap=tm=>o.loop?((tm%tl.total)+tl.total)%tl.total:Math.max(0,Math.min(tl.total-.01,tm));
    const poseFn=o.path?tm=>{const q=o.path(tm);return {P:B.poseOf(tl,wrap(tm)),x:q[0],y:S.GROUND+q[1]}}
      :tm=>{const Q=B.poseOf(tl,wrap(tm));return {P:Q,x:(o.vel||0)*(o.loop?tm:Math.max(0,tm)),y:S.GROUND+(o.lift?Q.lift||0:0)}};
    for(let t=0;t<n;t++){
      const P=B.poseOf(tl,t),tr=o.trail===false?null:S.trailSamples(tl,S.segmentAt(tl,t),t,look);
      const more={swing:round((o.cloth?o.cloth(poseFn,t,P):S.simulateCloth(look,poseFn,t,!!o.coat)).swing)};
      if(tr)more.trail=1;
      const sw=S.swingPoint(Object.assign({},P,{rot:0,sq:1,x:0,y:0}),look,false);more.hand=sw.hand.map(round);more.tip=sw.tip.map(round);
      if(o.drop)more.drop=Math.round(o.drop(t,P,look));
      if(o.alpha)more.alpha=round(o.alpha(t,n));
      if(o.mark){const q=o.mark(P,look),h=S.swingPoint(P,look,false).hand;more.mark=q.map(round);if(Math.hypot(q[0]-h[0],q[1]-h[1])<.5)more.markhand=1}
      frames.push(keep(P,more));
    }
    out[name]={loop:!!o.loop,air:!!o.below,axe:!look.noAxe,crack:!!look.bellCrack,frames};
  };
  B.bakeFrames=(name,n,draw,o)=>{                /* the one clip that is not made of keys: a husk thrown up */
    const real=S.renderSprite,frames=[];
    for(let t=0;t<n;t++){let P=null;const old=globalThis.S.renderSprite;S.renderSprite=(p,l,x,e)=>{const sw=S.swingPoint(Object.assign({},p,{rot:0,sq:1,x:0,y:0}),l,false);P=keep(p,{swing:round(e.cloth.swing),hand:sw.hand.map(round),tip:sw.tip.map(round)});return {body:{eye:[0,0]}}};draw(t,B.LIGHT_R);S.renderSprite=old;frames.push(P)}
    out[name]={loop:!!(o||{}).loop,air:true,axe:false,frames};
  };
  return B;
};
process.argv=[process.argv[0],process.argv[1],process.argv[2],...(process.argv[3]||"iris,sable,husk,keeper").split(",")];
const file=process.argv.splice(2,1)[0];
/* iris0_kneel's length is checked against the rules through the atlas, which the old bake wrote */
console.log=no;
require("../tools/bake-gray.js");
fs.writeFileSync(file,JSON.stringify(out));
process.stdout.write(Object.keys(out).length+" clips, "+Object.values(out).reduce((a,c)=>a+c.frames.length,0)+" frames\n");
