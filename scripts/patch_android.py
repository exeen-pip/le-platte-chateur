"""Вставляет разрешения и ресиверы уведомлений в AndroidManifest.xml.

Файлы android/ генерируются `flutter create` в CI, поэтому патчим их на месте.
"""
import sys

p = 'android/app/src/main/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()

if 'POST_NOTIFICATIONS' not in s:
    s = s.replace(
        '</manifest>',
        '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
        '    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>\n'
        '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
        '</manifest>')

if 'ScheduledNotificationReceiver' not in s:
    s = s.replace(
        '</application>',
        '        <receiver android:enabled="true" android:exported="false" '
        'android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />\n'
        '        <receiver android:enabled="true" android:exported="false" '
        'android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
        '            <intent-filter>\n'
        '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
        '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
        '            </intent-filter>\n'
        '        </receiver>\n'
        '    </application>')

open(p, 'w', encoding='utf-8').write(s)
print('manifest patched')

# --- Core library desugaring для flutter_local_notifications ---
import os
import re

DESUGAR_LIB = 'com.android.tools:desugar_jdk_libs:2.1.4'

for path in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if not os.path.exists(path):
        continue
    g = open(path, encoding='utf-8').read()
    kts = path.endswith('.kts')
    flag = 'isCoreLibraryDesugaringEnabled = true' if kts else 'coreLibraryDesugaringEnabled true'
    dep = ('coreLibraryDesugaring("%s")' % DESUGAR_LIB) if kts else ("coreLibraryDesugaring '%s'" % DESUGAR_LIB)
    if 'esugaringEnabled' not in g:
        g = re.sub(r'(compileOptions\s*\{)', lambda m: m.group(1) + '\n        ' + flag, g, count=1)
    if 'desugar_jdk_libs' not in g:
        if re.search(r'dependencies\s*\{', g):
            g = re.sub(r'(dependencies\s*\{)', lambda m: m.group(1) + '\n    ' + dep, g, count=1)
        else:
            g += '\ndependencies {\n    %s\n}\n' % dep
    open(path, 'w', encoding='utf-8').write(g)
    print('gradle patched:', path)

# --- Подпись release-APK стабильным ключом ---
# Раньше каждая сборка подписывалась свежим debug-ключом раннера, из-за чего
# телефон не мог обновить приложение (нужно было удалять и терять данные).
# Теперь: ключ upload-keystore.jks лежит в репозитории; если его нет (первый
# прогон) — генерируем и выкладываем артефактом, затем коммитим в репо.
import subprocess

KS_PATH = 'android/app/upload-keystore.jks'
KS_PASS = 'lpc-upload-2026'

if not os.path.exists(KS_PATH):
    keytool = os.environ.get('KEYTOOL', 'keytool')
    try:
        subprocess.run(
            [
                keytool, '-genkeypair', '-v',
                '-keystore', KS_PATH,
                '-storetype', 'PKCS12',
                '-storepass', KS_PASS,
                '-keypass', KS_PASS,
                '-alias', 'upload',
                '-keyalg', 'RSA', '-keysize', '2048',
                '-validity', '10950',
                '-dname', 'CN=Le Platte-Chateur, OU=Exeen, O=Exeen, C=RU',
            ],
            check=True,
        )
        print('keystore generated: commit android/app/upload-keystore.jks!')
    except Exception as e:  # noqa: BLE001
        print('keystore generation FAILED:', e)
        sys.exit(1)
else:
    print('keystore found in repo, reusing')

for path in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    if not os.path.exists(path):
        continue
    g = open(path, encoding='utf-8').read()
    kts = path.endswith('.kts')
    if 'upload-keystore.jks' not in g:
        if kts:
            signing = (
                'signingConfigs {\n'
                '        create("release") {\n'
                '            storeFile = file("upload-keystore.jks")\n'
                '            storePassword = "' + KS_PASS + '"\n'
                '            keyAlias = "upload"\n'
                '            keyPassword = "' + KS_PASS + '"\n'
                '        }\n'
                '    }\n\n    '
            )
            g = g.replace('buildTypes {', signing + 'buildTypes {', 1)
            g = g.replace(
                'signingConfig = signingConfigs.getByName("debug")',
                'signingConfig = signingConfigs.getByName("release")',
            )
        else:
            signing = (
                'signingConfigs {\n'
                '        release {\n'
                "            storeFile file('upload-keystore.jks')\n"
                "            storePassword '" + KS_PASS + "'\n"
                "            keyAlias 'upload'\n"
                "            keyPassword '" + KS_PASS + "'\n"
                '        }\n'
                '    }\n\n    '
            )
            g = g.replace('buildTypes {', signing + 'buildTypes {', 1)
            g = g.replace(
                'signingConfig signingConfigs.debug',
                'signingConfig signingConfigs.release',
            )
        open(path, 'w', encoding='utf-8').write(g)
        print('signing patched:', path)
    else:
        print('signing already configured:', path)
