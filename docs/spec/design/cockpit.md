# The cockpit (CKP)

What the player sits in: the edges of the screen, what's fitted there, and how each thing is opened.

### CKP-1 The edges of the screen are the inside of the cockpit `v1` `rendered`

*(2027-01-01)* The human's: "My vision is for the edges of the screen to look like the inside of the cockpit, so you would be able to see a screen with the messages like on a little
monitor and the radio would look like a little radio". And why: "I'm trying to give players something to do while they travel."

*(2027-01-01, later)* And of the first of it, which was a dash along the bottom with the HUD's instruments left as they were over it: "The cockpit should extend all the way around so
it covers speedometer, pitch, radar, compass."

The rest is the assistant's *(proposed)*:

- While the player flies there's a frame all the way round the screen, and the view out is the glass inside it. Every instrument at the edge of the screen is housed in the frame:

  | Where | What's there |
  |---|---|
  | Across the top | the character's section at the left; the compass in the middle, with a button each side of it; the radar at the right, or on the Lattice the route |
  | Up the left | the speed and the pitch, side by side |
  | Up the right | a button each for what there is to do on the way: the visor (EVT-8) and the trawl (EVT-7) |
  | Along the bottom, the dash | the channel's monitor at the left, the ship's section in the middle, the radio at the right |

- The frame is deeper wherever something's fitted, and keeps its shape: the ship's section is as tall with one bar as with four, and the route is no shorter than the radar.
  Between what's fitted it's bare. The human's: "we have a couple open segments but I think they will get filled eventually".
- The compass is in the frame across the top in both worlds *(it was at the bottom of the screen on the Lattice)*. The lane guide is under it, on the glass.
- What's marked in the view (the target's panel beside the radar, the arrows to what's off screen, the box round the target) is on the glass, and keeps inside the frame.
- In port, on the map, on one of the player's own pages and after the ship's lost there's no cockpit to see.

### CKP-2 What's in the cockpit opens in the middle, out of where it is `v1` `rendered`

*(2027-01-01)* The human's: "On each device (there are more planned), it open up that device in the middle like how the map opens now." And *(later)*: "if it's doable, when opening
one of these sections there should be a quick animation that shows the menu opening from that section of the hud".

The rest is the assistant's *(proposed)*:

- **A device's face** is on the dash and shows, small, what it has to show. Devices are fitted from each end of the dash inward.
- **Opened,** it has a window in the middle of the glass, clear of everything fitted in the frame, with the names of what it can show across the top. The one that's showing is lit.
  The ship shows through the glass a little.
- **It opens out of where it is:** a device's window out of its face, a page out of its section or its button, the map out of its button. For a fifth of a second it grows from
  there to its place. The cockpit is in sight until a page or the map has finished opening, then under it. Nothing is shown of it being put away. Where there's no cockpit to see,
  in port, it's simply there.
- **One at a time.** A device's key opens it and puts it away. Esc, a click off the window, or the X at the window's top right puts it away too *(2027-01-02, the human's: these windows "should have an X at the top right to close, there's really no reason not to")*. Another device's key, or a click on another's face, changes to that
  one. Opening the map or one of the player's own pages puts it away.
- **The wheel is for what's open,** wherever the pointer is, and never puts it away: not at the end of a list, over what doesn't scroll, or off the window. Over a list it scrolls
  that list. Anywhere else it's the device's to use: the monitor goes back through what's been said, the radio does nothing with it.
- **The game goes on** under an open device. It takes the mouse, so the ship holds its course, and the keys still fly the ship.
- A device with nothing to open (the channel's monitor where there's no channel, the radio with nothing to play) doesn't open, and its face is dark.

### CKP-3 What's in the cockpit so far `v1` `rendered`

| What | Where | Key | What it shows there | Opened |
|---|---|---|---|---|
| The channel's monitor (DLG-5), a device | the dash, left | Y | the last few things said, how many are on the channel, and what the player could answer | **Global chat**: everything said lately, and what's known of whatever name was clicked |
| The radio (SND-6), a device | the dash, right | K | what's playing, and how far through it is | what's playing, back, on and dislike, what played before, and what's disliked |
| The trawl (EVT-7), a device with a button for a face | the frame, up the right | F3 | a bucket on a line, and its name; it glows gold, steadily, while there's dust here (`Cockpit.glow`) | the ship from above, what's drifting by, and the bucket thrown out astern |
| The visor (EVT-8), a button | the frame, up the right, over the trawl | F2 | a rip, and its name | nothing: the visor goes on, and the glass is tinted |
| The ship's section | the dash, middle | H | the hull, the Lattice fuel, the missile, the blocker and the laser's heat, whichever the ship has | the ship's page |
| The character's section | the top, left | U | where the player is and in what, the day, their credits, and who's after them | the character's page |
| The keys' button | the top, left of the compass | F1 | its name | the page of keys |
| The map's button | the top, right of the compass | M | its name | the map |

The human's, of the monitor: "at the top of the screen it will say 'global chat' because there will be other buttons later for news and things." Of the sections: "Ship (H) would be
the label for a new section that contains the hull, blocker, and missile bars", "The top left items look like it should have the label for Character (U)", and "Map label would make
sense to me to go on the top between the compass and radar". Where the keys' button goes is the assistant's. More devices are planned.

*(2027-01-02, the human's: "The speedometer and pitch can both be on the left so the mini games can be on the far right. They might need smaller text and a symbol or button that is somehow shaped in an intuitive way so they fit better vertically in this space.")* A button up the side of the frame is tall and narrow: a symbol, its name under that in small letters, and its key under that while the key would work (`Cockpit.part` with side 2). A device can have such a button for its face and none on the dash (`Device.stands`): the trawl does. A small device can also be fitted over the others at its end of the dash (`Device.over`); nothing is, since the bench went (MIL-40).

### CKP-4 Each has its name on it, and its key `v1` `rendered`

*(2027-01-01)* The human's: "The hotkeys should not be at the bottom, they should be part of the cockpit UI. So next to the label in parentheses it will put the hotkey. Radio (K),
Chat (Y). The items that don't have a dedicated UI should get a button like it's inside a cockpit with the same label (hotkey)."

- Whatever opens has its name on it, and its key after that in brackets: CHAT (Y), RADIO (K), SHIP (H), CHARACTER (U), KEYS (F1), MAP (M). There's no line of keys at the bottom
  of the screen any more.
- What has a section of its own, or a face, has the name at the top of that. What hasn't is a button in the frame with the name on its cap.

The rest is the assistant's *(proposed)*:

- The key is there only while it would work, as everywhere (the rule for the whole game): a radio with nothing to play is RADIO, and dark. A button's lamp is lit while it would.
- The names are in capitals, as the instruments' are (SPEED, RADAR).
- With the mouse free (Esc, or with a device open), a click on a section, a button or a face does what its key does.
