/* =================== the rig =================== */
function metrics(real,tune){
  const H=44*(real.tall||1),headH=H/real.heads;
  const legL=H*clamp(.2+real.heads*.045,.26,.5)*tune.leg;
  const torso=Math.max(H*.2,H-headH-legL);
  const bulk=real.bulk*tune.bulk;
  return {H,headR:headH*.52*tune.head,legL,thigh:legL/2,torso,upper:Math.max(4,torso*.58),fore:Math.max(4,torso*.55),
    limb:Math.max(.5,bulk*1.4),tw:bulk*3,bulk,detail:tune.detail<0?real.detail:tune.detail};
}
const go=(p,a,len)=>[p[0]+Math.sin(a)*len,p[1]+Math.cos(a)*len];
function skeleton(P,M){
  const leg=(a,knee)=>{const t=a+P.c,s=t+knee-2*P.c,kn=go([0,0],t,M.thigh);return [kn,go(kn,s,M.thigh)]};
  const f=leg(P.fl,P.fk),b=leg(P.bl,P.bk);
  const drop=P.air?M.legL*.92:Math.max(f[1][1],b[1][1],M.legL*.12)+M.limb*.7;
  const hip=[0,-drop],at=v=>[hip[0]+v[0],hip[1]+v[1]];
  const chest=[Math.sin(P.lean)*M.torso,hip[1]-Math.cos(P.lean)*M.torso];
  const a=P.lean+P.head;
  const head=[chest[0]+Math.sin(a)*M.headR*.82+M.headR*.08,chest[1]-Math.cos(a)*M.headR*.82];
  const sh=[chest[0]+(hip[0]-chest[0])*.18,chest[1]+(hip[1]-chest[1])*.18];
  const shB=[sh[0]-1,sh[1]];
  const elbowF=go(sh,P.fa,M.upper),elbowB=go(shB,P.ba,M.upper);
  return {hip,chest,head,sh,shB,kneeF:at(f[0]),footF:at(f[1]),kneeB:at(b[0]),footB:at(b[1]),
    elbowF,handF:go(elbowF,P.fa+P.fe,M.fore),elbowB,handB:go(elbowB,P.ba+P.be,M.fore)};
}
function transform(P,M){
  const cy=-M.H*.5,cos=Math.cos(P.rot),sin=Math.sin(P.rot);
  return p=>{const dx=p[0]*P.sq,dy=p[1]-cy;return [dx*cos-dy*sin,cy+dx*sin+dy*cos]};
}
/* how much of a banner's pole stands above the hand that carries it */
function bannerLength(M,look){return M.H*1.18*((look&&look.tune&&look.tune.weapon)||1)}
function weaponLength(P,M,look){
  if(P.hold==="axe")return M.H*.5*look.tune.weapon*(look.axe===7?1.28:1);
  if(P.hold==="bell")return M.H*.44;
  if(P.hold==="banner")return bannerLength(M,look);
  return M.H*.38*look.tune.weapon*[1,.6,1.28,1.05,1,1,1.02,1][look.sword];
}
/* where the swinging thing is, for trails */
function swingPoint(P,look,shield){
  const M=metrics(look.real,look.tune),J=skeleton(P,M),T=transform(P,M),off=q=>[q[0]+P.x,q[1]+P.y];
  if(shield){const r=M.H*.13;return {hand:off(T(J.shB)),base:off(T([J.handB[0],J.handB[1]+r*.2])),tip:off(T([J.handB[0]+r,J.handB[1]-r*.6]))}}
  const len=weaponLength(P,M,look);
  return {hand:off(T(J.handF)),base:off(T(go(J.handF,P.w,len*.4))),tip:off(T(go(J.handF,P.w,len)))};
}
/* head-local points: x forward, y down, one unit = head radius, tilting with the neck */
function headFrame(P,M,J){
  const a=P.lean*.42+P.head*.9,cos=Math.cos(a)*M.headR,sin=Math.sin(a)*M.headR;
  return (x,y)=>[J.head[0]+x*cos-y*sin,J.head[1]+x*sin+y*cos];
}
const EYE_AT=[.73,.04];
function eyeAt(P,look){
  const M=metrics(look.real,look.tune),J=skeleton(P,M),q=transform(P,M)(headFrame(P,M,J)(...EYE_AT));
  return [q[0]+P.x,q[1]+P.y];
}
