// Iris's clips, shared by every stage's bake so she moves the same wherever she is.
// Their lengths match the timings in godot/sim.gd, one frame per game tick.
//   require("./iris-clips")(B, "iris_", look, true)    heavy: she has the axe
module.exports=function(B,prefix,look,heavy){
  look=Object.assign({},look,{runScarf:true}); // her scarf is the game's own, simulated as she moves
  const {S,sel,bake,Z}=B,{pick,clamp}=S;
  const idleK=pick(sel,"idle"),runK=pick(sel,"run"),J=pick(sel,"jump"),L=pick(sel,"light"),H=pick(sel,"heavy"),PK=pick(sel,"parry"),D=pick(sel,"dodge"),HK=pick(sel,"hurt");
  /* the user (2026-12-09): the sword is held more sharply, pointed up a little from where it hung */
  const UP=p=>{p.w+=p.w<0?1.2:.95;return p};
  const IDLE0=UP(Z(idleK[0][1])),IDLE1=UP(Z(idleK[1][1]));
  const withLift=(p,src)=>Object.assign(Z(p),{lift:src.y||0});
  const TWIST=69.115; /* the scarf's twisting repeats every this many ticks; loops are timed to whole turns */
  const C=(name,keys,start,o)=>bake(prefix+name,look,keys,start,o);
  C("idle",[[32.75,IDLE0],[32.75,IDLE1],[32.75,IDLE0],[32.75,IDLE1]],null,{loop:1,twist:2*TWIST/131});
  const run=[];for(let r=0;r<4;r++)for(const k of runK)run.push([7,UP(Z(k[1]))]);
  C("run",run,null,{loop:1,vel:2.3,twist:2*TWIST/112});
  C("air",[[20,withLift(J[1][1],J[1][1])],[22,withLift(J[2][1],J[2][1])],[20,withLift(J[3][1],J[3][1])]],withLift(J[0][1],{}),{lift:1,vel:.6}); // twice the pictures between rise and fall: the game picks one by how fast she moves
  /* a second jump: the knees come up and in, held through the top of the arc, and let go for the fall */
  const tuck=Z({air:1,lean:.28,head:-.06,fl:1.5,fk:-2.5,bl:1.15,bk:-2.4,fa:1.4,fe:.3,ba:1,be:.4,w:-.3,flare:1}),tuck2=Object.assign({},tuck,{fl:1.62,bl:1.3,lean:.22});
  C("tuck",[[5,tuck],[12,tuck2],[9,withLift(J[3][1],J[3][1])]],withLift(J[2][1],J[2][1]),{lift:1,vel:1.2});
  C("land",[[4,Z(J[4][1])],[8,IDLE0]],Z(J[3][1]));
  C("light1",[[4,Z(L[0][1])],[4,Z(L[1][1]),1],[5,Z(L[2][1])],[6,IDLE0]],IDLE0);
  const coil=Z(Object.assign({},L[2][1],{fa:.25,w:0,c:.34})),up=Z(L[3][1]),upEnd=Z(Object.assign({},L[3][1],{fa:2.75,w:3.5}));
  C("light2",[[4,coil],[4,up,1],[5,upEnd],[6,IDLE0]],Z(L[2][1]));
  C("light3",[[7,Z(L[4][1])],[5,Z(L[5][1]),1],[8,Z(L[6][1])],[10,IDLE0]],up);
  /* the shield is up for the 14 ticks in which it turns a blow aside, and takes 14 more to come down */
  C("parry",[[3,Z(PK[1][1])],[4,Z(PK[2][1]),1],[3,Z(PK[2][1])],[4,Z(PK[3][1])],[14,IDLE0]],IDLE0,{move:"parry"});
  C("parry_hit",[[5,Z(PK[3][1]),1],[9,IDLE0]],Z(PK[2][1]),{move:"parry"});
  /* the picked hop: a short safe step back that leaves the ground */
  const Zy=p=>Object.assign(Z(p),{y:p.y||0});
  C("dodge_back",[[3,Zy(D[1][1])],[9,Zy(D[2][1])],[6,Zy(D[3][1])]],IDLE0,{vel:-2.6,hop:1});
  C("dodge_fwd",[[3,Z({c:.55,lean:.45})],[9,Z({air:1,lean:.72,flare:1,fl:-.5,bl:-1,fk:-.4,fa:-1.2,ba:-1.4,w:-1.4,c:.2})],[6,Z({c:.6,lean:.3})]],IDLE0,{vel:4.4});
  C("hurt",[[5,Z(HK[3][1])],[11,Z(HK[4][1])],[8,IDLE0]],IDLE0,{vel:-2});
  const down=Z({c:1.15,lean:.9,head:.55,fa:.1,fe:.1,w:.1});
  C("dead",[[10,Z(HK[3][1])],[14,down],[36,down]],IDLE0,{alpha:(t,n)=>clamp((n-4-t)/26)});
  /* against a wall: one hand high on the stone, knees up, sliding */
  const cling=Z({air:1,lean:.16,head:-.12,fa:2.35,fe:.25,ba:1.5,be:.7,fl:1.15,fk:-1.7,bl:.5,bk:-1.25,w:-.5,flare:.35});
  C("cling",[[14,Object.assign({},cling,{fa:2.2,fl:1.05})],[14,cling]],cling,{loop:1});
  /* down on one knee, a hand out: to the axe, and later to the fallen banner */
  const kneel=Z({c:.98,lean:.72,fa:.95,fe:.1,w:.5,head:.32});
  C("kneel",[[16,kneel],[24,Object.assign({},kneel,{head:.4})]],IDLE0);

  /* ---------- the moves of 2026-12-09: slide, air dash, vault, rising cut, plunge, air chain, riposte ----------
     Lengths are the rule frames in godot/sim_next.gd (startup + active + recovery). A key's trail
     flag (the third entry) marks the active frames, as the ground cuts carry it. The figure never
     travels inside a clip: the rules move her. o.path gives the cloth the motion instead, so the
     scarf streams against the real move; o.drop draws the figure lower where the rig's fixed hip
     height in the air would put the blade or the hands in the wrong place. */
  const BELOW=30;                                   /* rows of canvas under the feet for clips shown in the air */
  const AIR=-120;                                   /* the cloth of an air clip is simulated well clear of the floor */
  /* sword clips: the mark is the blade's tip. On the ground the ground line is a hard edge for the
     picture, so a tip that skims under it is marked where it meets it, as headMark does for the axe */
  const tipAir=(P,lk)=>S.swingPoint(P,lk,false).tip,tip=(P,lk)=>{const q=tipAir(P,lk);return [q[0],Math.min(0,q[1])]};
  const G=0.33;                                     /* her fall, per tick, for the cloth's arcs */
  const decay=(v,k)=>tm=>tm<0?v*tm:v*(1-Math.pow(k,tm))/(1-k);   /* a speed that falls off by k a tick */
  const A=p=>Z(Object.assign({air:1},p));
  const fly=Z(J[2][1]);
  /* the slide: feet first on one hip under the blow, the blade laid flat behind along the ground.
     Her body stays below the slide's 16 px (the hood's crown at about 18) from frame 2 to 20, so
     the figure never rises through a blow it is passing under. With the axe, its slung head stands
     up behind her shoulders: the guide's renderer always slings it upright. */
  const lowA=Z({lean:-1.22,c:.12,head:.32,fl:1.4,fk:-.05,bl:1.4,bk:-2.6,fa:-1.15,fe:.1,ba:-1.45,be:.3,w:-1.45,flare:1.2});
  const lowB=Z({lean:-1.15,c:.15,head:.3,fl:1.32,fk:-.1,bl:1.32,bk:-2.5,fa:-1.05,fe:.15,ba:-1.35,be:.35,w:-1.35,flare:1.1});
  const fold=Z({c:.5,lean:-.3,fl:.6,fk:-.5,bl:-.2,bk:-.8,fa:-.8,w:-1,ba:-.9,flare:1});
  C("slide",[[2,lowA],[18,lowB],[2,Z({c:.7,lean:.25,fl:.5,bl:-.3,fa:-.4,w:-.6,flare:.8})],[2,Z({c:.35,lean:.15,flare:.6})]],
    fold,{path:tm=>[tm<0?2.3*tm:3*tm,0]});
  /* the low body the slide's attacks begin from: part way between its two keys */
  const lowMid=Object.assign({},lowA,{lean:-1.16,c:.15});
  /* the slide's sweeping cut: still low, a flat cut at shin height in front, then up to a crouch */
  C("slide_cut",[[2,Z({lean:-.75,c:.3,head:.25,fl:1.25,fk:-.15,bl:1.1,bk:-2.2,fa:.2,fe:.25,w:-.3,ba:-1.3,be:.3,flare:1.1})],
    [6,Z({lean:-.45,c:.42,head:.15,fl:1.15,fk:-.3,bl:.9,bk:-2,fa:1.3,fe:0,w:1.6,ba:-1.4,be:.2,flare:1.1}),1],
    [6,Z({c:.62,lean:.3,fl:.55,fk:-.4,bl:-.3,bk:-.6,fa:1.15,fe:.1,w:1.25,ba:-.9,flare:.8})],
    [6,Z({c:.55,lean:.3,fl:.35,bl:-.3,fa:.9,fe:.15,w:.9,ba:-.6,flare:.5})]],lowMid,{mark:tip,path:tm=>[decay(3,.9)(tm),0]});

  /* the air dash, one picture for each way. Its burst begins tucked, then she is stretched along the line she flies.
     Its last four frames ease toward the air clip's middle picture (the jump key the air clip passes at
     about its frame 14), so the dash ends in the picture that follows it, not with a cut */
  const tuckD=A({c:.2,lean:.3,fl:1.1,fk:-1.7,bl:.7,bk:-1.6,fa:-.5,fe:.4,ba:-.7,be:.4,w:-.9,flare:1});
  const streak=A({lean:.95,c:.2,fl:-.5,fk:-.4,bl:-1,bk:-.4,fa:-1.3,fe:-.1,ba:-1.5,be:0,w:-1.5,flare:1.3,head:-.15});
  C("dash",[[1,A({c:.3,lean:.45,fl:.9,fk:-1.5,bl:.4,bk:-1.3,fa:-.8,ba:-1,w:-1.1,flare:1.1})],[1,streak],
    [4,Object.assign({},streak,{lean:1,fl:-.55,bl:-1.05,fa:-1.35,w:-1.55})],[4,fly]],
    tuckD,{path:tm=>[tm<0?2.3*tm:5*tm,AIR]});
  const pushed=A({lean:-.42,head:-.1,c:.1,fl:.9,fk:-.35,bl:.5,bk:-.7,fa:.35,fe:.25,w:.45,ba:1.4,be:.35,shield:1,flare:.5});
  C("dash_back",[[1,A({lean:-.2,c:.15,fl:.6,fk:-.9,bl:.2,bk:-1,fa:.3,fe:.3,w:.4,ba:1.1,be:.6,shield:1,flare:.4})],[1,pushed],
    [4,Object.assign({},pushed,{lean:-.46,fl:.95,bl:.55,ba:1.45})],[4,Object.assign({},fly,{shield:1})]],
    Object.assign({},tuckD,{shield:1}),{path:tm=>[tm<0?1.5*tm:-5*tm,AIR]});
  const upward=A({lean:-.05,head:-.38,fa:3,fe:.05,w:3.1,ba:-.35,be:.25,fl:.08,fk:-.12,bl:-.06,bk:-.15,flare:.2});
  C("dash_up",[[1,A({c:.1,lean:.1,head:-.15,fl:.7,fk:-1.1,bl:.3,bk:-.9,fa:2.3,fe:.3,w:2.7,ba:-.4,be:.3,flare:.5})],[1,upward],
    [4,Object.assign({},upward,{fa:3.05,w:3.16,head:-.33})],[4,fly]],
    tuckD,{path:tm=>[0,AIR+(tm<0?0:-4*tm)]});
  const downward=A({lean:.4,head:.15,fl:1.2,fk:-1.6,bl:.9,bk:-1.5,fa:.75,fe:.2,w:.3,ba:-.6,be:.4,flare:1});
  C("dash_down",[[1,A({lean:.25,fl:1,fk:-1.4,bl:.7,bk:-1.3,fa:.9,fe:.3,w:.6,ba:-.5,be:.4,flare:.8})],[1,downward],
    [4,Object.assign({},downward,{lean:.43,fl:1.25,w:.25})],[4,fly]],
    tuckD,{path:tm=>[0,AIR+(tm<0?0:5*tm)]});
  /* the dash's cut: drawn back across her body, a wide level arc, carried through and up */
  C("dash_cut",[[2,A({lean:.7,c:.1,sq:.6,fl:-.3,fk:-.5,bl:-.9,bk:-.5,fa:-1.1,fe:0,w:-1.3,ba:-1.2,be:.2,flare:1.2})],
    [6,A({lean:.6,fl:-.4,fk:-.5,bl:-1,bk:-.4,fa:1.5,fe:0,w:1.7,ba:-1.3,be:.1,flare:1.2}),1],
    [5,A({lean:.2,fl:.9,fk:-1.3,bl:.5,bk:-1.2,fa:2.4,fe:.1,w:3,ba:-.8,be:.3,flare:.9})],
    [5,A({lean:.1,fl:.7,fk:-1,bl:.2,bk:-.9,fa:2.2,fe:.15,w:2.8,ba:-.6,be:.4,flare:.6})]],streak,
    {mark:tipAir,below:BELOW,path:tm=>[decay(5,.85)(tm),AIR+(tm<0?0:.5*G*tm*tm)]});

  /* the vault: a hand-plant. She comes over the corner with her knees tucked up to her chest and her
     hands down on the top, the sword laid back along her arm. Her body stays above the edge, never
     hung below it, so the vault carries on from the jump without stopping. The rules raise her feet
     to the top over frames 0 to 5; o.drop draws those frames lower by just enough that her front
     hand stays on the corner of a 12 px rise (the house and the palisade are 8 to 13), and the view
     moves it the last few pixels for other rises. The mark is that hand. From frame 6 she stands */
  const plantA=A({lean:.6,head:-.2,fa:.1,fe:.1,w:3.5,ba:.05,be:.1,fl:1.6,fk:-2.3,bl:1,bk:-2,flare:.6});
  const plantB=A({lean:.7,head:-.2,fa:0,fe:.3,w:3.5,ba:-.05,be:.3,fl:1.9,fk:-2.5,bl:1.4,bk:-2.4,flare:.6});
  const overA=A({lean:.55,head:-.1,fa:-.25,fe:.35,w:3.3,ba:-.3,be:.35,fl:1.6,fk:-2.4,bl:1.2,bk:-2.3,flare:.6});
  const crouchG=Z({c:.45,lean:.45,head:-.05,fa:.1,fe:.4,w:2.6,ba:-.1,be:.4,fl:1.2,fk:-1.9,bl:.6,bk:-1.6,flare:.7});
  const step=Z({c:.25,lean:.25,fa:.3,fe:.5,w:.9,ba:-.3,be:.5,fl:.75,fk:-1,bl:-.35,bk:-.5,flare:.7});
  const VAULT_RISE=6,VAULT_DRAWN=12,handUp=(P,lk)=>-S.swingPoint(P,lk,false).hand[1];
  C("vault",[[3,plantB],[3,overA],[1,crouchG],[2,Z({c:.35,lean:.35,fa:.5,fe:.4,w:1.6,ba:.2,be:.3,fl:1,fk:-1.3,bl:0,bk:-.8,flare:.8})],[1,step]],plantA,
    {below:BELOW,mark:(P,lk)=>S.swingPoint(P,lk,false).hand,
     drop:(t,P,lk)=>t<VAULT_RISE?Math.max(0,handUp(P,lk)-VAULT_DRAWN*(1-(t+1)/VAULT_RISE)):0,
     path:tm=>tm<0?[0,-40+16-tm]:tm<6?[0,-40+16-16*tm/6]:[Math.min(12,3*(tm-6)),-40]});

  /* the rising cut: crouched with the blade low behind, then up from the ground to over her head */
  C("rising",[[5,Z({c:.55,lean:.3,fa:-.3,fe:.3,w:-.8,ba:-.2,fl:.35,fk:-.2,bl:-.4,bk:-.4,flare:.6})],
    [5,Z({c:0,lean:-.2,head:-.15,fa:2.7,fe:.2,w:3.5,ba:-.6,be:.3,fl:.9,fk:-1.3,bl:-.2,bk:-.3,flare:.9}),1],
    [6,Z({c:.1,lean:-.15,fa:3,fe:.15,w:3.6,ba:-.5,fl:.45,fk:-.6,bl:-.15,bk:-.2,flare:.6})],
    [10,Z({c:.2,lean:.1,fa:1,fe:.4,w:.6,ba:-.1,flare:.3})]],IDLE0,{mark:tip});

  /* the plunge: the sword straight down past her feet. The rig holds the hips at a fixed height in
     the air, which leaves the tip only just under her; o.drop draws her lower as she tucks, so the
     tip goes 14 to 20 px under her feet where the rules' blade reaches */
  const PL=11,dive=Z({fa:.18,fe:0,w:.06,ba:.5,be:.5,lean:.02,fl:1.15,fk:-1.9,bl:.85,bk:-1.8,flare:.7});
  C("plunge",[[3,A({fl:1.6,fk:-2.1,bl:1.6,bk:-2.1,fa:2.9,fe:.4,w:3.3,ba:-.5,be:.4,lean:.1,flare:.8})],
    [4,Object.assign({},dive),1],[8,Object.assign({},dive,{fa:.14,w:.02,fl:1.2,bl:.8,flare:.8})],[8,Object.assign({},dive,{fa:.2,w:.08,fl:1.1,bl:.9})]],fly,
    {mark:tipAir,below:BELOW,drop:t=>PL*Math.min(1,t/3),path:tm=>[0,AIR+(tm<3?Math.max(0,tm)*.5:1.5+5*(tm-3))]});
  C("plunge_end",[[5,A({fa:.9,fe:.4,w:1.4,ba:-.3,be:.4,fl:.6,fk:-.9,bl:.1,bk:-.6,flare:.8})],[5,Z(J[3][1])]],dive,
    {mark:tipAir,below:BELOW,drop:t=>PL*Math.max(0,1-t/8),path:tm=>[0,AIR+5*tm]});
  C("plunge_land",[[2,Z({c:.65,lean:.25,fa:.95,fe:.05,w:1.05,ba:-.4,fl:.3,bl:-.3,flare:.6})],[6,Z({c:.3,lean:.12,fa:.85,fe:.1,w:1,ba:-.2,flare:.4})]],
    Object.assign({},dive,{air:0}),{mark:tip,path:tm=>[0,tm<0?5*tm:0]});
  /* thrown up off the blow, tucked with the blade held clear, then opening out to fall */
  C("bounce",[[3,A({fl:1.5,fk:-1.9,bl:.9,bk:-1.7,fa:1.6,fe:.2,w:2.2,lean:-.1,flare:.6})],[3,Z(J[1][1])],[6,Z(J[3][1])]],dive,
    {drop:t=>8*Math.max(0,1-t/4),below:BELOW,path:tm=>[0,AIR+(tm<0?5*tm:-5.6*tm+.5*G*tm*tm)]});

  /* the chain in the air: the picked Hard Chops, legs tucked */
  const legsT={fl:1.2,fk:-1.7,bl:.5,bk:-1.3};
  const airRaise=A(Object.assign({fa:3,fe:.8,w:3.8,lean:-.1,flare:.6},legsT)),airChop=A(Object.assign({fa:1,fe:.1,w:.8,lean:.3,flare:.9},legsT));
  const airPath={path:tm=>[1.2*tm,AIR+1.5*tm]};
  C("air_light1",[[3,airRaise],[4,airChop,1],[8,A(Object.assign({fa:1.3,fe:.3,w:1.4,lean:.15,flare:.7},legsT))]],fly,Object.assign({mark:tipAir,below:BELOW},airPath));
  C("air_light2",[[3,airRaise],[4,A(Object.assign({fa:1,fe:.1,w:.7,lean:.35,flare:.9},legsT)),1],[8,A(Object.assign({fa:1.3,fe:.3,w:1.3,lean:.15,flare:.7},legsT))]],airChop,Object.assign({mark:tipAir,below:BELOW},airPath));
  C("air_light3",[[5,A(Object.assign({fa:3.3,fe:1,w:4.3,lean:-.2,flare:.6},legsT))],[5,A({fa:.7,fe:.1,w:.3,lean:.6,flare:1,fl:1.3,fk:-1.8,bl:.7,bk:-1.5}),1],
    [6,A({fa:.7,fe:.1,w:.35,lean:.5,flare:.8,fl:1,fk:-1.4,bl:.4,bk:-1.1})],[6,A({fa:1.1,fe:.3,w:1,lean:.2,flare:.6,fl:.4,fk:-.6,bl:-.2,bk:-.6})]],airChop,
    Object.assign({mark:tipAir,below:BELOW},airPath));

  /* the riposte: from behind the shield, the deep last lunge of the guide's Needle Thrusts, straight
     through the foe. The rules turn her round at frame 9 when she has passed it, so the recovery is
     drawn as a pivot: she turns edge-on (sq) and opens out again, which reads either way round */
  const lunge=Z({fa:1.45,fe:0,w:1.5,lean:.75,c:.65,fl:1.2,bl:-1,ba:-1,be:.3,flare:1});
  C("riposte",[[3,Z({shield:1,ba:1.8,be:.3,fa:-.9,fe:2.1,w:1.57,c:.45,lean:.2,fl:.3,bl:-.3,flare:.5})],[6,lunge,1],
    [3,Z({sq:.4,fa:.9,fe:.8,w:1.3,c:.5,lean:.3,fl:.6,bl:-.5,flare:.8})],[5,Z({fa:.6,fe:.9,w:1.1,c:.35,lean:.15,ba:.3,flare:.5})],[6,IDLE0]],
    Z(PK[3][1]),{mark:tip,path:tm=>[tm<3?0:tm<9?15*(tm-3):90,0]});
  if(!heavy)return {IDLE0,H,L};
  /* straight from a landed cut or a parry into the axe: no reaching back */
  /* the picked swing is a long pause and a sudden drop: 36 ticks up, 6 down, 24 to recover */
  C("heavy_link",[[14,Z(H[1][1])],[22,Z(H[2][1])],[3,Z(H[3][1]),1],[3,Z(H[4][1])],[12,Z(H[4][1])],[12,IDLE0]],Z(Object.assign({},L[2][1],{hold:"axe"})));
  C("heavy",[[12,Z(H[0][1])],[14,Z(H[1][1])],[22,Z(H[2][1])],[3,Z(H[3][1]),1],[3,Z(H[4][1])],[12,Z(H[4][1])],[12,IDLE0]],IDLE0);

  /* ---------- the axe's new moves (none before she has it) ---------- */
  const {two,swap}=S;
  /* axe clips: the mark is the axe head. While her hand is over her shoulder for the axe on her
     back, there is no head in her hand to mark, so the mark is the hand itself */
  const hand=(P,lk)=>S.swingPoint(P,lk,false).hand;
  const head=(P,lk)=>P.hold==="axe"?B.headMark(P,lk,0):hand(P,lk),headAir=(P,lk)=>P.hold==="axe"?B.headMark(P,lk,0,true):hand(P,lk);
  const reach=p=>Z(Object.assign({},swap[1],p));    /* a hand over the shoulder to the axe on her back */
  const shoulder=p=>Z(two(Object.assign({fa:2.6,fe:.8,w:3.6,c:.15,lean:0},p)));   /* coming back up to sling it */
  /* the slide's spin: up out of the slide, one full turn with the axe flat at arm's length (Full Spin's sq) */
  const flat=p=>Z(two(Object.assign({fa:1.55,fe:0,w:1.62,c:.4,lean:.15,flare:1.1},p)));
  C("slide_spin",[[2,reach({c:.6,lean:.1,fl:.9,fk:-.8,bl:-.3,bk:-1})],[2,Z(two({fa:-1.1,fe:.1,w:-1.6,sq:.8,c:.45,lean:.1,fl:.6,bl:-.5}))],
    [3,flat({}),1],[3,flat({sq:-1,flare:1.3})],[3,flat({sq:-.6})],[2,flat({fa:1.45,w:1.5})],
    [5,Z(two({fa:1.2,fe:.1,w:1,c:.6,lean:.3,fl:.6,bl:-.5,flare:.7}))],[5,Z(two({fa:.9,fe:.3,w:.95,c:.35,lean:.2,flare:.5}))],[4,shoulder({})],[3,reach({})]],
    lowMid,{mark:head,path:tm=>[decay(3,.93)(tm),0]});
  /* the dash's spin: the same turn in the air, legs tucked, coming out with the axe high behind her */
  const flatA=p=>A(two(Object.assign({fa:1.55,fe:0,w:1.62,fl:1.2,fk:-1.8,bl:.9,bk:-1.7,lean:.1,flare:1.1},p)));
  C("dash_spin",[[2,reach({air:1,lean:.4,fl:-.2,fk:-.6,bl:-.7,bk:-.5})],[2,A(two({fa:-1.1,fe:.1,w:-1.6,sq:.8,lean:.3,fl:.9,fk:-1.5,bl:.6,bk:-1.4}))],
    [3,flatA({}),1],[3,flatA({sq:-1,flare:1.3})],[3,flatA({sq:-.6})],[1,flatA({fa:1.6,w:1.7})],
    [5,A(two({fa:3.2,fe:.7,w:3.9,lean:-.15,fl:.35,fk:-.35,bl:-.15,bk:-.4,flare:.8}))],[5,A(two({fa:3.3,fe:.75,w:4,lean:-.2,fl:.2,fk:-.2,bl:-.2,bk:-.3,flare:.6}))],
    [4,reach({air:1,fl:.15,fk:-.2,bl:-.2,bk:-.3})]],streak,
    {mark:headAir,below:BELOW,path:tm=>[decay(5,.9)(tm),AIR+(tm<0?0:tm<14?.5*.15*tm*tm:.5*.15*196+.15*14*(tm-14)+.5*G*(tm-14)*(tm-14))]});
  /* the crush: the axe straight from the shield, no reach back, up over her head as she closes, the Executioner's sudden drop.
     The top of the wind-up is frame 8; the head comes over on 9, meets the foe on 10 (the rules' first
     active frame) and is in the ground from 11, so the hit and its hit-stop show the blow landing */
  const crushDrop=Z(two({fa:.7,fe:.1,w:.35,lean:.65,c:.75,fl:.9,bl:-.7}));
  C("crush",[[5,Z(two({fa:2.4,fe:.6,w:3,lean:-.1,c:.2,fl:.5,bl:-.3,flare:.8}))],[3,Z(two({fa:3.3,fe:.7,w:4,lean:-.3,c:.1,flare:.6}))],
    [3,crushDrop,1],[2,Object.assign({},crushDrop,{c:.78,lean:.67}),1],[10,Object.assign({},crushDrop,{c:.8,lean:.65,w:.3,fa:.65})],
    [5,shoulder({})],[3,reach({})],[6,IDLE0]],
    Z(two({fa:.4,fe:1.6,w:3.3,lean:.25,c:.3})),{mark:head,path:tm=>[tm<0?0:Math.min(60,6*tm),0]});
  /* the air chop: cold, she reaches over her shoulder for it; linked, it is already rising. Then it drives her down */
  const chopUp=A(two({fa:3.2,fe:.7,w:3.9,lean:-.28,fl:1.3,fk:-1.9,bl:.9,bk:-1.7,flare:.6}));
  C("chop",[[6,reach({air:1,fl:1,fk:-1.5,bl:.5,bk:-1.2})],[2,reach({air:1,fl:1.1,fk:-1.6,bl:.6,bk:-1.3,lean:-.05})],[6,chopUp]],fly,
    {mark:headAir,below:BELOW,path:tm=>[0,AIR]});
  C("chop_link",[[6,chopUp]],A(two({fa:2.2,fe:.6,w:2.8,lean:-.1,fl:1.1,fk:-1.6,bl:.7,bk:-1.4,flare:.6})),{mark:headAir,below:BELOW,path:tm=>[0,AIR]});
  const driveP=A(two({fa:.8,fe:.1,w:.5,lean:.35,fl:.05,fk:-.05,bl:-.05,bk:-.08,flare:1.2}));
  C("chop_fall",[[2,Object.assign({},driveP,{w:.46,lean:.33})],[2,driveP]],null,{loop:1,mark:headAir,below:BELOW,path:tm=>[0,AIR+7.5*tm]});
  C("chop_land",[[3,Z(two({c:1,lean:.7,fa:.7,fe:.1,w:.4,fl:.9,bl:-.7,flare:1}))],[5,Z(two({c:.95,lean:.68,fa:.68,fe:.1,w:.38,fl:.9,bl:-.7,flare:.7}))],
    [7,shoulder({c:.3,lean:.1})],[3,reach({})],[3,IDLE0]],driveP,{mark:head,path:tm=>[0,tm<0?7.5*tm:0]});
  return {IDLE0,H,L};
};
