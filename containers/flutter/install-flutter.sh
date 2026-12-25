#!/bin/bash
set -euo pipefail

# Flutter SDK を /opt にインストールする。
# ai / mobile コンテナの共通ベースイメージで使う。
FLUTTER_VERSION="${FLUTTER_VERSION:-3.50.4}"
FLUTTER_SHA256="${FLUTTER_SHA256:-42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468}"

curl -fsSL -o /tmp/flutter.tar.xz \
  "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz"
echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c -
tar -xJf /tmp/flutter.tar.xz -C /opt
rm /tmp/flutter.tar.xz

export PATH="/opt/flutter/bin:${PATH}"
git config --system --add safe.directory /opt/flutter

flutter precache --web --linux

# コンテナはホストの任意の UID で動くため、SDK を書き込み可能にする (ローカル開発用)
chmod -R a+rwX /opt/flutter
