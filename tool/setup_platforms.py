#!/usr/bin/env python3
"""Membuat folder android/ dan file web bawaan, lalu menyesuaikannya.

Jalankan dari folder proyek: python tool/setup_platforms.py
File yang sudah ada tidak ditimpa oleh `flutter create`.
"""
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "android/app/src/main/AndroidManifest.xml"
PERMISSION = '<uses-permission android:name="android.permission.INTERNET"/>'


def main() -> None:
    flutter = shutil.which("flutter")
    if not flutter:
        sys.exit("Flutter belum terpasang atau belum ada di PATH.")
    subprocess.run(
        [flutter, "create", "--platforms=android,web", "--org", "id.smartkasir",
         "--project-name", "smart_kasir_ai", "."],
        cwd=ROOT, check=True)

    text = MANIFEST.read_text(encoding="utf-8")
    # APK release membutuhkan izin internet secara eksplisit.
    if PERMISSION not in text:
        text = text.replace("<application", f"{PERMISSION}\n    <application", 1)
    if "android.permission.CAMERA" not in text:
        text = text.replace(
            "<application",
            '<uses-permission android:name="android.permission.CAMERA"/>\n'
            '    <uses-feature android:name="android.hardware.camera" '
            'android:required="false"/>\n    <application', 1)
    if "android.permission.BLUETOOTH_CONNECT" not in text:
        # Izin untuk printer thermal Bluetooth.
        text = text.replace(
            "<application",
            '<uses-permission android:name="android.permission.BLUETOOTH" '
            'android:maxSdkVersion="30"/>\n'
            '    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" '
            'android:maxSdkVersion="30"/>\n'
            '    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>\n'
            '    <uses-permission android:name="android.permission.BLUETOOTH_SCAN" '
            'android:usesPermissionFlags="neverForLocation"/>\n    <application', 1)
    text = text.replace('android:label="smart_kasir_ai"',
                        'android:label="Kasir Santosa Mandiri"')
    MANIFEST.write_text(text, encoding="utf-8")
    print("Platform Android dan Web siap.")


if __name__ == "__main__":
    main()
