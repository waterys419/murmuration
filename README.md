# Murmuration

An evening over a marsh, and a sky full of starlings. No bird leads: each one only watches a
handful of neighbours, and the whole sky moves as one. Made with Godot 4.7.

There are four places to watch them: the marsh, the old city rooftops, a mountain lake and Dry Feather,
an old western town. Four more are made for resting, one of them on the moon.
Press Esc for the menu, where you can change the place, the sky, the size of the flock and more.

## Music

"Golden Hour" and "Turning Flocks" by Waterys, made with Flow AI. They take turns. "Lanterns in the Snow" is the winter wonderland's own song. Turn the music on or off in the menu.

## Calm places

The menu's second row of places is made just for resting:

- **Firefly meadow:** a warm night with tall grass, round bushes, a small still pond and a big
  soft moon. Grass and bushes glow softly where the birds pass close, and the fireflies swirl in
  their wake. Skim low over the pond and each ring plays one quiet note.
- **Winter wonderland:** a snowy bowl among the mountains on a pink and gold winter evening, with
  soft rolling hills, long blue shadows, a small Christmas village and a big decorated tree.
  Land on the roofs, the lamps or the tree; fly close past the tree and it glows and rings.
  Santa walks round the village, and now and then he takes his sleigh for a slow circle through the
  sky. Fly beside him, or press L close to the sleigh to ride along.
  Elves carry presents, skate on the pond, build a snowman and wave when you fly low over them.
- **Snowy forest:** a quiet pine forest at night around a snowy clearing with a frozen pond, slow
  snowfall and northern lights that move slowly and lean and brighten a little with the flock.
  Snow puffs off the branches when birds pass close or land.

- **The ringed moon:** our moon with rings of ice, crystals and glowing clouds, and the Earth far
  behind it. The birds are made of starlight and draw constellations when they fly close together.
  Press 1 to fly as starlight, 2 as a star, 3 as an asteroid and 4 as ???. Space does something
  different for each one. The view always stays level.

Nothing hunts in these places and nothing flashes. The light, the glow and the flock slowly
breathe, about six times a minute. Sound is warm and muffled down low, and wide and airy up high.
The sky buttons show a calm mood of each place instead of the usual skies.

- **Just drift:** press 3, or choose "just drift" in the menu. Your bird flies itself on a slow
  path and the hints fade away. Any steering gives you the bird back.
- **Less motion:** a menu switch that turns down the breathing, the glow and the northern lights.
- **Soft controller rumble:** a very soft pulse on each wingbeat in the calm places, when you fly
  with a controller. On unless you turn it off.

## Dry Feather

A dusty town at the end of the railroad line, with a saloon, a train that calls at the depot, and
storms that roll in from the prairie.

- **The Horse With No Name:** press H to ride. W goes, Shift gallops, Ctrl walks, S slows down and
  backs up, A and D turn, Space jumps and R rears up. When you do not ride he looks after himself.
- **The sheriff:** press G. W and S walk, A and D turn, Shift runs, the mouse points, the left button
  shoots and R loads. A bird you hit goes off in feathers, and new ones fly in later.
- **Dust:** off, a little, some or lots, in the menu. Turn it down if the picture gets jerky.
- **Music:** "High Prairie" by Waterys.

## Watching

- **Wind:** click the left mouse button for one short puff of wind, or hold it to keep blowing.
  Moving the mouse alone does nothing.
- **Walk around:** hold the right mouse button and drag. The wheel comes closer or steps back.
- **Full screen:** press F, or use the button in the menu.
- **Save a clip:** press F9, or use the button in the menu.
- **Birds avoid the cursor:** an option in the menu, off unless you turn it on.

## Flying

Press 1, or choose "fly as the brightest star" in the menu, to take one starling from the flock and fly it
yourself. Press 2, or choose "fly as the hawk", to fly the falcon. The flock reacts to the hawk,
but no bird gets hurt. Press 0 or Esc to go back to watching; your bird joins the flock again.

| Key | What it does |
| --- | --- |
| A and D, or Left and Right | turn |
| W and S, or Up and Down | climb or descend |
| Shift | faster |
| Ctrl | slower |
| Space | flap up |
| L | land / take off |
| Left click (hawk) | dive |
| Right mouse button, drag | look around the bird |
| Middle mouse click | put the camera back behind the bird |
| Mouse wheel | camera closer or further |
| 0 or Esc | stop flying |

Press **L** to glide to dry ground or a perch. Over water the bird turns toward a safe spot.
Steer to cancel the approach. Once resting, turn slowly with A or D and drag with the right
mouse button to look around. Press L, Space or W to take off again.

The menu switch "camera stays where I put it" (on unless you turn it off) keeps the camera at
the angle you dragged it to; it still follows and turns with the bird, and a middle click puts
it back behind. With the switch off, the camera swings back behind the bird by itself when you
let go of the right button.

The mouse never steers. With no key held, the bird eases out of its turn, levels out and
glides straight. Steering is gentle: a short tap is a small correction. The steering slider in
the menu makes it quicker or gentler, and it is remembered. You slide along the ground, the
water, trees and roofs instead of crashing, and you are turned back gently before the edge of
each place.

With a controller: left stick steers, right stick looks around the bird (click it to go back behind),
RT faster, LT slower, A flaps up (dives as the hawk),
X lands or takes off, B goes back to watching. The menu buttons start flying, and Y saves a clip.

## Self test

Run the checks headless from the `game` folder:

```
godot --headless --path . -- --selftest
godot --headless --path . -- --westtest
godot --headless --path . -- --moontest
```
