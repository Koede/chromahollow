/* =================== hand-drawn art =================== */
/* Every drawing is typed out pixel by pixel in docs/studio/art. A drawing is rows of
   characters plus a legend. "." is empty. Legend values are either "material.level"
   (characters, so palettes and lighting still apply) or "#rrggbb" (scenery and effects). */
const ART={};
const SPECIAL={eye:40,core:41,stripe1:42,stripe2:43,stripe3:44,stripe4:45,flash:46};
const MASTER=2;   /* pixels per stage unit that every drawing is made at */

function art(name,def){
  const rows=def.rows,h=rows.length,w=rows.reduce((a,r)=>Math.max(a,r.length),0);
  const colored=Object.values(def.legend).some(v=>v[0]==="#"||v==="eye*");
  const cells=colored?new Uint32Array(w*h):new Int16Array(w*h);
  for(let y=0;y<h;y++)for(let x=0;x<rows[y].length;x++){
    const ch=rows[y][x];
    if(ch==="."||ch===" ")continue;
    const v=def.legend[ch];
    if(!v)throw new Error(name+": row "+y+" column "+x+": '"+ch+"' is not in the legend");
    if(colored){
      if(v==="eye*")cells[y*w+x]=1;               /* the stance color, filled in when drawn */
      else{if(!/^#[0-9a-f]{6}$/i.test(v))throw new Error(name+": '"+ch+"' needs a #rrggbb color");cells[y*w+x]=pack(v)}
    }else{
      const [m,l]=v.split("."),mat=m in SPECIAL?SPECIAL[m]:MAT[m];
      if(mat===undefined)throw new Error(name+": unknown material '"+m+"'");
      const level=l===undefined?2:Number(l);
      if(!(level>=0&&level<=4))throw new Error(name+": level must be 0-4 in '"+v+"'");
      cells[y*w+x]=mat*8+level+1;
    }
  }
  ART[name]={name,w,h,cells,colored,pivot:def.pivot||[Math.floor(w/2),Math.floor(h/2)],eye:def.eye,points:def.points||{},big:null,doubled:null,def};
  return ART[name];
}

/* pixel-art aware upscaling: keeps diagonals clean when a drawing is rotated or enlarged */
function scale3x(src,w,h){
  const out=new src.constructor(w*3*h*3),W=w*3;
  const at=(x,y)=>x<0||y<0||x>=w||y>=h?0:src[y*w+x];
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const A=at(x-1,y-1),B=at(x,y-1),C_=at(x+1,y-1),D=at(x-1,y),E=at(x,y),F=at(x+1,y),G=at(x-1,y+1),H=at(x,y+1),I=at(x+1,y+1);
    let e=[E,E,E,E,E,E,E,E,E];
    if(B!==H&&D!==F){
      e[0]=D===B?D:E;
      e[1]=(D===B&&E!==C_)||(B===F&&E!==A)?B:E;
      e[2]=B===F?F:E;
      e[3]=(D===B&&E!==G)||(D===H&&E!==A)?D:E;
      e[5]=(B===F&&E!==I)||(H===F&&E!==C_)?F:E;
      e[6]=D===H?D:E;
      e[7]=(D===H&&E!==I)||(H===F&&E!==G)?H:E;
      e[8]=H===F?F:E;
    }
    for(let k=0;k<9;k++)out[(y*3+((k/3)|0))*W+x*3+k%3]=e[k];
  }
  return out;
}
function scale2x(src,w,h){
  const out=new src.constructor(w*2*h*2),W=w*2;
  const at=(x,y)=>x<0||y<0||x>=w||y>=h?0:src[y*w+x];
  for(let y=0;y<h;y++)for(let x=0;x<w;x++){
    const B=at(x,y-1),D=at(x-1,y),E=at(x,y),F=at(x+1,y),H=at(x,y+1);
    const split=B!==H&&D!==F,p=y*2*W+x*2;
    out[p]=split&&D===B?D:E;
    out[p+1]=split&&B===F?F:E;
    out[p+W]=split&&D===H?D:E;
    out[p+W+1]=split&&H===F?F:E;
  }
  return out;
}
const bigOf=a=>a.big||(a.big=scale3x(a.cells,a.w,a.h));

/* Resize a symbol or color buffer from the master grid to s pixels per unit. */
function resample(src,w,h,s,Out){
  if(s===MASTER)return {data:src,w,h};
  if(s===MASTER*2)return {data:scale2x(src,w,h),w:w*2,h:h*2};
  const f=MASTER/s,W=Math.ceil(w/f-1e-6),H=Math.ceil(h/f-1e-6),out=new (Out||src.constructor)(W*H);
  const n=Math.max(2,Math.ceil(f)),seen=new Map();
  for(let j=0;j<H;j++)for(let i=0;i<W;i++){
    seen.clear();
    let best=0,bestN=0,empty=0;
    for(let b=0;b<n;b++)for(let a=0;a<n;a++){
      const x=Math.min(w-1,Math.floor((i+(a+.5)/n)*f)),y=Math.min(h-1,Math.floor((j+(b+.5)/n)*f));
      const v=src[y*w+x];
      if(!v){empty++;continue}
      const c=(seen.get(v)||0)+(a===(n>>1)&&b===(n>>1)?1.5:1);
      seen.set(v,c);
      if(c>bestN){bestN=c;best=v}
    }
    out[j*W+i]=empty>n*n*.55?0:best;
  }
  return {data:out,w:W,h:H};
}

/* paste a colored drawing so that its pivot lands on stage point (x,y) of a framebuffer */
function stamp(fb,name,x,y,opts){
  const a=ART[name];
  if(!a)return false;
  const o=opts||{},s=fb.s,k=o.scale||1,sc=s/MASTER*k,big=bigOf(a);
  const px=Math.round((x-fb.ox)*s),py=Math.round((y-fb.oy)*s);
  const ang=o.angle||0,cos=Math.cos(ang),sin=Math.sin(ang),flip=o.flip?-1:1;
  const corners=[[0,0],[a.w,0],[0,a.h],[a.w,a.h]].map(([cx,cy])=>{
    const lx=(cx-a.pivot[0])*sc*flip,ly=(cy-a.pivot[1])*sc;
    return [px+lx*cos-ly*sin,py+lx*sin+ly*cos];
  });
  const i0=Math.max(0,Math.floor(Math.min(...corners.map(c=>c[0])))),i1=Math.min(fb.w-1,Math.ceil(Math.max(...corners.map(c=>c[0]))));
  const j0=Math.max(0,Math.floor(Math.min(...corners.map(c=>c[1])))),j1=Math.min(fb.h-1,Math.ceil(Math.max(...corners.map(c=>c[1]))));
  const alpha=o.alpha===undefined?1:o.alpha;
  for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){
    const dx=i+.5-px,dy=j+.5-py;
    const lx=(dx*cos+dy*sin)/sc*flip+a.pivot[0],ly=(-dx*sin+dy*cos)/sc+a.pivot[1];
    if(lx<0||ly<0||lx>=a.w||ly>=a.h)continue;
    let c=big[((ly*3)|0)*a.w*3+((lx*3)|0)];
    if(!c)continue;
    if(c===1)c=o.eye||0xffffffff;
    else if(o.map)c=o.map(c);
    if(alpha<1&&(BAYER[j&3][i&3]+.5)/16>=alpha)continue;
    fb.d[j*fb.w+i]=c;
  }
  return true;
}
