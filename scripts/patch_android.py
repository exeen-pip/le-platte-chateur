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
