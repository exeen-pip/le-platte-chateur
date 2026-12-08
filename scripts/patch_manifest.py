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
