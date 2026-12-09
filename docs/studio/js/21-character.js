/* =================== characters =================== */
/* The skeleton decides where things go; this file decides what they look like.
   A body is an ordered list of parts, back to front. Each part is one material with its
   own silhouette, plus "marks" painted inside it (folds, wraps, edges, trim). */
const between=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t];

function builder(P,M,T,wobbleAt){
  const parts=[];
  let cur=null;
  const q=p=>T(wobbleAt?wobbleAt(p):p);
  const squash=Math.max(.3,Math.abs(P.sq));
  const part=(m,opt)=>{cur=Object.assign({m:MAT[m],shapes:[],marks:[],line:true,cast:true,sw:1.1,base:2,group:parts.length},opt);parts.push(cur);return cur};
  const ovalAt=(c,rx,ry,ang)=>oval(T(c),Math.max(.01,rx*squash),ry===undefined?rx:ry,(ang||0)+P.rot);
  const mark=(shape,style)=>cur.marks.push(Object.assign({shape,lv:0},style));
  return {
    parts,part,
    cap:(a,b,ra,rb)=>cur.shapes.push(capsule(q(a),q(b),ra,rb)),
    ell:(c,rx,ry,ang)=>cur.shapes.push(ovalAt(c,rx,ry,ang)),
    pol:pts=>cur.shapes.push(poly(pts.map(q))),
    /* style: a number shifts the shade, or {m:material, lv:shift, set:level, color:hex} */
    mcap:(style,a,b,ra,rb)=>mark(capsule(q(a),q(b),ra,rb),typeof style==="number"?{lv:style}:style),
    mell:(style,c,rx,ry)=>mark(ovalAt(c,rx,ry),typeof style==="number"?{lv:style}:style),
    mpol:(style,pts)=>mark(poly(pts.map(q)),typeof style==="number"?{lv:style}:style),
    mline:(style,pts,r)=>{for(let i=1;i<pts.length;i++)mark(capsule(q(pts[i-1]),q(pts[i]),r,r),typeof style==="number"?{lv:style}:style)}
  };
}

/* ---- hoods, drawn in head units ---- */
const HOODS_AT={
  pointed:path([.95,-.60],[.55,-1.56,-.35,-1.45],[-1.36,-1.38,-2.22,-.42],[-1.46,-.55,-1.30,.05],[-1.38,.82,-.68,1.20],[-.02,1.40,.60,1.04],[.02,.60,.10,-.10],[.20,-.78,.95,-.60]),
  round:path([.95,-.60],[.55,-1.50,-.30,-1.40],[-1.46,-1.28,-1.43,-.05],[-1.43,.86,-.66,1.20],[0,1.38,.60,1.04],[.02,.60,.10,-.10],[.20,-.78,.95,-.60]),
  cowl:path([1.22,-.34],[.88,-1.64,-.35,-1.60],[-1.62,-1.46,-1.62,0],[-1.56,1.06,-.70,1.40],[.10,1.54,.82,1.16],[.28,.62,.34,-.12],[.50,-.74,1.22,-.34])
};
const HOOD_TRIM=[[.93,-.58],[.46,-.60],[.19,-.30],[.12,-.08],[.17,.34],[.33,.72],[.58,1.0]];
/* the lock that hides her other eye */
const FRINGE=[[0,-.86],[.62,-.94],[1.08,-.56],[1.18,-.18],[.96,-.40],[.84,-.30],[.70,-.34],[.58,-.08],[.56,.24],[.40,.44],[.42,.20],[.30,.50],[.14,.94],[.12,.30],[0,-.22]];
const BANGS=[[-.1,-.86],[.95,-.76],[1.10,-.22],[.92,-.26],[.84,-.18],[.74,-.28],[.58,-.18],[.54,.20],[.46,.68],[.08,.74],[0,-.3]];
/* the face in the hood's shadow, then the part of it the light still finds */
const SHADED_FACE=[[.10,-.72],[.86,-.66],[1.03,-.26],[1.00,.06],[1.07,.30],[1.16,.50],[1.0,.60],[.96,.84],[.66,1.04],[.28,.96],[.04,.40]];
const CHIN=[[.30,.46],[.68,.34],[1.02,.34],[1.17,.51],[.99,.58],[1.01,.67],[.91,.73],[.94,.87],[.66,1.05],[.32,.94]];
const FACES={
  anime:[[0,-.62],[.70,-.66],[.99,-.24],[1.01,.18],[1.11,.38],[.98,.45],[.90,.84],[.62,1.06],[.16,.86],[-.20,.40]],
  real:[[0,-.66],[.64,-.70],[.92,-.30],[.94,-.04],[1.19,.37],[.98,.46],[1.01,.58],[.89,.68],[.93,.84],[.72,1.07],[.26,.96],[-.16,.50]],
  cartoon:path([.0,-.62],[.8,-.8,1.0,-.1],[1.0,.12],[1.16,.30,1.0,.40],[1.02,.90,.52,1.00],[-.1,1.02,-.24,.30],[-.30,-.40,0,-.62]),
  mask:path([-.05,-.70],[.70,-.86,1.04,-.30],[1.14,.30,.86,.78],[.62,1.16,.34,1.02],[-.18,.70,-.22,.10],[-.28,-.50,-.05,-.70])
};
const BOOT=[[-1.05,-2.1],[.95,-2.1],[1.05,-.9],[1.6,-.35],[2.55,-.05],[2.78,.45],[2.6,.78],[-1.15,.78],[-1.36,.2],[-1,-.8]];

/* war axe heads as [along the haft, out to the side] */
const AXE_HEADS=(()=>{
  const crescent=[[-3,.8],[-4.2,2.8],[-8.8,6.2],[-6.6,8.4],[-3.2,9.9],[.8,10.1],[4.2,8.6],[5.8,6.6],[3,5.6],[1.9,3.2],[2.1,.8]];
  const edge=[[-8.2,6.4],[-6.3,8],[-3.1,9.4],[.8,9.6],[3.9,8.2],[5.2,6.8]];
  const flip=pts=>pts.map(([a,s])=>[a,-s]);
  const spike=[[-1.8,-.6],[-.4,-4.4],[1.2,-.6]];
  return [
    {head:[crescent,spike],edge:[edge]},
    {head:[crescent,flip(crescent)],edge:[edge,flip(edge)]},
    {head:[[[1.8,0],[1.8,6.2],[-1,7.7],[-6,7.7],[-12.4,6.4],[-10.4,4.4],[-6,3],[-5,0]],spike],edge:[[[1.4,6.2],[-1,7.2],[-6,7.2],[-11.6,6.2]]]},
    {head:[[[2.6,-1.8],[3.1,7.8],[2,9.2],[-9.6,9.8],[-11.6,8.4],[-11,-1.8]]],edge:[[[1.9,8.7],[-9.4,9.2],[-10.9,8.1]]]},
    {head:[[[-5,0],[-7.6,5],[-6.2,7.5],[-3,7.9],[.5,7.2],[1.5,4],[1,0]],[[1,-.6],[-1.5,-5],[-6.4,-8.8],[-3.6,-4],[-3,-.6]]],edge:[[[-7,5.2],[-5.8,7],[-3,7.4],[.2,6.8]]]},
    {head:[[[-10,.8],[-9.4,5],[-6.8,8.3],[-3,9.7],[1,8.8],[3.6,6],[4.1,.8]],spike],edge:[[[-8.9,5.1],[-6.5,7.9],[-3,9.2],[.8,8.4],[3.2,5.9]]]},
    {head:[[[-6,.8],[-9.5,5.8],[-6.4,8.3],[-4.4,7.2],[-3.8,4.6],[-2.4,6.4],[-1.5,8.9],[2.7,6.8],[2,.8]],spike],edge:[[[-8.9,5.9],[-6.4,7.8],[-4.6,6.8]],[[-1.4,8.3],[2.2,6.5]]]},
    {head:[crescent,spike],edge:[edge]}
  ];
})();

function buildBody(P,look,time,isSable,sim){
  const real=look.real,M=metrics(real,look.tune),J=skeleton(P,M),T=transform(P,M);
  const wob=real.wobble?p=>[p[0]+(hash(p[0]|0,(time/9)|0)-.5)*1.4,p[1]+(hash(p[1]|0,(time/9)|0)-.5)*1.4]:null;
  const b=builder(P,M,T,wob);
  const {part,cap,ell,pol,mcap,mell,mpol,mline}=b;
  const L=M.limb,D=M.detail,rad=M.headR,TL=M.torso,w=M.tw;
  const thin=real.stick||real.thin,flare=sim?clamp(sim.swing+P.flare*.35,0,1.6):P.flare;
  const H_=headFrame(P,M,J),HP=pts=>pts.map(([x,y])=>H_(x,y)),k=rad/5.7;
  const stripePts=[],eyeShapes=[];
  let eyeZ=0;

  /* a point on the torso: distance down from the chest, distance forward */
  const down=[J.hip[0]-J.chest[0],J.hip[1]-J.chest[1]],dl=Math.hypot(down[0],down[1])||1;
  down[0]/=dl;down[1]/=dl;
  const body=(along,side)=>[J.chest[0]+down[0]*along+down[1]*side,J.chest[1]+down[1]*along-down[0]*side];

  /* ---------------- weapons ---------------- */
  const axeShape=(grip,angle,len,stowed)=>{
    const end=go(grip,angle,len),k0=M.H/44*look.tune.weapon*(stowed?.72:1),side=stowed?Math.PI/2:-Math.PI/2;
    const u=[Math.sin(angle),Math.cos(angle)],v=[Math.sin(angle+side),Math.cos(angle+side)];
    const at=([a,s])=>[end[0]+(u[0]*a+v[0]*s)*k0,end[1]+(u[1]*a+v[1]*s)*k0];
    const group="axe"+(stowed?1:0);
    part("hilt",{group,sw:.5,base:stowed?1:2});
    const butt=go(grip,angle,-len*.2),top=go(grip,angle,len+1.8*k0);
    cap(butt,top,Math.max(.6,.9*k0));
    if(D>=2&&!thin)for(let i=0;i<4;i++){const a=go(grip,angle,-len*.14+i*1.5);mcap(1,go(a,angle+1.9,1.1*k0),go(a,angle-1.2,1.1*k0),.28)}
    mell({m:MAT.metal},butt,1.1*k0);
    const shape=AXE_HEADS[look.axe];
    part("axe",{group,sw:1.2,base:2});
    for(const pts of shape.head)pol(pts.map(at));
    for(const pts of shape.edge)mline({set:4},pts.map(at),.38*k0);
    mcap({set:3},at([-1.8,.4]),at([1.6,.4]),.45*k0);
    if(D>=2)mell({m:MAT.metal,lv:-1},at([-.1,1.8]),.75*k0);
  };
  const swordShape=(grip,angle)=>{
    const len=M.H*.38*look.tune.weapon*[1,.6,1.28,1.05,1,1,1.02,1][look.sword],k0=look.tune.weapon;
    const u=[Math.sin(angle),Math.cos(angle)],v=[u[1],-u[0]];
    const at=(a,s)=>[grip[0]+u[0]*a+v[0]*s,grip[1]+u[1]*a+v[1]*s];
    const wd=[1.3,1.3,.62,1.2,2.25,1.35,1,1.35][look.sword]*k0;
    part("hilt",{group:"sword",sw:.4});
    cap(at(-3.6,0),at(1.4,0),.72*k0);
    if(D>=2)for(let i=0;i<3;i++)mcap(1,at(-3+i*1.4,-.8),at(-2.3+i*1.4,.8),.26);
    part("metal",{group:"sword",sw:.5,base:2});
    ell(at(-4.1,0),1.05*k0);
    if(look.sword===7){
      part("wood",{group:"sword",sw:.7});
      cap(at(2,0),at(len,0),wd,wd*.85);
      mcap(-1,at(4,.2),at(len*.8,-.2),.22);
    }else{
      const outline=[
        [[2,-wd],[len*.8,-wd*.86],[len,0],[len*.8,wd*.86],[2,wd]],
        [[2,-wd],[len*.66,-wd*.9],[len,0],[len*.7,wd*.9],[2,wd]],
        [[2,-wd],[len*.88,-wd*.8],[len,0],[len*.88,wd*.8],[2,wd]],
        [[2,-wd],[len*.45,-wd*.95],[len*.76,-.1],[len,3.4*k0],[len*.86,2.4*k0],[len*.6,wd+.9],[2,wd]],
        [[2,-wd],[len*.86,-wd],[len,-wd*.25],[len*.9,wd],[2,wd]],
        [[2,-wd],[len*.4,-wd],[len*.46,-wd*.2],[len*.53,-wd],[len*.68,-wd*.92],[len*.73,-wd*.15],[len*.8,-wd*.8],[len,0],[len*.8,wd*.9],[2,wd]],
        [[2,-wd*.7],[len*.36,-wd*.62],[len*.68,-wd*1.85],[len*.86,-wd*1.45],[len,0],[len*.86,wd*1.45],[len*.68,wd*1.85],[len*.36,wd*.62],[2,wd*.7]]
      ][look.sword];
      part("blade",{group:"sword",sw:.55});
      pol(outline.map(([a,s])=>at(a,s)));
      if(look.sword!==2)mcap(1,at(3,0),at(len*(look.sword===3?.66:.84),0),.26);
      mcap(-1,at(3,wd*.55),at(len*.7,wd*(look.sword===6?1:.55)),.2);
    }
    part("metal",{group:"sword",sw:.4,base:1});
    if(look.sword===2)ell(at(1.7,0),1.7*k0);
    else pol([[.9,-2.8],[2.5,-2.5],[2.1,0],[2.5,2.5],[.9,2.8],[1.4,0]].map(([a,s])=>at(a*1,s*k0)));
    mell({m:MAT.metal,set:3},at(1.7,0),.55*k0);
  };
  const shieldShape=(c,size)=>{
    const r=M.H*.125*(size||1),at=(x,y)=>[c[0]+x*r,c[1]+y*r],P_=pts=>pts.map(([x,y])=>at(x,y));
    const small=size&&size<1;
    const rim=()=>part("shield",{group:"shield",base:1,sw:r*.22});
    const face=()=>part("shield",{group:"face",base:2,sw:r*.34});
    const emblem=()=>{
      if(small||D<1||thin)return;
      mline(-1,P_([[-.50,0],[-.24,-.24],[0,-.30],[.24,-.24],[.50,0],[.24,.24],[0,.30],[-.24,.24],[-.50,0]]),.3);
    };
    const rivets=n=>{if(D>=2&&!small)for(let i=0;i<n;i++){const a=i*TAU/n+TAU/(n*2);b.mell({m:MAT.metal},at(Math.cos(a)*.84,Math.sin(a)*.84),.42)}};
    let boss=true;
    switch(look.shield){
      case 2:
        rim();pol(P_([[-.98,-1.1],[0,-1.28],[.98,-1.1],[.84,.4],[0,1.8],[-.84,.4]]));
        face();pol(P_([[-.7,-.84],[0,-.98],[.7,-.84],[.6,.3],[0,1.36],[-.6,.3]]));
        emblem();mcap(-1,at(0,.36),at(0,1.2),.25);break;
      case 3:
        rim();pol(P_([[-1,-1],[1,-1],[1,1],[-1,1]]));
        face();pol(P_([[-.72,-.72],[.72,-.72],[.72,.72],[-.72,.72]]));
        emblem();rivets(4);break;
      case 7:
        rim();pol(P_([[-1.18,0],[-.6,-1.06],[.6,-1.06],[1.18,0],[.6,1.06],[-.6,1.06]]));
        face();pol(P_([[-.86,0],[-.44,-.76],[.44,-.76],[.86,0],[.44,.76],[-.44,.76]]));
        emblem();rivets(6);break;
      default:{
        const big=look.shield===4?1.4:1,R_=r*big;
        rim();ell(c,R_);
        if(look.shield===5)for(let i=0;i<8;i++){const a=i*TAU/8;pol([at(Math.cos(a-.2)*.9*big,Math.sin(a-.2)*.9*big),at(Math.cos(a)*1.55*big,Math.sin(a)*1.55*big),at(Math.cos(a+.2)*.9*big,Math.sin(a+.2)*.9*big)])}
        face();ell(c,R_*.76);
        if(look.shield===1){mell({m:MAT.shield,set:1},c,r*.46);mell({m:MAT.face},c,r*.3);boss=false}
        else emblem();
        if(look.shield===6){mline({m:MAT.metal,set:0},P_([[-.12,-.98],[.2,-.42],[-.06,-.1],[.34,.3],[-.2,.96]]),.34);mline({m:MAT.metal,set:0},P_([[.34,.3],[.74,.4]]),.28)}
        rivets(4);
      }
    }
    if(boss){part("metal",{group:"boss",sw:.5});ell(c,r*(look.shield===5?.34:.22));mell({set:4},at(-.06,-.08),r*.08)}
  };

  /* ---------------- limbs ---------------- */
  const cloth={sleeve:isSable?"sCloak":"hood",under:isSable?"sTunic":"tunic",pants:isSable?"sTunic":"pants",wrap:isSable?"boot":"wrap",boot:isSable?"hilt":"boot"};
  const hose=(a,bb,c)=>between(between(a,c,.5),bb,.62);
  const arm=(sh,el_,hd,front)=>{
    const base=front?2:1,group="arm"+front;
    if(thin){part("ink",{group,sw:0,line:false});cap(sh,el_,.62);cap(el_,hd,.62);return}
    part(front?cloth.sleeve:cloth.under,{group,base,sw:.8});
    if(real.hose){const m=hose(sh,el_,hd);cap(sh,m,L*.8);cap(m,hd,L*.8)}
    else{
      cap(sh,el_,L*1.22,L*.98);cap(el_,hd,L*.96,L*.7);
      ell(sh,L*1.34,L*1.24);
      if(D>=3)mcap(-1,between(sh,el_,.78),between(sh,el_,1.04),.3);
    }
    if(D>=2&&!real.hose){
      const from=between(el_,hd,isSable?.34:.5);
      part(cloth.wrap,{group,base,sw:.5,line:false});
      cap(from,hd,L*.9,L*.76);
      const dx=hd[0]-el_[0],dy=hd[1]-el_[1],l=Math.hypot(dx,dy)||1,nx=-dy/l*L,ny=dx/l*L;
      for(const t of isSable?[.4,.92]:[.64,.86]){const p=between(el_,hd,t);mcap(-1,[p[0]-nx,p[1]-ny],[p[0]+nx+dx/l*.7,p[1]+ny+dy/l*.7],.26)}
    }
    if(real.joints){part("mask",{group,sw:.4,line:false});ell(sh,L*.55);ell(el_,L*.55)}
  };
  const hand=(p,front,from)=>{
    const base=front?2:1,group="arm"+front;
    if(thin)return;
    if(real.hose){part("mask",{group:"glove"+front,base,sw:.9});ell(p,L*1.9);mcap(-1,[p[0]-L,p[1]-L*.4],[p[0]+L*.6,p[1]-L*.2],.3);return}
    if(D<1)return;
    const dx=p[0]-from[0],dy=p[1]-from[1],l=Math.hypot(dx,dy)||1;
    part(isSable?"boot":D>=2?"wrap":"skin",{group,base,sw:.5,line:false});
    ell(p,L*1.04);
    cap(p,[p[0]+dx/l*L*.7,p[1]+dy/l*L*.7],L*.82,L*.66);
    if(D>=3)mcap(-1,[p[0]-L*.2,p[1]-L*.7],[p[0]+L*.5,p[1]+L*.2],.24);
  };

  const leg=(front)=>{
    const knee=front?J.kneeF:J.kneeB,foot=front?J.footF:J.footB;
    const off=(front?1:-1)*w*.26,hip=[J.hip[0]+off,J.hip[1]],kn=[knee[0]+off*.5,knee[1]];
    const base=front?2:1,group="leg"+front;
    if(thin){part("ink",{group,sw:0,line:false});cap(hip,kn,.65);cap(kn,foot,.65);cap(foot,[foot[0]+2.2,foot[1]],.65);return}
    const type=isSable?1:look.legs;
    part(cloth.pants,{group,base,sw:.8});
    if(real.hose){const m=hose(hip,kn,foot);cap(hip,m,L*.9);cap(m,foot,L*.9)}
    else if(type===3){cap(hip,kn,L*1.75,L*1.95);cap(kn,between(kn,foot,.86),L*1.8,L*1.0);mcap(-1,between(hip,kn,.5),between(kn,foot,.5),.35)}
    else{cap(hip,kn,L*1.42,L*1.02);cap(kn,between(kn,foot,.34),L*1.04,L*1.08);cap(between(kn,foot,.34),foot,L*1.08,L*.7)}

    /* the foot turns with the shin, but stays flat when planted */
    let tilt=-Math.atan2(foot[0]-kn[0],foot[1]-kn[1])*.65;
    if(foot[1]>-L*2.2)tilt*=.3;
    const size=real.hose?1.55:type===5?.86:1.1,cos=Math.cos(tilt)*L*size,sin=Math.sin(tilt)*L*size;
    const boot=BOOT.map(([x,y])=>[foot[0]+x*cos-y*sin,foot[1]+x*sin+y*cos]);
    const B=(x,y)=>[foot[0]+x*cos-y*sin,foot[1]+x*sin+y*cos];

    if(!real.hose){
      if(type===0){
        part("boot",{group,base,sw:.6,line:false});
        cap(between(kn,foot,.26),foot,L*1.18,L*.9);
        if(D>=2)for(const t of [.38,.6,.82]){const p=between(kn,foot,t);mcap({m:MAT.wrap,set:front?2:1},[p[0]-L*1.3,p[1]-L*.55],[p[0]+L*1.3,p[1]+L*.3],.3)}
      }else if(type===1){
        part(cloth.boot,{group,base,sw:.8,line:false});
        cap(between(kn,foot,.1),foot,L*1.24,L*.98);
        mcap(1,[kn[0]-L*1.2,kn[1]+L*.5],[kn[0]+L*1.3,kn[1]+L*.3],.5);
      }else if(type===2){
        part("skin",{group,base,sw:.6,line:false});
        cap(between(kn,foot,.22),foot,L*.94,L*.66);
      }else if(type===4){
        part("metal",{group,base,sw:.8});
        cap(between(kn,foot,.12),between(kn,foot,.9),L*1.18,L*.95);
        ell(kn,L*1.22,L*1.12);
        mcap(1,between(kn,foot,.2),between(kn,foot,.82),.3);
      }else if(type===3){
        part(cloth.boot,{group,base,sw:.5,line:false});
        cap(between(kn,foot,.8),foot,L*1.05,L*.95);
      }
    }
    part(type===2?"skin":real.hose?"ink":cloth.boot,{group,base,sw:.7,line:type===0||type===2?false:true});
    pol(boot);
    if(type!==2&&D>=1){
      mpol({m:MAT.hilt,set:front?1:0},[B(-1.5,.38),B(2.9,.38),B(2.7,1),B(-1.4,1)]);
      if(type!==0&&D>=2)mcap(1,B(-.9,-1.7),B(.9,-1.75),.3);
      if(type===0&&D>=2)mcap({m:MAT.wrap,set:front?2:1},B(.1,-1.5),B(1.4,.1),.3);
    }
    if(real.joints){part("mask",{group,sw:.4,line:false});ell(hip,L*.6);ell(kn,L*.6)}
  };

  /* ---------------- scarf ---------------- */
  const scarfTail=(angleOffset,lenK,w0,droop,broken,sim)=>{
    const n=SCARF_SEGS,len=M.H*lenK*look.tune.scarf,seg=len/n,pts=[body(TL*.06,-w*.6)],wave=[];
    let p=pts[0];
    if(sim){
      /* simulated cloth: the rope is already there; the turning-over shade still runs along it */
      pts.length=0;pts.push(...sim);
      for(let i=0;i<n;i++)wave.push(sim.wave?sim.wave[i]:Math.sin(time/9-i*1.1));
    }else for(let i=0;i<n;i++){
      const s=Math.sin(time/9-i*1.1);
      /* lifts off the neck, then falls in an S; the same ripple as before runs along it */
      const curve=-.5*(1-flare*.5)+i*.15*(1-flare*.6)+Math.sin(i*1.45+.3)*.55*(1-flare*.5);
      const a=-(1.0+.6*flare)+angleOffset+curve+s*(.16+.24*flare)*Math.min(1,i/2)+i*droop*.3*(1-flare*.7);
      const q=go(p,a,seg);
      q[1]=Math.min(q[1],-1.2);
      pts.push(q);wave.push(s);p=q;
    }
    /* it narrows where it twists */
    const width=sim?t=>w0*(1.2+.25*Math.sin(t*3.1))*(.5+.5*Math.abs(Math.cos(t*5.2-time/11))):t=>w0*(1.12-t*.18)*(.62+.38*Math.abs(Math.cos(t*4.4-time/16)));
    const rib=ribbon(pts,width,w0*.9);
    const up=rib.up,dn=rib.down;
    part("scarf",{group:"scarf",sw:.9});
    if(broken){
      for(const [from,to] of [[0,3],[3.35,5],[5.45,7]].map(r=>r.map(x=>x*n/7))){
        const a=Math.floor(from),z=Math.ceil(to),top=[],bot=[];
        for(let i=a;i<=z&&i<=n;i++){
          const x=Math.max(from,Math.min(to,i)),j=Math.min(n-1,Math.floor(x)),t=x-j;
          top.push(between(up[j],up[j+1],t));bot.push(between(dn[j],dn[j+1],t));
        }
        pol(top.concat(bot.reverse()));
      }
    }else pol(rib.outline);
    for(let i=0;i<n;i++){
      /* where the cloth turns over we see its shaded side */
      if(wave[i]<-.35&&i>0)mpol(-1,[up[i],up[i+1],dn[i+1],dn[i]]);
      if(wave[i]>.15&&D>=1)mcap(1,between(up[i],dn[i],.18),between(up[i+1],dn[i+1],.18),.32);
      if(D>=2&&i>1&&i<n-1&&wave[i]>=-.35)mcap(-1,between(up[i],dn[i],.66),between(up[i+1],dn[i+1],.7),.22);
    }
    const along=(u,side)=>{const x=u*n,i=Math.min(n-1,Math.floor(x)),t=x-i;return side?between(up[i],up[i+1],t):between(dn[i],dn[i+1],t)};
    for(let band=0;band<4;band++){
      const u0=.28+band*.165,u1=u0+.095;
      const mid=between(along((u0+u1)/2,true),along((u0+u1)/2,false),.5);
      stripePts.push({at:T(mid),band});
      if(band<look.stripes)mpol({color:STRIPE[band]},[along(u0,true),along(u1,true),along(u1,false),along(u0,false)]);
    }
  };
  const scarfWidth=Math.max(.9,M.bulk*2.2);

  /* ---------------- cloak ---------------- */
  const cloakBack=(along,side,fl)=>{
    const p=body(along,side);
    if(fl===undefined)fl=sim&&sim.hem?flare*.55+.15:flare;
    /* moving cloth hangs close to her at the shoulders and swings out toward its hem, like a
       pendulum, so its edge is a curve and not a ruler */
    const k=clamp(along/(TL*1.3),0,1.4),g=sim&&sim.hem?Math.pow(k,1.6)*.95:1;
    p[0]-=fl*along*.5*g*(side<0?1:.22);
    p[1]=Math.min(p[1]-fl*(side<0?along*(sim&&sim.hem?.03:.22)*g:0),-1);
    return p;
  };
  const sway=i=>Math.sin(time/10-i*1.35)*(.35+flare*1.1);
  const HEMS=CLOAK_HEMS;
  const cloak=type=>{
    const len=cloakLength(type,M,real,look.tune);
    /* moving cloth is soft: the notches of the picked hem are eased toward their neighbours, the hem
       ripples along its length, and the curve through its points is smoothed */
    const raw=HEMS[type],soft=sim&&sim.hem,relax=(k,i)=>{const a=raw[i][k];return i&&i<raw.length-1?a*.4+(raw[i-1][k]+raw[i+1][k])*.3:a};
    let hem=raw.map((h,i)=>cloakBack(len*(soft?relax(0,i):h[0])+(i?sway(i)*(soft?.9:.5):0),w*(soft?relax(1,i):h[1]),soft?clamp(flare*.3+sim.hem[i]*(i?.6:.2),0,1.05):undefined));
    if(soft)hem=smooth(hem,3);
    const collar=[body(-TL*.02,-w*1.15),body(-TL*.12,-w*.2),body(-TL*.05,w*.88),body(TL*.13,w*1.22),cloakBack(len*.46,w*1.16)];
    const rear=[cloakBack(len*.62,-w*2.28),cloakBack(len*.3,-w*1.78)];
    if(type===2){
      part("cloak",{group:"tails",base:1,sw:1.4});
      pol([body(len*.55,-w*1.2),body(len*.8,-w*.3),cloakBack(len+M.legL*.62+sway(2),-w*1.1),cloakBack(len+M.legL*.5,-w*1.95)]);
      pol([body(len*.45,-w*1.5),body(len*.65,-w*1),cloakBack(len+M.legL*.42+sway(4),-w*2.5),cloakBack(len+M.legL*.2,-w*3)]);
    }
    if((type===0||type===3||type===7)&&D>=1){
      /* the shadowed lining shows under the hem */
      part("cloak",{group:"lining",base:0,sw:0,line:false,cast:false});
      pol([body(TL*.3,w*.9),...hem.map(p=>[p[0]+1,Math.min(p[1]+1.3,-.8)]),body(TL*.3,-w*1.4)]);
    }
    part("cloak",{group:"cloak",sw:2.1});
    pol([...collar,...hem,...rear]);
    mcap(-1,body(TL*.2,-w*1.15),body(TL*.15,w*1.12),.3);
    if(D>=1){
      mpol(-1,[body(TL*.2,-w*.28),cloakBack(len*1.02,-w*.5),cloakBack(len*.96,-w*1.12)]);
      mpol(1,[body(TL*.2,w*.72),cloakBack(len*.98,w*.72),cloakBack(len*.94,w*1.02),body(TL*.2,w*1.02)]);
    }
    if(D>=2){
      mpol(-1,[body(TL*.34,-w*1.12),cloakBack(len*.92,-w*1.72),cloakBack(len*.78,-w*2.2)]);
      mpol(-1,[body(TL*.42,w*.36),cloakBack(len*.96,w*.34),cloakBack(len*.98,w*.08)]);
    }
    if(type===4&&D>=1)for(let i=0;i<7;i++){const s=w*(1.3-i*.62),a=len*.86;mpol({m:MAT.wrap,lv:-1},[cloakBack(a,s),cloakBack(a-1.8,s-w*.3),cloakBack(a,s-w*.6)])}
    if(type===6&&D>=1){
      mcap({m:MAT.hilt},body(TL*.78,-w*1.4),body(TL*.78,w*1.3),.85);
      mell({m:MAT.metal,set:3},body(TL*.78,w*.8),.8);
      mcap(-1,body(TL*.2,w*.6),cloakBack(len,w*.45),.28);
      if(D>=3)for(let i=1;i<4;i++)mell({m:MAT.metal},body(TL*.18*i,w*.92),.45);
    }
    if(type===7&&D>=2){mell({m:MAT.face},cloakBack(len*.68,-w*1.2),.7,1.2);mell({m:MAT.face},cloakBack(len*.78,w*.2),.55,.85)}
    if(D>=3&&type!==6&&type!==4){
      /* stitched patch */
      const p=cloakBack(len*.62,-w*1.25);
      mpol(1,[[p[0]-1.4,p[1]-1.2],[p[0]+1.3,p[1]-1.5],[p[0]+1.5,p[1]+1.3],[p[0]-1.2,p[1]+1.5]]);
      for(let i=0;i<3;i++)mcap(-1,[p[0]-1.5+i*1.4,p[1]-1.7],[p[0]-1.5+i*1.4,p[1]-1],.2);
    }
    if(D>=4)mell({m:MAT.metal,set:3},body(TL*.05,w*.92),1);
    if(real.wisp){
      let p=cloakBack(len*.85,-w*.3);
      part("cloak",{group:"cloak",sw:1,line:false});
      for(let i=0;i<4;i++){
        const q=[p[0]-3-Math.sin(time/8+i)*1.2,Math.min(p[1]+M.legL*.13,-2)];
        cap(p,q,w*(1-i*.22),w*(.8-i*.19));p=q;
      }
    }
  };
  /* Sable: a long split coat under a fur mantle */
  const coat=()=>{
    const len=TL+M.legL*.7;
    part("sCloak",{group:"coatBack",base:1,sw:1.4});
    pol([body(TL*.3,-w*1),body(TL*.3,w*.6),cloakBack(len*1.04+sway(1),-w*.2),cloakBack(len*1.1+sway(3),-w*1.2),cloakBack(len*.98,-w*2.1),cloakBack(len*.5,-w*1.8)]);
    part("sCloak",{group:"coat",sw:1.8});
    pol([body(-TL*.04,-w*1.15),body(-TL*.1,0),body(-TL*.02,w*1.05),body(TL*.35,w*1.2),body(TL*.7,w*1),cloakBack(len*.98,w*1.42),cloakBack(len*1.04,w*.78),body(TL*1.02,w*.2),cloakBack(len*1.02+sway(2),-w*.55),cloakBack(len*.94,-w*1.5),body(TL*.62,-w*1.35)]);
    mcap({m:MAT.wrap,set:1},body(TL*.76,-w*1.3),body(TL*.76,w*1.15),1.15);
    mcap({m:MAT.wrap,set:2},body(TL*.72,-w*1.3),body(TL*.72,w*1.15),.35);
    mpol({m:MAT.wrap,set:1},[body(TL*.8,w*.2),body(TL*1.3,w*.1),body(TL*1.22,w*.55),body(TL*.8,w*.8)]);
    mell({m:MAT.metal,set:3},body(TL*.76,w*.7),.9);
    mcap({m:MAT.boot,lv:1},body(TL*.06,w*.9),body(TL*.7,-w*.5),.8);
    mcap(1,body(TL*.9,w*.9),cloakBack(len*.96,w*1.18),.35);
    mpol(-1,[body(TL*.86,-w*.6),cloakBack(len*.96,-w*.8),cloakBack(len*.92,-w*1.25)]);
    mline(1,[cloakBack(len*.97,w*1.36),cloakBack(len*1.0,w*.86),body(TL*1.08,w*.3)],.3);
    part("sFur",{group:"mantle",sw:1.4,base:3});
    pol([body(-TL*.14,-w*1.5),body(-TL*.24,w*.2),body(-TL*.06,w*1.3),body(TL*.2,w*1.45),body(TL*.14,w*.9),body(TL*.34,w*.62),body(TL*.2,w*.2),body(TL*.4,-w*.18),body(TL*.24,-w*.6),body(TL*.44,-w*1.05),body(TL*.2,-w*1.3),body(TL*.34,-w*1.95),body(TL*.02,-w*1.8)]);
    if(D>=1)for(let i=0;i<6;i++){const s=w*(1-i*.52),a=TL*(.02+(i%2)*.1);mcap(i%2?1:-1,body(a,s),body(a+TL*.12,s-w*.28),.3)}
  };

  /* ================ back to front ================ */
  if(P.hold!=="axe"&&(!isSable||look.axeOnBack)&&!look.noAxe)axeShape([J.hip[0]-w*.5,J.hip[1]+1],Math.PI+.42,TL*1.38*look.tune.weapon,true);
  /* a weapon resting on the shoulder passes behind the head */
  const shouldered=P.fe>1.8&&P.w>3.2;
  /* the village's cracked bell, swung by the stump of its yoke: [along the arm's line, out to the side].
     look.bellCrack is how far the crack has opened: 0 (or not given) is the wedge its rim has always
     had; toward 1 the wedge is torn wider and deeper, and a jagged split runs up the bell from it. */
  const bellShape=(hand,ang,size)=>{
    const dx=Math.sin(ang),dy=Math.cos(ang),crack=look.bellCrack||0;
    const at=(a,s)=>[hand[0]+(dx*a+dy*s)*size,hand[1]+(dy*a-dx*s)*size];
    part("wood",{group:"yoke",sw:.6});
    cap(at(-.3,0),at(.46,0),size*.1,size*.1);
    part("metal",{group:"clapper",sw:.4,line:false});
    ell(at(1.5,.04),size*.13);
    /* the bell's body stays in the husk's own dark, so it reads as a shape and not a flat pale disc;
       only a glint along its mouth stays shield-pale, so it still reads at a glance as the one lit
       thing on the keeper, but a crescent, not a second moon */
    part("wood",{group:"bell",sw:size*.22,base:1});
    pol([at(.34,-.2),at(.44,-.36),at(.78,-.44),at(1.18,-.58),at(1.32,-.78),at(1.46,-.74),at(1.46,-.2-.14*crack),at(1.12-.14*crack,-.1),at(1.46,.04+.12*crack),at(1.46,.74),at(1.32,.78),at(1.18,.58),at(.78,.44),at(.44,.36),at(.34,.2)]);
    part("shield",{group:"bellRim",sw:size*.07,line:false});
    cap(at(1.28,-.7),at(1.28,.7),size*.09,size*.09);
    /* the pale bell carries ink on it so it reads as a bell and not a flag: a dark lip at the mouth, a band
       round the waist, a seam down the shaded side, and the crack that has always been there */
    mline({m:MAT.ink},[at(1.43,-.7),at(1.43,.7)],size*.04);
    mline({m:MAT.ink},[at(.86,-.5),at(.86,.5)],size*.026);
    mline({m:MAT.ink},[at(.5,.2),at(1.1,.4),at(1.38,.64)],size*.024);
    if(!(crack>0))mline({m:MAT.ink},[[1.4,-.18],[1.22,-.06],[1.3,.04],[1.1,.1]].map(([u,s])=>at(u,s)),size*.03);
    if(crack>0){
      const top=1.12-.14*crack,reach=(top-.44)*crack;
      mline({m:MAT.ink},[[0,-.1],[.26,.05],[.48,-.12],[.74,.03],[1,-.07]].map(([u,s])=>at(top-reach*u,s)),size*.034);
    }
  };
  /* a war banner: a long pole with a pale spearhead, and the cloth, which the game's bake simulates
     the way it does the scarf (sim.banner: the chain of points, and where the cloth meets the pole) */
  const bannerShape=(hand,ang,len,cloth)=>{
    const dir=[Math.sin(ang),Math.cos(ang)],nrm=[dir[1],-dir[0]],at=k=>[hand[0]+dir[0]*len*k,hand[1]+dir[1]*len*k];
    part("wood",{group:"pole",sw:.7});
    cap(at(-.3),at(1),.95,.8);
    part("metal",{group:"butt",sw:.4});
    cap(at(-.3),at(-.37),.9,.3);
    part("shield",{group:"spear",sw:.5,base:2});
    {const t=at(1);pol([[t[0]+nrm[0]*2.3,t[1]+nrm[1]*2.3],[t[0]+dir[0]*9.5,t[1]+dir[1]*9.5],[t[0]-nrm[0]*2.3,t[1]-nrm[1]*2.3],[t[0]-dir[0]*2.4,t[1]-dir[1]*2.4]])}
    if(!cloth)return;
    const pts=cloth.pts,n=pts.length-1,top=cloth.hoist[0],bot=cloth.hoist[1],w0=Math.hypot(top[0]-bot[0],top[1]-bot[1])/2;
    const rib=ribbon(pts,t=>w0*(1-t*.34)*(.8+.2*Math.abs(Math.cos(t*5.2-time/12))),w0*.95);
    /* the edge at the pole runs along the pole itself, whichever way the cloth streams */
    const near=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1]),upIsTop=near(rib.up[0],top)<=near(rib.down[0],top);
    const outline=[upIsTop?top:bot,...rib.up.slice(1),...rib.down.slice(1).reverse(),upIsTop?bot:top];
    part("scarf",{group:"banner",sw:1.8,base:2});
    pol(outline);
    if(!look.bannerGray)mpol({color:look.bannerColor||STRIPE[0]},outline);
    for(let i=1;i<n;i++){
      /* the folds that have turned away from the light */
      const s=Math.sin(time/9-i*1.1);
      if(s<-.3)mpol(-1,[rib.up[i],rib.up[i+1],rib.down[i+1],rib.down[i]]);
      else if(s>.55&&D>=1)mpol(1,[between(rib.up[i],rib.down[i],.1),between(rib.up[i+1],rib.down[i+1],.1),between(rib.up[i+1],rib.down[i+1],.3),between(rib.up[i],rib.down[i],.3)]);
    }
  };
  const heldWeapon=()=>{
    if(P.hold==="sword")swordShape(J.handF,P.w);
    else if(P.hold==="axe")axeShape(J.handF,P.w,M.H*.5*look.tune.weapon*(look.axe===7?1.28:1));
    else if(P.hold==="bell")bellShape(J.handF,P.w,M.H*.3);
    else if(P.hold==="banner")bannerShape(J.handF,P.w,bannerLength(M,look),sim&&sim.banner);
  };

  arm(J.shB,J.elbowB,J.handB,false);
  hand(J.handB,false,J.elbowB);
  if(!P.shield&&!isSable&&!look.noShield)shieldShape([J.elbowB[0]-1.2,J.elbowB[1]+.4],.58);

  if(!isSable&&!real.stick&&!look.noScarf)(SCARF_TAILS[look.scarf]||SCARF_TAILS[0]).forEach(([off,lenK,wK,droop,broken],k)=>scarfTail(off,lenK,scarfWidth*wK,droop,broken,sim&&sim.tails[k]));
  if(!real.wisp){leg(false);leg(true)}

  /* torso */
  if(real.stick){part("ink",{sw:0,line:false});cap(J.hip,J.chest,.7)}
  else if(thin){part("ink",{sw:0,line:false});cap(J.hip,body(TL*.12,0),1.1,1.3)}
  else{
    part(cloth.under,{group:"torso",sw:1.4});
    pol([body(0,-w*.95),body(-TL*.07,0),body(TL*.05,w*.98),body(TL*.45,w*.92),body(TL*.72,w*.76),body(TL*1.1,w*1.1),body(TL*1.14,-w),body(TL*.72,-w*.8),body(TL*.36,-w)]);
    if(D>=1){
      mcap({m:MAT.hilt,set:2},body(TL*.78,-w*1.05),body(TL*.78,w*1.05),.8);
      mcap(-1,body(TL*.86,w*.2),body(TL*1.12,w*.32),.3);
    }
    if(D>=2){
      mcap({m:MAT.boot},body(TL*.04,-w*.72),body(TL*.74,w*.78),.62);
      mell({m:MAT.metal,set:3},body(TL*.78,w*.55),.7);
    }
  }

  if(!real.stick){if(isSable)coat();else cloak(look.cloak)}
  if(shouldered)heldWeapon();

  /* ---------------- head ---------------- */
  const hoodKind=isSable?-1:look.hood,hair=isSable?-1:look.hair;
  const showChin=real.face==="shadow"&&D>=2&&real.heads<5.5&&real.bulk<1.4&&hoodKind!==3;
  const faceKind=isSable&&(real.face==="shadow"||real.face==="cartoon")?"anime":real.face;

  if(real.stick){
    part("ink",{group:"head",sw:0});ell(J.head,rad*.92);
    part("mask",{group:"head",sw:1,line:false});ell(J.head,rad*.7);
  }else{
    /* behind the face */
    if(hoodKind===7){part("hood",{group:"veil",base:1,sw:1.5});pol(HP(path([-.45,-1.3],[-1.5,-.9,-1.55,.3],[-1.9-flare,1.8,-2.2-flare*1.2,2.7],[-1.3,3.0],[-.9,2.4],[-.35,.8])))}
    if(hair===4){
      const s=Math.sin(time/10)*.2;
      part("hair",{group:"tailhair",sw:.8});
      pol(ribbon([H_(-.9,.1),H_(-1.62-flare*.4,.35+s),H_(-2.0-flare*.8,1.0+s-flare*.4),H_(-2.15-flare,1.85+s-flare*.8)],t=>rad*(.34-t*.28)).outline);
      mcap({m:MAT.boot},H_(-1.28,.08),H_(-1.42,.42),rad*.09);
    }
    part("skin",{group:"neck",base:1,sw:.6,line:false});cap(J.chest,H_(.1,.7),rad*.3);

    if(hoodKind===6||isSable){
      part(isSable?"sHair":"hair",{group:"backhair",sw:1.4});
      ell(H_(-.2,-.16),rad*.98,rad*.98,P.lean*.4);
      if(!isSable)pol(HP([[-.9,-.4],[-1.2,.7],[-.8,1.05],[-.35,.4]]));
    }

    /* the face */
    if(faceKind==="shadow"){
      part("face",{group:"head",sw:0,line:false,cast:false});
      pol(HP(SHADED_FACE));
      if(showChin){
        mcap({m:MAT.skin,set:0},H_(.5,.36),H_(1.04,.38),rad*.09);
        part("skin",{group:"head",sw:.6,line:false});
        pol(HP(CHIN));
        mcap(-2,H_(.76,.75),H_(.92,.73),rad*.055);
        mcap(-1,H_(.98,.6),H_(1.08,.53),rad*.05);
        mcap(-1,H_(.32,.54),H_(.68,.42),rad*.1);
      }
    }else if(faceKind==="mask"){
      part("mask",{group:"head",sw:1.2});
      pol(HP(FACES.mask));
      mell({m:MAT.face},H_(...EYE_AT),rad*.27,rad*.36);
      if(D>=1){mline(-2,[H_(.56,-.72),H_(.64,-.44),H_(.54,-.3)],.28);mcap(-1,H_(.7,.52),H_(.68,.86),.26)}
    }else{
      part("skin",{group:"head",sw:1});
      pol(HP(FACES[faceKind]));
      if(faceKind==="real"){
        if(D>=3){mcap({m:MAT.hair,set:0},H_(.44,-.2),H_(.86,-.24),rad*.06);mcap(-2,H_(.66,.66),H_(.9,.64),rad*.05);mcap(-1,H_(.98,.46),H_(1.06,.44),rad*.05)}
        mcap(-1,H_(.2,.35),H_(.52,.72),rad*.07);
      }else if(D>=1){
        mcap(-2,H_(.66,.64),H_(.9,.6),rad*.055);
        mcap({m:MAT.sHair,set:2},H_(.5,-.3),H_(.94,-.2),rad*.065);
        if(D>=2)mcap(-1,H_(.98,.4),H_(1.08,.37),rad*.05);
      }
      if(isSable&&D>=2)mline(-1,[H_(.36,.1),H_(.56,.34),H_(.54,.62)],.26);
    }

    /* hair in front of the face */
    if(isSable){
      part("sHair",{group:"hair",sw:1});
      pol(HP([[.96,-.34],[.74,-.96],[.04,-1.3],[-.62,-1.2],[-1.0,-1.35],[-.98,-.92],[-1.42,-.7],[-1.1,-.42],[-1.46,.02],[-1.08,.06],[-1.2,.6],[-.74,.42],[-.52,.1],[-.2,-.4],[.2,-.62],[.5,-.4],[.62,-.62]]));
      mline(1,[H_(-.7,-.9),H_(-.1,-1.02),H_(.5,-.8)],.32);
    }else{
      part("hair",{group:"hair",sw:.7,base:3});
      pol(HP(hair===2?BANGS:FRINGE));
      if(D>=2){mline(1,[H_(.2,-.72),H_(.66,-.74),H_(.98,-.44)],.3);mline(-1,[H_(.24,-.44),H_(.44,-.04),H_(.28,.52)],.28);mline(-1,[H_(.62,-.66),H_(.78,-.4)],.24)}
      if(hair===5)for(let i=0;i<4;i++){const x=-.75+i*.44;pol(HP([[x,-.78],[x+.02-(i%2)*.14,-1.55-(i%2)*.26],[x+.34,-.9]]))}
    }

    /* the hood itself */
    if(!isSable&&hoodKind!==6){
      const outline=hoodKind===3?HOODS_AT.cowl:hoodKind===1||hoodKind===4?HOODS_AT.pointed:HOODS_AT.round;
      part("hood",{group:"hood",sw:1.8});
      pol(HP(outline));
      if(hoodKind===4)pol(HP([[-.2,-1.34],[.8,-1.16],[1.82,-.56],[1.6,-.4],[.88,-.54],[.2,-.78]]));
      if(hoodKind===5){pol(HP([[-1.15,-.78],[-1.2,-2.05],[-.4,-1.32]]));pol(HP([[-.1,-1.35],[.56,-2.1],[.72,-1.02]]));mcap({m:MAT.face},H_(-.98,-1.1),H_(-1.06,-1.68),rad*.1);mcap({m:MAT.face},H_(.34,-1.34),H_(.5,-1.78),rad*.1)}
      if(D>=1){
        mline(1,HP(hoodKind===3?[[1.1,-.36],[.62,-.6],[.4,-.12],[.38,.4],[.6,.9],[.8,1.1]]:HOOD_TRIM),rad*.075);
        mline(-1,HP([[-.1,-1.24],[-.9,-1.0],[hoodKind===1?-1.86:-1.28,hoodKind===1?-.5:-.4]]),rad*.07);
      }
      if(D>=2)mline(-1,HP([[-.86,.34],[-.66,.8],[-.2,1.1]]),rad*.07);
      if(D>=3)for(let i=0;i<4;i++){const p=HOOD_TRIM[i+1];mell(-2,H_(p[0]-.13,p[1]),.28)}
      if(hoodKind===2){
        const s=Math.sin(time/11)*.14;
        part("hood",{group:"liripipe",base:1,sw:.8});
        pol(ribbon([H_(-.9,-.86),H_(-1.76,-.5),H_(-2.12,.3+s),H_(-2.2+s,1.2)],t=>rad*(.42-t*.34)).outline);
        mell({m:MAT.metal,set:3},H_(-2.2+s,1.32),rad*.17);
      }
    }else if(!isSable){
      part("hood",{group:"hooddown",sw:1.4});
      pol([body(-TL*.16,-w*.4),body(-TL*.22,-w*1.5),body(-TL*.02,-w*2.1),body(TL*.22,-w*1.7),body(TL*.14,-w*.5)]);
      mcap(-1,body(-TL*.1,-w*.7),body(TL*.08,-w*1.7),.4);
    }
    if(hair===1){
      const s=Math.sin(time/13)*.12;
      part("hair",{group:"lock",sw:.5});
      pol(ribbon([H_(.26,-.06),H_(.24,.7),H_(.3,1.5),H_(.46+s,2.3)],t=>rad*(.17-t*.13)).outline);
    }
    if(hair===3){
      for(let i=0;i<5;i++){
        part("hair",{group:"braid"+i,sw:.4});
        ell(H_(.02+(i%2)*.16-i*.02,.9+i*.36),rad*(.22-i*.018),rad*.25,(i%2?-.5:.5)+P.lean);
      }
      part("boot",{group:"tie",sw:.3});ell(H_(0,2.72),rad*.14,rad*.1);
    }

    /* eyes */
    if(isSable){
      part("ink",{group:"head",sw:0,line:false,cast:false});
      ell(H_(...EYE_AT),rad*.1,rad*.15);
      mell({m:MAT.mask,set:4},H_(EYE_AT[0]+.04,EYE_AT[1]-.06),rad*.045);
    }
  }
  eyeZ=b.parts.length;
  if(!isSable){
    const er=rad*.17*look.tune.eye*(rad<5?1.3:1),e=H_(...EYE_AT),at=(x,y)=>T([e[0]+x*er,e[1]+y*er]);
    const add=(kind,shape)=>eyeShapes.push({kind,shape});
    let k0=1;
    if(faceKind==="anime"||faceKind==="cartoon"){add("white",oval(at(0,0),er*1.6,er*2,P.rot));k0=1.1}
    if(faceKind==="real"){add("white",oval(at(0,0),er*1.3,er*.82,P.rot));k0=.72}
    const r=er*k0,type=look.eye,tilt=P.rot+P.lean*.4;
    if(type===1)add("iris",oval(at(0,0),r*.82,r*1.7,tilt));
    else if(type===2)add("iris",oval(at(0,0),r*1.8,r*.6,tilt-.22));
    else if(type===3){add("iris",capsule(at(0,0),T(H_(EYE_AT[0]-.86,EYE_AT[1]-.4)),r*.95,.05));add("iris",oval(at(0,0),r*1.12,r*1.2,tilt))}
    else if(type===4)add("iris",poly([at(0,-2.5),at(.5,-.5),at(2.4,0),at(.5,.5),at(0,2.5),at(-.5,.5),at(-2.4,0),at(-.5,-.5)]));
    else if(type===5)add("iris",poly([at(-1.05,-1.05),at(1.05,-1.05),at(1.05,1.05),at(-1.05,1.05)]));
    else add("iris",oval(at(0,0),r*1.08,r*1.26,tilt));
    add("core",oval(at(.22*k0,-.34*k0),r*.5,r*.5));
  }

  /* scarf wrapped around the neck */
  if(!isSable&&!real.stick){
    const high=look.scarf===6,big=look.scarf===2?1.35:1,lift=high?rad*.45:0;
    part("scarf",{group:"wrap",sw:1});
    pol([body(-TL*.07,-w*1.12*big),body(-TL*.17-lift*.4,-w*.1),body(-TL*.1-lift,w*.98*big),body(TL*.04-lift*.6,w*1.4*big),body(TL*.17,w*1.02),body(TL*.15,w*.1),body(TL*.17,-w*.9*big)]);
    if(D>=1){
      mline(-1,[body(-TL*.03,-w*.86),body(TL*.06,w*.1),body(TL*.02,w*1.2)],.34);
      mline(1,[body(-TL*.1,-w*.7),body(-TL*.08-lift*.5,w*.2),body(-TL*.04-lift*.8,w*.95)],.34);
    }
    if(D>=3)mcap(-1,body(TL*.06,-w*.4),body(TL*.15,w*.5),.24);
  }

  /* front arm and weapon */
  if(!isSable&&!look.noSheath&&P.hold!=="axe"&&P.hold!=="sword"&&P.hold!=="bell"&&P.hold!=="banner"){part("hilt",{group:"sheath",sw:.5});cap(body(TL*.82,w*.5),go(body(TL*.82,w*.5),-.9,M.H*.24),.85)}
  if(!shouldered)heldWeapon();
  arm(J.sh,J.elbowF,J.handF,true);
  if(isSable&&!thin){
    /* the fur falls over the near shoulder */
    const o=J.sh,k1=Math.max(1,w*.9);
    part("sFur",{group:"pauldron",sw:1.2,base:3});
    pol([[-1.5,-.9],[-.5,-1.6],[.7,-1.35],[1.55,-.45],[1.2,.5],[.9,.2],[.55,1.15],[.15,.5],[-.35,1.3],[-.7,.55],[-1.35,1.05],[-1.35,.1]].map(([x,y])=>[o[0]+x*k1,o[1]+y*k1*.82]));
    if(D>=1)for(let i=0;i<3;i++)mcap(i%2?1:-1,[o[0]-k1+i*k1*.8,o[1]-k1*.5],[o[0]-k1*.7+i*k1*.8,o[1]+k1*.2],.3);
  }
  hand(J.handF,true,J.elbowF);
  if(P.shield)shieldShape([J.handB[0]+1,J.handB[1]]);

  const e=H_(...EYE_AT);
  return {parts:b.parts,eyeShapes,eyeZ,M,head:T(J.head),eye:T(e),shield:T(J.handB),stripePts};
}

/* ---------------- companions ---------------- */
function buildCompanion(type,time){
  const bob=Math.sin(time/16)*1.6,still={sq:1,rot:0};
  const b=builder(still,null,p=>p,null),{part,cap,ell,pol,mcap,mell,mpol,mline}=b;
  const eyes=[];
  const c=(x,y)=>[-19+x,-33+y+bob];
  if(type===1){
    part("hair",{group:"sprite",sw:1.6});
    ell(c(0,0),4.3,3.9);
    pol([c(-3.2,-1.8),c(-5,-8),c(-.8,-3.4)]);pol([c(.6,-3.4),c(4.4,-8.4),c(3.6,-1.4)]);
    pol([c(-3.8,1),c(-7.6,1.6+bob*.8),c(-6,3+bob*.5),c(-2.8,3)]);
    pol([c(-2,3.2),c(-1,5),c(0,3.4),c(1.2,5.1),c(2.2,3)]);
    mcap({m:MAT.face},c(-3.9,-6),c(-2.4,-3.4),.5);mcap({m:MAT.face},c(3.2,-6.2),c(2.2,-3.4),.5);
    mell(1,c(-1,1.4),2.2,1.4);
    part("mask",{group:"sprite",sw:0,line:false});ell(c(1.9,-.5),1.45,1.7);
    part("ink",{group:"sprite",sw:0,line:false});ell(c(2.4,-.3),.75,1.05);
    mell({m:MAT.mask,set:4},c(2.7,-.9),.35);
  }else if(type===2){
    part("wood",{group:"brush",sw:.7});cap(c(-5.4,6.4),c(1.8,-1.8),.85,1.15);
    mline(-2,[c(-2.8,3.4),c(-1.4,3.2),c(-1.3,1.6)],.28);
    part("metal",{group:"ferrule",sw:.8});cap(c(1.8,-1.8),c(3.8,-4.2),1.55);mcap(1,c(2,-2.8),c(3,-1.9),.3);
    part("mask",{group:"bristle",sw:1});pol([c(2.6,-5.2),c(4.6,-8.8),c(7.6,-9.4),c(6.6,-6.6),c(5,-3.4)]);
    mcap(-1,c(4,-5),c(6.4,-8.4),.26);mcap({m:MAT.ink},c(6.2,-7.6),c(7.4,-9.2),.5);
  }else if(type===3){
    const f=Math.sin(time/3)*2.8;
    part("sFur",{group:"wingB",base:1,sw:1});pol([c(0,0),c(-5.4,-5-f),c(-1,-7-f),c(1,-2)]);
    part("hair",{group:"mbody",sw:.6});cap(c(-2.6,1.4),c(1.8,-.8),1.25,.9);
    mcap(-1,c(-1.6,.2),c(-1,1.6),.3);mcap(-1,c(-.2,-.5),c(.4,.9),.3);
    part("scarf",{group:"wingF",sw:1});pol([c(.2,0),c(1.6,-6.4-f),c(4.4,-7.4-f),c(7,-4.2-f*.7),c(3.4,-1)]);
    mell({m:MAT.sFur},c(4,-4.6-f*.8),1.1);mell({m:MAT.scarf,set:4},c(4,-4.8-f*.8),.4);
    part("ink",{group:"antenna",sw:0,line:false});cap(c(1.8,-1),c(4.8,-1.8),.28);cap(c(1.8,-1),c(4.2,-3),.28);
  }else if(type===4){
    part("metal",{group:"frame",base:1,sw:.7});
    cap(c(-1.6,-6.2),c(0,-7.8),.4);cap(c(0,-7.8),c(1.6,-6.2),.4);
    pol([c(-3.6,-3.4),c(0,-6.2),c(3.6,-3.4)]);
    pol([c(-3,-3.4),c(3,-3.4),c(3.4,4),c(-3.4,4)]);
    pol([c(-3.9,4),c(3.9,4),c(2.8,5.4),c(-2.8,5.4)]);
    part("glass",{group:"glass",sw:.8,line:false});pol([c(-2,-2.2),c(2,-2.2),c(2.3,2.9),c(-2.3,2.9)]);
    mcap({m:MAT.metal,lv:-1},c(0,-2.4),c(0,3),.28);
    eyes.push({kind:"iris",shape:oval(c(0,.8),1,1.6,0)},{kind:"core",shape:oval(c(0,1.2),.5,.7,0)});
  }else if(type===5){
    const g=(x,y)=>[-19+x,y],tail=Math.sin(time/14)*1.4;
    part("sHair",{group:"cat",sw:1});
    ell(g(0,-3.4),4.2,3);ell(g(3.8,-6.8),2.8,2.6);
    pol([g(1.6,-8),g(1.9,-11.6),g(3.8,-9)]);pol([g(4.2,-9.2),g(6.5,-11.2),g(6.3,-7.2)]);
    pol(ribbon([g(-3.6,-3.8),g(-6,-5.4),g(-6.6+tail,-8.4),g(-5.2+tail,-10.2)],t=>1-t*.45).outline);
    cap(g(-2,-2),g(-2.4,-.5),.85);cap(g(2,-2),g(2.4,-.5),.85);
    mcap(1,g(-2.6,-5.2),g(1,-6),.35);
    eyes.push({kind:"white",shape:oval(g(4.9,-7.1),.8,.95,0)},{kind:"dark",shape:oval(g(5.15,-7),.35,.7,0)});
  }
  return {parts:b.parts,eyeShapes:eyes,eyeZ:b.parts.length};
}
