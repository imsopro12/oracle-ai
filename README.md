# ORACLE OS

## Build the APK and Windows installer (on a PC)
1. Create a GitHub repository and upload everything in this folder, including `.github`.
2. Open Actions > Build apps. When it finishes, download `android-apk` and `windows-installer`.

## Run the AI server (on your PC)
    cd backend
    pip install -r requirements.txt
    set GEMINI_API_KEY=your_key
    set ORACLE_TOKEN=a_long_random_password
    uvicorn server:app --host 0.0.0.0 --port 8000

(macOS/Linux: use `export` instead of `set`.)

In the app's Settings enter the token and the server address:
Windows `http://127.0.0.1:8000`, phone `http://YOUR-PC-IP:8000` (same Wi-Fi).
Traffic is unencrypted HTTP: use a trusted home network only.

## Limits of this version
- Voice and the orb work only while the app is open; the in-app orb stays inside the app.
- Windows voice input depends on the speech plugin and is untested.
- The APK is debug-signed: uninstall the old one before installing a new build.
- Not built yet: OCR and visual understanding, background wake word, memory,
  files and images, tapping items by voice.

## Android floating orb
Settings > Accessibility > ORACLE orb > turn on. If it is greyed out (Android 13+):
App info for oracle_os > three-dot menu > Allow restricted settings.
Tap the orb for Scroll, Read screen, Back and Home. It closes after 15 seconds.
Read screen speaks visible text aloud on the phone; nothing is sent to the server.

## Hey Oracle and opening apps
Android: tap Start listening once in the app to allow the microphone, tap Stop listening,
then tap the orb > Hey Oracle on/off. Say "Hey Oracle, open YouTube".
Windows: run ORACLE Orb, click the orb to turn the microphone on (cyan). Right-click quits.
Scrolling on Windows applies to the window under the mouse pointer.
While listening, speech goes to your device's or Google's speech service.
Background listening is untested, may beep or be stopped by some phones, and uses battery.

## Oracle Sight
Tap Oracle Sight in the app, or with Start listening on say "Hey Oracle, Oracle Sight" (add "off" to stop). Reduced motion in Settings skips the animation.
