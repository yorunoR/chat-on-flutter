FROM chat-on-hono-flutter:local

ENV ANDROID_HOME=/opt/android-sdk \
    ANDROID_SDK_ROOT=/opt/android-sdk \
    PATH=/opt/android-sdk/cmdline-tools/latest/bin:/opt/android-sdk/platform-tools:${PATH}

# 安定するまで Android SDK のインストールは無効化
# COPY containers/flutter/install-android-sdk.sh /tmp/install-android-sdk.sh
# RUN bash /tmp/install-android-sdk.sh \
#     && rm /tmp/install-android-sdk.sh
