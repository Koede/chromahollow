/* =================== poses and animations =================== */
const BASE_POSE={x:0,y:0,c:.12,lean:.08,head:0,fa:.4,fe:.8,ba:-.15,be:.6,fl:.14,fk:-.08,bl:-.18,bk:-.06,w:1.15,rot:0,sq:1,flare:.1,alpha:1,air:0,hold:"sword",shield:0,ghost:0};
const NUM=["x","y","c","lean","head","fa","fe","ba","be","fl","fk","bl","bk","w","rot","sq","flare","alpha"];
/* key: [ticks, pose changes, flags]  t=weapon trail, h=hits Sable, p=parry contact, u=Iris is hit, s=Sable swings and misses */
const k=(d,p,f)=>[d,p||{},f||""];
const IDLES=[
 ["Breathing","Gentle rise and fall.",[k(30,{c:.12}),k(30,{c:.24,fa:.46})]],
 ["Ready Crouch","Low and coiled.",[k(24,{c:.55,lean:.35,w:1.9,fa:.2,fe:1.4}),k(24,{c:.64,lean:.38,w:1.96,fa:.2,fe:1.4})]],
 ["Resting Blade","Sword tip down.",[k(40,{lean:0,fa:.15,fe:.15,w:.2}),k(40,{lean:.03,fa:.15,fe:.22,w:.26,head:.12})]],
 ["Bouncing","Light on her feet.",[k(10,{y:-2,c:.08}),k(10,{c:.4})]],
 ["Blade on Shoulder","Casual and cocky.",[k(36,{fa:.7,fe:2.2,w:3.9,lean:-.03}),k(36,{fa:.74,fe:2.2,w:3.96,c:.22,lean:-.03})]],
 ["Wary Guard","Shield kept forward.",[k(24,{ba:1.2,be:.9,shield:1,w:.5,fa:-.1,c:.4,lean:.2}),k(24,{ba:1.26,be:.9,shield:1,w:.56,fa:-.1,c:.48,lean:.2})]],
 ["Wind-blown","Scarf and cloak stream.",[k(28,{flare:.95,lean:.02,w:.6}),k(28,{flare:.75,lean:.06,w:.66,head:-.08})]],
 ["Watchful","Looks up and around.",[k(50,{head:-.3}),k(20,{head:.14}),k(50,{head:.14,c:.2})]]
];
const STRIDE=[{fl:.75,fk:-.25,bl:-.55,bk:-.6},{fl:.05,fk:-.1,bl:.35,bk:-1.7},{fl:-.55,fk:-.6,bl:.75,bk:-.25},{fl:.35,fk:-1.7,bl:.05,bk:-.1}];
const run=(d,fn)=>STRIDE.map((legs,i)=>k(d,Object.assign({flare:.8},legs,fn(i))));
const RUNS=[
 ["Light Run","Balanced arm swing.",run(7,i=>({lean:.28,fa:[-.6,0,.9,0][i],ba:[.9,0,-.6,0][i],y:[0,-1.5,0,-1.5][i]}))],
 ["Low Sprint","Body low, arms trailing.",run(5,()=>({lean:.85,fa:-1.15,fe:-.1,ba:-1.3,be:0,w:-1.45,c:.3,flare:1}))],
 ["Upright Jog","Relaxed pace.",run(9,i=>({lean:.06,flare:.45,fa:[-.2,.2,.6,.2][i]}))],
 ["Skipping","Springy and young.",run(8,i=>({y:[0,-6,0,-6][i],lean:.1,fa:[-.5,.4,1.1,.4][i]}))],
 ["Glide Dash","Barely touches ground.",[0,1,2,3].map(i=>k(8,{fl:.55,fk:-1,bl:-.7,bk:-.5,y:[-3,-4,-3,-2][i],air:1,lean:.55,flare:1,fa:-.4,w:-.8}))],
 ["Weary Trudge","Heavy steps.",run(12,i=>({c:.4,lean:.36,flare:.2,head:.2,y:[0,-.6,0,-.6][i]}))],
 ["Blade Drag","Sword trails behind.",run(7,()=>({lean:.45,fa:-.7,fe:-.1,w:-.75}))]
];
const tuck={air:1,fl:1.8,fk:-2.3,bl:1.5,bk:-2.2,fa:1.2,fe:1.4,w:2.2};
const land=k(7,{c:.65,lean:.25}),rest=k(14);
const JUMPS=[
 ["Knee-up Leap","Classic hop.",[k(8,{c:.7,lean:.3}),k(10,{y:-16,air:1,fl:1.5,fk:-1.9,bl:-.3,bk:-.5,flare:.6,fa:1.6}),k(11,{y:-22,air:1,fl:1.2,fk:-1.7,bl:0,bk:-.8,flare:.4}),k(10,{y:-10,air:1,fl:.3,fk:-.3,bl:-.5,bk:-.5,flare:1,fa:1.9}),land,rest]],
 ["Tucked Flip","Full somersault.",[k(8,{c:.7}),k(9,{...tuck,y:-18,rot:1.6}),k(9,{...tuck,y:-24,rot:4}),k(9,{...tuck,y:-14,rot:TAU}),land,rest]],
 ["Cloak Spread","Arms wide, slow fall.",[k(8,{c:.7}),k(12,{y:-22,air:1,fl:.1,bl:-.1,fa:1.9,fe:.1,ba:-1.9,be:0,flare:1.2}),k(26,{y:-14,air:1,fl:.2,bl:-.2,fa:1.7,ba:-1.7,flare:1.3}),k(8,{y:-3,air:1,flare:.9}),land,rest]],
 ["Dive Strike","Leap, then stab down.",[k(8,{c:.7}),k(11,{y:-24,air:1,fa:3,fe:.3,w:3.3,fl:1.3,fk:-1.8}),k(9,{y:-24,x:6,air:1,fa:.5,fe:0,w:.25,lean:.5}),k(5,{x:14,fa:.5,fe:0,w:.2,lean:.55,c:.9,flare:1},"th"),k(16,{x:14,c:.85,lean:.5,fa:.5,w:.2}),rest]],
 ["Double Jump","Second burst in the air.",[k(7,{c:.7}),k(9,{y:-13,air:1,fl:1,fk:-1.4}),k(6,{y:-12,...tuck}),k(10,{y:-27,air:1,fl:.1,bl:-.5,flare:1.2,fa:2.4}),k(16,{y:-8,air:1,flare:.9}),land,rest]],
 ["Straight Hop","Stiff and small.",[k(8,{c:.5}),k(12,{y:-12,air:1,fl:.05,fk:-.05,bl:-.05,bk:-.05}),k(12,{y:-1,air:1}),land,rest]]
];
const LIGHTS=[
 ["Flowing Arcs","Down, up, big finisher.",[k(7,{fa:2.7,fe:.7,w:3.6,lean:-.05}),k(5,{fa:.9,fe:.2,w:.45,lean:.35,x:5,fl:.7,bl:-.5,c:.25},"th"),k(6,{fa:.4,fe:.1,w:.2,x:5,lean:.3,fl:.7,bl:-.5,c:.25}),k(5,{fa:2.5,fe:.4,w:3.2,x:8,c:.2},"th"),k(9,{fa:3.3,fe:1,w:4.4,lean:-.2,x:7,flare:.5}),k(6,{fa:1,fe:.1,w:.55,lean:.55,x:13,c:.55,fl:.9,bl:-.7,flare:.9},"th"),k(10,{fa:.7,fe:.1,w:.35,lean:.45,x:13,c:.5,fl:.9,bl:-.7}),rest]],
 ["Needle Thrusts","Quick stabs, deep lunge.",[k(8,{fa:-.7,fe:2.1,w:1.57}),k(4,{fa:1.55,fe:.05,w:1.57,lean:.3,x:6,fl:.8,bl:-.6},"th"),k(6,{fa:-.5,fe:2,w:1.8,x:4}),k(4,{fa:1.8,fe:0,w:1.9,lean:.25,x:8,fl:.8,bl:-.6},"th"),k(10,{fa:-.9,fe:2.2,w:1.57,x:4,c:.4}),k(5,{fa:1.45,fe:0,w:1.5,lean:.75,x:15,c:.65,fl:1.2,bl:-1,flare:1},"th"),k(12,{fa:1.45,fe:0,w:1.5,lean:.7,x:15,c:.65,fl:1.2,bl:-1}),rest]],
 ["Spin Chain","Turns through every cut.",[k(7,{fa:-1.1,fe:0,w:-1.3,sq:.5}),k(5,{fa:1.5,fe:0,w:1.7,x:4,lean:.2},"th"),k(5,{fa:1.5,fe:0,w:1.7,sq:-.7,x:6,flare:.8}),k(5,{fa:1.5,fe:0,w:1.65,x:9,lean:.2,flare:1},"th"),k(6,{fa:1.7,fe:0,w:2.2,sq:-1,x:10,y:-5,air:1,fl:.6,fk:-1.2,flare:1.2}),k(6,{fa:1.2,fe:0,w:.9,x:14,lean:.35,c:.4,flare:1},"th"),k(14,{x:14,c:.3,fa:1,w:.9}),rest]],
 ["Rising Chain","Climbs into the air.",[k(7,{fa:.1,fe:.3,w:-.4,c:.55,lean:.3}),k(5,{fa:2.1,fe:.4,w:2.9,x:4},"th"),k(6,{fa:.2,fe:.3,w:-.3,x:5,c:.45}),k(5,{fa:2.4,fe:.3,w:3.1,x:8,y:-7,air:1,fl:.8,fk:-1.2},"th"),k(6,{fa:.2,fe:.3,w:-.2,x:9,y:-7,air:1,fl:.8,fk:-1.2}),k(6,{fa:3,fe:.1,w:3.4,x:12,y:-20,air:1,fl:1.2,fk:-1.6,flare:1},"th"),k(14,{x:13,y:-10,air:1,fa:2,w:2.4,flare:.9}),k(8,{x:13,c:.6}),rest]],
 ["Reverse Grip","Blade held backward.",[k(8,{fa:-.6,fe:1.8,w:-2}),k(5,{fa:1.5,fe:.4,w:.2,x:6,lean:.35,fl:.7,bl:-.5},"th"),k(6,{fa:2.2,fe:.9,w:.6,x:6}),k(5,{fa:.9,fe:.9,w:-1.9,x:9,lean:.25},"th"),k(9,{fa:-.9,fe:1.4,w:-2.6,c:.55,x:8}),k(5,{fa:1.9,fe:.1,w:.1,x:14,lean:.5,c:.4,flare:.9},"th"),k(14,{fa:1.8,w:.1,x:14,c:.35}),rest]],
 ["Blade Dance","Forward, behind, forward.",[k(8,{fa:2.6,w:3.4,ba:-1}),k(5,{fa:1.1,w:.8,x:5,fl:1,bl:-.2,lean:.2},"th"),k(8,{fa:-1.3,fe:0,w:-1.7,sq:.8,x:3,fl:-.3,bl:.5}),k(5,{fa:-1.8,fe:0,w:-2.8,x:1,lean:-.25},"th"),k(9,{fa:-.5,w:-.8,x:6,y:-6,air:1,fl:1.5,fk:-1.7,flare:1}),k(6,{fa:2,fe:.1,w:2.1,x:13,lean:.3,flare:1},"th"),k(12,{fa:2.2,w:2.8,x:13,ba:-1.2}),rest]],
 ["Hard Chops","Three downward blows.",[k(9,{fa:3,fe:.8,w:3.8,lean:-.1}),k(4,{fa:1,w:.8,x:3,lean:.3,c:.35},"th"),k(9,{fa:3,fe:.8,w:3.8,x:3}),k(4,{fa:1,w:.7,x:7,lean:.4,c:.45},"th"),k(12,{fa:3.3,fe:1,w:4.3,x:7,lean:-.2}),k(5,{fa:.7,fe:.1,w:.3,x:12,lean:.6,c:.75},"th"),k(14,{fa:.7,w:.3,x:12,lean:.55,c:.7}),rest]],
 ["Flicker Strikes","Vanishing in and out.",[k(6,{fa:2.4,w:3.4,c:.4}),k(3,{fa:1,w:.6,x:11,lean:.5,alpha:.55,ghost:1,flare:1},"th"),k(4,{fa:2.4,w:3,x:-5,alpha:.3,ghost:1}),k(3,{fa:2.2,w:2.7,x:9,lean:.3,ghost:1,flare:1},"th"),k(4,{fa:-.6,w:-.9,x:0,alpha:.3,ghost:1}),k(3,{fa:1.55,fe:0,w:1.57,x:16,lean:.7,c:.4,ghost:1,flare:1},"th"),k(16,{fa:1.55,w:1.57,x:16,c:.4,lean:.4}),rest]],
 ["Kick Finisher","Two cuts and a kick.",[k(7,{fa:2.6,w:3.5}),k(5,{fa:.9,w:.5,x:5,lean:.3},"th"),k(6,{fa:.5,w:.2,x:5}),k(5,{fa:2.4,w:3.1,x:8},"th"),k(8,{x:8,c:.7,lean:.2,fa:-.4,w:-.6}),k(5,{x:15,fl:1.75,fk:-.05,bl:-.2,lean:-.5,fa:-.8,w:-1.2,ba:-1.2,c:0,y:-4,air:1,flare:.9},"th"),k(12,{x:14,fl:1.4,fk:-.4,lean:-.3,y:-2,air:1}),rest]],
 ["Air Combo","Jumps in, cuts while falling.",[k(6,{c:.7}),k(9,{x:5,y:-20,air:1,fa:2.8,w:3.7,fl:1.2,fk:-1.7}),k(5,{x:9,y:-20,air:1,fa:.9,w:.5,fl:1,fk:-1.5,lean:.3},"th"),k(5,{x:11,y:-19,air:1,fa:2.5,w:3.2,fl:1,fk:-1.5},"th"),k(7,{x:12,y:-21,air:1,fa:3.3,w:4.4,rot:-.3,flare:.8}),k(6,{x:15,y:-6,air:1,fa:.8,w:.3,lean:.5,flare:1},"th"),k(8,{x:15,c:.8,w:.3,fa:.8}),rest]]
];
const two=p=>Object.assign({hold:"axe",ba:(p.fa||0)-.3,be:p.fe||0},p);
const swap=k(12,{hold:"reach",fa:3.6,fe:1.5,lean:.02});
const HEAVIES=[
 ["Overhead Chop","Sable's training swing.",[swap,k(18,two({fa:3.2,fe:.7,w:3.9,lean:-.28,c:.2})),k(6,two({fa:.9,fe:.2,w:.55,lean:.55,c:.65,x:8,fl:.8,bl:-.6}),"th"),k(18,two({fa:.8,fe:.1,w:.45,lean:.55,c:.7,x:8,fl:.8,bl:-.6})),k(14,two({fa:.6,fe:.6,w:1,x:6})),rest]],
 ["Wide Sweep","Flat swing from behind.",[swap,k(18,two({fa:-1.2,fe:.2,w:-1.7,sq:.7,lean:-.12,c:.35})),k(7,two({fa:1.6,fe:0,w:1.9,lean:.35,x:7,c:.35,fl:.8,bl:-.6,flare:.9}),"th"),k(14,two({fa:2.4,fe:.3,w:3,x:8,lean:.15,flare:.5})),k(14,two({fa:.9,fe:.6,w:1.4,x:6})),rest]],
 ["Rising Cleave","From the floor upward.",[swap,k(18,two({fa:-.3,fe:.2,w:-.8,c:.95,lean:.55})),k(7,two({fa:2.7,fe:.2,w:3.5,y:-7,x:9,lean:-.22,air:1,flare:.9}),"th"),k(14,two({fa:3.1,fe:.4,w:4.1,y:-9,x:10,air:1})),k(10,two({fa:1.5,w:2,x:9,c:.5})),rest]],
 ["Full Spin","Two turns with the axe out.",[swap,k(14,two({fa:-1.1,w:-1.6,sq:.8,c:.4})),k(5,two({fa:1.55,fe:0,w:1.62,x:4,flare:1}),"th"),k(5,two({fa:1.55,fe:0,w:1.62,sq:-1,x:6,flare:1.2})),k(5,two({fa:1.55,fe:0,w:1.62,x:9,flare:1.2}),"th"),k(6,two({fa:1.55,fe:0,w:1.62,sq:-.6,x:10,flare:1})),k(8,two({fa:1.8,fe:0,w:2.1,x:11,c:.5,lean:.2})),k(18,two({fa:1,w:1,x:11,c:.5})),rest]],
 ["Leaping Slam","Jump and crash down.",[swap,k(10,two({fa:2.8,w:3.6,c:.85})),k(14,two({fa:3.3,fe:.6,w:4,y:-24,x:7,air:1,fl:1.3,fk:-1.9,lean:-.15,flare:.8})),k(7,two({fa:.5,fe:.1,w:.25,y:0,x:16,c:1,lean:.7,flare:1}),"th"),k(24,two({fa:.5,fe:.1,w:.22,x:16,c:.98,lean:.68})),rest]],
 ["Drag and Rip","Haul it along, tear upward.",[swap,k(12,two({fa:-.6,fe:-.1,w:-1,lean:.55,c:.45})),k(8,two({fa:-.7,fe:-.1,w:-1,lean:.65,c:.4,x:7,fl:.8,bl:-.6,flare:.9})),k(8,two({fa:-.6,fe:-.1,w:-.95,lean:.65,x:11,fl:-.4,bl:.7,flare:1})),k(7,two({fa:2.6,fe:.2,w:3.2,x:15,lean:-.12,flare:.7}),"th"),k(18,two({fa:2.8,fe:.4,w:3.7,x:15,lean:-.18})),rest]],
 ["Executioner","Long pause, sudden drop.",[swap,k(14,two({fa:3,fe:.5,w:3.4,lean:-.1})),k(36,two({fa:3.3,fe:.7,w:4,lean:-.3,c:.1})),k(3,two({fa:.7,fe:.1,w:.35,lean:.65,x:10,c:.75,fl:.9,bl:-.7}),"th"),k(28,two({fa:.65,fe:.1,w:.3,lean:.65,x:10,c:.8,fl:.9,bl:-.7})),rest]],
 ["Haft and Head","Shove, then chop.",[swap,k(10,two({fa:.2,fe:1.6,w:3.1})),k(5,two({fa:1.5,fe:0,w:3.1,x:8,lean:.45,fl:.8,bl:-.6}),"h"),k(12,two({fa:3.1,fe:.7,w:3.9,x:7,lean:-.2})),k(6,two({fa:.9,w:.55,lean:.55,x:11,c:.6}),"th"),k(20,two({fa:.8,w:.5,lean:.5,x:11,c:.6})),rest]]
];
const guard={ba:1.7,be:.7,shield:1,fa:-.2,w:.6,c:.3,lean:.05};
const riposte=[k(7,{fa:2.9,w:3.6,x:0}),k(5,{fa:1,w:.5,x:8,lean:.45,c:.3,fl:.8,bl:-.6,flare:.8},"th"),k(10,{fa:.8,w:.35,x:8,lean:.35}),rest];
const parry=(pre,contact,after)=>[k(14),...pre,k(5,contact,"p"),...after,...riposte];
const PARRIES=[
 ["Shield Raise","Simple block and riposte.",parry([k(10,guard)],guard,[k(12,{...guard,x:-3,lean:-.1,c:.42})])],
 ["Shield Slash","Outward bash, the white attack.",parry([k(10,{ba:-.8,be:1.4,shield:1,lean:-.1,c:.3})],{ba:1.9,be:.2,shield:1,lean:.3,x:5,fa:-.6,w:-.4},[k(10,{ba:2.8,be:.2,shield:1,lean:.2,x:5,fa:-.6,w:-.4})])],
 ["Low Brace","Drops behind the shield.",parry([k(10,{ba:2.2,be:.6,shield:1,c:.95,lean:.25,fa:-.5,w:-.9})],{ba:2.35,be:.6,shield:1,c:1.05,lean:.2,fa:-.5,w:-.9},[k(12,{ba:2.1,be:.5,shield:1,c:.9,x:-4,fa:-.5,w:-.9})])],
 ["Backhand Swat","Flicks the blow aside.",parry([k(10,{ba:.3,be:1.9,shield:1,sq:.8})],{ba:2.3,be:.1,shield:1,lean:.2,x:3},[k(10,{ba:3.2,be:-.3,shield:1,lean:-.05,x:2,sq:.85})])],
 ["Turning Deflect","Spins the force away.",parry([k(10,{ba:1.4,be:.5,shield:1,sq:-.5,c:.3})],{ba:1.8,be:.4,shield:1,x:2,flare:1},[k(7,{ba:1.8,shield:1,sq:-1,x:-2,flare:1.2}),k(7,{ba:1.8,shield:1,x:-2,flare:.8})])],
 ["Cross Guard","Sword and shield together.",parry([k(10,{ba:1.7,be:.6,shield:1,fa:1.5,fe:.7,w:2.9,c:.4})],{ba:1.9,be:.6,shield:1,fa:1.8,fe:.8,w:3.1,c:.55},[k(12,{ba:2.4,be:.2,shield:1,fa:2.5,w:3.8,lean:.2,x:3})])],
 ["Step-in Parry","Meets it early, moving forward.",parry([k(9,{ba:.9,be:1,shield:1,x:-2,c:.4})],{...guard,ba:1.9,x:8,lean:.38,fl:.9,bl:-.7},[k(10,{...guard,ba:2.2,x:9,lean:.3,fl:.9,bl:-.7})])],
 ["Overhead Cover","Shield above the head.",parry([k(10,{ba:2.9,be:.2,shield:1,c:.45,fa:-.3,w:.2})],{ba:3.05,be:.15,shield:1,c:.7,fa:-.3,w:.2},[k(10,{ba:2.6,be:0,shield:1,c:.35,lean:-.1})])],
 ["Rebound Flip","Rides the impact backward.",parry([k(10,guard)],guard,[k(8,{...tuck,x:-8,y:-14,rot:-2.8,shield:1,ba:1.5}),k(8,{...tuck,x:-14,y:-12,rot:-TAU,shield:1,ba:1.5}),k(8,{x:-14,c:.75,lean:.3})])]
];
const dodge=(a)=>[k(18),...a,k(14),rest];
const DODGES=[
 ["Low Slide","Under the swing on her back.",dodge([k(5,{c:.5,lean:-.3}),k(9,{x:20,lean:-1.05,c:.2,fl:1.5,fk:-.1,bl:.9,bk:-1.9,fa:-1,ba:-1.4,flare:1.2,w:-1.2},"s"),k(9,{x:24,lean:-.8,c:.3,fl:1.4,bl:.8,bk:-1.8,w:-1}),k(10,{x:24,c:.7})])],
 ["Shoulder Roll","Tucks and tumbles.",dodge([k(5,{c:.8,lean:.7}),k(9,{...tuck,x:12,y:5,rot:3.1},"s"),k(9,{...tuck,x:23,y:3,rot:TAU}),k(10,{x:24,c:.75,lean:.35})])],
 ["Blink","Gone, then elsewhere.",dodge([k(5,{c:.5,alpha:0,sq:.4},"s"),k(7,{x:24,alpha:0}),k(5,{x:24,alpha:1,c:.5,flare:1})])],
 ["Backflip","Away and over.",dodge([k(5,{c:.8}),k(9,{...tuck,x:-8,y:-18,rot:-3.1},"s"),k(9,{...tuck,x:-18,y:-10,rot:-TAU}),k(9,{x:-18,c:.75,lean:.2})])],
 ["Hop Back","Short, safe step.",dodge([k(5,{c:.55,lean:.2}),k(8,{x:-13,y:-7,air:1,lean:-.25,flare:.4,fl:.8,fk:-1},"s"),k(7,{x:-17,c:.6}),k(8,{x:-17})])],
 ["Cloak Fold","Turns edge-on and slips by.",dodge([k(5,{sq:.2,flare:1.3,c:.3},"s"),k(9,{x:22,sq:.2,flare:1.5,lean:.4,alpha:.7}),k(7,{x:24,flare:1,c:.35})])],
 ["Phase Dash","Streaks forward with echoes.",dodge([k(5,{c:.6,lean:.3}),k(8,{x:27,lean:.95,c:.2,fl:-.5,bl:-1,fk:-.4,fa:-1.3,ba:-1.5,w:-1.5,flare:1.3,ghost:1,air:1,y:-2},"s"),k(8,{x:28,c:.7,lean:.45,ghost:1})])],
 ["Duck Under","Stays put, drops flat.",dodge([k(7,{c:1.15,lean:.65,head:.2,fa:-.4,w:-.5},"s"),k(14,{c:1.18,lean:.7,head:.2,fa:-.4,w:-.5}),k(8,{c:.4})])]
];
const hurt=a=>[k(14),k(14,{c:.15}),k(2,{c:.15},"u"),...a,rest];
const HURTS=[
 ["Knockback","Thrown backward.",hurt([k(9,{x:-12,y:-6,air:1,lean:-.55,head:-.35,fa:-.8,ba:-1.2,fl:.8,fk:-.5,flare:.6,w:-.3}),k(10,{x:-16,c:.55,lean:-.2}),k(18,{x:-16,c:.4})])],
 ["Spin Out","Whirled around.",hurt([k(7,{x:-6,sq:-1,lean:-.3,flare:1,fa:2}),k(7,{x:-11,lean:-.35,flare:1,fa:1.6}),k(7,{x:-14,sq:-.8,lean:-.2}),k(16,{x:-15,c:.5})])],
 ["To One Knee","Drops, then rises.",hurt([k(9,{x:-6,fl:1.4,fk:-1.5,bl:-.15,bk:-1.6,lean:.3,head:.4,fa:.4,w:.1,c:0}),k(30,{x:-6,fl:1.4,fk:-1.5,bl:-.15,bk:-1.6,lean:.38,head:.45,fa:.4,w:.1,c:0}),k(12,{x:-6})])],
 ["Tumble","Rolls end over end.",hurt([k(9,{...tuck,x:-10,y:-8,rot:-3}),k(9,{...tuck,x:-19,y:3,rot:-TAU}),k(18,{x:-20,c:1,lean:.4}),k(10,{x:-18})])],
 ["Stiff Flinch","A small jolt.",hurt([k(6,{x:-4,lean:-.28,head:-.45,fa:1.3,ba:-.9}),k(14,{x:-5,lean:-.1,head:-.1})])],
 ["Crumple","Folds forward.",hurt([k(9,{x:-4,c:1.1,lean:.85,head:.5,fa:.1,fe:.1,w:.1}),k(26,{x:-4,c:1.15,lean:.9,head:.55,fa:.1,w:.1}),k(14,{x:-4,c:.4,lean:.25})])]
];
const MOVE_SETS={idle:IDLES,run:RUNS,jump:JUMPS,light:LIGHTS,heavy:HEAVIES,parry:PARRIES,dodge:DODGES,hurt:HURTS};
const MOVE_NAMES={reel:"Fight reel",idle:"Idle",run:"Run",jump:"Jump",light:"Gray combo",heavy:"Black axe",parry:"White parry",dodge:"Dodge",hurt:"Hurt"};
