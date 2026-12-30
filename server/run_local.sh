#!/bin/sh
# Run the server on this computer:  GODOT=/path/to/godot ./server/run_local.sh
cd "$(dirname "$0")" && cp ../scripts/net.gd net.gd && exec "${GODOT:-godot}" --headless --path .
