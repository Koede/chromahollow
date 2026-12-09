/* =================== cloth =================== */
/* Secondary motion for the scarf and cloak: springs that lag behind her movement. It is built so
   it cannot clip: every scarf segment is held to the space behind her back and above the floor,
   and the cloak only ever swings back and lifts, never forward into her legs.
   Each frame replays the last moments of motion from the timeline, so frames can be drawn in any
   order and the cards, afterimages and stage agree. */
const CLOTH_WINDOW=150;                /* steps of 1/60 s replayed before each frame */
const SCARF_TAILS=[                    /* [angle offset, length, width, droop, broken] per scarf style */
  [[0,.68,1,.08]],
  [[.36,.5,.72,.08],[-.24,.43,.72,.05]],
  [[0,.56,1.85,.07]],
  [[-.15,.82,.5,.03]],
  [[0,.19,.95,.12]],
  [[0,.56,1.1,.08,true]],
  [[0,.31,.9,.12]],
  [[.1,1,1.15,.2]]
];
const SCARF_SEGS=11;
const SCARF_FLOW=1.55;                 /* the streaming scarf is this much longer than it hangs */
const CLOAK_HEMS=[
  [[.88,1.22],[1.12,.82],[.84,.48],[1.2,-.02],[.86,-.52],[1.2,-1.18],[.86,-1.55],[1.14,-2.28],[.92,-2.36]],
  [[1,1.2],[1.07,.3],[1.09,-.8],[1.05,-1.8],[.96,-2.36]],
  [[.94,1.18],[1.0,.2],[1.02,-.9],[.94,-1.7]],
  [[.98,1.1],[1.03,.45],[.97,-.1],[1.05,-.8],[.98,-1.45],[1.04,-2.1],[.95,-2.5]],
  [[.84,1.75],[1.18,.35],[1.22,-.45],[.9,-2.95]],
  [[.9,1.3],[1.1,.35],[1.02,-.9],[.88,-1.95]],
  [[1,1.02],[1.03,-.2],[1.02,-1.15],[.96,-1.6]],
  [[.8,1.28],[1.16,.98],[.72,.66],[1.06,.36],[.82,.04],[1.3,-.36],[.76,-.7],[1.12,-1.06],[.74,-1.36],[1.28,-1.8],[.84,-2.06],[1.04,-2.72]]
];
function cloakLength(type,M,real,tune){
  const TL=M.torso;
  let len=[TL*1.12,TL*1.12,TL*.9,TL+M.legL*.72,TL*.92,TL*.55,TL+M.legL*.4,TL*1.32][type];
  if(real.wisp)len=TL+M.legL*.6;
  return len*tune.cloak;
}
/* a point on the torso: distance down from the chest, distance forward */
function torsoFrame(J){
  const down=[J.hip[0]-J.chest[0],J.hip[1]-J.chest[1]],dl=Math.hypot(down[0],down[1])||1;
  down[0]/=dl;down[1]/=dl;
  return (along,side)=>[J.chest[0]+down[0]*along+down[1]*side,J.chest[1]+down[1]*along-down[0]*side];
}
function untransform(P,M){
  const cy=-M.H*.5,cos=Math.cos(P.rot),sin=Math.sin(P.rot),sq=(P.sq<0?-1:1)*Math.max(.25,Math.abs(P.sq));
  return q=>{const dx=q[0],dy=q[1]-cy;return [(dx*cos+dy*sin)/sq,-dx*sin+dy*cos+cy]};
}
const wrapAngle=a=>Math.atan2(Math.sin(a),Math.cos(a));

/* poseFn(time) -> {P,x,y}: the pose and where the feet are. coatOnly: Sable, who has no scarf.
   Angles: 0 hangs straight down, positive swings behind her (pi/2 is level behind). */
function simulateCloth(look,poseFn,t,coatOnly){
  const real=look.real;
  if(real.stick)return null;
  const M=metrics(real,look.tune),w=M.tw,TL=M.torso;
  const tails=coatOnly?[]:SCARF_TAILS[look.scarf]||SCARF_TAILS[0];
  const ang=tails.map(()=>new Float64Array(SCARF_SEGS).fill(1)),vel=tails.map(()=>new Float64Array(SCARF_SEGS));
  const air=[];
  let swing=0,swingV=0,last=null,vx=0,vy=0,out=null,pvy=0;
  const hem=new Float64Array(12),hemV=new Float64Array(12);
  for(let step=0;step<=CLOTH_WINDOW;step++){
    const tm=t-CLOTH_WINDOW+step,st=poseFn(tm),P=st.P,face=P.sq<0?-1:1;
    const J=skeleton(P,M),T=transform(P,M),body=torsoFrame(J),W=p=>{const q=T(p);return [q[0]+st.x,q[1]+st.y]};
    const neck=W(body(TL*.06,-w*.6));
    if(last){vx+=((neck[0]-last[0])-vx)*.5;vy+=((neck[1]-last[1])-vy)*.5}
    last=neck;

    /* the air the cloth feels, in her facing (x forward): a breeze from ahead plus her own motion */
    const breeze=.42+.22*Math.sin(tm/41)+.12*Math.sin(tm/13.7);
    const fx=-breeze-vx*face,fy=-vy;
    air.push([fx,fy]);
    if(air.length>24)air.shift();

    /* cloak: one swing amount, back and up only */
    const want=clamp(Math.max(0,-fx-.4)*.85+Math.max(0,-fy)*.7+.06+.05*Math.sin(tm/11),0,1.4);
    swingV=(swingV+(want-swing)*.07)*.86;
    swing=clamp(swing+swingV,0,1.5);
    /* the hem: each point trails the body on its own spring, the lower ones later and looser, so
       the edge ripples and settles with weight. Falling or rising air lifts it, a stop (landing,
       the end of a hop) throws it out, a push upward lets it sag. It only ever goes back and up. */
    const acc=vy-pvy;pvy=vy;
    for(let i=0;i<12;i++){
      const [hx,hy]=air[Math.max(0,air.length-1-Math.round(1+i*1.3))];
      const k=.1-i*.004,load=Math.max(0,-hx-.4)*.5+Math.max(0,-hy)*.16+Math.max(0,hy)*.03;
      const billow=Math.max(0,-acc)*.5+Math.max(0,acc-.5)*.1;
      const t=clamp(load+billow+.1*Math.sin(tm/(9+i*.7)-i*.9),0,1.15);
      hemV[i]=(hemV[i]+(t-hem[i])*k)*.9;
      hem[i]=clamp(hem[i]+hemV[i],0,1.3);
    }

    /* the back line of her torso, as an angle: the scarf must stay behind it */
    const c=W(J.chest),h=W(J.hip),backLine=Math.atan2(-(h[0]-c[0])*face,h[1]-c[1]);
    const last_=step===CLOTH_WINDOW;
    if(last_)out=[];
    const speed=Math.min(1,Math.hypot(vx,vy)*.9);
    tails.forEach(([off,lenK,wK],k)=>{
      const seg=M.H*lenK*look.tune.scarf*SCARF_FLOW/SCARF_SEGS,half=Math.max(.9,M.bulk*2.2)*wK*1.5+.45;
      const A=ang[k],V=vel[k],phase=k*1.9;
      let p=neck;
      const pts=[p],wave=[];
      for(let i=0;i<SCARF_SEGS;i++){
        const u=i/(SCARF_SEGS-1);
        /* each segment answers the air a moment later than the one before it */
        const [ax,ay]=air[Math.max(0,air.length-1-Math.round(i*1.6))];
        /* it streams out behind her, lifting off the neck, and a wave whips down its length:
           small at the knot, wide at the tip, quicker when she moves */
        const lift=1.05+.35*Math.min(1,-ax*.9)-u*.32;
        const w=Math.sin(tm/(5.2-1.6*speed)-i*.78+phase);
        wave.push(w);
        let target=Math.atan2(-ax,ay+.62)*.35+lift+off*.6+w*(.1+.62*Math.pow(u,1.25))*(1+.35*speed);
        const lo=backLine+.22,hi=backLine+(i<3?2.2:2.6);
        target=clamp(backLine+wrapAngle(target-backLine),lo,hi);
        V[i]=(V[i]+wrapAngle(target-A[i])*.16)*.8;
        A[i]=clamp(backLine+wrapAngle(A[i]+V[i]-backLine),lo,hi);
        /* the floor: tip the segment up behind her until it clears */
        const floor=GROUND-half;
        if(p[1]+Math.cos(A[i])*seg>floor){
          const need=Math.acos(clamp((floor-p[1])/seg,-1,1));
          A[i]=Math.min(hi,Math.max(A[i],need));
          V[i]=0;
        }
        const q=[p[0]-Math.sin(A[i])*face*seg,Math.min(floor,p[1]+Math.cos(A[i])*seg)];
        pts.push(q);p=q;
      }
      if(last_){const back=untransform(P,M),loc=pts.map(q=>back([q[0]-st.x,q[1]-st.y]));loc.wave=wave;out.push(loc)}
    });
  }
  /* the soft hem is for the looks the game flags (Iris); every other figure's cloak is as it was */
  return {tails:out,swing,hem:look.runScarf?Array.from(hem):undefined};
}
