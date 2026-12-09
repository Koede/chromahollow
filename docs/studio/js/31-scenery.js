/* =================== scenery =================== */
/* Twenty places, each painted in layers: sky, distance, middle ground, mist, floor and a
   dark foreground at the edges. Stage units are 160x90 with the floor at y=80. */
const SET={x:-8,y:-6,w:176,h:102};
const C={void:"#0b0912",ink:"#120f1c",d1:"#1a1628",d2:"#231f35",m1:"#2f2a45",m2:"#3c3655",m3:"#4b4566",h1:"#5d5779",h2:"#716b8c",h3:"#8b849f",p1:"#a9a2b6",p2:"#c8c1cc",bone:"#e6dfd3",white:"#f6f1e8"};

function painter(fb){
  const cache=new Map();
  const c=h=>{let v=cache.get(h);if(v===undefined){v=pack(h);cache.set(h,v)}return v};
  const P={
    fb,
    rect:(x,y,w,h,col)=>fill(fb,rect(x,y,w,h),c(col)),
    poly:(pts,col)=>fill(fb,poly(pts),c(col)),
    oval:(x,y,rx,ry,col)=>fill(fb,oval([x,y],rx,ry===undefined?rx:ry),c(col)),
    cap:(a,b,ra,rb,col)=>fill(fb,capsule(a,b,ra,rb),c(col)),
    line:(x0,y0,x1,y1,col)=>stroke(fb,x0,y0,x1,y1,c(col)),
    dot:(x,y,col,size)=>dot(fb,x,y,c(col),size),
    dith:(shape,col,level)=>stipple(fb,shape,c(col),level),
    veil:(shape,col,t)=>tintShape(fb,shape,c(col),t),
    light:(shape,col,t)=>glaze(fb,shape,c(col),t),
    /* vertical gradient in flat bands, dithered where they meet; the end colors run on */
    grad(y0,y1,cols){
      const {s,oy,w,h,d}=fb,packed=cols.map(c),n=cols.length-1;
      for(let j=0;j<h;j++){
        const y=clamp((oy+(j+.5)/s-y0)/(y1-y0));
        const f=y*n,a=Math.min(n-1,Math.floor(f)),frac=f-a;
        const blend=clamp((frac-.5)*2.4+.5);
        for(let i=0;i<w;i++)d[j*w+i]=(BAYER[j&3][i&3]+.5)/16<blend?packed[a+1]:packed[a];
      }
    }
  };
  return P;
}

/* ---- shared pieces ---- */
function stars(P,count,yMax,seed){
  /* big pixels make big stars, so there are fewer of them */
  count=Math.round(count*Math.min(1,P.fb.s*P.fb.s*.6+.08));
  for(let i=0;i<count;i++){
    const x=-8+hash(i,seed)*176,y=-6+Math.pow(hash(i,seed+1),1.5)*(yMax+6),h=hash(i,seed+2);
    P.dot(x,y,h>.82?C.p2:h>.45?C.h3:C.h1);
    if(h>.95){P.dot(x-.5,y,C.h2);P.dot(x+.5,y,C.h2);P.dot(x,y-.5,C.h2);P.dot(x,y+.5,C.h2)}
  }
}
function moon(P,x,y,r){
  /* the halo is a few thin washes, one inside the next */
  for(const [k,t] of [[2.5,.07],[1.85,.09],[1.42,.12],[1.14,.18]])P.light(oval([x,y],r*k,r*k),C.h3,t);
  P.oval(x,y,r,r,"#d9d2c6");
  P.oval(x+r*.12,y-r*.1,r*.86,r*.86,"#e9e3d6");
  const maria=[[-.34,-.2,.3,.22],[-.12,.28,.2,.16],[.34,.12,.17,.2],[.05,-.52,.13,.09],[-.5,.3,.1,.1]];
  for(const [mx,my,rx,ry] of maria)P.oval(x+mx*r,y+my*r,rx*r,ry*r,"#cfc8c0");
  for(const [mx,my,cr] of [[.46,-.36,.12],[-.28,.56,.09],[.2,.56,.07],[-.62,-.12,.07]]){
    P.oval(x+mx*r,y+my*r,cr*r,cr*r,"#c2bab4");
    P.oval(x+mx*r+cr*r*.28,y+my*r+cr*r*.28,cr*r*.68,cr*r*.68,"#f4efe4");
  }
}
function cloud(P,x,y,w,h,col,top){
  const lumps=Math.max(3,Math.round(w/6));
  for(let i=0;i<lumps;i++){
    const t=i/(lumps-1),px=x+t*w,r=h*(.55+Math.sin(t*Math.PI)*.8+hash(i,w)*.3);
    if(top)P.oval(px,y-r*.35,r*1.7,r*.9,top);
    P.oval(px+.6,y-r*.1,r*1.8,r*.85,col);
  }
  P.rect(x-2,y,w+4,h*.55,col);
}
function ridge(P,base,amp,freq,seed,col,rim){
  const pts=[[-10,100]];
  for(let x=-10;x<=170;x+=3){
    const y=base-amp*(.5+.5*Math.sin(x*freq+seed))-amp*.5*hash(Math.floor(x/9),seed);
    pts.push([x,y]);
  }
  pts.push([170,100]);
  P.poly(pts,col);
  if(rim)for(let i=1;i<pts.length-2;i++)if(pts[i+1][1]>pts[i][1])P.line(pts[i][0],pts[i][1],pts[i+1][0],pts[i+1][1],rim);
}
/* jagged mountains; the faces toward the light carry snow */
function mountain(P,cx,top,half,base,col,face,snow){
  const left=[[cx-half,base],[cx-half*.62,base-(base-top)*.34],[cx-half*.4,base-(base-top)*.45],[cx-half*.16,base-(base-top)*.82],[cx,top]];
  const right=[[cx+half*.2,base-(base-top)*.74],[cx+half*.34,base-(base-top)*.7],[cx+half*.66,base-(base-top)*.3],[cx+half,base]];
  P.poly(left.concat(right),col);
  P.poly([[cx,top],...right,[cx+half*.18,base],[cx+half*.06,base-(base-top)*.4]],face);
  if(snow)P.poly([[cx,top],[cx+half*.2,base-(base-top)*.74],[cx+half*.1,base-(base-top)*.62],[cx+half*.05,base-(base-top)*.74],[cx-half*.04,base-(base-top)*.6],[cx-half*.12,base-(base-top)*.72],[cx-half*.16,base-(base-top)*.82]],snow);
}
function windowPane(P,x,y,w,h,lit,frame){
  P.rect(x-.5,y-.5,w+1,h+1,frame||C.ink);
  if(lit){
    P.light(oval([x+w/2,y+h/2],w*1.9,h*1.5),C.p2,.13);
    P.rect(x,y,w,h,"#d8cdb9");
    P.rect(x,y,w,h*.34,"#b7ab9d");
    P.rect(x+w*.5,y+h*.4,w*.5,h*.6,"#efe6d2");
  }else{
    P.rect(x,y,w,h,C.ink);
    P.line(x+w*.2,y+h*.75,x+w*.75,y+h*.2,C.m1);
  }
  P.line(x+w/2,y,x+w/2,y+h,frame||C.ink);
  P.line(x,y+h/2,x+w,y+h/2,frame||C.ink);
  P.rect(x-1,y+h+.5,w+2,.9,C.m3);
}
/* a timber house with a steep shingled roof; the moon sits to the right */
function house(P,o){
  const {x,base,w,h,roof,wall=C.m1,side=C.d2,tile=C.d1,lit=[],chimney,beam=C.ink,rim=C.h1}=o,top=base-h;
  P.rect(x,top,w,h,wall);
  P.rect(x,top,w*.26,h,side);
  P.dith(rect(x+w*.26,top,w*.74,h*.2),side,.5);
  for(const bx of [x+.3,x+w*.34,x+w*.68,x+w-.6])P.line(bx,top,bx,base,beam);
  P.line(x,top+h*.46,x+w,top+h*.46,beam);
  P.line(x+w*.34,top+h*.46,x+w*.68,top+.5,beam);
  P.line(x+w*.68,base,x+w,top+h*.46,beam);
  if(chimney){
    const cx=x+w*chimney,cy=top-roof*.75;
    P.rect(cx,cy,3.4,roof*.6,side);P.rect(cx+2.2,cy,1.2,roof*.6,wall);
    P.rect(cx-.7,cy-1.2,4.8,1.4,tile);P.line(cx-.7,cy-1.2,cx+4,cy-1.2,rim);
  }
  const apex=[x+w/2,top-roof],eaveL=[x-2.8,top+1],eaveR=[x+w+2.8,top+1];
  P.poly([eaveL,apex,eaveR],tile);
  const rows=Math.floor((roof+1)/2.3);
  for(let r=0;r<rows;r++){
    const y=top+.4-r*2.3,half=(w/2+2.8)*(1-(top+1-y)/(roof+1));
    for(let sx=x+w/2-half+1+(r%2)*1.5;sx<x+w/2+half-1.4;sx+=3.1){
      P.line(sx,y,sx+1.6,y,hash(Math.floor(sx),r)>.5?C.d2:side);
      if(sx>x+w/2&&hash(r,Math.floor(sx))>.62)P.dot(sx,y-.5,C.m2);
    }
  }
  P.line(apex[0],apex[1],eaveR[0],eaveR[1],rim);
  P.line(apex[0],apex[1]+.9,eaveR[0]-.9,eaveR[1],C.m2);
  P.line(eaveL[0],eaveL[1],apex[0],apex[1],C.ink);
  P.rect(x-2.8,top+1,w+5.6,1,C.ink);
  P.line(x+w-.2,top+2,x+w-.2,base,rim);
  const ww=3.4,wh=4.6;
  const spots=o.windows||[[.46,.14],[.46,.62]];
  spots.forEach(([fx,fy],i)=>windowPane(P,x+w*fx,top+h*fy,ww,wh,lit.includes(i)));
}
function bellTower(P,x,base,w,h){
  const top=base-h;
  P.poly([[x,base],[x,top+7],[x+w*.2,top+9],[x+w*.3,top],[x+w*.42,top+4],[x+w*.55,top+3],[x+w*.62,top+10],[x+w*.8,top+7],[x+w,top+13],[x+w,base]],C.m1);
  P.rect(x,top+12,w*.28,h-12,C.d2);
  for(let y=top+11;y<base;y+=4){
    P.line(x,y,x+w,y,C.d2);
    for(let sx=x+2+((y/4|0)%2)*3;sx<x+w-1;sx+=6)P.line(sx,y,sx,y+4,C.d2);
  }
  P.line(x+w-.3,top+13,x+w-.3,base,C.h1);
  /* belfry arch with the old bell */
  const ax=x+w*.18,aw=w*.64,ay=top+14;
  P.poly(path([ax,ay+16],[ax,ay+5],[ax,ay,ax+aw/2,ay-1],[ax+aw,ay,ax+aw,ay+5],[ax+aw,ay+16]),C.void);
  P.rect(ax,ay+2.2,aw,1.2,C.d1);
  const bx=ax+aw/2;
  P.poly(path([bx-3.2,ay+11],[bx-2.4,ay+10,bx-2.2,ay+6],[bx-1.8,ay+3.6,bx,ay+3.4],[bx+1.8,ay+3.6,bx+2.2,ay+6],[bx+2.4,ay+10,bx+3.4,ay+11]),C.m3);
  P.line(bx+1.4,ay+4.6,bx+2.6,ay+10,C.h2);
  P.oval(bx,ay+11.6,.9,.9,C.m2);
  P.rect(ax-1,ay+16,aw+2,1.4,C.m3);
  P.line(x+w,top+22,x+w+5,top+19,C.ink);
  P.line(x+w*.3,top,x+w*.42,top+4,C.h1);
}
function tree(P,x,y,angle,len,width,depth,col,seed,rim){
  const x2=x+Math.sin(angle)*len,y2=y-Math.cos(angle)*len;
  P.cap([x,y],[x2,y2],width,width*.68,col);
  if(rim&&width>.9)P.line(x+width*.7,y,x2+width*.5,y2,rim);
  if(depth<=0)return;
  const kids=depth>2?2:hash(seed,depth)>.6?3:2;
  for(let i=0;i<kids;i++){
    const a=angle+(i-(kids-1)/2)*(.7+hash(seed+i,depth)*.5)+(hash(depth,seed+i)-.5)*.5;
    tree(P,x2,y2,a*.92,len*(.62+hash(seed,i+7)*.22),width*.6,depth-1,col,seed*3+i+1,rim);
  }
}
const pointedArch=(x,y,w,h)=>path([x,y+h],[x,y+w*.72],[x,y+w*.24,x+w/2,y],[x+w,y+w*.24,x+w,y+w*.72],[x+w,y+h]);
const roundArch=(x,y,w,h)=>path([x,y+h],[x,y+w/2],[x,y,x+w/2,y],[x+w,y,x+w,y+w/2],[x+w,y+h]);
function column(P,x,base,w,h,broken,tone){
  const top=base-h,[body,dark,lit]=tone||[C.m2,C.m1,C.h1];
  if(broken)P.poly([[x,base],[x,top+3],[x+w*.22,top],[x+w*.4,top+2.6],[x+w*.66,top-.6],[x+w*.8,top+3.4],[x+w,top+2],[x+w,base]],body);
  else P.rect(x,top,w,h,body);
  P.rect(x,top+3,w*.22,h-3,dark);
  P.rect(x+w*.42,top+4,w*.1,h-6,dark);
  P.rect(x+w*.78,top+4,w*.12,h-6,lit);
  for(let y=top+12;y<base-6;y+=13)P.line(x,y,x+w,y,dark);
  if(!broken){
    P.rect(x-1.8,top-1,w+3.6,2.6,body);P.rect(x-3,top-3.4,w+6,2.4,body);
    P.line(x-3,top-3.4,x+w+3,top-3.4,lit);P.line(x-1.8,top+1.6,x+w+1.8,top+1.6,dark);
  }
  P.rect(x-1.6,base-4,w+3.2,4,body);P.line(x-1.6,base-4,x+w+1.6,base-4,lit);
}
function gravestone(P,x,base,w,h,kind,tilt){
  const T=(px,py)=>[x+px+(-py)*tilt,base+py];
  const pts=list=>list.map(([a,b])=>T(a,b));
  const outline=kind===0?path([0,0],[0,-h+w/2],[0,-h,w/2,-h],[w,-h,w,-h+w/2],[w,0])
    :kind===1?[[w*.36,0],[w*.36,-h*.62],[0,-h*.62],[0,-h*.82],[w*.36,-h*.82],[w*.36,-h],[w*.64,-h],[w*.64,-h*.82],[w,-h*.82],[w,-h*.62],[w*.64,-h*.62],[w*.64,0]]
    :[[0,0],[0,-h*.8],[w/2,-h],[w,-h*.8],[w,0]];
  P.poly(pts(outline).map(([a,b])=>[a-1.1,b-.4]),C.ink);
  P.poly(pts(outline),"#57516f");
  if(kind!==1){
    P.poly(pts([[0,0],[0,-h*.74],[w*.24,-h*.82],[w*.24,0]]),"#47415f");
    for(let i=0;i<3;i++)if(kind===0)P.line(...T(w*.38,-h*.62+i*2),...T(w*.78,-h*.62+i*2),C.m1);
    if(kind===2){P.line(...T(w*.35,-h*.66),...T(w*.6,-h*.3),C.d2);P.line(...T(w*.6,-h*.3),...T(w*.5,-h*.14),C.d2)}
    P.line(...T(w,-h*.55),...T(w,0),C.p1);
  }else{
    P.line(...T(w*.64,-h),...T(w*.64,-h*.82),C.p1);P.line(...T(w,-h*.82),...T(w,-h*.62),C.p1);P.line(...T(w*.64,-h*.62),...T(w*.64,0),C.h3);
  }
}
function chain(P,x,y0,y1,col,lit){
  for(let y=y0,i=0;y<y1;y+=2.6,i++){
    if(i%2){P.rect(x-.5,y-.4,1,3.4,col);P.line(x+.4,y,x+.4,y+2.4,lit)}
    else{P.oval(x,y+1.3,1.5,1.9,col);P.oval(x,y+1.3,.55,1,C.void);P.line(x+1,y+.4,x+1.3,y+1.8,lit)}
  }
}
/* long flat banks of mist: translucent washes with a flat underside */
function mist(P,y,h,col,count,level,seed){
  for(let i=0;i<count;i++){
    const x=-10+hash(i,seed)*180,py=y+hash(i,seed+1)*h,rx=9+hash(i,seed+2)*20,ry=.8+hash(i,seed+3)*1.8;
    const t=level*(.3+hash(i,seed+4)*.24);
    P.veil(poly(path([x-rx,py+ry*.5],[x-rx*.7,py-ry*.5,x-rx*.25,py-ry*.4],[x,py-ry*1.7,x+rx*.35,py-ry*.5],[x+rx*.8,py-ry*.6,x+rx,py+ry*.5])),col,t);
    P.veil(oval([x-rx*.1,py+ry*.55],rx*1.3,.45),col,t*.8);
  }
}
function tufts(P,x0,x1,y,col,count,seed,tall){
  for(let i=0;i<count;i++){
    const x=x0+hash(i,seed)*(x1-x0),h=(tall||3)*(.5+hash(i,seed+1));
    for(let k=-1;k<=1;k++)P.line(x+k*.8,y,x+k*(1.8+hash(i,k+9)),y-h*(k?.7:1),col);
  }
}
function rubble(P,x,base,w,col,lit,seed){
  for(let i=0;i<w/2.2;i++){
    const px=x+hash(i,seed)*w,r=1+hash(i,seed+1)*3.4,py=base-r*.4-(1-Math.abs((px-x)/w-.5)*2)*3*hash(i,seed+2);
    const pts=[[px-r,py+r*.7],[px-r*.55,py-r*.5],[px+r*.35,py-r*.72],[px+r,py+r*.1],[px+r*.7,py+r*.8]];
    P.poly(pts,col);
    P.line(pts[1][0],pts[1][1],pts[2][0],pts[2][1],lit);
  }
}
/* floors */
function cobbles(P,o){
  const {base=C.d1,stones=[C.m1,C.d2,"#35304c"],lit=C.m3,edge=C.h2}=o||{};
  P.rect(-10,GROUND,180,20,base);
  let y=GROUND+.9;
  for(let row=0;row<5&&y<97;row++){
    const h=2.3+row*.75;
    let x=-10-hash(row,3)*8;
    let i=0;
    while(x<170){
      const w=4.6+hash(i,row+5)*5.5+row;
      const tone=stones[Math.floor(hash(i,row+11)*stones.length)];
      P.poly([[x+.9,y],[x+w-1,y],[x+w-.2,y+h*.36],[x+w-.6,y+h-.4],[x+1,y+h-.2],[x+.2,y+h*.5]],tone);
      P.line(x+1.2,y+.1,x+w-1.4,y+.1,row===0?lit:stones[0]);
      if(hash(i,row+13)>.82)P.dot(x+w*.6,y+h*.45,lit);
      x+=w+.3;i++;
    }
    y+=h+.35;
  }
  P.line(-10,GROUND,170,GROUND,edge);
}
function flagstones(P,o){
  const {base=C.d2,joint=C.ink,lit=C.m3,edge=C.h2,shine}=o||{};
  P.rect(-10,GROUND,180,20,base);
  P.line(-10,GROUND,170,GROUND,edge);
  for(const [y,step] of [[GROUND+3,18],[GROUND+7.2,26],[GROUND+13,36]]){
    P.line(-10,y,170,y,joint);P.line(-10,y+.6,170,y+.6,lit);
  }
  for(let i=-6;i<=14;i++){
    const x=i*17+4;
    P.line(80+(x-80)*.9,GROUND+.5,80+(x-80)*1.35,GROUND+18,joint);
  }
  if(shine)for(let i=0;i<22;i++){const x=hash(i,61)*170-5,y=GROUND+2+hash(i,62)*12;P.line(x,y,x+2+hash(i,63)*5,y,lit)}
}
function planks(P){
  P.rect(-10,GROUND,180,20,"#2b2638");
  P.line(-10,GROUND,170,GROUND,C.h2);
  for(let row=0,y=GROUND+3.4;row<4;row++,y+=3.6+row){
    P.line(-10,y,170,y,C.ink);P.line(-10,y+.6,170,y+.6,C.m2);
    for(let x=-10+hash(row,71)*30;x<170;x+=28+hash(row,x|0)*18){P.line(x,y-3.2-row,x,y,C.ink);P.dot(x+1.4,y-1.6,C.m3)}
  }
}
/* dark shapes in front of the fighters, kept to the edges */
function foreground(P,kind){
  const k="#0c0a13",k2="#171322";
  if(kind==="posts"){
    P.poly([[-2,96],[1,70],[3.6,68],[5,71],[6.4,96]],k);P.line(3.6,68.6,6,95,k2);
    P.cap([-8,78],[11,74.5],1,1,k);
    tufts(P,-6,24,95,k,16,5,7);tufts(P,134,168,95,k,16,9,7);
    rubble(P,148,95,22,k,k2,41);
    P.oval(153,89,8,8,k);P.oval(153,89,6,6,C.d1);for(let i=0;i<6;i++)P.cap([153,89],[153+Math.cos(i*1.05)*7,89+Math.sin(i*1.05)*7],.55,.55,k);P.oval(153,89,1.6,1.6,k);
  }else if(kind==="rocks"){
    rubble(P,-10,96,30,k,k2,3);rubble(P,140,96,30,k,k2,8);
    tufts(P,-8,22,95,k,8,2,5);tufts(P,140,168,95,k,8,4,5);
  }else if(kind==="pillars"){
    P.rect(-10,-8,13,104,k);P.rect(157,-8,13,104,k);P.line(3,-6,3,94,k2);P.line(156.5,-6,156.5,94,k2);
    P.rect(-10,86,18,10,k);P.rect(152,86,18,10,k);
  }else if(kind==="grass"){
    tufts(P,-8,30,96,k,30,12,10);tufts(P,128,168,96,k,30,18,10);
    P.oval(2,95,12,5,k);P.oval(158,96,14,6,k);
  }else if(kind==="graves"){
    P.poly(path([-4,96],[-4,80],[-3,74,3,73.5],[9,74,10,80],[10,96]),k);
    P.line(10,80,10,95,k2);
    tufts(P,-8,26,96,k,14,21,6);tufts(P,136,168,96,k,18,23,6);
    for(let x=146;x<=166;x+=5){P.cap([x,96],[x,78],.6,.6,k);P.poly([[x-1.4,79],[x,74.5],[x+1.4,79]],k)}
    P.cap([142,84],[168,83],.6,.6,k);
  }
}

/* ---- the twenty places ---- */
const NIGHT=["#100e1e","#171429","#201c35","#2b2743","#383352","#464062","#554f70"];
const PALE=["#3a3552","#464160","#554f6f","#66607f","#79738f","#8e87a0","#a29bad"];
const BACKDROPS=[
 /* 0 Rooftops: the Hollow village */
 {fore:"posts",paint(P){
   P.grad(-6,72,NIGHT);stars(P,90,40,1);moon(P,124,19,10.5);
   cloud(P,94,28,34,2.4,C.m2,C.h1);cloud(P,134,33,22,1.6,C.m1,C.m3);cloud(P,2,11,30,2,C.m1,C.m3);cloud(P,52,20,16,1.4,C.m1,C.m2);
   ridge(P,60,8,.045,2,"#433d5e",C.h1);
   for(let i=0;i<22;i++){const x=hash(i,31)*176-8,w=4+hash(i,32)*6,y=60+hash(i,33)*6;P.poly([[x,y+8],[x,y],[x+w/2,y-3-hash(i,34)*4],[x+w,y],[x+w,y+8]],"#3d3857");if(hash(i,35)>.72)P.dot(x+w/2,y+2,C.h3)}
   P.poly([[36,66],[36,46],[38.5,33],[41,46],[41,66]],"#3d3857");P.line(38.5,33,41,46,C.h1);P.rect(38.1,29,.8,4,"#3d3857");P.rect(37,30.4,3,.8,"#3d3857");
   P.poly([[84,66],[84,54],[88,50],[92,54],[92,66]],"#3d3857");
   mist(P,56,10,C.h2,16,.42,40);
   bellTower(P,1,74,17,54);
   house(P,{x:21,base:74,w:19,h:17,roof:14,chimney:.14,lit:[1]});
   house(P,{x:116,base:74,w:21,h:21,roof:13,chimney:.72,lit:[],windows:[[.42,.12],[.18,.62],[.62,.62]]});
   house(P,{x:140,base:74,w:26,h:16,roof:12,chimney:.2,lit:[0],windows:[[.2,.24],[.62,.24]]});
   /* low garden wall and fence behind the street */
   for(let x=42;x<114;x+=7.4){const h=4+hash(x|0,50)*4;P.rect(x,76-h,1.5,h+4,C.m2);P.dot(x+1,76-h,C.h1);if(hash(x|0,51)>.3)P.line(x,76-h*.55,x+7.4,76-h*.55+hash(x|0,52)*2-1,C.m2)}
   P.rect(-10,73,50,7,C.d2);P.rect(112,73,60,7,C.d2);
   for(let x=-8;x<40;x+=7)P.line(x,73,x+4,73,C.m3);for(let x=114;x<170;x+=7)P.line(x,73,x+4,73,C.m3);
   mist(P,70,8,C.h3,18,.8,44);
   P.veil(rect(-10,76,180,4),C.h2,.16);P.veil(rect(-10,78,180,2),C.h2,.14);
   cobbles(P);
   P.veil(oval([96,84],24,2.4),C.m3,.5);P.line(86,83.6,98,83.6,C.h2);P.line(100,85,108,85,C.h1);
 }},
 /* 1 Fog Banks */
 {fore:"grass",paint(P){
   P.grad(-6,80,["#2c2842","#3a3554","#4a4565","#5c5677","#6f698a","#86809c","#9c96ac"]);
   P.light(oval([118,24],26,26),C.p2,.1);P.light(oval([118,24],17,17),C.p2,.14);P.oval(118,24,8,8,"#bdb6c2");
   for(const [col,rim,y,gap,h,seed] of [["#6b6586","#7d779a",70,17,26,3],["#524c6e","#6b6586",75,31,38,9],["#342f4b","#524c6e",81,53,52,21]]){
     for(let x=-4+hash(seed,1)*12;x<168;x+=gap*(.7+hash(x|0,seed)*.6)){
       const tall=h*(.55+hash(x|0,seed+1)*.45),lean=(hash(x|0,seed+2)-.5)*5,w=gap>40?2.2:gap>25?1.6:1;
       P.cap([x,y],[x+lean,y-tall],w,w*.7,col);P.line(x+w*.5,y,x+lean+w*.4,y-tall,rim);
       if(hash(x|0,seed+3)>.55)P.cap([x+lean*.8-4,y-tall*.82],[x+lean*.8+5,y-tall*.86],w*.6,w*.5,col);
       if(hash(x|0,seed+4)>.72){const bx=x+lean,by=y-tall;P.oval(bx+.4,by-1.4,2,1.4,C.ink);P.oval(bx+2,by-2.6,1,1,C.ink);P.poly([[bx+2.8,by-2.8],[bx+4.4,by-2.4],[bx+2.8,by-2]],C.ink);P.poly([[bx-1,by-1.6],[bx-4,by-.6],[bx-1,by-.6]],C.ink)}
     }
     mist(P,y-9,9,C.h3,16,.52,seed+30);
   }
   P.rect(-10,GROUND,180,20,"#2a2640");P.line(-10,GROUND,170,GROUND,C.h2);
   for(let i=0;i<60;i++){const x=hash(i,81)*176-8,y=81+hash(i,82)*12;P.line(x,y,x+3+hash(i,83)*8,y,hash(i,84)>.5?C.m3:C.d2)}
   tufts(P,-8,170,80,C.m2,46,85,3.4);
 }},
 /* 2 Pale Moon */
 {fore:"rocks",paint(P){
   P.grad(-6,80,["#0f0d1c","#16132a","#1f1b37","#2a2545","#363054","#433d63","#504a72"]);
   stars(P,130,60,7);
   moon(P,104,34,28);
   cloud(P,62,45,46,2.4,C.m3,C.h1);cloud(P,108,20,28,1.6,C.m2);cloud(P,8,30,32,2.2,C.m2,C.m3);
   mountain(P,22,40,34,76,"#353050","#47416a");mountain(P,146,36,36,76,"#353050","#47416a");mountain(P,74,56,30,76,"#322d4b","#423c61");
   mist(P,64,10,C.h1,12,.4,13);
   ridge(P,74,7,.07,5,C.d2,C.m3);
   P.cap([128,74],[130,60],1.4,.9,C.d2);tree(P,130,60,.15,6,.9,3,C.d2,4);
   cobbles(P,{stones:["#2c2842","#252137","#322d48"],edge:C.h2});
   rubble(P,26,81,14,C.m1,C.h1,19);rubble(P,118,81,10,C.m1,C.h1,22);
 }},
 /* 3 Rain */
 {fore:"posts",paint(P){
   P.grad(-6,70,["#0f0e18","#171523","#1f1d2e","#282539","#322f44","#3d3a50","#48445c"]);
   cloud(P,-6,8,60,5,"#26233a","#312e46");cloud(P,50,4,70,6,"#1c1a2c","#28253a");cloud(P,100,14,64,5,"#2a273f","#36324c");cloud(P,10,24,50,3,"#2f2b44");cloud(P,86,30,44,2.4,"#35314b");
   for(let i=0;i<9;i++){const x=i*21-12,h=13+(i*7)%13;house(P,{x,base:74,w:15,h,roof:9+(i%3)*2,wall:"#2d2a41",side:"#252238",tile:"#1c1a2a",rim:"#524e6c",lit:i===3||i===6?[0]:[],windows:[[.4,.3]]})}
   P.cap([34,80],[34,52],.9,.8,C.ink);P.cap([34,52],[38,50],.6,.6,C.ink);
   P.light(oval([34,52],9,9),C.p2,.16);P.poly([[31.6,50.4],[36.4,50.4],[35.6,55],[32.4,55]],"#d8cfbe");P.poly([[31,50.6],[34,48],[37,50.6]],C.ink);P.rect(32.2,55,3.6,.9,C.ink);
   mist(P,68,8,C.h1,14,.4,57);
   flagstones(P,{base:"#201e30",lit:"#3b3752",edge:C.h2,shine:true});
   for(const [x,y,w] of [[28,84,14],[86,87,22],[128,83,12],[52,91,16]]){P.oval(x,y,w/2,1.4,"#37334e");P.line(x-w*.3,y-.4,x+w*.2,y-.4,C.h2);P.line(x-w*.1,y+.6,x+w*.34,y+.6,C.m3)}
   P.dith(oval([34,85],6,3),C.h3,.34);
 }},
 /* 4 Ashfall */
 {fore:"rocks",paint(P){
   P.grad(-6,76,["#231f2e","#2d2839","#383245","#453e51","#544d5f","#655d6e","#77707e"]);
   P.light(oval([42,26],20,20),C.p2,.08);P.oval(42,26,6.5,6.5,"#a29aa6");
   for(const [x,w] of [[14,10],[96,14],[140,9]])for(let i=0;i<9;i++){const y=62-i*8,r=w*(.5+i*.13);P.dith(oval([x+i*2.6+Math.sin(i*1.7)*3,y],r,r*.8),i%2?"#352f40":"#403a4c",.62-i*.05)}
   const ruin=(x,w,h,seed)=>{
     const top=74-h,pts=[[x,74],[x,top+hash(seed,1)*8]];
     for(let i=1;i<6;i++)pts.push([x+w*i/6,top+hash(seed,i+2)*13]);
     pts.push([x+w,top+4+hash(seed,9)*9],[x+w,74]);
     P.poly(pts,C.m1);
     for(let i=1;i<pts.length-1;i++)P.line(pts[i][0],pts[i][1],pts[i+1][0],pts[i+1][1],C.h1);
     for(let wy=top+16;wy<66;wy+=12)for(let wx=x+3;wx<x+w-6;wx+=9){P.rect(wx,wy,4,6.4,C.ink);if(hash(wx|0,wy|0)>.6)P.line(wx,wy+6,wx+4,wy+1,C.m2)}
   };
   ruin(-4,28,44,3);ruin(30,16,24,11);ruin(112,24,36,7);ruin(146,24,50,15);
   P.cap([22,40],[40,52],1,1,C.ink);P.cap([112,46],[96,60],1.1,1.1,C.ink);P.cap([118,38],[118,28],.8,.8,C.ink);
   mist(P,68,9,"#847c8c",16,.4,63);
   P.rect(-10,GROUND,180,20,"#37313f");P.line(-10,GROUND,170,GROUND,"#8a8290");
   for(let i=0;i<90;i++){const x=hash(i,91)*176-8,y=81+hash(i,92)*13;P.line(x,y,x+1+hash(i,93)*5,y,hash(i,94)>.55?"#4a4352":"#2a2532")}
   rubble(P,-6,81,40,"#3d3746","#8a8290",23);rubble(P,122,81,40,"#3d3746","#8a8290",29);rubble(P,66,80.5,16,"#453f4d","#8a8290",33);
 }},
 /* 5 Dithered Dusk */
 {fore:"grass",paint(P){
   const bands=["#17132a","#231d39","#332a49","#453a59","#5a4d69","#73657b","#8f8090","#ab9ca4","#c8bab6"];
   for(let i=0;i<bands.length;i++){
     const y=-6+i*8.4;
     P.rect(-10,y,180,8.6,bands[i]);
     if(i<bands.length-1){P.dith(rect(-10,y+5,180,2),bands[i+1],.25);P.dith(rect(-10,y+7,180,1.6),bands[i+1],.5)}
   }
   stars(P,40,18,17);
   P.oval(80,66,17,17,"#ded3c4");P.oval(80,68,13,13,"#efe7d6");
   for(let i=0;i<6;i++)P.rect(60,58+i*3.2+i*i*.14,40,.5+i*.2,bands[Math.min(8,6+(i>>1))]);
   cloud(P,14,34,36,1.8,"#6c5e76","#93849a");cloud(P,96,44,50,2,"#83748a","#b0a1aa");cloud(P,40,20,22,1.2,"#4c4160");
   ridge(P,68,7,.05,9,"#4a3f5a","#8f8090");
   for(let i=0;i<13;i++){const x=hash(i,101)*170-6,h=5+hash(i,102)*12;if(x>58&&x<102)continue;P.rect(x,72-h,4+hash(i,103)*6,h+2,"#2c2540");P.poly([[x-1,72-h],[x+3,68-h],[x+7,72-h]],"#2c2540")}
   ridge(P,76,4,.09,4,"#241e34","#6c5e76");
   P.rect(-10,GROUND,180,20,"#17132a");P.line(-10,GROUND,170,GROUND,"#93849a");
   for(let i=0;i<26;i++){const y=81+i*.55,w=18-i*.5;P.line(80-w+hash(i,104)*6,y,80+w-hash(i,105)*6,y,i%3?"#2c2540":"#4a3f5a")}
 }},
 /* 6 Cathedral */
 {fore:"pillars",paint(P){
   P.grad(-6,80,["#0f0d19","#151223","#1c192d","#232037","#2a2640","#2f2b46"]);
   for(let y=-2;y<80;y+=5.2){P.line(-10,y,170,y,"#171424");for(let x=-10+((y/5.2|0)%2)*6;x<170;x+=12)P.line(x,y,x,y+5.2,"#171424")}
   for(const cx of [18,80,142]){
     const w=cx===80?24:18,y=cx===80?4:10,h=cx===80?52:46,x=cx-w/2;
     P.poly(pointedArch(x-3,y-3.4,w+6,h+5),C.m2);
     P.poly(pointedArch(x-1.6,y-1.8,w+3.2,h+3),C.ink);
     P.poly(pointedArch(x,y,w,h),"#8d86a2");
     P.light(poly(pointedArch(x+1.5,y+3,w-3,h*.5)),C.bone,.22);
     for(const fx of [.33,.66])P.line(x+w*fx,y+w*.3,x+w*fx,y+h,C.ink);
     for(let ty=y+w*.72;ty<y+h;ty+=6.4)P.line(x,ty,x+w,ty,C.d2);
     P.oval(cx,y+w*.4,w*.17,w*.17,C.ink);P.oval(cx,y+w*.4,w*.11,w*.11,"#c9c3d2");
     for(let i=0;i<4;i++)P.cap([cx,y+w*.4],[cx+Math.cos(i*Math.PI/2+.8)*w*.15,y+w*.4+Math.sin(i*Math.PI/2+.8)*w*.15],.3,.3,C.ink);
     P.rect(x-4,y+h+1,w+8,2.2,C.m3);P.line(x-4,y+h+1,x+w+4,y+h+1,C.h2);
     P.light(poly([[x+1,y+h*.35],[x+w-1,y+h*.2],[x+w+(80-cx)*.25+9,80],[x+(80-cx)*.25-9,80]]),C.p1,.1);
   }
   for(const x of [38,110])column(P,x,80,9,88,false,[C.m1,C.d2,C.m3]);
   for(const x of [55,98]){
     P.rect(x,-6,8,3,C.ink);
     P.poly([[x+.6,-3],[x+7.4,-3],[x+7.4,30],[x+4,25],[x+.6,31]],"#3d3755");
     P.line(x+7,-3,x+7,29,"#5d5779");P.line(x+4,2,x+4,18,"#716b8c");P.oval(x+4,9,2,2.8,"#716b8c");P.oval(x+4,9,.9,1.3,C.d2);
   }
   flagstones(P,{base:"#26223a",lit:"#403b5a",edge:"#8b849f",shine:true});
 }},
 /* 7 Dead Trees */
 {fore:"grass",paint(P){
   P.grad(-6,80,PALE);
   P.light(oval([34,22],22,22),C.bone,.1);P.oval(34,22,7,7,"#cbc4c6");
   for(let i=0;i<9;i++){const x=i*20-6+hash(i,111)*10;P.cap([x,76],[x+1,56],1.3,.9,"#726c8a");tree(P,x+1,57,(hash(i,112)-.5)*.5,8,.9,3,"#726c8a",i+3)}
   mist(P,60,12,"#9a94a8",18,.5,113);
   for(const [x,h,seed] of [[14,20,41],[128,22,17],[158,18,5]]){P.cap([x,80],[x+1,80-h],2.4,1.7,"#413b58");P.line(x+2,80,x+2.4,80-h,"#6b6586");tree(P,x+1,81-h,.1,12,1.7,4,"#413b58",seed,"#6b6586");P.cap([x,79],[x-6,81],1.4,.5,"#413b58");P.cap([x,79],[x+7,81],1.4,.5,"#413b58")}
   mist(P,68,10,"#a29bad",14,.4,117);
   P.cap([-2,80],[2,44],4.6,3,"#1c1829");tree(P,2,46,.45,17,2.8,4,"#1c1829",29,"#4b4566");tree(P,1,56,-.7,12,1.6,3,"#1c1829",13);
   P.rect(-10,GROUND,180,20,"#2e2943");P.line(-10,GROUND,170,GROUND,C.h3);
   for(let i=0;i<70;i++){const x=hash(i,118)*176-8,y=81+hash(i,119)*13;P.line(x,y,x+2+hash(i,120)*6,y-hash(i,121)*1.4,hash(i,122)>.5?"#47415f":"#201c32")}
   tufts(P,-8,170,80.4,"#413b58",36,123,3);
 }},
 /* 8 Aqueduct */
 {fore:"rocks",paint(P){
   P.grad(-6,76,["#262239","#302b47","#3c3656","#4a4466","#5a5476","#6d6787","#827c98"]);
   stars(P,40,26,131);
   cloud(P,10,12,40,2.4,"#4a4466","#6d6787");cloud(P,110,6,36,2,"#3c3656","#5a5476");
   mountain(P,40,26,46,70,"#4f496c","#5f597b","#a29bad");mountain(P,128,34,40,70,"#4f496c","#5f597b","#a29bad");mountain(P,92,46,34,70,"#575177","#645e81");
   mist(P,52,10,C.h3,14,.4,133);
   P.rect(-10,32,180,5,"#3b3653");P.line(-10,32,170,32,C.h3);P.rect(-10,29,180,3,"#332e49");for(let x=-8;x<170;x+=6)P.rect(x,27.4,3,1.8,"#332e49");
   for(let i=-1;i<6;i++){
     const x=i*34-4;
     P.poly([[x,37],[x+34,37],[x+34,74],[x+26,74],...roundArch(x+8,42,18,32).reverse(),[x,74]],"#332e49");
     P.poly([[x,37],[x+3,37],[x+3,74],[x,74]],"#29253c");
     const a=roundArch(x+8,42,18,32);for(let k=1;k<a.length;k++)P.line(a[k-1][0],a[k-1][1],a[k][0],a[k][1],"#5d5779");
     for(let y=42;y<72;y+=6)P.line(x,y,x+7,y,"#29253c");
     P.rect(x-1,52,10,1.4,"#47415f");
   }
   P.rect(-10,72,180,8,"#524c6e");
   for(let i=0;i<46;i++){const x=hash(i,135)*176-8,y=72.4+hash(i,136)*7;P.line(x,y,x+3+hash(i,137)*8,y,i%3?"#716b8c":"#332e49")}
   cobbles(P,{base:"#1d1a2b",edge:"#a29bad"});
 }},
 /* 9 Broken Columns */
 {fore:"rocks",paint(P){
   P.grad(-6,76,["#1b1830","#252139","#312c46","#3f3954","#4f4964","#625c77","#767089"]);
   stars(P,60,34,141);
   cloud(P,16,14,46,2.6,"#312c46","#4f4964");cloud(P,92,24,52,2,"#3f3954","#625c77");
   P.poly([[108,-6],[170,-6],[170,18],[152,22],[146,16],[134,20],[126,9],[114,8]],"#17142a");
   for(let x=-4;x<170;x+=19){const h=18+hash(x|0,142)*16;column(P,x,74,4.6,h,hash(x|0,143)>.4,["#4d4767","#443e5d","#625c7d"])}
   mist(P,58,12,C.h3,16,.4,145);
   column(P,2,80,10,62,false);column(P,28,80,9,30,true);column(P,122,80,9,18,true);column(P,146,80,11,52,true);
   P.cap([106,76],[122,73.6],4.4,4.4,C.m2);P.oval(106,76,2.6,4.2,C.m3);P.oval(106,76,1.1,2,C.d2);P.line(108,71.8,122,69.6,C.h2);
   flagstones(P,{base:"#29253c",edge:"#8b849f"});
   rubble(P,34,81,18,C.m2,C.h2,147);rubble(P,126,81,22,C.m2,C.h2,149);
 }},
 /* 10 Chains */
 {fore:"rocks",paint(P){
   P.grad(-6,80,["#07060c","#0c0a14","#13101f","#1a172a","#211d34","#27233b"]);
   for(let i=0;i<24;i++){const x=hash(i,151)*180-10,r=6+hash(i,152)*14,y=30+hash(i,153)*44;P.dith(oval([x,y],r,r*.7),i%2?"#2a2640":"#0c0a14",.34)}
   for(let i=0;i<22;i++){const x=i*8.4-6+hash(i,154)*5,h=4+hash(i,155)*14;P.poly([[x-3,-6],[x+3.4,-6],[x+.4,h]],"#15121f");P.line(x+2.4,-4,x+.6,h-2,"#36314e")}
   for(const [x,y1,front] of [[10,52,1],[26,34,0],[44,18,0],[60,40,0],[104,26,0],[122,58,1],[137,30,0],[154,44,1]]){
     const col=front?"#49436a":"#2c2842",lit=front?"#8b849f":"#4b4566";
     chain(P,x,-6,y1,col,lit);
     if(hash(x,156)>.45){P.cap([x,y1],[x,y1+3],.7,.7,col);P.cap([x,y1+3],[x+2.4,y1+3.4],.7,.7,col);P.cap([x+2.4,y1+3.4],[x+2.8,y1+1],.7,.3,col);P.line(x+2.4,y1+3.4,x+2.8,y1+1,lit)}
     else{P.poly([[x-3.4,y1+1],[x+3.4,y1+1],[x+2.6,y1+9],[x-2.6,y1+9]],C.ink);for(let k=-2;k<=2;k+=2)P.line(x+k,y1+1,x+k*.8,y1+9,col);P.rect(x-4,y1,8,1.2,col);P.line(x-4,y1,x+4,y1,lit)}
   }
   ridge(P,76,9,.08,3,"#18152a","#36314e");
   flagstones(P,{base:"#1c192c",lit:"#2f2b45",edge:"#5d5779"});
 }},
 /* 11 Lit Windows */
 {fore:"posts",paint(P){
   P.grad(-6,60,NIGHT);stars(P,50,24,161);
   moon(P,66,12,5);
   for(let i=0;i<12;i++){const x=i*15-8,h=26+hash(i,162)*14;P.rect(x,74-h,13,h,"#36314f");P.poly([[x-1,74-h],[x+6.5,66-h],[x+14,74-h]],"#36314f");for(let y=78-h;y<62;y+=7)for(let k=0;k<2;k++)if(hash(i*7+k,y|0)>.64)P.rect(x+2.4+k*6,y,2,2.6,"#9d96a4")}
   mist(P,50,12,C.h1,14,.4,163);
   house(P,{x:-6,base:80,w:30,h:36,roof:17,chimney:.7,lit:[0,2,3],windows:[[.2,.14],[.62,.14],[.2,.56],[.62,.56]]});
   house(P,{x:26,base:76,w:18,h:24,roof:13,lit:[1],windows:[[.4,.12],[.4,.6]]});
   house(P,{x:116,base:76,w:20,h:30,roof:14,chimney:.12,lit:[0],windows:[[.4,.1],[.18,.55],[.62,.55]]});
   house(P,{x:140,base:80,w:28,h:34,roof:16,lit:[1,2],windows:[[.18,.16],[.6,.16],[.18,.58],[.6,.58]]});
   P.rect(30,62,10,5,C.m2);P.line(30,62,40,62,C.h2);P.line(32,64.4,38,64.4,C.d1);P.line(29,60,29,62,C.ink);P.line(29,60,41,60,C.ink);P.line(41,60,41,62,C.ink);
   P.rect(-10,74,180,6,C.d2);P.line(-10,74,170,74,C.m3);
   cobbles(P);
   for(const x of [30,130])P.dith(oval([x,84],11,3.4),"#8b849f",.28);
 }},
 /* 12 Far Peaks */
 {fore:"rocks",paint(P){
   P.grad(-6,76,["#161328","#201c36","#2c2745","#3a3555","#4b4666","#5f5979","#766f8c"]);
   stars(P,110,40,171);moon(P,133,17,7);
   cloud(P,100,25,30,1.4,"#3a3555","#5f5979");
   mountain(P,30,24,44,74,"#554f72","#6a6486","#b6afbd");mountain(P,90,32,40,74,"#554f72","#6a6486","#b6afbd");mountain(P,150,20,48,74,"#554f72","#6a6486","#b6afbd");
   mist(P,46,12,C.h3,18,.5,173);
   mountain(P,0,40,40,76,"#3a3555","#4b4666","#9d96a8");mountain(P,62,48,36,76,"#3a3555","#4b4666");mountain(P,122,44,42,76,"#3a3555","#4b4666","#9d96a8");
   mist(P,60,10,C.h2,14,.46,175);
   const pine=(x,base,h,col)=>{P.rect(x-.6,base-3,1.2,3,col);for(let i=0;i<4;i++){const y=base-2-i*h*.19,r=h*.26*(1-i*.17);P.poly([[x-r,y],[x,y-h*.34],[x+r,y]],col)}};
   for(let i=0;i<34;i++){const x=hash(i,177)*180-10;if(x>46&&x<114&&hash(i,178)<.8)continue;pine(x,77,8+hash(i,179)*9,"#241f37")}
   P.rect(-10,76,180,4,"#241f37");
   cobbles(P,{base:"#221e33",stones:["#37324d","#2d2942","#3f3a57"],lit:"#6b6586",edge:"#a29bad"});
 }},
 /* 13 Clock Tower */
 {fore:"posts",paint(P){
   P.grad(-6,70,NIGHT);stars(P,70,40,181);
   cloud(P,24,16,34,2,C.m1,C.m3);cloud(P,128,40,40,2,C.m2,C.h1);
   ridge(P,62,7,.05,8,"#413b5c",C.h1);
   mist(P,56,10,C.h2,12,.4,183);
   const x=100,w=28;
   P.rect(x,12,w,62,C.m1);P.rect(x,12,w*.24,62,C.d2);P.line(x+w-.3,12,x+w-.3,74,C.h2);
   for(let y=44;y<74;y+=4.6){P.line(x,y,x+w,y,C.d2);for(let sx=x+3+((y/4.6|0)%2)*3.5;sx<x+w;sx+=7)P.line(sx,y,sx,y+4.6,C.d2)}
   P.rect(x-3,10,w+6,3,C.m2);P.line(x-3,10,x+w+3,10,C.h2);P.rect(x-2,42,w+4,2.4,C.m2);P.line(x-2,42,x+w+2,42,C.h2);
   P.poly([[x-1,10],[x+w/2,-14],[x+w+1,10]],C.d1);P.line(x+w/2,-14,x+w+1,10,C.h1);
   for(const px of [x-3,x+w-.4])P.poly([[px,10],[px+1.7,1],[px+3.4,10]],C.m2);
   const cx=x+w/2,cy=27;
   P.oval(cx,cy,12.4,12.4,C.d2);P.oval(cx,cy,11,11,"#c9c1b8");P.oval(cx+.7,cy-.7,9.4,9.4,"#ded7cb");
   for(let i=0;i<12;i++){const a=i*TAU/12,r=i%3?8.4:7.4;P.cap([cx+Math.cos(a)*r,cy+Math.sin(a)*r],[cx+Math.cos(a)*9.6,cy+Math.sin(a)*9.6],i%3?.28:.5,i%3?.28:.5,C.d2)}
   P.cap([cx,cy],[cx-3.4,cy-5],.7,.4,C.ink);P.cap([cx,cy],[cx+7.6,cy-1.4],.55,.25,C.ink);P.oval(cx,cy,1.2,1.2,C.ink);
   P.line(cx+2,cy+2,cx+5.4,cy+6.6,C.h2);P.line(cx+5.4,cy+6.6,cx+4.6,cy+9,C.h2);
   P.poly(pointedArch(x+9,52,10,22),C.void);P.poly(pointedArch(x+10.4,55,7.2,19),C.d1);
   house(P,{x:-4,base:74,w:22,h:17,roof:12,chimney:.7,lit:[]});
   house(P,{x:22,base:74,w:17,h:13,roof:11,lit:[0]});
   house(P,{x:140,base:74,w:26,h:19,roof:12,chimney:.3,lit:[1]});
   mist(P,70,8,C.h3,14,.36,185);
   cobbles(P);
 }},
 /* 14 Graveyard */
 {fore:"graves",paint(P){
   P.grad(-6,76,["#12101f","#1a172a","#242037","#302b45","#3e3954","#4e4865","#605a78"]);
   stars(P,60,30,191);moon(P,128,17,8);
   cloud(P,104,22,34,1.8,"#302b45","#4e4865");
   ridge(P,62,9,.035,6,"#332e4a","#443e5c");
   for(let i=0;i<16;i++){const x=hash(i,192)*170-4,y=58+hash(i,193)*5;P.rect(x,y,1.6,4,"#2f2a45");P.rect(x-.7,y+.9,3,1,"#2f2a45")}
   P.cap([42,62],[43,50],1.4,1,"#2f2a45");tree(P,43,51,-.1,7,1,3,"#2f2a45",7);
   mist(P,58,10,C.h2,16,.46,195);
   /* iron railing */
   for(let x=-8;x<170;x+=5.4){P.rect(x,60,.7,16,"#2c2842");P.poly([[x-.7,60.4],[x+.35,57.4],[x+1.4,60.4]],"#2c2842")}
   P.rect(-10,63,180,.9,"#2c2842");P.rect(-10,73,180,.9,"#2c2842");
   mist(P,66,9,C.h1,14,.4,197);
   const stones=[[3,13,17,0,.05],[30,9,13,1,-.12],[42,9,10,2,.16],[70,8,9,0,-.08],[86,7,10,1,.1],[112,9,12,2,-.05],[124,8,11,0,.14],[135,10,15,1,-.04],[147,11,12,2,-.16],[160,10,16,0,.03]];
   for(const [x,w,h,kind,tilt] of stones)gravestone(P,x,79.4,w,h,kind,tilt);
   P.cap([22,80],[22,66],.8,.7,C.ink);P.cap([22,66],[22,62],.5,.5,C.ink);
   P.rect(-10,79,180,17,"#242037");P.line(-10,79.4,170,79.4,"#605a78");
   for(let i=0;i<80;i++){const x=hash(i,198)*176-8,y=81+hash(i,199)*13;P.line(x,y,x+1+hash(i,200)*5,y,hash(i,201)>.5?"#38334f":"#1a172a")}
   tufts(P,-8,170,80,"#3a3552",40,202,3);
 }},
 /* 15 Blank: a quiet studio wall for judging the character */
 {paint(P){
   P.rect(-10,-8,180,104,"#4a4564");
   for(const [r,col,level] of [[96,"#554f70",.5],[78,"#554f70",1],[62,"#605a7c",.5],[48,"#605a7c",1],[34,"#6b6587",.55],[20,"#6b6587",1]])P.dith(oval([80,46],r,r*.72),col,level);
   P.rect(-10,GROUND,180,20,"#2e2a44");P.line(-10,GROUND,170,GROUND,"#9a93aa");
   for(const y of [GROUND+4,GROUND+9.4]){P.line(-10,y,170,y,"#242136");P.line(-10,y+.6,170,y+.6,"#3b3655")}
 }},
 /* 16 Library */
 {fore:"pillars",paint(P){
   P.rect(-10,-8,180,90,"#181524");
   for(let s=0;s<5;s++){
     const x=s*36-12,w=31;
     P.rect(x,-8,w,88,"#2c2638");P.rect(x,-8,2,88,"#383145");P.rect(x+w-2,-8,2,88,"#221d2d");P.line(x+w,-8,x+w,80,"#4b4458");
     for(let shelf=0,y=2;y<76;y+=13,shelf++){
       P.rect(x+2,y-9,w-4,11,"#15121f");
       let bx=x+2.4,b=0;
       while(bx<x+w-3.4){
         const bw=1.4+hash(s*13+b,shelf)*2,bh=5.4+hash(b,s*7+shelf)*4.4,tone=["#3c3655","#4b4566","#2f2a45","#605a78","#57506a"][Math.floor(hash(b+s,shelf*5)*5)];
         if(hash(b*3,shelf+s*11)>.86){bx+=bw+1;b++;continue}
         if(hash(b,shelf*3+s)>.9){P.poly([[bx,y+1.6],[bx+bw+1.6,y+1.6-bh*.9],[bx+bw+3,y+1.6-bh*.84],[bx+1.6,y+1.6]],tone);bx+=bw+3.4;b++;continue}
         P.rect(bx,y+2-bh,bw,bh,tone);P.line(bx+bw-.3,y+2-bh,bx+bw-.3,y+2,"#8b849f");P.line(bx,y+3.6-bh,bx+bw,y+3.6-bh,"#9d96a8");
         bx+=bw+.3;b++;
       }
       P.rect(x+1,y+2,w-2,1.8,"#4b4458");P.line(x+1,y+2,x+w-1,y+2,"#6d6580");
     }
   }
   P.cap([118,80],[132,2],.9,.9,"#17131f");P.cap([127,80],[141,2],.9,.9,"#17131f");for(let i=0;i<10;i++){const t=i/10;P.cap([118+14*t,80-78*t],[127+14*t,80-78*t],.6,.6,"#4b4458")}
   P.dith(rect(-10,-8,180,26),"#0e0c17",.5);P.dith(rect(-10,-8,180,13),"#0e0c17",.6);
   planks(P);
   for(let i=0;i<9;i++){const x=hash(i,211)*150+5,y=81+hash(i,212)*4;P.poly([[x,y],[x+4,y-.8],[x+5,y+.8],[x+1,y+1.6]],"#a29aa8");P.line(x+1,y+.2,x+3.6,y-.2,"#605a6c")}
   for(const [x,n] of [[10,5],[146,7]])for(let i=0;i<n;i++){const y=80-i*2.2;P.rect(x+(i%2),y-2.2,9,2.2,i%2?"#4b4566":"#3c3655");P.line(x+(i%2),y-2.2,x+9+(i%2),y-2.2,"#8b849f")}
 }},
 /* 17 Foundry */
 {fore:"rocks",paint(P){
   P.grad(-6,76,["#100e17","#17141f","#1f1b29","#282333","#312c3e","#3b354a"]);
   for(const [x,w,h] of [[8,9,52],[24,7,38],[122,8,44],[141,11,60]]){
     P.poly([[x-1.4,74],[x,74-h],[x+w,74-h],[x+w+1.4,74]],"#2e293c");P.rect(x,74-h,w*.28,h,"#252031");P.line(x+w-.3,74-h,x+w+1,74,"#5b5470");
     P.rect(x-1,72-h,w+2,3,"#3a3449");P.line(x-1,72-h,x+w+1,72-h,"#6d6684");
     for(let y=82-h;y<70;y+=11)P.rect(x-.6,y,w+1.2,1.4,"#3a3449");
     for(let i=0;i<6;i++){const r=3+i*1.5;P.dith(oval([x+w/2+i*3.4,68-h-i*5],r,r*.8),"#4a4459",.5-i*.06)}
   }
   /* the cold furnace */
   P.poly([[56,80],[56,44],[62,36],[98,36],[104,44],[104,80]],"#37314a");P.rect(56,44,8,36,"#2b2639");P.line(103.6,44,103.6,80,"#6d6684");
   P.rect(54,42,52,3,"#443d59");P.line(54,42,106,42,"#8b849f");
   for(let y=50;y<80;y+=6){P.line(56,y,104,y,"#2b2639");for(let x=58+((y/6|0)%2)*5;x<104;x+=10)P.line(x,y,x,y+6,"#2b2639")}
   P.poly(roundArch(68,54,24,26),"#14111c");P.poly(roundArch(71,58,18,22),"#4a4252");
   P.poly(roundArch(74,64,12,16),"#a99c93");P.poly(roundArch(77,69,6,11),"#ddd0bd");
   for(let x=71;x<=89;x+=4.5)P.rect(x,58,1,22,"#14111c");
   P.rect(-10,24,64,3.6,"#2b2639");P.line(-10,24,54,24,"#6d6684");P.rect(106,30,64,3.6,"#2b2639");P.line(106,30,170,30,"#6d6684");
   for(const x of [12,34,128,152]){P.rect(x,x<80?23:29,3,5.6,"#443d59")}
   const gear=(x,y,r,col,lit)=>{for(let i=0;i<10;i++){const a=i*TAU/10;P.cap([x+Math.cos(a)*r*.8,y+Math.sin(a)*r*.8],[x+Math.cos(a)*r*1.16,y+Math.sin(a)*r*1.16],r*.13,r*.11,col)}P.oval(x,y,r,r,col);P.oval(x,y,r*.66,r*.66,"#17141f");for(let i=0;i<4;i++){const a=i*TAU/4+.5;P.cap([x,y],[x+Math.cos(a)*r*.7,y+Math.sin(a)*r*.7],r*.1,r*.1,col)}P.oval(x,y,r*.22,r*.22,lit)};
   gear(40,50,11,"#403a53","#8b849f");gear(52,62,6,"#4a4460","#a29bad");gear(122,54,8,"#403a53","#8b849f");
   chain(P,114,33,52,"#3a3449","#6d6684");chain(P,46,27,36,"#3a3449","#6d6684");
   P.rect(-10,GROUND,180,20,"#27232f");P.line(-10,GROUND,170,GROUND,"#8b849f");
   for(let x=-8;x<170;x+=16){P.line(x,81,x,96,"#17141f");P.line(x+.6,81,x+.6,96,"#3d384a");for(const [dx,dy] of [[2.4,82.6],[13,82.6],[2.4,90],[13,90]])P.dot(x+dx,dy,"#8b849f")}
   P.line(-10,87,170,87,"#17141f");
 }},
 /* 18 Drowned Hall */
 {fore:"pillars",paint(P){
   P.grad(-6,66,["#111020","#18172a","#201f35","#2a2941","#35344e","#41405b"]);
   P.light(oval([30,4],26,16),C.h3,.16);P.light(oval([130,4],26,16),C.h3,.16);
   for(let i=-1;i<5;i++){
     const x=i*40+4;
     const a=pointedArch(x+3,8,30,60);
     P.poly(a,"#4b4a68");P.poly(pointedArch(x+7,14,22,54),"#5b5a7a");
     for(let k=1;k<a.length;k++)P.line(a[k-1][0],a[k-1][1],a[k][0],a[k][1],"#8f8ca8");
     P.rect(x-3,-8,8,76,"#2c2b44");P.rect(x-3,-8,2.4,76,"#232238");P.line(x+4.6,-8,x+4.6,66,"#6d6a8c");
     P.rect(x-5,24,12,2.6,"#3a3956");P.line(x-5,24,x+7,24,"#8f8ca8");
   }
   mist(P,56,10,"#8f8ca8",14,.4,221);
   /* still water holding the arches upside down */
   const {fb}=P,{s,oy,w,h,d}=fb,line=Math.floor((66-oy)*s),water=pack("#1d1c32");
   for(let j=line;j<h;j++){
     const src=line-1-Math.floor((j-line)*1.5),shift=Math.round(Math.sin(j*1.9)*s*.5);
     for(let i=0;i<w;i++){
       const from=src>=0?d[src*w+Math.max(0,Math.min(w-1,i+shift))]:water;
       d[j*w+i]=mix(from,water,.42+(j-line)/(h-line)*.3);
     }
   }
   for(let i=0;i<44;i++){const x=hash(i,222)*176-8,y=66.6+hash(i,223)*12;P.line(x,y,x+3+hash(i,224)*9,y,i%4?"#6d6a8c":"#8f8ca8")}
   P.rect(-10,GROUND-1,180,3.4,"#3d3b58");P.line(-10,GROUND-1,170,GROUND-1,"#a29fb8");P.rect(-10,GROUND+2.4,180,1,"#17162a");
   for(let x=-6;x<170;x+=14)P.line(x,GROUND-.6,x,GROUND+2.4,"#232238");
 }},
 /* 19 Overgrowth */
 {fore:"grass",paint(P){
   P.grad(-6,78,["#171a22","#20232d","#2b2e3a","#373a48","#454858","#555869","#676a7b"]);
   for(let i=0;i<60;i++){const x=hash(i,231)*180-10,y=hash(i,232)*52-4,r=3+hash(i,233)*8;P.oval(x,y,r,r*.75,i%3?"#3d4050":"#333646")}
   for(const [x,w,t] of [[58,13,-5],[104,17,6],[84,7,3]])P.light(poly([[x,-6],[x+w,-6],[x+w+t*3+6,78],[x+t*3-6,78]]),C.p1,.1);
   for(const [x,w] of [[6,10],[132,7],[154,13]]){P.cap([x,80],[x+3,-6],w*.5,w*.34,"#232531");P.line(x+w*.4,80,x+3+w*.3,-6,"#4a4d5e");for(let y=4;y<76;y+=7)P.line(x-w*.2,y,x+w*.2,y+3,"#171922")}
   P.cap([-6,12],[60,2],2.4,1.4,"#232531");P.cap([112,6],[170,18],1.6,2.8,"#232531");
   for(let i=0;i<19;i++){
     const x=i*9-6+hash(i,234)*6,len=8+hash(i,235)*34*(i>5&&i<13?.55:1);
     let px=x;
     for(let y=-6;y<len;y+=2){
       const nx=x+Math.sin(y/7+i)*2.2;
       P.line(px,y,nx,y+2,"#2a2e36");
       if((y/2|0)%2===0){const side=(y/4|0)%2?1:-1;P.oval(nx+side*1.9,y+1,1.7,1,hash(i,y|0)>.5?"#4b5160":"#3a404c");P.dot(nx+side*2.4,y+.5,"#8a90a0")}
       px=nx;
     }
   }
   for(let i=0;i<30;i++){const x=hash(i,236)*176-8,r=3+hash(i,237)*5;P.oval(x,80,r,r*.7,i%2?"#2b2f3a":"#353a46");P.line(x-r*.5,80-r*.62,x+r*.3,80-r*.68,"#6a7080")}
   P.rect(-10,GROUND,180,20,"#22252e");P.line(-10,GROUND,170,GROUND,"#8a90a0");
   for(let i=0;i<80;i++){const x=hash(i,238)*176-8,y=81+hash(i,239)*13;P.oval(x,y,1+hash(i,240)*2,.7,hash(i,241)>.5?"#383d49":"#17191f")}
   P.cap([20,86],[52,81],1.6,.6,"#171922");P.cap([142,84],[110,82],1.8,.6,"#171922");
   tufts(P,-8,170,80.4,"#4b5160",40,242,3.4);
 }}
];

const sceneCache=new Map();
function sceneLayers(n,s,colors){
  const key=n+":"+s+":"+colors.palette+":"+colors.levels;
  let layers=sceneCache.get(key);
  if(layers)return layers;
  if(sceneCache.size>48)sceneCache.clear();
  const make_=paint=>{
    const fb=makeFB(SET.x,SET.y,SET.w,SET.h,s);
    paint(painter(fb));
    repaint(fb.d,fb.w,colors);
    return fb;
  };
  const def=BACKDROPS[n];
  layers={back:make_(def.paint),front:def.fore?make_(P=>foreground(P,def.fore)):null};
  sceneCache.set(key,layers);
  return layers;
}
/* copy a cached layer into a view; both share the same pixel grid */
function drawLayer(fb,layer){
  const s=fb.s,dx=Math.round((layer.ox-fb.ox)*s),dy=Math.round((layer.oy-fb.oy)*s),d=fb.d,src=layer.d;
  const j0=Math.max(0,dy),j1=Math.min(fb.h,dy+layer.h),i0=Math.max(0,dx),i1=Math.min(fb.w,dx+layer.w);
  for(let j=j0;j<j1;j++){
    const row=(j-dy)*layer.w-dx;
    for(let i=i0;i<i1;i++){const c=src[row+i];if(c)d[j*fb.w+i]=c}
  }
}

/* ---- things that move ---- */
function weather(fb,n,time,colors,front){
  const t=colors.t,wrap=(v,span)=>((v%span)+span)%span,sparse=Math.min(1,fb.s*fb.s*.5+.06);
  const ash=(count,seed,speed,cols,big)=>{
    count=Math.round(count*sparse);
    big=big&&fb.s>=1.5;
    for(let i=0;i<count;i++){
      const x=wrap(hash(i,seed)*190+time*speed*(.4+hash(i,seed+1))+Math.sin(time/38+i)*4,190)-15;
      const y=wrap(hash(i,seed+2)*104+time*speed*1.6*(.5+hash(i,seed+3)),104)-8;
      dot(fb,x,y,t(cols[i%cols.length]),big&&i%3===0?2:1);
    }
  };
  const smoke=(x,y,seed)=>{
    for(let i=0;i<7;i++){
      const k=wrap(time/150+i/7,1),px=x+k*14+Math.sin(k*7+seed)*2,py=y-k*22,r=1.2+k*3.6;
      tintShape(fb,oval([px,py],r,r*.72),t("#7a7494"),(1-k)*.3);
      tintShape(fb,oval([px+r*.2,py-r*.3],r*.6,r*.4),t("#9a94b0"),(1-k)*.22);
    }
  };
  const bank=(x,y,rx,ry,col,alpha)=>tintShape(fb,poly(path([x-rx,y+ry*.5],[x-rx*.7,y-ry*.5,x-rx*.25,y-ry*.4],[x,y-ry*1.7,x+rx*.35,y-ry*.5],[x+rx*.8,y-ry*.6,x+rx,y+ry*.5])),t(col),alpha);
  switch(n){
    case 0:if(!front){smoke(26,36,1);smoke(133,31,4);ash(34,401,.045,["#a9a2b6","#716b8c"])}else ash(9,431,.09,["#c8c1cc","#8b849f"],true);break;
    case 1:if(!front){for(let i=0;i<8;i++){const x=wrap(hash(i,402)*200+time*.07*(1+hash(i,403)),200)-20;bank(x,52+hash(i,404)*24,18+hash(i,405)*14,1.8,"#b4aec0",.24)}}else for(let i=0;i<4;i++){const x=wrap(hash(i,406)*220+time*.16,220)-30;bank(x,85+i*2.4,24,2,"#9a94a8",.28)}break;
    case 2:ash(front?5:16,411,.03,["#d9d2c6","#8b849f"]);break;
    case 3:{
      const count=Math.round((front?34:110)*Math.min(1,fb.s*.6+.1)),col=t(front?"#c8c1cc":"#7d779a");
      for(let i=0;i<count;i++){
        const sp=(front?3.4:2.4)*(.8+hash(i,420+front)*.4);
        const x=wrap(hash(i,421+front)*210-time*sp*.34,210)-20,y=wrap(hash(i,422+front)*104+time*sp,104)-10;
        stroke(fb,x,y,x-(front?1.6:1),y+(front?4.6:3),col);
      }
      if(!front)for(let i=0;i<12;i++){const k=wrap(time/16+hash(i,423),1),x=hash(i,424+Math.floor(time/16+hash(i,423)))*160,y=82+hash(i,425)*8;if(k<.6){dot(fb,x-k*3,y-k*2,t("#a29bad"));dot(fb,x+k*3,y-k*2,t("#a29bad"))}}
      break;
    }
    case 4:if(!front)ash(70,431,.07,["#b9b1bc","#827a8a","#5c5566"]);else ash(18,441,.13,["#d9d2c6","#9a92a2"],true);break;
    case 5:if(!front)for(let i=0;i<6;i++){const x=wrap(hash(i,451)*190+time*.09,190)-15,y=20+hash(i,452)*20+Math.sin(time/22+i)*1.4,f=Math.sin(time/5+i*2)*1.2;stroke(fb,x-2,y-f,x,y,t("#231d39"));stroke(fb,x,y,x+2,y-f,t("#231d39"))}break;
    case 6:if(!front)ash(36,461,.012,["#c9c3d2","#8b849f"]);break;
    case 7:if(!front)ash(14,471,.08,["#413b58","#2f2a45"]);else ash(6,481,.14,["#1c1829"],true);break;
    case 10:if(!front)for(let i=0;i<8;i++){const k=wrap(time/60+hash(i,491),1),x=hash(i,492)*156+2;if(k<.7){const y=8+k*k*130;if(y<80)stroke(fb,x,y,x,y+1.4,t("#8b849f"))}else stipple(fb,oval([x,80.6],(k-.7)*14,.8),t("#8b849f"),(1-k)*2.4)}break;
    case 11:if(!front){smoke(17,33,2);ash(14,501,.04,["#a9a2b6","#605a78"])}break;
    case 12:ash(front?14:60,511,front?.11:.06,["#e6dfd3","#a9a2b6"],front);break;
    case 13:if(!front)for(let i=0;i<4;i++){const x=wrap(hash(i,521)*200+time*(.2+i*.03),200)-20,y=14+hash(i,522)*18+Math.sin(time/15+i)*2,f=Math.sin(time/4+i)*1.5;stroke(fb,x-2.2,y-f,x,y,t("#a29bad"));stroke(fb,x,y,x+2.2,y-f,t("#a29bad"))}break;
    case 14:if(!front){for(let i=0;i<6;i++){const x=wrap(hash(i,531)*200+time*.05*(1+hash(i,532)),200)-20;bank(x,66+hash(i,533)*14,16+hash(i,534)*12,1.6,"#8b849f",.3)}}else for(let i=0;i<3;i++){const x=wrap(hash(i,535)*220-time*.1,220)-30;bank(x,87+i*2.6,20,1.8,"#716b8c",.34)}break;
    case 16:if(!front)ash(26,541,.012,["#c8c1cc","#716b8c"]);break;
    case 17:if(!front){smoke(12,20,3);smoke(146,12,6);for(let i=0;i<22;i++){const k=wrap(time/90+hash(i,551),1),x=80+(hash(i,552)-.5)*30+Math.sin(k*9+i)*3,y=72-k*46;if(k<.8)dot(fb,x,y,t(k<.35?"#f2e8d4":"#a99c93"))}}break;
    case 18:if(!front)for(let i=0;i<7;i++){const k=wrap(time/110+hash(i,561),1),x=hash(i,562)*160,y=68+hash(i,563)*9,r=k*9;if(r>1){stroke(fb,x-r,y,x-r*.5,y+r*.12,t("#8f8ca8"));stroke(fb,x+r*.5,y+r*.12,x+r,y,t("#8f8ca8"))}}break;
    case 19:if(!front){for(let i=0;i<18;i++){const x=hash(i,571)*150+5+Math.sin(time/33+i*2)*6,y=30+hash(i,572)*46+Math.cos(time/27+i)*4;if(Math.sin(time/13+i*3)>-.2){glow(fb,x,y,2.4,t("#e6f0dc"),.5);dot(fb,x,y,t("#f2f6e8"))}}}else ash(5,581,.07,["#17191f"],true);break;
    default:if(!front&&n!==15)ash(20,591,.04,["#a9a2b6","#716b8c"]);
  }
}
