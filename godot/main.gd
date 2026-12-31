extends Node2D
## Input, drawing and sound. The rules live in sim.gd.
## The pictures in art/ are baked from the art guide by the scripts in docs/studio/tools, and the
## placeholder sounds in audio/ by docs/studio/tools/sounds.js.
##
## Extras for trying things, after `--` on the command line:
##   --stage=red       start in the Red Kingdom; --stage=home the walk home through Gray Hollow;
##                     --stage=yellow the Golden Sanctum (--yellow also lets her wear yellow)
##   --at=yard         start partway (Gray Hollow: field, yard, ruins, court, spark;
##                     the Red Kingdom: trench, siege, tower, front, after; the walk home: court, yard)
##                     the blue world: crossing, font, twins, well, culvert, step, stair, weep, cistern,
##                     veil, bearers, choir, belfry, undercroft, altar)
##   --x=1100          and stand her there; --open=font,twins opens the blue world's sluice gates
##   --stage=orange    the Ember Hearth (the road, then the Hearthwarden's hall); --at=steps, kilns, market, table, hearth
##   --orange          wear orange from the start (red and yellow within 6 frames, U and P)
##   --bot             let it play itself
##
## Esc (Start on a controller) pauses and lists the controls. R held for a second (Back on a
## controller) begins the stage again; F11 is full screen; F2 (the left bumper, on the pause card)
## adds a shape to colored blows.

const Sim := preload("res://sim.gd")
const Bot := preload("res://bot.gd")
const Scarf := preload("res://scarf.gd")
const Colors := preload("res://colors.gd")
const ColorInput := preload("res://color_input.gd")
const ColorWheel := preload("res://color_wheel.gd")

const VIEW := Vector2(384, 216)
## The picture the stages are painted for, and where its bottom edge is: the camera may never show
## under the art's last row, so on the flat it rests this much above the ground band's 0.
const ART_VIEW := Vector2(320, 180)
const REST_Y := ART_VIEW.y - VIEW.y
const RED := Color("ff4438")
const GOLD := Color("ffd84a")        # the yellow, as drops from the crown lens and on the last card
const BLUE := Color("3d9bff")
const GRAY_EYE := Color("b4b4b4")
# W and the Up arrow are held for up (the rising cut, an upward dash), so only Space jumps.
# Semicolon is a second Shift beside L: sword, axe, shield and dodge then sit under one hand, and
# it spares the player the Sticky Keys dialog that five quick Shift presses bring up on Windows.
# In the Red Kingdom every picture is a red, so what must be seen at once is a pale rose core with a
# rim of the darkest blood: never a red on red.
const RED_MOD := Color(1.0, 0.5, 0.46)    # what a gray picture is multiplied by in the Red Kingdom (the lantern, the hit effects)
const PALE_RED := Color("ffd9d3")
const BLUE_MOD := Color(0.46, 0.62, 1.0)   # what a gray picture is multiplied by in the blue world
const INK_RED := Color("1c0306")
# In the Golden Sanctum even the pale and the dark are yellows: words, hit flashes, rims. The ramp
# runs from near-black umber to pale cream with no orange and no green in it (see bake-yellow.js).
const PALE_YELLOW := Color("f6e9a8")
const INK_YELLOW := Color("0b0901")
const YELLOW_SHEEN := Color(0.98, 0.84, 0.22)   # the light that lies on her there, as red's lies on her in the Red Kingdom
const HALL_EASE := 90         # frames a hall takes to go from dead to lit, or back: nothing there ever flashes
const TouchScript := preload("res://touch.gd")
# The instant the flash takes Sable she is on her feet and looks about her, frantic, not understanding:
# this many ticks, turning to look the other way every SOB_TURN of them. Only then does she go down on
# her knees and weep. (The view's alone: it takes these ticks from the front of the rules' SOB
# frames, whose total is unchanged.)
const SOB_LOOK := 72
const SOB_TURN := 18
const PRESS_KEYS := {
	KEY_SPACE: "jump",
	KEY_J: "light", KEY_K: "heavy", KEY_L: "parry", KEY_SHIFT: "dodge", KEY_SEMICOLON: "dodge",
}
const WHEEL_PAD := {JOY_BUTTON_DPAD_UP: 1, JOY_BUTTON_DPAD_RIGHT: 2, JOY_BUTTON_DPAD_DOWN: 3, JOY_BUTTON_DPAD_LEFT: 4}
const PRESS_PAD := {
	JOY_BUTTON_A: "jump", JOY_BUTTON_X: "light", JOY_BUTTON_Y: "heavy",
	JOY_BUTTON_RIGHT_SHOULDER: "parry", JOY_BUTTON_B: "dodge", JOY_BUTTON_RIGHT_STICK: "gray",
}
# what each action is called on the keys and on a controller, for the prompts
const NAMES := {
	"move": ["A D", "STICK"], "jump": ["SPACE", "A"], "light": ["J", "X"], "heavy": ["K", "Y"],
	"parry": ["L", "RB"], "dodge": ["SHIFT ;", "B"], "red": ["U", "RIGHT STICK UP"],
	"gray": ["U", "CLICK RIGHT STICK"], "blue": ["I", "I"], "yellow": ["P", "P"], "shapes": ["F2", "LB"],
	"shine": ["E", "LT"],
	"up": ["W", "UP"], "down": ["S", "DOWN"], "aim": ["W A S D", "STICK"],
}
# Numbers of the rules this view needs, copied rather than named so that it also runs against
# rules that do not have them yet. Each names the constant in sim_next.gd it copies.
const VAULT_REACH := 16.0      # Sim.VAULT.reach: a jump that comes up this short is pulled up by the vault
const RUN_SPEED := 2.3         # Sim.RUN_SPEED: the run clip is paced to it; at full speed its frames come faster
const RIPOSTE_LEAD := 3        # Sim.RIPOSTE.startup: the lunge travels on the frames after it,
const RIPOSTE_ACTIVE := 6      # ... Sim.RIPOSTE.active of them
const CRUSH_LEAD := 10         # Sim.CRUSH.startup: she closes on the foe over these frames
const SLIDE_LOW := Vector2i(2, 20)  # Sim.SLIDE.low_from, low_to
const VAULT_RISE := 6          # Sim.VAULT.rise: frames of the pull-up, and the frame she stands on the top
const DASH_SETTLE_FRAMES := 4  # how long her last dash picture fades under the fall or run that follows it
# The states in which she holds the axe: her eye is black for all of them.
const AXE_STATES := ["heavy", "crush", "chop", "chop_fall", "chop_land", "slide_spin", "dash_spin"]
const SOUNDS := ["bell", "hit", "heavy", "parry", "hurt", "swing", "dodge", "jump", "land", "step",
	"lantern", "heal", "axe", "slash", "spark", "snort", "hoof", "crash", "creak", "twang", "tick",
	"cloth", "thud", "swell", "seal", "glance",
	"chime", "chime_dull", "clink", "hiss", "rise", "flutter",
	"fuse", "whump", "snip", "crackle", "kindle", "rustle", "lash", "whoosh", "grab",   # made by tools/make_sounds.py
	"coil", "boing", "drip", "chain", "lullaby", "crunch", "applause", "reed", "drape", "gush", "clunk", "drain",   # tools/make_sounds_mixed.py
	"wing", "croak",   # the raven: tools/make_sounds_raven.py
	"k_wake", "k_phase", "k_sweep", "k_slam", "k_lash", "k_sunder", "k_still", "k_leave", "k_smile", "k_bloom", "k_take", "k_fall", "k_drink",   # tools/make_sounds_finale.py
	"end_bloom", "end_dawn", "end_ash", "end_keeper",
	"kill", "flip"]   # with hit..step above: tools/make_sounds_feel.py
const Tertiary := preload("res://tertiary.gd")
const Hub := preload("res://hub.gd")
const Swinger := preload("res://swing.gd")
const WickPaint := preload("res://wick_paint.gd")
const HomeAccents := preload("res://home_accents.gd")
const FinaleArt := preload("res://finale_art.gd")     # ... its pictures: the hall, the keeper, the endings
const FinaleView := preload("res://finale_view.gd")   # the last keeper's hall, the choice and the endings (finale.gd)
const Bloom := preload("res://bloom.gd")             # color coming back: how far (view state)
const Epilogue := preload("res://epilogue.gd")       # after the ending: the village, the last card, the record
const Save := preload("res://save.gd")               # the saved game
const Pad := preload("res://pad.gd")                 # a controller's button names and rumble
const BloomPaint := preload("res://bloom_paint.gd")  # ... and how it looks, in the hub and in the earlier worlds
const SecretsPaint := preload("res://secrets_paint.gd")  # the reopening secrets (secrets.gd) and what they send home
const RavenPaint := preload("res://raven_paint.gd")  # the companion (raven.gd)
const Light := preload("res://light.gd")
const BlueExtras := preload("res://blue_extras.gd")
const PropsArt := preload("res://props_art.gd")      # the survivors, ferryman, orderlies, lanterns, doors, hearth and the ward's fixtures
const YELLOW_FOES := ["acolyte", "cog", "lenseye", "moth", "vigil"]
const LIGHT_BEAM := Color("fff0a0")   # a puzzle beam, and a socket that is lit
const LIGHT_DARK := Color("5a4a20")   # a socket that is dark, a lamp that is off, a shut shutter
const HOLD_FOR_NEW := 180      # ... and the axe's key held on the pause card to erase the save and start over
const HOLD_TO_RESTART := 55    # frames R must be held: a slip beside the movement keys does nothing
const GAME_NAME := "CHROMA HOLLOW"   # the name over the moon
const STAGE_TITLE := {"gray": ["GRAY HOLLOW", ""], "red": ["THE RED KINGDOM", ""], "home": ["GRAY HOLLOW", ""],
	"purple_room": ["THE VIOLET HOSPICE", ""],
	"tertiary_room": ["THE STAGE-HANDS' ROOM", ""],
	"vermilion": ["THE VERMILION WORKS", ""], "amber": ["THE AMBER RELIQUARY", ""], "lime": ["THE LIME TERRACES", ""],
	"teal": ["THE TEAL LAGOON", ""], "indigo": ["THE INDIGO OBSERVATORY", ""], "magenta": ["THE MAGENTA THEATRE", ""],
	"yellow": ["THE GOLDEN SANCTUM", ""], "yellow_room": ["THE GOLDEN SANCTUM", ""],
	"blue": ["THE DROWNED CATHEDRAL", ""],
	"orange": ["THE EMBER HEARTH", ""],
	"purple": ["THE VIOLET HOSPICE", ""],
	"green": ["THE VERDANT OVERGROWTH", ""], "final": ["THE LAST KEEPER", ""]}
const VAULT_NUDGE := 4.0      # the most the view moves her vault's hand-plant to meet the corner
const TRAIL_ALPHA := Vector2(0.4, 0.2)  # her afterimages three and six steps back
const TRAIL_FLAT := 0.0       # how far they are drawn toward bone (0: her own picture)
const LIFT_HOLD := 3           # frames the lying axe stays drawn into the lift, until the lifted one has its shape
const FLOOR_ON_SCREEN := 166.0 * 216.0 / 180.0  # thrown up off it, the floor she rose from stays this far down the screen, or higher
const FLOOR_HOLD := 100.0      # ... while she is no higher than this above it
const HOME_QUIET := 420        # frames she stands beside the red cloth before the dark begins
const GREEN_DROP := Color("5fd36f")   # the green, as drops from the Gardener's hedge and on the last card
const ORANGE_SPARK := Color("ff8a2b")  # the orange, as sparks from the Hearthwarden's hearth
const PURPLE_DROP := Color("b46bff")  # the purple, as drops from the Matron's linen and on the last card
const YELLOW_CARD := 700       # the Golden Sanctum's last card can be answered after this many frames of the end
const DEPART_T := 150          # frames from the moment a departure takes her to the next world
const HOME_CARD := 640         # ... and until the last card can be answered
const RED_TRAVEL := 38         # frames a mote of the red takes from the cloth to her eye
# The banner seen from the watch tower: where its pole stands on the far layer's picture (the
# skyline under it is read from the picture), its colors as the backdrop was painted, and the
# camera positions between which it fades from sight as she comes down and goes on. It is gone
# before the next beast wakes: a red speck behind a fight would be taken for a cue. Going back
# the way she came it fades too, between the camera positions of FAR_BANNER_RISE: it is seen
# from the tower (the camera is never left of 2130 while she is on its top), not from the ground
# before it.
const FAR_BANNER_X := 716
const FAR_BANNER_POLE := Color("1c0306")
const FAR_BANNER_RED := Color("e5453a")
const FAR_BANNER_FADES := Vector2(2300.0, 2430.0)
const FAR_BANNER_RISE := Vector2(2060.0, 2120.0)
# Around the far banner, seen from the tower: the red bearer at the foot of its pole and three
# others, close in council. They are the thieves of the other colors, and nothing more is told of
# them; in this kingdom even they are seen in its red, each told by what its own color is beside the
# others: the yellow the palest and warmest, the blue the darkest and coolest (a wine red leaning to
# violet), the green, red's opposite, a red with the color gone out of it. Only the bearer is the
# full red. When she has watched them a while (FAR_COUNCIL_LINGER frames with the banner in full
# sight) the three turn and walk off, a step every FAR_COUNCIL_STEP frames, until they are behind
# the far picture's own shapes (the mass left of the pole; past the post on the right, the block at
# 741-752), which hide them: they are drawn behind the far picture. Each is [color, its sky-lit top,
# x from the pole, rows facing the pole (X a pixel, D the dark of the face under the hood; right of
# the pole it is mirrored), the legs in mid-stride, the steps it takes to be out of sight]. The red
# one holds the pole.
const FAR_COUNCIL_LINGER := 110
const FAR_COUNCIL_STEP := 8
const FAR_COUNCIL := [
	["e5453a", "f08378", -4, [".XX.", "XXXX", "XXDX", "XXXX", "XXXX", "XXXX", "XXXX", "XXXX", "XX.X"], "XX.X", 0],
	["8a5550", "a87470", -10, [".XX..", "XXXX.", "XXXXX", "XXXDX", "XXXXX", "XX.XX"], ".XXX.", 6],
	["f0a59c", "fbd0c8", 7, [".X.", "XXX", "XXD", "XXX", "XXX", "X.X"], ".X.", 20],
	["5a1a3c", "7d3458", 3, [".X.", "XXX", "XXD", "XXX", "XXX", "XXX", "XXX", "XXX", "X.X"], ".X.", 24],
]

# Shadows: the figure's own shape laid on the ground, every other pixel left out.
# The picture is leaned over, so it is read once per art pixel (at the pixel's middle): the shadow's
# edge then falls on the same grid as everything else.
const SHADOW_SHADER := "
shader_type canvas_item;
uniform float px = 6.0;
uniform vec2 view_origin = vec2(0.0);
uniform float felt = 0.0; // 1 in a world of felt and card: a soft shadow, and not a checker of pixels
instance uniform vec3 lie = vec3(-1000.0, 1000.0, 0.0); // on the screen: where its ground begins, where it ends, how high it is
void fragment() {
	if (felt > 0.5) {
		vec2 b = TEXTURE_PIXEL_SIZE * 1.6;
		float a = texture(TEXTURE, UV).a * 0.28;
		for (int i = 0; i < 8; i++) {
			float g = float(i) * 0.7854;
			a += texture(TEXTURE, UV + vec2(cos(g), sin(g)) * b).a * 0.09;
		}
		vec2 at = (FRAGCOORD.xy - view_origin) / px;
		a *= smoothstep(0.0, 9.0, at.x - lie.x) * smoothstep(0.0, 9.0, lie.y - at.x) * (1.0 - smoothstep(2.0, 17.0, at.y - lie.z));
		COLOR = vec4(0.02, 0.02, 0.04, a * 0.52);
	} else {
	vec2 cell = floor((FRAGCOORD.xy - view_origin) / px);
	vec2 mid = (cell + 0.5) * px + view_origin;
	vec2 uv = UV + dFdx(UV) * (mid.x - FRAGCOORD.x) + dFdy(UV) * (mid.y - FRAGCOORD.y);
	vec4 t = texture(TEXTURE, uv);
	if (t.a < 0.5 || mod(cell.x + cell.y, 2.0) < 1.0) { discard; }
	COLOR = vec4(0.02, 0.02, 0.03, 1.0);
	}
}"
# A figure as one flat color: white when struck, red when the color takes Sable. `keep` thins it out.
const FLAT_SHADER := "
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.95, 0.93, 0.87, 1.0);
uniform float keep = 1.0;
uniform float px = 6.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 cell = floor(FRAGCOORD.xy / px);
	float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	if (t.a < 0.5 || n >= keep) { discard; }
	COLOR = tint;
}"
# A picture that is partly there: `keep` of its pixels, chosen by noise. (The red leaving the banner.)
const FADE_SHADER := "
shader_type canvas_item;
uniform float keep = 1.0;
uniform float px = 6.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 cell = floor(FRAGCOORD.xy / px);
	float n = fract(sin(dot(cell, vec2(41.31, 17.77))) * 24634.6345);
	if (t.a < 0.5 || n >= keep) { discard; }
	COLOR = t;
}"
# Her afterimages: her own picture, see-through, drawn toward `tint` by `flatten`. A whole figure at
# low alpha keeps its outline; thinning it pixel by pixel (as FADE_SHADER does) left only specks.
const TRAIL_SHADER := "
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.95, 0.93, 0.87, 1.0);
uniform float flatten = 0.0;
uniform float alpha = 0.4;
uniform float amount = 0.0;
uniform vec3 sheen : source_color = vec3(0.93, 0.27, 0.23);
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	if (t.a < 0.02) { discard; }
	vec3 c = mix(t.rgb, tint.rgb, flatten);
	// the same red sheen her own figure gets in the Red Kingdom, so her afterimages (the dash, the
	// riposte, the crush) do not go flatly colorless while everything around them is red
	float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	if (amount > 0.0 && sat <= 0.12) {
		float l = dot(t.rgb, vec3(0.2126, 0.7152, 0.0722));
		float shine = smoothstep(0.72, 1.0, l);
		c = mix(c, mix(sheen, vec3(1.0), 0.35) * l, shine * 0.45 * amount);
	}
	COLOR = vec4(c, alpha * t.a);
}"
# The red light of the Red Kingdom on its figures. Everyone there is painted red but Iris, who stays
# gray: on her (and on any near-black ink) the light lies as a red sheen on the brightest highlights,
# a faint warmth over the rest, and a red edge wherever she is open to the sky above. Anything
# already colored (the red figures, the stripe of her scarf, a red eye) is left as it is. `amount`
# is 0 where there is no red light (Gray Hollow).
# One switch for all of it: false leaves every figure exactly as its sheets paint it.
const SHEEN_ON := true
const SHEEN_SHADER := "
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec3 sheen : source_color = vec3(0.93, 0.27, 0.23);
void fragment() {
	vec4 t = COLOR; // the texture times the draw color: flat shapes keep their own color
	float sat = max(t.r, max(t.g, t.b)) - min(t.r, min(t.g, t.b));
	if (t.a < 0.5 || sat > 0.12 || amount <= 0.0) {
		COLOR = t;
	} else {
		float l = dot(t.rgb, vec3(0.2126, 0.7152, 0.0722));
		float shine = smoothstep(0.72, 1.0, l);
		float open_above = 1.0 - step(0.5, texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a);
		vec3 c = t.rgb * mix(vec3(1.0), vec3(1.0, 0.93, 0.92), amount);
		c = mix(c, mix(sheen, vec3(1.0), 0.35) * l, shine * 0.45 * amount);
		c = mix(c, sheen * max(l, 0.6), open_above * 0.6 * amount);
		COLOR = vec4(c, t.a);
	}
}"
# The old blood, spreading out from where the bearer fell. `reach` is how far it has come, in art pixels.
const BLOOD_SHADER := "
shader_type canvas_item;
uniform float px = 6.0;
uniform vec2 view_origin = vec2(0.0);
uniform float cam_x = 0.0;
uniform float from_x = 0.0;
uniform float reach = 0.0;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 cell = floor((FRAGCOORD.xy - view_origin) / px);
	float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float d = abs(cell.x + cam_x - from_x);
	if (t.a < 0.5 || d > reach - n * 26.0) { discard; }
	COLOR = t;
}"

# Five by seven, capitals only, so the words are made of the same pixels as everything else.
const FONT := {
	"(": [2, 4, 8, 8, 8, 4, 2], ")": [8, 4, 2, 2, 2, 4, 8],
	"A": [14, 17, 17, 31, 17, 17, 17], "B": [30, 17, 17, 30, 17, 17, 30], "C": [14, 17, 16, 16, 16, 17, 14],
	"D": [30, 17, 17, 17, 17, 17, 30], "E": [31, 16, 16, 30, 16, 16, 31], "F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 15], "H": [17, 17, 17, 31, 17, 17, 17], "I": [14, 4, 4, 4, 4, 4, 14],
	"J": [7, 2, 2, 2, 2, 18, 12], "K": [17, 18, 20, 24, 20, 18, 17], "L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17], "N": [17, 25, 21, 19, 17, 17, 17], "O": [14, 17, 17, 17, 17, 17, 14],
	"P": [30, 17, 17, 30, 16, 16, 16], "Q": [14, 17, 17, 17, 21, 18, 13], "R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30], "T": [31, 4, 4, 4, 4, 4, 4], "U": [17, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4], "W": [17, 17, 17, 21, 21, 21, 10], "X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4], "Z": [31, 1, 2, 4, 8, 16, 31],
	"0": [14, 17, 19, 21, 25, 17, 14], "1": [4, 12, 4, 4, 4, 4, 14], "2": [14, 17, 1, 2, 4, 8, 31],
	"3": [31, 2, 4, 2, 1, 17, 14], "4": [2, 6, 10, 18, 31, 2, 2], "5": [31, 16, 30, 1, 1, 17, 14],
	"6": [6, 8, 16, 30, 17, 17, 14], "7": [31, 1, 2, 4, 8, 8, 8], "8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 2, 12], ".": [0, 0, 0, 0, 0, 12, 12], ",": [0, 0, 0, 0, 12, 4, 8],
	"/": [1, 1, 2, 4, 8, 16, 16], "-": [0, 0, 0, 31, 0, 0, 0], ":": [0, 12, 12, 0, 12, 12, 0],
	"'": [4, 4, 8, 0, 0, 0, 0], "+": [0, 4, 4, 31, 4, 4, 0], ";": [0, 12, 12, 0, 12, 4, 8],
}


## A node that draws by calling back into this script, so the picture is built in layers and
## some of them can carry a shader.
class Layer extends Node2D:
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


var game: Sim
var bot: Bot = null
var stage := "gray"           # the rules in play: "gray", "red" or "home" (the walk home through Gray Hollow)
var world := "gray"           # the look: "gray" (Gray Hollow, and the walk home through it) or "red"
var start_stage := "gray"
var start_carry := {}         # `--hub`: what the first stage is begun with
var start_at := ""
var start_x := 0.0
var start_open: PackedStringArray = []
var depart_id := ""           # the hub's way out she last took: the way back from a world is to it
var start_bloom := -1.0       # `--bloom=0.5`
var start_colors: Array = []  # `--blue`, `--colors=red,blue,yellow,orange`: own these from the start (no stage grants them yet)
var atlas: Dictionary = {}
var art: Dictionary = {}      # this stage's layers
var level: Dictionary = {}
var tex := {}
var sfx := {}
var takes := {}              # name -> the takes of a sound heard often (name.wav, name_2.wav, ...)
var take_at := {}            # ... and which comes next
var hum: AudioStreamPlayer      # the Golden Sanctum: a beam running (loud while she shines)
var gears: AudioStreamPlayer    # ... its machines running (all of them, once the Keeper has fallen)
var chimes: AudioStreamPlayer   # ... its music: slow chimes, quiet in the dead halls and swelling in the lit ones
var foe_was := {}               # each foe of the tower's state last step, to hear a cue begin
var latch_tick := 0             # frames until a spark about to go out next ticks
var tune: AudioStreamPlayer
var wind: AudioStreamPlayer
var hall: AudioStreamPlayer     # the last keeper's hall (finale_view.gd sets how loud)
var drink: Array = []           # keeping the color: the beads on their way into her (finale_view.gd)
var drink_eye := Vector2.ZERO
var drink_at := Vector2.ZERO
var finale_was := ""            # the keeper's state last frame, for the sound of its blows
var field: AudioStreamPlayer
var wind_want := 1.0
var pressed := {}
var on_pad := false           # the last thing pressed or pushed was on a controller
var pad_family := "xbox"      # whose names the prompts use for its buttons (pad.gd)
var rumble := true            # the pad shakes on blows (RB on the pause card turns it off)
var wheel := ColorWheel.new()      # the held quick-select wheel (O, or the left trigger): time slows while it is open
var wheel_cycle := 0               # Q / E presses waiting for the wheel to read them
var wheel_fav := 0                 # a number key waiting for it: 1 to 4
var wheel_assign := false          # ... pressed with Shift: store the aimed color there
var wheel_tick := 0
var color_in := ColorInput.new()   # the color keys and the right stick, turned into the color she should wear
var color_down := {}               # primary id -> true while its key is down
var color_tap := {}                # primary id -> true if its key went down since the last frame
var ring_t := 0                    # frames the color ring stays on screen
var shapes := true            # every colored blow carries a shape of its own and a tone (F2 turns the shapes off)
var rhythm_world := 1         # --world=2 tries the varied parry rhythm (delays, doubles, feints) before a world two exists
var hollow := false           # Hollow mode: fewer hits, no mending from parries (H on the pause card)
var bone := Color("f3ecdd")
var ink := Color("120e1b")
var stop := 4                 # the picked impact: frames a light hit holds the picture
var jolt_px := 1.0            # ... and how far the picture jolts

var cam := Vector2.ZERO
var eye_cam := Vector2.ZERO   # the camera as drawn: whole pixels, with any shake
var freeze := 0
var parry_stop := false       # the hit-stop running now was set by a parry
var shake := 0
var tick := 0
var land_t := 0
var flourish := 0             # frames left of the shield bash after a parry
var white_t := 0              # frames Iris is drawn white after a hit
var scarf := Scarf.new()      # her scarf, simulated as she moves (scarf.gd)
var scarf_at := Vector2.ZERO
var tuck_t := -1              # ticks since a second jump, while she is still in it
const FLIP_TICKS := 16        # her somersault: a second jump, a wall kick, a jump over a blow
const ROLL := Vector2i(2, 20) # the frames of a slide drawn as a roll (hold down to keep it a flat slide)
var fx: Array = []
var motes: Array = []         # loose pixels: dust, blood, the red on its way to her
var eye_trail: Array[Vector2] = []
var slash_t := -1             # frames since the red flash, or -1
var slash_at := Vector2.ZERO
var ghost := {}               # Sable as they stood when the color took them
var sable_drawn := {}
var drawn := {}               # the picture each foe had when the last step ended: foe -> [clip, frame]
var kept := {}                # foes kept in that picture while a parry's hit-stop lasts: foe -> [clip, frame]
var end_t := 0
var met := {}                # the survivors she has met (survivors.gd): kept from stage to stage like `taken`
var found := {}              # the secrets she has found (secrets.gd): kept from stage to stage like `taken`
var bloom := {}               # how far each color she has taken has come back, 0 to 1 (bloom.gd): kept from stage to stage
var taken := {}               # every color she has taken so far this game: kept from stage to stage
var epilogue := ""            # the ending she has seen this game, or "": Gray Hollow shows it
var record: Array = []        # every ending ever seen (epilogue.gd saves it)
var last_carry := {}          # what the stage now in play was begun with (a restart begins it the same way)
var title_t := 0
var fade_in := 0              # frames of the dark still lifting after a hand-over
var first_stage := true       # the very first stage begun: it opens without a fade
var used := {}                # what she has done already since the whole game began: kept from stage to stage
var stuck := {}               # how often, or how long, she has failed at each thing a prompt could help with
var near_foe := false         # something that can hurt her is within a few steps of her
var began_x := 0.0            # where she stood when the stage began
var stood_y := 0.0            # the height of the floor she last stood on
var leap := {}                # the jump she is in: {y: the floor she left, top, x: the tallest wall it has met}
var failed := {}              # jumps a wall has sent back: "double" or "cling" -> {x, top, n}
var said := {}                # words a survivor let slip: {text, x, y, t}
var cut := {}                 # her red slash: {x, y, facing, t}
var blood_from := 0.0
var blood_reach := -1.0       # how far the old blood has spread, or -1 before it shows
var absorb := -1              # frames since the red began leaving the banner, or -1
var cloth: Array = []         # where the red is in the fallen banner, from the bearer's feet: [Vector2]
var eye_red := false          # the first of the red has reached her eye
var absorb_from := Vector2.ZERO   # in the Golden Sanctum: where the yellow leaves the cracked crown lens from
var hall_lit: Array = []      # in the Golden Sanctum: how lit each hall is now, 0 (dead) to 1 (lit); the baked tiers are crossfaded by it
var day_t := -1               # frames since the Great Lens's roof opened and the daylight came, or -1
var flash_t := -1             # frames since the lamplighter's last flash, or -1
var glints: Array = []        # the cues showing now: {who, pos, t}
var lash := -1                # frames since the warning for the cloth began, or -1
var axe_lay := {}             # the axe on the ground: {x, dir, t}; t counts from the lift, -1 before it
var look_down := 0.0          # how far the camera has dipped to show a drop
var banner_view := 0.0        # how far it has risen to take in the whole banner at the front, 0 to 1
var lens_view := 0.0          # ... and, on the Oculus roof, how far it has risen to take in the Great Lens, 0 to 1
var banner_room := 0.0        # the height of the tallest picture of the bearer and its banner
var far_seen := -1            # frames since she first stood on the watch tower, or -1
var far_top := -1.0           # the far banner's top on its layer's picture, or -1 until it is worked out
var council_watch := 0        # frames she has had the far council fully in sight
var council_feet := {}        # the skyline under each of the council, read from the far picture once
var front_begun := false      # the fight at the front has begun, this time or an earlier one
var mate_land := 0            # frames left of Sable coming down from a leap, in the village
var mate_steps := 0           # frames he has been running, for his footfalls
var one_jump := 55.0          # how high one jump takes her, and two
var two_jumps := 98.0
var paused := false
var hold_r := 0               # frames the restart key has been held, or -1 until it is let go
var hold_new := -1            # the same for a new game, on the pause card
var saving := false           # the game is being played, not tested or looked at: it is saved and loaded
var save_path := Save.PATH
var saved_at := {}            # {stage, carry}: what loading the save would begin
var run_dist := 0.0           # how far she has run since she last stood still: the run clip's frame
var bounce_t := -1            # steps since a pogo threw her up, or -1
var slide_jump_t := -1        # steps since she jumped out of a slide, or -1: she rises out of it
var vault_top := 0.0          # the height of the corner of the vault she is in (the vault event)
var low_t := 0                # steps she has slid low: dust and the scrape keep their beat under a ceiling too
var fast_cam := 0             # steps left in which the camera keeps up with a dash
var later: Array = []         # sounds waiting a few steps: {t, name, pitch, db}
var after_hist: Array = []    # her picture each of the last steps: [clip, frame, x, y, facing], newest first
var after_on := false         # this step she moves fast enough to leave afterimages
var last_x := 0.0             # where she stood the step before
var dash_settle: Array = []   # her picture the instant an air dash let go, fading under what follows it
var dash_settle_t := DASH_SETTLE_FRAMES  # steps since an air dash ended, or DASH_SETTLE_FRAMES once it has faded

var back: Layer
var blood: Layer
var shade: Node2D             # holds the shadows, each in a window of its own (see _lay_shadows)
var shade_look: ShaderMaterial
var shade_slots: Array = []   # those windows: {clip: Control, paint: Layer}
var shadows: Array = []       # this frame's: [clip, frame, x, floor y, facing, light side, left end, right end]
var actors: Layer
var tower_foes: Layer         # the Golden Sanctum's foes, which are drawn in colors of their own: the sheen shader would flatten them to pale
var tower_front: Layer        # ... and those of them that threaten her, in front of her
var fading: Layer
var trail_far: Layer          # her afterimages: six steps ago, thinner,
var trail_near: Layer         # ... and three steps ago
var hero: Layer
var flat: Layer
var front: Layer
var over: Layer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	# a controller that drops out mid-fight stops the game, as tabbing away does
	for id in Input.get_connected_joypads():
		on_pad = true
		pad_family = Pad.family(Input.get_joy_name(id))
	Input.joy_connection_changed.connect(func(device: int, connected: bool) -> void:
		if connected:
			pad_family = Pad.family(Input.get_joy_name(device))
		if not connected and on_pad and game != null and not _last_card():
			paused = true)
	add_child(TouchScript.new(OS.has_feature("web") and _url_has_touch()))
	atlas = JSON.parse_string(FileAccess.get_file_as_string("res://art/atlas.json"))
	bone = Color(String(atlas.colors.bone))
	ink = Color(String(atlas.colors.ink))
	stop = int(atlas.impact.get("stop", 4))
	jolt_px = float(atlas.impact.get("shake", 1))
	one_jump = _jump_height(Sim.JUMP_VEL)
	two_jumps = one_jump + _jump_height(Sim.DOUBLE_JUMP_VEL)
	for n: String in atlas.clips:
		if n.begins_with("bearer"):
			banner_room = maxf(banner_room, float(atlas.clips[n].oy) + 1.0)
	back = _layer(_paint_back, "")
	blood = _layer(_paint_blood, BLOOD_SHADER)
	shade = Node2D.new()
	add_child(shade)
	shade_look = ShaderMaterial.new()
	shade_look.shader = Shader.new()
	shade_look.shader.code = SHADOW_SHADER
	actors = _layer(_paint_actors, SHEEN_SHADER)
	tower_foes = _layer(_paint_tower_foes, "")
	fading = _layer(_paint_fading, FADE_SHADER)
	# Her afterimages, under her. Each layer draws its picture at its own alpha, and a shader takes
	# one alpha per layer, so the two ages need two layers.
	trail_far = _layer(_paint_after.bind(6), TRAIL_SHADER)
	trail_near = _layer(_paint_after.bind(3), TRAIL_SHADER)
	# she has a layer of her own, over the banner the red is leaving: nothing of that is drawn on her
	hero = _layer(_paint_hero, SHEEN_SHADER)
	tower_front = _layer(_paint_tower_front, "")
	flat = _layer(_paint_flat, FLAT_SHADER)
	front = _layer(_paint_front, "")
	over = _layer(_paint_over, "")
	_make_audio()
	get_window().size_changed.connect(_fit_scale)
	_fit_scale()
	for a: String in OS.get_cmdline_user_args():
		if a == "--bot":
			bot = Bot.new()
		elif a == "--blue":
			start_colors.append("blue")
		elif a == "--purple":
			start_colors.append("purple")  # the Matron's gift, taken in advance
			start_stage = "purple"
		elif a == "--hub":
			start_stage = "home"   # Gray Hollow as the hub, red taken (--colors= gives more)
			start_carry = {"hub": true, "owned": ["red"], "has_axe": true}
		elif a == "--green":
			start_stage = "green"   # the Overgrowth opens to yellow and blue, which the stage grants on the way in
		elif a == "--yellow":
			start_colors.append("yellow")
		elif a == "--orange":
			start_colors.append_array(["red", "yellow", "orange"])  # red and yellow open the way, the Hearthwarden gives the rest
		elif a.begins_with("--ending="):
			start_carry["epilogue"] = a.substr(9)   # Gray Hollow as this ending left it (with --hub)
		elif a.begins_with("--colors="):
			for c: String in a.substr(9).split(",", false):
				start_colors.append(c)
		elif a.begins_with("--bloom="):
			start_bloom = float(a.substr(8))   # every color she starts with is this far back (0 to 1; for looking at it)
		elif a.begins_with("--at="):
			start_at = a.substr(5)
		elif a.begins_with("--stage="):
			start_stage = a.substr(8)
		elif a.begins_with("--world="):
			rhythm_world = int(a.substr(8))
		elif a.begins_with("--x="):
			start_x = float(a.substr(4))
		elif a.begins_with("--open="):
			start_open = a.substr(7).split(",")
	record = Epilogue.load_record()
	# only the game run as itself, with no debug flags, touches the save: a test or a `--stage=` run leaves it alone
	saving = get_tree().current_scene == self and OS.get_cmdline_user_args().is_empty()
	if saving and _load_game():
		return
	if start_carry.has("epilogue"):
		epilogue = String(start_carry.epilogue)
		if Epilogue.shows_color(epilogue):
			start_bloom = 1.0
	_begin(start_stage, start_at, start_carry)
	if start_bloom >= 0.0:
		for c: String in game.owned.keys():
			bloom[c] = start_bloom


## Take up the saved game where it was. False when there is none.
func _load_game() -> bool:
	var d := Save.read(save_path)
	if d.is_empty():
		return false
	for c: Variant in d.taken:
		taken[String(c)] = true
	for id: Variant in d.met:
		met[String(id)] = true
	for id: Variant in d.get("found", []):   # a save from before there were secrets has no list
		found[String(id)] = true
	for c: String in d.bloom:
		bloom[c] = float(d.bloom[c])
	epilogue = String(d.get("epilogue", ""))
	depart_id = String(d.get("depart", ""))
	hollow = bool(d.get("hollow", false))
	shapes = bool(d.get("shapes", true))
	rumble = bool(d.get("rumble", true))
	for i in mini(d.favorites.size(), wheel.favorites.size()):
		wheel.favorites[i] = String(d.favorites[i])
	_begin(String(d.stage), "", d.carry)
	return true


## Write the game as it stands: the place in `saved_at`, and everything that goes from stage to stage.
func _write_save() -> void:
	if not saving or saved_at.is_empty():
		return
	Save.write({"stage": saved_at.stage, "carry": saved_at.carry, "taken": taken.keys(), "met": met.keys(),
		"found": found.keys(), "bloom": bloom,
		"epilogue": epilogue, "depart": depart_id, "hollow": hollow, "shapes": shapes, "rumble": rumble, "favorites": wheel.favorites}, save_path)


## The stage is over: save what comes after it, so that closing on its card does not play it again.
func _save_what_follows() -> void:
	_remember()
	if game.depart != "":
		depart_id = game.depart_from
		saved_at = {"stage": game.depart, "carry": _depart_carry()}
	elif stage == "gray" or stage == "red":
		saved_at = {"stage": _stage_after(stage), "carry": {}}
	else:
		saved_at = {"stage": "home", "carry": _hub_carry("sable_yard" if stage == "final" else "")}
	_write_save()


## The axe's key held on the pause card: the save is erased and the game begins again in Gray Hollow. It has to be
## pressed after the card is up, and held for three seconds. What was seen of the endings, and the settings, stay.
func _hold_for_new_game() -> void:
	var down := Input.is_physical_key_pressed(KEY_K)
	for id in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(id, JOY_BUTTON_Y)
	if not paused:
		hold_new = -1
	elif not down:
		hold_new = 0
	elif hold_new >= 0:
		hold_new += 1
		if hold_new >= HOLD_FOR_NEW:
			_new_game()
			hold_new = -1


func _new_game() -> void:
	if saving:
		Save.erase(save_path)
	if game != null:
		game.release()
		game = null   # or what she had would be gathered again as the next stage begins
	taken = {}
	met = {}
	found = {}
	bloom = {}
	used = {}
	epilogue = ""
	depart_id = ""
	wheel = ColorWheel.new()
	first_stage = true
	_begin("gray")


## Whole-number scaling keeps the pixels square, but on a phone held sideways (about 390 px tall)
## the picture is now taller than two copies of it and would drop to one: below three copies of
## the picture's height it is scaled by any amount instead.
func _fit_scale() -> void:
	var w := get_window()
	w.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if w.size.y >= int(VIEW.y) * 3 \
			else Window.CONTENT_SCALE_STRETCH_FRACTIONAL


func _layer(paint: Callable, shader: String) -> Layer:
	var l := Layer.new()
	l.paint = paint
	if shader != "":
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = shader
		l.material = m
	add_child(l)
	return l


## How high a jump that starts at this speed carries her, stepped the way the rules step it.
func _jump_height(speed: float) -> float:
	var height := 0.0
	var v := speed + Sim.GRAVITY
	while v < 0.0:
		height -= v
		v += Sim.GRAVITY
	return height


func _make_audio() -> void:
	for n: String in SOUNDS:
		var voices := []
		var stream: AudioStream = load("res://audio/%s.wav" % n)
		for i in 3:
			var a := AudioStreamPlayer.new()
			a.stream = stream
			add_child(a)
			voices.append(a)
		sfx[n] = voices
		takes[n] = [stream]
		while ResourceLoader.exists("res://audio/%s_%d.wav" % [n, takes[n].size() + 1]):
			takes[n].append(load("res://audio/%s_%d.wav" % [n, takes[n].size() + 1]))
		take_at[n] = 0
	# many sounds land on the same frame in a fight: hold the peaks instead of letting them clip
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	tune = _looping("tune", -13.0)
	wind = _looping("wind", -16.0)
	field = _looping("field", -60.0)
	hall = _looping("hall", -60.0)
	hum = _looping("hum", -60.0)
	gears = _looping("gears", -60.0)
	chimes = _looping("chimes", -60.0)


func _looping(n: String, db: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	a.stream = s
	a.volume_db = db
	add_child(a)
	return a


func _play(n: String, pitch := 1.0, db := 0.0) -> void:
	# each call takes the next of that sound's voices and sets only its own pitch and level
	var voices: Array = sfx[n]
	var a: AudioStreamPlayer = voices.pop_front()
	voices.append(a)
	a.stream = takes[n][take_at[n]]
	take_at[n] = (int(take_at[n]) + 1) % int(takes[n].size())
	a.pitch_scale = pitch
	a.volume_db = db - 7.0  # headroom: several of these can sound at once
	a.play()


## Start a stage from its beginning, or partway with `at`. What she has done so far (`used`) is
## kept: the Red Kingdom follows Gray Hollow, and a stage begun again is begun by the same hands.
## Only _begin_again() empties it.
func _begin(stage_name: String, at := "", carry := {}) -> void:
	_remember()
	for id: String in carry.get("found", []):
		found[id] = true
	carry = carry.merged({"found": found.keys()}, true)   # found is found, also when a stage is begun again
	stage = stage_name
	last_carry = carry
	world = stage if stage == "red" or stage == "blue" or stage == "yellow" else "gray"
	# in the Red Kingdom even the pale and the dark are reds: words, hit flashes, rims
	bone = PALE_RED if world == "red" else (PALE_YELLOW if world == "yellow" else Color(String(atlas.colors.bone)))
	ink = INK_RED if world == "red" else (INK_YELLOW if world == "yellow" else Color(String(atlas.colors.ink)))
	hall_lit = []
	if game != null:
		game.release()
	game = Sim.new(stage, carry)
	game.set_hollow(hollow)
	game.world = rhythm_world
	level = Sim.level(stage)
	art = atlas[world] if atlas.has(world) else atlas.gray  # blue has no pictures of its own yet
	if at != "":
		game.skip_to(at)
	if start_x > 0.0:
		game.iris.x = start_x
	for gate: String in start_open:
		game.gates[gate] = true
	for c: String in start_colors:
		game.grant(c)
	if game.hub != null and not start_colors.is_empty():
		game.secrets.call_home(game.hub)   # which worlds are worth going back to, now that she has them
	saved_at = {"stage": stage_name, "carry": carry}
	_write_save()
	pressed.clear()
	fx.clear()
	motes.clear()
	eye_trail.clear()
	ghost = {}
	sable_drawn = {}
	drawn = {}
	kept = {}
	stuck = {}
	leap = {}
	failed = {}
	near_foe = false
	began_x = game.iris.x
	stood_y = game.iris.y
	said = {}
	cut = {}
	freeze = 0
	parry_stop = false
	shake = 0
	tick = 0
	land_t = 0
	flourish = 0
	white_t = 0
	scarf.ready = false
	tuck_t = -1
	slash_t = -1
	end_t = 0
	absorb = -1
	cloth = []
	eye_red = false
	absorb_from = Vector2.ZERO
	day_t = 200 if game.quiet != null and stage == "yellow" else -1   # come back to, the tower's roof is open
	flash_t = -1
	glints = []
	lash = -1
	axe_lay = {}
	look_down = 0.0
	banner_view = 0.0
	lens_view = 0.0
	far_seen = -1
	far_top = -1.0
	council_watch = 0
	council_feet = {}
	front_begun = false
	paused = false
	run_dist = 0.0
	bounce_t = -1
	slide_jump_t = -1
	low_t = 0
	fast_cam = 0
	later = []
	after_hist = []
	after_on = false
	last_x = game.iris.x
	dash_settle = []
	dash_settle_t = DASH_SETTLE_FRAMES
	blood_reach = 100000.0 if game.has_red else -1.0
	blood_from = game.bearer.x if stage == "red" else 0.0
	title_t = 320 if at == "" else 0
	fade_in = 60 if at == "" and not first_stage else 0
	first_stage = false
	wind_want = 0.0 if stage == "yellow" else 1.0   # the Sanctum has its own air: hum and gears
	tune.stop()
	for a: AudioStreamPlayer in [wind, field, hall]:
		if not a.playing:
			a.play()
	for a: AudioStreamPlayer in [hum, gears, chimes]:
		if stage != "yellow":
			a.stop()
		elif not a.playing:
			a.play()
	foe_was = {}
	latch_tick = 0
	cam = _cam_target()
	_redraw()


func _notification(what: int) -> void:
	# tabbed out: the game waits (not on the last card, where there is nothing to wait for)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null:
		# a key let go while the window is elsewhere is never heard: forget what was held
		color_down.clear()
		color_tap.clear()
		pressed.clear()
		if not _last_card():
			paused = true
		_still_pad()
	# closed, or put aside (a phone may never say it is closing)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_write_save()


## `?touch` on the web address shows the touch controls on a desktop (to try them with a mouse-less
## touch emulation).
func _url_has_touch() -> bool:
	return bool(JavaScriptBridge.eval("new URLSearchParams(location.search).has('touch')", true))


func _unhandled_input(event: InputEvent) -> void:
	# a card that says ANY KEY means any: not only the ones the game is played with
	if game.done and not paused and event.is_pressed() and not event.is_echo() \
			and ((event is InputEventKey and event.physical_keycode != KEY_ESCAPE and event.physical_keycode != KEY_F11) \
			or (event is InputEventJoypadButton and event.button_index != JOY_BUTTON_START)) and not _last_card():
		pressed["any"] = true
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode
		on_pad = false
		if code == KEY_ESCAPE:
			paused = not paused and not _last_card()
		elif code == KEY_R and _last_card():
			_begin_again()
		elif code == KEY_F11:
			_toggle_full_screen()
		elif code == KEY_F2:
			shapes = not shapes
		elif code == KEY_H and paused:
			hollow = not hollow
			game.set_hollow(hollow)
		elif (code == KEY_Q or code == KEY_E) and not paused:
			wheel_cycle = -1 if code == KEY_Q else 1
		elif code >= KEY_1 and code <= KEY_4 and not paused:
			wheel_fav = code - KEY_1 + 1
			wheel_assign = event.shift_pressed
		elif Colors.KEY_OF.has(code) and not paused:
			color_down[Colors.KEY_OF[code]] = true
			color_tap[Colors.KEY_OF[code]] = true
		elif PRESS_KEYS.has(code) and not paused:
			pressed[PRESS_KEYS[code]] = true
	elif event is InputEventKey and not event.pressed:
		if Colors.KEY_OF.has(event.physical_keycode):
			color_down.erase(Colors.KEY_OF[event.physical_keycode])
	elif event is InputEventMouseButton and event.pressed and not paused:
		# the left button strikes and the right one raises the shield, as J and L do
		on_pad = false
		if event.button_index == MOUSE_BUTTON_LEFT:
			pressed["light"] = true
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			pressed["parry"] = true
	elif event is InputEventJoypadButton and event.pressed:
		var button: JoyButton = event.button_index
		# the touch controls' gray button speaks as a pad's stick click: it is not a pad in her hands
		if event.device != TouchScript.GRAY_DEVICE:
			on_pad = true
			pad_family = Pad.family(Input.get_joy_name(event.device))
		if button == JOY_BUTTON_START:
			if _last_card():
				_begin_again()
			else:
				paused = not paused
				_still_pad()
		elif paused:
			_pause_button(button)
		elif wheel.open and WHEEL_PAD.has(button):
			# the d-pad is the number keys while the wheel is up, and LB with it is Shift: store
			wheel_fav = WHEEL_PAD[button]
			wheel_assign = Input.is_joy_button_pressed(event.device, JOY_BUTTON_LEFT_SHOULDER)
		elif PRESS_PAD.has(button) and not paused:
			pressed[PRESS_PAD[button]] = true
			if PRESS_PAD[button] == "gray":
				# the click is the way back to gray: it also takes back a press for red still waiting
				pressed.erase("color")


## The pause card on a controller: B goes back to the game, and the settings the keys have are on buttons of
## their own. (Y held is a new game and Back held begins the stage again: _hold_for_new_game, _hold_to_restart.)
func _pause_button(button: JoyButton) -> void:
	if button == JOY_BUTTON_B:
		paused = false
	elif button == JOY_BUTTON_LEFT_SHOULDER:
		shapes = not shapes
	elif button == JOY_BUTTON_RIGHT_SHOULDER:
		rumble = not rumble
		if rumble:
			_shake_pad(Pad.RUMBLE.parry)  # felt, as well as read
		else:
			_still_pad()
	elif button == JOY_BUTTON_X:
		hollow = not hollow
		game.set_hollow(hollow)
	elif button == JOY_BUTTON_LEFT_STICK:
		_toggle_full_screen()


func _toggle_full_screen() -> void:
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _shake_pad(r: Array) -> void:
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, r[0], r[1], r[2])


func _still_pad() -> void:
	for id in Input.get_connected_joypads():
		Input.stop_joy_vibration(id)


## One rumble for what happened this step, the strongest of it, and only when she is playing on a pad.
func _rumble_events() -> void:
	if not rumble or not on_pad:
		return
	var best: Array = []
	for e: Dictionary in game.events:
		var r := Pad.rumble_of(e)
		if not r.is_empty() and (best.is_empty() or r[0] + r[1] > best[0] + best[1]):
			best = r
	if not best.is_empty():
		_shake_pad(best)


## The cards that say R (START): the walk home after the Red Kingdom, the Golden Sanctum's, and the last one of all.
## Every other world's card goes on by any key, or by itself (see _physics_process).
func _last_card() -> bool:
	var at: int = {"home": HOME_CARD, "yellow": YELLOW_CARD, "final": FinaleView.CARD}.get(stage, -1)
	return game.done and game.hub == null and game.quiet == null and at >= 0 and end_t > at


## Any of those cards leads on to the hub. From the last keeper's she comes back by the yard she left.
func _begin_again() -> void:
	_begin("home", "", _hub_carry("sable_yard" if stage == "final" else ""))



## What she has taken and whom she has met in the stage being played travels on to the next ones.
func _remember() -> void:
	if game == null:
		return
	for c: String in game.owned.keys():
		if game.owned[c] and not game.lent.has(c):
			taken[c] = true
	for id: String in game.survivors.met.keys():
		met[id] = true
	for id: String in game.secrets.found.keys():
		found[id] = true


## What a stage is begun with from the hub: the colors she has taken, and (for the hub itself) the
## departure she comes back by.
func _hub_carry(from: String) -> Dictionary:
	_remember()   # the carry is read before _begin runs, so this stage's gains are gathered here
	if from == "":
		from = depart_id   # a world ends where its way in began: she comes back at that door
	return {"hub": true, "from": from, "met": met.keys(), "owned": taken.keys(), "has_axe": true, "epilogue": epilogue}


## What the place she is departing for is begun with. A finished world she goes back to is quiet (quiet.gd).
func _depart_carry() -> Dictionary:
	var c := _hub_carry(game.depart_from)
	if game.visiting:
		c.visit = true
	return c


## The stage that follows this one when it ends of itself (not at a card): Gray Hollow into the Red
## Kingdom, the Red Kingdom into the walk home, and every other world back into the hub.
func _stage_after(from: String) -> String:
	return {"gray": "red", "red": "home"}.get(from, "home")


## R (Back on a controller) held for a second begins this stage again. One press does nothing, so
## a slip of the hand beside the movement keys cannot throw a run away.
func _hold_to_restart() -> void:
	var down := Input.is_physical_key_pressed(KEY_R)
	for id in Input.get_connected_joypads():
		down = down or Input.is_joy_button_pressed(id, JOY_BUTTON_BACK)
	if not down:
		hold_r = 0
	elif hold_r >= 0 and not _last_card():
		hold_r += 1
		if hold_r >= HOLD_TO_RESTART:
			_begin(stage, "", last_carry)
			hold_r = -1  # and nothing more until it is let go


## The shield key is down: past the parry's window the shield turns into a guard.
func _held_parry() -> bool:
	if Input.is_physical_key_pressed(KEY_L) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		return true
	for id in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(id, JOY_BUTTON_RIGHT_SHOULDER):
			return true
	return false


## Where the left trigger is the shine (yellow worn in the Golden Sanctum) it is not also the wheel:
## holding it to light a mirror would slow the game to a quarter.
func _trigger_shines() -> bool:
	return game.light != null and game.iris.stance == "yellow"


## The shine (yellow's power): E, or the left trigger. Held, not tapped.
func _held_shine() -> bool:
	if Input.is_physical_key_pressed(KEY_E):
		return true
	for id in Input.get_connected_joypads():
		if Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) > 0.5:
			return true
	return false


func _held(dir: int) -> bool:
	var key := Input.is_physical_key_pressed(KEY_A if dir < 0 else KEY_D) \
		or Input.is_physical_key_pressed(KEY_LEFT if dir < 0 else KEY_RIGHT)
	var pad := false
	for id in Input.get_connected_joypads():
		if Input.get_joy_axis(id, JOY_AXIS_LEFT_X) * dir > 0.4:
			pad = true
			on_pad = true  # the stick is what moves her: any prompt names the controller's buttons
		pad = pad or (not wheel.open and Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT if dir < 0 else JOY_BUTTON_DPAD_RIGHT))
	return key or pad


## Up (dir -1) or down (1) held. The stick has to be pushed further than it is sideways (0.6, not
## 0.4), so a stick tilted a little while running never turns J into a rising cut or a plunge.
func _held_v(dir: int) -> bool:
	var key := Input.is_physical_key_pressed(KEY_W if dir < 0 else KEY_S) \
		or Input.is_physical_key_pressed(KEY_UP if dir < 0 else KEY_DOWN)
	var pad := false
	for id in Input.get_connected_joypads():
		if Input.get_joy_axis(id, JOY_AXIS_LEFT_Y) * dir > 0.6:
			pad = true
			on_pad = true
		pad = pad or (not wheel.open and Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP if dir < 0 else JOY_BUTTON_DPAD_DOWN))
	return key or pad


## The way the air dash goes, one of eight (y down), or zero with nothing held. On a controller
## the stick is split into eight equal sectors once it is pushed past half way, so a diagonal is
## as easy to hit as a straight line; the d-pad and the keys give what they hold. (The sectors are
## worked out as the rules' Sim.aim_of does it, copied here so the view runs on older rules too.)
func _aim() -> Vector2i:
	for id in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.5:
			var sector := int(roundf(stick.angle() / (PI / 4.0)))
			var d := Vector2.RIGHT.rotated(sector * PI / 4.0)
			return Vector2i(int(roundf(d.x)), int(roundf(d.y)))
		var pads := Vector2i(
			int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT)),
			int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP)))
		if pads != Vector2i.ZERO and not wheel.open:
			return pads
	var keys := func(a: Key, b: Key) -> int:
		return int(Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b))
	return Vector2i(keys.call(KEY_D, KEY_RIGHT) - keys.call(KEY_A, KEY_LEFT),
		keys.call(KEY_S, KEY_DOWN) - keys.call(KEY_W, KEY_UP))


## The color keys and the right stick are the color ring (colors.gd, color_input.gd): the stick is
## twelve slots, a key wears its primary, two keys mix. What it asks for goes to the rules as a pick.
func _read_colors() -> void:
	var down := color_down.keys()
	for id: String in color_tap:
		if not down.has(id):
			down.append(id)  # a tap let go before this frame still counts
	color_tap.clear()
	var stick := Vector2.ZERO
	for id in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		if v.length() > stick.length():
			stick = v
	if paused:
		down = []
		stick = Vector2.ZERO
	var held_wheel := Input.is_physical_key_pressed(KEY_O) and not paused
	for id in Input.get_connected_joypads():
		if Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) > 0.5 and not paused and not _trigger_shines():
			held_wheel = true
			on_pad = true
	var picked: Variant = wheel.step(held_wheel, stick, game.iris.stance, game.owns, wheel_cycle, wheel_fav, wheel_assign)
	wheel_cycle = 0
	wheel_fav = 0
	wheel_assign = false
	if wheel.open or picked != null:
		stick = Vector2.ZERO  # the wheel has the stick: it must not flick colors as well
	var ask: Variant = color_in.step(down, stick, game.iris.stance)
	if picked != null:
		ask = picked
	if stick.length() > Colors.DEAD:
		on_pad = true
	if ask != null:
		pressed["color"] = String(ask)
		pressed.erase("gray")
	if ask != null or color_in.active() or wheel.open:
		ring_t = 90
	elif ring_t > 0:
		ring_t -= 1


func _physics_process(_delta: float) -> void:
	_hold_to_restart()
	_hold_for_new_game()
	# before anything that returns early: a flick made while the picture is held on a hit is kept,
	# as a key pressed then is
	_read_colors()
	for s in [tune, wind, field, hum, gears, chimes, hall]:
		if s != null:
			s.stream_paused = paused
	if paused:
		_redraw()
		return
	if wheel.open:
		# the wheel slows time: one game frame in WHEEL_SLOW, the picture still drawn every frame
		wheel_tick += 1
		if wheel_tick % ColorWheel.WHEEL_SLOW != 0:
			_redraw()
			return
	_run_clocks()
	if freeze > 0:
		freeze -= 1  # presses stay buffered through hitstop
		_redraw()
		return
	if parry_stop:
		# The hit-stop that has just ended was a parry's. A shield press made during it was meant
		# for the blow she had already turned: it must not raise the shield a second time.
		pressed.erase("parry")
		parry_stop = false
	kept.clear()
	if game.done and game.depart != "" and end_t > DEPART_T:
		# she has chosen a way out of the hub, and the ferryman, the light or the path has taken her
		depart_id = game.depart_from
		_begin(game.depart, "", _depart_carry())
		return
	if game.done and stage == "final" and end_t > FinaleView.CARD and (end_t > FinaleView.CARD + 900 or not pressed.is_empty()):
		# the last card has been read: back to Gray Hollow, as it is now
		_begin("home", "", _hub_carry("sable_yard"))
		return
	if game.done and end_t > 200 and stage != "home" and stage != "yellow" and stage != "final" and (end_t > 620 or not pressed.is_empty()):
		# the drop has gone on ahead: follow it. Out of the Red Kingdom, the way home; out of any
		# other world, the hub
		var next := _stage_after(stage)
		_begin(next, "", _hub_carry("") if next == "home" and stage != "red" else {})
		return
	var input := pressed.duplicate()
	input["left"] = _held(-1)
	input["right"] = _held(1)
	input["up"] = _held_v(-1)
	input["down"] = _held_v(1)
	input["aim"] = _aim()
	input["parry_held"] = _held_parry()
	input["shine"] = _held_shine()
	if bot != null:
		input = bot.decide(game)  # its own up and down pass straight through; it sends no aim
	var was_led := game.led
	if bounce_t >= 0:
		bounce_t += 1  # (counted before the step, so the step a bounce happens on shows its frame 0)
	if slide_jump_t >= 0:
		slide_jump_t += 1  # (the same way)
	var was_done := game.done
	game.step(input)
	_note_use(input, was_led)
	pressed.clear()
	tick += 1
	Bloom.step(bloom, game.owned.keys().filter(func(k: String) -> bool: return game.owned[k] and not game.lent.has(k)), stage)
	_later()
	_react()
	_rumble_events()
	if game.done and not was_done:
		_save_what_follows()
	_scarf_step()
	for f: Sim.Foe in game.foes:
		drawn[f] = _foe_pose(f)
	_follow()
	_keep_after()
	_redraw()


## Clocks that keep running while the action is frozen on a hit.
## The Golden Sanctum's air: cues heard as they begin, the sparks about to go out ticking, and the three
## loops turned up and down by what is happening. The music stops when the Keeper falls, and the machines
## start, all at once.
func _run_yellow_audio() -> void:
	if stage != "yellow":
		return
	var p := game.iris
	var fallen: bool = game.vigil != null and game.vigil.state == "dead"
	for f: Sim.Foe in game.foes:
		if not YELLOW_FOES.has(f.kind) or f.kind == "vigil":
			continue
		var was: String = foe_was.get(f, "")
		if f.state != was and absf(f.x - p.x) < 260.0:
			if f.state == "windup":
				_play("clink" if f.kind == "acolyte" else "hiss", 1.0, -4.0)
			elif f.state == "flare":
				_play("rise" if f.kind == "lenseye" else "flutter", 1.0, -4.0)
		foe_was[f] = f.state
	# a spark's last 90 frames: its glass ticks softly, so that the light is heard running out
	latch_tick -= 1
	if latch_tick <= 0:
		for sk: Dictionary in game.light.sockets.values():
			if sk.kind != "main" and bool(sk.lit) and int(sk.timer) > 0 and int(sk.timer) <= 90 and absf(float(sk.x) - p.x) < 300.0:
				_play("tick", 1.3 - 0.2 * float(sk.timer) / 90.0, -12.0)
				latch_tick = 15
				break
	var lit := 0.0
	if hall_lit.size() > 0:
		lit = float(hall_lit[_hall_at(p.x)])
	var beams := false
	for b: Light.Beam in game.light.beams:
		if not b.hostile:
			beams = true
			break
	var machines_near := 0
	for m: Dictionary in game.machines.list:
		if bool(m.on) and absf(float(m.get("x", p.x)) - p.x) < 500.0:
			machines_near += 1
	var hum_db := (-18.0 if p.shining else -27.0) if beams else -60.0
	var gears_db := -18.0 if fallen else (-40.0 + 5.0 * minf(float(machines_near), 3.0) if machines_near > 0 else -60.0)
	var chimes_db := -60.0 if (fallen or game.done) else lerpf(-34.0, -17.0, lit)
	hum.volume_db = lerpf(hum.volume_db, hum_db, 0.05)
	gears.volume_db = lerpf(gears.volume_db, gears_db, 0.12 if fallen else 0.05)
	chimes.volume_db = lerpf(chimes.volume_db, chimes_db, 0.12 if fallen else 0.02)


func _run_clocks() -> void:
	_update_halls()
	_run_yellow_audio()
	for f: Dictionary in fx:
		# anything that counts down to a blow waits with the blow
		if freeze == 0 or not f.get("hold", false):
			f.t += 1
	fx = fx.filter(func(f: Dictionary) -> bool: return f.t < int(atlas.clips[f.clip].n))
	for m: Dictionary in motes:
		m.t += 1
		if m.has("to"):
			if m.t >= int(m.life):
				eye_red = true  # it has arrived: her eye takes the color from the first of them
			continue
		m.vel.y += float(m.get("fall", 0.0))
		m.pos += m.vel
		if m.has("floor") and m.pos.y >= float(m.floor):
			# dust comes to rest on the ground it falls to
			m.pos.y = float(m.floor)
			m.vel = Vector2.ZERO
			m.fall = 0.0
	motes = motes.filter(func(m: Dictionary) -> bool: return m.t < int(m.life))
	if shake > 0:
		shake -= 1
	if white_t > 0:
		white_t -= 1
	if title_t > 0:
		title_t -= 1
	if fade_in > 0:
		fade_in -= 1
	if slash_t >= 0 and slash_t < 100000:
		slash_t += 1
		if slash_t == 26:
			_play("land", 0.7, 2.0)  # the axe, hitting the dirt
			shake = 5
	if not ghost.is_empty():
		ghost.t += 1
		if ghost.t > 26:
			ghost = {}
	if not said.is_empty():
		said.t += 1
		if said.t > 330:
			said = {}
	if not cut.is_empty():
		cut.t += 1
		if cut.t > 12:
			cut = {}
	if freeze == 0:
		# cues count down to a blow, so they wait with it
		for g: Dictionary in glints:
			g.t += 1
		glints = glints.filter(func(g: Dictionary) -> bool: return g.t <= 11)
		if lash >= 0:
			lash += 1
		_stir_ground()
	if int(axe_lay.get("t", -1)) >= 0:
		axe_lay.t += 1
		if axe_lay.t >= LIFT_HOLD:
			axe_lay = {}
	if absorb >= 0:
		absorb += 1
	if day_t >= 0:
		day_t += 1
	if flash_t >= 0:
		flash_t += 1
	if far_seen >= 0:
		far_seen += 1
	# once the three have begun to go they go on going, whether she watches or not
	if council_watch >= FAR_COUNCIL_LINGER or _far_alpha() > 0.6:
		council_watch += 1
	if blood_reach >= 0.0 and blood_reach < 100000.0:
		blood_reach += 5.0
	if game.done:
		end_t += 1
	if stage == "orange" and game.flame != null and tick % 22 == 0 and not game.flame.heads().is_empty():
		_play("fuse", 1.0, -12.0)   # a front is burning along a wick somewhere
	FinaleView.sound(self)
	wind.volume_db = lerpf(wind.volume_db, -16.0 if wind_want > 0.0 and world != "red" else -60.0, 0.04)
	field.volume_db = lerpf(field.volume_db, -15.0 if wind_want > 0.0 and world == "red" else -60.0, 0.04)


func _fx(clip: String, at: Vector2, hold := false) -> void:
	fx.append({"clip": clip, "pos": at, "t": 0, "hold": hold})


## A field the rules may not have yet. Object.get() takes no default, so the view asks first: it
## then runs against rules older than these moves as well.
func _f(o: Object, name: String, d: Variant) -> Variant:
	return o.get(name) if name in o else d


## [clip, frame], or the picture that stood in for a new clip before the art for it was baked:
## nothing may ask the atlas for a name it does not have.
func _pick(clip: String, frame: int, alt: String, alt_frame: int) -> Array:
	if atlas.clips.has(clip):
		return [clip, frame]
	if atlas.clips.has(alt):
		return [alt, alt_frame]
	# neither: (an axe clip under a prefix that has no axe) the figure at rest
	var pre := alt.substr(0, alt.find("_") + 1)
	for last: String in [pre + "idle", pre + "rest"]:
		if atlas.clips.has(last):
			return [last, 0]
	return ["iris0_idle", 0]


## An effect's clip, or the older one in its place while the atlas lacks it.
func _fx_clip(clip: String, alt: String) -> String:
	return clip if atlas.clips.has(clip) else alt


## A sound a few steps from now (the second turn of a spin).
func _play_later(steps: int, n: String, pitch: float, db := 0.0) -> void:
	later.append({"t": steps, "name": n, "pitch": pitch, "db": db})


func _later() -> void:
	for s: Dictionary in later:
		s.t -= 1
		if int(s.t) <= 0:
			_play(s.name, s.pitch, s.db)
	later = later.filter(func(s: Dictionary) -> bool: return int(s.t) > 0)


## Dust thrown one way: each mote goes along `way` at 40 to 100 percent of it, scattered by up to
## `spread` in any direction. With `floor` given it comes to rest at that height (a row above the
## ground's own pale edge, where it shows).
func _dust(at: Vector2, count: int, way: Vector2, spread: float, color: Color, fall: float, life: int, floor := INF) -> void:
	for i in count:
		var v := way * randf_range(0.4, 1.0) + Vector2.from_angle(randf() * TAU) * randf() * spread
		var m := {"pos": at + Vector2(randf_range(-1.0, 1.0), 0.0), "vel": v, "fall": fall,
			"life": life + randi_range(-3, 4), "t": 0, "color": color}
		if floor < INF:
			m["floor"] = floor
		motes.append(m)


## Loose pixels thrown out from a point. With `floor` given they come to rest at that height.
## The color blood is drawn in: bright red on gray, pale rose where everything is a red.
func _blood() -> Color:
	return PALE_RED if stage == "red" else RED


## The rim that sets a cue off from its ground: ink, or the darkest blood in the Red Kingdom.
func _rim() -> Color:
	return INK_RED if stage == "red" else ink


func _burst(at: Vector2, count: int, color: Color, speed: float, fall: float, life: int, floor := INF) -> void:
	for i in count:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * speed
		var m := {"pos": at, "vel": v, "fall": fall, "life": life + randi_range(-4, 6), "t": 0, "color": color}
		if floor < INF:
			m["floor"] = floor
		motes.append(m)


## What she has done, so the prompt for it never needs to appear. Moving is noted here, from the
## keys; jumping, striking and the axe are noted in _react() when they happen. Nothing she
## presses while the game walks her to a kneeling spot does anything, so nothing is noted then.
func _note_use(input: Dictionary, was_led: bool) -> void:
	if not was_led and (input.get("left", false) or input.get("right", false)):
		used["move"] = true


## Everything that just happened in the rules becomes a picture, a sound, a jolt. When several
## things in one step ask for the picture to hold, or to shake, the strongest of them is what it gets.
func _react() -> void:
	var p := game.iris
	for e: Dictionary in game.events:
		match e.type:
			"hit":
				_fx("fx_hit", e.pos)
				freeze = maxi(freeze, stop + 2 if e.heavy else stop)
				shake = maxi(shake, 9 if e.heavy else 4)
				_play("heavy" if e.heavy else "hit", randf_range(0.94, 1.06))
				used["hit"] = true
				if e.heavy:
					used["axe_hit"] = true
				elif game.has_axe and not used.has("heavy") and p.state == "light" and not _f(p, "aloft", false):
					# a ground cut that landed with the axe on her back and never yet swung. Rising
					# cuts and air cuts on a lifted husk are a juggle she chose, not a sign of being
					# stuck, so they do not count toward the axe prompt.
					stuck["cuts"] = int(stuck.get("cuts", 0)) + 1
			"glance":
				# the cut was turned aside: the same spark her own parry makes
				_fx("fx_parry", e.pos)
				freeze = maxi(freeze, 3)
				_play("glance", 1.0 if e.foe == "sable" else 0.7)
			"parry":
				_fx("fx_parry", e.pos)
				freeze = maxi(freeze, stop + 5)
				parry_stop = true
				shake = maxi(shake, 8)
				flourish = 14
				_play("parry")
				used["parried"] = true
				if e.get("foe", "") == "bolt":
					used["bolt_parried"] = true
				if e.get("color", "") == "red":
					_burst(e.pos, 14, _blood(), 2.4, 0.12, 26)
				elif e.get("color", "") != "":
					_burst(e.pos, 14, Colors.rgb(e.color), 2.4, 0.12, 26)
				# The picture holds on the blow meeting her shield. In the rules the attacker is
				# already reeling, so for as long as the picture is held it is shown as it was a
				# frame ago, with its weapon where the shield met it. Its reeling pictures are baked
				# to begin from that same frame of its blow (a beast's from a stride of its charge),
				# so when the hold ends it is thrown back from there, not snapped to rest.
				for f: Sim.Foe in game.foes:
					if f.kind == e.get("foe", "") and f.state == "stagger" and f.t == 0 and drawn.has(f):
						kept[f] = drawn[f]
			"hurt":
				_fx("fx_hurt", e.pos)
				freeze = maxi(freeze, stop + 3)
				shake = maxi(shake, 10)
				white_t = 5
				_play("hurt")
				leap = {}  # knocked out of the air: that jump was not hers to finish
				# each prompt counts only the blows that are its own business
				if e.by == "bolt":
					stuck["bolts"] = int(stuck.get("bolts", 0)) + 1
				elif e.by == "sable" and game.training == "on":
					stuck["yard"] = int(stuck.get("yard", 0)) + 1
			"guard_block":
				_fx("fx_parry", e.pos)
				shake = maxi(shake, 3)
				_play("glance", 0.7)
				_dust(e.pos, 3, Vector2(-p.facing * 0.5, -0.3), 0.4, Color(bone, 0.6), 0.05, 12)
			"guard_break":
				_fx("fx_hurt", e.pos)
				freeze = maxi(freeze, stop + 4)
				shake = maxi(shake, 12)
				white_t = 4
				_play("crash", 0.6, -2.0)
				_dust(e.pos, 8, Vector2(-p.facing * 0.8, -0.5), 0.9, Color(bone, 0.8), 0.05, 18)
			"weak_hit":
				_fx("fx_parry", e.pos)
				_play("hit", 1.25, -4.0)
			"late_dodge":
				_fx("fx_parry", e.pos)
				_play("glance", 1.4, -3.0)
			"armor_crack", "armor_break":
				_fx("fx_hurt", e.pos)
				shake = maxi(shake, 8 if e.type == "armor_break" else 4)
				_play("crash" if e.type == "armor_break" else "glance", 0.7)
			"block":
				_fx("fx_hurt", e.pos)
				shake = maxi(shake, 6)
				_play("glance", 0.6)
			"kill":
				_play("kill", 1.0, 1.0)
				if e.foe == "beast" or e.foe == "thrower":
					shake = maxi(shake, 12)
					_play("crash", 0.8)
			"toll":
				# the ring spreads from the bell itself, and takes as long as the blow takes to land
				_fx("fx_toll", _mark_world(game.keeper, e.pos), true)
				_play("bell", 1.12 if e.get("second", false) else 1.0)
				if _cracked():
					_play("glance", 0.5, -5.0)  # the crack, rattling in it
			"glint":
				# a blade, a claw or a horn catches the light, and CUE frames later it lands: Sable's
				# axe at the top of its rise, a husk's knife as it draws back, a beast's horns as its
				# head goes down for a toss. One cue for all of them, as the yard taught it.
				glints.append({"who": e.who, "pos": e.pos, "t": 0, "tag": String(e.get("tag", "plain"))})
				# the cue has a tone for each color, on by default: gray's is the plain one
				_play("glance", _tone(String(e.get("color", ""))) * (0.6 if e.get("tag", "plain") == "slow" else (1.25 if e.get("tag", "plain") == "feint" else 1.0)), -8.0)
			"slam":
				# the Vigil Keeper's staff comes down
				shake = maxi(shake, 10)
				_play("thud", 0.8)
				_burst(e.pos, 6, Color(1.0, 0.9, 0.5, 0.8), 1.6, 0.12, 18)
			"halo_throw":
				_play("swing", 0.7, -2.0)
			"beam_flare":
				# the ring round the chest lens: the cue for the beam, CUE frames before it. A soft swell, no flash.
				_play("swell", 1.3, -6.0)
			"vigil_reel":
				# a halo given back, or a beam that has found its crown
				_fx("fx_hit", e.pos)
				shake = maxi(shake, 14)
				_play("crash", 0.7)
				_play("bell", 1.4, -4.0)
				_burst(e.pos, 10, Color(1.0, 0.92, 0.5, 0.9), 2.2, 0.12, 26)
			"vigil_phase":
				shake = maxi(shake, 12)
				_play("bell", 0.8 if e.phase == 1 else 0.6)
			"vigil_down":
				shake = maxi(shake, 22)
				_play("crash", 0.6)
				_burst(e.pos + Vector2(0.0, -40.0), 24, Color(1.0, 0.9, 0.45, 0.9), 2.8, 0.1, 40)
			"keeper_half":
				# half gone: the crack runs up the bell, and from here it comes down twice
				shake = maxi(shake, 12)
				_play("bell", 0.7, 1.0)
				_play("crash", 1.3, -5.0)
				# chips of it, from the bell itself, coming to rest on the ground
				var k: Sim.Foe = game.keeper
				_burst(_mark_world(k, e.pos) - Vector2(0, 6), 16, bone, 2.2, 0.14, 30, k.y - 1.0)
			"heal":
				_play("heal")
			"lantern":
				_play("lantern")
			"music":
				tune.play()
			"silence":
				tune.stop()
				wind_want = 0.0
				wind.volume_db = -60.0
			"redflash":
				slash_t = 0
				slash_at = e.pos
				ghost = sable_drawn.duplicate()
				ghost["t"] = 0
				freeze = maxi(freeze, 18)
				_play("slash")
			"lift":
				_play("axe")
				if not axe_lay.is_empty():
					axe_lay.t = 0  # it is in her hand: the one on the ground goes in a moment (see LIFT_HOLD)
			"axe":
				wind_want = 1.0
			"keeper_down":
				_play("bell", 0.62, 2.0)
				shake = maxi(shake, 26)
			"stitch":
				_play("tick", 1.4, -2.0)
			"linen":
				_play("tick", 0.6, -6.0)
			"dark":
				_play("swell", 0.5, -2.0)
				shake = maxi(shake, 8)
			"matron_phase":
				shake = maxi(shake, 12)
				_play("bell", 0.7, -2.0)
			"hearthwarden":
				shake = maxi(shake, 10)
				_play("thud", 0.6)
			"warden_phase":
				shake = maxi(shake, 12)
				_play("bell", 0.8, -2.0)
			"pair":
				_play("tick", 1.5, -2.0)
			"gutter":
				_play("glance", 0.7)
				_burst(e.pos, 10, Color(1.0, 0.55, 0.15, 0.8), 1.8, 0.08, 26)
			"hearthwarden_down":
				shake = maxi(shake, 22)
				_play("crash", 0.8)
				_burst(e.pos + Vector2(0.0, -40.0), 20, Color(1.0, 0.55, 0.15, 0.9), 2.6, 0.1, 40)
			"orange_returns":
				shake = maxi(shake, 6)
				_play("swell", 1.1)
				_burst(e.pos, 16, Color(1.0, 0.55, 0.15, 0.9), 2.0, 0.04, 36)
			"hearth_opens":
				_play("seal", 0.9, -4.0)
			"matron_down":
				shake = maxi(shake, 22)
				_play("crash", 0.7)
				_burst(e.pos + Vector2(0.0, -40.0), 20, Color(0.7, 0.45, 1.0, 0.9), 2.6, 0.1, 40)
			"spark":
				_play("spark")
				wind_want = 0.0
			"respawn", "fell":
				if e.type == "fell":
					_play("hurt")
				# back at the lantern: nothing of the fight she left is still in the picture
				banner_view = 0.0
				glints = []
				lash = -1
				leap = {}
				failed = {}
				cam = _cam_target()
				eye_trail.clear()
				after_hist.clear()
				bounce_t = -1
				slide_jump_t = -1
			"jump":
				if e.air or e.wall:
					tuck_t = 0
				_play("flip" if e.air and not e.wall else "jump", 1.25 if e.wall else 1.0)
				if e.wall:
					_dust(Vector2(p.x - p.facing * 4.0, p.y - 6.0), 3, Vector2(p.facing * 0.5, -0.2), 0.3, Color(bone, 0.5), 0.04, 14)
				elif not e.air and p.on_ground:
					_dust(Vector2(p.x, p.y - 1.0), 2, Vector2(0.0, -0.3), 0.5, Color(bone, 0.5), 0.06, 12, p.y - 1.0)
				used["double" if e.air and not e.wall else ("cling" if e.wall else "jump")] = true
				if not e.air and not e.wall:
					# a jump from the ground: watch whether a wall sends it back (see _leap_ended)
					leap = {"y": stood_y, "top": INF, "x": 0.0}
			"land":
				if p.state != "plunge_land" and p.state != "chop_land":
					_play("land")  # (those two landings have sounds of their own)
				if p.state == "free":
					land_t = 12
					_dust(Vector2(p.x, p.y - 1.0), 4, Vector2(0.0, -0.5), 0.8, Color(bone, 0.6), 0.06, 16, p.y - 1.0)
				_leap_ended()
			"dodge":
				_play("dodge")
			"tell":
				# a foe's body says jump or dodge; a sound under it says so too
				if e.answer == "jump":
					_play("thud", 0.6, -10.0)
				else:
					_play("swell", 0.65, -6.0)
			"evade":
				# over it or through it: she is free, and goes over in a somersault
				_play("swing", 1.5, -8.0)
				_burst(e.pos, 7, Color(bone, 0.8), 1.4, 0.04, 16)
				if e.how == "jump":
					tuck_t = 0
			"swing":
				used["heavy" if e.heavy else "light"] = true
				if e.get("slash", false):
					# the line that took Sable, hers now
					cut = {"x": e.pos.x, "y": e.pos.y, "facing": int(e.facing), "t": 0}
					_play("slash", 1.1)
				else:
					_swing_sound(String(e.get("move", "axe" if e.heavy else "cut")), e.heavy)
			# ---- the moves of 2026-12-09
			"slide":
				_play("dodge", 0.75)
				low_t = 0
			"slide_end":
				if e.why == "jump":
					slide_jump_t = 0
				if e.why == "wall" or e.why == "lip":
					# stopped short: a scuff of dust at her front foot
					_play("thud", 1.6, -8.0)
					_dust(e.pos + Vector2(p.facing * 8.0, -1.0), 4, Vector2(-p.facing * 0.6, -0.6), 0.4,
						Color(bone, 0.6), 0.06, 16, e.pos.y - 1.0)
			"under":
				_play("dodge", 1.5, -8.0)
			"airdash":
				_play("dodge", 1.35)
				fast_cam = 10
				# a puff left behind where she pushed off, thrown against the way she goes
				var d: Vector2i = e.dir
				var back := -Vector2(d).normalized() if d != Vector2i.ZERO else Vector2(-p.facing, 0.0)
				_dust(e.pos + Vector2(0.0, -16.0), 6, back * 1.4, 0.4, Color(bone, 0.6), 0.02, 16)
			"dash_refresh":
				_play("tick", 1.8, -6.0)
			"dash_end":
				# the dash let go of her sword's reach in a single picture; held a moment and faded
				# under the fall or run that follows, the eye is given the frame between them instead
				if not after_hist.is_empty():
					dash_settle = after_hist[0].duplicate()
					dash_settle_t = 0
			"vault":
				_play("land", 1.3, -4.0)
				vault_top = float(e.pos.y)
				leap = {}  # the wall was climbed, and a vault sends no land event
				_dust(e.pos, 4, Vector2(0.0, -0.5), 0.6, Color(bone, 0.6), 0.06, 16, e.pos.y - 1.0)
			"full_speed":
				_play("cloth", 1.6, -12.0)
				_dust(e.pos + Vector2(-e.facing * 6.0, -1.0), 3, Vector2(-e.facing * 0.7, -0.4), 0.3,
					Color(bone, 0.55), 0.05, 16, e.pos.y - 1.0)
			"launch":
				_play("hit", 0.8, -4.0)
				_play("jump", 0.7, -4.0)
				_dust(e.pos + Vector2(0.0, -1.0), 8, Vector2(0.0, -0.8), 0.8, Color(bone, 0.6), 0.07, 18, e.pos.y - 1.0)
			"downed":
				_play("thud", 1.4, -4.0)
				_dust(e.pos + Vector2(0.0, -1.0), 6, Vector2(0.0, -0.6), 0.9, Color(bone, 0.6), 0.07, 18, e.pos.y - 1.0)
			"bounce":
				_fx(_fx_clip("fx_bounce", "fx_parry"), e.pos)
				freeze = maxi(freeze, 2)
				bounce_t = 0
				if e.glance or e.harmless:
					_play("glance", 1.3)
				else:
					_play("hit", 1.2, -2.0)
				_play("jump", 1.5, -6.0)
			"plunge_land":
				_play("land", 0.9)
				_dust(e.pos + Vector2(0.0, -1.0), 4, Vector2(0.0, -0.5), 0.8, Color(bone, 0.6), 0.06, 16, e.pos.y - 1.0)
			"chop_land":
				# the head goes into the ground where the picture puts it
				var at := Vector2(_iris_mark(e.pos).x, e.pos.y - 1.0)
				_fx(_fx_clip("fx_slam", "fx_hit"), at)
				_dust(at + Vector2(0.0, -1.0), 8, Vector2(1.8, -0.5), 0.4, Color(bone, 0.7), 0.08, 22, e.pos.y - 1.0)
				_dust(at + Vector2(0.0, -1.0), 8, Vector2(-1.8, -0.5), 0.4, Color(bone, 0.7), 0.08, 22, e.pos.y - 1.0)
				_play("thud", 1.0, 2.0)
				shake = maxi(shake, 10)
				if int(e.struck) > 0:
					_play("heavy", 0.9)
					shake = maxi(shake, 12)
					freeze = maxi(freeze, stop + 2)
			# ---- the Red Kingdom
			"rake":
				_play("snort")
				_burst(e.pos, 7, Color(bone, 0.7), 1.3, 0.05, 20)
			"charge":
				_play("hoof", 0.8, 2.0)
			"crash":
				_fx("fx_hurt", e.pos)
				shake = maxi(shake, 14)
				freeze = maxi(freeze, 5)
				_play("crash")
				_burst(e.pos, 12, Color(bone, 0.8), 2.6, 0.14, 24)
			"wind":
				_play("creak")
			"loose":
				_play("twang")
			"bolt_break":
				_play("tick")
				_burst(e.pos, 4, bone, 1.4, 0.1, 12)
			"couch":
				# the pole comes down level: the same cue as a blade's, on the spearhead, in its red
				glints.append({"who": game.bearer, "pos": e.pos, "t": 0})
				_play("glance", 1.5, -6.0)
			"unfurl":
				_play("cloth")
			"lash":
				# The cloth is about to run along the ground and no shield turns it: a line on the
				# ground (see _paint_lash), and the cloth snapping taut, pitched well above its
				# unfurling and nothing like the ring of a glint.
				lash = 0
				_play("cloth", 1.8, 2.0)
			"sweep":
				_play("dodge", 0.6, 3.0)
			"thrust":
				_play("swing", 0.5)
			"plant":
				_play("thud")
				shake = maxi(shake, 18)
				_burst(e.pos, 10, Color(bone, 0.8), 2.2, 0.12, 22)
			"front":
				wind_want = 0.0
				front_begun = true
			"bearer_down":
				shake = maxi(shake, 20)
				_play("thud", 0.7, 2.0)
			"absorb":
				absorb = 0
				eye_red = false
				if game.bearer == null:
					absorb_from = e.pos      # the cracked crown lens (the Matron's linen, the Keeper's veil, the Gardener's hedge, the Warden's hearth): the color leaves it as drops
				else:
					cloth = _cloth_points()
				_play("spark", 0.7)
			"green_returns":
				shake = maxi(shake, 6)
				_play("swell", 0.9)
				_burst(e.pos, 16, Color(GREEN_DROP, 0.9), 2.0, 0.04, 36)
			"finale_begin", "finale_phase", "keeper_stands", "release_hint", "release_begin", "color_leaves", "keeper_smiles", "first_color", "bloom", \
			"keep", "keeper_falls", "keeper_ending", "gate_hush", "gate_open":
				FinaleView.event(self, e)
			"stayed":
				_play("swell", 0.4, -6.0)
			"ending":
				FinaleView.event(self, e)
				epilogue = String(e.id)
				if not game.finale.skip:   # (an ending only looked at, with --at=stand, is not one she has seen)
					record = Epilogue.remember(record, epilogue)
				if Epilogue.shows_color(epilogue):
					for id: String in taken:
						bloom[id] = 1.0   # the colors she let go are all back at once
			"survivor_met", "survivor_talk":
				_play("chime_dull", 1.2, -4.0)
				said = {"text": String(e.line), "x": e.pos.x, "y": e.pos.y, "t": 0}
			"secret":
				found[e.id] = true
				_write_save()   # kept at once: closing the game here does not shut it again
				_play("chime", 1.35, -2.0)
				_play({"door": "seal", "ice": "glance", "window": "kindle", "brazier": "whump", "cairn": "crunch", "playbill": "applause",
					"infirmary": "creak", "lens": "kindle", "moth": "clink", "view": "swell", "garden": "seal",
					"choir": "rustle", "chapel": "chime", "gallery": "swell", "rowboat": "gush",
					"nest": "wing", "can": "chain", "hatch": "crash", "honey": "clink", "dome": "swell", "stage": "applause"}.get(e.art, "swell"), 1.1, -4.0)
				_burst(e.pos, 12, Color(Colors.rgb(e.color), 0.9), 1.6, 0.03, 34)
			"straw":
				_play("rustle", 0.8, -2.0)
				_burst(e.pos, 5, Color("c79a4e"), 1.4, 0.08, 20)
			"bell_home":
				# the whole bell: from its tower, softer the farther off she is; the first time it is heard in any world
				var far := absf(game.iris.x - SecretsPaint.TOWER_X) if stage == "home" else 900.0
				_play("bell", 0.75, -5.0 if e.first else -7.0 - minf(far / 180.0, 11.0))
				if e.first:
					_play("swell", 0.8, -4.0)
			"home_sound":   # what she has found, at home (secrets.gd)
				match String(e.what):
					"beat":
						_play("thud", 1.5, -14.0)
					"hum":
						_play("lullaby", 0.75, -13.0)
			"raven_flap":
				_play("wing", 1.0 + 0.05 * float(tick % 3), -9.0)
			"raven_land":
				_play("wing", 0.8, -11.0)
			"raven_croak":
				_play("croak", 1.0, -8.0)
			"vine":
				_play("rustle", 1.0 if not e.renew else 1.2, 0.0)
				_burst(e.pos, 8, Color(GREEN_DROP, 0.8), 1.4, 0.06, 20)
			"wither":
				_play("lash", 0.7, -6.0)
			"swing_grab":
				_play("grab", 1.0)
				_burst(e.pos, 4, Color(GREEN_DROP, 0.8), 1.0, 0.05, 14)
			"swing_throw":
				_play("whoosh", 1.0 + 0.1 * float(e.dir), -2.0)
			"swing_drop":
				_play("lash", 0.8, -4.0)
			# ---- the Ember Hearth's wicks and fires
			"flame_lit":
				_play("whump", 1.0)
			"flame_light", "flame_soot_lit":
				_play("kindle", 1.0, -2.0)
			"flame_cut":
				_play("snip", 1.0)
			"flame_out":
				_play("hiss", 1.2, -6.0)
			"flame_runner_down":
				_play("crackle", 1.3, -4.0)
			"echo", "ember":
				_play("crackle", 1.0 + 0.1 * float(absi(String(e.foe).hash()) % 4), -3.0)
			"seed":
				_play("tick", 0.8, 4.0 if e.what == "lit" else -2.0)
			"bramble":
				_play("creak", 0.6)
			"gardener_down":
				shake = maxi(shake, 16)
				_play("thud", 0.8, 2.0)
			"purple_returns":
				shake = maxi(shake, 6)
				_play("swell", 0.9)
				_burst(e.pos, 16, Color(PURPLE_DROP, 0.9), 2.0, 0.04, 36)
			"troughs_dry":
				_play("thud", 0.8, -4.0)
				_play("tick", 0.7, -6.0)
			"skylight":
				day_t = 0
				_play("seal", 0.6, -4.0)
			"lamp_down":
				_play("tick", 0.5, -8.0)
			"ledger":
				_play("tick", 1.2, -6.0)
				_play("swell", 0.7, -6.0)
			"warp":
				fade_in = 40          # the wing she steps into comes up out of the dark
				cam = Vector2(float(e.to) - VIEW.x * 0.5, cam.y)
				eye_trail.clear()
			"yellow_returns":
				shake = maxi(shake, 6)
				_play("swell")
				_burst(e.pos, 16, Color(1.0, 0.92, 0.5, 0.9), 2.0, 0.04, 36)
			"daylight":
				# the roof opens: real daylight, and every machine in the tower begins
				day_t = 0
				_play("seal", 0.8)
			"flash":
				flash_t = 0
				_play("spark", 1.6)
				_burst(e.pos, 10, Color(1.0, 0.97, 0.7, 0.9), 1.6, 0.0, 20)
			"red_returns":
				blood_from = e.pos.x
				blood_reach = 0.0
				wind_want = 1.0
				_play("swell")
			"seal_open":
				_fx("fx_hit", e.pos)
				shake = maxi(shake, 10)
				_play("seal")
				_burst(e.pos, 16, _blood(), 2.6, 0.1, 26)
			"bleed":
				_burst(e.pos, 5, _blood(), 0.8, 0.16, 30)
			"herd_show":
				# what the beast keeper lets slip. Suggested wording: the designer's to replace.
				said = {"text": "SHE DROPS HER HEAD FIRST. ALWAYS DID.", "x": e.pos.x, "y": e.pos.y, "t": 0}
			"herd_last":
				said = {"text": "I TAUGHT HER THAT.", "x": e.pos.x, "y": e.pos.y, "t": 0}
			"stance":
				_play("tick", 1.4 if e.color != "" else 0.9)
			"exit":
				wind_want = 0.0
			# ---- the leaning mixed colors (tertiary.gd)
			"spring_plant":
				_play("coil", 1.0, -2.0)
			"spring":
				_play("boing", 1.0, -2.0)
			"resin":
				_play("drip", 1.0, -6.0)
			"pull", "barge_pull":
				_play("chain", 1.0, -4.0)
			"lull":
				_play("lullaby", 1.0, -6.0)
			"rust_break":
				_play("crunch", 1.0, -2.0)
				_burst(e.pos, 10, Colors.rgb("vermilion").darkened(0.4), 2.0, 0.1, 22)
			"ovation":
				_play("applause", 1.0, -4.0)
			"comb_open":
				_play("reed", 1.0, -2.0)
			"curtain_open":
				_play("drape", 1.0, -2.0)
			# ---- the hub: the ways out of Gray Hollow
			"ferry_come":
				_play("creak", 0.8, -4.0)
				_play("tick", 0.6, -6.0)
			"shine_open":
				_play("rise", 0.7, -8.0)
			"shine_on":
				_play("swell", 1.4, -2.0)
			"shine_step":
				_play("chime", 0.8 + 0.07 * float(e.n), -6.0)
			"reveal_hint":
				_play("tick", 0.7, -10.0)
			"reveal_step":
				_play("tick", 1.0 + 0.08 * float(e.n), -6.0)
			"spark_rise":
				_play("spark", 1.0, -4.0)
			"home_hush":
				_play("rise", 0.7, -8.0)
			"depart":
				wind_want = 0.0
				_play("swell", 0.8, -4.0)
			# ---- the Golden Sanctum
			"socket_lit":
				_play("chime", 0.667 if String(game.light.sockets[e.id].kind) == "main" else 1.0, -2.0)
			"socket_fade":
				_play("chime_dull", 1.0, -6.0)
			"mirror_turn":
				_play("land", 1.7, -6.0)
				_play("tick", 0.8, -6.0)
			"machine_on":
				_play("creak", 1.3, -6.0)
			"machine_off":
				_play("thud", 1.5, -10.0)
			"shine_on":
				_play("rise", 0.9, -4.0)
			"shine_off":
				_play("glance", 1.4, -10.0)
			# ---- the blue world
			"blue_granted":
				_play("swell", 1.2)
				said = {"text": "BLUE IS YOURS.  %s" % ("RIGHT STICK LOWER LEFT" if on_pad else "I"), "x": e.pos.x, "y": e.pos.y, "t": 0}
			"ice":
				_play("tick", 1.8)
				_play("glance", 1.5, -6.0)
			"ice_crack":
				_play("creak", 1.6, -4.0)
			"warn":
				_play("swell", 0.8, -4.0)         # the Keeper lifts its arms: a wave or the tears are coming
			"wave":
				_play("crash", 0.6, -4.0)
				shake = maxi(shake, 6)
			"wave_freeze":
				_play("tick", 1.8)
				_play("glance", 1.4, -6.0)
				_burst(e.pos, 8, Color(0.8, 0.92, 1.0, 0.9), 1.4, 0.06, 20)
			"wave_break":
				_burst(e.pos, 10, Color(0.6, 0.8, 1.0, 0.9), 2.0, 0.1, 22)
			"tears_mark", "drip_mark":
				_play("tick", 2.0, -12.0)
			"tear":
				_play("tick", 0.8, -8.0)
				_burst(e.pos + Vector2(0.0, -4.0), 4, Color(0.6, 0.8, 1.0, 0.8), 1.2, 0.1, 14)
			"flood":
				_play("swell", 0.5, -2.0)
				shake = maxi(shake, 8)
			"weeper_phase":
				shake = maxi(shake, 12)
				_play("bell", 0.55, -2.0)
			"weeper_down":
				shake = maxi(shake, 22)
				_play("crash", 0.6)
				_burst(e.pos + Vector2(0.0, -40.0), 20, Color(0.5, 0.75, 1.0, 0.9), 2.6, 0.1, 40)
			"arena_drain":
				_play("thud", 0.7, -4.0)
			"ringer_toll":
				_play("bell", 0.5, -6.0)
			"lesson_ring":
				_play("bell", 0.7, -2.0)
			"lesson_freeze":
				_play("seal", 0.5, -4.0)
				_burst(e.pos + Vector2(0.0, -4.0), 8, Color(0.85, 0.94, 1.0, 0.9), 1.2, 0.03, 24)
			"row_begin":
				_play("thud", 0.5, -4.0)
			"blue_returns":
				shake = maxi(shake, 6)
				_play("swell", 0.8)
				_burst(e.pos, 16, Color(BLUE, 0.9), 2.0, 0.04, 36)
			"color_returns":
				# a leaning world's color, taken from its keeper: heard and seen like the others
				shake = maxi(shake, 6)
				_play("swell", 1.1)
				_burst(e.pos, 16, Color(Colors.rgb(String(e.color)), 0.9), 2.0, 0.04, 36)
			"room_solved":
				_play("chime", 1.0, -4.0)
			"ebb":
				_play("seal", 0.5, -4.0)
			# ---- the Violet Hospice
			"sluice_open":
				_play("gush", 1.0, -2.0)
			"valve":
				_play("clunk", 1.0, -2.0)
			"flow":
				_play("tick", 0.5, -8.0)
			"gate_open":
				_play("swell", 1.1, -2.0)
			"dam":
				_play("drain", 1.0, -2.0)
			"thaw":
				_play("drip", 1.3, -6.0)
			"room_reset":
				_play("creak", 0.8, -8.0)
			"seam":
				_play("swell", 1.5, -2.0)
				_play("glance", 0.9, -4.0)
			"bruise":
				if e.on:
					_play("tick", 0.8, -4.0)
			"shatter":
				_play("glance", 1.6, -2.0)
				_play("thud", 1.3, -6.0)
			"stir":
				_play("tick", 0.7, -6.0)
			"mix":
				_play("swell", 0.9, -2.0)
				_play("glance", 1.2, -8.0)
			"vessel_full":
				_play("swell", 1.3, -4.0)
			"ice_melt":
				_play("land", 1.4, -8.0)
			"boat_stall":
				_play("thud", 0.8, -4.0)
			"bell":
				_play("tick", 0.6 if e.open else 0.5, -2.0)
				_play("swell", 1.6 if e.open else 1.3, -8.0)
			"tide_toll":
				_play("swell", 0.7, -10.0)
			"tide_turn":
				_play("creak", 0.7, -12.0)
			"drowned":
				_play("land", 0.6, -4.0)
			"reform":
				_play("creak", 0.9, -6.0)
			# ---- the other bosses, wakings and hazards that were silent
			"warden_down":
				shake = maxi(shake, 14)
				_play("crash", 0.7, -2.0)
				_play("whump", 0.6, -2.0)
			"gardener_phase":
				shake = maxi(shake, 8)
				_play("rustle", 0.6)
				_play("creak", 0.6, -4.0)
			"garden_open":
				_play("rustle", 0.8, -2.0)
				_play("swell", 1.1, -6.0)
			"field_won":
				_play("swell", 0.8, -2.0)
				_play("bell", 0.6, -8.0)
			"cog_wake":
				_play("clunk", 1.2, -4.0)
			"foe_fire":
				_play("kindle", 0.8, -4.0)
			"ignite":
				_play("kindle", 1.3, -8.0)
			"hook":
				_play("chain", 1.2, -6.0)
			"tinder_lit":
				_play("kindle", 1.0, -6.0)
			# ---- Sable in the village
			"mate_jump":
				_play("jump", 0.85 if not e.wall else 1.05, -5.0)
			"mate_land":
				_play("land", 0.85, -5.0)
				mate_land = 12
			"mate_swing":
				_play("swing", 0.6, -5.0)
			"mate_hit":
				# his axe in a husk: the hit, without the hold Iris's own blows get
				_fx("fx_hit", e.pos)
				shake = 6
				_play("heavy", randf_range(0.9, 1.0), -2.0)
			"mate_parry":
				# a husk's blow turned aside on his haft: the spark of a parry, so he is seen to do it
				_fx("fx_parry", e.pos)
				freeze = 3
				_play("parry", 0.9, -3.0)
	if stage == "red":
		for f: Sim.Foe in game.foes:
			if f.kind == "beast" and f.state == "charge" and f.t % 7 == 0:
				_play("hoof", randf_range(0.9, 1.1))
			elif f.kind == "thrower" and f.state == "wind" and (f.t == 18 or f.t == 36):
				_play("creak", 1.1)


## Each blow has a voice of its own, from the same few sounds: higher for the quick cuts, lower
## for the axe, and a spin's axe sings twice as it comes round.
func _swing_sound(move: String, heavy: bool) -> void:
	match move:
		"rising":
			_play("swing", 1.25, -4.0)
		"plunge":
			_play("swing", 0.8, -4.0)
		"lunge":
			_play("dodge", 1.6)
			_play("swing", 1.4, -4.0)
		"crush":
			_play("swing", 0.5, -4.0)
		"chop":
			_play("swing", 0.55, -4.0)
		"slide_cut":
			_play("swing", 1.15, -4.0)
		"dash_cut":
			_play("swing", 1.2, -4.0)
		"slide_spin", "dash_spin":
			_play("swing", 0.6, -4.0)
			_play_later(5, "swing", 0.66, -4.0)
		_:
			# the ground chain, the air chain and the axe, as before
			_play("swing", 0.62 if heavy else randf_range(0.95, 1.1), -4.0)


## A distance the stages were framed with at 320 x 180, scaled to the wider picture, so that she
## sits in it where she always did.
func _kx(v: float) -> float:
	return v * VIEW.x / ART_VIEW.x


func _ky(v: float) -> float:
	return v * VIEW.y / ART_VIEW.y


func _cam_target() -> Vector2:
	var p := game.iris
	# the faster she runs, the further ahead of her it looks
	var x := p.x - _kx(140.0) + p.facing * (22.0 + 14.0 * float(_f(p, "momentum", 0.0)))
	if game.locked.x >= 0.0:
		# a fight holds the camera on its ground
		var a := game.locked.x - 18.0
		var b := game.locked.y + 18.0 - VIEW.x
		x = clampf(x, minf(a, b), maxf(a, b))
	x = clampf(x, 0.0, game.width - VIEW.x)
	# it only rises when she climbs, and dips to show her what is under a drop
	var y := clampf(p.y - _ky(100.0) + look_down, float(level.top), REST_Y)
	if stage == "gray" and game.village != "over":
		var m: Sim.Foe = game.sable
		if p.state == "sit":
			# the two of them on the tower, the moon over their shoulders
			x = (p.x + m.x) * 0.5 - _kx(118.0)
			y = p.y - _ky(112.0)
		elif absf(m.x - p.x) < 260.0 and absf(m.y - p.y) < 170.0:
			# Sable in the picture with her: halfway between them, as long as she herself stays
			# well inside it
			x = clampf((p.x + m.x) * 0.5 - VIEW.x * 0.5, p.x - _kx(250.0), p.x - _kx(70.0))
			y = clampf(minf(p.y, m.y) - _ky(100.0) + look_down, p.y - _ky(150.0), p.y - _ky(60.0))
		x = clampf(x, 0.0, game.width - VIEW.x)
		y = clampf(y, float(level.top), REST_Y)
	if p.y < stood_y:
		# A launcher, a juggle or a pogo throws her up a long way for a moment: the floor she rose
		# from, and the feet of what she is fighting on it, stay on the screen. Only once she is
		# higher than FLOOR_HOLD above it does the camera rise with her, step for step, so the
		# floor leaves the bottom smoothly and never jumps.
		y = maxf(y, minf(stood_y - FLOOR_ON_SCREEN - maxf(0.0, stood_y - p.y - FLOOR_HOLD), REST_Y))
	if lens_view > 0.0:
		# on the Oculus roof it rises so that the Great Lens stays in the picture; her own feet stay in it too
		y = maxf(minf(y, y - 34.0 * smoothstep(0.0, 1.0, lens_view)), p.y - VIEW.y + 12.0)
	if banner_view > 0.0:
		# at the front it rises further, until the tallest picture of the bearer fits under the top
		# of the screen: the cloth going up is the only warning the sweep gives before its line
		y = minf(y, lerpf(y, game.bearer.y - banner_room, smoothstep(0.0, 1.0, banner_view)))
		# but never so far that her own feet leave the bottom of the screen (as they would while the
		# camera eases back down after she has stepped off the arena)
		y = maxf(y, p.y - VIEW.y + 12.0)
	return Vector2(x, y)


## Whether the whole banner has to be in the picture: while the fight at the front is on, and
## after it until the red has been taken from the cloth, for as long as she stands on the arena's
## level. Once she has gone down off it the camera follows her down.
func _banner_up() -> bool:
	return stage == "red" and not game.has_red and (game.front_on or game.bearer.state == "dead") \
		and stood_y <= game.bearer.y + 0.5


## Whether she is on top of the watch tower, or in the air over it: that is where the banner is
## first seen from, far off.
func _on_tower() -> bool:
	var p := game.iris
	for s: Array in level.solids:
		if String(s[3]) == "tower" and p.y <= float(s[1]) + 0.5 \
				and p.x > float(s[0]) - Sim.HALF and p.x < float(s[0]) + float(s[2]) + Sim.HALF:
			return true
	return false


## How far the camera should dip: when she is falling, or stands high up at an edge she faces,
## so that where she will land is on the screen before she gets there.
func _look_down_want() -> float:
	var p := game.iris
	# a plunge, a chop, a dash or a hold in the air are short drops: there is no dip to chase them
	if p.state in ["plunge", "chop", "chop_fall", "airdash"] or int(_f(p, "hang", 0)) > 0:
		return 0.0
	if not p.on_ground:
		return 50.0 if p.vy > 2.0 and p.cling == 0 else 0.0
	if p.y < game.ground - 60.0 and game.floor_at(p.x + p.facing * 26.0, p.y) > p.y + 50.0:
		return 50.0
	return 0.0


func _follow() -> void:
	var p := game.iris
	look_down = lerpf(look_down, _look_down_want(), 0.07)
	# the rise for the banner eases in and out: it takes three quarters of a second each way
	banner_view = move_toward(banner_view, 1.0 if _banner_up() else 0.0, 1.0 / 45.0)
	lens_view = move_toward(lens_view, 1.0 if game.vigil_on else 0.0, 1.0 / 60.0)
	var want := _cam_target()
	# a dash (and for a moment after it) or a lunge covers ground faster than the easing follows:
	# it keeps up a little harder then, so she is never left near the edge of the screen
	if p.state == "airdash":
		fast_cam = 10
	elif fast_cam > 0:
		fast_cam -= 1
	var lunging := p.state == "riposte" and p.t >= RIPOSTE_LEAD and p.t < RIPOSTE_LEAD + RIPOSTE_ACTIVE
	cam.x = lerpf(cam.x, want.x, 0.18 if fast_cam > 0 or lunging else 0.1)
	cam.y = lerpf(cam.y, want.y, 0.12)
	# however far behind the easing is (stepping off the arena at the front, it starts 41 px up),
	# her feet never leave the bottom of the screen; nor does it ever look under the ground
	cam.y = maxf(cam.y, minf(p.y - VIEW.y + 4.0, REST_Y))
	if game.axe_x >= 0.0:
		axe_lay = {"x": game.axe_x, "dir": game.axe_dir, "t": -1}
	if lash >= 0:
		# the warning stays until the cloth has run its length, or the sweep never comes
		var b: Sim.Foe = game.bearer
		if not (b.state == "sweep_windup" or b.state == "again" or (b.state == "sweep" and b.t < 11)):
			lash = -1
	if stage == "red" and far_seen < 0 and _on_tower():
		far_seen = 0
	if _cracked() and tick % 6 == 0:
		# Dust from the split in the bell, for as long as the keeper stands. The mark is the middle
		# of the bell's mouth. From a raised bell the dust falls out of the mouth. With the bell
		# on the ground the split rises from the mark: the dust starts a little way up it and
		# spills out to either side, to come to rest on the ground at the bell's foot (the bell is
		# as pale as the dust, so it only shows once it is clear of the bell).
		var k: Sim.Foe = game.keeper
		var at := _mark_world(k, Vector2(k.x + k.facing * 21.0, k.y))
		var drift := randf_range(-0.3, 0.3)
		if at.y > k.y - 4.0:
			at += Vector2(-k.facing * randf_range(0.0, 3.0), -randf_range(2.0, 10.0))
			drift = randf_range(0.5, 1.0) * (1.0 if randf() < 0.5 else -1.0)
		motes.append({"pos": at, "vel": Vector2(drift, 0.1), "fall": 0.05, "life": 40, "t": 0,
			"color": Color(bone, 0.9), "floor": k.y - 1.0})
	if p.state == "free" and p.on_ground and absf(p.vx) > 0.3:
		# Strides by the ground covered, not by time: the run clip is paced to RUN_SPEED, so at full
		# speed she takes the same strides faster and her feet never slide.
		var was := int(run_dist / RUN_SPEED)
		run_dist += absf(p.vx)
		var now := int(run_dist / RUN_SPEED)
		if now != was and now % 14 == 7:
			_play("step", randf_range(0.9, 1.15), -6.0)
	else:
		run_dist = 0.0
	if p.state == "slide" and p.t >= SLIDE_LOW.x and p.t <= SLIDE_LOW.y:
		# the scrape along the ground, and dust behind her as she goes
		if low_t % 6 == 0:
			_play("step", 0.55, -10.0)
		if low_t % 3 == 0:
			_dust(Vector2(p.x - p.facing * 4.0, p.y - 1.0), 2, Vector2(-p.facing * 0.8, -0.35), 0.2,
				Color(bone, 0.6), 0.05, 18, p.y - 1.0)
		low_t += 1
	if p.state == "vault" and p.t == VAULT_RISE:
		_play("step", 1.0, -6.0)  # her foot on the top
	if bounce_t >= 0 and (p.on_ground or p.state != "free"):
		bounce_t = -1  # the throw is over: she landed, or did something else in the air
	if slide_jump_t >= 3 or (slide_jump_t >= 0 and (p.on_ground or p.state != "free")):
		slide_jump_t = -1
	if land_t > 0:
		land_t -= 1
	if dash_settle_t < DASH_SETTLE_FRAMES:
		dash_settle_t += 1
	if p.state == "sob" and p.t >= int(Sim.SOB.down) + SOB_LOOK and p.t < int(Sim.SOB.down) + int(Sim.SOB.weep):
		# a breath caught at each shudder of the weeping, barely there (iris0_sobbing's beats)
		var beat := (p.t - int(Sim.SOB.down) - SOB_LOOK) % 120
		if beat == 0 or beat == 14 or beat == 52 or beat == 66:
			_play("dodge", 0.42, -21.0)
	if mate_land > 0:
		mate_land -= 1
	if stage == "gray" and game.sable.state == "v_run":
		mate_steps += 1
		if mate_steps % 14 == 7:
			_play("step", randf_range(0.8, 0.95), -10.0)
	else:
		mate_steps = 0
	if flourish > 0:
		flourish -= 1
		if p.state != "free" or not p.on_ground or absf(p.vx) > 0.3:
			flourish = 0
	eye_trail.push_front(_eye_world())
	if eye_trail.size() > 7:
		eye_trail.resize(7)
	_count_stuck()
	# The red leaves the cloth and goes to her eye. It is drawn out of the cloth like blood, not
	# thrown off it like sparks: each mote starts inside the cloth, sags as it crosses and never
	# rises, and the last of them arrive as the cloth is left gray.
	if absorb >= 0 and absorb <= Sim.ABSORB_FRAMES - RED_TRAVEL and absorb % 2 == 0:
		if game.bearer == null:
			var at := absorb_from + Vector2(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0))
			motes.append({"pos": at, "from": at, "to": true, "life": RED_TRAVEL, "t": 0,
				"color": _stage_color(),
				"sag": randf_range(3.0, 9.0)})
		else:
			var from := _cloth_point()
			motes.append({"pos": from, "from": from, "to": true, "life": RED_TRAVEL, "t": 0, "color": RED,
				"sag": randf_range(3.0, 9.0)})


## Where the red is in the fallen bearer, measured from the bearer's feet in its picture: read
## from the picture itself, so that the red is seen to leave the body and the cloth, and nothing
## else (not the pale spearhead or eye). Empty if the picture cannot be read (_cloth_point() then makes do with a box).
func _cloth_points() -> Array:
	var out := []
	var d: Dictionary = atlas.clips["bearer_die"]
	var img := _texture(d.file).get_image()
	if img == null or img.is_empty():
		return out
	if img.is_compressed():
		img.decompress()
	var frame := int(d.n) - 1
	var left := (frame % int(d.cols)) * int(d.fw)
	var top := (frame / int(d.cols)) * int(d.fh)
	var eye := Vector2(float(d.eye[frame][0]), float(d.eye[frame][1]))
	for y in int(d.fh):
		for x in int(d.fw):
			var px := img.get_pixel(left + x, top + y)
			var at := Vector2(x - float(d.ox), y - float(d.oy))
			# red, and not the bearer's eye
			if px.a > 0.5 and px.r > 0.3 and px.r > px.g * 1.6 and at.distance_to(eye) > 3.0:
				out.append(at)
	return out


## A place inside the cloth for a mote of the red to start from: above her eye, so that on its
## way to her it only ever comes down.
func _cloth_point() -> Vector2:
	var b: Sim.Foe = game.bearer
	var eye := _eye_world()
	var at := Vector2(b.x + b.facing * randf_range(-10.0, 28.0), b.y - randf_range(60.0, 100.0))
	for _try in 8:
		if cloth.is_empty():
			break
		var c: Vector2 = cloth[randi() % cloth.size()]
		at = Vector2(b.x + b.facing * c.x, b.y + c.y)
		if at.y < eye.y - 6.0:
			break
	return at


func _redraw() -> void:
	var jolt := Vector2.ZERO
	if shake > 0 and not paused:
		# (a paused picture holds still: the shake only runs down while the game does)
		var amp := jolt_px if shake < 12 else jolt_px * 2.0
		jolt = Vector2(randi_range(-1, 1), randi_range(-1, 1)) * amp
	eye_cam = Vector2(roundf(cam.x), roundf(cam.y)) + jolt
	var xf := get_viewport().get_final_transform()
	var px := xf.x.x
	shade_look.set_shader_parameter("px", px)
	shade_look.set_shader_parameter("view_origin", xf.origin)
	shade_look.set_shader_parameter("felt", 1.0 if _in_felt() else 0.0)
	var m := flat.material as ShaderMaterial
	m.set_shader_parameter("px", px)
	if ghost.is_empty():
		m.set_shader_parameter("tint", bone)
		m.set_shader_parameter("keep", 1.0)
	else:
		m.set_shader_parameter("tint", RED)
		m.set_shader_parameter("keep", clampf(1.0 - (float(ghost.t) - 8.0) / 16.0, 0.0, 1.0))
	var fm := fading.material as ShaderMaterial
	fm.set_shader_parameter("px", px)
	fm.set_shader_parameter("keep", 1.0 if absorb < 0 else clampf(1.0 - float(absorb) / Sim.ABSORB_FRAMES, 0.0, 1.0))
	for t: Array in [[trail_near, TRAIL_ALPHA.x], [trail_far, TRAIL_ALPHA.y]]:
		var am := (t[0] as Layer).material as ShaderMaterial
		am.set_shader_parameter("tint", bone)
		am.set_shader_parameter("flatten", TRAIL_FLAT)
		am.set_shader_parameter("alpha", t[1])
		am.set_shader_parameter("amount", 1.0 if _sheened() else 0.0)
		am.set_shader_parameter("sheen", _sheen())
	var bm := blood.material as ShaderMaterial
	bm.set_shader_parameter("px", px)
	bm.set_shader_parameter("view_origin", xf.origin)
	bm.set_shader_parameter("cam_x", eye_cam.x)
	bm.set_shader_parameter("from_x", blood_from)
	bm.set_shader_parameter("reach", blood_reach)
	_lay_shadows()
	for l: Layer in [actors, hero]:
		(l.material as ShaderMaterial).set_shader_parameter("amount", 1.0 if _sheened() else 0.0)
		(l.material as ShaderMaterial).set_shader_parameter("sheen", _sheen())
	for l: Layer in [back, blood, actors, tower_foes, fading, trail_far, trail_near, hero, tower_front, flat, front, over]:
		l.queue_redraw()


# ---------------------------------------------------------------- poses

## Which picture of Iris to show: [clip, frame].
func _iris_pose() -> Array:
	var p := game.iris
	var pre := "iris0_"
	if game.stripes > 0:
		pre = "iris1_"
	elif game.has_axe:
		pre = "iris_"
	match p.state:
		"light":
			if _f(p, "aloft", false):
				# the chain begun in the air has its own chops, legs tucked
				return _pick(pre + "air_light%d" % (p.combo + 1), p.t, pre + "light%d" % (p.combo + 1), p.t)
			return [pre + "light%d" % (p.combo + 1), p.t]
		"slide":
			return _pick(pre + "slide", p.t, pre + "dodge_fwd", 12)
		"slide_cut":
			return _pick(pre + "slide_cut", p.t, pre + "light1", p.t)
		"slide_spin":
			return _pick(pre + "slide_spin", p.t, pre + "heavy_link", 36 + p.t)
		"airdash":
			# A dash never turns her, so one away from what she faces is drawn pushed back, never
			# as a forward dash seen from behind.
			var d: Vector2i = _f(p, "dash_dir", Vector2i.ZERO)
			var clip := "dash"
			if d.y < 0:
				clip = "dash_up"
			elif d.y > 0:
				clip = "dash_down"
			elif d.x == -p.facing:
				clip = "dash_back"
			return _pick(pre + clip, p.t, pre + "air", 8)
		"dash_cut":
			return _pick(pre + "dash_cut", p.t, pre + "light2", p.t)
		"dash_spin":
			return _pick(pre + "dash_spin", p.t, pre + "heavy_link", 36 + p.t)
		"vault":
			return _pick(pre + "vault", p.t, pre + "cling", 0)
		"swing":
			return _pick(pre + "swing", p.t, pre + "cling", 0)
		"rising":
			return _pick(pre + "rising", p.t, pre + "light2", p.t)
		"plunge", "plunge_end":
			return _pick(pre + p.state, p.t, pre + "air", 30)
		"plunge_land":
			return _pick(pre + "plunge_land", p.t, pre + "land", p.t)
		"riposte":
			return _pick(pre + "riposte", p.t, pre + "light3", p.t)
		"crush":
			return _pick(pre + "crush", p.t, pre + "heavy_link", 30 + p.t)
		"chop":
			# cold, she reaches over her shoulder for the axe first; linked, it is already moving
			return _pick(pre + ("chop" if p.swap > 0 else "chop_link"), p.t, pre + "heavy", p.t)
		"chop_fall":
			return _pick(pre + "chop_fall", p.t % 4, pre + "heavy_link", 39)
		"chop_land":
			return _pick(pre + "chop_land", p.t, pre + "heavy_link", 39 + p.t)
		"heavy":
			return [pre + ("heavy" if p.swap > 0 else "heavy_link"), p.t]
		"parry":
			return [pre + "parry", p.t]
		"guard":
			return [pre + "parry", int(Sim.PARRY.active) - 3]
		"dodge":
			return [pre + ("dodge_fwd" if p.dodge_dir == p.facing else "dodge_back"), p.t]
		"hurt", "shove":
			return [pre + "hurt", p.t]
		"dead":
			return _hold(pre + "dead", p.t)
		"pickup":
			if p.t < Sim.PICKUP_LIFT:
				return ["iris0_kneel", p.t]
			return ["iris_lift", p.t - Sim.PICKUP_LIFT]
		"sob":
			# on her knees where Sable was taken: down, the shuddering, held still, and slowly up
			var s: Dictionary = Sim.SOB
			var down := int(s.down)
			var held := down + int(s.weep)
			if p.t < SOB_LOOK:
				# the flash has just taken him: on her feet, head snapping round, looking for him
				return ["iris0_search", mini(p.t, int(atlas.clips["iris0_search"].n) - 1)]
			if p.t < SOB_LOOK + down:
				return ["iris0_sob", p.t - SOB_LOOK]
			if p.t < held:
				return ["iris0_sobbing", (p.t - SOB_LOOK - down) % int(atlas.clips["iris0_sobbing"].n)]
			if p.t < held + int(s.still):
				return ["iris0_sob", down - 1]
			return ["iris0_sob", maxi(0, down - 1 - (p.t - held - int(s.still)) * down / int(s.rise))]
		"sit":
			# beside Sable on the bell tower: down, the long quiet, and up again (the sitting down, backward)
			if p.t < Sim.SIT_DOWN:
				return ["iris0_sit", p.t]
			if p.t >= Sim.SIT_FRAMES - Sim.SIT_RISE:
				return ["iris0_sit", maxi(0, Sim.SIT_DOWN - 1 - (p.t - (Sim.SIT_FRAMES - Sim.SIT_RISE)) * Sim.SIT_DOWN / Sim.SIT_RISE)]
			return _loop("iris0_sat")
		"take":
			# down on one knee at the banner, and up again when the red is hers
			var up := Sim.TAKE_KNEEL + Sim.ABSORB_FRAMES
			return _hold(pre + "kneel", p.t if p.t < up else maxi(0, 39 - (p.t - up) * 2))
	if flourish > 0:
		return [pre + "parry_hit", 14 - flourish]
	if p.cling != 0:
		return [pre + "cling", tick % 28]
	if not p.on_ground:
		if bounce_t >= 0 and bounce_t < 12:
			return _pick(pre + "bounce", bounce_t, pre + "air", 0)  # thrown up off what the plunge struck
		if slide_jump_t >= 0 and slide_jump_t < 3:
			# out of the slide she comes up through the slide's own last frames, not flat to upright
			return _pick(pre + "slide", 21 + slide_jump_t, pre + "air", 0)
		# the leap is chosen by how fast she is rising or falling
		if tuck_t >= 0 and atlas.clips.has(pre + "tuck") and tuck_t < int(atlas.clips[pre + "tuck"].n):
			# a second jump: the knees come in and are let go again for the fall
			return [pre + "tuck", mini(tuck_t, int(atlas.clips[pre + "tuck"].n) - 1)]
		var u := clampf((p.vy - Sim.JUMP_VEL) / (Sim.MAX_FALL - Sim.JUMP_VEL), 0.0, 1.0)
		return [pre + "air", int(u * float(int(atlas.clips[pre + "air"].n) - 1))]
	if land_t > 0:
		return [pre + "land", 12 - land_t]
	# a held direction, or real speed: the drift left over from a ground move is not a run
	if p.state == "free" and ((absf(p.vx) > 1.0 and (p.want != 0 or signf(p.vx) == float(p.facing))) or (p.want != 0 and absf(p.vx) > 0.3)):
		return [pre + "run", int(run_dist / RUN_SPEED) % 112]
	return [pre + "idle", tick % 131]


## A clip that stops on its last picture: the frame is clamped here, so anything that reads its
## mark or eye arrays by the frame never reads past the end.
func _hold(clip: String, t: int) -> Array:
	return [clip, clampi(t, 0, int(atlas.clips[clip].n) - 1)]


## The scarf takes a step with her: from where her neck is on the picture she is showing, and how
## she moved this tick. (Her pictures are baked without it; scarf.gd says how it is made.)
func _scarf_step() -> void:
	var p := game.iris
	if p.on_ground or p.cling != 0 or p.state != "free":
		tuck_t = -1
	elif tuck_t >= 0:
		tuck_t += 1
	var pose := _iris_pose()
	var d: Dictionary = atlas.clips[pose[0]]
	if not d.has("neck"):
		return
	var k := clampi(pose[1], 0, int(d.n) - 1)
	var n: Array = d.neck[k]
	var lift := _lift(pose)
	var here := Vector2(p.x, p.y + lift)
	if not scarf.ready:
		scarf_at = here
	var neck := Vector2(p.x + p.facing * float(n[0]), p.y + lift + float(n[1]))
	var aloft: bool = not p.on_ground and p.cling == 0 and p.state == "free"
	scarf.step(neck, here - scarf_at, p.facing, float(d.back[k]), p.y + lift + 0.5, aloft)
	scarf_at = here


## The colors on her scarf: one for every boss she has beaten, in the order she beat them. A color lent for a world is not
## one, nor is the blue before the Keeper falls. As she releases them they leave it, and at the end of a release they come
## back onto it one at a time as the bloom spreads.
func _scarf_colors() -> Array:
	if stage == "final" and game.finale != null and game.finale.mode == "ended" and Epilogue.STRENGTH.has(game.finale.ending):
		return Epilogue.in_order(taken.keys(), game.finale.released).slice(0, 1 + (game.finale.t + end_t) / 8)
	return Epilogue.in_order(taken.keys(), game.owned.keys().filter(func(k: String) -> bool:
		return game.owned[k] and not game.lent.has(k) and not (k == "blue" and stage == "blue" and not game.drained)))


## Her scarf, behind her. flat: one color for all of it (the white of a blow).
func _paint_scarf(c: CanvasItem, pose: Array, flat_color := Color(0, 0, 0, 0)) -> void:
	var p := game.iris
	var d: Dictionary = atlas.clips[pose[0]]
	if not d.has("neck") or not scarf.ready:
		return
	var k := clampi(pose[1], 0, int(d.n) - 1)
	var n: Array = d.neck[k]
	var neck := _spin() * (_screen(p.x, p.y + _lift(pose)) + Vector2(p.facing * float(n[0]), float(n[1])))   # it stays at her neck as she turns over
	var alpha := 1.0
	if p.state == "dead":
		alpha = clampf((float(d.n) - 4.0 - k) / 26.0, 0.0, 1.0)
	var made := scarf.ribbon(neck - scarf.pts[0], _scarf_colors(), alpha, flat_color)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), made.indices, made.points, made.colors, made.uvs,
		PackedInt32Array(), PackedFloat32Array(), _texture("felt_scarf.webp").get_rid())


func _loop(clip: String, offset := 0) -> Array:
	return [clip, (tick + offset) % int(atlas.clips[clip].n)]


func _foe_pose(f: Sim.Foe) -> Array:
	if BlueExtras.is_sea(f.kind) or f.kind == "chromarch":
		return []      # the sea things are drawn by blue_extras.gd
	# while a parry's hit-stop lasts, the one she parried stays as it was when the shield met it
	if kept.has(f):
		return kept[f]
	if f.state == "gone":
		return []
	if f.kind == "sable" and (f.state.begins_with("v_") or f.state.begins_with("intro_")):
		return _mate_pose(f)
	var sheet := FoeArt.sheet_of(f.kind, stage)
	if sheet != "":
		return [sheet, FoeArt.frame_of(atlas.clips[sheet], f, tick, stage)]
	match f.kind:
		"beast":
			var k := "beastr_" if game.has_red or stage == "red" else "beast_"
			match f.state:
				"tell", "skid", "toss_tell", "toss", "toss_recover", "stagger", "hit":
					return [k + f.state, f.t]
				"charge":
					return [k + "charge", f.t % 20]
				"dead":
					return _hold(k + "die", f.t)
			return _loop(k + "walk") if f.moving else _loop(k + "rest", int(f.home))
		"thrower":
			match f.state:
				"wind", "loose", "settle", "stagger":
					return ["thrower_" + f.state, f.t]
				"dead":
					return _hold("thrower_wreck", f.t)
			return _loop("thrower_idle", int(f.home))
		"bearer":
			match f.state:
				"thrust_windup", "thrust", "thrust_recover", "sweep_windup", "sweep", "sweep_recover", "again", "stagger", "plant":
					return ["bearer_" + f.state, f.t]
				"dead":
					# once the red has begun to leave, the gray bearer lies under the red one that is
					# thinning away (_paint_fading): body and cloth alike
					return _hold("bearerg_die" if (absorb >= 0 or game.has_red) else "bearer_die", f.t)
			return _loop("bearer_walk") if f.moving else _loop("bearer_rest")
	var k := f.kind + "_"
	if f.kind == "keeper" and f.hp * 2 <= int(f.spec.hp) and atlas.clips.has("keeperc_rest"):
		# half down, its bell is split from the rim to the crown: the same pictures with that bell.
		# (By its health, not by _cracked(): it falls with the split bell too.)
		k = "keeperc_"
	match f.state:
		"windup", "again", "strike", "recover", "stagger":
			var clip := k + f.state
			if not atlas.clips.has(clip):
				clip = k + "windup"  # a husk's second swing is wound up like its first
			return [clip, f.t]
		"guard":
			return [k + "guard", f.t]
		"launched":
			# a husk thrown up, tumbling until it lands
			return _pick(k + "launched", tick % 16, k + "stagger", 8)
		"downed":
			if atlas.clips.has(k + "downed"):
				return [k + "downed", f.t]
			return [k + "die", mini(f.t, 20)] if f.t < 28 else _loop(k + "rest", int(f.home))
		"hit":
			# a flinch is the start of its reeling, for as long as the flinch lasts
			return [k + "stagger", mini(f.t, int(f.spec.hit_stun) - 1)]
		"dead":
			return [k + "die", f.t] if f.t < int(f.spec.die) else []
	if f.moving:
		return _loop(k + "walk")
	return _loop(k + "rest", int(f.home))


## Sable in the village, before the yard: running the roofs, sitting on the tower, fighting the
## field husks beside her; and stopping her at the yard before the training. His axe is on his
## back unless he has drawn it.
func _mate_pose(f: Sim.Foe) -> Array:
	var armed: bool = game.mate.armed
	match f.state:
		"v_draw", "intro_draw":
			return ["sable_draw", f.t]
		"v_sling", "intro_sling":
			return ["sable_draw", maxi(0, Sim.MATE_DRAW - 1 - f.t)]
		"intro_block":
			return ["sable_block", f.t]
		"intro_back":
			# a step back from her: his walk, played backward
			return ["sable_vwalk", posmod(-f.t * 2, int(atlas.clips["sable_vwalk"].n))]
		"intro_come":
			return _loop("sable_vrun") if f.moving else _loop("sable_vrest", int(f.home))
		"intro_wait":
			return _loop("sable_vrest", int(f.home))
		"v_sit":
			return ["sable_sit", f.t] if f.t < Sim.SIT_DOWN else _loop("sable_sat")
		"v_rise":
			return ["sable_sit", maxi(0, Sim.SIT_DOWN - 1 - f.t * Sim.SIT_DOWN / Sim.SIT_RISE)]
		"v_guard":
			return ["sable_guard", f.t]
		"v_windup", "v_strike", "v_recover":
			return ["sable_ally_" + f.state.substr(2), f.t]
		"v_cling":
			return _loop("sable_cling")
		"v_air":
			var u := clampf((game.mate.vy - Sim.JUMP_VEL) / (Sim.MAX_FALL - Sim.JUMP_VEL), 0.0, 1.0)
			return ["sable_air", int(u * 30.0)]
	if mate_land > 0 and f.state != "v_run":
		return ["sable_land", 12 - mate_land]
	if f.state == "v_run":
		return ["sable_run" if armed else "sable_vrun", mate_steps % 112]
	return _loop("sable_rest" if armed else "sable_vrest", int(f.home))


## Where the head of a foe's weapon is right now, from the mark baked with its picture.
func _mark_world(f: Sim.Foe, fallback: Vector2) -> Vector2:
	if f == null:
		return fallback
	# two cues the rules put off the weapon: the halo in the Vigil Keeper's hand, and a dropper's rope
	if f.state == "halo_windup" or f.state == "drop_tell":
		return fallback
	var pose := _foe_pose(f)
	if pose.is_empty():
		return fallback
	var d: Dictionary = atlas.clips[pose[0]]
	if not d.has("mark"):
		return fallback
	var m: Array = d.mark[clampi(pose[1], 0, int(d.n) - 1)]
	return Vector2(f.x + f.facing * float(m[0]), f.y + float(m[1]))


## The bell keeper past half: its bell is cracked through, and comes down twice.
func _cracked() -> bool:
	var k: Sim.Foe = game.keeper
	return stage == "gray" and k != null and k.state != "dead" and k.state != "gone" and k.hp * 2 <= int(k.spec.hp)


## How far up (negative) or down a pose of hers is drawn from where she stands: the hop lifts her
## off the ground. While the vault raises her to the top, its hand-plant is baked with her hand on
## the corner of a 12 px rise; for other rises it is moved the last few pixels so the hand meets the
## corner, never more than VAULT_NUDGE, so a vault from nearly level never pulls her down.
func _lift(pose: Array) -> float:
	var c: Dictionary = atlas.clips[pose[0]]
	var frame := clampi(pose[1], 0, int(c.n) - 1)
	var y := 0.0
	if c.has("lift"):
		y = float(c.lift[frame])
	var p := game.iris
	if p.state == "vault" and p.t < VAULT_RISE and String(pose[0]).ends_with("vault") and c.has("mark"):
		y += clampf(vault_top - p.y - float(c.mark[frame][1]), -VAULT_NUDGE, VAULT_NUDGE)
	return y


## Where the mark baked with her picture is (a blade's tip, an axe's head), or `fallback`.
func _iris_mark(fallback: Vector2) -> Vector2:
	var p := game.iris
	var pose := _iris_pose()
	var c: Dictionary = atlas.clips[pose[0]]
	if not c.has("mark"):
		return fallback
	var m: Array = c.mark[clampi(pose[1], 0, int(c.n) - 1)]
	return Vector2(p.x + p.facing * float(m[0]), p.y + float(m[1]) + _lift(pose))


func _eye_world() -> Vector2:
	return _eye_screen(game.iris.facing) - _screen(0.0, 0.0)


## Her eye on the screen, on the picture of her that is drawn and turned over with it.
func _eye_screen(facing: int) -> Vector2:
	var p := game.iris
	var pose := _turned_pose()
	var c: Dictionary = atlas.clips[pose[0]]
	var e: Array = c.eye[clampi(pose[1], 0, int(c.n) - 1)]
	return _spin() * (_screen(p.x, p.y + _lift(pose)) + Vector2(facing * float(e[0]), float(e[1])))


## Her pose as it is drawn: in a roll, the curled picture that is turned over in place of the slide.
func _turned_pose() -> Array:
	if game.iris.state == "slide" and _spin() != Transform2D.IDENTITY:
		var pre := "iris0_" if game.stripes == 0 and not game.has_axe else ("iris1_" if game.stripes > 0 else "iris_")
		return [pre + "tuck", 8]
	return _iris_pose()


## The color this stage's world holds, as its drops and her eye show it when it is taken.
func _stage_color() -> Color:
	return {"red": RED, "yellow": GOLD, "blue": BLUE, "green": GREEN_DROP, "orange": ORANGE_SPARK, "purple": PURPLE_DROP,
		"purple_room": PURPLE_DROP}.get(stage, Colors.rgb(stage))


## Her eye is the stance readout: gray, black with the axe out, white behind the shield, and the
## color she wears once she has one.
func _eye_color() -> Color:
	var p := game.iris
	if p.state == "parry" or flourish > 0:
		return Color.WHITE
	if p.state in AXE_STATES or (p.state == "pickup" and p.t >= Sim.PICKUP_LIFT and p.t < Sim.PICKUP_STOWED):
		return Color.BLACK
	if p.stance == "red":
		return RED
	if p.stance != "":
		return Colors.rgb(p.stance)
	if p.state == "take" and eye_red:
		return _stage_color()  # the first of the color has crossed to her
	return GRAY_EYE


# ---------------------------------------------------------------- light

## Which side the light comes from at a spot: the moon or the sun, unless a lit lantern is nearer.
func _light_side(x: float, y: float) -> int:
	var side := int(level.get("light", 1))
	var nearest := 44.0
	for i in game.lit + 1:
		var lx := float(game.lanterns[i]) + 5.0
		var d := absf(lx - x)
		if d < nearest and absf(float(game.lantern_y[i]) - 27.0 - (y - 22.0)) < 50.0 and d > 3.0:
			nearest = d
			side = 1 if lx > x else -1
	return side


# ---------------------------------------------------------------- drawing

func _texture(file: String) -> Texture2D:
	if not tex.has(file):
		var t: Texture2D = load("res://art/" + file)
		if file.begins_with("felt_"):
			# felt and card are finer than the game's pixels, and smooth: only the older pictures are shown pixel by pixel
			var soft := CanvasTexture.new()
			soft.diffuse_texture = t
			soft.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			soft.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED if file == "felt_scarf.webp" else CanvasItem.TEXTURE_REPEAT_DISABLED
			t = soft
		tex[file] = t
	return tex[file]


## Whether this world has been redrawn in felt and card. (The others are still in pixels.)
func _in_felt() -> bool:
	return art.has("sky") and String(art.sky.file).begins_with("felt_") and not _plain_stage() and stage != "final"


func _screen(x: float, y: float) -> Vector2:
	return Vector2(roundf(x - eye_cam.x), roundf(y - eye_cam.y))


## One frame of a clip, its feet at `at`. Every figure has two sheets, lit from in front and lit
## from behind, so the light stays on the side it really comes from whichever way it faces.
func _sprite(c: CanvasItem, clip: String, frame: int, at: Vector2, facing: int, lit_from := 0, mod := Color.WHITE) -> void:
	var d: Dictionary = atlas.clips[clip]
	if d.has("rects"):
		_felt(c, d, clampi(frame, 0, int(d.n) - 1), at, facing, mod)
		return
	var fw := float(d.fw)
	var fh := float(d.fh)
	var cols := int(d.cols)
	frame = clampi(frame, 0, int(d.n) - 1)
	var src := Rect2((frame % cols) * fw, (frame / cols) * fh, fw, fh)
	var y := roundf(at.y) - float(d.oy)
	if lit_from == 0:
		lit_from = int(level.get("light", 1))
	var file: String = d.file if facing == lit_from else clip + "_L.png"
	if facing >= 0:
		c.draw_texture_rect_region(_texture(file), Rect2(roundf(at.x) - float(d.ox), y, fw, fh), src, mod)
	else:
		# a negative width flips the picture in place
		c.draw_texture_rect_region(_texture(file), Rect2(roundf(at.x) - (fw - float(d.ox)), y, -fw, fh), src, mod)


## A frame of a clip made of felt (docs/studio/figures/game.py). Its sheet holds `px` pixels to one of the game's and only
## the drawings that differ: `map` says which of them this tick shows, and `rects` where each lies on the sheet and how
## far from the feet it goes. It is lit from overhead, so one sheet serves both ways of facing.
func _felt(c: CanvasItem, d: Dictionary, frame: int, at: Vector2, facing: int, mod: Color) -> void:
	var r: Array = d.rects[int(d.map[frame])]
	var px := float(d.px)
	var w := float(r[2]) / px
	var x := roundf(at.x) + (float(r[4]) / px if facing >= 0 else -float(r[4]) / px - w)
	if d.has("fade"):
		mod.a *= float(d.fade[frame])
	# a negative width flips the picture in place
	c.draw_texture_rect_region(_texture(d.file), Rect2(x, roundf(at.y) + float(r[5]) / px, w if facing >= 0 else -w, float(r[3]) / px),
		Rect2(r[0], r[1], r[2], r[3]), mod)


## A backdrop layer that repeats sideways, as far as the stage runs.
func _tiled(c: CanvasItem, file: String, w: int, slide: float, y: float, tint: Color) -> void:
	var x0 := -fposmod(roundf(eye_cam.x * slide), float(w))
	var n := 0
	while x0 + float(n * w) < VIEW.x:
		c.draw_texture(_texture(file), Vector2(x0 + float(n * w), y), tint)
		n += 1


func _layer_at(c: CanvasItem, d: Dictionary, tint := Color.WHITE) -> void:
	var slide := float(d.slide)
	_strip(c, d, Vector2(-roundf(eye_cam.x * slide), -roundf(eye_cam.y * slide)), tint)


## A long picture at `at`: whole, or (past 4096 px, see bake-lib.js writeStrip) the pieces of it that are on screen.
func _strip(c: CanvasItem, d: Dictionary, at: Vector2, tint := Color.WHITE) -> void:
	if d.has("px"):
		# felt and card (docs/studio/figures/village.py): each piece is trimmed to what is on it, and placed in the game's pixels
		for t: Array in d.tiles:
			var r := Rect2(at.x + float(t[1]), at.y + float(t[2]), float(t[3]), float(t[4]))
			if r.position.x < VIEW.x + 8.0 and r.end.x > -8.0 and r.position.y < VIEW.y + 8.0 and r.end.y > -8.0:
				c.draw_texture_rect(_texture(t[0]), r, false, tint)
		return
	if not d.has("tiles"):
		c.draw_texture(_texture(d.file), at, tint)
		return
	var w := float(d.tile)
	for i in (d.tiles as Array).size():
		var x := at.x + w * i
		if x < VIEW.x + 8.0 and x + w > -8.0:
			c.draw_texture(_texture(d.tiles[i]), Vector2(x, at.y), tint)


## Moving light on the walls: slow pale flecks that drift and wink, drawn as dither (single pixels), not as glow.
func _paint_blue_caustics(c: CanvasItem) -> void:
	for i in 70:
		var px := fposmod(float(i) * 61.0 + float(tick) * (0.12 + float(i % 5) * 0.03) - eye_cam.x * 0.5, VIEW.x + 40.0) - 20.0
		var py := 14.0 + fposmod(float(i) * 37.0 + sin(float(tick) / 40.0 + float(i)) * 9.0, 128.0)
		if (tick / 9 + i) % 4 != 0:
			c.draw_rect(Rect2(roundf(px), roundf(py), 2, 1), Color(0.6, 0.8, 1.0, 0.16))
			c.draw_rect(Rect2(roundf(px) + 1, roundf(py) + 1, 1, 1), Color(0.8, 0.92, 1.0, 0.12))


## The blue world: its stone, water and ice, then the cathedral's later pieces, all from the pictures in blue_extras.gd.
func _paint_blue_stage(c: CanvasItem) -> void:
	BlueExtras.paint_stage(self, c)
	BlueExtras.paint_story(self, c)


## The Hospice's veins, drawn plainly until the art is baked: a pipe for each (dim where nothing runs, bright
## where the flow has got to), a stitched seam for a sluice, a knot for a valve, a bar across a throat that
## holds a slab, a shut gate a wall.
## The leaning mixed colors' stages have no baked pictures yet: a stage and its debug room are
## drawn plain, from the level file, in their own color (placeholders until each is painted).
func _plain_stage() -> bool:
	return stage == "tertiary_room" or Tertiary.OWNERS.has(stage)


func _paint_back_plain(c: CanvasItem) -> void:
	var col := Colors.rgb(stage) if Tertiary.OWNERS.has(stage) else Colors.rgb("magenta")
	if WorldArt.has_art(stage, atlas):
		WorldArt.paint_back(self, c)
		WorldArt.paint_level(self, c)
	else:
		_paint_plain_ground(c, col)
	for i in game.lit + 1:
		var at := _screen(float(game.lanterns[i]) + 5.0, float(game.lantern_y[i]))
		PropsArt.lantern(c, at, col, tick)
	if game.exit_x > 0.0:
		var e := _screen(game.exit_x, game.ground)
		PropsArt.door(self, c, e, col, 0.4)
	_paint_tertiary(c)
	_paint_survivors_here(c)


## The flat placeholder ground, for a stage without baked pictures (the debug room).
func _paint_plain_ground(c: CanvasItem, col: Color) -> void:
	var ground_y := _screen(0.0, game.ground).y
	var bands := 10
	for i in bands:
		var f := float(i) / float(bands - 1)
		c.draw_rect(Rect2(0, float(i) * VIEW.y / float(bands), VIEW.x, VIEW.y / float(bands) + 1.0),
			col.darkened(0.93 - 0.2 * f))
	# hills, slow behind
	for layer in 2:
		var slide := 0.15 + 0.15 * float(layer)
		var base := ground_y - 6.0 - float(layer) * 14.0
		for x in range(0, int(VIEW.x), 2):
			var wx := float(x) + eye_cam.x * slide
			var h := 22.0 + 14.0 * sin(wx / (40.0 + 25.0 * layer)) + 8.0 * sin(wx / (13.0 + 7.0 * layer) + float(layer))
			c.draw_rect(Rect2(x, base - h, 2, h + 6.0), col.darkened(0.82 - 0.1 * float(layer)))
	# the ground, with a gap where there is a pit
	var floor_col := col.darkened(0.78)
	c.draw_rect(Rect2(0, ground_y, VIEW.x, VIEW.y - ground_y), floor_col)
	c.draw_rect(Rect2(0, ground_y, VIEW.x, 1), col.darkened(0.35))
	for pit: Array in game.pits:
		var a := _screen(float(pit[0]), 0.0).x
		var b := _screen(float(pit[1]), 0.0).x
		c.draw_rect(Rect2(a, ground_y, b - a, VIEW.y - ground_y), col.darkened(0.97))
	for b: Dictionary in game.blocks:
		if b.open and b.kind != "wall":
			continue
		var r: Rect2 = b.rect
		var o := _screen(r.position.x, r.position.y)
		if o.x > VIEW.x or o.x + r.size.x < 0.0:
			continue
		if b.kind == "rust" or b.kind == "curtain" or b.kind == "comb":
			continue   # drawn by _paint_tertiary
		c.draw_rect(Rect2(o, r.size), col.darkened(0.62))
		c.draw_rect(Rect2(o.x, o.y, r.size.x, 1), col.darkened(0.3))
	var plats: Array = game.base_platforms if not game.base_platforms.is_empty() else game.platforms
	for pl: Rect2 in plats:
		var o := _screen(pl.position.x, pl.position.y)
		c.draw_rect(Rect2(o.x, o.y, pl.size.x, 4), col.darkened(0.25))


## What the leaning mixed colors work on (tertiary.gd), as placeholders until each world has its own
## pictures: a lime spring, a teal barge and its ring, indigo's stars, a vermilion rust wall and a
## magenta curtain.
func _paint_tertiary(c: CanvasItem) -> void:
	MovingArt.paint_tertiary(self, c)


func _paint_veins(c: CanvasItem) -> void:
	var vs = game.veins
	var casing := Color(0.07, 0.03, 0.12)
	for id: String in vs.veins:
		var v: Dictionary = vs.veins[id]
		var col := RED if v.color == "red" else BLUE
		var pts: Array = v.pts
		# the pipe: an iron casing, a tint of what it carries, a lit top edge
		for i in range(1, pts.size()):
			var a := _screen((pts[i - 1] as Vector2).x, (pts[i - 1] as Vector2).y)
			var z := _screen((pts[i] as Vector2).x, (pts[i] as Vector2).y)
			c.draw_line(a, z, casing, 6.0)
			c.draw_line(a, z, Color(col, 0.22), 3.0)
			var up := Vector2(0, -3) if absf(z.x - a.x) >= absf(z.y - a.y) else Vector2(-3, 0)
			c.draw_line(a + up, z + up, Color(0.5, 0.38, 0.68, 0.7), 1.0)
		# a flange at each joint and every 40 px between
		var d := 0.0
		while d <= float(v.len):
			var at: Vector2 = vs.point_at(id, d)
			var o := _screen(at.x, at.y)
			if o.x > -6.0 and o.x < VIEW.x + 6.0:
				c.draw_rect(Rect2(o.x - 1, o.y - 4, 3, 8), casing)
				c.draw_rect(Rect2(o.x, o.y - 4, 1, 1), Color(0.6, 0.48, 0.8))
			d += 40.0
	for src: String in vs.flows:
		var fl: Dictionary = vs.flows[src]
		var done := 0.0
		for id: String in fl.route:
			var v: Dictionary = vs.veins[id]
			var col := RED if v.color == "red" else BLUE
			var upto := minf(float(fl.front) - done, float(v.len))
			if upto > 0.0:
				var d := 0.0
				while d < upto:
					var a: Vector2 = vs.point_at(id, d)
					var b: Vector2 = vs.point_at(id, minf(d + 4.0, upto))
					c.draw_line(_screen(a.x, a.y), _screen(b.x, b.y), col, 2.0)
					if posmod(int(d / 4.0) - tick / 4, 6) == 0:
						c.draw_line(_screen(a.x, a.y), _screen(b.x, b.y), col.lightened(0.55), 1.0)
					d += 4.0
			done += float(v.len)
	for s: Dictionary in vs.sluices:
		var o := _screen(float(s.x), float(s.y))
		if s.open:
			c.draw_rect(Rect2(o.x - 4, o.y - 5, 8, 10), Color(RED, 0.25), false, 1.0)
		else:
			c.draw_rect(Rect2(o.x - 4, o.y - 5, 8, 10), Color(0.36, 0.08, 0.1))
			for k in 3:
				c.draw_rect(Rect2(o.x - 3, o.y - 4 + k * 4, 6, 1), RED)
	for v: Dictionary in vs.valves:
		var o := _screen(float(v.x), float(v.y))
		c.draw_rect(Rect2(o.x - 3, o.y - 3, 6, 6), RED)
		c.draw_rect(Rect2(o.x - 1, o.y - 1 + (-5 if v.branch == "a" else 5), 2, 2), Color.WHITE)
	for t: Dictionary in vs.throats:
		var o := _screen(float(t.x), float(t.y))
		c.draw_rect(Rect2(o.x - 1, o.y - 8, 2, 8), Color(BLUE, 0.9 if t.plugged else 0.4))
	for b: Dictionary in vs.basins:
		_paint_basin(c, b)
	for v: Dictionary in vs.vessels:
		var o := _screen(float(v.x), float(v.y))
		var share := float(v.fill) / float(v.need)
		c.draw_rect(Rect2(o.x - 6, o.y - 8, 12, 12), Color(0.1, 0.05, 0.16))
		c.draw_rect(Rect2(o.x - 5, o.y + 3 - 10.0 * share, 10, 10.0 * share), Color(0.62, 0.3, 0.9))
		c.draw_rect(Rect2(o.x - 6, o.y - 8, 12, 12), Color(0.62, 0.3, 0.9), false, 1.0)
	for gl: Dictionary in game.glass:
		if not gl.open:
			var r: Rect2 = game.blocks[int(gl.block)].rect
			c.draw_rect(Rect2(_screen(r.position.x, r.position.y), r.size), Color(0.75, 0.9, 1.0, 0.7))
			c.draw_rect(Rect2(_screen(r.position.x, r.position.y), Vector2(r.size.x, 1)), Color(1, 1, 1, 0.9))
	# a seam is drawn only once purple has been taken: before that a wall is just a wall
	if game.owns("purple"):
		for z: Dictionary in game.seams:
			if z.open:
				continue
			var r: Rect2 = game.blocks[int(z.block)].rect
			c.draw_rect(Rect2(_screen(r.position.x, r.position.y), r.size), Color(0.2, 0.1, 0.32))
			c.draw_rect(Rect2(_screen(r.position.x + 11.0, r.position.y), Vector2(2, r.size.y)), Color(0.7, 0.45, 1.0))
	for g: Dictionary in vs.gates:
		if int(g.solid) >= 0 and not g.open:
			var r: Rect2 = game.blocks[int(g.solid)].rect
			# a barred iron gate, riveted to a rail at its head and foot
			var o := _screen(r.position.x, r.position.y)
			c.draw_rect(Rect2(o, r.size), Color(0.1, 0.05, 0.17, 0.9))
			var bx := 1.0
			while bx < r.size.x - 1.0:
				c.draw_rect(Rect2(o.x + bx, o.y, 2, r.size.y), Color(0.34, 0.22, 0.52))
				c.draw_rect(Rect2(o.x + bx, o.y, 1, r.size.y), Color(0.58, 0.45, 0.78))
				bx += 4.0
			var by := 0.0
			while by < r.size.y:
				c.draw_rect(Rect2(o.x - 1, o.y + by, r.size.x + 2.0, 3), Color(0.22, 0.13, 0.36))
				c.draw_rect(Rect2(o.x + 1, o.y + by + 1.0, 1, 1), Color(0.85, 0.75, 1.0))
				c.draw_rect(Rect2(o.x + r.size.x - 2.0, o.y + by + 1.0, 1, 1), Color(0.85, 0.75, 1.0))
				by += minf(28.0, maxf(3.0, r.size.y - 3.0 - by)) if by < r.size.y - 3.0 else 3.0
	for sl: Dictionary in vs.slabs:
		var w := float(Sim.ICE.w)
		var o := _screen(float(sl.x) - w * 0.5, float(sl.y))
		var left := int(Sim.ICE.life) - int(sl.t)
		var a := 1.0 if left > int(Sim.ICE.crack) else 0.5 + 0.5 * float(left) / float(Sim.ICE.crack)
		c.draw_rect(Rect2(o.x, o.y, w, 4), Color(0.75, 0.9, 1.0, 0.85 * a))
		c.draw_rect(Rect2(o.x, o.y, w, 1), Color(1, 1, 1, a))
	_paint_matron_room(c)


## The Hearthwarden's hall: its great hearth at the far end (banked and dull once the Warden is down and she
## has taken the orange, a roaring bed of coals while it lives), the draught cord that feeds it (a dry wick at the height
## of her shield, with a gap where a slash has cut it), and the door of heat that shuts behind her while the fight lasts.
func _paint_hearth_hall(c: CanvasItem) -> void:
	if game.arena.is_empty():
		return
	var fy: float = game.ground
	var lv := Sim.level("orange")
	var hx := float(lv.get("hearth", game.arena[1] - 60.0))
	var out: bool = game.warden_taken
	PropsArt.hearth(self, c, _screen(hx, fy), out)
	if game.flame != null and game.flame.edges.has("hw_feed"):
		var ed = game.flame.edges["hw_feed"]
		var gaps: Array = ed.gaps
		var marks := [0]
		for g: Array in gaps:
			marks.append(int(g[0]))
			marks.append(int(g[1]))
		marks.append(int(ed.len))
		for i in range(0, marks.size(), 2):
			if marks[i + 1] > marks[i]:
				var a: Vector2 = ed.pos_at(int(marks[i]))
				var b: Vector2 = ed.pos_at(int(marks[i + 1]))
				c.draw_line(_screen(a.x, a.y), _screen(b.x, b.y), Color(0.75, 0.5, 0.25, 0.9), 1.0)
	if game.locked.x >= 0.0:
		PropsArt.heat_wall(self, c, _screen(float(game.arena[0]) - 6.0, fy - 120.0))


## The Long Ward: a trough of red light and a trough of blue at the ends of her arena, the linen
## columns that fall in the second and third phase (a pale line shows where, then a column drops), and the dark that
## comes when the third phase starts.
func _paint_matron_room(c: CanvasItem) -> void:
	if game.arena.is_empty():
		return
	var floor_y := game.ground
	var drained: bool = game.ending_t >= Sim.ENDING_DRAIN
	for side in 2:
		PropsArt.trough(self, c, _screen(float(game.arena[side]), floor_y), RED if side == 0 else BLUE, drained)
	_paint_hospice_story(c)
	for h: Dictionary in game.hazards:
		var t := int(h.t)
		var o := _screen(float(h.x) - Sim.LINEN_HALF, floor_y - 200.0)
		var w := Sim.LINEN_HALF * 2.0
		if t < Sim.LINEN_DROP:
			c.draw_rect(Rect2(o.x, o.y + 200.0 - 2.0, w, 2), Color(0.95, 0.92, 0.85, 0.3 + 0.5 * float(t) / float(Sim.LINEN_DROP)))
		else:
			PropsArt.linen(c, o, w, 200.0)
	if game.dark and not game.matron_done:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.0, 0.06, 0.45))


## The Hospice's story pieces: the Matron's bed and the bar of pale light that falls on it when the skylight opens,
## the orderlies (the Orderly room, the Cot, the Ledger, and one at the door of the Long Ward who sets the lamp down),
## the doors between the wings, the dock and the ledger's shelves.
func _paint_hospice_story(c: CanvasItem) -> void:
	var fy: float = game.ground
	if game.bed_x > 0.0:
		PropsArt.bed(c, _screen(game.bed_x, fy))
		if game.ending_t >= Sim.ENDING_SKY:
			var a := clampf(float(game.ending_t - Sim.ENDING_SKY) / 90.0, 0.0, 1.0)
			var l := _screen(game.bed_x - 18.0, fy - 200.0)
			c.draw_rect(Rect2(l.x, l.y, 36, 186), Color(0.93, 0.88, 0.98, 0.16 * a))
	var orderlies: Array = [1960.0, 11700.0, 12880.0]
	if game.matron_done:
		orderlies.append(float(game.arena[0]) + 20.0)
	for ox: float in orderlies:
		var lamp_off: bool = ox == float(game.arena[0]) + 20.0 and game.ending_t > 330
		PropsArt.orderly(self, c, _screen(ox, fy), not lamp_off)
	if game.owns("purple"):
		for w: Dictionary in game.warps:
			if String(w.needs) == "" or game._warp_ok(String(w.needs)):
				PropsArt.door(self, c, _screen(float(w.at), float(w.y)), PURPLE_DROP, 0.4)
	if game.dock_x > 0.0:
		PropsArt.dock(c, _screen(game.dock_x, fy))
	if game.ledger_x > 0.0:
		PropsArt.shelves(c, _screen(game.ledger_x + 40.0, fy))


## A basin as a bowl: red and blue meet in it, the stir is a swirl of the two, and when it sets it is dusk-glass.
## (Placeholder.) The ledges it leaves are drawn here too, since they are not a stage ledge until it sets.
func _paint_basin(c: CanvasItem, b: Dictionary) -> void:
	var o := _screen(float(b.x), float(b.y))
	var violet := Color(0.55, 0.3, 0.85)
	c.draw_rect(Rect2(o.x - 8, o.y - 4, 16, 10), Color(0.1, 0.05, 0.16))
	if b.hard:
		c.draw_rect(Rect2(o.x - 7, o.y - 3, 14, 8), Color(violet, 0.9))
		for r: Rect2 in b.rects:
			c.draw_rect(Rect2(_screen(r.position.x, r.position.y), Vector2(r.size.x, 3.0)), Color(violet, 0.85))
			c.draw_rect(Rect2(_screen(r.position.x, r.position.y), Vector2(r.size.x, 1.0)), Color(0.85, 0.7, 1.0))
	else:
		var share := float(b.count) / float(b.stir)
		c.draw_rect(Rect2(o.x - 7, o.y - 3, 7, 8), Color(RED, 0.25 + 0.5 * share))
		c.draw_rect(Rect2(o.x, o.y - 3, 7, 8), Color(BLUE, 0.25 + 0.5 * share))
		if share > 0.0:
			c.draw_rect(Rect2(o.x - 7.0 * share, o.y - 3, 14.0 * share, 8), Color(violet, share))
	c.draw_rect(Rect2(o.x - 8, o.y - 4, 16, 10), violet, false, 1.0)


## The light that lies on her: red in the Red Kingdom, blue in the blue world.
func _sheen() -> Color:
	if stage == "yellow":
		return YELLOW_SHEEN
	return Color(0.24, 0.55, 1.0) if stage == "blue" else Color(0.93, 0.27, 0.23)


## Whether the view shader lays the world's light on her: the three colored worlds, not Gray Hollow.
func _sheened() -> bool:
	return SHEEN_ON and (stage == "red" or stage == "blue" or stage == "yellow")


func _paint_back(c: CanvasItem) -> void:
	if stage == "final":
		# the last hall is all its own: no village behind it (finale_art.gd)
		FinaleArt.paint_hall(self, c, game)
		RavenPaint.paint(self, c, game, bloom)
		_paint_lanterns(c)
		return
	if _plain_stage():
		_paint_back_plain(c)
		return
	if stage == "yellow":
		_paint_back_yellow(c)
	elif WorldArt.has_art(stage, atlas):
		WorldArt.paint_back(self, c)   # the green and orange worlds' own pictures
	else:
		var sky: Dictionary = art.sky
		var tint := BLUE_MOD if world == "blue" else Color.WHITE
		if world == "blue" and art.has("mid") and String(art.mid.file).begins_with("blue_"):
			# the cathedral's own baked backdrop (bake-blue-stage.js): sky, far arcade and nave, the whole length of the level
			c.draw_texture(_texture(art.sky.file), Vector2(-roundf(eye_cam.x * float(art.sky.slide)), -float(art.sky.rise) - roundf(eye_cam.y * 0.1)))
			_layer_at(c, art.far)
			_layer_at(c, art.mid)
			_paint_blue_caustics(c)
		elif world == "blue":
			# the cathedral is three times as long as the pictures were painted for: until its own are baked they repeat
			var sy := -float(sky.rise) - roundf(eye_cam.y * 0.1)
			_tiled(c, sky.file, int(sky.w), float(sky.slide), sy, tint)
			_tiled(c, art.far.file, int(art.far.w), float(art.far.slide), -roundf(eye_cam.y * float(art.far.slide)), tint * Color(0.7, 0.7, 0.8))
			_tiled(c, art.mid.file, int(art.mid.w), float(art.mid.slide), -roundf(eye_cam.y * float(art.mid.slide)), tint * Color(0.8, 0.8, 0.9))
		else:
			_strip(c, sky,
				Vector2(-roundf(eye_cam.x * float(sky.slide)), -float(sky.rise) - (0.0 if stage == "yellow" else roundf(eye_cam.y * 0.1))), tint)
			_paint_far_council(c, true)
			var felt := _in_felt()   # its distance is already in the pictures
			_layer_at(c, art.far, tint if felt else tint * Color(0.7, 0.7, 0.8))
			_paint_far_banner(c)
			_paint_far_council(c, false)
			_layer_at(c, art.mid, tint if felt else tint * Color(0.8, 0.8, 0.9))
		if world == "blue":
			_paint_blue_stage(c)
			for i in game.lanterns.size():
				# a post for each lantern; the ones she has lit burn
				var at := _screen(float(game.lanterns[i]) + 5.0, float(game.lantern_y[i]))
				c.draw_rect(Rect2(at.x - 1, at.y - 22, 2, 22), Color("0b1220"))
				c.draw_rect(Rect2(at.x - 3, at.y - 28, 6, 6), Color("0b1220"))
				if i <= game.lit:
					_strip(c, atlas.lantern, at + Vector2(-17.0, -27.0 - 17.0), BLUE_MOD)
					c.draw_rect(Rect2(at.x - 2, at.y - 27, 4, 4), Color(0.7, 0.85, 1.0))
			_paint_tertiary(c)
			SecretsPaint.paint(self, c, game, false)
			_paint_survivors_here(c)
			RavenPaint.paint(self, c, game, bloom)
			return
		if stage == "red" and blood_reach >= 0.0 and art.has("mid_old"):
			# once the red is back, the middle distance is stained too, coming in as the old blood spreads
			var d: Dictionary = art.mid_old
			var slide := float(d.slide)
			_strip(c, d, Vector2(-roundf(eye_cam.x * slide), -roundf(eye_cam.y * slide)),
				Color(1, 1, 1, clampf((blood_reach - 20.0) / 200.0, 0.0, 1.0)))
	if world == "gray" or world == "yellow":
		# pale motes adrift in the moonlight (in the Sanctum, in its light), behind everything she touches
		for i in 16:
			var hx := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
			var hy := fposmod(sin(i * 78.233) * 12345.6789, 1.0)
			var mx := fposmod(hx * 360.0 + tick * (0.05 + hy * 0.08) - eye_cam.x * 0.3, 340.0) - 10.0
			var my := 24.0 + hy * 112.0 + sin(tick / 47.0 + i) * 4.0 - eye_cam.y * 0.3
			if stage == "yellow":
				my = fposmod(my, 220.0) - 2.0  # the camera climbs the tower: the motes wrap, so some are always in view
			c.draw_rect(Rect2(roundf(mx), roundf(my), 1, 1), Color(bone, 0.25 + 0.3 * hx))
	if stage == "yellow":
		_paint_tower(c)
	elif stage == "green":
		_paint_green(c)
	elif WorldArt.has_art(stage, atlas):
		WorldArt.paint_level(self, c)
	else:
		_strip(c, art.level, _screen(0.0, float(art.level.top)))
		if stage == "red" and game.field_gate >= 0 and not game.blocks[game.field_gate].open:
			var r: Rect2 = game.blocks[game.field_gate].rect
			c.draw_texture(_texture(art.fieldgate.file), _screen(r.position.x - 1.0, r.position.y - 5.0))
	var gray_village := game.hub != null and not Epilogue.shows_color(epilogue)
	if not gray_village:
		BloomPaint.paint(self, c, game, bloom)
	if stage == "home":
		_paint_home(c)
		if game.hub != null:
			Epilogue.paint_hub(self, c, game, epilogue, game.owned.keys().filter(func(k: String) -> bool: return game.owned[k]), record)
			_paint_hub(c)
	# the ways that are shut, or have been cut open
	for s: Dictionary in game.seals:
		if not art.has(s.id):
			continue
		var d: Dictionary = art[s.id]
		var base := game.stand_y(float(s.x))
		var at := _screen(float(s.x) - float(d.get("ox", 0)), base - float(d.get("oy", 0)))
		c.draw_texture(_texture(d.open if s.open else d.file), at)
	if game.veins != null:
		_paint_veins(c)
	_paint_tertiary(c)
	SecretsPaint.paint(self, c, game, gray_village)
	if stage != "green":
		_paint_survivors_here(c)   # green's is drawn with its stage
	RavenPaint.paint(self, c, game, bloom)
	if stage == "orange":
		MovingArt.paint_hearth(self, c)
		_paint_hearth_hall(c)
		WickPaint.paint(self, c, game)
	_paint_lanterns(c)
	# The axe, where it fell. Its head points away from the side she stood on (the picture has the
	# head on the right, so it is mirrored when the head points left): she is knelt at the end of
	# the haft, and the head lies where her hands come down.
	if not axe_lay.is_empty() and (slash_t < 0 or slash_t >= 12):
		var drop := 0.0
		if slash_t >= 0 and slash_t < 26:
			var u := (float(slash_t) - 12.0) / 14.0
			drop = -34.0 * (1.0 - u * u)
		var w := float(atlas.axe.w)
		var at := _screen(float(axe_lay.x) - 17.0, game.ground - 11.0 + drop)
		var right: bool = int(axe_lay.dir) >= 0
		if right:
			_strip(c, atlas.axe, at)
		else:
			# a negative width flips the picture in place
			c.draw_texture_rect(_texture(atlas.axe.file), Rect2(at.x, at.y, -w, float(atlas.axe.h)), false)
		# a glint on its edge now and then, so the eye finds it
		var g := tick % 90
		if drop == 0.0 and g < 10 and int(axe_lay.t) < 0:
			var gx := at.x + (29.0 if right else w - 30.0)
			var gy := at.y + 2.0
			c.draw_rect(Rect2(gx, gy, 1, 1), Color.WHITE)
			if g >= 2 and g < 7:
				c.draw_rect(Rect2(gx - 2, gy, 5, 1), Color.WHITE)
				c.draw_rect(Rect2(gx, gy - 2, 1, 5), Color.WHITE)


## The lanterns she has lit.
func _paint_lanterns(c: CanvasItem) -> void:
	for i in game.lit + 1:
		_strip(c, atlas.lantern,
			_screen(float(game.lanterns[i]) + 5.0 - 17.0, float(game.lantern_y[i]) - 27.0 - 17.0),
			RED_MOD if world == "red" else Color.WHITE)


## The Golden Sanctum's floors, walls and the ground under them, as plain blocks until its own pictures are
## baked (slice 9). A gate is a machine and is drawn with them.
## The Golden Sanctum behind everything she touches: the sky laid over her climb (bright at the top
## of the tower, dark at its foot), a far skyline and the works that the halls' arches show.
func _paint_back_yellow(c: CanvasItem) -> void:
	var sky: Dictionary = art.sky
	var alt := clampf((REST_Y - eye_cam.y) / (REST_Y - float(level.top)), 0.0, 1.0)   # 0 at the foot of the tower, 1 on its roof
	c.draw_texture(_texture(sky.file), Vector2(-roundf(eye_cam.x * float(sky.slide)), -float(int(sky.tall) - int(VIEW.y)) * (1.0 - alt)))
	for key: String in ["far", "mid"]:
		var d: Dictionary = art[key]
		c.draw_texture(_texture(d.file), Vector2(-roundf(eye_cam.x * float(d.slide)), -float(d.ext) - roundf((eye_cam.y - REST_Y) * float(d.vslide))))


## How lit each hall wants to be: its sockets that burn now, the permanent ones (a tier's main lamp)
## counting three times, so that a hall whose lamp is lit stays warm after its sparks have run out. Once
## the Keeper has fallen the whole tower is alive.
func _hall_want(h: Dictionary) -> float:
	if game.vigil != null and game.vigil.state == "dead":
		return 1.0
	var total := 0.0
	var lit := 0.0
	for sk: Dictionary in game.light.sockets.values():
		if sk.x < float(h.x) or sk.x >= float(h.x) + float(h.w):
			continue
		var weight := 3.0 if sk.kind == "main" else 1.0
		total += weight
		if sk.lit:
			lit += weight
	return 0.08 + 0.92 * (lit / total if total > 0.0 else 0.0)


## Each hall's light eases toward what it wants, over HALL_EASE frames, so a lamp coming on is a slow
## brightening and never a flash.
func _update_halls() -> void:
	if stage != "yellow" or not art.has("tiers"):
		return
	var tiers: Array = art.tiers
	if hall_lit.size() != tiers.size():
		hall_lit = []
		for h: Dictionary in tiers:
			hall_lit.append(_hall_want(h))
	for i in tiers.size():
		hall_lit[i] = move_toward(float(hall_lit[i]), _hall_want(tiers[i]), 1.0 / float(HALL_EASE))


## Which hall a world x belongs to.
func _hall_at(x: float) -> int:
	var tiers: Array = art.tiers
	for i in tiers.size():
		if x < float(tiers[i].x) + float(tiers[i].w):
			return i
	return tiers.size() - 1


## A small square picture laid over `area` (a screen rectangle) in a grid that starts at `origin`, 64 px apart.
func _tile(c: CanvasItem, tex: Texture2D, area: Rect2, origin: Vector2, mod := Color.WHITE) -> void:
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var x0 := origin.x + floorf((area.position.x - origin.x) / 64.0) * 64.0
	var y0 := origin.y + floorf((area.position.y - origin.y) / 64.0) * 64.0
	var x := x0
	while x < area.end.x:
		var y := y0
		while y < area.end.y:
			var tile := Rect2(x, y, 64.0, 64.0)
			var cut := tile.intersection(area)
			if cut.size.x > 0.0 and cut.size.y > 0.0:
				c.draw_texture_rect_region(tex, cut, Rect2(cut.position - tile.position, cut.size), mod)
			y += 64.0
		x += 64.0


## The tower: each hall's arcade (its dead picture, with the lit one laid over it by how lit it is) and
## the stone under every floor, tiled from one small picture and lit the same way. Everything stands
## where the level's solids are.
func _paint_tower(c: CanvasItem) -> void:
	if hall_lit.size() != (art.tiers as Array).size():
		_update_halls()
	for i in (art.tiers as Array).size():
		var h: Dictionary = art.tiers[i]
		var at := _screen(float(h.x), float(h.top))
		if at.x > VIEW.x + 2.0 or at.x + float(h.w) < -2.0 or at.y > VIEW.y + 2.0 or at.y + float(h.dead.h) < -2.0:
			continue
		c.draw_texture(_texture(h.dead.file), at)
		var lit := float(hall_lit[i])
		if lit > 0.01:
			c.draw_texture(_texture(h.lit.file), at, Color(1, 1, 1, lit))
	var gy: float = game.ground
	var rects: Array = [Rect2(0.0, gy, float(game.width), 400.0)]
	var bare_to := float(game.width)   # the ground shows its lip only until the first step stands on it
	for i in game.solids.size():
		if not game.smooth[i]:
			rects.append(game.solids[i])
			if (game.solids[i] as Rect2).position.y < gy:
				bare_to = minf(bare_to, (game.solids[i] as Rect2).position.x)
	var dead_tile := _texture(art.mass.dead.file)
	var lit_tile := _texture(art.mass.lit.file)
	for r: Rect2 in rects:
		var at := _screen(r.position.x, r.position.y)
		if at.x > VIEW.x + 2.0 or at.x + r.size.x < -2.0 or at.y > VIEW.y + 2.0:
			continue
		var lit := float(hall_lit[_hall_at(r.position.x + minf(r.size.x * 0.5, 40.0))])
		# only what shows is tiled, with the tiles kept where they lie on the stone as the screen moves
		var area := Rect2(at, r.size).intersection(Rect2(Vector2.ZERO, VIEW))
		_tile(c, dead_tile, area, at)
		if lit > 0.01:
			_tile(c, lit_tile, area, at, Color(1, 1, 1, lit))
		var lip := minf(r.size.x, bare_to - r.position.x) if r.position.y == gy else r.size.x
		c.draw_rect(Rect2(at, Vector2(lip, 1.0)), Color(bone, lerpf(0.55, 1.0, lit)))
		c.draw_rect(Rect2(at + Vector2(0.0, 1.0), Vector2(lip, 1.0)), Color(bone, lerpf(0.18, 0.5, lit)))
		if r.position.y != gy:
			c.draw_rect(Rect2(at, Vector2(1.0, minf(r.size.y, VIEW.y))), Color(bone, lerpf(0.3, 0.6, lit)))


## The red accents of the walk home: the overlay baked from the level's own geometry (roofs, doors,
## the bell rope, flowers, berries), and the cloths the wind moves, whose places the bake worked out
## too: a torn flag on the bell tower, washing across the lanes, and the cloth tied where Sable fell.
## The hub's ways out, as placeholders until their own pictures are made: the ferryman at the
## jetty's end, the shaft of light and the stair it lays, the glow of the first ember and the
## stones and vines that show themselves, and a door at the top of each.
func _paint_hub(c: CanvasItem) -> void:
	var hub: Hub = game.hub
	var ground := game.ground
	var pale := Color(bone, 0.9)
	for s: Dictionary in game.survivors.in_hub():
		_paint_survivor(c, float(s.x), Colors.rgb(String(s.world)), String(s.id))
	for d: Dictionary in hub.deps:
		if hub.world_of(game, d) == "" and String(d.phase) != "gone":
			continue
		match String(d.kind):
			"ferry":
				if String(d.phase) == "here" or String(d.phase) == "gone":
					# the ferryman beside the empty boat
					var fm := _screen(float(d.x0) - 14.0, ground)
					PropsArt.ferryman(self, c, fm)
					if hub.goes_back(game, d) or game.visiting:
						# back to a world of his she knows: his lantern has its color
						PropsArt.lantern(c, fm + Vector2(-13.0, 0.0), Colors.rgb(String(d.leads)), tick)
			"shine":
				var sh_x := float(d.x)
				var seen: bool = int(d.get("seen", 0)) == 1
				if seen:
					# a slanted shaft, wider than she is, with motes in it; brighter as she stays
					var glow := clampf(float(d.t) / float(Hub.SHINE), 0.0, 1.0) if String(d.phase) == "dim" else 1.0
					var top := _screen(sh_x, ground - 230.0)
					var foot := _screen(sh_x, ground)
					var w := float(d.w)
					for i in 24:
						var f := float(i) / 24.0
						var y := lerpf(top.y, foot.y, f)
						var x := lerpf(top.x - 50.0, foot.x, f)
						c.draw_rect(Rect2(x - w * 0.5, y, w, foot.y / 24.0 + 1.0), Color(1.0, 0.92, 0.55, 0.05 + 0.1 * glow))
					for i in 7:
						var m := fposmod(float(tick) * 0.3 + float(i) * 31.0, 100.0) / 100.0
						c.draw_rect(Rect2(lerpf(top.x - 50.0, foot.x, m) + sin(float(i) * 2.1 + float(tick) * 0.02) * 6.0, lerpf(top.y, foot.y, m), 1, 1), Color(1.0, 0.95, 0.7, 0.8))
				for i in int(d.shown):
					var s: Array = d.steps[i]
					var so := _screen(float(s[0]), float(s[1]))
					PropsArt.stone(c, so, float(s[2]), Color(1.0, 0.92, 0.55))
				if String(d.phase) == "open":
					_paint_hub_door(c, d, Color(1.0, 0.92, 0.55))
			"spark":
				# the red spark, low in the grass at the last tree; as she stands there it rises, and then it goes ahead
				var up := clampf(float(int(d.t) - Hub.SPARK_RISE) / 40.0, 0.0, 1.0)
				var on := clampf(float(int(d.t) - Hub.SPARK_RISE - 45) / 45.0, 0.0, 1.0)
				if String(d.phase) == "gone":
					up = 1.0
					on = 1.0 + float(end_t) / 45.0
				var sp := _screen(float(d.x) + 10.0 + on * on * 70.0, ground - 3.0 - up * 24.0 - on * 10.0 + sin(float(tick) / 13.0) * 1.5)
				var beat := 0.5 + 0.5 * sin(float(tick) / 9.0)
				c.draw_circle(sp, 6.0 + 3.0 * up, Color(RED, 0.10 + 0.08 * beat))
				c.draw_rect(Rect2(sp.x - 1, sp.y - 1, 3, 3), RED)
				c.draw_rect(Rect2(sp.x, sp.y, 1, 1), Color("ffd0c8"))
			"reveal":
				var vine := String(d.get("style", "")) == "vine"
				var tint := Color(0.4, 0.85, 0.45) if vine else Color(1.0, 0.55, 0.2)
				var stones: Array = d.stones
				if int(d.shown) == 0 and absf(game.iris.x - float(stones[0][0])) <= Hub.REVEAL_SEE:
					# the first stone's glow, a pulse low on the ground, before there is a stone
					var go := _screen(float(stones[0][0]) + float(stones[0][2]) * 0.5, float(stones[0][1]))
					c.draw_rect(Rect2(go.x - 2, go.y - 1, 4, 3), Color(tint, 0.35 + 0.3 * sin(float(tick) / 14.0)))
				for i in int(d.shown):
					var s: Array = stones[i]
					var so := _screen(float(s[0]), float(s[1]))
					if vine:
						# the stem that holds it up, with a leaf either side
						var stem := so.x + roundf(float(s[2]) * 0.5)
						for k in 28:
							c.draw_rect(Rect2(stem + roundf(sin(k * 0.45)), so.y + 4 + k, 1, 1), Color(tint.darkened(0.2), 0.9))
							if k % 9 == 4:
								c.draw_rect(Rect2(stem + (2 if k % 2 == 0 else -4), so.y + 3 + k, 3, 2), Color(tint, 0.8))
					PropsArt.stone(c, so, float(s[2]), tint)
				if String(d.phase) == "open":
					_paint_hub_door(c, d, tint)


## A door at the top of a hub path: a tall pale frame that fills as she stands in it.
func _paint_hub_door(c: CanvasItem, d: Dictionary, tint: Color) -> void:
	PropsArt.door(self, c, _screen(float(d.door[0]), float(d.door[1])), tint, clampf(float(d.t) / float(Hub.DOOR_STAY), 0.0, 1.0))


func _paint_home(c: CanvasItem) -> void:
	var h: Dictionary = atlas.home
	if game.hub != null and not Epilogue.shows_color(epilogue):
		return   # she kept every color: the village has none
	_strip(c, h.accents, _screen(0.0, float(h.accents.top)))
	HomeAccents.paint(self, c, game)   # the green and the orange, once they are hers
	if game.owns("blue") and atlas.has("home_blue"):
		# the blue is hers: panes of blue glass, puddles in the lanes, a thread of water down the bell tower, blue flowers
		var hb: Dictionary = atlas.home_blue
		_strip(c, hb.accents, _screen(0.0, float(hb.accents.top)))
	var gust := 0.7 + 0.3 * sin(tick / 61.0) + 0.15 * sin(tick / 19.0)
	var line_col := Color("2a2626")
	for d: Dictionary in h.cloths:
		match String(d.kind):
			"flag":
				var base := _screen(float(d.x), float(d.y))
				c.draw_rect(Rect2(base.x, base.y - float(d.pole), 1, float(d.pole)), line_col)
				var top := base.y - float(d.pole)
				for i in int(d.len):
					var u := float(i) / float(d.len)
					var sway := sin(tick / 7.0 - i * 0.75) * (0.4 + i * 0.16) * gust
					var rows := int(round(float(d.w) * (1.0 - u * 0.45)))
					for r in rows:
						# torn: the far end is ragged, and a notch is gone from the middle
						if u > 0.55 and (i + r) % 3 == 0:
							continue
						if u > 0.3 and u < 0.45 and r == rows - 1:
							continue
						c.draw_rect(Rect2(base.x + 1 + i * int(d.dir), roundf(top + r + sway), 1, 1), Color("e5453a") if r < rows - 1 else Color("a8281f"))
			"line":
				var x0 := float(d.x0)
				var x1 := float(d.x1)
				var a := _screen(x0, float(d.y0))
				var n := int(x1 - x0)
				for i in n + 1:
					var u := float(i) / maxf(1.0, float(n))
					c.draw_rect(Rect2(a.x + i, roundf(a.y + (float(d.y1) - float(d.y0)) * u + sin(u * PI) * 3.0), 1, 1), line_col)
				for k in d.hang.size():
					var u := float(d.hang[k])
					var cx := a.x + roundf((x1 - x0) * u)
					var cy := roundf(a.y + (float(d.y1) - float(d.y0)) * u + sin(u * PI) * 3.0) + 1.0
					var drop := int(d.drop[k])
					for r in drop:
						var wob := roundf(sin(tick / 9.0 + k * 2.0 - r * 0.35) * 0.9 * gust * (r / float(drop)))
						c.draw_rect(Rect2(cx - 1 + wob, cy + r, 4 if r < drop - 2 else 3, 1), Color("e5453a") if (r + k) % 5 != 4 else Color("a8281f"))
			"tied":
				# the red cloth tied where Sable fell: a long strip, streaming away from the way she comes
				var p := _screen(float(d.x), float(d.y))
				var dir := int(d.get("dir", 1))
				c.draw_rect(Rect2(p.x - 1, p.y - 1, 3, 3), Color("6e1712"))
				for i in int(d.len):
					var u := float(i) / float(d.len)
					var sway := sin(tick / 6.0 - i * 0.42) * (0.3 + u * 3.4) * gust
					var lift := -sin(tick / 23.0) * u * 1.6
					var wide := 4 if i < int(d.len) - 6 else 3 if i < int(d.len) - 2 else 2
					for r in wide:
						c.draw_rect(Rect2(p.x + dir * (1.0 + i * 0.85 * gust) , roundf(p.y + 1 + i * 0.3 + r - sway * 0.6 + lift), 1, 1),
							Color("e5453a") if r < wide - 1 else Color("a8281f"))
			"rag":
				# a small rag knotted on a post, flapping
				var q := _screen(float(d.x), float(d.y))
				var rdir := int(d.dir)
				var wide := int(d.get("wide", 2))
				for i in int(d.len):
					var u2 := float(i) / float(d.len)
					var sw := sin(tick / 5.0 - i * 0.8 + float(d.x) * 0.3) * (0.4 + u2 * 1.6) * gust
					for r in wide:
						c.draw_rect(Rect2(q.x + rdir * (1 + i), roundf(q.y + r + sw), 1, 1), Color("e5453a") if r == 0 else Color("a8281f"))


## PLACEHOLDER art for the battlefield: the Red Kingdom is 10,140 px wide, too large to bake as one
## picture, so the sky and the ground are drawn here with rectangles, in the same ramp of reds, until
## there is baked art for it, and two far ridges of blocky teeth slide behind it.


## The banner, seen far off: a thin dark pole and a red pennant standing on the far layer's
## skyline, among the gray ones. It is the banner she will fight under, the only color in the
## kingdom: it first shows from the top of the watch tower, it fades from sight as she comes down
## and goes on (see FAR_BANNER_FADES) or goes back the way she came (FAR_BANNER_RISE), and it is
## never drawn again once that fight has begun.
func _paint_far_banner(c: CanvasItem) -> void:
	var alpha := _far_alpha()
	if alpha <= 0.0:
		return
	if far_top < 0.0:
		far_top = _far_skyline(FAR_BANNER_X) - 16.0
	var slide := float(art.far.slide)
	var at := Vector2(FAR_BANNER_X - roundf(eye_cam.x * slide), far_top - roundf(eye_cam.y * slide))
	# a pale pennant with a rim of the darkest blood, on a dark pole: pale is the one thing the red
	# sky and the red skyline do not have at that distance
	var widths := [4, 5, 4, 3, 2]
	for row in widths.size():
		c.draw_rect(Rect2(at.x, at.y + row - 1, widths[row] + 2, 3), Color(FAR_BANNER_POLE, alpha))
	c.draw_rect(Rect2(at.x, at.y, 1, 17), Color(FAR_BANNER_POLE, alpha))
	for row in widths.size():
		c.draw_rect(Rect2(at.x + 1, at.y + row, widths[row], 1), Color(FAR_BANNER_RED, alpha))


## The council around the far banner (see FAR_COUNCIL), under the banner's alpha, on the far
## picture's skyline. behind: the three who leave, drawn before the far picture so that its rises
## hide them as they walk off; otherwise the red one, drawn in front with its banner.
func _paint_far_council(c: CanvasItem, behind: bool) -> void:
	var alpha := _far_alpha()
	if alpha <= 0.0:
		return
	var gone := council_watch - FAR_COUNCIL_LINGER
	var slide := float(art.far.slide)
	var off := Vector2(-roundf(eye_cam.x * slide), -roundf(eye_cam.y * slide))
	var rim := Color(FAR_BANNER_POLE, alpha)
	for k in FAR_COUNCIL.size():
		var who: Array = FAR_COUNCIL[k]
		if (k > 0) != behind or (k > 0 and gone >= int(who[5]) * FAR_COUNCIL_STEP):
			continue
		var rows: Array = (who[3] as Array).duplicate()
		var w := String(rows[0]).length()
		var h := rows.size()
		var x0 := FAR_BANNER_X + int(who[2])
		if not council_feet.has(k):
			# it stands on the lowest of the skyline under it, so no foot hangs over a dip
			var low := 0.0
			for i in w:
				low = maxf(low, _far_skyline(x0 + i))
			council_feet[k] = low
		var feet: float = council_feet[k]
		var mirror := int(who[2]) > 0
		if k > 0 and gone >= 0:
			# turned away from the pole, walking: a step every FAR_COUNCIL_STEP frames, legs crossing
			mirror = not mirror
			var step := gone / FAR_COUNCIL_STEP + 1
			x0 += step if int(who[2]) > 0 else -step
			if step % 2 == 1:
				rows[h - 1] = who[4]
		var fill := Color(String(who[0]), alpha)
		var top := Color(String(who[1]), alpha)
		for pass_ in 2:
			for r in h:
				var line := String(rows[r])
				for i in w:
					if line[i] == ".":
						continue
					var px := Vector2(x0 + (w - 1 - i if mirror else i), feet - h + r) + off
					if pass_ == 0:
						# a dark rim, which stops at the ground: nothing shows under the feet
						c.draw_rect(Rect2(px.x - 1, px.y - 1, 3, minf(3.0, feet + off.y - px.y + 1.0)), rim)
					else:
						# the face is dark; the pixels open to the sky above take the lighter tint
						var lit := r == 0 or String(rows[r - 1])[i] == "."
						c.draw_rect(Rect2(px.x, px.y, 1, 1), rim if line[i] == "D" else top if lit else fill)


## Where the words a survivor let slip are hung: over the speaker while the speaker is in sight.
## Once the speaker is out of sight they slide up into the band under the top of the screen, out
## of the way of whatever she is fighting at the edge (a beast's tell must stay readable).
func _said_at() -> Vector2i:
	# Always in the band under the top of the screen, where trees and beasts do not cross it, over
	# the speaker's column but kept six art pixels from both edges.
	var at := _screen(said.x, said.y)
	var half := _words_width(String(said.text), 1) / 2 + 6
	return Vector2i(clampi(int(at.x), half, int(VIEW.x) - half), 22)


## How strongly the far banner shows now: 0 before she has been on the tower, away from it, or once
## the fight under it has begun.
func _far_alpha() -> float:
	if stage != "red" or far_seen < 0 or front_begun or game.has_red or game.bearer.state == "dead":
		return 0.0
	return clampf(far_seen / 40.0, 0.0, 1.0) \
		* clampf((FAR_BANNER_FADES.y - eye_cam.x) / (FAR_BANNER_FADES.y - FAR_BANNER_FADES.x), 0.0, 1.0) \
		* clampf((eye_cam.x - FAR_BANNER_RISE.x) / (FAR_BANNER_RISE.y - FAR_BANNER_RISE.x), 0.0, 1.0)


## The height of the far layer's skyline at a column of its picture: the first row that is not
## sky. (If the picture cannot be read, the height it had when the banner was placed.)
func _far_skyline(x: int) -> float:
	var img := _texture(art.far.file).get_image()
	if img == null or img.is_empty():
		return 137.0
	if img.is_compressed():
		img.decompress()
	for y in img.get_height():
		if img.get_pixel(x, y).a > 0.5:
			return float(y)
	return float(img.get_height())


## The old blood, over the ground she fought across.
func _paint_blood(c: CanvasItem) -> void:
	if stage == "red" and blood_reach >= 0.0:
		_strip(c, art.blood, _screen(0.0, float(art.blood.top)))


## The way she is drawn facing: as the rules have it, but while she looks about for Sable (as the
## flash takes him) she turns to look the other way every SOB_TURN ticks, starting toward where he was.
func _drawn_facing() -> int:
	var p := game.iris
	if p.state == "sob" and p.t < SOB_LOOK:
		return p.facing if (p.t / SOB_TURN) % 2 == 0 else -p.facing
	return p.facing


## What casts a shadow: [clip, frame, x, floor y, facing].
func _casters() -> Array:
	var out := []
	for f: Sim.Foe in game.foes:
		var pose := _foe_pose(f)
		if pose.is_empty() or (f.state == "dead" and not f.spec.get("corpse", false)):
			continue
		var floor_y := f.y
		if f.state == "launched":
			# thrown up: its shadow is on the ground under it, as hers is, and none from high up
			floor_y = game.stand_y(f.x)
			if floor_y - f.y > 70.0:
				continue
		elif f.kind == "sable" and f.state.begins_with("v_"):
			floor_y = game.floor_at(f.x, f.y)  # she leaps the roofs: her shadow lies on what is under her
			if floor_y == INF or floor_y - f.y >= 70.0:
				continue
		out.append([pose[0], pose[1], f.x, floor_y, f.facing])
	for h: Dictionary in game.herd:
		var pose := _herd_pose(h)
		out.append([pose[0], pose[1], h.x, h.y, h.facing])
	var p := game.iris
	if p.state != "dead":
		var floor_y := game.floor_at(p.x, p.y)
		if floor_y < INF and floor_y - p.y < 70.0:
			var pose := _iris_pose()
			out.append([pose[0], pose[1], p.x, floor_y, _drawn_facing()])
	return out


## The stretch of ground or roof that holds a point: (its left end, its right end). It ends at a
## pit, at the end of the raised ground it is the top of, and at anything that stands on it higher
## than it is. Nothing, (0, 0), for a ledge: that is too thin to carry a shadow.
func _surface_span(x: float, floor_y: float) -> Vector2:
	var lo := 0.0
	var hi := game.width
	if absf(floor_y - game.ground) < 0.5:
		for pit: Array in game.pits:
			if float(pit[1]) <= x:
				lo = maxf(lo, float(pit[1]))
			elif float(pit[0]) >= x:
				hi = minf(hi, float(pit[0]))
	else:
		var found := false
		for s in game.solids:
			if absf(s.position.y - floor_y) < 0.5 and x > s.position.x - Sim.HALF and x < s.end.x + Sim.HALF:
				lo = s.position.x
				hi = s.end.x
				found = true
		if not found:
			return Vector2.ZERO
	for s in game.solids:
		if s.position.y < floor_y - 0.5:
			if s.position.x + s.size.x * 0.5 < x:
				lo = maxf(lo, s.end.x)
			else:
				hi = minf(hi, s.position.x)
	return Vector2(lo, hi)


## Each shadow is drawn inside a window of its own (a Control that clips what it holds), set over
## the ground or roof the figure stands on from that surface's left end to its right. So a shadow
## stops at the edge of what it lies on, and none hangs in the air beside a bank or a roof.
## The Sanctum is lit from several sides, and the checker shadows every figure casts elsewhere are off
## there until the Keeper falls.
func _no_shadows() -> bool:
	return stage == "yellow" and (game.vigil == null or game.vigil.state != "dead")


func _lay_shadows() -> void:
	shadows = []
	for s: Array in ([] if _no_shadows() else _casters()):
		var span := _surface_span(s[2], s[3])
		if span.y - span.x >= 2.0:
			shadows.append(s + [_light_side(s[2], s[3]), span.x, span.y])
	while shade_slots.size() < shadows.size():
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var paint := Layer.new()
		paint.paint = _paint_shadow.bind(shade_slots.size())
		paint.material = shade_look
		clip.add_child(paint)
		shade.add_child(clip)
		shade_slots.append({"clip": clip, "paint": paint})
	for i in shade_slots.size():
		var clip: Control = shade_slots[i].clip
		clip.visible = i < shadows.size()
		if clip.visible:
			var s: Array = shadows[i]
			var a := _screen(s[6], s[3])
			var b := _screen(s[7], s[3])
			clip.position = a
			clip.size = Vector2(b.x - a.x, VIEW.y)
			var paint: Layer = shade_slots[i].paint
			paint.set_instance_shader_parameter("lie", Vector3(a.x, b.x, a.y))
			paint.position = -a  # so that what it draws is still measured from the screen's corner
			paint.queue_redraw()


## One shadow: the figure's own picture laid down, leaning away from whatever lights it.
func _paint_shadow(c: CanvasItem, i: int) -> void:
	if i >= shadows.size():
		return
	var s: Array = shadows[i]
	var side: int = s[5]
	c.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0.5 * side, -0.26), _screen(s[2], s[3])))
	_sprite(c, s[0], s[1], Vector2.ZERO, s[4], side)


func _herd_pose(h: Dictionary) -> Array:
	if h.state == "show":
		return ["herd_show", int(h.t)]
	if h.state == "look":
		return ["herd_look", int(h.t)]
	return _loop("herd_rest", int(h.x))


func _figure(c: CanvasItem, pose: Array, x: float, y: float, facing: int) -> void:
	_sprite(c, pose[0], pose[1], _screen(x, y), facing, _light_side(x, y))


## Whether a foe is readying a blow or delivering one. Those are drawn in front of her, so that
## nothing she has to read is ever hidden behind her own figure. (A bolt thrower is not: its blow
## is the bolt, and bolts are drawn in front of her.)
func _threatens(f: Sim.Foe) -> bool:
	if kept.has(f):
		return true  # held at the instant its blow met her shield
	match f.kind:
		"beast":
			return f.state in ["tell", "charge", "toss_tell", "toss"]
		"bearer":
			return f.state in ["thrust_windup", "thrust", "sweep_windup", "again", "sweep"]
		"thrower":
			return false
		"vigil":
			return f.state in ["slam_windup", "slam", "halo_windup", "fire"]
	return f.state in ["windup", "again", "strike"]


## The ground before a low blow: grit and pebbles hop all along the floor it will run over, from the
## moment the foe crouches until the blow has passed. The same for every foe that has one.
func _stir_ground() -> void:
	if tick % 4 != 0:
		return
	for f: Sim.Foe in game.foes:
		var reach := 0.0
		if f.state in ["windup", "again", "strike"] and game.answer_of(f) == "jump":
			reach = float(f.spec.reach)
		elif f.kind == "bearer" and f.state in ["sweep_windup", "again", "sweep"]:
			reach = float(f.spec.sweep_reach)
		if reach <= 0.0:
			continue
		var x := 8.0
		while x <= reach:
			var at := Vector2(f.x + f.facing * (x + randf_range(-4.0, 4.0)), f.y - 1.0)
			_dust(at, 1, Vector2(0.0, randf_range(-1.3, -0.7)), 0.15, bone, 0.11, 14, f.y - 1.0)
			motes[-1].grit = true
			x += 13.0


## A foe's body tells the answer to its blow. Low: it sinks into a crouch. Strong: it rears back,
## draws itself up and trembles through the held beat, then throws itself forward.
func _stance_of(f: Sim.Foe) -> Transform2D:
	if not (f.state in ["windup", "again", "strike"]):
		return Transform2D.IDENTITY
	var ans := game.answer_of(f)
	if ans == "parry":
		return Transform2D.IDENTITY
	var k := 1.0 if f.state == "strike" else clampf(f.t / 10.0, 0.0, 1.0)
	var at := _screen(f.x, f.y).round()
	var lean := 0.0
	var size := Vector2.ONE
	var shake := 0.0
	if ans == "jump":
		size = Vector2(1.0 + 0.16 * k, 1.0 - 0.24 * k)
	elif f.state == "strike":
		lean = 0.16 * f.facing
	else:
		lean = -0.2 * f.facing * k
		size = Vector2(1.0 - 0.05 * k, 1.0 + 0.14 * k)
		if k >= 1.0:
			shake = float(tick / 2 % 2)
	return Transform2D(0.0, at + Vector2(shake, 0.0)) * Transform2D(lean, size, 0.0, Vector2.ZERO) * Transform2D(0.0, -at)


## Her somersault (a second jump, a wall kick, a jump over a blow) and her roll (a slide): the curled
## picture turned about its middle, in eighths so the pixels keep their edges. Identity when neither.
func _spin() -> Transform2D:
	var p := game.iris
	var turn := 0.0
	var rise := 22.0
	var curl := 1.0
	if p.state == "slide" and not p.held_down and p.t >= ROLL.x and p.t < ROLL.y:
		turn = float(p.t - ROLL.x) / float(ROLL.y - ROLL.x)
		rise = 17.0
		curl = 0.66   # drawn small, a ball along the floor
	elif p.state == "free" and not p.on_ground and tuck_t >= 0 and tuck_t < FLIP_TICKS:
		turn = float(tuck_t) / float(FLIP_TICKS)
	else:
		return Transform2D.IDENTITY
	var mid := _screen(p.x, p.y - rise).round()
	# a rolling ball keeps its foot on the floor: it turns about its own middle, which is set down low
	var from := _screen(p.x, p.y - 22.0).round()
	var to := _screen(p.x, p.y - rise).round() if curl < 1.0 else from
	return Transform2D(0.0, to) * Transform2D(snappedf(turn * TAU, TAU / 8.0) * p.facing, Vector2(curl, curl), 0.0, Vector2.ZERO) * Transform2D(0.0, -from)


func _paint_foe(c: CanvasItem, f: Sim.Foe) -> void:
	if BlueExtras.is_sea(f.kind):
		return      # drawn with the stage, by blue_extras.gd
	if f.kind == "chromarch":
		return      # drawn with the hall (finale_art.gd)
	var pose := _foe_pose(f)
	if pose.is_empty():
		return
	if f.kind == "sable":
		sable_drawn = {"clip": pose[0], "frame": pose[1], "x": f.x, "y": f.y, "facing": f.facing}
	# the flat white silhouette is shortened to the single frame right on the hit, not the whole
	# flash window, so it reads as a flash and not a fill
	if f.flash <= 6 or f.state == "dead":
		# each world's people stand and go in their own way
		var sway := FoeArt.sway(f, stage, tick)
		c.draw_set_transform_matrix(_stance_of(f))
		_figure(c, pose, f.x + sway.x, f.y + sway.y, f.facing)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)


## What of a foe is drawn in shapes over its picture: jets, cloth, drips, lenses and the ice. The sheen shader on the
## figures' layers paints any filled shape a flat white, so these go on layers without it: under her, or in front of her.
func _paint_drawn_foe(c: CanvasItem, f: Sim.Foe) -> void:
	FoeArt.paint_effects(self, c, f)
	if f.frozen > 0 and f.state != "dead" and f.state != "gone":
		# held in ice by a blue parry: a pale blue block over it, clearing as it thaws
		var at := _screen(f.x, f.y)
		var tall := float(f.spec.tall)
		var a := 0.5 if f.frozen > 30 else 0.5 * f.frozen / 30.0
		c.draw_rect(Rect2(at.x - 10.0, at.y - tall, 20.0, tall), Color(BLUE.r, BLUE.g, BLUE.b, a))
		c.draw_rect(Rect2(at.x - 10.0, at.y - tall, 20.0, 1.0), Color(0.85, 0.95, 1.0, a + 0.3))


## The Keeper's halo, rolling on the floor.
func _paint_halo(c: CanvasItem) -> void:
	if game.halo.is_empty() or game.vigil == null:
		return
	var at := _screen(float(game.halo.x), game.vigil.y) - Vector2(0.0, Sim.HALO_R)
	if bool(game.halo.turned):
		# given back to it: a thin ring, no longer a blow
		c.draw_arc(at, Sim.HALO_R, 0.0, TAU, 28, PALE_YELLOW, 1.0)
	else:
		# a thick ring with a dark core, read by its shape
		c.draw_arc(at, Sim.HALO_R, 0.0, TAU, 28, Color(1.0, 0.86, 0.2), 4.0)
		c.draw_arc(at, Sim.HALO_R, 0.0, TAU, 28, INK_YELLOW, 1.0)
	c.draw_circle(at, 2.0, Color(PALE_YELLOW, 0.7))


## Everyone but her, and everything that is not about to strike her.
func _paint_actors(c: CanvasItem) -> void:
	for h: Dictionary in game.herd:
		_figure(c, _herd_pose(h), h.x, h.y, h.facing)
	for f: Sim.Foe in game.foes:
		if not _threatens(f):
			_paint_foe(c, f)


## What is drawn over the foes' pictures (_paint_drawn_foe), over the other figures and under her; those readying a blow, and the halo,
## are in front of her (`_paint_tower_front`) so that nothing she has to read is hidden behind her.
func _paint_tower_foes(c: CanvasItem) -> void:
	for f: Sim.Foe in game.foes:
		if not _threatens(f):
			_paint_drawn_foe(c, f)


func _paint_tower_front(c: CanvasItem) -> void:
	for f: Sim.Foe in game.foes:
		if _threatens(f):
			_paint_drawn_foe(c, f)
	if _in_sanctum():
		_paint_halo(c)


## The Golden Sanctum, or the small room that tests it.
func _in_sanctum() -> bool:
	return stage == "yellow" or stage == "yellow_room"


## Iris, and in front of her whatever is readying a blow at her or delivering one.
func _paint_hero(c: CanvasItem) -> void:
	var p := game.iris
	var blink := p.safe > 12 and p.state != "hurt" and p.state != "shove" and tick % 6 < 3
	if white_t == 0 and not blink:
		var pose := _turned_pose()
		_paint_scarf(c, pose)
		var spin := _spin()
		c.draw_set_transform_matrix(spin)
		_figure(c, pose, p.x, p.y + _lift(pose), _drawn_facing())
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		if dash_settle_t < DASH_SETTLE_FRAMES:
			# her last dash picture, held over what follows it and fading out: the sword's reach
			# changes under a dissolve instead of in one jump cut
			var a: Array = dash_settle
			var alpha := 0.6 * (1.0 - float(dash_settle_t) / float(DASH_SETTLE_FRAMES))
			_sprite(c, a[0], a[1], _screen(a[2], a[3]), a[4], _light_side(a[2], a[3]), Color(1, 1, 1, alpha))
	for f: Sim.Foe in game.foes:
		if _threatens(f):
			_paint_foe(c, f)
	for b: Sim.Bolt in game.bolts:
		_sprite(c, "bolt", 0, _screen(b.x, b.y), 1 if b.vx > 0.0 else -1, 1 if b.vx > 0.0 else -1)


## Remembers her picture this step for the afterimages, and whether this step leaves them: a
## dash, the lunge as it goes through, and the crush's step in while it covers ground.
func _keep_after() -> void:
	var p := game.iris
	var pose := _iris_pose()
	after_hist.push_front([pose[0], pose[1], p.x, p.y + _lift(pose), p.facing])
	if after_hist.size() > 7:
		after_hist.resize(7)
	after_on = p.state == "airdash" \
		or (p.state == "riposte" and p.t >= RIPOSTE_LEAD and p.t < RIPOSTE_LEAD + RIPOSTE_ACTIVE) \
		or (p.state == "crush" and p.t < CRUSH_LEAD and absf(p.x - last_x) > 4.0)
	last_x = p.x


## One of her afterimages: her own picture as it was `ago` steps back, where she was then.
func _paint_after(c: CanvasItem, ago: int) -> void:
	if not after_on or after_hist.size() <= ago or white_t > 0:
		return
	var a: Array = after_hist[ago]
	_sprite(c, a[0], a[1], _screen(a[2], a[3]), a[4], _light_side(a[2], a[3]))


## The bearer while the red is leaving it: the bearer is the red's thief and wholly red, so the
## whole red picture (body, pole and cloth) thins away over the whole gray one beneath.
func _paint_fading(c: CanvasItem) -> void:
	if stage != "red" or absorb < 0 or game.has_red:
		return
	var b := game.bearer
	_sprite(c, "bearer_die", b.t, _screen(b.x, b.y), b.facing, _light_side(b.x, b.y))


## Figures drawn as one flat color: struck white, or Sable in red as the color takes them.
func _paint_flat(c: CanvasItem) -> void:
	if not ghost.is_empty():
		if ghost.has("clip"):
			_sprite(c, ghost.clip, ghost.frame, _screen(ghost.x, ghost.y), ghost.facing)
		return
	for f: Sim.Foe in game.foes:
		var pose := _foe_pose(f)
		if not pose.is_empty() and f.flash > 6 and f.state != "dead":
			_sprite(c, pose[0], pose[1], _screen(f.x, f.y), f.facing)
	if white_t > 0:
		var p := game.iris
		var pose := _iris_pose()
		_paint_scarf(c, pose)
		_sprite(c, pose[0], pose[1], _screen(p.x, p.y + _lift(pose)), _drawn_facing())


## What stands in front of her: dark stones and grass along the bottom edge, sliding by faster
## than the ground she walks on, and in Gray Hollow a few pale motes adrift close to the eye.
func _paint_front(c: CanvasItem) -> void:
	if art.has("fore") and world != "blue" and stage != "final":
		var d: Dictionary = art.fore
		var slide := float(d.slide)
		_strip(c, d, Vector2(-roundf(eye_cam.x * slide), float(d.top) - roundf(eye_cam.y * slide)))
	if world == "gray":
		for i in 5:
			var hx := fposmod(sin(i * 91.7 + 3.0) * 43758.5453, 1.0)
			var hy := fposmod(sin(i * 37.3 + 1.0) * 12345.6789, 1.0)
			var mx := fposmod(hx * 380.0 + tick * (0.09 + hy * 0.1) - eye_cam.x * 1.35, 360.0) - 20.0
			var my := fposmod(hy * 200.0 + tick * 0.05 * (0.5 + hx) - eye_cam.y * 1.35, 200.0) - 10.0
			var size := 2 if i % 3 == 0 else 1
			c.draw_rect(Rect2(roundf(mx), roundf(my), size, size), Color(bone, 0.5))


## The light of the Golden Sanctum, drawn plainly until its art is baked: a puzzle beam is a thin pale
## line, a hostile one a thick red bar, a mirror a slanted bar on a pivot, a socket a plate that is
## dark until it is lit, a lamp a small box, a shut shutter a wall.
## A line of single dots on both sides of a segment, one each side by turns, every other pixel along
## it: the light is a dithered pattern and not a glow, as blue's caustics are. Only what the screen shows is drawn.
func _dither_line(c: CanvasItem, a: Vector2, z: Vector2, col: Color, spread: float) -> void:
	var d := z - a
	var dist := d.length()
	if dist < 1.0:
		return
	var dir := d / dist
	var nrm := Vector2(-dir.y, dir.x)
	var t0 := 0.0
	var t1 := dist
	for axis in 2:
		var lo := -6.0
		var hi := (VIEW.x if axis == 0 else VIEW.y) + 6.0
		var da := dir.x if axis == 0 else dir.y
		var pa := a.x if axis == 0 else a.y
		if absf(da) < 0.0001:
			if pa < lo or pa > hi:
				return
		else:
			var ta := (lo - pa) / da
			var tb := (hi - pa) / da
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
	var k := int(ceilf(t0 / 2.0))
	var t := float(k) * 2.0
	while t <= t1:
		var side := 1.0 if k % 2 == 0 else -1.0
		var p := a + dir * t + nrm * side * spread
		c.draw_rect(Rect2(roundf(p.x), roundf(p.y), 1.0, 1.0), col)
		t += 2.0
		k += 1


func _paint_light(c: CanvasItem) -> void:
	var l: Light = game.light
	for b: Light.Beam in l.beams:
		for i in b.points.size() - 1:
			var a := _screen(b.points[i].x, b.points[i].y)
			var z := _screen(b.points[i + 1].x, b.points[i + 1].y)
			if b.hostile:
				# a thick bar with a dark core: read by its shape, not by a color it shares with nothing else
				c.draw_line(a, z, Color(PALE_YELLOW, 0.92), 6.0)
				c.draw_line(a, z, Color(INK_YELLOW, 0.9), 2.0)
				_dither_line(c, a, z, Color(PALE_YELLOW, 0.5), 5.0)
			else:
				# a thin line, dotted either side of it
				c.draw_line(a, z, Color(LIGHT_BEAM, 0.9), 1.0)
				_dither_line(c, a, z, Color(LIGHT_BEAM, 0.55), 2.0)
	for s: Dictionary in l.shutters:
		if not l.shutter_open(s):
			c.draw_rect(Rect2(_screen(s.x, s.y), Vector2(s.w, s.h)), Color(LIGHT_DARK, 0.9))
	for lamp: Dictionary in l.lamps:
		var on: bool = bool(lamp.on) or (String(lamp.power) != "" and l.is_lit(String(lamp.power)))
		var at := _screen(lamp.x, lamp.y)
		c.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), LIGHT_BEAM if on else LIGHT_DARK)
	for m: Dictionary in l.mirrors.values():
		# a mirror shows its turn: its line swings from where it was to where it will be
		var from := float(m.step)
		var swing := float(posmod(int(m.pending) - int(m.step), 4)) * (1.0 - float(m.turning) / float(Light.TURN_FRAMES))
		var line := Vector2.from_angle((from + swing) * PI / 4.0) * Light.MIRROR_HALF
		var at := _screen(m.x, m.y)
		c.draw_line(at - line, at + line, bone, 2.0)
		c.draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), LIGHT_DARK)
	for sk: Dictionary in l.sockets.values():
		var face: Vector2 = Light.DIRS[int(sk.face)]
		var plate := Vector2(-face.y, face.x) * float(sk.get("half", Light.SOCKET_HALF))
		var at := _screen(sk.x, sk.y)
		c.draw_line(at - plate, at + plate, LIGHT_BEAM if sk.lit else LIGHT_DARK, 3.0)
		if sk.lit:
			# bright glass: a dotted ring round the plate, turning slowly, never blinking
			for i in 8:
				var a := float(i) * TAU / 8.0 + float(tick) / 90.0
				c.draw_rect(Rect2(roundf(at.x + cos(a) * 6.0), roundf(at.y + sin(a) * 6.0), 1.0, 1.0), Color(LIGHT_BEAM, 0.7))


## The machines of the Golden Sanctum, drawn plainly: a shut gate a wall, a lift or a turntable's pad a
## bar, a conveyor a strip with arrows, a piston's warning a bar and its head a block.
func _paint_machines(c: CanvasItem) -> void:
	var ms = game.machines
	for m: Dictionary in ms.list:
		var col := LIGHT_BEAM if m.on else LIGHT_DARK
		match String(m.kind):
			"gate":
				var b: Dictionary = game.blocks[int(m.bi)]
				if not b.open:
					var r: Rect2 = b.rect
					var at := _screen(r.position.x, r.position.y)
					var area := Rect2(at, r.size).intersection(Rect2(Vector2.ZERO, VIEW))
					if art.has("mass"):
						_tile(c, _texture(art.mass.dead.file), area, at)
						if m.on:
							_tile(c, _texture(art.mass.lit.file), area, at, Color(1, 1, 1, 0.8))
					else:
						c.draw_rect(area, INK_YELLOW)  # the debug room has no stone of its own
					c.draw_rect(Rect2(at, Vector2(1.0, r.size.y)), col)
					c.draw_rect(Rect2(at + Vector2(r.size.x - 1.0, 0.0), Vector2(1.0, r.size.y)), col)
					c.draw_rect(Rect2(at, Vector2(r.size.x, 2.0)), col)
			"lift", "turntable":
				for i in (2 if String(m.kind) == "turntable" else 1):
					var r: Rect2 = game.platforms[int(m.pi) + i]
					c.draw_rect(Rect2(_screen(r.position.x, r.position.y), r.size), col)
			"conveyor":
				var from := _screen(m.x, m.y)
				c.draw_rect(Rect2(from, Vector2(m.w, 2)), Color(col, 0.7))
				var step := 8 * (1 if float(m.speed) > 0.0 else -1)
				for x in range(0, int(m.w), 8):
					var px := from.x + x + (game.frame / 4 * step) % 8
					c.draw_rect(Rect2(px, from.y - 1, 2, 1), col)
			"piston":
				if ms.piston_warning(m):
					c.draw_rect(Rect2(_screen(m.x, m.y), Vector2(4 * int(m.dir), m.h)), PALE_YELLOW)
				var head: Rect2 = ms.piston_head(m)
				if head.size.x > 0.0:
					c.draw_rect(Rect2(_screen(head.position.x, head.position.y), head.size), PALE_YELLOW)
					c.draw_rect(Rect2(_screen(head.position.x, head.position.y) + Vector2(1.0, 1.0), head.size - Vector2(2.0, 2.0)), INK_YELLOW)


func _paint_over(c: CanvasItem) -> void:
	for f: Dictionary in fx:
		_sprite(c, f.clip, f.t, _screen(f.pos.x, f.pos.y), 1, 1, RED_MOD if world == "red" else (BLUE_MOD if world == "blue" else Color.WHITE))
	_paint_motes(c)
	FinaleView.paint(self, c, game)
	_paint_lash(c)
	_paint_glints(c)
	_paint_shapes(c)
	_paint_bruises(c)
	_paint_key(c)
	_paint_slash(c)
	if not cut.is_empty():
		# a short slanted red line where her third cut lands
		var o := _screen(cut.x, cut.y)
		var w := maxf(1.0, 5.0 - int(cut.t) * 0.45)
		for i in range(-16, 17, 2):
			c.draw_rect(Rect2(roundf(o.x + i * 1.2 * int(cut.facing) - w / 2.0), o.y - i, roundf(w), 2), RED)
	if game.light != null:
		_paint_machines(c)
		_paint_light(c)
	if game.quiet != null:
		if stage == "yellow" and not game.done:
			_paint_afterlight(c)
		# no card for a world she has finished before: only the dark, and Gray Hollow
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.01, 0.02, clampf((end_t - 20) / 110.0, 0.0, 1.0)))
	elif stage == "gray":
		_paint_end_gray(c)
	elif stage == "red":
		_paint_end_red(c)
	elif stage == "blue":
		_paint_end_blue(c)
	elif stage == "yellow":
		_paint_afterlight(c)
	elif stage == "purple":
		_paint_end_purple(c)
	elif stage == "green":
		_paint_end_green(c)
	elif stage == "orange":
		_paint_end_orange(c)
	elif stage == "final":
		if game.finale.ending == "stay":
			Epilogue.paint_stay_card(self, c, FinaleView.CARD, FinaleView.FADE_IN)
		else:
			FinaleView.paint_end(self, c, game)
			if game.done and Epilogue.STRENGTH.has(game.finale.ending) and end_t > FinaleView.FADE_IN:
				Epilogue.paint_ribbon(self, c, Epilogue.in_order(taken.keys(), game.finale.released), clampf(float(end_t - FinaleView.FADE_IN) / 80.0, 0.0, 1.0))
		if game.done and end_t > FinaleView.CARD:
			var dark: bool = game.finale.ending == "keeper" or game.finale.ending == "ash" or game.finale.ending == "stay"
			_words_at(c, Epilogue.count_line(record), int(VIEW.x / 2.0), 142, bone if dark else ink, 1, 0.6, Color(0, 0, 0, 0))
	else:
		_paint_end_home(c)
	if fade_in > 0:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.0, 0.01, float(fade_in) / 60.0))
	if end_t == 0:
		_paint_hud(c)
	if not said.is_empty():
		# Once begun, a line stays for its whole time. It hangs over whoever said it, or at the
		# nearest edge of the screen near its top once they are out of sight (see _said_at), and it
		# comes and goes by fading.
		# If the stage ends under it, it fades out as the dark comes, before the last card's words.
		var fade := clampf(said.t / 30.0, 0.0, 1.0) * clampf((330 - int(said.t)) / 60.0, 0.0, 1.0) \
			* clampf((250 - end_t) / 60.0, 0.0, 1.0)
		var at := _said_at()
		_words_at(c, said.text, at.x, at.y, bone, 1, fade)
	if game.iris.state == "sob":
		# the edges close in while she weeps: nothing near her, so the eye is held on her
		var vt := smoothstep(0.0, 40.0, float(game.iris.t)) * (1.0 - smoothstep(float(Sim.SOB.down) + float(Sim.SOB.weep) - 20.0, float(Sim.SOB.down) + float(Sim.SOB.weep), float(game.iris.t)))
		for i in 6:
			var w := 6.0 + i * 9.0
			var a := 0.16 * vt * (6 - i) / 6.0
			c.draw_rect(Rect2(0, 0, w, VIEW.y), Color(ink, a))
			c.draw_rect(Rect2(VIEW.x - w, 0, w, VIEW.y), Color(ink, a))
			c.draw_rect(Rect2(0, 0, VIEW.x, w * 0.5), Color(ink, a))
			c.draw_rect(Rect2(0, VIEW.y - w * 0.5, VIEW.x, w * 0.5), Color(ink, a))
	_paint_moon_title(c)
	# while the restart bar is filling, the rows it uses are its own: no title under it
	if title_t > 0 and hold_r <= 8 and not paused:
		var fade := clampf(title_t / 70.0, 0.0, 1.0) * clampf((320 - title_t) / 40.0, 0.0, 1.0)
		# Along the bottom, under her feet: she never passes in front of it. Once she climbs, that
		# strip is no longer bare ground but house fronts and lit windows, so the words stand on
		# a plate of ink that fades with them. Its upper edge thins out over three rows (which are
		# dimmed as a whole too, so that no lit window shines through the gaps), and it starts
		# well above the letters.
		var plate := Color(ink, 0.86 * fade)
		c.draw_rect(Rect2(0, 149, VIEW.x, VIEW.y - 149.0), plate)
		c.draw_rect(Rect2(0, 146, VIEW.x, 3), Color(ink, 0.5 * fade))
		for row in 3:
			for x in range((row * 2) % 4, int(VIEW.x), 4):
				# one pixel in four, then two, then three
				c.draw_rect(Rect2(x, 146 + row, 1, 1), plate)
				if row >= 1:
					c.draw_rect(Rect2((x + 2) % int(VIEW.x), 146 + row, 1, 1), plate)
				if row >= 2:
					c.draw_rect(Rect2((x + 1) % int(VIEW.x), 146 + row, 1, 1), plate)
		var names: Array = STAGE_TITLE[stage]
		_words(c, names[0], 154 if names[1] != "" else 157, bone, 2, fade)
		_words(c, names[1], 171, bone, 1, fade * 0.7)
	if paused:
		_paint_pause(c)
	if hold_r > 8:
		_words(c, "BEGIN THIS STAGE AGAIN", 150, bone, 1, 1.0)
		c.draw_rect(Rect2(109, 161, 102, 5), ink)
		c.draw_rect(Rect2(110, 162, roundf(100.0 * minf(1.0, float(hold_r) / HOLD_TO_RESTART)), 3), bone)


## The game's name over the moon in the sky, in the quiet on the bell tower: it comes in, stays a
## moment and goes again, by how long she has been sitting (`MOON_TITLE`: the frame it begins to
## show, the frame it is whole, the frame it begins to go, the frame it is gone; all well before she
## stands up again). It is drawn from the sit's own count and holds nothing of the rules. The
## letters are ink, one pass, on the pale moon (bone would vanish in it), one word to a row, and
## centered on the moon as the sky has it on screen now (see _paint_back). Nothing she reads is
## there: her marks are in the top left corner, and no one speaks and no key is shown in a sit.
const MOON := Vector2(236, 60)  # the moon's center on the sky's picture (bake-gray.js: mx, my)
const MOON_TITLE := Vector4(50, 110, 230, 330)


func _paint_moon_title(c: CanvasItem) -> void:
	var p := game.iris
	if stage != "gray" or p.state != "sit":
		return
	var t := float(p.t)
	var shown := smoothstep(MOON_TITLE.x, MOON_TITLE.y, t) * (1.0 - smoothstep(MOON_TITLE.z, MOON_TITLE.w, t))
	if shown <= 0.0:
		return
	var at := Vector2(MOON.x - roundf(eye_cam.x * float(art.sky.slide)), MOON.y - roundf(eye_cam.y * 0.1))
	var words := GAME_NAME.split(" ")
	var top := roundi(at.y - (words.size() * 14 + (words.size() - 1) * 6) / 2.0)
	for i in words.size():
		_words_at(c, words[i], roundi(at.x), top + i * 20, ink, 2, shown, Color(ink, 0.0))


## The pause card: everything she can do so far, and the keys that are not part of the play.
func _paint_pause(c: CanvasItem) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.01, 0.02, 0.78))
	_words(c, "PAUSED", 16, bone, 2, 1.0)
	# the shield's answer is J, and once she has the axe J or K
	var answer: String = _key("light") + (" OR " + _key("heavy") if game.has_axe else "")
	var rows := [[_key("aim"), "MOVE, AND AIM"], [_key("jump"), "JUMP, AND ONCE MORE IN THE AIR"],
		[_key("light"), "STRIKE, IN THE AIR TOO"],
		# the Red Kingdom has nothing small enough to lift (yet)
		[_key("up") + "+" + _key("light"), "RISING CUT" if stage == "red" else "RISING CUT, LIFTS SMALL FOES"],
		[_key("down") + "+" + _key("light"), "IN THE AIR, A PLUNGING CUT"],
		[_key("parry"), "SHIELD, THEN %s ANSWERS" % answer],
		["HOLD " + _key("parry"), "GUARD: SLOW, NO ANSWER"],
		[_key("dodge"), "HOP BACK, SLIDE, AIR DASH"]]
	if game.has_axe:
		rows.append([_key("heavy"), "THE AXE, IN THE AIR A CHOP"])
	var more: bool = game.has_blue or game.owns("yellow") or game.owned.size() > 1
	if more:
		# past the first color there is no room for a row to each: the two aimed cuts share one, and so do the color keys
		rows[3] = [_key("up") + " OR " + _key("down") + " + " + _key("light"), "RISING CUT, OR A PLUNGE"]
		rows.remove_at(4)
		if on_pad:
			rows.append(["RIGHT STICK", "COLORS, CLICK FOR GRAY"])
		else:
			var keys := PackedStringArray()
			for hue: String in ["red", "blue", "yellow"]:
				if game.owns(hue):
					keys.append(NAMES[hue][0])
			rows.append([" ".join(keys), "COLORS, TWO AT ONCE MIX" if game.owned.size() > 1 else "COLORS, AGAIN FOR GRAY"])
		if game.owns("yellow"):
			rows.append(["HOLD " + _key("shine"), "THE SHINE: A BEAM, AT HALF SPEED"])
		if not (on_pad and game.light != null and game.owns("yellow")):   # (there the trigger is the shine)
			rows.append(["HOLD " + (_pad_word("LT") if on_pad else "O"), "THE COLOR WHEEL, TIME SLOWS"])
	elif game.has_red and on_pad:
		# the stick only ever puts a color on, and its click takes it off: two rows
		rows.append([_key("red"), "RED"])
		rows.append([_key("gray"), "GRAY"])
	elif game.has_red:
		rows.append([_key("red"), "RED, AND BACK TO GRAY"])
	# the more rows, the closer they sit: ten still end (at 122) above GO ON
	var gap := 11 if rows.size() <= 8 else (10 if rows.size() == 9 else (9 if rows.size() == 10 else 8))
	var y := 34
	for r: Array in rows:
		var w := _words_width(r[0], 1)
		_words_at(c, r[0], 118 - w / 2, y, bone, 1, 1.0)
		_words_at(c, r[1], 128 + _words_width(r[1], 1) / 2, y, bone, 1, 0.6)
		y += gap
	_words(c, "%s  GO ON" % (_pad_word("START") + " OR " + _pad_word("B") if on_pad else "ESC"), 126, bone, 1, 0.9)
	_words(c, "HOLD %s  BEGIN THIS STAGE AGAIN" % (_pad_word("BACK") if on_pad else "R"), 138, bone, 1, 0.6)
	if hold_r > 8:
		return  # the restart bar is filling: it takes the two rows below
	if hold_new > 8:
		_words(c, "NEW GAME: THE SAVE IS ERASED", 154, bone, 1, 1.0)
		c.draw_rect(Rect2(109, 165, 102, 5), ink)
		c.draw_rect(Rect2(110, 166, roundf(100.0 * minf(1.0, float(hold_new) / HOLD_FOR_NEW)), 3), bone)
		return
	var low: Array[String] = []
	if not on_pad:
		low.append("F11  FULL SCREEN")
		low.append("MOUSE  LEFT STRIKES, RIGHT SHIELDS")
	else:
		low.append("CLICK LEFT STICK  FULL SCREEN")
		low.append("%s  RUMBLE: %s" % [_pad_word("RB"), "ON" if rumble else "OFF"])
	# the shapes only matter once a colored blow can come
	if stage == "red" or game.has_red:
		low.append("%s  SHAPES ON COLORED BLOWS: %s" % [_key("shapes"), "ON" if shapes else "OFF"])
	low.append("%s  HOLLOW MODE (3 HITS, NO MENDING): %s" % [_pad_word("X") if on_pad else "H", "ON" if hollow else "OFF"])
	low.append("HOLD %s  NEW GAME" % _key("heavy"))
	var ly := 150
	for line in low:
		_words(c, line, ly, bone, 1, 0.6)
		ly += 11


## Sable teaches by doing, and the game adds no words. Only if Sable has put her down twice in
## the yard and she has never once turned a blow does it show anything: the shield's key over her
## head while the axe is up, faint, and bright from the instant the edge glints until the blow
## lands. Once it has landed a press can no longer help, so nothing shows while she is knocked down.
## 0: nothing shows. 1: the faint key. 2: the bright one.
func _key_cap() -> int:
	if stage != "gray" or game.training != "on" or game.led or int(stuck.get("yard", 0)) < 2 or used.has("parried"):
		return 0
	var f: Sim.Foe = game.sable
	if game.iris.state == "hurt" or (f.state == "strike" and f.t >= int(f.spec.lands)):
		return 0
	if f.state != "windup" and f.state != "strike":
		return 0
	return 2 if f.tolled or f.state == "strike" else 1


func _paint_key(c: CanvasItem) -> void:
	var cap := _key_cap()
	if cap == 0:
		return
	var p := game.iris
	var name := _key("parry")
	var w := _words_width(name, 1)
	var at := _screen(p.x, p.y - 66.0)
	var lit := cap == 2
	var a := 1.0 if lit else 0.4
	c.draw_rect(Rect2(at.x - w / 2 - 4, at.y - 3, w + 8, 13), Color(bone, a))
	c.draw_rect(Rect2(at.x - w / 2 - 3, at.y - 2, w + 6, 11), Color(ink, 1.0 if lit else 0.7))
	_words_at(c, name, int(at.x), int(at.y), bone, 1, a)


## The cue before a blow the shield can turn: a four-pointed glint on the weapon itself, wherever
## the weapon is on each frame the glint lasts (Sable's axe, a husk's knife, a beast's horn, the
## bearer's spearhead). Pale in a world without color, red when the blow is red. Several can show
## at once.
func _paint_glints(c: CanvasItem) -> void:
	for g: Dictionary in glints:
		var f: Sim.Foe = g.who
		if f.state == "dead" or f.state == "gone":
			continue
		var on := _mark_world(f, g.pos)
		# kept whole on the screen even when the weapon is at its edge
		var at := _screen(on.x, on.y).clamp(Vector2(8, 8), VIEW - Vector2(9, 9))
		var col := PALE_RED if stage == "red" else (RED if f.color == "red" else bone)
		var rim := _rim()
		var t := int(g.t)
		var r := 2 + (t if t < 5 else 10 - t)
		var tag := String(g.get("tag", "plain"))
		if tag == "slow":
			# a slow ring that closes: it hangs, and the real cue comes later
			var q := 5 - mini(t, 10) / 3
			c.draw_rect(Rect2(at.x - q - 1, at.y - q - 1, q * 2 + 3, q * 2 + 3), rim)
			c.draw_rect(Rect2(at.x - q, at.y - q, q * 2 + 1, q * 2 + 1), col)
			c.draw_rect(Rect2(at.x - q + 1, at.y - q + 1, q * 2 - 1, q * 2 - 1), rim)
			continue
		if tag == "feint":
			# a thin cross, upright: it is not a blow
			for d in range(-r, r + 1):
				c.draw_rect(Rect2(at.x + d - 1, at.y + d - 1, 3, 3), rim)
			for d in range(-r, r + 1):
				c.draw_rect(Rect2(at.x + d, at.y + d, 1, 1), col)
				c.draw_rect(Rect2(at.x + d, at.y - d, 1, 1), col)
			continue
		# a rim of ink first: a pale glint has to read on a pale horn, a pale bell or pale fog too
		c.draw_rect(Rect2(at.x - r - 1, at.y - 1, r * 2 + 3, 3), rim)
		c.draw_rect(Rect2(at.x - 1, at.y - r - 1, 3, r * 2 + 3), rim)
		if stage == "red":
			# on a red ground a thin rim is not enough: a second ring of ink around the whole glint
			c.draw_rect(Rect2(at.x - r - 2, at.y - 2, r * 2 + 5, 5), rim)
			c.draw_rect(Rect2(at.x - 2, at.y - r - 2, 5, r * 2 + 5), rim)
			c.draw_rect(Rect2(at.x - 1, at.y - 1, 3, 3), col)
		c.draw_rect(Rect2(at.x - r, at.y, r * 2 + 1, 1), col)
		c.draw_rect(Rect2(at.x, at.y - r, 1, r * 2 + 1), col)
		if r > 3:
			c.draw_rect(Rect2(at.x - 1, at.y - 1, 3, 3), Color.WHITE)
			c.draw_rect(Rect2(at.x - 2, at.y, 5, 1), Color.WHITE)
			c.draw_rect(Rect2(at.x, at.y - 2, 1, 5), Color.WHITE)


## The warning before the cloth runs: a pale line along the ground, from the bearer's feet out to
## where the cloth will reach. It runs out in a fifth of a second and then stays until the cloth
## has passed over it. No shield turns the cloth, so this says "leave the ground", and a line on
## the ground is nothing like the glint that says "shield".
func _paint_lash(c: CanvasItem) -> void:
	if lash < 0:
		return
	var b: Sim.Foe = game.bearer
	var reach := float(b.spec.sweep_reach)
	var near := 10.0  # the cloth itself starts this far in front of the bearer
	var far := near + (reach - near) * clampf(lash / 12.0, 0.0, 1.0)
	if b.state == "sweep":
		# the cloth is running out over the line: what it has passed warns of nothing any more
		near += (reach - near) * clampf((b.t - 2) / 9.0, 0.0, 1.0)
	# it follows the bearer round for as long as the bearer still turns, and stops at a wall
	var span := _surface_span(b.x, b.y)
	var x0 := clampf(b.x + b.facing * near, span.x, span.y)
	var x1 := clampf(b.x + b.facing * far, span.x, span.y)
	var width := roundf(absf(x1 - x0))
	if width < 1.0:
		return
	var at := _screen(minf(x0, x1), b.y)
	if stage == "red":
		# pale on a red ground needs ink on both sides of it
		c.draw_rect(Rect2(at.x - 1, at.y - 3, width + 2, 1), INK_RED)
		c.draw_rect(Rect2(at.x - 1, at.y - 2, width + 2, 4), INK_RED)
		c.draw_rect(Rect2(at.x, at.y - 1, width, 2), PALE_RED)
		return
	c.draw_rect(Rect2(at.x, at.y - 1, width, 2), bone)
	c.draw_rect(Rect2(at.x, at.y + 1, width, 1), ink)


## A purple bruise: a violet mark on the foe's body with a pale core and a dark rim, so that it reads on a violet
## foe. (Placeholder: the bake gives it its own picture.)
func _paint_bruises(c: CanvasItem) -> void:
	for f: Sim.Foe in game.foes:
		if f.bruise <= 0 or f.state == "dead" or f.state == "gone":
			continue
		var o := _screen(f.x, f.y - float(f.spec.tall) * 0.55)
		var fade := 1.0 if f.bruise > 40 or (tick / 4) % 2 == 0 else 0.4   # it blinks as it is about to go
		c.draw_rect(Rect2(o.x - 4, o.y - 3, 8, 6), Color(0.1, 0.03, 0.2, fade))
		c.draw_rect(Rect2(o.x - 3, o.y - 2, 6, 4), Color(0.58, 0.28, 0.88, fade))
		c.draw_rect(Rect2(o.x - 1, o.y - 1, 2, 2), Color(0.93, 0.85, 1.0, fade))


## With shapes on, every blow that carries a color is marked over the head of whoever readies it
## or delivers it, for as long as they do, and the mark is kept on the screen.
func _paint_shapes(c: CanvasItem) -> void:
	if not shapes:
		return
	for f: Sim.Foe in game.foes:
		if f.color == "" or f.state == "dead" or f.state == "gone" or not _threatens(f):
			continue
		var pose := _foe_pose(f)
		if pose.is_empty() and f.kind != "chromarch":
			continue
		# its head is where its eye is, in the picture it has now (the last keeper's is its full height)
		var head := Vector2(0.0, -float(f.spec.tall))
		if not pose.is_empty():
			var d: Dictionary = atlas.clips[pose[0]]
			if d.has("eye"):
				var e: Array = d.eye[clampi(pose[1], 0, int(d.n) - 1)]
				head = Vector2(float(e[0]), float(e[1]))
		var top := _screen(f.x + f.facing * head.x, f.y + minf(head.y - 17.0, -float(f.spec.tall) - 11.0))
		_shape(c, top.clamp(Vector2(6, 3), VIEW - Vector2(7, 9)), f.color)


## The shape that stands for a color. Each color has its own (red a triangle, point down; blue a
## diamond), so a blow can be read without telling the hues apart. A color not listed here takes
## the next shape from the set by its name, the same one every time. A blow's is pale with a dark rim and
## a heart of the color, so that it reads on the red cloth, on the fog and on ink alike. `top` is
## the middle of its upper edge.
const SHAPE_ROWS := {
	"triangle": [4, 3, 2, 1, 0], "diamond": [0, 1, 2, 1, 0], "square": [2, 2, 2, 2, 2],
	"disc": [1, 2, 2, 2, 1], "plus": [0, 0, 3, 0, 0], "wedge": [0, 1, 2, 3, 4],
	"hourglass": [3, 2, 0, 2, 3], "jar": [1, 1, 3, 3, 3], "arrow": [0, 2, 4, 0, 0],
	"foot": [0, 0, 0, 3, 3], "star": [0, 3, 0, 3, 0], "tee": [3, 3, 0, 0, 0],
}
const SHAPE_OF := {"red": "triangle", "blue": "diamond", "yellow": "square", "green": "disc", "orange": "plus", "purple": "wedge",
	"vermilion": "hourglass", "amber": "jar", "lime": "arrow", "teal": "foot", "indigo": "star", "magenta": "tee"}


func _shape_name(color: String) -> String:
	if SHAPE_OF.has(color):
		return SHAPE_OF[color]
	var names: Array = SHAPE_ROWS.keys()
	return names[absi(color.hash()) % names.size()]


## The pitch of the cue's glint for a blow of this color: gray keeps the plain one.
func _tone(color: String) -> float:
	if color == "":
		return 1.7
	return {"red": 1.35, "blue": 2.05, "yellow": 2.4, "green": 1.1, "orange": 1.55, "purple": 0.9}.get(color, 1.0 + float(absi(color.hash()) % 14) * 0.1)


## `fill` draws it in a color of its own; a blow's is pale.
func _shape(c: CanvasItem, top: Vector2, color: String, fill := Color.TRANSPARENT) -> void:
	var tint := RED if color == "red" else bone
	var pale := PALE_RED if stage == "red" else bone
	if fill.a > 0.0:
		tint = fill
		pale = fill
	var rows: Array = SHAPE_ROWS[_shape_name(color)]
	for row in 5:
		var half := int(rows[row])
		c.draw_rect(Rect2(top.x - half - 1, top.y + row - 1, half * 2 + 3, 3), _rim())
	for row in 5:
		var half := int(rows[row])
		c.draw_rect(Rect2(top.x - half, top.y + row, half * 2 + 1, 1), pale)
	c.draw_rect(Rect2(top.x - 1, top.y + 1, 3, 1), tint)
	c.draw_rect(Rect2(top.x, top.y + 2, 1, 1), tint)


func _paint_motes(c: CanvasItem) -> void:
	var eye := eye_trail[0] if not eye_trail.is_empty() else Vector2(game.iris.x, game.iris.y - 40.0)
	for m: Dictionary in motes:
		var u := float(m.t) / float(m.life)
		if m.has("to"):
			# The red on its way to her eye: two pixels across and at full strength the whole way,
			# until it arrives. It gathers speed as it is drawn in, and it sags under its own
			# weight: never by so much that it would have to climb again to reach her.
			var from: Vector2 = m.from
			var way := lerpf(u, u * u, 0.6)
			var sag := minf(float(m.sag), maxf(0.0, eye.y - from.y) / PI)
			var red_at := from.lerp(eye, way) + Vector2(0.0, sag * sin(way * PI))
			var o := _screen(red_at.x, red_at.y)
			if stage == "red":
				# a drop of the red on a red field: a rim of ink, the red, and a pale spark in it
				c.draw_rect(Rect2(o.x - 2, o.y - 2, 4, 4), INK_RED)
				c.draw_rect(Rect2(o.x - 1, o.y - 1, 2, 2), m.color)
				c.draw_rect(Rect2(o.x - 1, o.y - 1, 1, 1), PALE_RED)
			else:
				c.draw_rect(Rect2(o.x - 1, o.y - 1, 2, 2), m.color)
			continue
		var s := _screen(m.pos.x, m.pos.y)
		var col: Color = m.color
		if m.has("grit"):
			# a pebble: two pixels on a dark foot, so it reads on a pale floor and a dark one alike
			c.draw_rect(Rect2(s.x - 1, s.y - 1, 4, 4), Color(_rim(), col.a))
			c.draw_rect(Rect2(s.x, s.y, 2, 2), col)
			continue
		c.draw_rect(Rect2(s.x, s.y, 1, 1), Color(col, col.a * (1.0 if u < 0.6 else 1.0 - (u - 0.6) / 0.4)))


func _paint_slash(c: CanvasItem) -> void:
	if slash_t < 0 or slash_t >= 20:
		return
	# the whole screen for an instant, then one line through where Sable stood
	if slash_t < 4:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(RED, [0.85, 0.5, 0.28, 0.12][slash_t]))
	var o := _screen(slash_at.x, slash_at.y)
	var w := maxf(0.0, 13.0 - slash_t * 0.75)
	var reach := 80.0 + slash_t * 90.0
	for y in range(0, int(VIEW.y), 2):
		if float(y) > reach:
			break
		var x := o.x + (o.y - float(y)) * 1.7
		c.draw_rect(Rect2(roundf(x - w / 2.0), y, maxf(1.0, roundf(w)), 2), RED)


## Where the first drop of red is: under the last tree, then rising in front of her, then going
## on ahead of her, the way she will follow.
func _drop_at() -> Vector2:
	var rest := Vector2(game.spark_x, game.ground - 12.0 + roundf(sin(tick / 22.0) * 1.5))
	if end_t == 0:
		return rest
	var p := game.iris
	var held := Vector2(p.x + p.facing * 12.0, p.y - 40.0)
	if end_t < 70:
		return rest.lerp(held, smoothstep(0.0, 1.0, end_t / 70.0))
	if end_t < 330:
		return held + Vector2(0, roundf(sin(end_t / 20.0) * 1.5))
	return held + Vector2(pow((end_t - 330) / 60.0, 2.0) * 60.0, -(end_t - 330) * 0.08)


func _paint_end_gray(c: CanvasItem) -> void:
	# everything goes dark except the one drop of color
	if end_t > 90:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.01, 0.02, clampf((end_t - 90) / 170.0, 0.0, 1.0)))
	_paint_eye(c)
	if game.spark_live:
		var d := _drop_at()
		var s := _screen(d.x, d.y)
		c.draw_rect(Rect2(s.x, s.y - 3, 1, 2), RED)
		c.draw_rect(Rect2(s.x - 1, s.y - 1, 3, 2), RED)
		c.draw_rect(Rect2(s.x, s.y + 1, 1, 1), RED)
		c.draw_rect(Rect2(s.x - 1, s.y - 1, 1, 1), Color("ff9088"))
	if end_t > 300:
		_words(c, "GRAY HOLLOW", 58, bone, 2, clampf((end_t - 300) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0))
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0))


func _paint_end_red(c: CanvasItem) -> void:
	# the dark comes, her red eye alone in it, and the kingdom's name; then the way home
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.0, 0.01, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	_paint_eye(c)
	if end_t > 250:
		_words(c, "THE RED KINGDOM", 58, bone, 2, clampf((end_t - 250) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0))
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0))


## The ferry has pushed off: the dusk goes dark, her eye alone in it, and the Hospice's name in its own purple.
func _paint_end_purple(c: CanvasItem) -> void:
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.0, 0.04, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	_paint_eye(c)
	if end_t > 250:
		var a := clampf((end_t - 250) / 60.0, 0.0, 1.0)
		_words(c, "THE VIOLET HOSPICE", 58, PURPLE_DROP, 2, a)
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0))


## She has walked out over the last cliff: the dark, her eye alone in it, and the Overgrowth's name in its own green.
func _paint_end_green(c: CanvasItem) -> void:
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.0, 0.03, 0.01, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	_paint_eye(c)
	if end_t > 250:
		var a := clampf((end_t - 250) / 60.0, 0.0, 1.0)
		_words(c, "THE VERDANT OVERGROWTH", 58, GREEN_DROP, 2, a)
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0))


## She has walked out of the Hearthwarden's hall: the dark, her eye alone in it, and the Hearth's name in its own orange.
func _paint_end_orange(c: CanvasItem) -> void:
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.04, 0.015, 0.0, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	_paint_eye(c)
	if end_t > 250:
		var a := clampf((end_t - 250) / 60.0, 0.0, 1.0)
		_words(c, "THE EMBER HEARTH", 58, ORANGE_SPARK, 2, a)
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0))


func _paint_end_blue(c: CanvasItem) -> void:
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.0, 0.01, 0.03, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	if end_t > 250:
		var a := clampf((end_t - 250) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0)
		_words(c, "THE DROWNED CATHEDRAL", 58, BLUE, 2, a)
		_words(c, "ANY KEY", 156, bone, 1, 0.5 * clampf((end_t - 340) / 60.0, 0.0, 1.0) * clampf((620 - end_t) / 50.0, 0.0, 1.0))


## The walk home ends with nothing said: she has stopped beside the red cloth, and the cloth moves in
## the wind. After a while the dark comes, and the last card.
func _paint_end_home(c: CanvasItem) -> void:
	if game.hub != null:
		# the hub has no card: a way out takes her into the dark and the next world's own beginning
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.01, 0.02, clampf((end_t - 20) / 110.0, 0.0, 1.0)))
		return
	if end_t > HOME_QUIET:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.01, 0.01, 0.02, clampf((end_t - HOME_QUIET) / 170.0, 0.0, 1.0)))
	if end_t > HOME_QUIET + 60:
		_words(c, "RED HAS COME BACK", 80, RED, 2, clampf((end_t - HOME_QUIET - 60) / 60.0, 0.0, 1.0))
	if end_t > HOME_CARD:
		_words(c, "%s  GO ON" % (_pad_word("START") if on_pad else "R"), 156, bone, 1, 0.8 * clampf((end_t - HOME_CARD) / 60.0, 0.0, 1.0))


## The Verdant Overgrowth, as flat placeholders until its pictures are baked: dark soil and moss-dark cliffs with a
## pale slick face, seeds at their feet (a drop of blue for the water, a drop of gold for the light, a shoot once
## both have come), the vines up the faces, the Gardener's brambles and her last bed.
## The world's lingering survivor, in the color of their people.
func _paint_survivors_here(c: CanvasItem) -> void:
	if stage == "home" or game.survivors == null:
		return
	var tint: Color = Colors.rgb(stage) if Colors.has_color(stage) else bone
	for s: Dictionary in game.survivors.here:
		_paint_survivor(c, float(s.x), tint, String(s.id))


## A survivor, as a placeholder: a hooded figure with a pale eye and a small lamp in their hand, in the color of their
## people. Stooped and still, turned toward her; it breathes.
func _paint_survivor(c: CanvasItem, x: float, tint: Color, id: String) -> void:
	PropsArt.survivor(self, c, _screen(x, game.stand_y(x)), id, 1 if game.iris.x > x else -1, tint)


## The ropes over the Overgrowth's gaps: a branch always, and the rope while its vine holds (swing.gd). Whoever
## is swinging hangs on it, so it is drawn to her hands.
func _paint_swings(c: CanvasItem, moss: Color) -> void:
	var sw: Swinger = game.swinger
	for i in sw.ropes.size():
		var r: Dictionary = sw.ropes[i]
		var a := _screen(float(r.x), float(r.y))
		c.draw_rect(Rect2(a.x - 14.0, a.y - 3.0, 28, 3), Color("0a1c0e"))
		c.draw_rect(Rect2(a.x - 14.0, a.y - 3.0, 28, 1), moss)
		if not sw.hangs(r):
			continue
		var v: Dictionary = game.vine_of(String(r.id))
		var fade := 1.0 if int(v.t) < Sim.VINE_LIFE - Sim.VINE_WITHER else 0.45 + 0.4 * sin(int(v.t) * 0.5)
		var end := a + Vector2(0.0, float(r.len))
		if sw.rope_i == i:
			end = _screen(sw.hands(r).x, sw.hands(r).y)
		for k in 16:
			var f := float(k) / 15.0
			c.draw_rect(Rect2(a.lerp(end, f), Vector2(2, 3)), Color(GREEN_DROP if k % 3 else moss, 0.9 * fade))


func _paint_green(c: CanvasItem) -> void:
	var soil := Color("0d2412")
	var moss := Color("2f6b3a")
	var baked := WorldArt.has_art("green", atlas)   # the blocks, ground and pits are in the baked level
	if baked:
		WorldArt.paint_level(self, c)
	for b: Dictionary in game.blocks:
		if baked:
			break
		var r: Rect2 = b.rect
		var tl := _screen(r.position.x, r.position.y)
		if tl.x > 330.0 or tl.x + r.size.x < -10.0:
			continue
		c.draw_rect(Rect2(tl, r.size), Color("0a1c0e") if b.kind == "plateau" else Color("183b20"))
		if b.kind == "plateau":
			c.draw_rect(Rect2(tl.x, tl.y, r.size.x, 2), moss)
		else:
			c.draw_rect(Rect2(tl.x + r.size.x - 1.0, tl.y, 1, r.size.y), Color(bone, 0.35))   # the slick face
	var g0 := _screen(0.0, game.ground)
	if not baked:
		c.draw_rect(Rect2(0, g0.y, 330, 400), soil)
		c.draw_rect(Rect2(0, g0.y, 330, 2), moss)
	for p: Array in game.pits:
		if baked:
			break
		var a := _screen(float(p[0]), game.ground)
		c.draw_rect(Rect2(a.x, a.y, float(p[1]) - float(p[0]), 400), Color("020702"))
	for v: Dictionary in game.vines:
		MovingArt.paint_vine(self, c, v, moss, GREEN_DROP)
	_paint_swings(c, moss)
	for s: Dictionary in game.survivors.here:
		_paint_survivor(c, float(s.x), GREEN_DROP, String(s.id))
	for sd: Dictionary in game.seeds:
		MovingArt.paint_seed(self, c, sd, Color("2a1a0c"), BLUE, GOLD)
	var bed := _screen(game.bed_x - 18.0, game.ground)
	c.draw_rect(Rect2(bed.x, bed.y - 6.0, 36, 6), Color("1d4a27"))
	c.draw_rect(Rect2(bed.x, bed.y - 6.0, 36, 1), Color(GREEN_DROP, 0.6 if game.gardener_done else 0.25))
	for h: Dictionary in game.hazards:
		var t := int(h.t)
		var o := _screen(float(h.x) - Sim.LINEN_HALF, game.ground)
		var w := Sim.LINEN_HALF * 2.0
		if t < Sim.LINEN_DROP:
			c.draw_rect(Rect2(o.x, o.y - 2.0, w, 2), Color(GREEN_DROP, 0.3 + 0.5 * float(t) / float(Sim.LINEN_DROP)))
		else:
			for k in 6:
				c.draw_rect(Rect2(o.x + k * w / 6.0, o.y - 20.0 - (k % 2) * 8.0, 2, 28), Color("7fe08a"))


## The Golden Sanctum after the Keeper: the roof open to the daylight, green's half-gate beside the road's end, the
## lamplighter waiting there, and when the road is walked, the dark, the kingdom's name and the last card.
func _paint_afterlight(c: CanvasItem) -> void:
	if day_t >= 0:
		# the daylight comes in softly: a warm wash that never goes past a tenth, and a few pale shafts down from the roof
		var a := 0.10 * smoothstep(0.0, 120.0, float(day_t)) * (1.0 - clampf((end_t - 40) / 120.0, 0.0, 1.0))
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(1.0, 0.95, 0.7, a))
	if game.light != null and level.has("green"):
		var gr: Dictionary = level.green
		var door := _screen(float(gr.x), game.ground_of_exit())
		var yl: bool = game.light.is_lit("s_gy")
		var bl: bool = game.light.is_lit("s_gb")
		# the door: a frame, two lenses (the yellow one lit once her shine has found it), and a seam that stays shut
		c.draw_rect(Rect2(door.x - 12, door.y - 84, 24, 84), Color(LIGHT_DARK, 0.9), false, 1.0)
		if not game.green_open():
			c.draw_line(Vector2(door.x, door.y - 84), Vector2(door.x, door.y), Color(LIGHT_DARK, 0.9), 1.0)
		c.draw_circle(door + Vector2(0, -24), 4.0, LIGHT_BEAM if yl else LIGHT_DARK)
		c.draw_circle(door + Vector2(0, -66), 4.0, Color(0.55, 0.7, 1.0) if bl else Color(0.2, 0.25, 0.35))
	if level.has("green"):
		# the lamplighter on the road's end, with her hand mirror
		var lp := _screen(game.exit_x + 70.0, game.ground_of_exit())
		c.draw_line(lp, lp + Vector2(0, -26), bone, 1.0)
		c.draw_circle(lp + Vector2(0, -30), 3.0, bone)
		c.draw_line(lp + Vector2(0, -20), lp + Vector2(-10, -26), bone, 1.0)
		if flash_t >= 0 and flash_t < 24:
			c.draw_arc(lp + Vector2(-12, -27), 4.0 + flash_t * 0.4, 0.0, TAU, 16, Color(1.0, 0.97, 0.7, 1.0 - flash_t / 24.0), 1.0)
	# the end
	if end_t > 60:
		c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(0.02, 0.015, 0.0, clampf((end_t - 60) / 180.0, 0.0, 1.0)))
	_paint_eye(c)
	if end_t > 250:
		_words(c, "THE GOLDEN SANCTUM", 58, bone, 2, clampf((end_t - 250) / 60.0, 0.0, 1.0))
	if end_t > 400:
		_words(c, "YELLOW HAS COME BACK", 80, GOLD, 2, clampf((end_t - 400) / 60.0, 0.0, 1.0))
	if end_t > YELLOW_CARD:
		_words(c, "%s  GO ON" % (_pad_word("START") if on_pad else "R"), 156, bone, 1, 0.8 * clampf((end_t - YELLOW_CARD) / 60.0, 0.0, 1.0))


func _paint_eye(c: CanvasItem) -> void:
	var p := game.iris
	if (p.state == "dead" and p.t > 30) or eye_trail.is_empty():
		return
	if end_t == 0 and p.safe > 12 and p.state != "hurt" and p.state != "shove" and tick % 6 < 3:
		return  # she is blinking after a blow: the eye goes with her
	var color := _eye_color()
	# the trail: her eye's light lingers where it has been
	for i in range(eye_trail.size() - 1, 0, -1):
		var at := _screen(eye_trail[i].x, eye_trail[i].y)
		var strength := 1.0 - float(i) / eye_trail.size()
		if color == Color.BLACK:
			continue
		c.draw_rect(Rect2(at.x - (1 if i < 3 else 0), at.y, 2 if i < 3 else 1, 1), Color(color, strength * 0.7))
	# the bead itself sits on her picture, wherever that has been set down
	var e := _eye_screen(_drawn_facing())
	# every stance has to read at a glance: a dark socket for the light ones, a pale rim for black,
	# a glow for a color
	var rim := Color(ink, 0.9)
	if color == Color.BLACK:
		rim = bone
	else:
		# a little of its light on what is around it
		c.draw_circle(e, 2.7, Color(color, 0.16), true, -1.0, true)
	c.draw_circle(e, 1.75, rim, true, -1.0, true)
	c.draw_circle(e, 1.3, color, true, -1.0, true)
	c.draw_circle(e + Vector2(-0.45, -0.5), 0.4, Color(1, 1, 1, 0.75) if color != Color.WHITE else Color(0.7, 0.7, 0.75), true, -1.0, true)


func _paint_hud(c: CanvasItem) -> void:
	# five marks, or six: how many blows she can still take
	for i in game.max_hp():
		var r := Rect2(6 + i * 7, 6, 5, 5)
		c.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), ink)
		if i < game.iris.hp:
			c.draw_rect(r, bone)
		else:
			c.draw_rect(r, Color(bone, 0.25))
			c.draw_rect(Rect2(r.position + Vector2(1, 1), r.size - Vector2(2, 2)), ink)
	# and how close the next mended one is: three clean parries
	for i in game.heal_count:
		c.draw_rect(Rect2(6 + i * 3, 13, 2, 1), bone)
	# the guard: a thin bar, only drawn while it is up or has not mended
	var gb: float = game.iris.guard_bar / float(Sim.GUARD_BAR.max)
	if game.iris.state == "guard" or gb < 0.999:
		var w := 33.0
		c.draw_rect(Rect2(6, 16, w + 2, 4), ink)
		c.draw_rect(Rect2(7, 17, w, 2), Color(bone, 0.2))
		c.draw_rect(Rect2(7, 17, w * gb, 2), bone if gb > 0.34 else Color(1.0, 0.6, 0.45))
	_paint_ring(c)
	var hint := _hint()
	if hint != "" and hold_r <= 8:
		_words(c, hint, 166, bone, 1, 0.85)


## The color ring: twelve marks round a circle, red at the top, shown for a moment after a color is
## asked for and while a color key or the stick is down. A mark is bright if she owns the color, dim
## if not; the one she wears has a frame, and the slot the stick points at is larger. (Placeholder
## look: a plain drawing the art can replace.)
## The wheel, while it is held: a larger ring in the middle of the screen, the aimed slot lifted,
## the four favorites listed on the left with the number that wears each.
func _paint_wheel(c: CanvasItem) -> void:
	var mid := Vector2(VIEW.x / 2.0, 78.0)
	c.draw_rect(Rect2(Vector2.ZERO, VIEW), Color(ink, 0.35))
	c.draw_rect(Rect2(mid - Vector2(40, 40), Vector2(80, 80)), Color(ink, 0.7))
	var worn := Colors.slot_of(game.iris.stance)
	for i in Colors.SLOTS:
		var id := Colors.id_at(i)
		var at := mid + Vector2.from_angle(deg_to_rad(i * Colors.SLOT_DEG - 90.0)) * 30.0
		var size := 11.0 if i == wheel.hover else (7.0 if Colors.is_primary(id) else 5.0)
		var col := Colors.rgb(id)
		col = col if game.owns(id) else Color(col, 0.2)
		var r := Rect2((at - Vector2(size, size) / 2.0).round(), Vector2(size, size))
		c.draw_rect(r, col)
		if i == worn:
			c.draw_rect(r.grow(1.0), bone, false)
	if wheel.hover >= 0:
		var name: String = String(Colors.row(Colors.id_at(wheel.hover)).get("name", ""))
		_words_at(c, name if game.owns(Colors.id_at(wheel.hover)) else name + "  LOCKED", int(mid.x), int(mid.y) - 3, bone, 1, 1.0)
	var y := 60
	for n in ColorWheel.FAVORITES:
		var id := String(wheel.favorites[n])
		var col := Colors.rgb(id) if id != "" else Color(bone, 0.3)
		c.draw_rect(Rect2(10, y, 7, 7), col if (id == "" or game.owns(id)) else Color(col, 0.25))
		# on a pad the four are the d-pad's ways, clockwise from up
		var mark: String = ["UP", "RIGHT", "DOWN", "LEFT"][n] if on_pad else str(n + 1)
		_words_at(c, mark, 22 + _words_width(mark, 1) / 2, y, bone, 1, 0.8)
		y += 11
	var keys := "Q E OR STICK  AIM     1-4  FAVORITE     SHIFT 1-4  STORE"
	if on_pad:
		keys = "STICK  AIM     D-PAD  FAVORITE     %s + D-PAD  STORE" % _pad_word("LB")
	_words(c, keys, 150, bone, 1, 0.7)


func _paint_ring(c: CanvasItem) -> void:
	if wheel.open:
		_paint_wheel(c)
		return
	if ring_t <= 0 or game.owned.is_empty():
		return
	var mid := Vector2(VIEW.x - 24.0, 26.0)
	var worn := Colors.slot_of(game.iris.stance)
	var aimed := color_in.slot()
	var fade := clampf(float(ring_t) / 20.0, 0.0, 1.0)
	c.draw_rect(Rect2(mid - Vector2(19, 19), Vector2(38, 38)), Color(ink, 0.55 * fade))
	for i in Colors.SLOTS:
		var id := Colors.id_at(i)
		var at := mid + Vector2.from_angle(deg_to_rad(i * Colors.SLOT_DEG - 90.0)) * 13.0
		var size := 5.0 if i == aimed else (3.0 if Colors.is_primary(id) else 2.0)
		var col := Colors.rgb(id)
		col = Color(col, fade) if game.owns(id) else Color(col, 0.2 * fade)
		var r := Rect2((at - Vector2(size, size) / 2.0).round(), Vector2(size, size))
		c.draw_rect(r, col)
		if i == worn:
			c.draw_rect(r.grow(1.0), Color(bone, fade), false)


# ---------------------------------------------------------------- prompts

func _key(action: String) -> String:
	return _pad_word(NAMES[action][1]) if on_pad else String(NAMES[action][0])


## A controller button's name (given as an Xbox pad's) on the pad in her hands.
func _pad_word(xbox_name: String) -> String:
	return Pad.word(xbox_name, pad_family)


## Nothing is spelled out unless she is plainly stuck at the very thing a prompt is about. So every
## prompt has a count of its own in `stuck`, and each count rises only on a failure at that thing:
##   move    frames standing where the stage begins, never having moved, once the title has gone
##   jump    frames pushing at a wall on foot, never having jumped
##   double  jumps a wall has sent back that two jumps would clear (one and a vault would not), a
##           second jump never yet made
##   cling   jumps a wall too tall for two and a vault has sent back, a wall never yet kicked off
##   light   frames within a few steps of a foe, never having struck
##   cuts    sword cuts landed with the axe on her back and never yet swung (counted in _react)
##   gate    frames pushing or cutting at the sealed gate with the red already hers
##   bolts   blows taken from bolts (counted in _react)
##   yard    times Sable has put her down (counted in _react; _paint_key shows it)
func _count_stuck() -> void:
	var p := game.iris
	near_foe = false
	for f: Sim.Foe in game.foes:
		if f.state != "dead" and f.state != "gone" and f.kind != "sable" and absf(f.x - p.x) < 90.0 and absf(f.y - p.y) < 40.0:
			near_foe = true
	var cases := {
		"move": not used.has("move") and title_t == 0 and absf(p.x - began_x) < 1.0,
		"jump": not used.has("jump") and p.on_ground and p.wall != 0,
		"light": not used.has("light") and near_foe,
	}
	for k: String in cases:
		stuck[k] = int(stuck.get(k, 0)) + 1 if cases[k] else 0
	_count_leaps()
	_count_gate()


## Watches the jump she is in for a wall, and keeps the two counts of jumps that walls have sent
## back. A count belongs to one wall: it is forgotten when she has the trick, when she is up
## that wall, or when she has walked away from it.
func _count_leaps() -> void:
	var p := game.iris
	if p.on_ground:
		stood_y = p.y
		if not leap.is_empty() and p.y < float(leap.y) - 0.5:
			leap = {}  # she is up on something higher than she left: no wall sent that jump back
	elif not leap.is_empty() and p.wall != 0:
		# she is against a wall in the air: note the tallest she meets (a gate gives no hold, and is no wall to climb)
		for i in game.solids.size():
			var s := game.solids[i]
			var face := s.position.x - Sim.HALF if p.wall == 1 else s.end.x + Sim.HALF
			if not game.smooth[i] and absf(p.x - face) < 0.6 and p.y > s.position.y and p.y - Sim.TALL < s.end.y \
					and s.position.y < float(leap.top):
				leap.top = s.position.y
				leap.x = s.position.x if p.wall == 1 else s.end.x
	for kind: String in ["double", "cling"]:
		if failed.has(kind):
			var w: Dictionary = failed[kind]
			if used.has(kind) or absf(p.x - float(w.x)) > 110.0 or (p.on_ground and p.y <= float(w.top) + 0.5):
				failed.erase(kind)
		stuck[kind] = int(failed[kind].n) if failed.has(kind) else 0


## She has landed. If the jump met a wall and she has come down no higher than she left, the wall
## sent her back: by how far its top was above the floor she left, it is a wall for two jumps
## ("double") or one that has to be kicked up ("cling"). A wall one jump and a vault clear counts for
## nothing.
func _leap_ended() -> void:
	if leap.is_empty():
		return
	var p := game.iris
	var top: float = leap.top
	if p.state != "dead" and top < INF and p.y >= float(leap.y) - 2.0:
		# a wall that a jump and a vault clear needs no second jump, and one that two jumps and a
		# vault clear needs no kick
		var need := float(leap.y) - top
		var kind := "cling" if need > two_jumps + VAULT_REACH else ("double" if need > one_jump + VAULT_REACH else "")
		if kind != "" and not used.has(kind):
			var w: Dictionary = failed.get(kind, {})
			if w.is_empty() or absf(float(w.x) - float(leap.x)) > 0.5:
				w = {"x": leap.x, "top": top, "n": 0}
			w.n = int(w.n) + 1
			failed[kind] = w
	leap = {}


## The sealed gate, once the red is hers: frames spent pushing at it or cutting at it while it
## stays shut. Walking away from it starts the count again.
func _count_gate() -> void:
	var p := game.iris
	var at_it := false
	if stage == "red" and game.has_red:
		for s: Dictionary in game.seals:
			var ahead := float(s.x) - p.x
			if not s.open and int(s.block) >= 0 and ahead > -4.0 and ahead < 80.0:
				at_it = true
	if not at_it:
		stuck["gate"] = 0
	elif p.wall == 1 or p.state == "light" or p.state == "heavy":
		stuck["gate"] = int(stuck.get("gate", 0)) + 1


## Whether a bolt in the air can still strike her: it has not been turned, it flies toward her at
## her height, it has the range left, and no wall stands between.
func _bolt_coming() -> bool:
	var p := game.iris
	for b: Sim.Bolt in game.bolts:
		if b.turned or (p.x - b.x) * b.vx <= 0.0 or b.y <= p.y - 42.0 or b.y >= p.y - 2.0:
			continue
		if absf(p.x - b.x) > 380.0 - absf(b.x - b.from_x):
			continue
		var clear := true
		for s in game.solids:
			if b.y >= s.position.y and b.y < s.end.y and s.end.x > minf(b.x, p.x) and s.position.x < maxf(b.x, p.x):
				clear = false
		if clear:
			return true
	return false


## The one thing worth telling her right now, or nothing. Never while the game itself is walking
## her somewhere or she kneels: there is nothing for her to press then.
func _hint() -> String:
	var p := game.iris
	if game.done or game.led or p.state == "pickup" or p.state == "take" or p.state == "sit" or p.state == "dead" or title_t > 0 or stage == "home":
		return ""
	# Sable teaches by doing: no words in the yard, whatever else is stuck there (see _paint_key
	# for the one thing it may show)
	if stage == "gray" and (game.training == "on" or game.training == "intro"):
		return ""
	if stage == "gray" and (game.training == "quiet" or (game.training == "over" and not game.has_axe)):
		return ""  # the quiet
	if game.finale.skip:
		return ""  # only looking at the endings (--at=stand): she is standing still on purpose
	if int(stuck.get("move", 0)) > 240:
		return "%s  MOVE" % _key("move")
	if int(stuck.get("jump", 0)) > 50:
		return "%s  JUMP" % _key("jump")
	if int(stuck.get("cling", 0)) >= 2:
		return "HOLD TOWARD THE WALL.  %s KICKS OFF IT" % _key("jump")
	if int(stuck.get("double", 0)) >= 2:
		return "%s AGAIN IN THE AIR" % _key("jump")
	var released_now: bool = stage == "final" and game.finale.mode == "release"   # nothing left to cut
	if int(stuck.get("light", 0)) > 150 and not released_now:
		return "%s  STRIKE" % _key("light")
	# six cuts is a whole husk cut down by the sword alone: shown beside the next thing to cut
	if stage == "gray" and game.has_axe and not used.has("heavy") and near_foe and int(stuck.get("cuts", 0)) >= 6:
		return "%s  THE AXE.  %s THEN %s FLOWS STRAIGHT INTO IT" % [_key("heavy"), _key("light"), _key("heavy")]
	if stage == "red":
		if int(stuck.get("gate", 0)) > 120:
			return "IN RED, THE THIRD CUT OPENS WHAT IS SEALED"
		# two bolts have struck her, she has never turned one, and one is on its way to her now
		if int(stuck.get("bolts", 0)) >= 2 and not used.has("bolt_parried") and _bolt_coming():
			return "%s  TURNS A BOLT BACK" % _key("parry")
	return ""


func _words_width(s: String, size: int) -> int:
	return (s.length() * 6 - 1) * size


## Pixel lettering, centered on the screen at height y.
func _words(c: CanvasItem, s: String, y: int, color: Color, size: int, alpha: float) -> void:
	_words_at(c, s, int(VIEW.x / 2.0), y, color, size, alpha)


## Pixel lettering centered on x.
func _words_at(c: CanvasItem, s: String, mid_x: int, y: int, color: Color, size: int, alpha: float, shade := ink) -> void:
	if alpha <= 0.0 or s == "":
		return
	var x := clampi(mid_x - _words_width(s, size) / 2, 2, int(VIEW.x) - _words_width(s, size) - 2)
	for pass_n in 2:
		var tint := Color(shade, alpha * shade.a) if pass_n == 0 else Color(color, alpha)
		var off := size if pass_n == 0 else 0
		var cx := x
		for ch in s:
			if FONT.has(ch):
				var rows: Array = FONT[ch]
				for r in 7:
					var bits: int = rows[r]
					for b in 5:
						if bits & (16 >> b):
							c.draw_rect(Rect2(cx + b * size + off, y + r * size + off, size, size), tint)
			cx += 6 * size
