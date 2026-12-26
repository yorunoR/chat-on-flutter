#!/bin/bash
set -euo pipefail

# Android SDK (エミュレータなし) を /opt にインストールする。
# Flutter の共通ベースイメージの上に、mobile コンテナで追加する。
ANDROID_CMD_TOOLS_VERSION="${ANDROID_CMD_TOOLS_VERSION:-13114758}"
ANDROID_CMD_TOOLS_SHA256="${ANDROID_CMD_TOOLS_SHA256:-7ec965280a073311c339e571cd5de778b9975026cfcbe79f2b1cdcb1e15317ee}"
ANDROID_COMPILE_SDK="${ANDROID_COMPILE_SDK:-36}"
ANDROID_BUILD_TOOLS="${ANDROID_BUILD_TOOLS:-36.0.0 36.1.0}"
ANDROID_NDK_VERSION="${ANDROID_NDK_VERSION:-28.2.13676358}"

export DEBIAN_FRONTEND=noninteractive
export ANDROID_HOME="${ANDROID_HOME:-/opt/android-sdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-/opt/android-sdk}"

apt-get update -qq
apt-get install -y --no-install-recommends openjdk-17-jdk-headless
apt-get clean
rm -rf /var/lib/apt/lists/*

curl -fsSL -o /tmp/cmdline-tools.zip \
  "https://dl.google.com/android/repository/commandlinetools-linux-${ANDROID_CMD_TOOLS_VERSION}_latest.zip"
echo "${ANDROID_CMD_TOOLS_SHA256}  /tmp/cmdline-tools.zip" | sha256sum -c -
mkdir -p "${ANDROID_HOME}/cmdline-tools"
unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools
mv /tmp/cmdline-tools/cmdline-tools "${ANDROID_HOME}/cmdline-tools/latest"
rm -rf /tmp/cmdline-tools /tmp/cmdline-tools.zip

export PATH="${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${PATH}"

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

flutter precache --android

# コンテナはホストの任意の UID で動くため、SDK を書き込み可能にする (ローカル開発用)
# flutter precache は /opt/flutter/bin/cache 配下の stamp ファイルも root 所有で作り直すため、
# Android SDK だけでなく Flutter SDK 側も緩める
chmod -R a+rwX "${ANDROID_HOME}" /opt/flutter
