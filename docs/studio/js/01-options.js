/* =================== option lists =================== */
const R=(heads,bulk,face,detail,extra)=>Object.assign({heads,bulk,face,detail},extra);
const REALISM=[
 ["Stick Figure","Barest read of the pose.",R(5,.45,"shadow",0,{stick:1})],
 ["Napkin Doodle","Thin wobbly limbs, loose cloak.",R(4,.5,"shadow",0,{thin:1,wobble:1})],
 ["Tiny Mascot","Two heads tall, round and soft.",R(2,1.3,"shadow",1)],
 ["Super-Deformed","Huge head, big expressive eye.",R(2.4,1.2,"anime",2)],
 ["Chunky Knight","Thick retro platformer hero.",R(2.8,1.55,"shadow",2)],
 ["Pale Mask","Small quiet figure, white face.",R(2.7,.65,"mask",1)],
 ["Rubber Hose","1930s noodle limbs, big gloves.",R(3,.75,"cartoon",1,{hose:1})],
 ["Storybook","Gentle, rounded picture-book child.",R(3.1,1.1,"cartoon",2)],
 ["Hooded Wanderer","Four heads. Agile and readable.",R(4,.9,"shadow",2)],
 ["Cozy Indie","Stubby and friendly.",R(3.3,1.25,"shadow",2)],
 ["Saturday Cartoon","Clean TV animation.",R(3.8,.95,"cartoon",2)],
 ["Paper Cutout","Flat pieces joined by pins.",R(4,1.1,"cartoon",1,{joints:1})],
 ["Wooden Marionette","Visible joints, doll-like.",R(4.6,.85,"mask",1,{joints:1})],
 ["Wisp Spirit","No legs, trailing cloth.",R(3.6,.9,"shadow",2,{wisp:1})],
 ["Shadow Puppet","Pure black silhouette.",R(4.8,.8,"shadow",1,{silhouette:1})],
 ["Anime Action","Lean, large eye, sharp pose.",R(5.4,.85,"anime",3)],
 ["Sharp Manga","Taller and thinner.",R(6.4,.72,"anime",3)],
 ["Gothic Pilgrim","Heavy cloth, hidden face.",R(6,1.05,"shadow",4)],
 ["Western Comic","Strong shapes, hard shadows.",R(6,1.2,"real",3,{comic:1})],
 ["Grounded Semi-real","Believable but simplified.",R(5.6,.95,"real",3)],
 ["Heroic Proportions","Broad and powerful.",R(7,1.3,"real",3)],
 ["True-to-life Teen","Realistic build and face.",R(6.7,.88,"real",4)],
 ["Gritty Realist","Realistic with rough texture.",R(7,1,"real",4,{grit:1})],
 ["Painterly Realist","Realistic with soft brush noise.",R(7.3,.95,"real",4,{paint:1})],
 ["Expressionist","Stretched, eerie, very tall.",R(8.4,.6,"shadow",2)]
];
const names=list=>list.map((x,i)=>[x[0],x[1],i]);
const HOODS=names([["Round","Simple soft hood."],["Pointed","Peak swept back."],["Long Tail","Floppy liripipe."],["Deep Cowl","Face lost in shadow."],["Peaked Brim","Jutting front."],["Twin Points","Two ear-like tips."],["Hood Down","Shows hair. The doc says hooded."],["Veil","Long drape behind."]]);
const HAIRS=names([["Side Sweep","Fringe over the hidden eye."],["Long Strand","One lock to the chest."],["Blunt Bangs","Straight cut."],["Braid","Over the shoulder."],["Ponytail","Out the back."],["Wild Tufts","Unkempt spikes."]]);
const EYES=names([["Round Glow","Plain bright dot."],["Tall Oval","Wide-open look."],["Slit","Narrow and fierce."],["Flare Trail","Light streams backward."],["Star Spark","Four-point glint."],["Square","One hard pixel block."]]);
const CLOAKS=names([["Short Tattered","The doc's look."],["Short Clean","Neat hem."],["Split Tails","Two long ends."],["Long Pilgrim","Down to the shins."],["Poncho","Wide triangle."],["Capelet","Shoulders only."],["Wrapped Coat","Close fit with belt."],["Ragged Mantle","Torn and uneven."]]);
const SCARVES=names([["Long Trailing","The doc's look."],["Twin Tails","Two streamers."],["Huge Billow","Big soft mass."],["Thin Ribbon","Fine and very long."],["Short Wrap","Little tail."],["Frayed","Broken into scraps."],["High Loop","Covers the chin."],["Ground Dragger","Heavy, sweeps the floor."]]);
const LEGS=names([["Wrapped Feet","Cloth bindings."],["Tall Boots","To the knee."],["Bare Shins","Poor village child."],["Baggy Trousers","Loose and wide."],["Greaves","Metal shin guards."],["Soft Shoes","Small and light."]]);
const SWORDS=names([["Plain Blade","The doc's gray sword."],["Short Knife","Close and quick."],["Needle","Long and thin."],["Curved","Single sweeping edge."],["Broad","Wide training blade."],["Notched","Chipped from use."],["Leaf Blade","Swells near the tip."],["Wooden","Practice sword."]]);
const AXES=names([["Crescent","Classic war axe."],["Double Bit","Two blades."],["Bearded","Long lower edge."],["Great Slab","Huge block."],["Hook and Pick","Blade with spike."],["Half Moon","Full rounded edge."],["Broken Edge","A bite missing."],["Long Haft","Extra reach."]]);
const SHIELDS=names([["Small Round","The doc's white shield."],["Ring","Open center."],["Kite","Tall point."],["Square Buckler","Hard corners."],["Wide Disc","More cover."],["Spiked","Pointed boss."],["Cracked","Already battered."],["Hexagon","Six sides."]]);
const PALS_C=names([["None","Iris walks alone."],["Gray Sprite","The doc's small creature."],["Cracked Paintbrush","The doc's other idea."],["Moth","New idea, not in the doc."],["Lantern","New idea, not in the doc."],["Ink Kitten","New idea, not in the doc."]]);
const RES=[["15 px","Icon sized.",1/3],["22 px","8-bit scale.",.5],["29 px","Small modern pixel.",2/3],["44 px","16-bit scale.",1],["59 px","Detailed sprite.",4/3],["88 px","Hi-bit.",2],["176 px","HD pixel art.",4],["Smooth","No visible pixel steps.",4,true]].map(x=>[x[0],x[1],{s:x[2],smooth:!!x[3]}]);
const DEPTHS=[["Full Range","Continuous gray.",0],["4-bit","16 values.",16],["5 Values","The palette's own steps.",5],["2-bit","4 values.",4],["3 Values","Dark, mid, light.",3],["1-bit","Black or white.",2]];
const SHADOWS=names([["No Shadow","Flat color."],["Hard Cel","One crisp shadow shape."],["Two-step Cel","Shadow and deep shadow."],["Soft Gradient","Gradual falloff."],["Checker Edge","Checkerboard transition."],["Ordered Dither","4x4 pattern."],["Grain","Speckled shadow."],["Line Hatching","Striped shadow."],["Crosshatch","Etched shadow."],["Noir Black","Shadow goes nearly black."],["Contact Only","Only where parts overlap."],["Rounded","Soft with overlaps, most realistic."],["Halftone","Comic print dots."],
 ["Dithered Two-step","Shadow and deep shadow, checkered together."],["Dithered Noir","Near-black shadow in a checker."],["Dithered Rounded","Rounded falloff, as a dot pattern."],["Dithered Contact","Checker only where parts overlap."]]);
const HIGHLIGHTS=names([["No Highlight","Light only lifts the shadow."],["Cel Patch","Crisp bright shape."],["Thin Rim","One bright edge toward the light."],["Heavy Rim","Two-pixel bright edge."],["Specular Glints","Sparks on metal."],["Soft Sheen","Gentle brightening."],["Dithered","Speckled highlight."],["Rim and Bounce","Bright edge plus faint far edge."],["Cloth Streaks","Lines across lit fabric."],["Two-step","Bright and brightest."],["Back Halo","Edge away from the light."],
 ["Checker Rim","Rim toward the light, checkered."],["Dithered Heavy Rim","Two-pixel rim, checkered."],["Dithered Two-step","Bright rim, checkered light inside."]]);
const GLOWS=names([["No Glow","Nothing shines."],["Pinpoint","Four pixels around the eye."],["Soft Halo","Round eye glow."],["Dithered Aura","Pixel speckle glow."],["Ember Trail","Eye light lingers behind."],["Pulse","Breathing glow."],["Eye and Shield","Parry shield shines."],["Eye and Blade","Weapon edge shines."],["Eye and Stripes","Scarf trophies shine."],["Radiant","Everything shines."],["Lit Face","The eye colors her face and cloth."],["Lamps Only","Light sources bloom, she does not."],
 ["Dithered Lamps","Lamps and eye bloom as dot patterns."],["Dithered Radiant","Everything shines, in dots."],["Checker Bloom","Lamps get a hard checkered halo."],["Dithered Light Pools","Light on the scenery falls in dots, not bands."]]);
const CASTS=names([["No Cast Shadow","Floats free."],["Round Blob","Simple oval."],["Stretched","Her shape, thrown from the light."],["Long and Hard","Dramatic and dark."],["Dithered Blob","Pixel speckle oval."],["One per Light","Several faint shadows."],["Wet Floor","Reflection."],["Wall Shadow","Thrown on the scenery."],
 ["Dithered Stretched","Her shape from the light, in a checker."],["Dithered Long","Long and hard, as a checker."],["Fading Dither","Solid at the feet, thinning to dots."],
 ["Dithered per Light","One speckled shadow per light."],["Dithered Wall","Checker shadow on the scenery."],["Sparse Dither","Light dot screen, barely there."]]);
const RIGS=names([["Scene Lights","Whatever the backdrop contains."],["Moonlight","High and distant."],["Passing Lantern","A light that moves past."],["Twin Torches","Flicker from both sides."],["Lightning","Dark, then sudden flashes."],["Sweeping Dawn","The sun crosses the sky."],["Swinging Lamp","Overhead and swaying."],["Low Fire","Lit from the floor."],["Key and Back","Main light plus a back light."],["Red Restored","Colored light after Crimson returns."],["Blue Restored","Colored light after Azure returns."],["Flat Daylight","Even light, for comparison."],["Drag Your Own","Drag on the stage to place it."]]);
const DRAG_RIG=12;
const OUTLINES=names([["None","Shapes carry themselves."],["Black 1px","Dependable default."],["Square Corners","Filled at corners."],["Thick 2px","Bold."],["Selective","Darker shade of the fill."],["Shadow Side","Right and bottom only."],["Lit Edge","Pale top and left."],["White","Pops off dark rooms."],["Double","Black then white."],["Drop Shadow","Offset copy behind."],["Inner Lines","Separates parts only."],["Broken Line","Airy gaps."],["Dither Halo","Speckled aura."],["Stance Edge","Takes the eye color."],["Weighted","Heavier underneath."],["Hollow","Line art."]]);
const PALETTES=[
 ["True Neutral","Restored color stands out most.","#111111 #3a3a3a #6b6b6b #a6a6a6 #e8e8e8"],["Charcoal","Low and heavy.","#08080a #1c1c1f #35353a #5a5a60 #9a9aa0"],
 ["Fog","Washed out.","#55585a #7b7f82 #9da1a3 #c0c3c5 #e6e8e9"],["High Contrast","Hard black and white.","#000000 #1a1a1a #808080 #e0e0e0 #ffffff"],
 ["Newsprint","Warm paper gray.","#1d1b19 #46423d #77716a #b3aca2 #e4ddd0"],["Cold Ash","Blue-tinted gray.","#0d1117 #2b3440 #546170 #8d9aa8 #dce4ec"],
 ["Warm Soot","Brown-tinted gray.","#14100e #3b322d #6a5d54 #a39488 #e9ddd2"],["Blue Hour","Competes with Azure.","#0b0f1e #232b4a #45527a #7c89ad #cdd5ee"],
 ["Moonlight","Pale green-blue night.","#0a1014 #1f3038 #3f5a63 #7f9ea4 #d8f0ea"],["Violet Dusk","Competes with purple.","#100c18 #2c2440 #52476a #8a7ea0 #e0d8ee"],
 ["Sepia","Old photograph.","#1e120a #4a3220 #7d5c3e #b59270 #efdcc0"],["Bone","Ancient ruins.","#1a1815 #4d473c #8a8272 #c4bba6 #f4eedd"],
 ["Pocket Green","Handheld homage.","#0f380f #214a21 #306230 #8bac0f #9bbc0f"],["Ink and Paper","Navy on cream.","#1b1b2f #34344a #6a6a78 #c9c5b5 #f5f1e1"],
 ["Iron and Rust","Faint red cast.","#120d0c #342725 #5f4a45 #97807a #d9cbc6"],["Deep Teal","Drowned and green.","#06120f #12302a #285248 #57897b #bfe3d5"],
 ["Slate","Cool stone.","#101418 #333b44 #5c6670 #97a1ab #e1e6ea"],["Parchment","Old map.","#2a2118 #5b4c3a #8f7d62 #c9b794 #f2e6c8"],
 ["Midnight","Very dark blue.","#04050a #11152a #252c4c #475077 #8d97c0"],["Overexposed","Bleached bright.","#3a3a3a #8a8a8a #bdbdbd #e6e6e6 #ffffff"],
 ["Hollow Ink","The house style: violet shadow, bone light.","#0f0b16 #2e2840 #5d5770 #a9a2ac #f3eee6"]
];
const INK_PALETTE=20;
const FILTERS=names([["Clean","No screen effect."],["LCD Grid","Gaps between pixels."],["CRT Scanlines","Dark rows."],["Dot Matrix","Round dot mask."],["Vignette","Dark corners."],["Film Grain","Moving speckle."],["Soft Bloom","Glowing lights."],["Letterbox","Cinema bars."]]);
const BACKS=names([["Rooftops","Gray Hollow village."],["Fog Banks","Posts in mist."],["Pale Moon","One huge disc."],["Rain","Slanting streaks."],["Ashfall","Flakes over ruins."],["Dithered Dusk","Banded sky."],["Cathedral","Arched windows."],["Dead Trees","Bare branches."],["Aqueduct","Arched bridge."],["Broken Columns","Fallen hall."],["Chains","Hung from the dark."],["Lit Windows","Someone is home."],["Far Peaks","Layered distance."],["Clock Tower","Stopped clock."],["Graveyard","Leaning stones."],["Blank","Just a floor."],["Library","Empty shelves."],["Foundry","Cold chimneys."],["Drowned Hall","Arches in water."],["Overgrowth","Hanging vines."]]);
const TRAILS=names([["None","Weapon only."],["Crescent","Thin bright arc."],["Wide Ribbon","Full blade sweep."],["Solid Smear","One stretched shape."],["Ghost Blades","Repeated weapon."],["Dithered Wake","Speckled sweep."],["Speed Lines","Three thin arcs."],["Ink Stroke","Black brush mark."],["Spark Trail","Dots along the tip."],["Stance Arc","Arc in the eye color."],["Body Afterimage","Whole body echoes."]]);
const EFFECTS=names([["Slash Arc","Clean crescent."],["Twin Crescents","Crossing cuts."],["Starburst","Rays from contact."],["Cross Glint","Sharp parry tell."],["Shock Ring","Expanding circle."],["Shards","Falling chips."],["Speed Lines","Rushing streaks."],["Afterimage","Fading copies."],["Dust","Puffs at the feet."],["Ink Splash","Black blots."],["White Flash","Screen blinks."],["Impact Frame","Screen inverts."],["Dither Smear","Speckled wedge."],["Crack","Jagged fracture."],["Motes","Rising specks."],["Color Bleed","Stance color spills."]]);
const FEELS=[
 ["Smooth","Even, fluid motion.",{fps:60,w:1,t:1,ease:"io"}],["Snappy","Fast cuts, crisp stops.",{fps:60,w:.8,t:.6,ease:"out"}],
 ["Retro Choppy","About 8 frames a second.",{fps:8,w:1,t:1,ease:"io"}],["Weighty","Long wind-ups.",{fps:20,w:1.55,t:1.05,ease:"in"}],
 ["Anime Holds","Freeze, then explode.",{fps:12,w:1.2,t:.7,ease:"hold"}],["Floaty","Dreamy and slow.",{fps:60,w:1.4,t:1.5,ease:"sine"}],
 ["Elastic","Overshoots and settles.",{fps:60,w:1,t:1,ease:"back"}],["Puppet","Linear and mechanical.",{fps:12,w:1,t:1,ease:"lin"}]
];
const IMPACTS=[
 ["None","No pause or camera move.",{stop:0}],["Light Shake","Short pause, small shake.",{stop:4,shake:1}],["Heavy Shake","Strong jolt.",{stop:6,shake:3}],
 ["Zoom Punch","Camera jumps closer.",{stop:5,zoom:.16}],["Long Hitstop","Everything freezes.",{stop:16}],["Parry Slow-mo","Time stretches after a parry.",{stop:6,slow:2.8}],["Screen Tilt","Camera kicks sideways.",{stop:5,tilt:.045}]
];
