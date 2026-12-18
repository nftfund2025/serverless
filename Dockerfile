# Builds the dedicated game server for Render (Godot 4.8 stable) from the sources in this repository.
FROM debian:bookworm-slim

ARG GODOT_VERSION=4.8-stable

# system libraries the Godot binaries load even when running headless
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates wget unzip \
        libfontconfig1 libx11-6 libxcursor1 libxinerama1 libxrandr2 libxi6 libxkbcommon0 \
        libgl1 libasound2 libpulse0 libudev1 libdbus-1-3 \
    && rm -rf /var/lib/apt/lists/*

# the Godot editor binary (it runs the export)
RUN wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip" -O /tmp/godot.zip \
    && unzip -q /tmp/godot.zip -d /tmp/godot \
    && mv "/tmp/godot/Godot_v${GODOT_VERSION}_linux.x86_64" /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot \
    && rm -rf /tmp/godot /tmp/godot.zip

# the export templates (about 1.3 GB, downloaded once per build)
RUN GODOT_TPL_DIR="/root/.local/share/godot/export_templates/$(echo ${GODOT_VERSION} | sed 's/-/./')" \
    && mkdir -p "$GODOT_TPL_DIR" \
    && wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz" -O /tmp/templates.tpz \
    && unzip -q /tmp/templates.tpz -d /tmp/templates \
    && cp -r /tmp/templates/templates/* "$GODOT_TPL_DIR"/ \
    && rm -rf /tmp/templates /tmp/templates.tpz

WORKDIR /src
COPY . .

# export the dedicated server ("Linux Server" preset in rostam/export_presets.cfg)
RUN mkdir -p /opt/server \
    && godot --headless --path rostam --export-release "Linux Server" /opt/server/rostam_server.x86_64 \
    && chmod +x /opt/server/rostam_server.x86_64

# Render sets PORT; the server listens on it
ENV PORT=10000
CMD ["/opt/server/rostam_server.x86_64", "--headless", "--", "--server"]
