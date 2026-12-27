import ctypes, os, threading, time, tkinter as tk
from pathlib import Path
import pyttsx3
import speech_recognition as sr

listening, awake_until = False, 0.0

def apps():
    found = {}
    for root in (os.environ["APPDATA"], os.environ["PROGRAMDATA"]):
        for f in Path(root, "Microsoft/Windows/Start Menu/Programs").rglob("*.lnk"):
            found[f.stem.lower().replace(" ", "")] = f
    return found

def handle(c, say):
    global listening
    if c.startswith("open "):
        name, table = c[5:].replace(" ", ""), apps()
        key = name if name in table else next((k for k in table if name and name in k and "uninstall" not in k), None)
        if key:
            os.startfile(table[key])
            say(f"Asked Windows to open {c[5:]}")
        elif name == "youtube":
            os.startfile("https://www.youtube.com")
            say("Asked Windows to open YouTube")
        else:
            say(f"I could not find {c[5:]}")
    elif c in ("scroll down", "scroll up"):
        ctypes.windll.user32.mouse_event(0x0800, 0, 0, -600 if c.endswith("down") else 600, 0)
    elif c == "stop listening":
        listening = False

def worker():
    global awake_until, listening
    voice, ear = pyttsx3.init(), sr.Recognizer()
    def say(text):
        voice.say(text)
        voice.runAndWait()
    while True:
        if not listening:
            time.sleep(0.3)
            continue
        try:
            with sr.Microphone() as mic:
                audio = ear.listen(mic, timeout=4, phrase_time_limit=7)
            if not listening:
                continue
            c = ear.recognize_google(audio, language="en-IN").lower()
            if "hey oracle" in c:
                c = c.split("hey oracle", 1)[1].removeprefix("s ").strip()
                awake_until = time.time() + 15
                if not c:
                    say("Main haazir hoon sir.")
            elif time.time() > awake_until:
                continue
            if c:
                handle(c, say)
            awake_until = time.time() + 15
        except (sr.WaitTimeoutError, sr.UnknownValueError):
            pass
        except Exception as e:
            listening = False
            say("Voice stopped. " + str(e)[:80])

root = tk.Tk()
root.overrideredirect(True)
root.attributes("-topmost", True)
root.attributes("-transparentcolor", "black")
canvas = tk.Canvas(root, width=90, height=90, bg="black", highlightthickness=0)
canvas.pack()
dot = canvas.create_oval(0, 0, 0, 0, width=3)
canvas.create_text(45, 45, text="O", fill="white", font=("Segoe UI", 18, "bold"))

def toggle(_):
    global listening
    listening = not listening

def draw():
    r = 40 if time.time() < awake_until else 24
    canvas.coords(dot, 45 - r, 45 - r, 45 + r, 45 + r)
    canvas.itemconfig(dot, fill="#5b2bb5", outline="#35d9ff" if listening else "#666666")
    root.after(200, draw)

canvas.bind("<Button-1>", toggle)
canvas.bind("<Button-3>", lambda _: root.destroy())
root.geometry(f"90x90+{root.winfo_screenwidth() - 90}+{root.winfo_screenheight() // 2}")
threading.Thread(target=worker, daemon=True).start()
draw()
root.mainloop()
