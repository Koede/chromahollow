/* =================== categories =================== */
const cat=(key,code,group,title,note,items,view,move)=>({key,code,group,title,note,items,view,move});
const CATS=[
 cat("real","R","Look","How realistic","From stick figure to realistic proportions. This is separate from pixel size. Fine detail needs 44 px or more.",REALISM,"body"),
 cat("hood","HD","Look","Hood","The doc keeps her hooded, with one glowing eye.",HOODS,"head"),
 cat("hair","HR","Look","Hair","The fringe is what hides her other eye.",HAIRS,"head"),
 cat("eye","EY","Look","Eye","Her stance readout. Change its color under the stage.",EYES,"head"),
 cat("cloak","CL","Look","Cloak","Changes the silhouette more than anything but proportions.",CLOAKS,"body"),
 cat("scarf","SC","Look","Scarf","Add stripes under the stage to preview trophies.",SCARVES,"body"),
 cat("legs","LG","Look","Legs","Boots and trousers.",LEGS,"body"),
 cat("sword","SW","Look","Gray sword","Her fast weapon.",SWORDS,"sword"),
 cat("axe","AX","Look","Sable's axe","Always plain black.",AXES,"axe"),
 cat("shield","SH","Look","Shield","Her white parry.",SHIELDS,"shield"),
 cat("buddy","CP","Look","Companion","The doc leaves this open.",PALS_C,"body"),
 cat("res","X","Pixels","Pixel size","Iris's height in pixels. Bigger means more work per animation frame.",RES,"body"),
 cat("depth","C","Pixels","Bit depth","How many gray values are allowed.",DEPTHS,"body"),
 cat("outline","O","Pixels","Outline","What separates her from the scenery.",OUTLINES,"body"),
 cat("palette","P","Pixels","Gray palette","Hollow Ink is the house style (P21). The others repaint the whole picture from five values.",PALETTES,"body"),
 cat("filter","F","Pixels","Screen filter","Applied over the whole picture.",FILTERS,"stage"),
 cat("lights","LS","Light","Environment lights","Light comes from the scene and changes as things move. Drag on the stage to place a light yourself.",RIGS,"rig"),
 cat("shadow","SD","Light","Shadows","The dark side of her body. The light circles so you can see each one react.",SHADOWS,"orbit"),
 cat("highlight","HL","Light","Highlights","The bright side, chosen separately from shadows.",HIGHLIGHTS,"orbit"),
 cat("glow","GL","Light","Glows","What gives off light of its own.",GLOWS,"glow"),
 cat("cast","CS","Light","Cast shadow","What she throws onto the floor or wall.",CASTS,"cast"),
 cat("light","LT","Combat","Gray combo","Fast sword chain.",LIGHTS,"anim","light"),
 cat("heavy","HV","Combat","Black axe","Each one starts with her reaching back for the axe.",HEAVIES,"anim","heavy"),
 cat("parry","PR","Combat","White parry","Parry, then a free counter.",PARRIES,"anim","parry"),
 cat("dodge","DG","Combat","Dodge","Escaping Sable's swing.",DODGES,"anim","dodge"),
 cat("hurt","HT","Combat","Getting hit","What failure looks like.",HURTS,"anim","hurt"),
 cat("idle","ID","Combat","Idle stance","How she waits.",IDLES,"anim","idle"),
 cat("run","RN","Combat","Run","Moving through the world.",RUNS,"anim","run"),
 cat("jump","JP","Combat","Jump","Air movement.",JUMPS,"anim","jump"),
 cat("feel","FL","Combat","Animation timing","The same moves, timed differently.",FEELS,"anim","light"),
 cat("trail","TR","Combat","Swing trail","What the weapon leaves behind.",TRAILS,"anim","light"),
 cat("hit","E","Combat","Hit effect","The burst when something connects.",EFFECTS,"anim","parry"),
 cat("impact","IM","Combat","Impact feel","Pause and camera on contact.",IMPACTS,"anim","heavy"),
 cat("back","B","World","Backdrop","Scenery for Gray Hollow and beyond.",BACKS,"stage")
];
const CAT=Object.fromEntries(CATS.map(c=>[c.key,c]));
const STANCES=[["Gray","#b4b4b4"],["Black","#000000"],["White","#ffffff"],["Red","#ff4438"],["Blue","#3d9bff"],["Green","#43d675"],["Yellow","#ffd53d"],["Orange","#ff9331"],["Purple","#b46bff"]];
const STRIPE=["#e5453a","#3a8fee","#38c066","#f2c531"];
const TUNES=[["head","Head size",.7,1.4],["leg","Leg length",.75,1.25],["bulk","Thickness",.6,1.6],["eye","Eye size",.5,2],["cloak","Cloak length",.6,1.5],["scarf","Scarf length",.4,1.8],["weapon","Weapon size",.7,1.35],["detail","Detail level",-1,4],["dark","Scene darkness",0,.75],["power","Light strength",.4,1.8]];
const TUNE0={head:1,leg:1,bulk:1,eye:1,cloak:1,scarf:1,weapon:1,detail:-1,dark:.25,power:1};

/* =================== state =================== */
const DEFAULT_SEL=Object.fromEntries(CATS.map(c=>[c.key,0]));
Object.assign(DEFAULT_SEL,{real:8,hood:1,res:5,depth:0,palette:INK_PALETTE,shadow:1,highlight:2,glow:2,cast:2,outline:4,trail:1,hit:3,feel:1,impact:1});
/* the defaults the previous version shipped with: a saved pick equal to one of these was never chosen */
const V2_DEFAULT=Object.assign(Object.fromEntries(CATS.map(c=>[c.key,0])),{real:8,hood:1,res:4,depth:2,shadow:1,highlight:2,glow:2,cast:2,outline:1,trail:1,hit:3,feel:1,impact:1});
const state={sel:{...DEFAULT_SEL},tune:{...TUNE0},stance:0,stripes:0,move:"reel",speed:1,group:"Look",cat:"real",lightX:30,lightY:30};
const valid=(v,n)=>Number.isInteger(v)&&v>=0&&v<n;
function restore(saved,onlyChanged){
  for(const c of CATS){
    const v=saved.sel&&saved.sel[c.key];
    if(valid(v,c.items.length)&&!(onlyChanged&&v===V2_DEFAULT[c.key]))state.sel[c.key]=v;
  }
  for(const [key,,min,max] of TUNES){const v=saved.tune&&saved.tune[key];if(typeof v==="number"&&v>=min&&v<=max)state.tune[key]=v}
  if(valid(saved.stance,STANCES.length))state.stance=saved.stance;
  if(valid(saved.stripes,5))state.stripes=saved.stripes;
}
function load(){
  try{
    const now=JSON.parse(localStorage.getItem("ch-studio-v3")||"null");
    if(now)return restore(now,false);
    const v2=JSON.parse(localStorage.getItem("ch-studio-v2")||"null");
    if(v2)return restore(v2,true);
    /* picks saved by the first version of this page */
    const old=JSON.parse(localStorage.getItem("ch-pixel-picks")||"null");
    if(!old)return;
    for(const [from,to] of [["outline","outline"],["palette","palette"],["back","back"],["fx","hit"]])
      if(valid(old[from],16))state.sel[to]=old[from];
    /* the old combined shading now splits into a shadow and a highlight */
    if(valid(old.shade,16))[state.sel.shadow,state.sel.highlight]=[[0,0],[1,1],[2,1],[3,5],[4,0],[5,0],[6,0],[7,1],[8,1],[0,2],[3,1],[3,0],[3,0],[1,0],[12,0],[10,0]][old.shade];
    if(valid(old.style,16)){
      state.sel.res=[0,0,1,1,3,3,4,3,3,3,3,3,3,3,3,1][old.style];
      const real={8:2,9:24,14:14}[old.style];if(real!==undefined)state.sel.real=real;
      const filter={11:1,12:2,13:3}[old.style];if(filter)state.sel.filter=filter;
      if(old.style===7)state.sel.depth=5;
    }
    if(valid(old.stance,STANCES.length))state.stance=old.stance;
    if(valid(old.stripes,5))state.stripes=old.stripes;
  }catch(e){}
}
function save(){try{localStorage.setItem("ch-studio-v3",JSON.stringify({sel:state.sel,tune:state.tune,stance:state.stance,stripes:state.stripes}))}catch(e){}}
const pick=(sel,key)=>CAT[key].items[sel[key]][2];
