/* =================== color =================== */
/* Everything is painted in "Hollow Ink": shadows lean violet, light leans bone.
   Other palettes and bit depths remap those colors by brightness. */
const rgbOf=h=>{const n=parseInt(h.slice(1),16);return [n>>16,(n>>8)&255,n&255]};
const rgba=(r,g,b)=>(0xff000000|(b<<16)|(g<<8)|r)>>>0;
const pack=h=>rgba(...rgbOf(h));
const lumaOf=c=>(.2126*(c&255)+.7152*((c>>>8)&255)+.0722*((c>>>16)&255))/255;
function mix(a,b,t){
  const u=1-t;
  return (0xff000000
    |(((((a>>>16)&255)*u+((b>>>16)&255)*t)|0)<<16)
    |(((((a>>>8)&255)*u+((b>>>8)&255)*t)|0)<<8)
    |((((a&255)*u+(b&255)*t)|0)))>>>0;
}
/* screen blend: light added on top, never past white */
function screen(a,b,t){
  const r=a&255,g=(a>>>8)&255,bl=(a>>>16)&255;
  return rgba(
    (r+(255-r)*((b&255)/255)*t)|0,
    (g+(255-g)*(((b>>>8)&255)/255)*t)|0,
    (bl+(255-bl)*(((b>>>16)&255)/255)*t)|0);
}
const ramp=i=>PALETTES[i][2].split(" ");
const lutCache=new Map();
function lutFor(palette,levels){
  const key=palette+":"+levels;
  if(!lutCache.has(key)){
    const c=ramp(palette).map(rgbOf);
    const lut=new Uint32Array(64);
    for(let i=0;i<64;i++){
      let v=i/63;
      if(levels)v=Math.round(v*(levels-1))/(levels-1);
      const f=v*4,a=Math.min(3,Math.floor(f)),t=f-a;
      const ch=n=>Math.round(c[a][n]*(1-t)+c[a+1][n]*t);
      lut[i]=rgba(ch(0),ch(1),ch(2));
    }
    lutCache.set(key,lut);
  }
  return lutCache.get(key);
}

/* five steps per material: deep shadow, shadow, local color, light, rim */
const RAMPS={
  skin:  "#5f5069 #968896 #d2c4be #ebe1d9 #fcf7f0",
  hair:  "#3a3350 #6a627c #a49cab #cfc7d0 #f1ecf1",
  hood:  "#1f1b2e #3a3550 #5d5770 #87809a #c9c6da",
  cloak: "#1c1829 #353047 #565068 #7d768c #c3bfd2",
  tunic: "#19151f #2c2734 #433c4b #5e5668 #968ea4",
  pants: "#151220 #262232 #39344a #524c63 #8e89a0",
  boot:  "#130f17 #28222c #403846 #5c5363 #9c92a6",
  wrap:  "#433b50 #6f6678 #a1979c #c7beb9 #ece6dc",
  scarf: "#443e58 #746d88 #a8a2b6 #ccc6d4 #f3f0f6",
  blade: "#33344a #61667f #9ba1b6 #d3d7e4 #ffffff",
  hilt:  "#110e14 #231f29 #37313e #514a59 #887f92",
  axe:   "#020204 #06050a #0d0b13 #1b1824 #77748e",
  shield:"#6a6377 #a59ea6 #ddd5c8 #f4eee2 #ffffff",
  metal: "#2a2b3c #4f536a #868ca2 #c1c6d6 #ffffff",
  face:  "#07050c #0b0811 #130f1d #211a2e #3a3047",
  mask:  "#756d80 #a9a2ac #ded7cf #f3eee6 #ffffff",
  ink:   "#07050b #0f0b16 #17121f #231c30 #3b3350",
  wood:  "#211b22 #403842 #625866 #877c89 #bcb1bd",
  sCloak:"#09070e #141019 #211d2c #342e44 #928caa",
  sFur:  "#221c2a #3f3748 #655b6c #8a7f8f #c9c0cc",
  sTunic:"#100c15 #1e1a25 #302a38 #473f51 #8a8298",
  sHair: "#07050c #100c17 #1b1727 #2e2940 #847da0",
  glass: "#4a4458 #877f8c #d9cfbd #f4ead6 #fffaf0"
};
const MAT_NAMES=Object.keys(RAMPS);
const MAT=Object.fromEntries(MAT_NAMES.map((name,i)=>[name,i]));
const INK="#120e1b",BONE="#f3ecdd";

/* material ramps for the chosen palette and bit depth */
const colorCache=new Map();
function colorsFor(palette,levels){
  const key=palette+":"+levels;
  if(!colorCache.has(key)){
    const lut=lutFor(palette,levels),plain=palette===INK_PALETTE&&!levels;
    const memo=new Map();
    const t=h=>{
      let v=memo.get(h);
      if(v===undefined){v=pack(h);if(!plain)v=lut[Math.round(lumaOf(v)*63)];memo.set(h,v)}
      return v;
    };
    const mats=MAT_NAMES.map(name=>RAMPS[name].split(" ").map(t));
    colorCache.set(key,{mats,t,ink:t(INK),bone:t(BONE),lut,plain,levels,palette});
  }
  return colorCache.get(key);
}
/* repaint a finished picture (used for scenery); empty pixels stay empty */
function repaint(data,W,pal){
  if(pal.plain)return;
  const lut=pal.lut;
  if(pal.levels===2){
    const dark=lut[0],light=lut[63];
    for(let i=0;i<data.length;i++){
      if(!data[i])continue;
      const x=i%W,y=(i/W)|0;
      data[i]=lumaOf(data[i])+(BAYER[y&3][x&3]/16-.47)*.4>.4?light:dark;
    }
  }else for(let i=0;i<data.length;i++)if(data[i])data[i]=lut[Math.round(lumaOf(data[i])*63)];
}
