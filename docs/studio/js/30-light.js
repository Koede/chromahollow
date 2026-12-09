/* =================== lighting =================== */
const GROUND=80;
const sky=(x,y,i)=>({x,y,i,r:400,sky:1});
const lamp=(x,y,i,r,more)=>Object.assign({x,y,i,r},more);
/* light sources that belong to each backdrop, in stage units */
const SCENE=[
  [sky(170,-40,1.15)],[sky(80,-80,.9)],[lamp(104,32,1.5,95)],[sky(190,-60,.9),lamp(34,52,1.3,34,{flicker:1})],[sky(-30,-30,1)],
  [lamp(80,70,1.4,110)],[lamp(18,34,1,50),lamp(80,32,1,50),lamp(142,34,1,50)],[sky(-60,-20,1.1)],[sky(40,-70,1.1)],[sky(150,-40,1.25)],
  [lamp(80,22,1.8,60,{mark:"lamp"})],[lamp(30,55,1.3,40),lamp(130,52,1.2,40)],[lamp(133,17,1.5,110)],[lamp(114,27,1.4,65)],
  [lamp(22,60,1.5,42,{mark:"lantern",flicker:1})],[sky(90,-80,1.2)],[lamp(74,28,1.6,48,{mark:"lamp",flicker:1})],
  [lamp(80,68,1.9,55,{flicker:1})],[lamp(30,20,1.1,70),lamp(130,20,1.1,70)],[sky(60,-80,1),lamp(116,36,.9,44)]
];
function lightsAt(sel,time){
  let list;
  switch(sel.lights){
    case 1:list=[lamp(138,10,1.6,130,{mark:"moon"})];break;
    case 2:list=[lamp(80+Math.sin(time/38)*64,56,1.9,38,{mark:"lantern"}),sky(0,-90,.25)];break;
    case 3:list=[lamp(24,50,1.5,42,{mark:"torch",flicker:1}),lamp(136,50,1.5,42,{mark:"torch",flicker:1})];break;
    case 4:{const f=time%130,on=f<7||(f>12&&f<17);list=[sky(-40,-70,on?2.1:.3)];list[0].flash=on;break}
    case 5:{const a=(time/240%1)*Math.PI;list=[lamp(80-Math.cos(a)*85,74-Math.sin(a)*66,.8+Math.sin(a)*.8,170,{mark:"moon"})];break}
    case 6:{const a=Math.sin(time/24)*.75;list=[lamp(76+Math.sin(a)*46,-6+Math.cos(a)*34,1.9,55,{mark:"lamp"})];break}
    case 7:list=[lamp(80,76,2,48,{mark:"fire",flicker:1})];break;
    case 8:list=[sky(-50,-30,1.1),lamp(148,42,1.5,60,{mark:"orb"})];break;
    case 9:list=[sky(80,-80,.45),lamp(132,42,2,62,{mark:"orb",color:"#ff4438"})];break;
    case 10:list=[sky(80,-80,.45),lamp(26,42,2,62,{mark:"orb",color:"#3d9bff"})];break;
    case 11:list=[sky(60,-100,1)];break;
    case DRAG_RIG:list=[lamp(state.lightX,state.lightY,1.9,55,{mark:"orb"})];break;
    default:list=SCENE[sel.back];
  }
  return list.map((l,i)=>Object.assign({},l,{i:l.i*state.tune.power*(l.flicker?1+(hash(Math.floor(time/5),i)-.5)*.34:1)}));
}
/* how the lights reach a body centered at cx,cy */
function lightFor(lights,cx,cy,mirror){
  const list=lights.map(l=>{
    let dx=l.x-cx;const dy=l.y-cy,d=Math.hypot(dx,dy)||1;
    if(mirror)dx=-dx;
    return {s:l.i*(l.sky?1:1/(1+(d/l.r)**2)),fx:dx/d,fy:dy/d,color:l.color};
  }).sort((a,b)=>b.s-a.s).slice(0,3);
  const key=list[0]||{fx:0,fy:-1};
  const tint=list.find(l=>l.color&&l.s>.25);
  return {list,kx:Math.abs(key.fx)>.38?Math.sign(key.fx):0,ky:Math.abs(key.fy)>.38?Math.sign(key.fy):0,tint};
}
const STUDIO_LIGHT=()=>lightFor([sky(90,-120,1.15)],0,-22);

/* ---- light falling on the scenery ---- */
const lightAmounts=new Map();
function lightPass(fb,lights,darkness,colors,dots){
  const n=fb.w*fb.h,s=fb.s;
  if(!lightAmounts.has(n))lightAmounts.set(n,{a:new Float32Array(n),t:new Uint32Array(n)});
  const {a,t}=lightAmounts.get(n);
  a.fill(0);t.fill(0);
  const warm=colors.t("#cfc6c0");
  let flash=0;
  for(const l of lights){
    if(l.sky){if(l.flash)flash=.4;continue}
    const R=l.r*.9,color=l.color?pack(l.color):0,strength=Math.min(1.4,l.i*.52);
    const i0=Math.max(0,Math.floor((l.x-R-fb.ox)*s)),i1=Math.min(fb.w-1,Math.ceil((l.x+R-fb.ox)*s));
    const j0=Math.max(0,Math.floor((l.y-R-fb.oy)*s)),j1=Math.min(fb.h-1,Math.ceil((l.y+R-fb.oy)*s));
    for(let j=j0;j<=j1;j++){
      const dy=fb.oy+(j+.5)/s-l.y;
      for(let i=i0;i<=i1;i++){
        const dx=fb.ox+(i+.5)/s-l.x,d=Math.sqrt(dx*dx+dy*dy);
        if(d>=R)continue;
        const f=(1-d/R)*(1-d/R)*strength,p=j*fb.w+i;
        a[p]+=f;
        if(color&&f>.05)t[p]=color;
      }
    }
  }
  const d=fb.d,night=pack("#07060d"),dim=darkness*.72;
  for(let j=0;j<fb.h;j++)for(let i=0;i<fb.w;i++){
    const p=j*fb.w+i;
    let c=d[p];
    if(dim>0)c=mix(c,night,dim);
    const v=a[p]+flash;
    if(dots){
      /* light falls as a dot screen: denser near the source, never a smooth band */
      if(v>.03&&(BAYER[j&3][i&3]+.5)/16<Math.min(.9,v*.8))c=screen(c,t[p]||warm,t[p]?.62:.48);
    }else if(v>.03){
      /* stepped, with dithered edges between the steps */
      const steps=v*6,lo=steps|0,level=(lo+(steps-lo>(BAYER[j&3][i&3]+.5)/16?1:0))/6;
      if(level>0)c=screen(c,t[p]||warm,Math.min(.62,level*.5)*(t[p]?1.25:1));
    }
    d[p]=c;
  }
}

/* light as a dot pattern: full-strength dots that thin out with distance (checker: a hard 50% halo) */
function ditherGlow(fb,x,y,radius,color,alpha,checker){
  const s=fb.s,black=(color&0xffffff)===0;
  const i0=Math.max(0,Math.floor((x-radius-fb.ox)*s)),i1=Math.min(fb.w-1,Math.ceil((x+radius-fb.ox)*s));
  const j0=Math.max(0,Math.floor((y-radius-fb.oy)*s)),j1=Math.min(fb.h-1,Math.ceil((y+radius-fb.oy)*s));
  const k=Math.min(1,alpha*1.5);
  for(let j=j0;j<=j1;j++){
    const dy=fb.oy+(j+.5)/s-y;
    for(let i=i0;i<=i1;i++){
      const dx=fb.ox+(i+.5)/s-x,d=Math.sqrt(dx*dx+dy*dy);
      if(d>=radius)continue;
      const on=checker?((i+j)&1)===0||d<radius*.3:(BAYER[j&3][i&3]+.5)/16<(1-d/radius)*Math.min(1,alpha*1.8);
      if(!on)continue;
      const p=j*fb.w+i;
      fb.d[p]=black?mix(fb.d[p],color,k):screen(fb.d[p],color,checker?.55*k+.2:k*.8);
    }
  }
}
const DITHER_GLOWS=new Set([12,13,14,15]);
const GLOW=(...a)=>glow(...a);
/* how a light source in the scene blooms, for each glow style */
function lampBloom(fb,style,x,y,color,i){
  if(style===12||style===15)ditherGlow(fb,x,y,14,color,clamp(i*.3,0,.7));
  else if(style===13)ditherGlow(fb,x,y,23,color,clamp(i*.35,0,.75));
  else if(style===14)ditherGlow(fb,x,y,13,color,clamp(i*.3,0,.7),true);
  else glow(fb,x,y,style===11||style===9?23:11,color,clamp(i*(style===11?.3:.14),0,.62));
}

/* soft light around something bright (or a hole of dark, for black) */
function glow(fb,x,y,radius,color,alpha){
  const s=fb.s,black=(color&0xffffff)===0;
  const i0=Math.max(0,Math.floor((x-radius-fb.ox)*s)),i1=Math.min(fb.w-1,Math.ceil((x+radius-fb.ox)*s));
  const j0=Math.max(0,Math.floor((y-radius-fb.oy)*s)),j1=Math.min(fb.h-1,Math.ceil((y+radius-fb.oy)*s));
  for(let j=j0;j<=j1;j++){
    const dy=fb.oy+(j+.5)/s-y;
    for(let i=i0;i<=i1;i++){
      const dx=fb.ox+(i+.5)/s-x,d=Math.sqrt(dx*dx+dy*dy);
      if(d>=radius)continue;
      const f=(1-d/radius)*(1-d/radius)*alpha,steps=f*7,lo=steps|0;
      const level=(lo+(steps-lo>(BAYER[j&3][i&3]+.5)/16?1:0))/7;
      if(!level)continue;
      const p=j*fb.w+i;
      fb.d[p]=black?mix(fb.d[p],color,Math.min(1,level)):screen(fb.d[p],color,Math.min(1,level));
    }
  }
}

/* the visible shape of each kind of light source */
function lampObjects(fb,lights,time,colors){
  const t=colors.t,iron=t("#0e0b15"),edge=t("#3b3350"),hot=t("#fff6e2"),warm=t("#e8dcc4"),amber=t("#bfae98");
  for(const l of lights){
    if(!l.mark)continue;
    const x=l.x,y=l.y,glass=l.color?pack(l.color):warm,core=l.color?mix(pack(l.color),0xffffffff,.6):hot;
    const P=pts=>poly(pts.map(([a,b])=>[x+a,y+b]));
    if(l.mark==="moon"){
      fill(fb,oval([x,y],5.6),t("#e9e2d4"));
      fill(fb,oval([x-1.8,y-1.2],1.5),t("#d3cabd"));fill(fb,oval([x+1.6,y+2],1),t("#d3cabd"));fill(fb,oval([x+.6,y-2.6],.7),t("#d3cabd"));
    }
    if(l.mark==="orb"){
      fill(fb,oval([x,y],2.6),glass);fill(fb,oval([x-.5,y-.5],1.3),core);
    }
    if(l.mark==="lamp"){
      for(let cy=y-5;cy>-6;cy-=2.2){fill(fb,oval([x,cy],.75,1.2),iron);fill(fb,oval([x,cy],.25,.55),edge)}
      fill(fb,P([[-4.4,-1.2],[-2,-4.6],[2,-4.6],[4.4,-1.2]]),iron);
      fill(fb,P([[-2.6,-1.2],[2.6,-1.2],[1.8,2],[-1.8,2]]),glass);
      fill(fb,P([[-1,-.8],[1,-.8],[.6,1.4],[-.6,1.4]]),core);
      stroke(fb,x-4.4,y-1.4,x-2,y-4.6,edge);
    }
    if(l.mark==="lantern"){
      fill(fb,rect(x-.35,y-7,.7,2.4),iron);
      fill(fb,P([[-3.2,-3.2],[0,-5.4],[3.2,-3.2]]),iron);
      fill(fb,P([[-2.6,-3.2],[2.6,-3.2],[3,3],[-3,3]]),iron);
      fill(fb,P([[-1.8,-2.4],[1.8,-2.4],[2.1,2.2],[-2.1,2.2]]),glass);
      fill(fb,oval([x,y+.4],.9,1.5+Math.sin(time/5)*.2),core);
      fill(fb,rect(x-.3,y-2.4,.6,4.6),iron);
      fill(fb,P([[-3.4,3],[3.4,3],[2.4,4.4],[-2.4,4.4]]),iron);
    }
    const flame=(fx,fy,size,phase)=>{
      const sway=Math.sin(time/4+phase)*size*.35,high=size*(1.9+Math.sin(time/3+phase*2)*.35);
      fill(fb,poly(path([fx-size,fy],[fx-size*1.1,fy-size*1.2,fx+sway,fy-high],[fx+size*1.1,fy-size*1.2,fx+size,fy],[fx,fy+size*.8,fx-size,fy])),l.color?glass:amber);
      fill(fb,poly(path([fx-size*.5,fy],[fx-size*.6,fy-size*.8,fx+sway*.5,fy-high*.62],[fx+size*.6,fy-size*.8,fx+size*.5,fy],[fx,fy+size*.5,fx-size*.5,fy])),core);
    };
    if(l.mark==="torch"){
      fill(fb,rect(x-.8,y+1,1.6,GROUND-y-1),iron);
      stroke(fb,x-.8,y+2,x-.8,GROUND,edge);
      fill(fb,P([[-2.4,.2],[2.4,.2],[1.4,3.4],[-1.4,3.4]]),iron);
      flame(x,y,2,x);
    }
    if(l.mark==="fire"){
      fill(fb,capsule([x-6,GROUND+.6],[x+5,GROUND-1],1),iron);
      fill(fb,capsule([x-5,GROUND-1],[x+6,GROUND+.6],1),t("#2a1f24"));
      flame(x-2.6,GROUND-2.4,1.8,1);flame(x+2.8,GROUND-2.2,1.6,3);flame(x+.2,GROUND-3,2.8,0);
      for(let i=0;i<6;i++){const k=((time/26+i*.37)%1);dot(fb,x+Math.sin(i*5+time/9)*4,GROUND-6-k*16,k<.5?core:glass)}
    }
  }
}

/* ---- the shadow a figure throws ---- */
function castShadow(fb,style,sprite,x,lift,lights,mirror,time){
  if(!style)return;
  const s=fb.s,dark=pack("#08060f"),d=fb.d;
  if(style===1||style===4){
    const rx=Math.max(4,12.5+lift*.26),alpha=clamp(.6+lift/60,.18,.6);
    fbScan(fb,oval([x,GROUND+1.6],rx,2.3),(p,i,j)=>{
      if(style===4){if((i+j)&1)d[p]=mix(d[p],dark,Math.min(1,alpha*1.35))}
      else d[p]=mix(d[p],dark,alpha);
    });
    return;
  }
  const ranked=lights.map(l=>({l,s:l.i*(l.sky?1:1/(1+(Math.hypot(l.x-x,l.y-(GROUND-22))/l.r)**2))})).sort((a,b)=>b.s-a.s);
  if(!ranked.length)return;
  const lean=l=>clamp(-(x-l.x)/Math.max(12,GROUND-l.y),-2.4,2.4);
  const {col,W,H}=sprite;
  /* for every pixel in the box, look up which part of the figure lands on it */
  const project=(box,source,paint)=>{
    const i0=Math.max(0,Math.floor((box[0]-fb.ox)*s)),i1=Math.min(fb.w-1,Math.ceil((box[2]-fb.ox)*s));
    const j0=Math.max(0,Math.floor((box[1]-fb.oy)*s)),j1=Math.min(fb.h-1,Math.ceil((box[3]-fb.oy)*s));
    for(let j=j0;j<=j1;j++){
      const Y=fb.oy+(j+.5)/s;
      for(let i=i0;i<=i1;i++){
        const [u,v]=source(fb.ox+(i+.5)/s,Y);
        const si=Math.floor(((mirror?-u:u)+SPAN.ox)*s),sj=Math.floor((v+SPAN.oy)*s);
        if(si<0||sj<0||si>=W||sj>=H)continue;
        const c=col[sj*W+si];
        if(c){const p=j*fb.w+i;paint(p,c,i,j)}
      }
    }
  };
  const darken=alpha=>p=>{d[p]=mix(d[p],dark,alpha)};
  /* dither: 0 smooth, 1 checkerboard, 2 Bayer dots thinning with distance, 3 sparse dot screen */
  const dots=(dither,i,j,far)=>{
    if(dither===1)return ((i+j)&1)===0;
    if(dither===2)return (BAYER[j&3][i&3]+.5)/16<1-clamp(far)*.85;
    if(dither===3)return (i&1)===0&&(j&1)===0;
    return true;
  };
  /* strongest at the feet, thinning to a dither further out */
  const floor=(slant,squash,alpha,hard,dither)=>{
    const reach=46+Math.abs(slant)*60,deep=60*squash;
    project([x-reach,GROUND,x+reach,GROUND+deep],(X,Y)=>{const v=-(Y-GROUND)/squash;return [X-x-slant*v,v-lift]},
      (p,c,i,j)=>{
        const far=(fb.oy+(j+.5)/s-GROUND)/(deep*.7);
        if(dither){if(dots(dither,i,j,far))d[p]=mix(d[p],dark,Math.min(.95,alpha*1.6));return}
        if(!hard&&far>.55&&(i+j)&1)return;
        d[p]=mix(d[p],dark,hard?alpha:alpha*(1-clamp(far)*.4));
      });
  };
  if(style===2)floor(lean(ranked[0].l)*1.15,.17,.44);
  if(style===3)floor(lean(ranked[0].l)*1.6,.25,.72,true);
  if(style===5)for(const {l,s:strength} of ranked.slice(0,3))floor(lean(l),.2,clamp(strength*.28,.08,.4));
  if(style===8)floor(lean(ranked[0].l)*1.15,.17,.5,false,1);
  if(style===9)floor(lean(ranked[0].l)*1.6,.25,.6,true,1);
  if(style===10)floor(lean(ranked[0].l)*1.3,.22,.6,false,2);
  if(style===11)for(const {l,s:strength} of ranked.slice(0,3))floor(lean(l),.2,clamp(strength*.4,.12,.55),false,1);
  if(style===13)floor(lean(ranked[0].l)*1.3,.2,.6,false,3);
  if(style===12){
    const top=ranked[0].l,tx=x+clamp((x-top.x)*.3,-18,18),ty=GROUND+clamp((GROUND-22-top.y)*.14,-9,0);
    project([tx-56,ty-92,tx+56,GROUND],(X,Y)=>[(X-tx)/1.14,(Y-ty)/1.14-lift],(p,c,i,j)=>{if(((i+j)&1)===0)d[p]=mix(d[p],dark,.6)});
  }
  if(style===6)project([x-46,GROUND+1,x+46,GROUND+30],(X,Y)=>[X-x+Math.sin(Y*1.9+time/7)*.8,-(Y-GROUND-1)/.5-lift],(p,c,i,j)=>{if(j%3)d[p]=mix(d[p],c,.34)});
  if(style===7){
    const top=ranked[0].l,tx=x+clamp((x-top.x)*.3,-18,18),ty=GROUND+clamp((GROUND-22-top.y)*.14,-9,0);
    project([tx-56,ty-92,tx+56,GROUND],(X,Y)=>[(X-tx)/1.14,(Y-ty)/1.14-lift],darken(.36));
  }
}

/* info: eye, shield, stripes in stage units, weapon as [from,to], trail as earlier eye spots */
function drawGlows(fb,style,info,color,time,stripes){
  if(!style||style===11||style===14)return;
  /* dotted styles: the same light, drawn as dot patterns */
  const dotted=style===12||style===13||style===15;
  const glow=dotted?(fb,x,y,r,c,a)=>ditherGlow(fb,x,y,r,c,a):GLOW;
  if(style===12||style===15)style=2;
  if(style===13)style=9;
  const [x,y]=info.eye,c=pack(color),white=pack("#fff3dc");
  if(style===1){for(const [dx,dy] of N4)dot(fb,x+dx*2.2,y+dy*2.2,mix(c,0xffffffff,.25));return}
  if(style===3){
    const R=8;
    fbScan(fb,oval([x,y],R),(p,i,j)=>{
      const dx=fb.ox+(i+.5)/fb.s-x,dy=fb.oy+(j+.5)/fb.s-y,d=Math.hypot(dx,dy);
      if(d>2&&(BAYER[j&3][i&3]+.5)/16<.62*(1-d/R))fb.d[p]=c;
    });
    return;
  }
  if(style===4)for(let i=info.trail.length-1;i>=0;i--)glow(fb,info.trail[i][0],info.trail[i][1],3-i*.34,c,.75-i*.12);
  glow(fb,x,y,style===5?4+Math.sin(time/9)*1.8:style===9?8:style===10?3.4:5,c,style===9?.8:.62);
  if((style===6||style===9)&&info.shield)glow(fb,info.shield[0],info.shield[1],info.parry?13:8,white,info.parry?.8:.4);
  if((style===7||style===9)&&info.weapon){
    const [a,b]=info.weapon;
    for(let i=0;i<=6;i++)glow(fb,a[0]+(b[0]-a[0])*i/6,a[1]+(b[1]-a[1])*i/6,4,white,.24);
  }
  if(style===8||style===9)for(const p of info.stripes)if(!stripes||p.band<stripes)glow(fb,p.at[0],p.at[1],5,pack(stripes?STRIPE[p.band]:"#bbb4c4"),stripes?.6:.3);
}
