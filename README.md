# Kiki's Trail

**Android:** open [download/KikisTrail-0.9.0.apk](download/KikisTrail-0.9.0.apk) and tap the
download button. It installs over the older "Proving Ground".

**Windows:** open [download/KikisTrail-0.9.0-windows.zip](download/KikisTrail-0.9.0-windows.zip),
download it, unzip, and run `KikisTrail.exe`. Nothing else to install. Windows may warn about an
unsigned program: **More info**, then **Run anyway**.

Godot 4.7.2 project. Open the folder in Godot, or build the Android APK with
`tools/build_apk.py` (needs your own signing key and a previous APK as the shell).

## Play with friends anywhere

1. Tap **PLAY ONLINE**, then **CREATE ROOM**. A code like `1K7QMX` appears.
2. Send the code to your friend, and keep the game open.
3. Friends (up to 3) tap **PLAY ONLINE**, type the code and tap **JOIN WITH CODE**.

Phones and PCs can play together. Everyone needs the same version.

Nobody types or sees an IP address. The host's device runs the match, and the devices
pass messages through a free public MQTT relay (HiveMQ, with EMQX and Mosquitto as
spares). The relay is shared and offers no guarantee of speed or uptime, and what passes
through it is not private: positions, shots and hits only.

### Own server (optional)

For a server of your own, put this folder's repository on render.com as a **Web Service**
(it finds the `Dockerfile`), then type its name under **Own server** in the game.
On a computer: `GODOT=/path/to/godot ./server/run_local.sh` (port 24567).

## Credits

Player model and animations: Universal Animation Library by Quaternius (CC0),
licence in `art/soldier/LICENSE.txt`.

416 A5 rifle and soldier equipment: SpacetrekPMC by SPMK2 (MIT), see `art/friend_416/NOTICE.txt`
and `art/friend_gear/NOTICE.txt`.
