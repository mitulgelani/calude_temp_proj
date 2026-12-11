#!/usr/bin/env python3
"""Run after `flutter create .` — applies Lumora's branding and release settings
to the generated android/ and web/ folders (icons, name, portrait lock, signing)."""
import os, re, shutil, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
B = os.path.join(ROOT, 'branding')

def edit(path, fn):
    p = os.path.join(ROOT, path)
    if not os.path.exists(p):
        print('skip (missing):', path); return
    s = open(p, encoding='utf-8').read(); s2 = fn(s)
    open(p, 'w', encoding='utf-8').write(s2); print('patched', path)

def copy(src, dst):
    d = os.path.join(ROOT, dst); os.makedirs(os.path.dirname(d), exist_ok=True)
    shutil.copyfile(os.path.join(B, src), d)

# ---------------- Android
if os.path.isdir(os.path.join(ROOT, 'android')):
    def manifest(s):
        s = re.sub(r'android:label="[^"]*"', 'android:label="Lumora"', s, count=1)
        if 'screenOrientation' not in s:
            s = s.replace('android:name=".MainActivity"', 'android:name=".MainActivity"\n            android:screenOrientation="portrait"', 1)
        return s
    edit('android/app/src/main/AndroidManifest.xml', manifest)

    for d in ('mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'):
        copy(f'ic_launcher_{d}.png', f'android/app/src/main/res/mipmap-{d}/ic_launcher.png')
    copy('ic_launcher_foreground.png', 'android/app/src/main/res/drawable-nodpi/ic_launcher_foreground.png')
    copy('ic_launcher_background.png', 'android/app/src/main/res/drawable-nodpi/ic_launcher_background.png')
    adaptive = os.path.join(ROOT, 'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml')
    os.makedirs(os.path.dirname(adaptive), exist_ok=True)
    open(adaptive, 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
''')

    # Release signing: uses android/key.properties when present (CI writes it from secrets),
    # otherwise falls back to debug keys so local release builds still run.
    def gradle_kts(s):
        if 'keystoreProperties' in s:
            return s
        s = 'import java.io.FileInputStream\nimport java.util.Properties\n\n' + s
        loader = '''val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

'''
        s = re.sub(r'(?m)^android \{', loader + 'android {', s, count=1)
        signing = '''    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {'''
        s = s.replace('    buildTypes {', signing, 1)
        s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                      'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', 1)
        return s
    def gradle_groovy(s):
        if 'keystoreProperties' in s:
            return s
        loader = '''def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

'''
        s = re.sub(r'(?m)^android \{', loader + 'android {', s, count=1)
        s = s.replace('    buildTypes {', '''    signingConfigs {
        release {
            if (keystorePropertiesFile.exists()) {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }

    buildTypes {''', 1)
        s = s.replace('signingConfig = signingConfigs.debug', 'signingConfig = keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug', 1)
        s = s.replace('signingConfig signingConfigs.debug', 'signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug', 1)
        return s
    edit('android/app/build.gradle.kts', gradle_kts)
    edit('android/app/build.gradle', gradle_groovy)

# ---------------- Web
if os.path.isdir(os.path.join(ROOT, 'web')):
    for s in (192, 512):
        copy(f'web-Icon-{s}.png', f'web/icons/Icon-{s}.png')
        copy(f'web-Icon-maskable-{s}.png', f'web/icons/Icon-maskable-{s}.png')
    copy('web-favicon.png', 'web/favicon.png')
    copy('og-image.png', 'web/og-image.png')
    def index(s):
        s = re.sub(r'<title>.*?</title>', '<title>Lumora — Liquid Light Sort</title>', s, flags=re.S)
        meta = '''<meta name="theme-color" content="#160E3F">
  <meta property="og:title" content="Lumora — Liquid Light Sort">
  <meta property="og:description" content="A premium liquid-sort puzzle. 400 hand-tuned levels. Every graphic and sound generated in code. Built by Mitul Gelani.">
  <meta property="og:image" content="og-image.png">
  <meta name="twitter:card" content="summary_large_image">
  <style>html,body{background:#160E3F;}</style>
'''
        if 'og:title' not in s:
            s = s.replace('</head>', '  ' + meta + '</head>', 1)
        s = re.sub(r'<meta name="description" content="[^"]*">', '<meta name="description" content="Lumora — a premium liquid-sort puzzle.">', s)
        return s
    edit('web/index.html', index)
    def manifest(s):
        s = re.sub(r'"name":\s*"[^"]*"', '"name": "Lumora"', s)
        s = re.sub(r'"short_name":\s*"[^"]*"', '"short_name": "Lumora"', s)
        s = re.sub(r'"background_color":\s*"[^"]*"', '"background_color": "#160E3F"', s)
        s = re.sub(r'"theme_color":\s*"[^"]*"', '"theme_color": "#160E3F"', s)
        s = re.sub(r'"orientation":\s*"[^"]*"', '"orientation": "portrait-primary"', s)
        s = re.sub(r'"description":\s*"[^"]*"', '"description": "Lumora — Liquid Light Sort"', s)
        return s
    edit('web/manifest.json', manifest)
print('done')
