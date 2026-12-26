// Who each foe is, for bake-foes.js: how it is built, what it wears and what it carries. Each
// takes after its world's choice and what came of it (the survivors' lines in the level files).
// Hands are [x, y, angle] from the shoulder: at rest, at the top of the wind-up, at the end of
// the blow. A foe that is not shaped like a person has make(), which draws it whole.
module.exports=function(T){
  const {S,kit,finish,HEADS,lerp,lv,add,polar,ease,TAU}=T;
  const D={};

  /* ------------------------------------------------------------------ shared dress */
  const pauldrons=(big)=>(k,J)=>{for(const s of [-1,1]){const x=J.sh[0]+s*J.w*(big?.95:.9),y=J.sh[1]+2,n=big?1.35:1;
    k.poly("metal",[[x-4*n,y+2],[x-3*n,y-2.6*n],[x+s*1,y-4*n],[x+3*n,y-2.6*n],[x+4*n,y+2]],{sw:1.4});
    if(big)k.rib("shield",[[x+s*1.5,y-4],[x+s*4,y-8],[x+s*4.5,y-11]],2.6,.5)}};
  /* the Red Kingdom's trouble: a torn banner for a tabard, and arrows left in the back */
  const arrows=(k,J)=>{for(let i=0;i<2;i++){const a=[J.sh[0]-J.w*.5,J.sh[1]+5+i*6],b=[a[0]-11,a[1]-6+i*3];
    k.limb("wood",[a,b],.6,.6,{sw:0});k.poly("shield",[add(b,[0,-2.6]),add(b,[3,.4]),add(b,[-1.6,1.4])],{sw:0})}};
  const tabard=(k,J)=>{const x=J.sh[0]*.6,y=J.sh[1]+5,b=-7;
    k.poly("tunic",[[x-3.4,y],[x+3.6,y],[x+4.6,b],[x+2,b-4],[x+.4,b+1],[x-1.6,b-3],[x-4.4,b]],{sw:1});
    k.b.mline({m:S.MAT.shield,lv:-1},[[x,y+2],[x,b-6]],.7)};
  /* the Hospice's: wound against a fever that was the color trying to leave */
  const wraps=(k,J)=>{for(let i=0;i<3;i++){const y=lerp(J.sh[1]+4,J.hip[1],i/2.4);k.limb("wrap",[[J.sh[0]-J.w*.8,y+2.4],[J.sh[0]+J.w*.8,y-1]],1,1,{sw:0})}};
  /* the Overgrowth's: cut back to the root, pale stumps with the new growth coming through */
  const shoot=(k,from,len,dir)=>{const tip=add(from,[-dir*3,-len]);k.limb("wood",[from,lv(from,tip,.5),tip],.8,.5,{sw:0});
    k.poly("shield",[add(tip,[-3,0]),add(tip,[0,-3]),add(tip,[3,0]),add(tip,[0,1.6])],{sw:.8})};
  const stumps=(k,J)=>{for(const s of [-1,1]){const p=[J.sh[0]+s*J.w*.85,J.sh[1]+1];k.poly("wrap",[add(p,[-2.4,0]),add(p,[-2,-4]),add(p,[2,-4.6]),add(p,[2.6,0])],{sw:1});shoot(k,add(p,[0,-4]),7+2*s,1)}};
  const both=(...fs)=>(k,J)=>{for(const f of fs)f(k,J)};

  /* ------------------------------------------------------------------ the Red Kingdom: drilled for war, never stood down */
  const soldier=o=>Object.assign({world:"red",head:"helm",stride:7,spread:6,bodyM:"tunic",armM:"tunic",legM:"pants",sleeve:"metal"},o);
  D.pike=soldier({h:46,w:8,headO:{crest:true},over:both(pauldrons(),arrows),front:tabard,weapon:"pike",twoHand:true,
    rest:[6,8,-1.35],up:[-7,7,-.12],out:[17,6,0]});
  D.bulwark=soldier({h:44,w:9.5,headO:{},over:pauldrons(true),front:tabard,weapon:"shield",stride:5,spread:7,
    rest:[8,10,0],up:[5,9,0],out:[15,9,0],farHand:[-3,12]});
  D.hookman=soldier({h:44,w:8,headO:{plume:false},over:both(pauldrons(),arrows),front:(k,J)=>{tabard(k,J);
      k.limb("metal",[[J.sh[0]-7,J.sh[1]+2],[J.sh[0]+3,J.hip[1]-3],[J.sh[0]+8,J.hip[1]-9]],1.4,1.4,{sw:0})},
    weapon:"hook",hookRest:10,rest:[8,11,1.3],up:[-9,-6,-2.6],out:[14,0,0]});
  D.warden=soldier({h:58,w:13,headO:{horns:true},r:7,headR:7,over:both(pauldrons(true),arrows),front:(k,J)=>{tabard(k,J);
      k.poly("metal",[[J.sh[0]-6,J.sh[1]+2],[J.sh[0]+7,J.sh[1]+2],[J.sh[0]+4,J.sh[1]+11],[J.sh[0]-3,J.sh[1]+11]],{sw:1.6})},
    weapon:"maul",weaponO:{len:23,w:7,d:5},rest:[13,17,-1.05],up:[-3,-7,-2.25],out:[16,11,.55],armW:2.8,legW:3.2,twoHand:true,stride:8,spread:8});
  D.lieutenant=soldier({h:60,w:10,headO:{plume:true},over:both(pauldrons(),arrows),front:tabard,weapon:"lance",twoHand:true,armW:2.3,legW:2.6,
    rest:[7,12,-1.2],up:[-9,9,-.14],out:[23,9,0],back:(k,J)=>{const s=J.f.a==="walk"?Math.sin(J.f.c*TAU)*2:0;
      k.poly("cloak",[[J.sh[0]-6,J.sh[1]+1],[J.sh[0]+2,J.sh[1]],[-6,J.hip[1]+4],[-13+s,-6],[-17+s,-12],[-13,J.hip[1]-8]],{sw:2})}});

  /* ------------------------------------------------------------------ the Violet Hospice: fevered, bent, knock-kneed */
  const patient=o=>Object.assign({world:"purple",build:"bent",hunch:5,bodyM:"wrap",armM:"wrap",legM:"skin",bootM:"wrap",legW:1.7,armW:1.6,stride:6,spread:6,belt:false},o);
  D.stitcher=patient({h:52,w:7,head:"hood",headO:{peak:4},bodyM:"cloak",armM:"cloak",sleeve:"wrap",front:wraps,weapon:"needle",
    rest:[9,8,-.5],up:[-6,2,-.1],out:[19,3,.04]});
  D.bandager=patient({h:44,w:8,head:"wrap",front:(k,J)=>{wraps(k,J);for(let i=0;i<2;i++)k.limb("wrap",[[J.sh[0]-J.w,J.sh[1]+3+i*8],[J.sh[0]+J.w,J.sh[1]+10+i*8]],.9,.9,{sw:0})},
    weapon:"bandage",rest:[9,10,0],up:[-7,0,0],out:[16,4,0]});
  D.matron=patient({h:84,w:15,build:"robe",hunch:4,head:"hood",headR:9,headO:{peak:5},bodyM:"cloak",armM:"cloak",sleeve:"cloak",armW:3.6,hem:22,reach:30,
    front:(k,J)=>{k.poly("wrap",[[J.sh[0]-6,J.sh[1]+20],[J.sh[0]+9,J.sh[1]+20],[13,-5],[-7,-5]],{sw:1.6});wraps(k,J);
      const s=J.f.a==="rest"||J.f.a==="walk"?Math.sin(J.f.c*TAU):0,at=[J.sh[0]-9+s,J.hip[1]+2];
      for(let i=0;i<3;i++){k.limb("metal",[add(at,[i*2.4-2,0]),add(at,[i*3-3+s,9])],.8,.8,{sw:0});k.ball("shield",add(at,[i*3-3+s,10]),1.8,1.8,{sw:.8})}},
    weapon:"claw",rest:[10,26,1.2],up:[-4,-12,-2.2],out:[34,14,.15],farHand:[-5,30]});

  /* ------------------------------------------------------------------ the Verdant Overgrowth: grown back from the root */
  const grown=o=>Object.assign({world:"green",build:"roots",head:"stump",bodyM:"wood",armM:"wood",legM:"wood",handM:"wood",belt:false,stride:6,spread:8},o);
  const bark=(k,J)=>{k.b.mline(-1,[[J.sh[0]-J.w*.4,J.sh[1]+4],[J.sh[0]-J.w*.2,J.sh[1]+11],[J.sh[0]-J.w*.5,J.hip[1]-1]],.7);
    k.ball("face",[J.sh[0]*.6+1,lerp(J.sh[1],J.hip[1],.55)],2.6,3,{sw:0})};
  D.thorn=grown({h:48,w:8.5,front:bark,weapon:"barb",rest:[9,9,-.3],up:[-8,1,-.5],out:[17,4,.02],
    over:both(stumps,(k,J)=>{for(let i=0;i<4;i++){const p=[J.sh[0]-J.w*.7+i*J.w*.3,J.sh[1]+5+(i%2)*4];k.poly("wrap",[add(p,[-1.6,0]),add(p,[-6-i,-6+(i%2)*3]),add(p,[1.2,1.6])],{sw:0})}})});
  D.gardener=grown({h:80,w:16,headR:9,head:"hood",headO:{peak:2,m:"wood"},front:bark,armW:3.6,legW:3.8,stride:9,spread:13,reach:32,
    hat:(k,J)=>{const [x,y]=J.head,r=J.r;k.poly("wrap",[[x-r-9,y-r+3],[x-r,y-r-1],[x-r*.4,y-r-7],[x+r*.7,y-r-6],[x+r,y-r-1],[x+r+10,y-r+4],[x,y-r+1]],{sw:1.6});
      for(const s of [-1,1])shoot(k,[x+s*5,y-r-4],6,s)},
    over:stumps,weapon:"shears",rest:[13,23,.5],up:[1,4,-.85],out:[26,18,.08],twoHand:false,farHand:[-6,30]});

  /* ------------------------------------------------------------------ the Drowned Cathedral: drowned and still in the water */
  const drowned=o=>Object.assign({world:"blue",build:"robe",head:"hood",noFeet:true,bodyM:"cloak",armM:"cloak",sleeve:"cloak",headDrop:2,neck:4},o);
  const veil=(k,J)=>{for(const s of [-1,1])k.rib("wrap",[add(J.head,[s*4,3]),add(J.head,[s*5-2,13]),add(J.head,[s*5-4,22])],3,.6,{sw:0})};
  D.mourner=drowned({h:40,w:7,headO:{peak:4},front:veil,weapon:"claw",armW:2.4,reach:14,hem:11,over:(k,J)=>{ /* the long sleeve's rags hang from the arm that reaches */
      for(const u of [.35,.65]){const p=lv([J.sh[0]+J.w*.45,J.sh[1]+2],J.hand,u);k.rib("cloak",[add(p,[0,1]),add(p,[-2,6]),add(p,[-5,9+u*4])],3.6,.6,{sw:0})}},
    rest:[7,13,1.1],up:[-8,-1,-2.6],out:[58,6,0]});
  D.pallbearer=drowned({h:52,w:10,hem:13,weapon:"none",armW:2.6,rest:[7,10,0],up:[6,3,0],out:[10,13,0],noFarArm:true,
    over:(k,J)=>{ /* a coffin lid held in front like a door, tipped to bring its edge down */
      const a=J.f.a,u=J.f.u,tip=a==="windup"?-ease(u)*6:a==="strike"?9*Math.min(1,[.7,1.1,1,1][J.f.i]):a==="recover"?9*(1-u):0;
      const x=J.hand[0]+4,low=a==="die"?-1:-4,top=low-44+Math.abs(tip)*.3;
      k.poly("wood",[[x-4+tip,top],[x+4+tip,top],[x+8+tip*.8,top+10],[x+5,low],[x-4,low],[x-8+tip*.8,top+10]],{sw:2.4});
      k.b.mline(-1,[[x+tip,top+4],[x,low-3]],.6);k.b.mline(1,[[x-4+tip*.7,top+14],[x+4+tip*.7,top+14]],.7);
      k.limb("wrap",[[x+tip*.85,top+7],[x+tip*.6,top+19]],.9,.9,{sw:0});
      k.ball("skin",[x-6+tip*.8,top+16],2,2)}});
  D.weeper=drowned({h:92,w:17,headR:11,headO:{peak:8},hem:28,neck:5,armW:5,reach:36,front:(k,J)=>{veil(k,J);
      for(let i=0;i<3;i++)k.limb("tunic",[[J.sh[0]-J.w*.5+i*J.w*.5,J.sh[1]+12],[(i-1)*14,-8]],1.4,2.4,{sw:0})},
    weapon:"fist",weaponO:{r:8,m:"cloak"},rest:[13,30,1],up:[-2,-20,-1.9],out:[34,34,.7],farHand:[-7,34]});

  /* ------------------------------------------------------------------ the Ember Hearth: fed well on ovens with nobody to feed */
  const baker=o=>Object.assign({world:"orange",build:"round",head:"cap",bodyM:"tunic",armM:"tunic",legM:"pants",belt:false,stride:5,legW:3,neck:1,shoulder:.68},o);
  const apron=(k,J)=>{const cy=lerp(J.sh[1],J.hip[1],.6);k.poly("wrap",[[J.sh[0]*.6-J.w*.45,cy-6],[J.sh[0]*.6+J.w*.65,cy-6],[J.w*.85,cy+10],[J.w*.2,J.hip[1]+5],[-J.w*.5,cy+10]],{sw:1.6});
    k.limb("boot",[[-J.w,cy-6],[J.w,cy-7]],.8,.8,{sw:0})};
  D.tender=baker({h:40,w:9,front:apron,weapon:"brazier",rest:[9,6,1.35],up:[-8,-6,-2.5],out:[19,2,.1]});
  D.bellows=baker({h:52,w:14,armW:2.8,weapon:"none",rest:[10,8,0],up:[11,7,0],out:[13,9,0],twoHand:false,farHand:[14,6],
    over:(k,J)=>{ /* the oven's great bellows strapped before him: they swell, then roar */
      const a=J.f.a,u=J.f.u,puff=a==="windup"?7+6*ease(u):a==="strike"?4:a==="recover"?lerp(4,7,u):7+(a==="rest"?Math.sin(J.f.c*TAU):0);
      const x=J.hand[0]-1,y=J.hand[1]+2;
      k.poly("wood",[[x-3,y-puff],[x+3,y-puff],[x+17,y-2],[x+17,y+2],[x+3,y+puff],[x-3,y+puff]],{sw:2});
      k.poly("boot",[[x-2,y-puff*.7],[x+12,y-1.4],[x+12,y+1.4],[x-2,y+puff*.7]],{sw:0});
      for(let i=0;i<3;i++)k.b.mline(1,[[x+2+i*3.4,y-puff*(.55-i*.13)],[x+2+i*3.4,y+puff*(.55-i*.13)]],.6);
      k.limb("metal",[[x+16,y],[x+24,y]],1.8,2.4);k.ball("tunic",[x-3,y-puff+2],2.4,2.4)}});
  D.hearthwarden=baker({h:92,w:19,head:"helm",headR:10,headO:{horns:false,crest:false},armW:4.6,legW:5,reach:34,shoulder:.72,
    front:(k,J)=>{const cy=lerp(J.sh[1],J.hip[1],.45),x=J.sh[0]*.5;
      k.ball("metal",[x,cy],11,11,{sw:2});k.ball("face",[x,cy],8.5,8.5,{sw:0});
      k.poly("shield",[[x-6,cy+4],[x-4,cy-2],[x-1,cy+1],[x+1,cy-5],[x+3,cy],[x+6,cy-2],[x+6,cy+4],[x,cy+7]],{sw:0});
      for(let i=-1;i<=1;i++)k.limb("metal",[[x+i*5,cy-8],[x+i*5,cy+8]],.7,.7,{sw:0})},
    over:pauldrons(true),weapon:"poker",rest:[20,24,-1.1],up:[0,-12,-2.3],out:[36,20,.25],farHand:[-8,30],stride:9,spread:11});

  /* ------------------------------------------------------------------ the Vermilion Works: smiths gone to rust */
  D.foreman={world:"vermilion",h:60,w:13,hunch:5,head:"soot",headR:7,face:"vermilion",bodyM:"tunic",armM:"skin",legM:"pants",armW:3.2,legW:3.2,stride:8,spread:8,
    front:(k,J)=>{k.poly("wood",[[J.sh[0]-7,J.sh[1]+6],[J.sh[0]+9,J.sh[1]+6],[11,-9],[-7,-9]],{sw:2});
      k.limb("boot",[[J.sh[0]-7,J.sh[1]+6],[J.sh[0]-2,J.sh[1]-2]],.9,.9,{sw:0});for(const [x,y] of [[-3,-26],[4,-20],[1,-33],[6,-14]])k.b.mell(-2,[x,y],1.6,1.6)},
    weapon:"maul",weaponO:{len:26,w:9,d:6.5,rust:true},twoHand:true,rest:[14,18,-1.1],up:[-4,-6,-2.35],out:[17,14,.75]};
  /* who sealed what they loved: a glass case on the back with something small kept in it */
  D.curator={world:"amber",h:60,w:10,hunch:4,build:"robe",head:"hood",headR:7,headO:{face:"skin",peak:3},face:"amber",bodyM:"cloak",armM:"cloak",hem:15,armW:2.6,
    back:(k,J)=>{const x=J.sh[0]-16,y=J.sh[1]-8;
      k.poly("wood",[[x-9,y-2],[x+9,y-2],[x+9,y+28],[x-9,y+28]],{sw:2});k.poly("glass",[[x-7,y+1],[x+7,y+1],[x+7,y+24],[x-7,y+24]],{sw:0});
      k.ball("tunic",[x,y+13],2.6,2.6,{sw:0});k.poly("tunic",[[x-3,y+22],[x,y+14],[x+3,y+22]],{sw:0});k.limb("wrap",[[x-6,y+3],[x-2,y+12]],.6,.6,{sw:0})},
    over:(k,J)=>{const c=add(J.head,[5,.5]),pts=[];for(let i=0;i<=12;i++)pts.push(polar(c,i*TAU/12,3.6));k.limb("shield",pts,.8,.8,{sw:0});k.limb("metal",[add(c,[2,3]),add(c,[4,7])],.7,.7,{sw:0})},
    weapon:"ladle",rest:[9,14,-.2],up:[-6,-6,-2.2],out:[24,12,.2]};
  /* stopped cutting: the terraces have grown through him, and he still swings a long scythe */
  D.groundskeeper={world:"lime",h:60,w:11,build:"reverse",hunch:5,head:"bare",headR:7,face:"lime",bodyM:"tunic",armM:"skin",legM:"wood",armW:2.4,legW:2.8,stride:9,spread:8,belt:true,
    back:(k,J)=>{for(let i=0;i<5;i++)shoot(k,[J.sh[0]-8+i*1.6,J.sh[1]+8-i*2.4],16-i*1.6,1.6-i*.3)},
    hat:(k,J)=>{const [x,y]=J.head,r=J.r;k.poly("wrap",[[x-r-8,y-r+4],[x-r*.8,y-r],[x-r*.4,y-r-5],[x+r*.6,y-r-4],[x+r,y-r],[x+r+9,y-r+5],[x,y-r+2]],{sw:1.6})},
    weapon:"scythe",twoHand:true,rest:[10,11,-1.45],up:[-5,-5,-2.6],out:[17,13,.35]};
  /* still mans an empty harbor: peaked cap, a long coat, a lamp at the belt, a boat hook */
  D.harbormaster={world:"teal",h:60,w:11,hunch:2,head:"cap",headR:7,headO:{badge:true},face:"teal",bodyM:"cloak",armM:"cloak",legM:"pants",armW:2.8,legW:2.8,stride:8,spread:7,
    front:(k,J)=>{k.poly("cloak",[[J.sh[0]-8,J.sh[1]+14],[J.sh[0]+8,J.sh[1]+14],[13,-8],[3,-12],[-2,-8],[-13,-6]],{sw:2.4});
      k.limb("wrap",[[J.sh[0]-9,J.sh[1]+3],[J.sh[0]+7,J.hip[1]-4]],1.8,1.8,{sw:0});for(const y of [8,13,18])k.ball("shield",[J.sh[0]+4,J.sh[1]+y],.9,.9,{sw:0});
      const p=[J.sh[0]-11,J.hip[1]+6];k.poly("metal",[add(p,[-3,-5]),add(p,[3,-5]),add(p,[3,3]),add(p,[-3,3])],{sw:1});k.ball("glass",add(p,[0,-1]),2,2.4,{sw:0})},
    hat:(k,J)=>{const [x,y]=J.head,r=J.r;k.rib("wrap",[[x+2,y+r*.4],[x+1,y+r+2],[x-2,y+r+5]],4,1,{sw:0})},
    weapon:"boathook",twoHand:true,rest:[9,12,-1.3],up:[-8,3,-.55],out:[22,8,.06]};
  /* counted until nobody was left to tell */
  D.astronomer={world:"indigo",h:60,w:9,build:"float",head:"starhat",headR:7,face:"indigo",bodyM:"cloak",armM:"cloak",armW:2.6,hem:15,
    front:(k,J)=>{for(const [x,y] of [[-4,-30],[4,-22],[-1,-15],[5,-35]]){k.limb("glass",[[x-1.6,y],[x+1.6,y]],.6,.6,{sw:0,line:false});k.limb("glass",[[x,y-1.6],[x,y+1.6]],.6,.6,{sw:0,line:false})}},
    weapon:"staff",rest:[9,12,-1.15],up:[-5,-6,-2],out:[20,4,.05],farHand:[-8,12]};
  /* gave out every part and kept the stage */
  D.impresario={world:"magenta",h:60,w:9,build:"tall",head:"mask",headR:6.5,headO:{hat:true},face:"magenta",bodyM:"cloak",armM:"cloak",legM:"tunic",armW:2.2,legW:2.2,stride:9,spread:7,belt:false,
    back:(k,J)=>{const s=J.f.a==="walk"?Math.sin(J.f.c*TAU)*2:0;k.poly("cloak",[[J.sh[0]-7,J.sh[1]+4],[J.sh[0],J.hip[1]-4],[-4,J.hip[1]+2],[-15+s,-3],[-12,-14],[-17+s,-12]],{sw:2})},
    front:(k,J)=>{k.poly("wrap",[[J.sh[0]-2,J.sh[1]+1],[J.sh[0]+5,J.sh[1]+1],[J.sh[0]+2,J.hip[1]-3]],{sw:0});for(const y of [5,10,15])k.ball("shield",[J.sh[0]+2,J.sh[1]+y],1.2,1.2,{sw:0});
      k.poly("shield",[[J.sh[0],J.sh[1]-1],[J.sh[0]+6,J.sh[1]-3],[J.sh[0]+5,J.sh[1]+2]],{sw:0})},
    weapon:"cane",rest:[11,11,.95],up:[-6,-9,-2.3],out:[24,0,-.12],farHand:[-10,8]};

  /* ------------------------------------------------------------------ the other worlds' husks: the husk's rules, each dressed for what its people were doing */
  const husk=o=>Object.assign({h:40,w:7,hunch:5,headDrop:2,headR:5,bodyM:"tunic",armM:"skin",legM:"pants",armW:1.8,legW:2,stride:6,spread:5,belt:false},o);
  D.husk_blue=husk({world:"blue",build:"robe",noFeet:true,hem:11,head:"bare",bodyM:"cloak",armM:"cloak",
    hat:(k,J)=>{const s=Math.sin(J.f.c*TAU);for(let i=0;i<4;i++){const p=add(J.head,[-4+i*2.4,-4+(i===3?1:0)]);k.rib("tunic",[p,add(p,[-4+s,6]),add(p,[-3-s,13+i*2])],2.4,.6,{sw:0})}},
    weapon:"bell",rest:[9,9,0],up:[-4,-12,0],out:[18,2,0]});
  D.husk_vermilion=husk({world:"vermilion",head:"soot",face:"vermilion",w:8,hunch:6,
    front:(k,J)=>{k.poly("wood",[[J.sh[0]-4,J.sh[1]+4],[J.sh[0]+5,J.sh[1]+4],[6,-9],[-3,-9]],{sw:1.4});for(const [x,y] of [[-2,-22],[3,-15]])k.b.mell(-2,[x,y],1.4,1.4)},
    weapon:"broken",rest:[9,9,-.6],up:[-5,-9,-2.2],out:[17,7,.4]});
  D.husk_amber=husk({world:"amber",head:"hood",headO:{face:"skin",peak:2},face:"amber",bodyM:"cloak",armM:"cloak",
    back:(k,J)=>{const x=J.sh[0]-6,y=J.sh[1]+6;k.poly("glass",[[x-9,y-7],[x+1,y-12],[x+7,y+2],[x-1,y+10],[x-10,y+4]],{sw:1.8});
      k.b.mline(-1,[[x-7,y-4],[x-4,y-7],[x+1,y-8]],.7);k.ball("tunic",[x-3,y],2.2,2.6,{sw:0})},
    weapon:"knife",rest:[9,9,-.3],up:[-6,-7,-2.4],out:[17,6,.2]});
  D.husk_lime=husk({world:"lime",build:"reverse",head:"bare",face:"lime",armM:"skin",legM:"skin",stride:8,
    back:(k,J)=>{for(let i=0;i<3;i++)shoot(k,[J.sh[0]-5+i,J.sh[1]+6-i*2],11-i,1.4-i*.3)},
    hat:(k,J)=>{for(let i=0;i<3;i++)shoot(k,add(J.head,[-3+i*3,-J.r+1]),8-Math.abs(i-1)*2,1-i)},
    weapon:"clippers",rest:[9,9,0],up:[-6,-5,-1.6],out:[17,6,.1]});
  D.husk_teal=husk({world:"teal",head:"souwester",face:"teal",w:8,bodyM:"cloak",armM:"cloak",
    back:(k,J)=>{const n=[J.sh[0]-13,J.sh[1]-2];for(let i=0;i<4;i++){k.limb("wrap",[add(n,[i*4,0]),add(n,[i*4-6,21])],.5,.5,{sw:0,line:false});k.limb("wrap",[add(n,[-4,i*5+2]),add(n,[13,i*5+4])],.5,.5,{sw:0,line:false})}},
    hat:(k,J)=>{const b=add(J.head,[J.r+4,4]);k.limb("wood",[add(J.head,[3,3]),b],.6,.6,{sw:0});k.poly("wood",[add(b,[-1.6,-2.4]),add(b,[2,-2.4]),add(b,[1.4,1]),add(b,[-1,1])],{sw:.8})},
    weapon:"gaff",rest:[9,10,-.5],up:[-7,0,-1],out:[17,7,.05]});
  D.husk_indigo=husk({world:"indigo",head:"hood",headO:{peak:7},face:"indigo",bodyM:"cloak",armM:"cloak",build:"float",hem:9,
    front:(k,J)=>{for(const [x,y] of [[-2,-22],[3,-17],[0,-12]])k.ball("glass",[x,y],.9,.9,{sw:0,line:false})},
    weapon:"ring",rest:[10,7,-1.2],up:[-4,-11,-2.2],out:[18,2,0]});
  D.husk_magenta=husk({world:"magenta",build:"tall",head:"mask",headO:{},face:"magenta",bodyM:"cloak",armM:"cloak",legM:"tunic",hunch:2,headDrop:0,stride:8,
    over:(k,J)=>{const [x,y]=J.head,r=J.r;for(let i=0;i<5;i++){const a=x-r-3+i*(r*2+6)/5;k.poly("mask",[[a,y+r],[a+(r*2+6)/5,y+r],[a+(r*2+6)/10,y+r+4]],{sw:.6})}},
    weapon:"saber",rest:[10,9,-.35],up:[-5,-5,-2.1],out:[19,4,0]});

  /* ------------------------------------------------------------------ the Sanctum: slow, ritual, lamps lit in empty halls */
  D.acolyte={world:"yellow",h:42,w:7,build:"robe",hunch:3,head:"hood",headO:{face:"glass",peak:2},face:"amber",bodyM:"cloak",armM:"cloak",hem:12,neck:3,headDrop:2,
    back:(k,J)=>{const c=add(J.head,[-4,-4]),pts=[];for(let i=0;i<=16;i++)pts.push(polar(c,i*TAU/16,8.5));k.limb("shield",pts,.8,.8,{sw:0})},
    front:(k,J)=>{k.limb("wrap",[[J.sh[0]+1,J.sh[1]+2],[2,-4]],1.4,1.6,{sw:0})},
    hat:(k,J)=>{const s=Math.sin(J.f.c*TAU),t=add(J.head,[0,-J.r-1]);k.poly("shield",[add(t,[-2,0]),add(t,[s,-8]),add(t,[2,0])],{sw:1})},
    weapon:"brazier",rest:[8,6,1.35],up:[-8,-4,-2.6],out:[20,4,.25]};

  /* ------------------------------------------------------------------ shapes that are not people */
  /* a creature: draw(k, f, J) builds it; J.mark, J.face and J.dark are read back */
  const creature=(world,h,draw,more)=>Object.assign({world,h,make:f=>{
    const die=f.a==="die",air=f.a==="launch",J={};
    const build=Tf=>{const k=kit(Tf);J.mark=undefined;J.face=undefined;draw(k,f,J);return {parts:k.b.parts,mark:J.mark,face:J.face,dark:J.dark}};
    const slump=die&&more&&more.slump?f.u:0;
    const rot=air?-.5-f.u*1.9:die&&!(more&&(more.melts||more.slump))?-Math.pow(Math.max(0,f.u-.2)/.8,1.4)*1.45:0;
    const pv=air?[0,-h*.5]:[-8,0],cr=Math.cos(rot),sr=Math.sin(rot);
    const spin=p=>{const dx=p[0]-pv[0],dy=p[1]-pv[1];let y=pv[1]+dx*sr+dy*cr;if(die&&more&&more.melts)y*=1-f.u*.82;
      if(slump)return [p[0]*(1+slump*.16),p[1]*(1-slump*.6)];return [pv[0]+dx*cr-dy*sr,y]};
    return finish(build,spin,[0,0],die&&rot!==0,{});
  }},more||{});
  /* how far into its blow a creature is: [wound up 0..1, thrown out 0..1] */
  const drive=f=>f.a==="windup"?[ease(f.u),0]:f.a==="strike"?[0,[.7,1.05,1,1][f.i]]:f.a==="recover"?[0,1-f.u]:[0,0];
  const eyes=(k,pts,r)=>{for(const p of pts)k.ball("glass",p,r||1,r||1,{sw:0,line:false})};

  D.scrambler=creature("red",30,(k,f,J)=>{const [lift,out]=drive(f),run=f.a==="walk"?f.c*TAU:0,bob=f.a==="rest"?Math.sin(f.c*TAU)*.6:0,die=f.a==="die"?f.u:0;
    const x=out*6-lift*4,y=-13+lift*3+bob+die*6;
    const leg=(hx,ph,base)=>{const s=Math.sin(run+ph),F=[hx+(f.a==="walk"?Math.cos(run+ph)*5:0)+(hx>0?out*5:0),-Math.max(0,s)*4];k.limb("pants",[[hx*.8+x,y+2],[hx*1.25+x*.5,-9],F],2.2,1.2,{base});k.limb("shield",[F,add(F,[3,0])],.8,.4,{sw:0,base})};
    leg(-9,0,1);leg(7,Math.PI,1);
    for(let i=0;i<5;i++){const p=[x-9+i*4,y-6+Math.abs(i-2)*.8];k.poly("shield",[add(p,[-1.6,1]),add(p,[-4-lift*2,-6-(i%2)*2]),add(p,[1.6,1])],{sw:.8})}
    k.poly("tunic",[[x-13,y+1],[x-9,y-6],[x+1,y-8],[x+9,y-5],[x+10,y+3],[x+1,y+6],[x-9,y+5]],{sw:2.6});
    leg(-5,Math.PI,2);leg(11,0,2);
    const hd=[x+13+out*3,y-2+lift*2+die*4];
    k.ball("cloak",hd,5.4,4.8,{sw:1.6});k.poly("cloak",[add(hd,[0,-4]),add(hd,[2,-9]),add(hd,[4,-3])],{sw:1});
    k.poly("face",[add(hd,[1,1]),add(hd,[8,0]),add(hd,[7,3+out*2]),add(hd,[2,4+out*3])],{sw:0});
    for(const dx of [2.5,4.5,6.5]){k.poly("glass",[add(hd,[dx,.8]),add(hd,[dx+1,3]),add(hd,[dx+2,.8])],{sw:0,line:false})}
    if(f.a!=="die"||f.u<.5)eyes(k,[add(hd,[1.6,-1.6]),add(hd,[4.4,-1.8])],1);J.mark=add(hd,[7,1])},{slump:true});

  D.hearth_hound=creature("orange",22,(k,f,J)=>{const [lift,out]=drive(f),run=f.a==="walk"?f.c*TAU:0,bob=f.a==="rest"?Math.sin(f.c*TAU)*.5:0,die=f.a==="die"?f.u:0;
    const x=out*5-lift*3,y=-13+lift*2.6+bob+die*5;
    const leg=(hx,ph,base)=>{const s=Math.sin(run+ph),F=[hx+(f.a==="walk"?Math.cos(run+ph)*4.5:0)+(hx>0?out*6:-out*4),-Math.max(0,s)*3.4-out*3];k.limb("boot",[[hx*.8+x,y+2],[hx+(hx>0?2:-3)+x*.4,-6],F],2.2,1.2,{base});k.limb("boot",[F,add(F,[2.4,0])],1,.7,{sw:0,base})};
    leg(-10,0,1);leg(6,Math.PI,1);
    k.rib("tunic",[[x-12,y-2],[x-18,y-7-out*2],[x-19,y-13]],3,.8);
    k.poly("shield",[[x-21,y-13],[x-19,y-20-(f.i%2)*2-out*3],[x-18,y-15],[x-15,y-17],[x-17,y-11]],{sw:0});
    k.poly("tunic",[[x-12,y-3],[x-6,y-6],[x+4,y-6],[x+9,y-3],[x+8,y+3],[x,y+2],[x-9,y+3]],{sw:2.4});
    for(const dx of [-6,0,5])k.limb("glass",[[x+dx-1,y-4],[x+dx+1.4,y+.6]],.7,.7,{sw:0,line:false});
    leg(-7,Math.PI,2);leg(9,0,2);
    const hd=[x+12+out*3,y-5+lift*2+die*4];
    k.limb("tunic",[[x+6,y-2],hd],3.4,3,{sw:1.6});k.ball("tunic",hd,4.6,4.2,{sw:1.6});
    k.poly("tunic",[add(hd,[-3,-2]),add(hd,[-3,-9]),add(hd,[1,-4])],{sw:1});
    k.poly("tunic",[add(hd,[2,-2]),add(hd,[10,0]),add(hd,[9,2]),add(hd,[2,2])],{sw:1});
    k.poly("glass",[add(hd,[3,2.4]),add(hd,[9,3+out*2.4]),add(hd,[3,4.4+out*1.6])],{sw:0});
    if(f.a!=="die"||f.u<.5)eyes(k,[add(hd,[1.6,-1])],1.3);J.mark=add(hd,[9,1])},{slump:true});

  D.dropper=creature("red",40,(k,f,J)=>{const [lift,out]=drive(f),bob=f.a==="rest"?Math.sin(f.c*TAU)*1:0,die=f.a==="die"?f.u:0;
    const run=f.a==="walk"?f.c*TAU:0,cy=-17+lift*4+bob-out*2+die*10,cx=out*4-lift*3;
    const leg=(s,i,base)=>{const ph=run+i*2.2+(s>0?0:Math.PI),F=[s*(11+i*5)+(f.a==="walk"?Math.cos(ph)*3:0)+out*4*(s>0?1:0),-Math.max(0,f.a==="walk"?Math.sin(ph):0)*3];
      const K=[s*(12+i*4)+cx+s*die*4,cy-9+i*6+die*12];if(f.a==="launch")F[1]=-8;
      k.limb("tunic",[[cx+s*7,cy+i*3-2],K,F],2,.9,{base})};
    for(const s of [-1,1])leg(s,1,1);
    k.ball("cloak",[cx-3,cy-3],11,10.5,{sw:3});
    k.b.mline(1,[[cx-8,cy-9],[cx-3,cy-11],[cx+2,cy-9]],.8);
    k.poly("shield",[[cx-8,cy-4],[cx-3,cy-8],[cx+1,cy-4],[cx-3,cy+1]],{sw:0});
    const hd=[cx+8,cy+2];k.ball("tunic",hd,6.4,5.6,{sw:1.8});
    eyes(k,[add(hd,[0,-2]),add(hd,[3,-2.6]),add(hd,[5,-.6])],1.1);eyes(k,[add(hd,[1.6,.4]),add(hd,[-2,-.8])],.7);
    for(const s of [0,1])k.rib("shield",[add(hd,[1+s*4,3]),add(hd,[2+s*4+out,6.5]),add(hd,[1+s*3+out*2,9])],2.2,.4,{sw:0});
    for(const s of [-1,1])leg(s,0,2);
    J.mark=add(hd,[5,6])},{slump:true});

  D.drop=creature("purple",22,(k,f,J)=>{const [lift,out]=drive(f),hop=f.a==="walk"?Math.abs(Math.sin(f.c*TAU)):0,br=f.a==="rest"?Math.sin(f.c*TAU):0;
    const h=20*(1+.28*out-.22*lift+hop*.14+br*.05),w=8.5*(1-.16*out+.24*lift-hop*.08-br*.04),y=-hop*5,x=out*7-lift*3;
    k.poly("metal",[[x-w,y-3],[x-w*.96,y-h*.34],[x-w*.55,y-h*.64],[x-out*5-1,y-h],[x+w*.4,y-h*.66],[x+w*.96,y-h*.36],[x+w,y-3],[x+w*.6,y],[x-w*.6,y]],{sw:3.2});
    k.ball("glass",[x-w*.42,y-h*.52],1.4,2.2,{sw:0,line:false});
    for(const s of [-1,1]){k.ball("shield",[x+2+s*3,y-h*.36],2.2,2.5,{sw:0});k.ball("ink",[x+2.6+s*3,y-h*.34],1,1.2,{sw:0,line:false})}
    k.b.mline({m:S.MAT.ink},[[x+.6,y-h*.12],[x+2,y-h*.18],[x+3.4,y-h*.12]],.6);J.mark=[x+w,y-h*.4]},{melts:true,face:"none"});

  D.clot=creature("purple",44,(k,f,J)=>{const [lift,out]=drive(f),br=f.a==="rest"||f.a==="walk"?Math.sin(f.c*TAU):0,g=1+.15*lift;
    const lean=out*5-lift*3+(f.a==="stagger"?-4:0);
    [[-8,-10,11,"tunic"],[8,-11,10.5,"tunic"],[-4,-24,11,"cloak"],[6,-27,10,"cloak"],[0,-36,8.5,"cloak"]].forEach(([x,y,r,m],i)=>{
      const p=[x*g+lean*(-y/40)+(f.a==="walk"?Math.sin(f.c*TAU+i*2)*1.4:0),y*g+br*(i%2?1:-1)*.8];k.ball(m,p,r*g,r*g*.93,{sw:3});if(i>1)k.ball("wrap",add(p,[-r*.45,-r*.45]),1.4,1.4,{sw:0})});
    const e=[6+lean,-27*g];k.ball("shield",e,4.2,4,{sw:1});k.ball("ink",add(e,[1.4,.4]),1.8,2,{sw:0,line:false});
    eyes(k,[[-5+lean,-34],[-2+lean,-14]],1.2);
    k.b.mline({m:S.MAT.ink},[[0+lean,-19],[4+lean,-17],[8+lean,-20],[12+lean,-17]],.8);
    if(out>0){const fx=[14+out*16,-18];k.limb("tunic",[[8,-20],[18,-16],fx],4.5,3.6,{sw:2});k.ball("cloak",fx,6,5.4,{sw:2});J.mark=fx}
    else J.mark=[14+lift*-4,-22]},{melts:true,face:"none"});

  D.gurney=creature("purple",30,(k,f,J)=>{const a=f.a,[lift,out]=drive(f),roll=a==="walk"||a==="strike"?f.c*TAU*2+f.i:0,shake=a==="windup"?(f.i%2?1.2:-1.2):a==="stagger"?(f.i%2?2:-1):0;
    const x=shake+out*3,top=-21+lift*2;
    for(const [wx,base] of [[-17,1],[20,1]])k.ball("face",[x+wx+3,-6],4.6,4.6,{base});
    k.limb("metal",[[x-24,top+6],[x-22,-7],[x+24,-7],[x+25,top+5]],1.2,1.2,{sw:0});
    k.limb("metal",[[x-25,top+6],[x-31,top-3]],1.3,1.3,{sw:0});
    /* the patient under the sheet, sitting up a little, still waiting */
    const up=a==="strike"?8*out:lift*5+(a==="rest"?Math.sin(f.c*TAU)*.8:0),hd=[x+16+out*4,top-5-up];
    k.poly("wrap",[[x-26,top],[x-14,top-6],[x-2,top-4-lift*2],[x+10,top-6-up*.6],[x+22,top-3],[x+27,top+3],[x+25,top+9],[x+19,top+6],[x+8,top+10],[x-6,top+6],[x-18,top+9],[x-26,top+5]],{sw:2.4});
    for(const dx of [-12,-2,8])k.b.mline(-1,[[x+dx,top-3],[x+dx+3,top+4]],.6);
    for(const s of [0,4.5])k.ball("skin",[x-27+s,top-4],2,3.2,{sw:.8});
    k.ball("skin",hd,6,5.8,{sw:1.4});k.poly("tunic",[add(hd,[-6,0]),add(hd,[-5,-5]),add(hd,[0,-7]),add(hd,[4,-5]),add(hd,[-1,-4])],{sw:.8});
    J.face=add(hd,[0,0]);
    for(const wx of [-20,17]){const c=[x+wx,-5.4];k.ball("ink",c,5.4,5.4,{sw:0});k.ball("metal",c,3.2,3.2,{sw:0});k.limb("shield",[polar(c,roll,3),polar(c,roll+Math.PI,3)],.6,.6,{sw:0,line:false})}
    J.mark=add(hd,[6,0])},{face:"purple",slump:true});

  D.creeper=creature("green",40,(k,f,J)=>{const [lift,out]=drive(f),wave=(f.a==="walk"?f.c*TAU:f.a==="rest"?f.c*TAU*.5:0),die=f.a==="die"?f.u:0;
    const pts=[];for(let i=0;i<=8;i++){const u=i/8,x=-28+u*38-lift*u*u*8+out*u*u*7,y=-4-Math.sin(u*7+wave)*2.6*(1-u*.4)-Math.pow(Math.max(0,u-.55)/.45,1.5)*(18+lift*10-out*4)*(1-die);pts.push([x,y])}
    k.rib("tunic",pts,3,8,{sw:2.4});
    for(let i=1;i<8;i+=2){const p=pts[i];k.poly("wrap",[add(p,[-2,-2]),add(p,[-5,-8]),add(p,[1,-3])],{sw:0})}
    for(let i=2;i<8;i+=2)k.ball("shield",add(pts[i],[0,1.6]),1,1,{sw:0,line:false});
    const hd=add(pts[8],[3,-1]);k.ball("cloak",hd,6.4,5.4,{sw:1.8});
    k.poly("face",[add(hd,[1,1]),add(hd,[9,0]),add(hd,[7,2+out*2]),add(hd,[2,3+out*3])],{sw:0});
    for(const dx of [3,6.5])k.poly("glass",[add(hd,[dx,.8]),add(hd,[dx+1,3.6]),add(hd,[dx+1.8,.8])],{sw:0,line:false});
    eyes(k,[add(hd,[1.6,-2.2])],1.2);
    for(const [dx,len] of [[-4,10],[0,13]]){const t=add(hd,[dx-3,-len]);k.limb("wood",[add(hd,[dx,-4]),t],.7,.5,{sw:0});k.poly("shield",[add(t,[-3,0]),add(t,[0,-3]),add(t,[3,0]),add(t,[0,1.6])],{sw:.8})}
    J.mark=add(hd,[8,1])},{slump:true});

  D.sporecap=creature("green",32,(k,f,J)=>{const [lift,out]=drive(f),br=f.a==="rest"||f.a==="walk"?Math.sin(f.c*TAU)*.6:0;
    const g=1+.2*lift-.06*out,lean=out*3+(f.a==="stagger"?-3:0),die=f.a==="die"?f.u:0,cy=-18-br+die*6;
    for(const [x,d] of [[-6,-5],[6,4],[0,8]])k.rib("wood",[[x*.4,-5],[x,-1],[x+d,0]],3,.8,{sw:.8});
    k.poly("wrap",[[-5,0],[-3.6,-9],[-4.6,cy+3],[4.6+lean,cy+3],[3.6,-9],[6,0]],{sw:2.4});
    const c=[lean,cy];
    k.poly("face",[add(c,[-11*g,2]),add(c,[11*g,2]),add(c,[7*g,5]),add(c,[-7*g,5])],{sw:0});
    k.poly("metal",[add(c,[-16*g,3]),add(c,[-14*g,-4*g]),add(c,[-8*g,-10*g]),add(c,[0,-12*g]),add(c,[8*g,-10*g]),add(c,[14*g,-4*g]),add(c,[16*g,3]),add(c,[0,1])],{sw:4});
    for(const [x,y,r] of [[-8,-5,2.2],[1,-8,2.6],[9,-3,1.8]])k.ball("shield",add(c,[x*g,y*g]),r,r*.8,{sw:0});
    for(let i=-2;i<=2;i++)k.limb(lift>.4?"glass":"tunic",[add(c,[i*4*g,3]),add(c,[i*3*g,5])],.6,.6,{sw:0,line:false});
    J.face=add(c,[0,9]);J.mark=add(c,[14*g,0])},{melts:true,face:"amber"});

  D.mannequin=creature("magenta",44,(k,f,J)=>{const lean=f.a==="stagger"?[-5,-4,-2,-1][f.i]:f.a==="rest"?Math.sin(f.c*TAU)*.7:0;
    k.limb("wood",[[-9,-1],[9,-1]],1.6,1.6);k.limb("wood",[[0,-1],[0,-15]],1.4,1.4);
    k.poly("wood",[[-8+lean,-33],[8+lean,-33],[3+lean*.6,-23],[6,-14],[-6,-14],[-3+lean*.6,-23]],{sw:2.4});
    k.b.mline(-1,[[-7+lean,-31],[7+lean,-31]],.6);k.b.mline(-1,[[lean,-31],[0,-16]],.6);
    k.limb("wood",[[lean,-33],[lean*1.2,-36]],1.4,1.4);k.ball("skin",[lean*1.3,-40],5,5.6,{sw:1.4});
    for(const s of [-1,1]){const sh=[s*8+lean,-31],el=add(sh,[s*5,8]),hn=add(el,[s*2,9]);k.ball("shield",sh,2,2);k.limb("wood",[sh,el],1.6,1.4);k.ball("shield",el,1.7,1.7);k.limb("wood",[el,hn],1.4,1.1);k.ball("wood",hn,1.8,2.2)}
    J.mark=[10,-30]},{face:"none"});

  D.cog=creature("yellow",58,(k,f,J)=>{const [lift,out]=drive(f),walk=f.a==="walk"?f.c*TAU:0,turn=(f.a==="walk"||f.a==="rest"?f.c:f.i/8)*TAU/6;
    const lean=out*5-lift*3+(f.a==="stagger"?-4:0),bob=f.a==="walk"?-Math.abs(Math.sin(walk)):0;
    for(const [s,base] of [[-1,1],[1,2]]){const x=s*7+(f.a==="walk"?Math.cos(walk+(s>0?0:Math.PI))*4:0);k.limb("metal",[[s*6,-14],[x,-4]],4,3.6,{base});k.poly("boot",[[x-5,-5],[x+5,-5],[x+7,0],[x-6,0]],{base})}
    k.limb("metal",[[-9+lean,-48],[-9+lean,-60]],2.6,2.6);k.limb("shield",[[-12+lean,-60],[-6+lean,-60]],1,1,{sw:0});
    const key=[-20+lean*.5,-32];k.limb("metal",[[-11,-32],key],1.2,1.2,{sw:0});{const pts=[];for(let i=0;i<=10;i++)pts.push(polar(add(key,[-3,0]),i*TAU/10,3.6));k.limb("shield",pts,1,1,{sw:0})}
    k.poly("metal",[[-12+lean,-50],[12+lean,-50],[14+lean*.6,-44],[13,-16],[9,-12],[-9,-12],[-13,-16],[-14+lean*.6,-44]],{sw:3.4});
    for(const y of [-38,-18])k.b.mline(-2,[[-12+lean*.5,y],[12+lean*.5,y]],.7);
    for(const x of [-11,11])for(const y of [-44,-34,-22])k.ball("shield",[x+lean*(-y/50),y],.9,.9,{sw:0});
    const g=[1+lean*.4,-27];for(let i=0;i<8;i++)k.limb("shield",[g,polar(g,turn+i*TAU/8,8.4)],1.2,1.2,{sw:0});k.ball("shield",g,5.6,5.6,{sw:1});k.ball("ink",g,2.6,2.6,{sw:0});k.ball("shield",g,1,1,{sw:0});
    k.poly("metal",[[-8+lean,-57],[8+lean,-57],[9+lean,-50],[-9+lean,-50]],{sw:1.8});k.poly("ink",[[-3+lean,-55.6],[9+lean,-55.6],[9+lean,-52],[-3+lean,-52]],{sw:0});
    eyes(k,[[3+lean,-53.8],[6.4+lean,-53.8]],1.2);
    /* the piston it strikes with */
    const sh=[7+lean,-40],hn=[14+out*24-lift*14,-30-lift*16+out*12];k.ball("metal",sh,5,5);k.limb("metal",[sh,lv(sh,hn,.55),hn],3,2.6,{sw:1.4});
    k.poly("shield",[add(hn,[-3,-5]),add(hn,[6,-4]),add(hn,[6,5]),add(hn,[-3,6])],{sw:1.6});J.mark=add(hn,[5,0])},{face:"none"});

  /* it was a lamp */
  D.lenseye=creature("yellow",16,(k,f,J)=>{const [lift,out]=drive(f),c=[0,-8],die=f.a==="die"?f.u:0;
    const spin=(f.a==="rest"||f.a==="walk"?f.c:0)*TAU/8;
    for(let i=0;i<8;i++){const a=spin+i*TAU/8;k.rib("shield",[polar(c,a,9),polar(c,a,(i%2?12:14)+lift*2+out*2-die*4)],2.6,.6,{sw:.8})}
    k.ball("metal",c,9.6,9.6,{sw:2.6});k.ball("shield",c,7,7,{sw:1});
    if(die>.4){k.ball("tunic",c,5,5,{sw:0});k.limb("ink",[add(c,[-5,-3]),add(c,[0,1]),add(c,[5,-2])],.7,.7,{sw:0})}
    else{k.ball("glass",c,4.6+lift+out,4.6+lift+out,{sw:0});k.ball("ink",add(c,[1,0]),2.2-out,2.2-out,{sw:0,line:false});k.ball("glass",add(c,[-1.4,-1.6]),1,1,{sw:0,line:false})}
    J.mark=c},{face:"none"});

  D.moth=creature("yellow",8,(k,f,J)=>{const [lift,out]=drive(f),flap=f.a==="rest"||f.a==="walk"?Math.sin(f.c*TAU*(f.a==="walk"?2:1)):0,die=f.a==="die"?f.u:0;
    const c=[out*4,-4+die*3],open=1+lift*.35+flap*.28-die*.7;
    for(const s of [-1,1]){const P=(x,y)=>add(c,[s*x*(s<0?1:.92),y*open+die*Math.abs(x)*.3]);
      k.poly(s<0?"cloak":"metal",[P(1,-2),P(6,-10),P(13,-11),P(14,-5),P(9,-1),P(11,4),P(7,8),P(2,3)],{sw:2});
      k.ball("glass",P(8.4,-6),2.4,2.2,{sw:0});k.ball("ink",P(8.6,-5.8),1,1,{sw:0,line:false});k.ball("shield",P(7,4),1.2,1.2,{sw:0})}
    k.poly("tunic",[add(c,[-2,-4]),add(c,[2,-4]),add(c,[1.6,6]),add(c,[0,8]),add(c,[-1.6,6])],{sw:1});k.ball("wrap",add(c,[0,-5]),2.6,2.4,{sw:.8});
    for(const s of [-1,1])k.limb("shield",[add(c,[s,-7]),add(c,[s*4,-12]),add(c,[s*6,-12])],.5,.5,{sw:0});
    eyes(k,[add(c,[-1,-5]),add(c,[1.4,-5])],.7);J.mark=add(c,[0,-4])},{face:"none",below:14});

  /* the Vigil Keeper: a lighthouse of a keeper. Its lenses, rings and halo are drawn over it by the game. */
  D.vigil=creature("yellow",72,(k,f,J)=>{const a=f.a,u=f.u,open=a==="stagger"||a==="recover";
    const br=a==="rest"||a==="walk"?Math.sin(f.c*TAU)*.6:0,die=a==="die"?u:0;
    const y=v=>v*(1-die*.45)+br;
    k.poly("boot",[[-30,0],[-27,-4],[27,-4],[30,0]],{sw:1.4});
    for(const s of [-1,1])k.poly("cloak",[[s*9,y(-44)],[s*21,y(-20)],[s*26,-4],[s*13,-4],[s*10,y(-18)]],{sw:3});
    k.poly("metal",[[-11,y(-47)],[11,y(-47)],[14,y(-34)],[10,y(-16)],[17,-4],[-17,-4],[-10,y(-16)],[-14,y(-34)]],{sw:4});
    k.b.mline(-2,[[-10,y(-16)],[10,y(-16)]],.8);for(const x of [-7,0,7])k.b.mline(-1,[[x*.7,y(-14)],[x*1.5,-5]],.7);
    if(open){k.poly("face",[[-9,y(-41)],[9,y(-41)],[11,y(-27)],[0,y(-17)],[-11,y(-27)]],{sw:0});
      for(const s of [-1,1])k.poly("shield",[[s*9,y(-43)],[s*18,y(-40)],[s*19,y(-25)],[s*11,y(-27)]],{sw:1.6})}
    k.ball("shield",[0,y(-28)],6.4,6.4,{sw:1.4});k.ball("glass",[0,y(-28)],3.8,3.8,{sw:0});
    for(const s of [-1,1]){const p=[s*13,y(-44)];k.ball("metal",p,6,4.6,{sw:2});k.rib("shield",[add(p,[s*2,-3]),add(p,[s*7,-8])],3,.6)}
    const crown=[0,y(-56)];
    for(let i=0;i<9;i++){const g=Math.PI+Math.PI*i/8;k.rib("shield",[polar(crown,g,8),polar(crown,g,13+(i%2)*3)],2.4,.5,{sw:.8})}
    k.ball("metal",crown,7.6,7.6,{sw:2});k.ball("glass",crown,4.2,4.2,{sw:0});k.ball("shield",crown,2,2,{sw:0});
    /* the staff: raised for a slam, brought down on the floor */
    const e=ease(u),R=[21,y(-24),-1.57],U=[18,y(-40),-1.75],X=[26,y(-20),-.55];
    const h=a==="windup"?lv(R,U,e):a==="strike"?lv(U,X,[.8,1.05,1,1][f.i]):a==="recover"?lv(X,R,u):a==="die"?[23,-12,-.5]:R;
    const top=polar([h[0],h[1]],h[2],34),low=polar([h[0],h[1]],h[2]+Math.PI,h[1]>-22?14:19);
    k.limb("metal",[low,top],1.4,1.4,{sw:1});k.ball("glass",top,3.6,3.6,{sw:1.4});k.limb("shield",[polar(top,h[2]+1.57,6),polar(top,h[2]-1.57,6)],.9,.9,{sw:0});
    k.limb("cloak",[[10,y(-42)],[h[0]-3,h[1]-4],[h[0],h[1]]],3.6,2.4,{sw:1.6});k.ball("shield",[h[0],h[1]],2.6,2.6);
    J.mark=top},{face:"none",slump:true});

  return D;
};
