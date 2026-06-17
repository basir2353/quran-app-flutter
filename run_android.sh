#!/bin/bash
# Run Quran Flutter app on Android emulator.
# Starts the emulator with a cold boot (fixes "offline" issue), waits for it to be ready, then runs the app.

set -e
export PATH="${HOME}/development/flutter/bin:${PATH}"
export ANDROID_HOME="${HOME}/Library/Android/sdk"
export PATH="${PATH}:${ANDROID_HOME}/emulator:${ANDROID_HOME}/platform-tools"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Check if an Android emulator is already running and ready
if adb devices 2>/dev/null | grep -q "emulator.*device$"; then
  echo "Android emulator already running. Launching app..."
  flutter run -d android
  exit 0
fi

# If emulator is offline, kill it so we can do a clean cold boot
if adb devices 2>/dev/null | grep -q "emulator.*offline"; then
  echo "Stopping offline emulator..."
  adb -s emulator-5554 emu kill 2>/dev/null || true
  sleep 3
  adb kill-server 2>/dev/null || true
  sleep 2
  adb start-server
  sleep 2
fi

# Start emulator with cold boot (no snapshot) - fixes "device offline" issue
echo "Starting Android emulator (cold boot; may take 1–2 minutes)..."
"${ANDROID_HOME}/emulator/emulator" -avd Medium_Phone_API_36.1 -no-snapshot-load -no-audio 2>/dev/null &
EMU_PID=$!
sleep 5

# Wait for emulator to be ready (up to 90 seconds)
echo "Waiting for emulator to be ready..."
for i in $(seq 1 30); do
  if adb devices 2>/dev/null | grep -q "emulator-5554.*device$"; then
    echo "Emulator ready."
    break
  fi
  if [ $i -eq 30 ]; then
    echo "Emulator did not become ready in time. Try opening the emulator from Android Studio, wait for the home screen, then run: flutter run -d android"
    kill $EMU_PID 2>/dev/null || true
    exit 1
  fi
  echo "  Waiting... ($i/30)"
  sleep 3
done

echo "Running app on Android emulator..."
flutter run -d android
