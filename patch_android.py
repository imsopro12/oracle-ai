p = "android/app/src/main/AndroidManifest.xml"
s = open(p).read()
perms = "".join(f'<uses-permission android:name="android.permission.{n}"/>' for n in ["INTERNET", "RECORD_AUDIO"])
s = s.replace("<application", perms + '<application android:usesCleartextTraffic="true"', 1)
q = "".join(f'<intent><action android:name="{a}"/></intent>' for a in ["android.speech.RecognitionService", "android.intent.action.TTS_SERVICE"])
q += '<intent><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent>'
s = s.replace("<queries>", "<queries>" + q, 1)
open(p, "w").write(s)

import os, shutil
for src, dst in [("OracleService.kt", "kotlin/com/myoracle/oracle_os"), ("oracle_service.xml", "res/xml")]:
    os.makedirs("android/app/src/main/" + dst, exist_ok=True)
    shutil.copy("android_extra/" + src, "android/app/src/main/" + dst)
service = """<service android:name=".OracleService" android:label="ORACLE orb" android:exported="false"
 android:permission="android.permission.BIND_ACCESSIBILITY_SERVICE">
 <intent-filter><action android:name="android.accessibilityservice.AccessibilityService"/></intent-filter>
 <meta-data android:name="android.accessibilityservice" android:resource="@xml/oracle_service"/>
</service></application>"""
s = open(p).read().replace("</application>", service, 1)
open(p, "w").write(s)
