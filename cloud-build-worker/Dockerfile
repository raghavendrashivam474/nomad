# syntax=docker/dockerfile:1
# ============================================================
#  Nomad AL-5 — Cloud Build Worker Environment (CB-01.3)
#  Toolchain mirrors the existing local implementation @ 369af5a:
#    Gradle 9.1.0 | AGP 8.7.3 | Kotlin 2.0.21 | JDK 17
#  Gradle is provided via the project Gradle wrapper (direct reuse
#  from apps/nomad_mobile/assets/gradle_wrapper) — no system install.
# ============================================================

FROM eclipse-temurin:17-jdk-jammy

ARG COMPILE_SDK=35
ARG BUILD_TOOLS=35.0.0
ARG CMDLINE_TOOLS_ZIP=commandlinetools-linux-11076708_latest.zip

ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=/opt/android-sdk
ENV GRADLE_USER_HOME=/opt/gradle-home
ENV PATH="/opt/android-sdk/cmdline-tools/latest/bin:${PATH}"

RUN apt-get update \
 && apt-get install -y --no-install-recommends unzip wget ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# ---- Android SDK: cmdline-tools + pinned platform & build-tools ----
RUN mkdir -p /opt/android-sdk/cmdline-tools \
 && wget -q "https://dl.google.com/android/repository/${CMDLINE_TOOLS_ZIP}" -O /tmp/clt.zip \
 && unzip -q /tmp/clt.zip -d /opt/android-sdk/cmdline-tools \
 && mv /opt/android-sdk/cmdline-tools/cmdline-tools /opt/android-sdk/cmdline-tools/latest \
 && rm -f /tmp/clt.zip \
 && yes | sdkmanager --licenses > /dev/null 2>&1 || true \
 && sdkmanager "platforms;android-${COMPILE_SDK}" "build-tools;${BUILD_TOOLS}"

WORKDIR /workspace

# ---- Toolchain verification + dependency warm-up (baked into image) ----
# Compiles the minimal Android project once during image build so the
# Gradle distribution, AGP, and Maven deps are cached in the image layer.
COPY test-projects/minimal /opt/test-project
RUN cd /opt/test-project \
 && sed -i 's/\r$//' gradlew \
 && chmod +x gradlew \
 && ./gradlew --no-daemon assembleDebug \
 && rm -rf /opt/test-project/app/build /opt/test-project/.gradle