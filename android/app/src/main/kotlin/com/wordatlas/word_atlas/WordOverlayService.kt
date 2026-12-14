package com.wordatlas.word_atlas

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.PixelFormat
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import androidx.core.app.NotificationCompat
import kotlin.random.Random

/// Foreground service that shows a word card overlay whenever the
/// screen turns on (WordBit-style lockscreen learning).
class WordOverlayService : Service() {

    private var overlayView: View? = null

    private val screenOn = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == Intent.ACTION_SCREEN_ON) showCard()
        }
    }

    override fun onCreate() {
        super.onCreate()
        val channel = NotificationChannel(
            "overlay", "Kilit ekranı kelimesi",
            NotificationManager.IMPORTANCE_MIN
        )
        getSystemService(NotificationManager::class.java)
            .createNotificationChannel(channel)
        startForeground(
            9,
            NotificationCompat.Builder(this, "overlay")
                .setContentTitle("Bilge — kelime gösterimi aktif")
                .setSmallIcon(R.mipmap.ic_launcher)
                .build()
        )
        val flags =
            if (Build.VERSION.SDK_INT >= 34) RECEIVER_NOT_EXPORTED else 0
        registerReceiver(
            screenOn, IntentFilter(Intent.ACTION_SCREEN_ON), flags)
    }

    private fun showCard() {
        if (overlayView != null || !Settings.canDrawOverlays(this)) return
        val words = getSharedPreferences("bilge_overlay", MODE_PRIVATE)
            .getStringSet("words", emptySet())?.toList() ?: return
        if (words.isEmpty()) return

        val wm = getSystemService(WINDOW_SERVICE) as WindowManager
        val v = LayoutInflater.from(this)
            .inflate(R.layout.overlay_word, null)
        val parts =
            words[Random.nextInt(words.size)].split("|", limit = 2)
        v.findViewById<TextView>(R.id.ov_word).text =
            parts.getOrNull(0) ?: ""
        v.findViewById<TextView>(R.id.ov_mean).text =
            parts.getOrNull(1) ?: ""
        v.findViewById<View>(R.id.ov_close)
            .setOnClickListener { hide() }
        v.findViewById<View>(R.id.ov_card).setOnClickListener {
            startActivity(
                Intent(this, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT
        )
        lp.gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
        lp.y = 140
        wm.addView(v, lp)
        overlayView = v
        Handler(Looper.getMainLooper())
            .postDelayed({ hide() }, 12000)
    }

    private fun hide() {
        val v = overlayView ?: return
        try {
            (getSystemService(WINDOW_SERVICE) as WindowManager)
                .removeView(v)
        } catch (_: Exception) {
        }
        overlayView = null
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(screenOn)
        } catch (_: Exception) {
        }
        hide()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        fun start(c: Context) {
            c.startForegroundService(
                Intent(c, WordOverlayService::class.java))
        }

        fun stop(c: Context) {
            c.stopService(Intent(c, WordOverlayService::class.java))
        }
    }
}
