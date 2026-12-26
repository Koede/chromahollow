// Bakes every picture the game draws: node bake.js
// Runs the four bake scripts one after another, each in its own process:
//   bake-gray.js        Gray Hollow: Iris, Sable, the husks, the bell keeper, the effects, the stage
//   bake-foes.js        the other worlds' foes and husks, and the Sanctum's (foe-designs.js says who is who)
//   bake-red.js         the Red Kingdom's figures: war beasts, the bolt thrower, the banner bearer,
//                       the beast keeper, and Iris with her first stripe
//   bake-red-stage.js   the Red Kingdom itself, from godot/red.json
//   bake-home.js        the red accents of the walk home, from godot/level.json (needs bake-gray.js first)
// Each can also be run alone, and the first two take the parts to bake as arguments
// (node bake-gray.js sable stage, node bake-red.js beast).
// Afterwards let Godot re-import: godot --headless --path godot --import
const {spawnSync}=require("child_process"),path=require("path");
for(const script of ["bake-gray.js","bake-foes.js","bake-red.js","bake-red-stage.js","bake-home.js"]){
  console.log("\n== "+script);
  const done=spawnSync(process.execPath,[path.join(__dirname,script)],{stdio:"inherit"});
  if(done.status!==0)process.exit(done.status||1);
}
