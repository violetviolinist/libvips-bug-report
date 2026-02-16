FROM debian:bookworm

ENV DEBIAN_FRONTEND=noninteractive

# Install build tools and dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    ninja-build \
    pkg-config \
    git \
    curl \
    xz-utils \
    nasm \
    autoconf \
    automake \
    libtool \
    python3-pip \
    python3-venv \
    gobject-introspection \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && pip3 install --break-system-packages meson

WORKDIR /build

# Copy and run the build script
COPY build.sh .
RUN chmod +x build.sh && ./build.sh

# Copy the test image and reproduction source
COPY heicBugOrig.heic /build/
COPY reproduce.cpp /build/

# Compile the reproduction program against the built libvips
ENV PKG_CONFIG_PATH="/target/lib/pkgconfig:/target/lib/x86_64-linux-gnu/pkgconfig"
ENV LD_LIBRARY_PATH="/target/lib:/target/lib/x86_64-linux-gnu"
RUN g++ -o reproduce reproduce.cpp \
    $(pkg-config --cflags vips) \
    -L/target/lib -L/target/lib/x86_64-linux-gnu \
    -Wl,-rpath,/target/lib -Wl,-rpath,/target/lib/x86_64-linux-gnu \
    $(pkg-config --libs vips)

CMD ["./reproduce"]
