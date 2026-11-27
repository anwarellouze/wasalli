#!/usr/bin/env python3
"""Patche (de façon idempotente) le AndroidManifest.xml généré par `flutter create`.

Usage (depuis mobile/) :
    python tool/setup_android.py client_app
    python tool/setup_android.py driver_app
Option : --maps-key VOTRE_CLE_GOOGLE_MAPS
"""
import re, sys, pathlib, html

args = [a for a in sys.argv[1:] if not a.startswith("--")]
if not args:
    sys.exit("Usage: python tool/setup_android.py <client_app|driver_app> [--maps-key KEY]")
app = args[0]
key = "VOTRE_CLE_GOOGLE_MAPS"
if "--maps-key" in sys.argv:
    key = sys.argv[sys.argv.index("--maps-key") + 1]
facebook_app_id = None
facebook_client_token = None
if "--facebook-app-id" in sys.argv:
    facebook_app_id = sys.argv[sys.argv.index("--facebook-app-id") + 1]
if "--facebook-client-token" in sys.argv:
    facebook_client_token = sys.argv[sys.argv.index("--facebook-client-token") + 1]
if bool(facebook_app_id) != bool(facebook_client_token):
    sys.exit("Facebook nécessite --facebook-app-id et --facebook-client-token ensemble.")

root = pathlib.Path(__file__).resolve().parent.parent / app
manifest = root / "android/app/src/main/AndroidManifest.xml"
if not manifest.exists():
    sys.exit(f"{manifest} introuvable : lancez d'abord `flutter create --platforms=android .` dans {root}")

x = manifest.read_text(encoding="utf-8")
driver = app.startswith("driver")

perms = ["android.permission.INTERNET", "android.permission.ACCESS_FINE_LOCATION",
         "android.permission.ACCESS_COARSE_LOCATION"]
if driver:
    perms += ["android.permission.FOREGROUND_SERVICE", "android.permission.FOREGROUND_SERVICE_LOCATION",
              "android.permission.POST_NOTIFICATIONS", "android.permission.WAKE_LOCK"]

if "xmlns:tools" not in x:
    x = x.replace("<manifest ", '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1)
for p in perms:
    if p not in x:
        x = x.replace("<application", f'<uses-permission android:name="{p}"/>\n    <application', 1)
if "usesCleartextTraffic" not in x:
    x = x.replace("<application", '<application android:usesCleartextTraffic="true"', 1)
label = "Wasalli Livreur" if driver else "Wasalli"
x = re.sub(r'android:label="[^"]*"', f'android:label="{label}"', x, count=1)
if "com.google.android.geo.API_KEY" not in x:
    x = x.replace("</application>",
        f'    <meta-data android:name="com.google.android.geo.API_KEY" android:value="{key}"/>\n    </application>', 1)
elif "--maps-key" in sys.argv:
    x = re.sub(
        r'(android:name="com\.google\.android\.geo\.API_KEY"\s+android:value=")[^"]*(")',
        lambda match: f"{match.group(1)}{key}{match.group(2)}",
        x,
        count=1,
    )
if driver and "ForegroundService" not in x:
    x = x.replace("</application>",
        '    <service android:name="com.pravera.flutter_foreground_task.service.ForegroundService"\n'
        '        android:foregroundServiceType="location" android:exported="false"\n'
        '        tools:replace="android:foregroundServiceType"/>\n    </application>', 1)

if facebook_app_id:
    for metadata_name, string_name in (
        ("com.facebook.sdk.ApplicationId", "facebook_app_id"),
        ("com.facebook.sdk.ClientToken", "facebook_client_token"),
    ):
        pattern = rf'(<meta-data\s+android:name="{re.escape(metadata_name)}"\s+android:value=")[^"]*(")'
        replacement = lambda match, value=string_name: f'{match.group(1)}@string/{value}{match.group(2)}'
        if re.search(pattern, x):
            x = re.sub(pattern, replacement, x, count=1)
        else:
            x = x.replace(
                "</application>",
                f'    <meta-data android:name="{metadata_name}" android:value="@string/{string_name}"/>\n'
                "    </application>",
                1,
            )
    if "com.facebook.FacebookActivity" not in x:
        x = x.replace("</application>",
            '    <activity android:name="com.facebook.FacebookActivity"\n'
            '        android:configChanges="keyboard|keyboardHidden|screenLayout|screenSize|orientation"\n'
            '        android:label="@string/app_name" android:exported="false"/>\n    </application>', 1)

    strings = root / "android/app/src/main/res/values/strings.xml"
    strings.parent.mkdir(parents=True, exist_ok=True)
    resources = strings.read_text(encoding="utf-8") if strings.exists() else "<resources>\n</resources>\n"
    for name, value in (("facebook_app_id", facebook_app_id),
                        ("facebook_client_token", facebook_client_token)):
        entry = f'<string name="{name}">{html.escape(value)}</string>'
        pattern = rf'<string name="{name}">.*?</string>'
        if re.search(pattern, resources):
            resources = re.sub(pattern, entry, resources, count=1)
        else:
            resources = resources.replace("</resources>", f"    {entry}\n</resources>", 1)
    strings.write_text(resources, encoding="utf-8")

manifest.write_text(x, encoding="utf-8")

# minSdk >= 23 (flutter_secure_storage)
for g in (root / "android/app/build.gradle.kts", root / "android/app/build.gradle"):
    if g.exists():
        t = g.read_text(encoding="utf-8")
        t2 = re.sub(r"minSdk(Version)?\s*=?\s*(flutter\.minSdkVersion|\d+)", "minSdk = 23" if g.suffix == ".kts" else "minSdkVersion 23", t, count=1)
        if t2 != t:
            g.write_text(t2, encoding="utf-8")
print(f"OK : {manifest} patché (minSdk 23, permissions, services et OAuth configurés).")
