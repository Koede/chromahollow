/* =================== pixel rasterizer =================== */
/* One crisp rasterizer for characters, scenery and effects, so nothing is ever anti-aliased.
   Shapes: {t:0,a,b,ra,rb} tapered capsule, {t:1,c,rx,ry,ang} ellipse, {t:2,pts} polygon. */
const capsule=(a,b,ra,rb)=>({t:0,a,b,ra,rb:rb===undefined?ra:rb});
const oval=(c,rx,ry,ang)=>({t:1,c,rx,ry:ry===undefined?rx:ry,ang:ang||0});
const poly=pts=>({t:2,pts});

/* pixel (i,j) covers shape-space point ((i+.5)/s-offX,(j+.5)/s-offY) */
function scan(shape,s,offX,offY,W,H,visit){
  let x0,x1,y0,y1;
  const thin=.52/s;
  if(shape.t===0){
    const ra=Math.max(shape.ra,thin),rb=Math.max(shape.rb,thin*.8),r=Math.max(ra,rb),a=shape.a,b=shape.b;
    x0=Math.min(a[0],b[0])-r;x1=Math.max(a[0],b[0])+r;y0=Math.min(a[1],b[1])-r;y1=Math.max(a[1],b[1])+r;
    const i0=Math.max(0,Math.floor((x0+offX)*s)),i1=Math.min(W-1,Math.ceil((x1+offX)*s));
    const j0=Math.max(0,Math.floor((y0+offY)*s)),j1=Math.min(H-1,Math.ceil((y1+offY)*s));
    const dx=b[0]-a[0],dy=b[1]-a[1],l=dx*dx+dy*dy;
    for(let j=j0;j<=j1;j++){
      const y=(j+.5)/s-offY;
      for(let i=i0;i<=i1;i++){
        const x=(i+.5)/s-offX;
        let t=l?((x-a[0])*dx+(y-a[1])*dy)/l:0;
        t=t<0?0:t>1?1:t;
        const px=x-a[0]-t*dx,py=y-a[1]-t*dy,rr=ra+(rb-ra)*t;
        if(px*px+py*py<=rr*rr)visit(j*W+i,i,j);
      }
    }
  }else if(shape.t===1){
    const rx=Math.max(shape.rx,thin),ry=Math.max(shape.ry,thin),r=Math.max(rx,ry),c=shape.c;
    const cos=Math.cos(shape.ang),sin=Math.sin(shape.ang);
    const i0=Math.max(0,Math.floor((c[0]-r+offX)*s)),i1=Math.min(W-1,Math.ceil((c[0]+r+offX)*s));
    const j0=Math.max(0,Math.floor((c[1]-r+offY)*s)),j1=Math.min(H-1,Math.ceil((c[1]+r+offY)*s));
    for(let j=j0;j<=j1;j++){
      const dy=(j+.5)/s-offY-c[1];
      for(let i=i0;i<=i1;i++){
        const dx=(i+.5)/s-offX-c[0];
        const lx=(dx*cos+dy*sin)/rx,ly=(-dx*sin+dy*cos)/ry;
        if(lx*lx+ly*ly<=1)visit(j*W+i,i,j);
      }
    }
  }else{
    /* scanline fill, even-odd */
    const p=shape.pts,n=p.length;
    y0=1e9;y1=-1e9;
    for(let k=0;k<n;k++){if(p[k][1]<y0)y0=p[k][1];if(p[k][1]>y1)y1=p[k][1]}
    const j0=Math.max(0,Math.floor((y0+offY)*s)),j1=Math.min(H-1,Math.ceil((y1+offY)*s));
    const xs=[];
    for(let j=j0;j<=j1;j++){
      const y=(j+.5)/s-offY;
      xs.length=0;
      for(let a=0,b=n-1;a<n;b=a++)
        if((p[a][1]>y)!==(p[b][1]>y))xs.push((p[b][0]-p[a][0])*(y-p[a][1])/(p[b][1]-p[a][1])+p[a][0]);
      xs.sort((u,v)=>u-v);
      for(let k=0;k+1<xs.length;k+=2){
        const i0=Math.max(0,Math.ceil((xs[k]+offX)*s-.5)),i1=Math.min(W-1,Math.floor((xs[k+1]+offX)*s-.5));
        for(let i=i0;i<=i1;i++)visit(j*W+i,i,j);
      }
    }
  }
}

/* ---- curves ---- */
/* path([x,y], [cx,cy,x,y] | [x,y], ...) flattens quadratic curves into polygon points */
function path(start,...segs){
  const out=[start];
  let at=start;
  for(const q of segs){
    if(q.length===2){out.push(q);at=q;continue}
    for(let i=1;i<=7;i++){
      const t=i/7,u=1-t;
      out.push([u*u*at[0]+2*u*t*q[0]+t*t*q[2],u*u*at[1]+2*u*t*q[1]+t*t*q[3]]);
    }
    at=[q[2],q[3]];
  }
  return out;
}
/* smooth a polyline (used for sword arcs) */
function smooth(pts,steps){
  if(pts.length<3)return pts.slice();
  const out=[];
  for(let i=0;i<pts.length-1;i++){
    const p0=pts[Math.max(0,i-1)],p1=pts[i],p2=pts[i+1],p3=pts[Math.min(pts.length-1,i+2)];
    for(let k=0;k<steps;k++){
      const t=k/steps,t2=t*t,t3=t2*t;
      out.push([0,1].map(n=>.5*(2*p1[n]+(-p0[n]+p2[n])*t+(2*p0[n]-5*p1[n]+4*p2[n]-p3[n])*t2+(-p0[n]+3*p1[n]-3*p2[n]+p3[n])*t3)));
    }
  }
  out.push(pts[pts.length-1]);
  return out;
}
/* a strip with a width at every point, for ribbons, brush strokes and crescents */
function ribbon(pts,widthAt,fork){
  const n=pts.length,up=[],down=[];
  for(let i=0;i<n;i++){
    const a=pts[Math.max(0,i-1)],b=pts[Math.min(n-1,i+1)];
    let dx=b[0]-a[0],dy=b[1]-a[1];
    const l=Math.hypot(dx,dy)||1;dx/=l;dy/=l;
    const w=widthAt(i/(n-1),i);
    up.push([pts[i][0]-dy*w,pts[i][1]+dx*w]);
    down.push([pts[i][0]+dy*w,pts[i][1]-dx*w]);
  }
  if(fork){
    const e=pts[n-1],a=pts[n-2];
    let dx=e[0]-a[0],dy=e[1]-a[1];
    const l=Math.hypot(dx,dy)||1;
    up.push([e[0]-dx/l*fork,e[1]-dy/l*fork]);
  }
  return {outline:up.concat(down.reverse()),up,down:down.slice().reverse()};
}

/* ---- framebuffer drawing, in stage units ---- */
/* fb: {w,h,s,ox,oy,d}  where (ox,oy) is the stage point at the top-left corner */
function makeFB(ox,oy,w,h,s){
  const W=Math.ceil(w*s-1e-6),H=Math.ceil(h*s-1e-6);
  return {ox,oy,s,w:W,h:H,d:new Uint32Array(W*H)};
}
const fbScan=(fb,shape,visit)=>scan(shape,fb.s,-fb.ox,-fb.oy,fb.w,fb.h,visit);
function fill(fb,shape,color){const d=fb.d;fbScan(fb,shape,p=>{d[p]=color})}
function stipple(fb,shape,color,level){const d=fb.d;fbScan(fb,shape,(p,i,j)=>{if((BAYER[j&3][i&3]+.5)/16<level)d[p]=color})}
function tintShape(fb,shape,color,t){const d=fb.d;fbScan(fb,shape,p=>{d[p]=mix(d[p],color,t)})}
function glaze(fb,shape,color,t){const d=fb.d;fbScan(fb,shape,p=>{d[p]=screen(d[p],color,t)})}
const toPx=(fb,x,y)=>[Math.floor((x-fb.ox)*fb.s),Math.floor((y-fb.oy)*fb.s)];
function dot(fb,x,y,color,size){
  const [i,j]=toPx(fb,x,y),n=size||1;
  for(let b=0;b<n;b++)for(let a=0;a<n;a++){
    const xx=i+a,yy=j+b;
    if(xx>=0&&yy>=0&&xx<fb.w&&yy<fb.h)fb.d[yy*fb.w+xx]=color;
  }
}
/* a one-pixel line, however large the pixels are */
function stroke(fb,x0,y0,x1,y1,color){
  let [i,j]=toPx(fb,x0,y0);
  const [i1,j1]=toPx(fb,x1,y1);
  const dx=Math.abs(i1-i),dy=-Math.abs(j1-j),sx=i<i1?1:-1,sy=j<j1?1:-1;
  let err=dx+dy;
  for(let n=0;n<4000;n++){
    if(i>=0&&j>=0&&i<fb.w&&j<fb.h)fb.d[j*fb.w+i]=color;
    if(i===i1&&j===j1)break;
    const e2=2*err;
    if(e2>=dy){err+=dy;i+=sx}
    if(e2<=dx){err+=dx;j+=sy}
  }
}
const rect=(x,y,w,h)=>poly([[x,y],[x+w,y],[x+w,y+h],[x,y+h]]);
