// Placeholder sound for Gray Hollow, made from nothing but arithmetic: node sounds.js
// Writes godot/audio/*.wav (22.05 kHz, mono, 16-bit). Every one is meant to be replaced.
const fs=require("fs"),path=require("path");
const out=path.resolve(__dirname,"../../../godot/audio"),RATE=22050;
fs.mkdirSync(out,{recursive:true});
let seed=7;
const rnd=()=>{seed=(seed*1664525+1013904223)>>>0;return seed/4294967296*2-1};
const TAU=Math.PI*2;

/* moving and fighting are written by godot/tools/make_sounds_feel.py now: not over its sounds (the rest is
   still worked out in the same order, so the noise in every other sound is as it was) */
const FEEL=new Set(["hit","heavy","parry","hurt","swing","dodge","jump","land","step"]);
function save(name,samples,gain){
  if(FEEL.has(name))return;
  let peak=0;for(const v of samples)peak=Math.max(peak,Math.abs(v));
  const k=(gain===undefined?.85:gain)/(peak||1),data=Buffer.alloc(samples.length*2);
  for(let i=0;i<samples.length;i++)data.writeInt16LE(Math.round(Math.max(-1,Math.min(1,samples[i]*k))*32767),i*2);
  const h=Buffer.alloc(44);
  h.write("RIFF",0);h.writeUInt32LE(36+data.length,4);h.write("WAVEfmt ",8);h.writeUInt32LE(16,16);h.writeUInt16LE(1,20);h.writeUInt16LE(1,22);
  h.writeUInt32LE(RATE,24);h.writeUInt32LE(RATE*2,28);h.writeUInt16LE(2,32);h.writeUInt16LE(16,34);h.write("data",36);h.writeUInt32LE(data.length,40);
  fs.writeFileSync(path.join(out,name+".wav"),Buffer.concat([h,data]));
  console.log(name.padEnd(10),(samples.length/RATE).toFixed(2)+" s");
}
const buf=sec=>new Float32Array(Math.round(sec*RATE));
/* a one-pole low-pass, in place */
function lowpass(a,hz){const k=1-Math.exp(-TAU*hz/RATE);let y=0;for(let i=0;i<a.length;i++){y+=(a[i]-y)*k;a[i]=y}return a}
function highpass(a,hz){const lp=lowpass(Float32Array.from(a),hz);for(let i=0;i<a.length;i++)a[i]-=lp[i];return a}
const noise=(sec,env)=>{const a=buf(sec);for(let i=0;i<a.length;i++)a[i]=rnd()*env(i/RATE,i/a.length);return a};
function add(dst,src,at,gain){const o=Math.round(at*RATE);for(let i=0;i<src.length&&o+i<dst.length;i++)dst[o+i]+=src[i]*(gain===undefined?1:gain)}
/* the same, but what runs off the end comes back in at the start, so a loop has no seam */
function addWrap(dst,src,at,gain){const o=Math.round(at*RATE);for(let i=0;i<src.length;i++)dst[(o+i)%dst.length]+=src[i]*(gain===undefined?1:gain)}
function tone(sec,hz,decay,shape){const a=buf(sec);for(let i=0;i<a.length;i++){const t=i/RATE;a[i]=(shape?shape(TAU*hz*t):Math.sin(TAU*hz*t))*Math.exp(-t*decay)}return a}

/* ---- the village bell: a cracked one, so its partials sit a little wrong ---- */
function bell(sec,base,crack){
  const a=buf(sec);
  const parts=[[.56,1,.9],[.92,.7,1.2],[1.19,.9,1.6],[1.71,.5,2.2],[2,.62,2.6],[2.74,.4,3.4],[3.76,.24,4.6],[5.4,.14,6.5]];
  for(const [ratio,amp,decay] of parts){
    const hz=base*ratio*(1+crack*(ratio>1.5?.013:-.006));
    for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*hz*t+ratio)*amp*Math.exp(-t*decay)*(1+.25*crack*Math.sin(TAU*7.3*t))}
  }
  add(a,highpass(noise(.03,(t,u)=>1-u),1800),0,.5); /* the clapper */
  return a;
}
save("bell",bell(2.6,196,1));

/* ---- blows ---- */
{
  const a=buf(.14);add(a,lowpass(noise(.12,(t,u)=>Math.pow(1-u,2)),2600),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(220-900*t)*t)*Math.exp(-t*34)*.8}
  save("hit",a,.7);
}
{
  const a=buf(.34);add(a,lowpass(noise(.3,(t,u)=>Math.pow(1-u,1.6)),1500),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(120-170*t)*t)*Math.exp(-t*13)*1.4}
  save("heavy",a,.9);
}
{
  const a=buf(.5);
  for(const [hz,amp,decay] of [[1760,1,9],[2637,.7,12],[3520,.4,16],[5274,.2,22]])add(a,tone(.5,hz,decay),0,amp);
  add(a,highpass(noise(.02,(t,u)=>1-u),3000),0,.8);
  save("parry",a,.75);
}
{
  const a=buf(.3);add(a,lowpass(noise(.25,(t,u)=>Math.pow(1-u,2)),900),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(95-120*t)*t)*Math.exp(-t*15)*1.5}
  save("hurt",a,.8);
}
/* ---- cloth and air ---- */
const whoosh=(sec,lo,hi,curve)=>{const a=noise(sec,(t,u)=>Math.pow(Math.sin(Math.PI*u),curve||1.5));return highpass(lowpass(a,hi),lo)};
save("swing",whoosh(.16,500,3200),.45);
save("dodge",whoosh(.24,300,1800,1),.5);
save("jump",whoosh(.1,400,1500,1),.3);
{const a=lowpass(noise(.09,(t,u)=>Math.pow(1-u,2.4)),500);save("land",a,.4)}
{const a=lowpass(noise(.05,(t,u)=>Math.pow(1-u,3)),700);save("step",a,.16)}
/* ---- small good things ---- */
{const a=buf(1.1);add(a,tone(1,659,4.5),0,.7);add(a,tone(.9,988,5),.11,.6);add(a,tone(.9,1319,6),.11,.2);save("lantern",a,.5)}
{const a=buf(.9);add(a,tone(.8,784,5),0,.6);add(a,tone(.8,1175,5.5),.12,.6);save("heal",a,.4)}
/* lifting the axe: one low string, alone */
{const a=buf(2.4);for(const [hz,amp] of [[73.4,1],[110,.5],[146.8,.3]])add(a,tone(2.4,hz,1.4,x=>Math.sin(x)+.25*Math.sin(2*x)),0,amp);save("axe",lowpass(a,900),.6)}
/* the red flash: thin and fast, like a blade passing, with nothing after it */
{
  const a=buf(.32);
  add(a,highpass(noise(.3,(t,u)=>Math.pow(1-u,3)),2400),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(2400-5200*t)*t)*Math.exp(-t*20)*.6}
  save("slash",a,.6);
}
/* the first drop of red: a single clear note that keeps ringing */
{
  const a=buf(3.2);
  for(const [hz,amp,decay] of [[880,1,1.1],[1760,.4,1.6],[2640,.18,2.2],[1318.5,.3,1.4]])add(a,tone(3.2,hz,decay),0,amp);
  for(let i=0;i<a.length;i++)a[i]*=1+.06*Math.sin(TAU*5*i/RATE);
  save("spark",a,.6);
}

/* ---- training with Sable: a small warm tune that loops (it has to stop dead when the color comes) ---- */
{
  const beat=60/104,bars=8,len=bars*3*beat,a=buf(len);
  const midi=n=>440*Math.pow(2,(n-69)/12);
  const pluck=(n,sec,bright)=>{const hz=midi(n),t=buf(sec);for(let i=0;i<t.length;i++){const x=TAU*hz*i/RATE,e=Math.exp(-i/RATE*(3.2+bright));t[i]=(Math.sin(x)+.42*Math.sin(2*x)*e+.2*Math.sin(3*x)*e*e)*e}return t};
  /* D dorian, in three: a rocking bass and a tune that climbs and comes home */
  const bass=[50,57,62, 48,55,60, 46,53,58, 45,52,57, 50,57,62, 48,55,60, 43,50,55, 45,52,57];
  bass.forEach((n,i)=>addWrap(a,pluck(n,1.6,.4),i*beat,i%3===0?.7:.36));
  const tune=[[0,69,2],[2,72,1],[3,74,2],[5,72,1],[6,77,1.5],[7.5,76,.5],[8,74,1],[9,72,3],
              [12,69,2],[14,72,1],[15,74,2],[17,76,1],[18,74,1],[19,72,1],[20,69,1],[21,71,1],[22,67,1],[23,69,1]];
  for(const [at,n,dur] of tune)addWrap(a,pluck(n,dur*beat+1.1,1.4),at*beat,.62);
  for(const [at,n] of [[2.5,81],[8.5,79],[14.5,81],[20.5,76]])addWrap(a,pluck(n,1,3),at*beat,.16);
  save("tune",lowpass(a,5200),.5);
}
/* ---- wind over the village, looping ---- */
{
  const len=7,n=Math.round(len*RATE),a=new Float32Array(n),raw=lowpass(noise(len+1,()=>1),420);
  /* fold the extra second back over the start so the ends meet */
  const fade=RATE;
  for(let i=0;i<n;i++){
    const t=i/RATE,gust=.55+.3*Math.sin(TAU*t/len)+.15*Math.sin(TAU*3*t/len+1);
    let v=raw[i];
    if(i<fade){const u=i/fade;v=v*u+raw[n+i]*(1-u)}
    a[i]=v*gust;
  }
  save("wind",highpass(a,90),.22);
}

/* ================= the Red Kingdom ================= */
/* a cut turned aside: steel on a haft, or on the bell */
{
  const a=buf(.3);
  for(const [hz,amp,decay] of [[1320,1,16],[2110,.6,20],[3170,.3,26]])add(a,tone(.3,hz,decay),0,amp);
  add(a,highpass(noise(.03,(t,u)=>1-u),2400),0,.9);
  save("glance",a,.6);
}
/* a war beast blowing before it runs: wet, low, short */
{
  const a=buf(.5);
  add(a,lowpass(noise(.45,(t,u)=>Math.pow(Math.sin(Math.PI*u),.6)*(1+.5*Math.sin(TAU*31*t))),520),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(78-40*t)*t)*Math.exp(-t*7)*.6}
  save("snort",highpass(a,60),.7);
}
/* one hoof on packed earth */
{const a=buf(.1);add(a,lowpass(noise(.08,(t,u)=>Math.pow(1-u,2.2)),420),0,1);for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(110-500*t)*t)*Math.exp(-t*45)*1.2}save("hoof",a,.6)}
/* a great weight meeting a wall, or the ground */
{
  const a=buf(.6);
  add(a,lowpass(noise(.55,(t,u)=>Math.pow(1-u,1.4)),900),0,1);
  add(a,highpass(noise(.2,(t,u)=>Math.pow(1-u,3)),1800),.01,.5);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(70-60*t)*t)*Math.exp(-t*6)*1.6}
  save("crash",a,.95);
}
{
  const a=buf(.45);
  add(a,lowpass(noise(.3,(t,u)=>Math.pow(1-u,2)),300),0,1);
  for(let i=0;i<a.length;i++){const t=i/RATE;a[i]+=Math.sin(TAU*(58-30*t)*t)*Math.exp(-t*9)*1.8}
  save("thud",a,.9);
}
/* the winch: dry wood taking a strain, one pull */
{
  const a=buf(.34);
  for(let i=0;i<a.length;i++){
    const t=i/RATE,rate=38+70*t,saw=((t*rate)%1)*2-1;
    a[i]=saw*Math.sin(TAU*(340+180*t)*t)*Math.pow(Math.sin(Math.PI*Math.min(1,t/.34)),.7);
  }
  save("creak",lowpass(a,2400),.4);
}
/* the string let go */
{
  const a=buf(.4);
  for(const [hz,amp,decay] of [[146,1,9],[293,.5,12],[588,.25,18]])add(a,tone(.4,hz,decay,x=>Math.sin(x)+.3*Math.sin(3*x)),0,amp);
  add(a,highpass(noise(.05,(t,u)=>Math.pow(1-u,2)),1500),0,.8);
  save("twang",a,.7);
}
{const a=highpass(noise(.05,(t,u)=>Math.pow(1-u,3)),1800);for(let i=0;i<a.length;i++)a[i]+=Math.sin(TAU*900*i/RATE)*Math.exp(-i/RATE*80)*.5;save("tick",a,.4)}
/* a great cloth catching the air */
{
  const a=buf(.5);
  add(a,highpass(lowpass(noise(.5,(t,u)=>Math.pow(Math.sin(Math.PI*u),.8)*(.6+.4*Math.sin(TAU*14*t))),1700),180),0,1);
  add(a,highpass(noise(.04,(t,u)=>1-u),900),.3,.9);
  save("cloth",a,.6);
}
/* a seal giving way: a crack, then something let out */
{
  const a=buf(1.2);
  add(a,highpass(noise(.08,(t,u)=>Math.pow(1-u,2)),700),0,1);
  for(const [hz,amp,decay] of [[392,.6,3.2],[587,.5,3.6],[880,.3,4.4]])add(a,tone(1.1,hz,decay),.05,amp);
  save("seal",a,.6);
}
/* the red coming back: a low swell that rises and does not resolve */
{
  const a=buf(4.2);
  for(let i=0;i<a.length;i++){
    const t=i/RATE,env=Math.pow(Math.sin(Math.PI*Math.min(1,t/4.2)),.8);
    a[i]=(Math.sin(TAU*55*t)+.7*Math.sin(TAU*82.4*t+.4)+.5*Math.sin(TAU*(110+3*t)*t)+.3*Math.sin(TAU*116.5*t))*env*(1+.15*Math.sin(TAU*4.4*t));
  }
  add(a,lowpass(noise(4.2,(t,u)=>Math.sin(Math.PI*u)*.5),260),0,.6);
  save("swell",a,.75);
}
/* the field: wind with nothing to stop it, and far off, engines that never stopped. Loops. */
{
  const len=9,n=Math.round(len*RATE),a=new Float32Array(n),raw=lowpass(noise(len+1,()=>1),300),fade=RATE;
  for(let i=0;i<n;i++){
    const t=i/RATE,gust=.5+.3*Math.sin(TAU*t/len)+.2*Math.sin(TAU*2*t/len+2);
    let v=raw[i];
    if(i<fade){const u=i/fade;v=v*u+raw[n+i]*(1-u)}
    a[i]=v*gust;
  }
  /* three far blows, unevenly spaced, the same every nine seconds */
  for(const [at,g] of [[1.1,.5],[4.3,.36],[6.9,.44]]){
    const th=buf(1.2);
    for(let i=0;i<th.length;i++){const t=i/RATE;th[i]=Math.sin(TAU*(44-12*t)*t)*Math.exp(-t*4)}
    addWrap(a,lowpass(th,160),at,g);
  }
  save("field",highpass(a,40),.3);
}

/* ======== the Golden Sanctum ========
   Glass, brass and slow chimes. Appended after everything else so that no sound above is changed by it
   (the noise generator is one long sequence). Nobody has listened to any of this. */
/* a socket lights: bright glass, a fifth and an octave over it, ringing out */
{
  const a=buf(1.2);
  for(const [hz,amp,decay] of [[1568,1,4.2],[2349,.55,5.5],[3136,.4,7],[4698,.18,10]])add(a,tone(1.2,hz,decay),0,amp);
  add(a,highpass(noise(.015,(t,u)=>1-u),4000),0,.5);
  save("chime",a,.6);
}
/* a socket goes dark: the same glass, lower and soon over */
{
  const a=buf(.6);
  for(const [hz,amp,decay] of [[784,1,9],[1175,.5,12]])add(a,tone(.6,hz,decay),0,amp);
  save("chime_dull",lowpass(a,2200),.4);
}
/* a beam running: a low steady hum with a slow beat in it. Loops (every part has a whole number of cycles in the three seconds) */
{
  const a=buf(3);
  for(let i=0;i<a.length;i++){
    const t=i/RATE;
    a[i]=Math.sin(TAU*110*t)*.8+Math.sin(TAU*111*t)*.5+Math.sin(TAU*165*t)*.3+Math.sin(TAU*220*t)*.18+Math.sin(TAU*330*t)*.06*(.5+.5*Math.sin(TAU*t/3));
  }
  save("hum",a,.3);
}
/* machines running: a low rumble, and teeth meeting at a steady count with a chain rattling over them. Loops. */
{
  const len=2,n=Math.round(len*RATE),a=new Float32Array(n),raw=lowpass(noise(len+.5,()=>1),180),fade=Math.round(.25*RATE);
  for(let i=0;i<n;i++){let v=raw[i];if(i<fade){const u=i/fade;v=v*u+raw[n+i]*(1-u)}a[i]=v*.9}
  for(let k=0;k<8;k++){
    const th=buf(.09);add(th,highpass(noise(.06,(t,u)=>Math.pow(1-u,2.4)),700),0,.8);
    for(let i=0;i<th.length;i++){const t=i/RATE;th[i]+=Math.sin(TAU*(150-300*t)*t)*Math.exp(-t*50)*(k%4===0?1.3:.7)}
    addWrap(a,th,k*len/8,.8);
  }
  for(const at of [.31,.62,1.37]){const ch=buf(.3);for(let j=0;j<5;j++)add(ch,tone(.1,2100+j*430,38),j*.045,.2);addWrap(a,highpass(ch,1500),at,.5)}
  save("gears",a,.35);
}
/* the acolyte's censer: a chain's clink */
{
  const a=buf(.35);
  for(const [hz,amp,decay] of [[2100,1,22],[3300,.6,30],[4700,.35,40],[6100,.2,50]])add(a,tone(.35,hz,decay),0,amp);
  add(a,highpass(noise(.01,(t,u)=>1-u),3000),0,.6);
  save("clink",a,.5);
}
/* the Cog venting steam */
{
  const a=noise(.6,(t,u)=>Math.pow(Math.sin(Math.PI*Math.min(1,u*1.4)),1.2)*Math.pow(1-u,.6));
  save("hiss",highpass(lowpass(a,7500),2200),.5);
}
/* the lens-eye's cue: a tone rising over the .38 s that its ring takes to close */
{
  const a=buf(.42);
  for(let i=0;i<a.length;i++){
    const t=i/RATE,u=Math.min(1,t/.38),f=500+1100*u*u,env=Math.pow(Math.sin(Math.PI*Math.min(1,t/.42)),.7);
    a[i]=(Math.sin(TAU*f*t)+.3*Math.sin(TAU*2*f*t))*env;
  }
  save("rise",a,.5);
}
/* a moth's wings, flaring */
{
  const a=noise(.32,(t,u)=>Math.pow(Math.sin(Math.PI*u),1.5)*(.5+.5*Math.sin(TAU*38*t)));
  save("flutter",highpass(lowpass(a,4200),1400),.4);
}
/* the music: a slow, sparse set of chimes over a very low note, for fourteen seconds, the same every time and with no seam (what rings
   past the end comes back in at the start). It is quiet in the dead halls and swells in the lit ones (main.gd turns it up and down). */
{
  const len=14,a=buf(len);
  for(let i=0;i<a.length;i++)a[i]=Math.sin(TAU*(1029/len)*i/RATE)*.22+Math.sin(TAU*(1543/len)*i/RATE)*.1;      // a low D, and its fifth: both a whole number of cycles in fourteen seconds
  const notes=[[0,587],[1.9,880],[3.6,698],[6.1,784],[7.4,1175],[9.3,698],[10.8,880],[12.2,587]];    // D F G A C, high up, in no hurry
  for(const [at,hz] of notes){
    const ch=buf(3.4);
    for(const [r,amp,decay] of [[1,1,1.5],[2.01,.4,2.2],[3.02,.18,3.4]])add(ch,tone(3.4,hz*r,decay),0,amp);
    addWrap(a,ch,at,.5);
  }
  save("chimes",a,.5);
}
