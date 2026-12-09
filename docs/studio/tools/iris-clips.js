// Iris's clips, shared by every stage's bake so she moves the same wherever she is.
// Their lengths match the timings in godot/sim.gd, one frame per game tick.
//   require("./iris-clips")(B, "iris_", look, true)    heavy: she has the axe
module.exports=function(B,prefix,look,heavy){
  look=Object.assign({},look,{runScarf:true}); // her scarf is the game's own, simulated as she moves
  const {S,sel,bake,Z}=B,{pick,clamp}=S;
  const idleK=pick(sel,"idle"),runK=pick(sel,"run"),J=pick(sel,"jump"),L=pick(sel,"light"),H=pick(sel,"heavy"),PK=pick(sel,"parry"),D=pick(sel,"dodge"),HK=pick(sel,"hurt");
  const IDLE0=Z(idleK[0][1]),IDLE1=Z(idleK[1][1]);
  const withLift=(p,src)=>Object.assign(Z(p),{lift:src.y||0});
  const TWIST=69.115; /* the scarf's twisting repeats every this many ticks; loops are timed to whole turns */
  const C=(name,keys,start,o)=>bake(prefix+name,look,keys,start,o);
  C("idle",[[32.75,IDLE0],[32.75,IDLE1],[32.75,IDLE0],[32.75,IDLE1]],null,{loop:1,twist:2*TWIST/131});
  const run=[];for(let r=0;r<4;r++)for(const k of runK)run.push([7,Z(k[1])]);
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
  if(!heavy)return {IDLE0,H,L};
  /* straight from a landed cut or a parry into the axe: no reaching back */
  /* the picked swing is a long pause and a sudden drop: 36 ticks up, 6 down, 24 to recover */
  C("heavy_link",[[14,Z(H[1][1])],[22,Z(H[2][1])],[3,Z(H[3][1]),1],[3,Z(H[4][1])],[12,Z(H[4][1])],[12,IDLE0]],Z(Object.assign({},L[2][1],{hold:"axe"})));
  C("heavy",[[12,Z(H[0][1])],[14,Z(H[1][1])],[22,Z(H[2][1])],[3,Z(H[3][1]),1],[3,Z(H[4][1])],[12,Z(H[4][1])],[12,IDLE0]],IDLE0);
  return {IDLE0,H,L};
};
