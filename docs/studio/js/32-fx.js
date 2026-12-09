/* =================== swing trails =================== */
/* Painted over the finished sprite so they are never outlined. */
function trailShapes(type,samples,eye,colors){
  const out=[];
  if(!samples||samples.length<2||type===0||type===10)return out;
  const white=colors.bone,pale=colors.t("#b4aecb"),ink=colors.ink;
  const tips=smooth(samples.map(q=>q.tip),3),hands=smooth(samples.map(q=>q.hand),3),n=tips.length;
  const at=(i,f)=>[hands[i][0]+(tips[i][0]-hands[i][0])*f,hands[i][1]+(tips[i][1]-hands[i][1])*f];
  const add=(shape,color,dither)=>out.push({shape,color,dither:dither===undefined?1:dither});
  /* the swept area between two distances from the hand, from sample a to sample b */
  const sweep=(a,b,inner,outer,color,dither)=>{
    const top=[],bottom=[];
    for(let i=a;i<=b;i++){const age=i/(n-1);top.push(at(i,outer));bottom.push(at(i,inner(age)))}
    if(top.length>1)add(poly(top.concat(bottom.reverse())),color,dither);
  };
  const cut=f=>Math.round((n-1)*f);
  const crescent=(depth,color,core)=>{
    const inner=age=>1.05-depth*Math.pow(age,1.5);
    sweep(0,cut(.34),inner,1.05,color,.4);
    sweep(cut(.34),cut(.62),inner,1.05,color,.75);
    sweep(cut(.62),n-1,inner,1.05,color,1);
    sweep(cut(.4),n-1,age=>1.05-depth*.46*Math.pow(age,1.5),1.02,core,1);
  };
  const lineAt=(f,from,to,w0,w1,color,dither)=>{
    for(let i=from;i<to;i++){
      const a=(i-from)/Math.max(1,to-from);
      add(capsule(at(i,f),at(i+1,f),w0+(w1-w0)*a,w0+(w1-w0)*(a+1/(to-from))),color,dither);
    }
  };
  if(type===1)crescent(.36,pale,white);
  if(type===2){
    const inner=()=>.44;
    sweep(0,cut(.4),inner,1.05,pale,.28);
    sweep(cut(.4),cut(.7),inner,1.05,pale,.56);
    sweep(cut(.7),n-1,inner,1.05,pale,.84);
    lineAt(1.03,cut(.3),n-1,.15,.7,white,1);
  }
  if(type===3){
    sweep(0,n-1,age=>1.0-.9*Math.pow(age,.8),1.04,white,1);
    lineAt(.58,cut(.45),n-1,.15,.5,pale,1);
    lineAt(.82,cut(.3),n-1,.15,.45,pale,1);
  }
  if(type===4)for(let k=1;k<samples.length-1;k+=2){
    const q=samples[k],age=k/samples.length;
    add(capsule(q.base,q.tip,1,.35),pale,.25+age*.55);
    add(capsule(q.base,q.tip,.28,.28),white,.4+age*.6);
  }
  if(type===5){
    sweep(0,cut(.34),()=>.46,1.1,white,.14);
    sweep(cut(.34),cut(.67),()=>.46,1.1,white,.36);
    sweep(cut(.67),n-1,()=>.46,1.1,white,.66);
  }
  if(type===6)for(const f of [.6,.82,1.05])lineAt(f,cut(f>.9?0:.25),n-1,.1,.55,white,1);
  if(type===7){
    lineAt(.86,0,n-1,.3,2.9,ink,.9);
    lineAt(1.14,cut(.35),n-1,.15,.55,ink,1);
    lineAt(.58,cut(.55),n-1,.15,.4,ink,1);
    for(let i=2;i<n-1;i+=5){const p=at(i,1.3+hash(i,3)*.18);add(oval(p,.5+hash(i,4)*.7),ink,1)}
  }
  if(type===8)for(let i=0;i<n-1;i++){
    const age=i/n,p=tips[i],d=[(hash(i,1)-.5)*7,(hash(i,2)-.5)*7];
    add(capsule(p,[p[0]+d[0]*(1-age),p[1]+d[1]*(1-age)],.2+age*.45,.1),i%3?white:eye,1);
  }
  if(type===9)crescent(.42,eye,mix(eye,0xffffffff,.65));
  return out;
}

/* =================== hit effects =================== */
function ringFill(fb,cx,cy,r0,r1,color,level){
  fbScan(fb,oval([cx,cy],r1),(p,i,j)=>{
    const dx=fb.ox+(i+.5)/fb.s-cx,dy=fb.oy+(j+.5)/fb.s-cy;
    if(dx*dx+dy*dy>=r0*r0&&(level===undefined||(BAYER[j&3][i&3]+.5)/16<level))fb.d[p]=color;
  });
}
function crescentShape(cx,cy,rad,a0,a1,thick){
  const outer=[],inner=[],m=18;
  for(let i=0;i<=m;i++){
    const a=a0+(a1-a0)*i/m,w=thick*Math.sin(Math.PI*i/m)+.12;
    outer.push([cx+Math.cos(a)*(rad+w*.45),cy+Math.sin(a)*(rad+w*.45)]);
    inner.push([cx+Math.cos(a)*(rad-w*.55),cy+Math.sin(a)*(rad-w*.55)]);
  }
  return poly(outer.concat(inner.reverse()));
}
const star=(cx,cy,S,T)=>poly(path([cx,cy-S],[cx+T,cy-T,cx+S,cy],[cx+T,cy+T,cx,cy+S],[cx-T,cy+T,cx-S,cy],[cx-T,cy-T,cx,cy-S]));
const ray=(cx,cy,a,r0,r1,w)=>poly([[cx+Math.cos(a)*r0-Math.sin(a)*w,cy+Math.sin(a)*r0+Math.cos(a)*w],[cx+Math.cos(a)*r1,cy+Math.sin(a)*r1],[cx+Math.cos(a)*r0+Math.sin(a)*w,cy+Math.sin(a)*r0-Math.cos(a)*w]]);

function effect(fb,n,t,cx,cy,colors,eye,feetX){
  const white=colors.bone,pale=colors.t("#bdb7d4"),ink=colors.ink,dim=colors.t("#7d7696");
  const fade=1-t,level=t<.55?1:clamp(1-(t-.55)*2.1);
  const paint=(shape,color)=>level>=1?fill(fb,shape,color):stipple(fb,shape,color,level);
  const sparks=(count,speed,seed)=>{
    for(let i=0;i<count;i++){
      const a=hash(i,seed)*TAU,v=speed*(.5+hash(i,seed+1)),d=3+v*Math.sqrt(t),len=(2+v*.22)*fade;
      const x=cx+Math.cos(a)*d,y=cy+Math.sin(a)*d+t*t*7;
      if(fade>.12)stroke(fb,x,y,x-Math.cos(a)*len,y-Math.sin(a)*len,i%3?white:pale);
    }
  };
  switch(n){
    case 0:{
      const end=-1.45+2.9*Math.min(1,t*2);
      paint(crescentShape(cx-10,cy,17,-1.45,end,5.2*fade+1),pale);
      paint(crescentShape(cx-10,cy,17.4,-1.35,end,2.8*fade+.4),white);
      break;
    }
    case 1:{
      paint(crescentShape(cx-9,cy,15,-1.35,-1.35+2.7*Math.min(1,t*2.2),4.4*fade+.8),white);
      if(t>.2){
        const e=Math.min(1,(t-.2)*2.4);
        paint(crescentShape(cx+9,cy,15,Math.PI+1.3-2.6*e,Math.PI+1.3,4.4*fade+.8),ink);
        paint(crescentShape(cx+9,cy,16.6,Math.PI+1.2-2.4*e,Math.PI+1.2,1),pale);
      }
      break;
    }
    case 2:{
      for(let i=0;i<12;i++){
        const a=i*TAU/12+.2,long=i%3===0?19:i%3===1?12:8;
        paint(ray(cx,cy,a,1+t*9,1+t*9+long*(1-t*.4),1.5*fade+.15),i%3===0?white:pale);
      }
      if(t<.4)fill(fb,oval([cx,cy],5*(1-t*2.2)),white);
      break;
    }
    case 3:{
      const S=4+Math.sin(Math.min(1,t+.16)*Math.PI)*15;
      ringFill(fb,cx,cy,3+t*13,4.2+t*13,pale,level*.8);
      paint(star(cx,cy,S*1.12,1.5*fade+.5),pale);
      paint(star(cx,cy,S,1.1*fade+.25),white);
      for(let k=0;k<4;k++)paint(ray(cx,cy,TAU/8+k*TAU/4,2,2+S*.55,.7*fade+.1),white);
      if(t<.5)fill(fb,oval([cx,cy],3*fade),white);
      sparks(9,15,31);
      break;
    }
    case 4:{
      const R=3+t*23;
      ringFill(fb,cx,cy,Math.max(0,R-(3.6*fade+.6)),R,white,level);
      ringFill(fb,cx,cy,Math.max(0,R-(8*fade+1)),Math.max(0,R-(3.6*fade+.6)),pale,level*.34);
      ringFill(fb,cx,cy,R,R+.9,ink,level*.7);
      break;
    }
    case 5:{
      for(let i=0;i<18;i++){
        const a=hash(i,5)*TAU,v=7+hash(i,6)*21,size=(1+hash(i,7)*2.2)*(1-t*.5),spin=t*(6+i%5)+i;
        const x=cx+Math.cos(a)*v*t,y=cy+Math.sin(a)*v*t+18*t*t;
        const tri=[0,2.2,4.1].map((o,k)=>[x+Math.cos(spin+o)*size*(k?1:1.6),y+Math.sin(spin+o)*size*(k?1:1.6)]);
        paint(poly(tri),i%3===0?ink:i%3===1?white:pale);
      }
      if(t<.3)fill(fb,star(cx,cy,9*(1-t*2),1),white);
      break;
    }
    case 6:{
      for(let i=0;i<20;i++){
        const y=cy-24+hash(i,7)*46,len=9+hash(i,8)*24,x=((hash(i,9)-t*1.8)%1+1)%1*190-30,w=.25+hash(i,10)*.5;
        paint(poly([[x,y],[x+len*.8,y-w],[x+len,y],[x+len*.8,y+w]]),i%4===0?ink:i%4===1?pale:white);
      }
      break;
    }
    case 7:break;
    case 8:{
      for(let i=0;i<8;i++){
        const side=i<4?-1:1,k=i%4;
        const x=feetX+side*(4+t*(13+k*3)+k*2.4),y=GROUND-.5-t*(3+k)-(k%2)*1.5,r=Math.max(.6,(3.8-k*.5)*(1-t*.6));
        stipple(fb,oval([x,y],r,r*.8),dim,level);
        stipple(fb,oval([x-.3,y-.5],r*.72,r*.55),pale,level);
        stipple(fb,oval([x-.6,y-.9],r*.36,r*.28),white,level);
      }
      break;
    }
    case 9:{
      const grow=Math.min(1,t*3);
      const blob=[];
      for(let i=0;i<16;i++){const a=i*TAU/16,r=(i%2?3.2:5+hash(i,10)*5)*grow;blob.push([cx+Math.cos(a)*r,cy+Math.sin(a)*r+t*t*4])}
      paint(poly(blob),ink);
      for(let i=0;i<12;i++){
        const a=hash(i,11)*TAU,d=(7+hash(i,12)*12)*grow,x=cx+Math.cos(a)*d,y=cy+Math.sin(a)*d+t*t*13;
        paint(capsule([x,y],[x-Math.cos(a)*3,y-Math.sin(a)*3],.5+hash(i,13)*1.1,.15),ink);
      }
      paint(oval([cx-2,cy-2],1.4,1),dim);
      break;
    }
    case 10:{
      const a=clamp(.95-t*1.9);
      if(a>0)for(let i=0;i<fb.d.length;i++)fb.d[i]=mix(fb.d[i],white,a);
      break;
    }
    case 11:{
      if(t>=.36)break;
      for(let i=0;i<fb.d.length;i++){const v=lumaOf(fb.d[i]);fb.d[i]=v>.36?ink:white}
      for(let i=0;i<22;i++){
        const a=i*TAU/22+hash(i,14)*.2;
        fill(fb,ray(cx,cy,a+.03,12+hash(i,15)*10,150,.1+hash(i,16)*1.2),i%2?white:ink);
      }
      fill(fb,star(cx,cy,14,2.4),white);
      break;
    }
    case 12:{
      const R=26;
      fbScan(fb,oval([cx-13,cy],R),(p,i,j)=>{
        const dx=fb.ox+(i+.5)/fb.s-(cx-13),dy=fb.oy+(j+.5)/fb.s-cy,d=Math.hypot(dx,dy),a=Math.atan2(dy,dx);
        if(d<12||Math.abs(a)>1.15)return;
        if((BAYER[j&3][i&3]+.5)/16<clamp((a+1.15)/2.3)*(1.35-t)*((d-12)/14))fb.d[p]=white;
      });
      break;
    }
    case 13:{
      for(let b=0;b<6;b++){
        let x=cx,y=cy;
        const a=b*1.07+.4;
        for(let m=0;m<Math.ceil(Math.min(1,t*2.4)*5);m++){
          const aa=a+(hash(b,m)-.5)*1.6,nx=x+Math.cos(aa)*3.6,ny=y+Math.sin(aa)*3.6;
          if(level>.3){stroke(fb,x+.6,y+.6,nx+.6,ny+.6,ink);stroke(fb,x,y,nx,ny,m<2?white:pale);if(m<2)stroke(fb,x,y+.5,nx,ny+.5,white)}
          x=nx;y=ny;
        }
      }
      if(t<.3)fill(fb,star(cx,cy,7*(1-t*2),1.2),white);
      break;
    }
    case 14:{
      for(let i=0;i<24;i++){
        const x=cx-26+hash(i,12)*52+Math.sin((t+i)*TAU)*1.4,k=(hash(i,13)+t)%1,y=cy+20-k*42,c=i%5?white:eye;
        if(level<.4&&i%2)continue;
        dot(fb,x,y,c);
        if(i%3===0){dot(fb,x-1/fb.s,y,pale);dot(fb,x+1/fb.s,y,pale);dot(fb,x,y-1/fb.s,pale);dot(fb,x,y+1/fb.s,pale)}
      }
      break;
    }
    default:{
      const rad=3+t*36;
      fbScan(fb,oval([cx,cy],rad),(p,i,j)=>{
        const d=Math.hypot(fb.ox+(i+.5)/fb.s-cx,fb.oy+(j+.5)/fb.s-cy);
        if((BAYER[j&3][i&3]+.5)/16<(d/rad-.22)*(fade*.8+.2))fb.d[p]=eye;
      });
      glow(fb,cx,cy,12*fade+2,eye,.8*fade);
    }
  }
}
