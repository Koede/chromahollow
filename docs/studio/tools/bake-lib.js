// Shared by the bake scripts. Loads the art guide's own renderer and the picked build, and gives
// the helpers that turn poses and shape models into sprite sheets for the game.
//   const B=require("./bake-lib")();   // B.S holds the studio's functions, B.bake() etc.
const fs=require("fs"),path=require("path"),zlib=require("zlib");
const root=path.resolve(__dirname,"../../.."),dir=path.join(root,"docs/studio/js"),outDir=path.join(root,"godot/art");

module.exports=function(){
  globalThis.document={createElement:()=>({getContext:()=>({})})};globalThis.localStorage={getItem:()=>null,setItem(){}};globalThis.ImageData=class{};
  const NAMES="state,pick,merge,STRIDE,tangents,poseAt,segmentAt,trailSamples,trailShapes,renderSprite,renderParts,simulateCloth,lookFrom,sableLook,pixFrom,colorsFor,lightFor,sky,makeFB,painter,repaint,BACKDROPS,house,bellTower,tree,column,gravestone,rubble,tufts,effect,pack,SPAN,BAYER,hash,C,rect,oval,poly,capsule,SABLE_REST,clamp,SET,GROUND,TUNE0,fill,stroke,mix,lamp,lightPass,moon,cloud,stars,mountain,mist,pointedArch,lumaOf,windowPane,ringFill,builder,MAT,ribbon,smooth,STRIPE,STANCES,BASE_POSE,NUM,metrics,skeleton,transform,swingPoint,MODELS,two,swap,crescentShape,stipple";
  /* the studio's files, then the game-only shape models, all in one scope so the models can use the studio's tools */
  const studio=fs.readdirSync(dir).filter(f=>f.endsWith(".js")&&!f.startsWith("50")).sort().map(f=>fs.readFileSync(path.join(dir,f),"utf8")).join("\n");
  const models=fs.readFileSync(path.join(__dirname,"models.js"),"utf8");
  (0,eval)(studio+"\n"+models+"\n;globalThis.S={"+NAMES+"};");
  const S=globalThis.S;
  const {state,merge,tangents,poseAt,segmentAt,trailSamples,renderSprite,renderParts,simulateCloth,pixFrom,colorsFor,lightFor,sky,SPAN,BAYER,clamp,GROUND,oval,poly,capsule,pack,mix}=S;

  const build=JSON.parse(fs.readFileSync(path.join(root,"docs/studio/build.json"),"utf8"));
  Object.assign(state.sel,build.sel);Object.assign(state.tune,build.tune);
  state.stance=0;state.stripes=0;
  const sel=state.sel;
  /* Iris is drawn larger than the studio's 44 px (build.json "irisScale"), and Sable with her so that she stays
     the taller; the husks, beasts and bosses keep the sizes they have */
  if(build.irisScale){
    S.pick(sel,"real").tall=build.irisScale;
    /* Sable's look names her height outright, so she is scaled the same way */
    const sableLook0=S.sableLook;S.sableLook=look=>{const l=sableLook0(look);l.real.tall*=build.irisScale;return l};
  }
  /* room for the tallest figure with the longest thing raised over its head, and more ahead of it
     than behind: after its sweep the bearer's cloth lies out 149 px in front of its feet */
  Object.assign(SPAN,{ox:130,oy:176,w:320,h:188});
  const pix=pixFrom(sel,1),colors=colorsFor(pix.palette,pix.levels);
  fs.mkdirSync(outDir,{recursive:true});

  /* ---------- png ---------- */
  /* when set, every sheet written is recolored into the Red Kingdom's ramp (see redden) */
  let tintRed=false;
  const crcT=Array.from({length:256},(_,n)=>{for(let j=0;j<8;j++)n=n&1?0xedb88320^(n>>>1):n>>>1;return n>>>0});
  const chunk=(t,d)=>{const b=Buffer.concat([Buffer.from(t),d]);let c=0xffffffff;for(const x of b)c=crcT[(c^x)&255]^(c>>>8);const o=Buffer.alloc(b.length+8);o.writeUInt32BE(d.length,0);b.copy(o,4);o.writeUInt32BE((c^0xffffffff)>>>0,o.length-4);return o};
  function pngBytes(W,H,px){ /* px: Uint32Array, bytes r,g,b,a; 0 is empty */
    const raw=Buffer.alloc((W*4+1)*H),src=Buffer.from(px.buffer,px.byteOffset,W*H*4);
    for(let y=0;y<H;y++)src.copy(raw,y*(W*4+1)+1,y*W*4,(y+1)*W*4);
    const hd=Buffer.alloc(13);hd.writeUInt32BE(W,0);hd.writeUInt32BE(H,4);hd[8]=8;hd[9]=6;
    return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk("IHDR",hd),chunk("IDAT",zlib.deflateSync(raw,{level:9})),chunk("IEND",Buffer.alloc(0))]);
  }
  const writePNG=(name,W,H,px,toDir)=>fs.writeFileSync(path.join(toDir||outDir,name),pngBytes(W,H,px));

  /* ---------- the atlas: one file for every stage; each bake script replaces only its own entries ---------- */
  const atlasFile=path.join(outDir,"atlas.json");
  const atlas=fs.existsSync(atlasFile)?JSON.parse(fs.readFileSync(atlasFile,"utf8")):{clips:{}};
  atlas.clips=atlas.clips||{};
  const saveAtlas=()=>fs.writeFileSync(atlasFile,JSON.stringify(atlas));
  /* forget clips with a given prefix (and their sheets) before baking them again */
  function dropClips(prefix){
    for(const name of Object.keys(atlas.clips))if(name.startsWith(prefix)){
      for(const f of [name+".png",name+"_L.png"]){const p=path.join(outDir,f);if(fs.existsSync(p))fs.unlinkSync(p)}
      delete atlas.clips[name];
    }
  }

  /* ---------- light: figures are drawn twice, lit from in front and from behind, so the game can
     keep the light on the side it really comes from whichever way a figure turns ---------- */
  const KEY=[sky(170,-40,1.15)];
  const LIGHT_R=lightFor(KEY,58,58),LIGHT_L=lightFor(KEY,58,58,true);

  /* ---------- clips from the rig ---------- */
  const Z=p=>Object.assign(merge(p),{x:0,y:0});
  /* keys: [ticks, pose, trail?]. start: the pose it begins from (a loop begins from its own last key) */
  function makeClip(keys,start,loop,move){
    const segs=[];let t=0,prev=loop?keys[keys.length-1][1]:start;
    for(const [dur,to,trail] of keys){segs.push({t0:t,dur,from:prev,to,trail:!!trail,move:move||"clip"});t+=dur;prev=to}
    const tl={segs,events:[],total:t,feel:{ease:"out",fps:60},impact:{},idle:prev,loopMove:loop?"run":"clip"};
    tangents(tl,!!loop);
    return tl;
  }
  const poseOf=(tl,u)=>poseAt(tl,tl.segs[segmentAt(tl,u)],u);
  /* Where the head of whatever a figure swings is on a frame, measured from its feet: the game puts
     the glint, the bell's ring and the bell's dust there. past: how far beyond the end of the haft
     the middle of the head lies. The ground line is a hard edge for the picture (see bakeFrames), so
     it is one for the mark too: a head that has gone into the ground is marked where the weapon
     meets the ground line, never under it. A weapon lying almost flat meets the ground close to
     the hand, so the mark goes no nearer the hand than half way and is lifted to the ground line.
     below: the clip is drawn in the air with no ground line (see bakeFrames), so neither is the mark. */
  function headMark(P,look,past,below){
    const q=S.swingPoint(P,look,false),[hx,hy]=q.hand;
    let [tx,ty]=q.tip;
    if(past){const l=Math.hypot(tx-hx,ty-hy)||1;tx+=(tx-hx)/l*past;ty+=(ty-hy)/l*past}
    if(ty<=0||below)return [tx,ty];
    const u=Math.max(.5,hy<0?hy/(hy-ty):0);
    return [hx+(tx-hx)*u,Math.min(0,hy+(ty-hy)*u)];
  }
  function bounds(frames,W,H){
    let x0=W,x1=-1,y0=H,y1=-1;
    for(const f of frames)for(let y=0;y<H;y++)for(let x=0;x<W;x++)if(f[y*W+x]){if(x<x0)x0=x;if(x>x1)x1=x;if(y<y0)y0=y;if(y>y1)y1=y}
    if(x1<0){x0=y0=0;x1=y1=0}
    return [x0,y0,x1,y1];
  }
  /* crop every frame of a clip to the box they share, and lay them out in a grid */
  function packFrames(name,frames,W,H,ox,oy,more,box,quiet){
    const [x0,y0,x1,y1]=box||bounds(frames,W,H);
    const fw=x1-x0+1,fh=y1-y0+1,cols=Math.max(1,Math.min(frames.length,Math.floor(2048/fw))),rows=Math.ceil(frames.length/cols);
    const out=new Uint32Array(fw*cols*fh*rows);
    frames.forEach((f,k)=>{const cx=(k%cols)*fw,cy=Math.floor(k/cols)*fh;for(let y=0;y<fh;y++)for(let x=0;x<fw;x++)out[(cy+y)*fw*cols+cx+x]=f[(y0+y)*W+x0+x]});
    if(tintRed)redden(out);
    writePNG(name+".png",fw*cols,fh*rows,out);
    if(quiet)return;
    atlas.clips[name]=Object.assign({file:name+".png",fw,fh,cols,n:frames.length,ox:ox-x0,oy:oy-y0},more||{});
    console.log(name.padEnd(24),String(frames.length).padStart(4),"frames",fw+"x"+fh);
  }
  /* The general case. draw(t, light) returns {col, W, H, eye?:[x,y]} for tick t; it is called
     for both lights. o.alpha(t,n) thins a frame out; o.more is saved in the atlas entry.
     o.below: a clip shown in the air, where there is no ground to stop anything. The canvas gets
     that many more rows under the feet for this clip, and nothing under the feet is cut away, so
     a blade pointed down or a tumbling body shows whole. The feet stay at the same origin. */
  function bakeFrames(name,n,draw,o){
    o=o||{};
    const h0=SPAN.h;
    if(o.below)SPAN.h=h0+o.below;
    try{bakeAll(name,n,draw,o)}finally{SPAN.h=h0}
  }
  function bakeAll(name,n,draw,o){
    const right=[],left=[],eyes=[],extra=[];
    for(let t=0;t<n;t++)for(const [light,list] of [[LIGHT_R,right],[LIGHT_L,left]]){
      const sp=draw(t,light),col=sp.col;
      /* the ground line is a hard edge: an axe head or a bell that reaches it stops there */
      if(!o.below)col.fill(0,(Math.round(SPAN.oy)+1)*sp.W);
      if(o.alpha){const a=o.alpha(t,n);if(a<1)for(let j=0;j<sp.H;j++)for(let x=0;x<sp.W;x++)if((BAYER[j&3][x&3]+.5)/16>=a)col[j*sp.W+x]=0}
      list.push(col);
      if(list===right){eyes.push(sp.eye?[Math.round(sp.eye[0]*10)/10,Math.round(sp.eye[1]*10)/10]:[0,0]);if(sp.mark)extra.push(sp.mark.map(v=>Math.round(v*10)/10))}
    }
    const W=Math.ceil(SPAN.w),H=Math.ceil(SPAN.h),box=bounds(right.concat(left),W,H);
    const more=Object.assign({loop:!!o.loop,eye:eyes},extra.length?{mark:extra}:null,o.more);
    packFrames(name,right,W,H,SPAN.ox,SPAN.oy,more,box);
    packFrames(name+"_L",left,W,H,SPAN.ox,SPAN.oy,null,box,true);
  }
  /* where the scarf starts on each frame, from her feet, and how her back leans (0 is upright,
     positive leans away from the way she faces); the game's scarf must stay behind that line */
  function scarfAnchors(tl,look,n){
    const M=S.metrics(look.real,look.tune),neck=[],back=[];
    for(let t=0;t<n;t++){
      const P=poseOf(tl,t),J=S.skeleton(P,M),T=S.transform(P,M),W=p=>{const q=T(p);return [q[0]+P.x,q[1]+P.y]};
      const c=J.chest,h=J.hip,dl=Math.hypot(h[0]-c[0],h[1]-c[1])||1,dn=[(h[0]-c[0])/dl,(h[1]-c[1])/dl],a=M.torso*.06,s=-M.tw*.6;
      const q=W([c[0]+dn[0]*a+dn[1]*s,c[1]+dn[1]*a-dn[0]*s]),cc=W(c),hh=W(h);
      neck.push([Math.round(q[0]*10)/10,Math.round(q[1]*10)/10]);
      back.push(Math.round(Math.atan2(-(hh[0]-cc[0]),hh[1]-cc[1])*1000)/1000);
    }
    return {neck,back};
  }
  /* A clip of a rigged figure. o: {loop,sable,coat,vel,lift,path,drop,twist,trail,alpha,pix,move,cloth,mark,below}
     o.cloth(tl,t,P) may add to the cloth simulation (the banner uses it).
     o.path(tm) -> [x, y]: where the figure is at time tm (negative before the clip starts, y up
     is negative), for the cloth only, so the scarf streams against the real motion of a move: a
     dash, a fall, a pull up a ledge. It replaces vel and lift.
     o.drop(t,P,look) -> how many pixels lower than the rig puts it the figure is drawn on frame t: the
     rig keeps the hips at a fixed height in the air, and a hang, a dive or a body lying on the
     ground needs it elsewhere. The eye and the mark move with the picture. */
  function bake(name,look,keys,start,o){
    o=o||{};
    const tl=makeClip(keys,start,o.loop,o.move),n=Math.round(tl.total);
    const wrap=tm=>o.loop?((tm%tl.total)+tl.total)%tl.total:clamp(tm,0,tl.total-.01);
    const poseFn=o.path?tm=>{const q=o.path(tm);return {P:poseOf(tl,wrap(tm)),x:q[0],y:GROUND+q[1]}}
      :tm=>{const Q=poseOf(tl,wrap(tm));return {P:Q,x:(o.vel||0)*(o.loop?tm:Math.max(0,tm)),y:GROUND+(o.lift?Q.lift||0:0)}};
    let cache={t:-1};
    /* a look with runScarf has no scarf in its sprites: the game simulates and draws it as it
       moves (godot/scarf.gd), from the neck and back line baked here */
    const runScarf=!!look.runScarf&&!look.real.stick;
    if(runScarf)look=Object.assign({},look,{noScarf:true});
    bakeFrames(name,n,(t,light)=>{
      if(cache.t!==t){
        const P=poseOf(tl,t);
        let cloth=look.real.stick?null:simulateCloth(look,poseFn,t,!!o.coat);
        if(o.cloth)cloth=Object.assign(cloth||{tails:[],swing:0},o.cloth(poseFn,t,P));
        cache={t,P,cloth,samples:o.trail===false?null:trailSamples(tl,segmentAt(tl,t),t,look)};
      }
      const sp=renderSprite(cache.P,look,o.pix||pix,{time:t*(o.twist||1),light,cloth:cache.cloth,sable:!!o.sable,samples:cache.samples,trailType:sel.trail});
      const mark=o.mark?o.mark(cache.P,look):null;
      const d=o.drop?Math.round(o.drop(t,cache.P,look)):0;
      if(!d)return {col:sp.col,W:sp.W,H:sp.H,eye:sp.body.eye,mark};
      const col=new sp.col.constructor(sp.col.length),rows=Math.abs(d)*sp.W;
      if(d>0)col.set(sp.col.subarray(0,sp.col.length-rows),rows);else col.set(sp.col.subarray(rows));
      return {col,W:sp.W,H:sp.H,eye:[sp.body.eye[0],sp.body.eye[1]+d],mark:mark&&[mark[0],mark[1]+d]};
    },o);
    /* a hop: how far off the ground each frame is, for the game to lift her by */
    if(runScarf)Object.assign(atlas.clips[name],scarfAnchors(tl,look,n));
    if(o.hop)atlas.clips[name].lift=Array.from({length:n},(_,t)=>Math.round(poseOf(tl,t).y*10)/10);
  }

  /* ---------- scenery helpers ---------- */
  const gray=l=>{const v=Math.round(clamp(l)*255).toString(16).padStart(2,"0");return "#"+v+v+v};
  /* fade a painted layer toward the mist: the farther a layer, the more of it */
  function hazed(fb,t,toward){const h=pack(toward||gray(.5));for(let i=0;i<fb.d.length;i++)if(fb.d[i])fb.d[i]=mix(fb.d[i],h,t)}
  /* the studio's houses and towers are drawn small and far; this paints them k times larger */
  function scaled(P,k,ox,oy){
    const X=x=>ox+x*k,Y=y=>oy+y*k,pt=p=>[X(p[0]),Y(p[1])];
    const sh=s=>s.t===0?capsule(pt(s.a),pt(s.b),s.ra*k,s.rb*k):s.t===1?oval(pt(s.c),s.rx*k,s.ry*k,s.ang):poly(s.pts.map(pt));
    return {fb:P.fb,
      rect:(x,y,w,h,c)=>P.rect(X(x),Y(y),w*k,h*k,c),poly:(pts,c)=>P.poly(pts.map(pt),c),
      oval:(x,y,rx,ry,c)=>P.oval(X(x),Y(y),rx*k,(ry===undefined?rx:ry)*k,c),cap:(a,b,ra,rb,c)=>P.cap(pt(a),pt(b),ra*k,rb*k,c),
      line:(x0,y0,x1,y1,c)=>P.line(X(x0),Y(y0),X(x1),Y(y1),c),dot:(x,y,c,size)=>P.dot(X(x),Y(y),c,Math.max(1,Math.round((size||1)*k*.6))),
      dith:(s,c,l)=>P.dith(sh(s),c,l),veil:(s,c,t)=>P.veil(sh(s),c,t),light:(s,c,t)=>P.light(sh(s),c,t)};
  }

  /* ---------- the Red Kingdom's one ramp: every gray the stage was painted in becomes a red.
     Hue never leaves the cold crimson of blood (no orange, no yellow: nothing here is fire or heat);
     only the value climbs, from near-black blood to pale rose. ---------- */
  const RAMP=[[0,[10,2,4]],[.1,[34,5,9]],[.22,[66,9,14]],[.34,[104,16,22]],[.46,[146,24,31]],[.58,[186,40,46]],[.7,[214,92,94]],[.82,[234,152,152]],[.92,[246,200,198]],[1,[253,230,226]]];
  function rampColor(v){
    v=Math.max(0,Math.min(1,v));
    for(let i=1;i<RAMP.length;i++)if(v<=RAMP[i][0]){const [v0,c0]=RAMP[i-1],[v1,c1]=RAMP[i],u=(v-v0)/(v1-v0);return c0.map((c,k)=>Math.round(c+(c1[k]-c)*u))}
    return RAMP[RAMP.length-1][1];
  }
  const rampHex=v=>"#"+rampColor(v).map(c=>c.toString(16).padStart(2,"0")).join("");
  /* recolor a finished picture's pixels (bytes r,g,b,a in a Uint32Array) by their lightness */
  function redden(d){
    const bytes=new Uint8Array(d.buffer,d.byteOffset,d.length*4),cache=new Map();
    for(let i=0;i<d.length;i++){
      if(!bytes[i*4+3])continue;
      const r=bytes[i*4],g=bytes[i*4+1],b=bytes[i*4+2],key=r<<16|g<<8|b;
      let c=cache.get(key);
      if(!c){c=rampColor((r*.299+g*.587+b*.114)/255);cache.set(key,c)}
      bytes[i*4]=c[0];bytes[i*4+1]=c[1];bytes[i*4+2]=c[2];
    }
  }
  /* the same with a flat gray lightness, for painting straight in the ramp */
  const red=l=>rampHex(l);

  /* ---------- the Golden Sanctum's one ramp: yellow from near-black umber to pale cream. The hue stays
     near 51 degrees the whole way up (no orange, so nothing reads as fire; no green, so nothing reads
     as leaves); only the value climbs. The dark end is pushed darker than a plain yellow would give, so
     that ink silhouettes read against the dead halls. ---------- */
  const YELLOW=[[0,[9,7,1]],[.1,[30,25,3]],[.22,[62,53,7]],[.34,[100,87,13]],[.46,[142,124,21]],[.58,[186,163,33]],[.7,[224,201,84]],[.82,[241,223,138]],[.92,[250,238,190]],[1,[255,251,230]]];
  function yellowColor(v){
    v=Math.max(0,Math.min(1,v));
    for(let i=1;i<YELLOW.length;i++)if(v<=YELLOW[i][0]){const [v0,c0]=YELLOW[i-1],[v1,c1]=YELLOW[i],u=(v-v0)/(v1-v0);return c0.map((c,k)=>Math.round(c+(c1[k]-c)*u))}
    return YELLOW[YELLOW.length-1][1];
  }
  const yellowHex=v=>"#"+yellowColor(v).map(c=>c.toString(16).padStart(2,"0")).join("");
  function yellowen(d){
    const bytes=new Uint8Array(d.buffer,d.byteOffset,d.length*4),cache=new Map();
    for(let i=0;i<d.length;i++){
      if(!bytes[i*4+3])continue;
      const r=bytes[i*4],g=bytes[i*4+1],b=bytes[i*4+2],key=r<<16|g<<8|b;
      let c=cache.get(key);
      if(!c){c=yellowColor((r*.299+g*.587+b*.114)/255);cache.set(key,c)}
      bytes[i*4]=c[0];bytes[i*4+1]=c[1];bytes[i*4+2]=c[2];
    }
  }

  /* ---------- the Drowned Cathedral's one ramp: blue from near-black deep water to pale foam. The hue stays in the
     cold blue the whole way up (no teal, no violet); only the value climbs, and the dark end is pushed down so
     that ink silhouettes read against the lit water. ---------- */
  const BLUE=[[0,[2,5,14]],[.1,[6,14,34]],[.22,[12,28,64]],[.34,[20,46,100]],[.46,[30,68,140]],[.58,[46,98,176]],[.7,[96,150,214]],[.82,[156,196,236]],[.92,[206,226,248]],[1,[240,248,255]]];
  function blueColor(v){
    v=Math.max(0,Math.min(1,v));
    for(let i=1;i<BLUE.length;i++)if(v<=BLUE[i][0]){const [v0,c0]=BLUE[i-1],[v1,c1]=BLUE[i],u=(v-v0)/(v1-v0);return c0.map((c,k)=>Math.round(c+(c1[k]-c)*u))}
    return BLUE[BLUE.length-1][1];
  }
  const blueHex=v=>"#"+blueColor(v).map(c=>c.toString(16).padStart(2,"0")).join("");
  function bluen(d){
    const bytes=new Uint8Array(d.buffer,d.byteOffset,d.length*4),cache=new Map();
    for(let i=0;i<d.length;i++){
      if(!bytes[i*4+3])continue;
      const r=bytes[i*4],g=bytes[i*4+1],b=bytes[i*4+2],key=r<<16|g<<8|b;
      let c=cache.get(key);
      if(!c){c=blueColor((r*.299+g*.587+b*.114)/255);cache.set(key,c)}
      bytes[i*4]=c[0];bytes[i*4+1]=c[1];bytes[i*4+2]=c[2];
    }
  }

  /* a picture as long as a level: anything wider than a phone's graphics chip takes (4096) is cut into pieces of 2048 */
  function writeStrip(name,fb){
    const w=fb.w,h=fb.h,d=fb.d;
    if(w<=4096){writePNG(name+".png",w,h,d);return {file:name+".png",w,h}}
    const tiles=[];
    for(let x0=0,i=0;x0<w;x0+=2048,i++){
      const tw=Math.min(2048,w-x0),part=new d.constructor(tw*h);
      for(let y=0;y<h;y++)part.set(d.subarray(y*w+x0,y*w+x0+tw),y*tw);
      const file=name+"_"+i+".png";writePNG(file,tw,h,part);tiles.push(file);
    }
    return {file:tiles[0],tiles,tile:2048,w,h};
  }

  return {writeStrip,S,root,outDir,setRed:v=>{tintRed=v},redden,rampColor,rampHex,red,blueColor,blueHex,bluen,yellowen,yellowColor,yellowHex,build,sel,pix,colors,atlas,saveAtlas,dropClips,writePNG,pngBytes,LIGHT_R,LIGHT_L,Z,makeClip,poseOf,headMark,bounds,packFrames,bakeFrames,bake,gray,hazed,scaled};
};
