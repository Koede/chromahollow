/* =================== sprite renderer =================== */
/* Shades the parts list the way a pixel artist would: one clean shadow shape away from the
   light, a rim toward it, front parts casting onto what is behind them, and thin inner lines. */
const SPAN={ox:48,oy:78,w:96,h:86};
const spritePool=new Map();
function spriteBuffers(W,H){
  const key=W+"x"+H;
  if(!spritePool.has(key)){
    const n=W*H;
    spritePool.set(key,{id:new Uint16Array(n),grp:new Uint16Array(n),mm:new Int8Array(n),lv:new Int8Array(n),st:new Int8Array(n),cc:new Uint32Array(n),mat:new Uint8Array(n),col:new Uint32Array(n),src:new Uint32Array(n)});
  }
  return spritePool.get(key);
}
const stripeCache=STRIPE.map(pack);
const WIDE_SHADOWS={3:1.8,5:1.9,6:1.9,9:1.35,11:1.7,12:1.9,13:1.3,15:1.8};
const CLOTH=new Set([MAT.hood,MAT.cloak,MAT.tunic,MAT.pants,MAT.scarf,MAT.sCloak,MAT.sTunic,MAT.wrap]);
const SHINY=new Set([MAT.blade,MAT.metal,MAT.shield]);

function shadowShift(style,band,x,y,occluded,comic){
  let d=0;
  switch(style){
    case 0:return 0;
    case 1:if(band<1)d=comic&&band<.5?-2:-1;break;
    case 2:if(band<.45)d=-2;else if(band<1)d=-1;break;
    case 3:d=-(1-band)*1.5;break;
    case 4:if(band<.45||band<1&&(x+y)&1)d=-1;break;
    case 5:if(1-band>(BAYER[y&3][x&3]+.5)/16)d=-1;break;
    case 6:if(1-band>hash(x,y))d=-1;break;
    case 7:if(band<1)d=y&1?-2:0;break;
    case 8:if(band<1)d=(x+y)%3===0||(x-y+3000)%3===0?-2:0;break;
    case 9:if(band<1)d=-4;break;
    case 10:break;
    case 11:d=-(1-band)*1.4-(band<.3?.5:0);break;
    case 12:{const rank=[[7,3,6],[2,0,1],[5,4,8]][y%3][x%3];if(rank<(1-band)*9)d=-1.4;break}
    case 13:if(band<.45)d=(x+y)&1?-2:-1;else if(band<1)d=-1;break;
    case 14:if(band<1)d=(x+y)&1?-4:-1;break;
    case 15:if((1-band)*1.3>(BAYER[y&3][x&3]+.5)/16)d=-1.4;break;
    case 16:break;
  }
  if(occluded)d=style===16?((x+y)&1?-2:0):Math.min(d,style===11||style===2||style===15?-1.6:-1);
  return d;
}

/* model: {parts,eyeShapes,eyeZ,eye?,M?}  opts: {light,flash,trails,real} */
function renderParts(model,pix,opts){
  const s=pix.s,W=Math.ceil(SPAN.w*s),H=Math.ceil(SPAN.h*s),B=spriteBuffers(W,H);
  const {id,grp,mm,lv,st,cc,mat,col}=B;
  id.fill(0);grp.fill(0);col.fill(0);cc.fill(0);
  const parts=model.parts,groups=new Map(),partGroup=parts.map(p=>{if(!groups.has(p.group))groups.set(p.group,groups.size+1);return groups.get(p.group)});
  let x0=W,x1=-1,y0=H,y1=-1;
  for(let n=0;n<parts.length;n++){
    const part=parts[n],pid=n+1,g=partGroup[n];
    for(const shape of part.shapes)scan(shape,s,SPAN.ox,SPAN.oy,W,H,(p,i,j)=>{
      id[p]=pid;grp[p]=g;mm[p]=-1;lv[p]=0;st[p]=-1;cc[p]=0;
      if(i<x0)x0=i;if(i>x1)x1=i;if(j<y0)y0=j;if(j>y1)y1=j;
    });
    for(const mk of part.marks){
      const color=mk.color?stripeCache[STRIPE.indexOf(mk.color)]:0;
      scan(mk.shape,s,SPAN.ox,SPAN.oy,W,H,p=>{
        if(id[p]!==pid)return;
        if(mk.m!==undefined)mm[p]=mk.m;
        if(mk.set!==undefined){st[p]=mk.set;lv[p]=0}else{st[p]=-1;lv[p]=mk.lv}
        if(color)cc[p]=color;
      });
    }
  }

  const colors=colorsFor(pix.palette,pix.levels),mats=colors.mats,oneBit=pix.levels===2;
  const light=opts.light,real=opts.real||{};
  let lx=light.kx,ly=light.ky;
  if(!lx&&!ly)ly=-1;
  const shadow=pix.shadow,highlight=pix.highlight,widen=(WIDE_SHADOWS[shadow]||1)*(real.comic?1.5:1);
  const rimW=Math.max(1,Math.round(s*.5)),occW=s<1?1:Math.max(1,Math.round(s*1.2));
  const tint=light.tint?pack(light.tint.color):0;
  const stance=STANCES[pix.stance][1],eyeColor=pack(stance);
  const faceLight=pix.glow===10&&model.eye&&model.M;
  const ex=faceLight?(model.eye[0]+SPAN.ox)*s:0,ey=faceLight?(model.eye[1]+SPAN.oy)*s:0,reach=faceLight?model.M.headR*2.1*s:1;
  const widths=parts.map(p=>{
    if(!p.sw)return 0;
    if(s<1)return p.sw>=1.4?1:0;
    return Math.max(1,Math.round(p.sw*s*widen*(s>=4?.8:1)));
  });
  const G=(x,y)=>x<0||y<0||x>=W||y>=H?0:grp[y*W+x];
  const I=(x,y)=>x<0||y<0||x>=W||y>=H?0:id[y*W+x];

  for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){
    const p=y*W+x,pid=id[p];
    if(!pid)continue;
    const part=parts[pid-1],g=grp[p],m=mm[p]>=0?mm[p]:part.m;
    mat[p]=m;
    if(opts.flash){col[p]=colors.bone;continue}
    if(real.silhouette){col[p]=m===MAT.shield||(real.paleBlade&&m===MAT.blade)||cc[p]?(cc[p]||colors.bone):colors.ink;continue}

    const facing=G(x+lx,y+ly),open=facing===0;
    let level;
    if(st[p]>=0)level=st[p];
    else if(m===MAT.face)level=part.base+lv[p];
    else{
      level=part.base+lv[p];
      let band=1;
      const w=widths[pid-1];
      if(w)for(let k=1;k<=w;k++)if(G(x-lx*k,y-ly*k)!==g){band=(k-1)/w;break}
      let occluded=false;
      if(shadow)for(let k=1;k<=occW;k++){
        const o=I(x+lx*k,y+ly*k);
        if(o>pid&&parts[o-1].cast&&partGroup[o-1]!==g){occluded=true;break}
      }
      level+=shadowShift(shadow,band,x,y,occluded,real.comic);

      if(!occluded&&highlight){
        /* distance to the edge that faces the light, within reach */
        const hw=Math.max(1,Math.round(Math.max(1,widths[pid-1])*.75));
        let near=0;
        for(let k=1;k<=hw;k++)if(G(x+lx*k,y+ly*k)!==g){near=1-(k-1)/hw;break}
        let rim=false;
        for(let k=1;k<=rimW;k++)if(!G(x+lx*k,y+ly*k)){rim=true;break}
        switch(highlight){
          case 1:if(near>0&&part.sw)level+=1;break;
          case 2:if(rim)level=SHINY.has(m)?4:m===MAT.face?level:Math.max(level+1,3.6);else if(facing!==g&&part.sw)level+=1;break;
          case 3:{let thick=rim;if(!thick)for(let k=rimW+1;k<=rimW*2+1;k++)if(!G(x+lx*k,y+ly*k)){thick=true;break}if(thick)level=4}break;
          case 4:if(SHINY.has(m)){if(near>.4)level=4;else if(hash(x,y)>.93)level=4}break;
          case 5:level+=near*1.4;break;
          case 6:if(near*1.2>(BAYER[y&3][x&3]+.5)/16)level+=1;break;
          case 7:if(rim)level=4;else if(!G(x-lx,y-ly))level=Math.max(level,2.4);break;
          case 8:if(CLOTH.has(m)&&band===1&&(x+(y>>1))%6===0)level+=1.2;else if(rim)level+=1;break;
          case 9:if(rim)level=4;else if(near>0)level+=1;break;
          case 10:if(!G(x-lx,y-ly))level=4;break;
          case 11:if(rim)level=(x+y)&1?4:level+1;break;
          case 12:{let thick=rim;if(!thick)for(let k=rimW+1;k<=rimW*2+1;k++)if(!G(x+lx*k,y+ly*k)){thick=true;break}if(thick)level=(x+y)&1?4:Math.max(level,3)}break;
          case 13:if(rim)level=4;else if(near>0&&(x+y)&1)level+=1;break;
        }
      }
      if(real.grit){const h=hash(x>>1,y>>1);if(h>.86)level-=1;else if(h<.07)level+=1}
      if(real.paint)level+=(hash((x+y)>>2,(x-y+900)>>3)-.5)*1.3;
    }
    /* a thin line where a part in front overlaps this one */
    for(const [dx,dy] of N4){
      const o=I(x+dx,y+dy);
      if(o>pid&&parts[o-1].line&&partGroup[o-1]!==g){level=0;break}
    }

    level=level<0?0:level>4?4:level;
    const ramp5=mats[m],lo=level|0,frac=level-lo;
    let color=frac>.02?mix(ramp5[lo],ramp5[lo+1],frac):ramp5[lo];
    if(cc[p])color=level<1.5?mix(cc[p],colors.ink,.45):level>=3.5?mix(cc[p],0xffffffff,.35):cc[p];
    if(tint&&level>=1.6&&!cc[p])color=mix(color,tint,level>=3.5?.55:.24);
    if(faceLight){
      const d=Math.hypot(x-ex,y-ey);
      if(d<reach&&!cc[p])color=mix(color,eyeColor,(1-d/reach)*.62);
    }
    if(oneBit&&!cc[p])color=lumaOf(color)+(BAYER[y&3][x&3]/16-.47)*.34>.4?colors.lut[63]:colors.lut[0];
    col[p]=color;
  }

  outlinePass(pix.outline,B,W,H,colors,eyeColor,lx,ly,x0-3,y0-3,x1+3,y1+3,s<1);

  /* eyes are light sources: no shading, no outline */
  if(!opts.flash){
    const black=stance==="#000000";
    for(const eye of model.eyeShapes){
      scan(eye.shape,s,SPAN.ox,SPAN.oy,W,H,p=>{
        if(id[p]>model.eyeZ)return;
        if(eye.kind==="white")col[p]=real.silhouette?colors.ink:colors.bone;
        else if(eye.kind==="dark")col[p]=colors.ink;
        else if(eye.kind==="core")col[p]=black?pack("#8d7bab"):mix(eyeColor,0xffffffff,.62);
        else col[p]=eyeColor;
      });
      if(black&&eye.kind==="iris"&&s>=1){
        /* a black eye still needs to read: give it a pale ring */
        const pale=pack("#cfc6e0"),src=B.src;
        src.set(col);
        scan(eye.shape,s,SPAN.ox,SPAN.oy,W,H,(p,i,j)=>{
          for(const [dx,dy] of N4){const q=(j+dy)*W+i+dx;if(id[q]<=model.eyeZ&&src[q]!==eyeColor)col[q]=pale}
        });
      }
    }
  }
  if(opts.trails)for(const tr of opts.trails)
    scan(tr.shape,s,SPAN.ox,SPAN.oy,W,H,(p,i,j)=>{if((BAYER[j&3][i&3]+.5)/16<tr.dither)col[p]=tr.color});
  /* the working buffers are shared, so hand back a copy */
  return {col:col.slice(),W,H,s};
}

const N4=[[1,0],[-1,0],[0,1],[0,-1]],N8=[...N4,[1,1],[-1,1],[1,-1],[-1,-1]];
function outlinePass(style,B,W,H,colors,eye,lx,ly,x0,y0,x1,y1,small){
  if(!style)return;
  const {col,src,mat,grp}=B,ink=colors.ink,bone=colors.bone,black=0xff000000,skip=1;
  x0=Math.max(0,x0);y0=Math.max(0,y0);x1=Math.min(W-1,x1);y1=Math.min(H-1,y1);
  const get=(x,y)=>x>=0&&y>=0&&x<W&&y<H?src[y*W+x]:0;
  /* paint empty pixels that touch the figure */
  const ring=(color,dirs,test)=>{
    src.set(col);
    for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){
      const i=y*W+x;
      if(src[i])continue;
      for(const [dx,dy] of dirs){
        if(!get(x+dx,y+dy))continue;
        if(!test||test(x,y))col[i]=typeof color==="function"?color((y+dy)*W+x+dx,dx,dy):color;
        break;
      }
    }
  };
  const each=fn=>{src.set(col);for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++)fn(x,y,y*W+x)};
  const partEdge=(x,y)=>{const i=y*W+x,g=grp[i];return (x+1<W&&grp[i+1]&&grp[i+1]!==g)||(y+1<H&&grp[i+W]&&grp[i+W]!==g)};
  switch(style){
    case 1:ring(ink,N4);break;
    case 2:ring(ink,N8);break;
    case 3:ring(ink,N8);ring(ink,N4);break;
    case 4:
      /* a softer line on the lit side; tiny sprites drop it there altogether */
      ring((i,dx,dy)=>-dx*lx-dy*ly>0?(small?0:mix(colors.mats[mat[i]][0],ink,.3)):ink,N4);break;
    case 5:ring(ink,[[-1,0],[0,-1]]);break;
    case 6:each((x,y,i)=>{if(src[i]&&(!get(x-1,y)||!get(x,y-1)))col[i]=bone});break;
    case 7:ring(bone,N4);break;
    case 8:ring(ink,N4);ring(bone,N4);break;
    case 9:each((x,y,i)=>{if(!src[i]&&get(x-2,y-2))col[i]=black});break;
    case 10:each((x,y,i)=>{if(src[i]&&partEdge(x,y))col[i]=ink});break;
    case 11:ring(ink,N4,(x,y)=>(x+y)%3!==0);break;
    case 12:ring(skip,N8);ring(bone,N8,(x,y)=>(x+y)%2===0);for(let i=0;i<col.length;i++)if(col[i]===skip)col[i]=0;break;
    case 13:ring(eye,N4);break;
    case 14:ring(ink,N4);ring(ink,[[0,-1]]);break;
    case 15:each((x,y,i)=>{if(!src[i])return;const open=N4.some(([dx,dy])=>!get(x+dx,y+dy));col[i]=open||partEdge(x,y)?bone:0});break;
  }
}

function renderSprite(P,look,pix,extra){
  /* cloth: the caller passes a simulation run along the timeline; a still pose settles in the wind */
  let cloth=extra.cloth;
  if(cloth===undefined&&!extra.sable)cloth=simulateCloth(look,()=>({P,x:0,y:GROUND}),extra.time||0);
  const body=buildBody(P,look,extra.time,extra.sable,cloth||null);
  const sprite=renderParts(body,pix,{
    light:extra.light||STUDIO_LIGHT(),flash:extra.flash,real:look.real,
    trails:extra.samples?trailShapes(extra.trailType,extra.samples,pack(STANCES[pix.stance][1]),colorsFor(pix.palette,pix.levels)):null
  });
  return Object.assign(sprite,{body});
}

/* place a sprite so that its feet-origin lands on stage point (x,y) */
function blit(fb,sprite,x,y,mirror,alpha){
  const {col,W,H,s}=sprite,d=fb.d,fw=fb.w,fh=fb.h;
  const px=Math.round((x-fb.ox)*s),py=Math.round((y-fb.oy)*s),ox=Math.round(SPAN.ox*s),oy=Math.round(SPAN.oy*s);
  const a=alpha===undefined?1:alpha;
  if(a<=0)return;
  for(let j=0;j<H;j++){
    const dy=py-oy+j;
    if(dy<0||dy>=fh)continue;
    for(let i=0;i<W;i++){
      const c=col[j*W+i];
      if(!c)continue;
      const dx=mirror?px+ox-i-1:px-ox+i;
      if(dx<0||dx>=fw)continue;
      if(a<1&&(BAYER[dy&3][dx&3]+.5)/16>=a)continue;
      d[dy*fw+dx]=c;
    }
  }
}
