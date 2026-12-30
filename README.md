# Proving Ground

Godot 4.7.2 project. Open the folder in Godot, or build the Android APK with
`tools/build_apk.py` (needs your own signing key and a previous APK as the shell).

## Play with a friend anywhere

### A. Your own server (both of you just type an address)

1. Put this folder in a GitHub repository.
2. On render.com choose **New > Web Service** and pick the repository.
   It finds the `Dockerfile`. Choose the **Free** instance and the **Frankfurt** region.
3. When it says it is live, copy the address (something like `name.onrender.com`).
4. In the game: **PLAY ONLINE**, type that address and any room code,
   tap **JOIN SERVER**. Your friend types the same two things.

The free server goes to sleep after 15 minutes with nobody connected.
The next join takes about a minute while it wakes up.

### B. No server: one phone hosts

On the same Wi-Fi, one player taps **HOST ON THIS PHONE** and reads out the IP
shown. The other types it and taps **JOIN SERVER**. Room codes do not matter here.

Over the internet, a phone usually cannot be reached directly. A private network
app such as Tailscale (free personal plan, non-commercial use) is one way around
that: install it on both phones, put both in the same network, and use the
host's `100.x.x.x` address. This has not been tried with this game.

### Run the server on a computer

    GODOT=/path/to/godot ./server/run_local.sh

It listens on port 24567.

## Credits

Player model and animations: Universal Animation Library by Quaternius (CC0),
licence in `art/soldier/LICENSE.txt`.
