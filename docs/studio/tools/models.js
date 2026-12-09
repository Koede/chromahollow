/* =================== game-only shape models ===================
   Loaded by bake-lib.js into the same scope as the art guide's renderer, so these figures are
   built with its own tools (builder, ribbon, path, the material ramps) and share its shading.
   They are drawn from outlines and tapering strips, never from plain circles and tubes.

   Poses reuse the rig's pose channels so the same key-frame curves animate them:
     the war beast:  lean = pitch (nose down +), c = crouch, head = head carriage (1 on the ground, -1 thrown back),
                     fa/fe near fore leg, ba/be far fore leg, fl/fk near hind leg, bl/bk far hind leg (upper angle, lower bend),
                     w = tail, rot = tipping over, flare = mane and blanket streaming, y = lift, air = feet off the ground
     the bolt thrower: c = how far the arms are drawn (0..1), w = crank angle, x = recoil, lean = collapse, shield = a bolt is loaded,
                     rot = rocked back on the tail of its sledge, flare = the husk thrown back off its crank (0..1) */
const MODELS={};
{
  const go2=(p,a,len)=>[p[0]+Math.sin(a)*len,p[1]+Math.cos(a)*len];
  const lerp=(a,b,t)=>a+(b-a)*t;
  const RED=STRIPE[0];

  /* ------------------------------------------------------------------ the war beast */
  const BEAST_BASE={x:0,y:0,c:0,lean:0,head:0,fa:.05,fe:-.1,ba:-.08,be:-.1,fl:.3,fk:-.75,bl:.22,bk:-.72,w:.2,rot:0,sq:1,flare:0,alpha:1,air:0,hold:"none",shield:0,ghost:0};
  MODELS.beastPose=p=>Object.assign({},BEAST_BASE,p);
  /* leg angles for a point in the stride: a fore leg and a hind leg swing forward folded and back straight */
  MODELS.beastStride=(phase,reach)=>{
    const a=phase*TAU,k=reach||1;
    return {fore:[.5*k*Math.cos(a),-.1-.8*k*Math.max(0,Math.sin(a))],hind:[.3+.42*k*Math.cos(a),-.75-.55*k*Math.max(0,Math.sin(a))]};
  };
  /* o.red: the old wounds show.  Returns {parts, eyeShapes, eyeZ, eye, horn}. */
  MODELS.beast=function(P,time,o){
    o=o||{};
    const cl=Math.cos(P.lean),sl=Math.sin(P.lean);
    const pitch=p=>[p[0]*cl-p[1]*sl,p[0]*sl+p[1]*cl];
    /* legs hang from the pitched body by their own angles; the lowest hoof finds the ground */
    const F=pitch([16,6]),Hd=pitch([-23,5]),far=[5,-1];
    const fore=(a1,a2,o2)=>{const A=o2?[F[0]+o2[0],F[1]+o2[1]]:F,k=go2(A,a1,13),f=go2(k,a1+a2,15);return [A,k,f]};
    const hind=(a1,a2,o2)=>{const A=o2?[Hd[0]+o2[0],Hd[1]+o2[1]]:Hd,k=go2(A,a1,14),f=go2(k,a1+a2,16);return [A,k,f]};
    const legs=[fore(P.ba,P.be,far),hind(P.bl,P.bk,far),hind(P.fl,P.fk),fore(P.fa,P.fe)];
    const low=Math.max(...legs.map(l=>l[2][1]));
    const lift=(P.air?-35:-(low+1.8))+P.c*5+P.y;
    const cr=Math.cos(P.rot),sr=Math.sin(P.rot),pv=[0,-10];
    const T=p=>{const dx=p[0]+P.x-pv[0],dy=p[1]+lift-pv[1];return [pv[0]+dx*cr-dy*sr,Math.min(.8,pv[1]+dx*sr+dy*cr)]};
    const b=builder({sq:1,rot:0},null,T,null),{part,cap,ell,pol,mcap,mpol}=b;
    const B=pts=>pts.map(pitch);
    const sway=i=>Math.sin(time/9-i*1.3)*(.6+P.flare*1.6);

    /* far legs and far horn first: they sit behind everything */
    const limb=(l,w0,w1,w2)=>{
      const [A,K,Ft]=l;
      pol(ribbon([A,K,Ft],t=>lerp(lerp(w0,w1,Math.min(1,t*2)),w2,Math.max(0,t*2-1))).outline);
      /* a cloven hoof, split at the toe */
      pol([[Ft[0]-2.2,Ft[1]-2.2],[Ft[0]+2.4,Ft[1]-2],[Ft[0]+5,Ft[1]+1.6],[Ft[0]+1.6,Ft[1]+1.8],[Ft[0]+1,Ft[1]+.2],[Ft[0]-2.6,Ft[1]+1.8]]);
    };
    part("ink",{group:"farlegs",sw:.8});
    limb(legs[0],4,2.2,1.6);limb(legs[1],4.6,2.3,1.6);

    /* the head hangs from a heavy neck; `head` carries it from thrown back (-1) to the ground (1) */
    const na=.3+P.head*.78,N=[23,-4],nd=[Math.cos(na),Math.sin(na)],np=[-nd[1],nd[0]];
    const Hp=[N[0]+nd[0]*13,N[1]+nd[1]*13];
    const ha=na*.62+P.head*.22,hx=[Math.cos(ha),Math.sin(ha)],hy=[-hx[1],hx[0]];
    const Hh=(u,v)=>pitch([Hp[0]+hx[0]*u+hy[0]*v,Hp[1]+hx[1]*u+hy[1]*v]);
    const horn=(pts,w)=>pol(ribbon(pts.map(([u,v])=>Hh(u,v)),t=>w*(1-t*.86)+.3).outline);
    horn([[3,-7.5],[9,-14.5],[17,-17.5],[25,-15]],2.2);

    /* tail: a rope of hair with a torn tuft */
    const R=[-31,1],tw=P.w,tail=[R,[R[0]-6,R[1]+2-tw*5+sway(1)*.4],[R[0]-10,R[1]+7-tw*12+sway(2)*.7],[R[0]-12,R[1]+13-tw*17+sway(3)]];
    part("ink",{group:"tail",sw:.8});
    pol(ribbon(B(tail),t=>2.2-t*1.2).outline);
    {const e=tail[3];pol(B([[e[0]-2.6,e[1]-1],[e[0]+1.6,e[1]-2.4],[e[0]+2.2,e[1]+1],[e[0]+.6,e[1]+5.4],[e[0]-.6,e[1]+2.6],[e[0]-2,e[1]+6],[e[0]-2.4,e[1]+2.4],[e[0]-4.2,e[1]+4]]))}

    /* the body: a mass of shoulder sloping down to narrow haunches */
    part("ink",{group:"body",sw:1.2});
    pol(B(path([14,-16],[4,-15,-4,-10],[-14,-7,-22,-4],[-29,-3,-31,2],[-31,8,-25,10],[-17,10,-6,8],[6,7,13,12],[22,13,25,4],[27,-6,22,-12],[19,-17,14,-16])));
    pol(B([[17,-15],[Hp[0]-np[0]*5.5,Hp[1]-np[1]*5.5],[Hp[0]+np[0]*5.2,Hp[1]+np[1]*5.2],[23,9]]));
    /* a matted mane, standing up in spikes that lay back when it runs */
    [[21,-13,5],[17,-16,7],[13,-17,8],[8,-16,6.5],[3,-14.6,7],[-3,-11.6,5.5],[-9,-9.6,5]].forEach(([x,y,h],i)=>{
      const back=1.6+P.flare*4.6+sway(i)*.5;
      pol(B([[x+2.4,y+1.4],[x-back,y-h+P.flare*1.6],[x-2.6,y+1.6]]));
    });
    if(o.red){
      /* every old wound shows again */
      mcap({color:RED},pitch([6,-14]),pitch([5,-5]),1.7);mcap({color:RED},pitch([5,-6]),pitch([6.6,3]),1);
      mcap({color:RED},pitch([-7,-9]),pitch([-8,0]),1.6);mcap({color:RED},pitch([-8,-1]),pitch([-6.6,6]),.9);
      mcap({color:RED},pitch([-17,-5]),pitch([-19,4]),1.5);
      mcap({color:RED},pitch([17,0]),pitch([21,7]),1.3);
    }
    /* the war blanket, long since rags: its hem hangs under the belly and trails when it runs */
    part("ink",{group:"blanket",sw:.8});
    {
      const d=P.flare*5,hem=[[7,9],[5,14.6],[2,10.4],[-1,15.4],[-4,10.6],[-8,15],[-11,10]];
      pol(B([[8,-15],[9,2],...hem.map(([x,y],i)=>[x-d*(.4+i*.12)+sway(i)*.5,y+(i%2?sway(i)*.5:0)]),[-14-d,6],[-13,-7]]));
    }
    /* arrows it has carried for longer than anyone has counted */
    const arrow=(x,y,dx,dy,len)=>{
      const a=pitch([x,y]),e=pitch([x+dx*len,y+dy*len]);
      part("ink",{group:"arrow",sw:0,line:false});cap(a,e,.5,.5);
      part("shield",{group:"fletch",sw:0,line:false});cap(pitch([x+dx*(len-3),y+dy*(len-3)]),e,1,.5);
    };
    arrow(6,-15,-.42,-.9,11);arrow(-7,-9.5,-.2,-1,9);arrow(-17,-6,-.62,-.78,10);

    /* near legs */
    part("ink",{group:"nearlegs",sw:1});
    limb(legs[2],5.4,2.6,1.8);limb(legs[3],4.8,2.5,1.8);

    /* the skull: long, hooked, with rags of beard */
    part("ink",{group:"head",sw:1});
    pol([[-5,-6],[3,-7.5],[12,-5.5],[21,-2],[23,1.5],[20,4.5],[10,6.5],[2,7],[-4,4]].map(([u,v])=>Hh(u,v)));
    pol([[1,6.4],[3.4,10.4],[5.4,6.8],[7.6,11],[9.8,6.6],[12,9.4],[13.6,6.2]].map(([u,v])=>Hh(u,v)));
    pol([[-4,-5],[-9.4,-9.6],[-2,-8]].map(([u,v])=>Hh(u,v)));
    /* a broken chain still hangs from its collar */
    part("shield",{group:"chain",sw:0,line:false});
    for(let i=0;i<4;i++){const s=Math.sin(time/7-i*.9)*(.5+i*.35)+P.head*i*.8;ell(pitch([21+s,7.4+i*2.7]),.85,1.1)}
    /* the face plate, hammered from bone-pale metal, and the near horn */
    part("shield",{group:"plate",sw:.7,base:2});
    pol([[-3,-7.2],[4,-8.7],[13,-6.5],[22,-2.5],[23.6,.7],[18.4,-.5],[14,-2.6],[11.4,-.6],[9.6,-2.8],[6,-.8],[3.6,-2.6],[-1,-2.8]].map(([u,v])=>Hh(u,v)));
    if(o.red)mcap({color:RED},Hh(15,-5.4),Hh(19.6,-2.4),.8);
    horn([[1,-7],[6,-13],[14,-15.6],[22,-12.6]],2.5);
    part("ink",{group:"socket",sw:0,line:false});
    ell(Hh(7.4,-4.6),2,1.7);
    const eye=T(Hh(7.6,-4.6));
    return {parts:b.parts,eyeShapes:[{kind:"iris",shape:oval(eye,1.05,1.05,0)}],eyeZ:b.parts.length,eye,horn:T(Hh(22,-12.6))};
  };

  /* ------------------------------------------------------------------ the bolt thrower */
  const THROWER_BASE=Object.assign({},BEAST_BASE,{c:0,w:0,lean:0,shield:1});
  MODELS.throwerPose=p=>Object.assign({},THROWER_BASE,p);
  /* A siege engine on the wreck of its cart, a husk still slumped at the winch, still winding.
     Faces right. o.dead: the husk is gone and the arms hang. Returns {parts, eyeShapes, eyeZ, eye, muzzle}. */
  MODELS.thrower=function(P,time,o){
    o=o||{};
    const cl=Math.cos(P.lean*.5),sl=Math.sin(P.lean*.5),pv=[-6,-4];
    const stand=p=>{const dx=p[0]+P.x-pv[0],dy=p[1]-pv[1];return [pv[0]+dx*cl-dy*sl,Math.min(.8,pv[1]+dx*sl+dy*cl+P.lean*7)]};
    /* rocked back, the whole engine tips up on the tail of its sledge */
    const cr=Math.cos(P.rot),sr=Math.sin(P.rot),tail=[-27+P.x,-1];
    const T=P.rot?p=>{const q=stand(p),dx=q[0]-tail[0],dy=q[1]-tail[1];return [tail[0]+dx*cr+dy*sr,Math.min(.8,tail[1]-dx*sr+dy*cr)]}:stand;
    const b=builder({sq:1,rot:0},null,T,null),{part,cap,ell,pol,mcap,mpol,mline}=b;
    const draw=clamp(P.c,-.2,1),sag=P.lean*9;

    /* the far wheel, whole; the near one lost half its rim long ago */
    const wheel=(cx,cy,r,broken)=>{
      const rim=[];
      for(let i=0;i<=(broken?9:14);i++){const a=-2.5+i*TAU/14;rim.push([cx+Math.cos(a)*r,cy+Math.sin(a)*r])}
      const inner=rim.map(([x,y])=>[cx+(x-cx)*.74,cy+(y-cy)*.74]).reverse();
      pol(rim.concat(inner));
      for(let i=0;i<(broken?4:7);i++){const a=-2.3+i*TAU/7;cap([cx,cy],[cx+Math.cos(a)*r*.8,cy+Math.sin(a)*r*.8],.7,.6)}
      pol([[cx-2,cy-1.6],[cx+1.6,cy-2],[cx+2.2,cy+1.4],[cx-1.2,cy+2]]);
    };
    part("ink",{group:"farwheel",sw:.6});wheel(12,-9,9,false);
    /* the sledge and its trestle */
    part("wood",{group:"frame",sw:1,base:1});
    pol([[-26,-7],[22,-8.4],[24,-5],[21,-2.6],[-25,-2],[-28,-4.4]]);
    pol([[-10,-6],[-6,-6],[2,-21],[-1.6,-22]]);pol([[14,-7],[18,-7],[9,-23],[5.6,-22]]);
    mcap(-1,[-20,-4.6],[16,-5.6],.5);
    /* the stock the bolt rides on, aimed level */
    part("wood",{group:"stock",sw:1.2});
    pol([[-25,-21.6+sag],[28,-27.4+sag],[29,-24.4+sag],[-24,-18+sag]]);
    mcap(1,[-22,-20.6+sag],[26,-26.2+sag],.4);
    for(const x of [-12,2,15])mcap(-1,[x,-23.4+sag-(x+12)*.11],[x+.8,-19.6+sag-(x+12)*.11],.4);
    /* the bow arms: sprung wood, bent back as the husk winds */
    const head=[17,-25.6+sag],tipU=[9-draw*9,-43+draw*2.4+sag*1.4],tipL=[9-draw*9,-8.4-draw*2.4+sag];
    part("wood",{group:"arms",sw:1});
    pol(ribbon([head,[14-draw*3,-34+sag],tipU],t=>2.4-t*1.5).outline);
    pol(ribbon([head,[14-draw*3,-17+sag],tipL],t=>2.4-t*1.5).outline);
    part("metal",{group:"band",sw:.6});pol([[14.6,-28.8+sag],[19.6,-29.4+sag],[20,-22.4+sag],[15,-22+sag]]);
    /* the string and, when it is loaded, the bolt */
    const nock=[13-draw*21,-25.2+draw*1.6+sag];
    part("mask",{group:"string",sw:0,line:false});
    cap(tipU,nock,.42,.42);cap(tipL,nock,.42,.42);
    if(P.shield){
      part("ink",{group:"bolt",sw:0,line:false});cap(nock,[nock[0]+25,nock[1]-2.6],.6,.6);
      part("shield",{group:"point",sw:0,line:false});
      pol([[nock[0]+24,nock[1]-4.6],[nock[0]+31,nock[1]-3.3],[nock[0]+24.4,nock[1]-1]]);
    }
    /* the winch, and what is left of its crew */
    const W=[-19,-13+sag*.6],ca=P.w,ce=[W[0]+Math.cos(ca)*6,W[1]+Math.sin(ca)*6];
    part("metal",{group:"winch",sw:.8,base:1});
    pol([[W[0]-3.4,W[1]-3],[W[0]+3,W[1]-3.6],[W[0]+3.6,W[1]+3],[W[0]-3,W[1]+3.4]]);
    cap(W,ce,.7,.7);
    /* thrown off the crank, the husk tips back over its seat and the arm that wound is flung up */
    const off=P.flare,oc=Math.cos(off*.5),os=Math.sin(off*.5),seat=[-30,-1];
    const back=off?p=>{const dx=p[0]-seat[0],dy=p[1]-seat[1];return [seat[0]+dx*oc+dy*os-off*2,seat[1]-dx*os+dy*oc]}:p=>p;
    if(!o.dead){
      part("ink",{group:"husk",sw:.8});
      const nod=Math.sin(time/23)*.6;
      pol(path([-36,-1],[-37,-10,-33,-17],[-30,-23,-25,-22],[-21,-21,-22,-15],[-23,-8,-24,-1]).map(back));
      pol(path([-30,-21+nod],[-32,-27+nod,-27,-29.6+nod],[-22,-29+nod,-21.6,-24+nod],[-22,-20+nod,-27,-19.6+nod]).map(back));
      pol([[-33,-25+nod],[-36.6,-31+nod],[-30,-28.4+nod]].map(back));
      const sh=back([-27,-17]),grip=off?[lerp(ce[0],-35,off),lerp(ce[1],-37,off)]:ce,el=[(grip[0]+sh[0])/2-2,(grip[1]+sh[1])/2+1.4];
      cap(sh,el,1.7,1.4);cap(el,grip,1.4,1.1);
    }
    /* the near wheel */
    part("ink",{group:"nearwheel",sw:.8});wheel(-12,-9.4,9.6,true);
    part("wood",{group:"axle",sw:.5});cap([-12,-9.4],[12,-9],1.2,1.2);
    const eye=T(o.dead?[-24.4,-25]:back([-24.4,-25+Math.sin(time/23)*.6]));
    return {parts:b.parts,eyeShapes:o.dead?[]:[{kind:"iris",shape:oval(eye,.95,.95,0)}],eyeZ:b.parts.length,eye,muzzle:T([nock[0]+31,nock[1]-3.3])};
  };
  /* a loosed bolt, flying right */
  MODELS.bolt=function(){
    const b=builder({sq:1,rot:0},null,p=>p,null),{part,cap,pol}=b;
    part("ink",{group:"shaft",sw:0,line:false});cap([-12,-1],[8,-1],.6,.6);
    part("shield",{group:"point",sw:0,line:false});pol([[7,-3.2],[14,-1],[7,1.2]]);
    pol([[-13,-3.4],[-8.6,-1.2],[-13,-1.2]]);pol([[-13,1.4],[-8.6,-.8],[-13,-.8]]);
    return {parts:b.parts,eyeShapes:[],eyeZ:b.parts.length};
  };

  /* ------------------------------------------------------------------ the banner */
  /* The cloth is one chain of segments streaming from the pole, each lagging the one before it and
     turned aside before it can enter the ground: the same motion as Iris's scarf. Replays the last
     moments of the clip, so a frame does not depend on the order frames are drawn in.
     poseFn(time) -> {P, x, y} as for the scarf.  Returns {banner:{pts, hoist:[top,bottom]}} in the
     figure's own space, ready for bannerShape in the rig. */
  const BANNER={segs:10,length:66,hoist:[.98,.6],window:150};
  MODELS.BANNER=BANNER;
  /* the bearer is baked wholly red (bake-red.js): the studio's color tables, for it to repaint with */
  MODELS.colorTables={PALETTES,RAMPS,colorCache};
  MODELS.bannerSim=function(look,poseFn,t){
    const M=metrics(look.real,look.tune),n=BANNER.segs,seg=BANNER.length/n;
    const ang=new Float64Array(n).fill(.4),vel=new Float64Array(n),air=[];
    let last=null,vx=0,vy=0,out=null;
    for(let step=0;step<=BANNER.window;step++){
      const tm=t-BANNER.window+step,st=poseFn(tm),P=st.P,face=P.sq<0?-1:1;
      const J=skeleton(P,M),T=transform(P,M),len=bannerLength(M,look);
      const at=k=>{const q=T(go(J.handF,P.w,len*k));return [q[0]+st.x,q[1]+st.y]};
      const top=at(BANNER.hoist[0]),bot=at(BANNER.hoist[1]),mid=[(top[0]+bot[0])/2,(top[1]+bot[1])/2];
      if(last){vx+=((mid[0]-last[0])-vx)*.5;vy+=((mid[1]-last[1])-vy)*.5}
      last=mid;
      /* the air the cloth feels: a wind from ahead of the bearer, less its own motion */
      const breeze=.5+.22*Math.sin(tm/37)+.1*Math.sin(tm/11.3);
      air.push([-breeze*face-vx*1.25,-vy*1.25]);
      if(air.length>26)air.shift();
      const speed=Math.min(1,Math.hypot(vx,vy)*.6);
      let p=mid;
      const pts=[p];
      for(let i=0;i<n;i++){
        const u=i/(n-1),[ax,ay]=air[Math.max(0,air.length-1-Math.round(i*1.7))];
        /* an angle measured from straight down, turning toward where the air pushes */
        const wave=Math.sin(tm/(5.6-1.8*speed)-i*.74)*(.08+.5*Math.pow(u,1.2))*(1+.4*speed);
        const target=Math.atan2(ax,ay+.5)+wave;
        vel[i]=(vel[i]+Math.atan2(Math.sin(target-ang[i]),Math.cos(target-ang[i]))*.17)*.8;
        ang[i]+=vel[i];
        let q=[p[0]+Math.sin(ang[i])*seg,p[1]+Math.cos(ang[i])*seg];
        const floor=st.y-1.2;
        if(q[1]>floor){
          /* it lies along the ground instead of passing into it */
          const dy=Math.max(-seg,Math.min(seg,floor-p[1])),dx=Math.sqrt(Math.max(0,seg*seg-dy*dy))*(Math.sin(ang[i])<0?-1:1);
          q=[p[0]+dx,p[1]+dy];ang[i]=Math.atan2(dx,dy);vel[i]*=.4;
        }
        pts.push(q);p=q;
      }
      if(step===BANNER.window){
        const cy=-M.H*.5,cos=Math.cos(P.rot),sin=Math.sin(P.rot),sq=(P.sq<0?-1:1)*Math.max(.25,Math.abs(P.sq));
        const back=q=>{const dx=q[0]-st.x,dy=q[1]-st.y-cy;return [(dx*cos+dy*sin)/sq,-dx*sin+dy*cos+cy]};
        out={pts:pts.map(back),hoist:[back(top),back(bot)]};
      }
    }
    return {banner:out};
  };
}
