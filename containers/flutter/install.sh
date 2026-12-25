#!/bin/bash
set -euo pipefail

# Flutter と Android SDK (エミュレータなし) を /opt にインストールする。
# mobile コンテナと ai コンテナの両方から使う。
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.4}"
FLUTTER_SHA256="${FLUTTER_SHA256:-42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468}"
ANDROID_CMD_TOOLS_VERSION="${ANDROID_CMD_TOOLS_VERSION:-13114758}"
ANDROID_CMD_TOOLS_SHA256="${ANDROID_CMD_TOOLS_SHA256:-7ec965280a073311c339e571cd5de778b9975026cfcbe79f2b1cdcb1e15317ee}"
ANDROID_COMPILE_SDK="${ANDROID_COMPILE_SDK:-36}"
ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-36.0.0 36.1.0}"
ANDROID_NDK_VERSION="${ANDROID_NDK_VERSION:-28.2.13676358}"

export DEBIAN_FRONTEND=noninteractive

apt-get update -qq
apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  git \
  openjdk-17-jdk-headless \
  unzip \
  xz-utils \
  zip
apt-get clean
rm -rf /var/lib/apt/lists/*

curl -fsSL -o /tmp/flutter.tar.xz \
  "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c -
tar -xJf /tmp/flutter.tar.xz -C /opt
rm /tmp/flutter.tar.xz

curl -fsSL -o /tmp/cmdline-tools.zip \
  "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMD_TOOLS_VERSION}_latest.zip"
echo "${ANDROID_CMD_TOOLS_SHA256}  /tmp/cmdline-tools.zip" | sha256sum -c -
mkdir -p /opt/android-sdk/cmdline-tools
unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools
mv /tmp/cmdline-tools/cmdline-tools /opt/android-sdk/cmdline-tools/latest
rm -rf /tmp/cmdline-tools /tmp/cmdline-tools.zip

export PATH="/opt/flutter/bin:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:${PATH}"
git config --system --add safe.directory /opt/flutter

(yes || true) | sdkmanager --licenses > /dev/null

packages=(
  "platform-tools"
  "platforms;android-${ANDROID_COMPILE_SDK}"
  "ndk;${ANDROID_NDK_VERSION}"
)
read -ra build_tools <<< "${ANDROID_BUILD_TOOLS}"
for version in "${build_tools[@]}"; do
  packages+=("build-tools;${version}")
done
sdkmanager --install "${packages[@]}" > /dev/null

flutter precache --android --web --linux

# コンテナはホストの任意の UID で動くため、SDK を書き込み可能にする (ローカル開発用)
chmod -R a+rwX /opt/flutter /opt/android-sdk
