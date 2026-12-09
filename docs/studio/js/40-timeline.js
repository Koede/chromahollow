/* =================== timeline =================== */
const EASE={io:p=>p*p*(3-2*p),out:p=>1-(1-p)**3,in:p=>p*p*p,hold:p=>p<.72?p*.18:.13+(p-.72)/.28*.87,sine:p=>(1-Math.cos(p*Math.PI))/2,back:p=>{const q=p-1;return 1+q*q*(2.9*q+1.9)},lin:p=>p};
const merge=p=>Object.assign({},BASE_POSE,p);
function lerpPose(a,b,t){
  const out=Object.assign({},b);
  for(const key of NUM)out[key]=a[key]+(b[key]-a[key])*t;
  return out;
}
const ATTACKS={light:1,heavy:1,jump:1};
function buildTimeline(move,sel){
  const feel=pick(sel,"feel"),impact=pick(sel,"impact");
  const idle=merge(pick(sel,"idle")[0][1]);
  const list=move==="reel"?["idle","run","jump","light","heavy","parry","dodge","hurt"]:[move];
  const segs=[],events=[];
  let t=0;
  /* each move starts from wherever the last one left her; the reel's first move starts from
     where the reel ends, so the loop has no seam */
  const endOf=name=>{const keys=pick(sel,name),c=keys[keys.length-1][1];return Object.keys(c).length?merge(c):idle};
  let carry=endOf(list[list.length-1]);
  for(const name of list){
    const keys=pick(sel,name),loop=name==="idle"||name==="run";
    const reps=move==="reel"&&loop?(name==="run"?3:1):1;
    let prev=move==="reel"?carry:loop?merge(keys[keys.length-1][1]):idle;
    let slow=0;
    for(let rep=0;rep<reps;rep++)for(const [d,changes,flags] of keys){
      const to=Object.keys(changes).length?merge(changes):idle;
      const trail=flags.includes("t");
      let dur=d;
      if(!loop)dur=d*(trail?feel.t:feel.w);
      else if(feel.w>1)dur=d*Math.min(feel.w,1.3);
      if(slow>0){dur*=impact.slow;slow--}
      dur=Math.max(2,dur);
      /* a return to her mark (an empty key) that covers ground is walked, not slid */
      const walk=!loop&&!Object.keys(changes).length&&Math.abs(prev.x-to.x)>=3&&!prev.air;
      segs.push({t0:t,dur,from:prev,to,trail,move:name,walk});
      t+=dur;
      prev=Math.abs(to.rot)>6.2?Object.assign({},to,{rot:0}):to;
      const kind=["h","p","u","s"].find(f=>flags.includes(f));
      if(kind){
        events.push({t,kind,move:name});
        if(kind!=="s"&&impact.stop){segs.push({t0:t,dur:impact.stop,from:to,to,trail:false,move:name,stop:true});t+=impact.stop}
        if(kind==="p"&&impact.slow)slow=2;
      }
    }
    carry=prev;
  }
  const tl={segs,events,total:t,feel,impact,idle,loopMove:move};
  tangents(tl,move==="reel"||list[0]==="idle"||list[0]==="run");
  return tl;
}
/* Smooth feels play the keys as one continuous curve instead of stopping at each key:
   at every key the speed carries over from one segment into the next (a monotone cubic, so it
   never overshoots a key; turning points and held poses still come to rest). */
const SPLINE_FEELS=new Set(["io","out","in","sine"]);
function tangents(tl,wraps){
  const segs=tl.segs,n=segs.length;
  if(!SPLINE_FEELS.has(tl.feel.ease))return;
  const slope=(s,key)=>(s.to[key]-s.from[key])/s.dur;
  for(let i=0;i<n;i++){
    const s=segs[i],prev=i>0?segs[i-1]:wraps?segs[n-1]:null;
    s.m0={};
    for(const key of NUM){
      if(!prev||s.stop||prev.stop){s.m0[key]=0;continue}
      const a=slope(prev,key),b=slope(s,key);
      if(a*b<=0){s.m0[key]=0;continue}
      const w1=2*s.dur+prev.dur,w2=s.dur+2*prev.dur;
      s.m0[key]=(w1+w2)/(w1/a+w2/b);
    }
  }
  for(let i=0;i<n;i++){
    const next=i<n-1?segs[i+1]:wraps?segs[0]:null;
    segs[i].m1=next?next.m0:null;
  }
}
function segmentAt(tl,t){
  let i=0;
  while(i<tl.segs.length-1&&t>=tl.segs[i].t0+tl.segs[i].dur)i++;
  return i;
}
function poseAt(tl,seg,t){
  const p=clamp((t-seg.t0)/seg.dur);
  if(!seg.m0)return lerpPose(seg.from,seg.to,EASE[tl.feel.ease](p));
  /* cubic Hermite between the two keys, with the speeds shared with the neighbouring segments */
  const p2=p*p,p3=p2*p,h00=2*p3-3*p2+1,h10=p3-2*p2+p,h01=-2*p3+3*p2,h11=p3-p2,d=seg.dur;
  const out=Object.assign({},seg.to);
  for(const key of NUM){
    const a=seg.from[key],b=seg.to[key];
    out[key]=h00*a+h01*b+(h10*seg.m0[key]+h11*(seg.m1?seg.m1[key]:0))*d;
  }
  if(seg.walk)stepLegs(out,seg,p);
  return out;
}
/* small steps while she walks back to her mark: whole strides, feet together at both ends */
function stepLegs(P,seg,p){
  /* the steps finish a little before she arrives, so she settles with both feet down */
  const span=Math.abs(seg.to.x-seg.from.x),steps=Math.max(1,Math.round(span/8)),q=Math.min(1,p/.8),ph=q*steps*Math.PI;
  const s=Math.sin(ph),lift=Math.abs(s),dir=Math.sign(seg.from.x-seg.to.x);
  P.fl+=.26*s*dir;P.bl-=.26*s*dir;
  if(Math.floor(q*steps)%2)P.bk-=.5*lift;else P.fk-=.5*lift;
  P.y-=.6*lift;
}
function trailSamples(tl,index,t,look){
  let seg=tl.segs[index],a,b;
  if(seg.trail){const p=clamp((t-seg.t0)/seg.dur);b=p;a=Math.max(0,p-.8)}
  else{
    /* let the last swing linger for a moment */
    let j=index-1;
    while(j>=0&&tl.segs[j].stop)j--;
    if(j<0||!tl.segs[j].trail)return null;
    const age=t-tl.segs[j].t0-tl.segs[j].dur;
    const stopped=tl.segs[index].stop;
    if(!stopped&&age>7)return null;
    a=stopped?.15:.2+age/9;b=1;seg=tl.segs[j];
  }
  const shield=seg.to.shield&&seg.move==="parry"&&seg.to.fa<0;
  const here=poseAt(tl,tl.segs[index],t),out=[];
  for(let i=0;i<=9;i++){
    /* the same curve the body follows, so the trail sits exactly on the blade's path */
    const P=poseAt(tl,seg,seg.t0+seg.dur*(a+(b-a)*i/9));
    const q=swingPoint(P,look,shield),shift=v=>[v[0]-here.x,v[1]-here.y];
    out.push({hand:shift(q.hand),base:shift(q.base),tip:shift(q.tip)});
  }
  return out;
}

/* Sable answers whatever Iris is doing. Their forward is mirrored on screen. */
/* axe resting on the shoulder, head up and back */
const SABLE_REST={hold:"axe",w:3.45,fa:.35,fe:2.35,ba:.3,be:1.3,c:.12};
function sablePose(tl,t){
  let P=merge(Object.assign({},SABLE_REST,{c:.12+Math.sin(t/16)*.05})),flash=false;
  const raise=merge({hold:"axe",fa:3.2,fe:.7,ba:2.9,be:.7,w:3.9,lean:-.25,c:.2});
  const chop=merge({hold:"axe",fa:.9,fe:.2,ba:.7,be:.2,w:.55,lean:.5,c:.55,fl:.8,bl:-.6,x:5});
  const stagger=merge({hold:"axe",fa:3,fe:.5,ba:-1.2,be:0,w:3.6,lean:-.45,head:-.3,x:-6,c:.3});
  const reel=merge(Object.assign({},SABLE_REST,{lean:-.3,head:-.35,x:-4,fa:.1,w:.4}));
  for(const e of tl.events){
    const d=t-e.t;
    if(e.kind==="h"){if(d>=0&&d<16){P=lerpPose(reel,P,clamp((d-6)/10));flash=d<4}continue}
    if(d>=-34&&d<-6)P=lerpPose(P,raise,EASE.io(clamp((d+34)/22)));
    else if(d>=-6&&d<0)P=lerpPose(raise,chop,EASE.in((d+6)/6));
    else if(d>=0&&d<24){
      const after=e.kind==="p"?stagger:chop;
      P=d<8?lerpPose(chop,after,d/8):lerpPose(after,P,clamp((d-14)/10));
    }
  }
  return {P,flash};
}
