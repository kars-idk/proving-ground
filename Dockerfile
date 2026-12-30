# Builds the online server (used by Render, or any host that runs Docker).
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip libfontconfig1 \
 && curl -fsSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip \
 && unzip /tmp/godot.zip -d /usr/local/bin && mv /usr/local/bin/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot \
 && rm /tmp/godot.zip && rm -rf /var/lib/apt/lists/*
WORKDIR /srv
COPY server/project.godot server/server.tscn server/server.gd ./
COPY scripts/net.gd ./
CMD ["godot", "--headless", "--path", "/srv"]
