FROM node:26.15-bookworm

ENV LANG=C.UTF-8 TZ=Asia/Tokyo

RUN apt-get update -qq \
    && apt-get install -y --no-install-recommends \
      build-essential \
      ca-certificates \
      clang \
      cmake \
      curl \
      fd-find \
      git \
      iproute2 \
      jq \
      libgtk-3-dev \
      lsof \
      ninja-build \
      procps \
      python3 \
      ripgrep \
      shellcheck \
      tree \
      unzip \
      vim \
      xz-utils \
      zip \
    && ln -s /usr/bin/fdfind /usr/local/bin/fd \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

ENV FLUTTER_ROOT=/opt/flutter \
    PATH=/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}

COPY containers/flutter/install-flutter.sh /tmp/install-flutter.sh
RUN bash /tmp/install-flutter.sh \
    && rm /tmp/install-flutter.sh
