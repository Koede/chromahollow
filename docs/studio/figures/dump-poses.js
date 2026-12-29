// Writes the poses of the baked clips, frame by frame, so that the figures can be drawn again in the
// same positions at the same ticks: node dump-poses.js out.json
const fs=require("fs");
const B=require("../tools/bake-lib")(),{S}=B,out={};
const round=v=>typeof v==="number"?Math.round(v*1000)/1000:v;
function record(prefix){
  return (name,look,keys,start,o)=>{
    o=o||{};
    const tl=B.makeClip(keys,start,o.loop,o.move),n=Math.round(tl.total),M=S.metrics(look.real,look.tune),frames=[];
    const wrap=tm=>o.loop?((tm%tl.total)+tl.total)%tl.total:Math.max(0,Math.min(tl.total-.01,tm));
    const poseFn=o.path?tm=>{const q=o.path(tm);return {P:B.poseOf(tl,wrap(tm)),x:q[0],y:q[1]}}:tm=>({P:B.poseOf(tl,wrap(tm)),x:(o.vel||0)*(o.loop?tm:Math.max(0,tm)),y:0});
    for(let t=0;t<n;t++){
      const P=B.poseOf(tl,t),f={};
      for(const k in P)f[k]=round(P[k]);
      f.swing=round(S.simulateCloth(look,poseFn,t,!!o.coat).swing);
      const tr=o.trail===false?null:S.trailSamples(tl,S.segmentAt(tl,t),t,look);
      if(tr)f.trail=1;
      if(o.drop)f.drop=Math.round(o.drop(t,P,look));
      frames.push(f);
    }
    out[name]={M:Object.fromEntries(Object.entries(M).map(([k,v])=>[k,round(v)])),loop:!!o.loop,vel:o.vel||0,frames};
  };
}
B.bake=record();
const iris=S.lookFrom(B.sel,S.state.tune);
require("../tools/iris-clips")(B,"iris_",iris,true);
/* the banner bearer's own keys live in bake-red.js; the ones needed here are repeated */
const {merge,STRIDE}=S,O=Object.assign;
const look=O({},iris,{real:O({},iris.real,{tall:1.5}),tune:iris.tune}),BR=merge({hold:"banner",fa:.55,fe:1.15,w:3.0,ba:-.1,be:.5,lean:.04,c:.1});
const couch=O({},BR,{fa:-.55,fe:1.95,w:1.57,lean:-.1,c:.32,ba:.7,be:1.2,head:.1}),couch2=O({},couch,{fa:-.75,lean:-.16,c:.38}),lunge=O({},BR,{fa:1.45,fe:.05,w:1.57,lean:.55,c:.5,fl:.9,bl:-.7,ba:.9,be:.4});
B.bake("bearer_rest",look,[[50,BR],[50,O({},BR,{c:.17,w:3.05,head:.06})]],null,{loop:1});
B.bake("bearer_walk",look,STRIDE.map(s=>[14,O({},BR,{fl:s.fl*.5,fk:s.fk*.5,bl:s.bl*.5,bk:s.bk*.5,lean:.1,w:3.0+s.fl*.08})]),null,{loop:1,vel:.55});
B.bake("bearer_thrust_windup",look,[[18,couch],[22,couch2]],BR);
B.bake("bearer_thrust",look,[[3,lunge,1],[3,lunge]],couch2);
B.bake("bearer_thrust_recover",look,[[12,lunge],[24,BR]],lunge);
fs.writeFileSync(process.argv[2],JSON.stringify(out));
console.log(Object.keys(out).length,"clips",out.iris_idle.M);
