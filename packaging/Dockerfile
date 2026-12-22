FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    mono-mcs libmono-system-windows-forms4.0-cil libmono-system-drawing4.0-cil libmono-system-core4.0-cil mono-runtime \
    nsis librsvg2-bin imagemagick desktop-file-utils zip \
    python3-gi gir1.2-gtk-4.0 \
    && rm -rf /var/lib/apt/lists/*
