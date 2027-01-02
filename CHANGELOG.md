# Changelog

## 0.9.0
The game is now called Kiki's Trail. Everyone in a room needs this version.

- Added: Windows version (download, unzip, run). Keyboard and mouse with a KEYS tab to change
  every key, fullscreen on F11. Phones and PCs can join the same room.
- Added: intro screen, new icon, "Kiki's Stables" training ground, "Kiki's World" team
  deathmatch, a mosque with four openings in the middle of the map.
- Added: rooms of up to 4 players, each with a colour and a side of the map. Spawns are placed
  far from other players (50 m where the map allows; about 46 m if someone is dead centre).
  5 seconds of spawn protection, which ends if you fire.
- Added: ragdolls that fall the way the bullet was going; hits count over the whole body and
  the back of the neck.
- Added: flashlights that blind, a thin laser beam with a dot that scales with range.
- Added: diving (prone while sprinting), auto run, point aim, C clamp, free peek, sprint on
  the top 120 degrees of the stick, lean from the waist up, crawl and stance animations.
- Added: Kiki red dot as the default sight, more scopes and zoom levels.
- Added: options for sprinting to cancel lean and crouch, auto hold breath when aiming, and a
  "Potato" graphics level below Low.
- Changed: recoil kicks up for the first five rounds, dips, settles, and returns to where it
  started. Scope reticles stop shaking after the first rounds. Added bolt movement, uneven
  shots, the shooter's imperfect correction, muzzle flash and dust, and layered shot sounds.
- Changed: the black edge in magnified scopes moves in from the side when you turn or strafe.
- Changed: slower movement, much more stamina, less slide when stopping, quieter breathing,
  brighter colours.
- Fixed: on the team deathmatch map in 0.8.0, a movement limit meant for the range kept players
  from reaching part of the map.
- Not tested: on a real phone or tablet, on real Windows, or between devices over the internet.

## 0.8.0
- Added: the team deathmatch map. Online matches are played on it, and the TDM MAP button in the
  menu lets you walk it alone (press it again to go back). Not play-tested.

## 0.7.0
- Added: the equipment from SPMK2's SpacetrekPMC on the game's soldiers: helmet with night
  vision mount, ear defenders, amber glasses, plate carrier, belt, thigh holster, knee pads and
  boots. Gloves restyled in his colours. The uniform is still the game's camouflage.
- Added: rounds that move in see-through magazines. They climb as you fire, the follower and
  spring come up behind them, and a fresh magazine goes in full.
- Added: a 30-round see-through magazine for the other rifles.
- Added: a slight tilt at the hip that keeps a see-through magazine on screen (can be turned off).
- Changed: the open red dot is rebuilt after a reference photo, with four reticles and red or
  green in the settings. It can also replace the ACOG on the 416 A5.
- Fixed: the faction logo was still on a few parts of the 416 A5.
- Known: each soldier's equipment is about 310,000 triangles. Weak phones may slow down with
  several soldiers close by.

## 0.6.0
- Added: the 416 A5 rifle from SPMK2's SpacetrekPMC, at full detail, with its ACOG working as
  a scope. Its scope, suppressor, tilted grip and stock can each be removed. Without the scope
  its flip-up sights stand up.
- Added: a left hand that wraps the 45-degree tilted grip.
- Added: option to look around, or not, with the finger on the fire button.
- Changed: online play is by room code. No IP addresses are typed or shown. The two phones
  meet through a free public MQTT relay.
- Known: the new rifle is about 380,000 triangles and may lower the frame rate on weak phones.

## 0.5.0
- Added: player models (uniform, helmet, vest, rifle) with walk, run, crouch, prone and death.
- Added: hit zones (head, torso, pelvis, arms, legs) and three practice soldiers on the range.
- Added: blood spray, stains on the uniform, spatter and a pool. Can be turned off in the menu.
- Added: online play with room codes, through a dedicated server or a phone that hosts.
- Added: server files, Dockerfile and render.yaml.

## 0.4.0
- Fixed: the flash light lit up the inside of the scope tube when firing.
- Fixed: smoke haze over the sight while aiming.
- Fixed: the multiplayer button overlapped the menu.
