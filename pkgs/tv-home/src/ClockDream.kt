package dev.dotfiles.tvhome

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.service.dreams.DreamService
import android.view.View
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

private val time = DateTimeFormatter.ofPattern("h:mm", Locale.US)
private val date = DateTimeFormatter.ofPattern("EEEE, MMMM d", Locale.US)

val LocalDateTime.clock: String get() = time.format(this)
val LocalDateTime.day: String get() = date.format(this)

class ClockDream : DreamService() {
    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        isInteractive = false
        isFullscreen = true
        isScreenBright = false
        setContentView(Clock(this))
    }

    private class Clock(
        context: Context,
    ) : View(context) {
        private val config = Config(context)
        private val theme = config.theme
        private val blur = config.blur(theme)
        private val screen = RectF(0f, 0f, 1920f, 1080f)
        private val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

        override fun onDraw(canvas: Canvas) {
            val now = LocalDateTime.now()
            val x = 96f + now.minute % 6 * 24
            val y = 930f - now.minute / 6 % 5 * 30
            canvas.scale(width / 1920f, height / 1080f)
            canvas.drawBitmap(blur, null, screen, paint)
            canvas.drawColor(0x90000000.toInt())
            with(paint) {
                typeface = config.thin
                textSize = 300f
                letterSpacing = -0.04f
                color = theme.bright
            }
            canvas.drawText(now.clock, x, y, paint)
            with(paint) {
                typeface = config.regular
                textSize = 30f
                letterSpacing = 0f
                color = theme.accent
            }
            canvas.drawText(now.day, x + 12, y + 70, paint)
            postInvalidateDelayed(60_000L - now.second * 1000)
        }
    }
}
