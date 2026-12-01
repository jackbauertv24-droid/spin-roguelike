# T30 Android debug APK

The Android export preset builds a portrait APK for arm64-v8a and armeabi-v7a using the project's GL Compatibility renderer. The Android workflow matches the Web workflow's push filters, uses Godot 4.7.2 and JDK 17, and creates a fresh debug keystore on the runner.

Each successful run uploads the APK as the `android-debug-apk` artifact. Successful runs on `main` also replace the APK attached to the rolling `android-latest` prerelease.

## APK size

The exact size is pending the first GitHub Actions run. The workflow records the size in bytes in its job summary and requires at least 1 MiB. It also verifies the APK signature and checks that both ARM libraries are present.

## Installation and limits

Download the [debug APK](../../../releases/download/android-latest/spin-roguelike-debug.apk) to an Android device and open it. If prompted, allow installs from unknown sources for the browser or file manager that opened it, then tap Install.

This is a debug-signed build without Play signing. CI generates a different signing key on each run. To install a newer APK, uninstall the previous build first. Uninstalling clears its local game data.
