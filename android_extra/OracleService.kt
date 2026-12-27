package com.myoracle.oracle_os

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Color
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.UtteranceProgressListener
import android.widget.Toast
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.widget.Button
import android.widget.LinearLayout

class OracleService : AccessibilityService() {
    private var box: LinearLayout? = null
    private var tts: TextToSpeech? = null
    private val handler = Handler(Looper.getMainLooper())
    private val items = mutableListOf<View>()
    private val collapse = Runnable { show(false) }

    private var ears: SpeechRecognizer? = null
    private var orbView: Button? = null
    private var listening = false
    private var talking = false
    private var awakeUntil = 0L
    private val restart = Runnable { listen() }

    private fun again() {
        handler.removeCallbacks(restart)
        if (listening && !talking) handler.postDelayed(restart, 600)
    }

    private fun say(text: String) {
        talking = true
        ears?.cancel()
        if (tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "oracle") != TextToSpeech.SUCCESS) done()
    }

    private fun done() { talking = false; again() }

    private fun setListening(on: Boolean) {
        if (on && (checkSelfPermission(android.Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED
                || !SpeechRecognizer.isRecognitionAvailable(this))) {
            Toast.makeText(this, "Allow the microphone: open ORACLE and tap Start listening once", Toast.LENGTH_LONG).show()
            return
        }
        listening = on
        orbView?.text = if (on) "O 🎙" else "O"
        handler.removeCallbacks(restart)
        ears?.destroy()
        ears = null
        if (!on) return
        ears = SpeechRecognizer.createSpeechRecognizer(this).apply {
            setRecognitionListener(object : RecognitionListener {
                override fun onResults(r: Bundle?) {
                    r?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()?.let { heard(it) }
                    again()
                }
                override fun onError(error: Int) { again() }
                override fun onReadyForSpeech(b: Bundle?) {}
                override fun onBeginningOfSpeech() {}
                override fun onRmsChanged(v: Float) {}
                override fun onBufferReceived(b: ByteArray?) {}
                override fun onEndOfSpeech() {}
                override fun onPartialResults(b: Bundle?) {}
                override fun onEvent(type: Int, b: Bundle?) {}
            })
        }
        listen()
    }

    private fun listen() {
        if (!listening || talking) return
        ears?.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-IN"))
    }

    private fun heard(words: String) {
        var c = words.lowercase().trim()
        val now = System.currentTimeMillis()
        if (c.contains("hey oracle")) {
            c = c.substringAfter("hey oracle").replaceFirst(Regex("^s\\b"), "").trim()
            awakeUntil = now + 15000
            show(true)
            if (c.isEmpty()) { say("Main haazir hoon sir."); return }
        } else if (now > awakeUntil) return
        awakeUntil = now + 15000
        show(true)
        when {
            c.startsWith("open ") -> open(c.removePrefix("open ").trim())
            c == "scroll down" -> swipe(0.75f, 0.3f)
            c == "scroll up" -> swipe(0.3f, 0.75f)
            c == "go back" || c == "back" -> performGlobalAction(GLOBAL_ACTION_BACK)
            c == "go home" || c == "home" -> performGlobalAction(GLOBAL_ACTION_HOME)
            c.startsWith("read") -> read()
            c == "stop listening" -> setListening(false)
        }
    }

    private fun open(name: String) {
        val apps = packageManager.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
        fun key(t: CharSequence) = t.toString().lowercase().replace(" ", "")
        val app = apps.firstOrNull { key(it.loadLabel(packageManager)) == key(name) }
            ?: apps.firstOrNull { key(it.loadLabel(packageManager)).startsWith(key(name)) }
        val pkg = app?.activityInfo?.packageName
        val launch = pkg?.let { packageManager.getLaunchIntentForPackage(it) }
        if (launch == null) { say("I could not find $name"); return }
        startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        handler.postDelayed({
            say(if (rootInActiveWindow?.packageName == pkg) "$name is open" else "I could not confirm that $name opened")
        }, 2500)
    }

    override fun onServiceConnected() {
        tts = TextToSpeech(this) {}
        tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) {}
            override fun onDone(id: String?) { handler.post { done() } }
            @Deprecated("Deprecated in Java")
            override fun onError(id: String?) { handler.post { done() } }
            override fun onStop(id: String?, interrupted: Boolean) { handler.post { done() } }
        })
        val layout = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; gravity = Gravity.END }
        val orb = button("O") { show(items.first().visibility == View.GONE) }
        orb.background = GradientDrawable(GradientDrawable.Orientation.TL_BR,
            intArrayOf(Color.parseColor("#9B5CFF"), Color.parseColor("#35D9FF"))).apply { shape = GradientDrawable.OVAL }
        orbView = orb
        val size = (56 * resources.displayMetrics.density).toInt()
        layout.addView(orb, LinearLayout.LayoutParams(size, size))
        listOf<Pair<String, () -> Unit>>(
            "Hey Oracle on/off" to { setListening(!listening) },
            "Scroll down" to { swipe(0.75f, 0.3f) },
            "Scroll up" to { swipe(0.3f, 0.75f) },
            "Read screen" to { read() },
            "Back" to { performGlobalAction(GLOBAL_ACTION_BACK); Unit },
            "Home" to { performGlobalAction(GLOBAL_ACTION_HOME); Unit },
            "Stop speaking" to { tts?.stop(); Unit },
            "Turn off orb" to { disableSelf() }
        ).forEach { (name, act) ->
            val b = button(name, act)
            items.add(b)
            layout.addView(b)
        }
        val params = WindowManager.LayoutParams(-2, -2,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE, PixelFormat.TRANSLUCENT)
        params.gravity = Gravity.END or Gravity.CENTER_VERTICAL
        getSystemService(WindowManager::class.java).addView(layout, params)
        box = layout
        show(false)
    }

    private fun button(name: String, act: () -> Unit) = Button(this).apply {
        text = name
        isAllCaps = false
        setOnClickListener { act(); if (name != "O") show(true) }
    }

    private fun show(open: Boolean) {
        items.forEach { it.visibility = if (open) View.VISIBLE else View.GONE }
        handler.removeCallbacks(collapse)
        if (open) handler.postDelayed(collapse, 15000)
    }

    private fun swipe(from: Float, to: Float) {
        val m = resources.displayMetrics
        val path = Path().apply {
            moveTo(m.widthPixels / 2f, m.heightPixels * from)
            lineTo(m.widthPixels / 2f, m.heightPixels * to)
        }
        dispatchGesture(GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 350)).build(), null, null)
    }

    private fun read() {
        val found = mutableListOf<String>()
        fun walk(n: AccessibilityNodeInfo?) {
            if (n == null || found.size >= 15) return
            if (n.isVisibleToUser && !n.isPassword) {
                val t = (n.text ?: n.contentDescription)?.toString()
                if (!t.isNullOrBlank()) found.add(t)
            }
            for (i in 0 until n.childCount) walk(n.getChild(i))
        }
        walk(rootInActiveWindow)
        say(if (found.isEmpty()) "No readable text found" else found.joinToString(". "))
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}
    override fun onInterrupt() { tts?.stop() }

    override fun onDestroy() {
        listening = false
        handler.removeCallbacksAndMessages(null)
        ears?.destroy()
        box?.let { getSystemService(WindowManager::class.java).removeView(it) }
        tts?.shutdown()
        super.onDestroy()
    }
}
