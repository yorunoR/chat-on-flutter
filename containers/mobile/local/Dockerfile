FROM debian:bookworm-slim

ENV LANG=C.UTF-8 \
    TZ=Asia/Tokyo \
    FLUTTER_ROOT=/opt/flutter \
    ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    PATH=/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:${PATH}

COPY containers/flutter/install.sh /tmp/install-flutter.sh
RUN bash /tmp/install-flutter.sh \
    && rm /tmp/install-flutter.sh
