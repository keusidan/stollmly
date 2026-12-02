FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV FLUTTER_HOME=/opt/flutter
ENV PATH="${FLUTTER_HOME}/bin:${FLUTTER_HOME}/bin/cache/dart-sdk/bin:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${ANDROID_HOME}/emulator:${PATH}"

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git unzip xz-utils zip wget \
    xvfb openbox x11vnc novnc websockify xdotool imagemagick fonts-noto-cjk \
    clang cmake ninja-build pkg-config libgtk-3-dev libsecret-1-dev libjsoncpp-dev \
    libglu1-mesa libpulse0 libasound2t64 libxi6 libxrender1 libxtst6 \
    openjdk-17-jdk \
    && rm -rf /var/lib/apt/lists/*

# Node.js 20.x
RUN curl -fsSL https://deb.nodesource.com/setup_20.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Flutter SDK (stable)
RUN git clone --depth 1 -b stable https://github.com/flutter/flutter.git "${FLUTTER_HOME}" \
    && git config --global --add safe.directory "${FLUTTER_HOME}" \
    && "${FLUTTER_HOME}/bin/flutter" precache --linux \
    && "${FLUTTER_HOME}/bin/flutter" config --enable-linux-desktop \
    && "${FLUTTER_HOME}/bin/flutter" --version

# Android SDK cmdline-tools
RUN mkdir -p "${ANDROID_HOME}/cmdline-tools" \
    && curl -fsSL -o /tmp/cmdline-tools.zip https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip \
    && unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools \
    && mv /tmp/cmdline-tools/cmdline-tools "${ANDROID_HOME}/cmdline-tools/latest" \
    && rm -rf /tmp/cmdline-tools /tmp/cmdline-tools.zip

RUN yes | "${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null || true \
    && "${ANDROID_HOME}/cmdline-tools/latest/bin/sdkmanager" --install \
        "platform-tools" \
        "platforms;android-35" \
        "build-tools;35.0.0" \
        "emulator"

# Ollama
RUN curl -fsSL https://ollama.com/install.sh | sh

# Non-root user for Codespaces
RUN useradd -m -s /bin/bash vscode || true \
    && mkdir -p /home/vscode \
    && chown -R vscode:vscode /home/vscode "${FLUTTER_HOME}" "${ANDROID_HOME}"

WORKDIR /workspaces

