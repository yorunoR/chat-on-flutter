FROM node:26.15-bookworm

ENV LANG=C.UTF-8 TZ=Asia/Tokyo

RUN apt-get update -qq \
    && apt-get install -y --no-install-recommends \
    build-essential \
    curl \
    fd-find \
    iproute2 \
    jq \
    lsof \
    procps \
    python3 \
    ripgrep \
    shellcheck \
    tree \
    vim \
    && ln -s /usr/bin/fdfind /usr/local/bin/fd \
    && npm install -g pnpm \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*
ARG YQ_VERSION=4.54.3

RUN arch="$(dpkg --print-architecture)" \
  && case "$arch" in \
    amd64) yq_sha256=129534601871538efe0ba4c5e62a34fb1d5f469bcb975c4fddeb467d82974973 ;; \
    arm64) yq_sha256=89f69310b61b68d1245065a1241d1fc843f7a36cd6103ffd77ad987613bd1b67 ;; \
    *) echo "unsupported architecture: $arch" >&2; exit 1 ;; \
  esac \
  && curl -fsSL -o /usr/local/bin/yq "https://github.com/mikefarah/yq/releases/download/v${YQ_VERSION}/yq_linux_${arch}" \
  && echo "${yq_sha256}  /usr/local/bin/yq" | sha256sum -c - \
  && chmod +x /usr/local/bin/yq

ARG OPENCODE_VERSION=latest
ARG PI_CODING_AGENT_VERSION=latest

# npm のキャッシュは同じレイヤーで消して、イメージに残さない
RUN npm install -g "opencode-ai@${OPENCODE_VERSION}" \
    && npm install -g --ignore-scripts "@earendil-works/pi-coding-agent@${PI_CODING_AGENT_VERSION}" \
    && rm -rf /root/.npm

# AI エージェントが flutter analyze / flutter test を実行できるよう、mobile コンテナと同じ環境を入れる
ENV FLUTTER_ROOT=/opt/flutter \
    ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    PATH=/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:${PATH}

COPY containers/flutter/install.sh /tmp/install-flutter.sh
RUN bash /tmp/install-flutter.sh \
    && rm /tmp/install-flutter.sh
