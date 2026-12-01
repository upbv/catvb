#!/bin/bash
cd /home/jac/Projects/app/flutter_app
flutter build linux
rm -f build/app/apk/release/catvb-debug.apk
JAVA_HOME=/usr/lib/jvm/java-17-openjdk flutter build apk --debug --target-platform android-arm64
cp build/app/outputs/flutter-apk/app-debug.apk build/app/apk/release/catvb-debug.apk
echo "Linux: $(ls -lh build/linux/x64/release/bundle/catvb | awk '{print $5}')"
echo "APK: $(ls -lh build/app/apk/release/catvb-debug.apk | awk '{print $5}')"
echo "done"