#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

sdk="$(xcrun --sdk macosx --show-sdk-path)"
app="$work/Qreminder.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build
cp Info.plist "$app/Contents/Info.plist"
cp Resources/Qreminder.icns "$app/Contents/Resources/"

for arch in arm64 x86_64; do
    xcrun clang -isysroot "$sdk" -target "$arch-apple-macosx14.0" -fobjc-arc -O -Wall -Wextra -Werror \
        -c Sources/NativeReminder.m -o "$work/native-$arch.o"
    xcrun swiftc -sdk "$sdk" -target "$arch-apple-macosx14.0" -O \
        -import-objc-header Sources/NativeReminder.h \
        Sources/DateParser.swift Sources/ReminderSchedule.swift Sources/ReminderApp.swift \
        "$work/native-$arch.o" -o "$work/$arch"
done

xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/Qreminder"
codesign --force --sign - "$app"
ditto "$app" build/Qreminder.app
printf '%s\n' "$PWD/build/Qreminder.app"
