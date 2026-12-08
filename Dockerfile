# Build arguments
ARG USER_ID=1000
ARG GROUP_ID=1000
ARG USER_NAME=opencodeuser

FROM debian:trixie-slim

# Re-declare ARGs after FROM
ARG USER_ID
ARG GROUP_ID
ARG USER_NAME

ENV DEBIAN_FRONTEND=noninteractive
ENV BUN_RUNTIME_TRANSPILER_CACHE_PATH=0

# Install system dependencies using apt (Debian)
RUN apt-get update && apt-get install -y --no-install-recommends \
    git \
    curl \
    wget \
    build-essential \
    ca-certificates \
    jq \
    unzip \
    tar \
    xz-utils \
    zip \
    file \
    ripgrep \
    python3 \
    python3-pip \
    nodejs \
    npm \
    libglu1-mesa \
    libglu1-mesa-dev \
    openjdk-21-jdk \
    bash \
    clang \
    cmake \
    ninja-build \
    pkg-config \
    libgtk-3-dev \
    liblzma-dev \
    mesa-utils \
    && rm -rf /var/lib/apt/lists/*

# Install OpenCode CLI binary
RUN mkdir -p /tmp/opencode-extract && \
    curl -fsSL "https://opencode.ai/update/api/latest/cli/opencode/opencode-linux-x64.tar.gz" \
        | tar -xz -C /tmp/opencode-extract && \
    OPENCODE_BIN="$(find /tmp/opencode-extract -type f -name opencode | head -n 1)" && \
    test -n "${OPENCODE_BIN}" && \
    install -m 0755 "${OPENCODE_BIN}" /usr/local/bin/opencode && \
    rm -rf /tmp/opencode-extract

# Create the group and user with specified UID/GID
RUN groupadd -o -g ${GROUP_ID} ${USER_NAME} && \
    useradd -o -u ${USER_ID} -g ${USER_NAME} -m -s /bin/bash ${USER_NAME}

# Create necessary directories and set ownership
RUN mkdir -p /home/${USER_NAME}/.local/share/opencode \
             /home/${USER_NAME}/.config/opencode/prompts \
             /home/${USER_NAME}/.local/state/opencode && \
    chown -R ${USER_NAME}:${USER_NAME} /home/${USER_NAME}

# Install Python development tools
RUN pip3 install --no-cache-dir --break-system-packages \
    ruff \
    black \
    pytest \
    mypy

# Install TypeScript/Node development tools
RUN npm install -g \
    typescript \
    eslint \
    prettier && \
    npm cache clean --force

# Flutter & Android SDK setup
ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV FLUTTER_HOME=/opt/flutter
ENV PATH="$PATH:$FLUTTER_HOME/bin:${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin:${ANDROID_SDK_ROOT}/platform-tools"

# Download and install Android Command Line Tools
RUN mkdir -p ${ANDROID_SDK_ROOT}/cmdline-tools && \
    wget -O /tmp/cmdline-tools.zip "https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip" && \
    unzip /tmp/cmdline-tools.zip -d ${ANDROID_SDK_ROOT}/cmdline-tools && \
    mv ${ANDROID_SDK_ROOT}/cmdline-tools/cmdline-tools ${ANDROID_SDK_ROOT}/cmdline-tools/latest && \
    rm -f /tmp/cmdline-tools.zip

# Accept Android licenses and install SDK packages
RUN yes | ${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin/sdkmanager --licenses && \
    ${ANDROID_SDK_ROOT}/cmdline-tools/latest/bin/sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0" "ndk;27.0.12077973"

# Install the Flutter SDK (Stable Channel)
RUN git clone https://github.com/flutter/flutter.git -b stable ${FLUTTER_HOME} && \
    git config --system --add safe.directory ${FLUTTER_HOME}

# Pre-download Flutter tools and accept Flutter-specific Android licenses
RUN flutter config --no-analytics && \
    flutter precache && \
    yes "y" | flutter doctor --android-licenses && \
    flutter doctor -v

RUN chown -R ${USER_NAME}:${USER_NAME} ${FLUTTER_HOME} ${ANDROID_SDK_ROOT}

# Copy and prepare the entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Set the working directory
WORKDIR /app

# Set the HOME environment variable and switch to user
ENV HOME=/home/${USER_NAME}
USER ${USER_NAME}

# Use the custom entrypoint
ENTRYPOINT ["/entrypoint.sh"]
