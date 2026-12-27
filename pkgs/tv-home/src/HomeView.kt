package dev.dotfiles.tvhome

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffColorFilter
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.SystemClock
import android.provider.Settings
import android.text.TextPaint
import android.text.TextUtils
import android.view.View
import android.view.animation.PathInterpolator
import java.time.LocalDateTime
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.sign

private const val LEFT = 48f
private const val TOP = 48f
private const val WIDTH = 1824f
private const val HEIGHT = 968f
private const val GAP = 12f
private const val RADIUS = 5f
private const val PAD = 28f
private const val HEADER = 82f
private const val APP_ROW = 94f
private const val INPUT_ROW = 82f
private const val APP_LINES = 9
private const val MOVE_MS = 180f
private const val SWITCH_MS = 280f
private const val PAGES = 3
private const val WIFI_LEVELS = 4

private class Row(
    val label: String,
    val note: String = "",
    val swatches: List<Int> = emptyList(),
    val size: Float = 31f,
    val icon: Bitmap? = null,
    val action: () -> Unit,
) {
    val box = RectF()
}

private class Pane(
    val title: String,
    x: Float,
    y: Float,
    w: Float,
    h: Float,
    val rows: List<Row> = emptyList(),
    val clock: Boolean = false,
) {
    val box =
        RectF(
            LEFT + x * WIDTH + inner(x > 0),
            TOP + y * HEIGHT + inner(y > 0),
            LEFT + (x + w) * WIDTH - inner(x + w < 0.999f),
            TOP + (y + h) * HEIGHT - inner(y + h < 0.999f),
        )

    private fun inner(shared: Boolean) = if (shared) GAP / 2 else 0f

    val content = box.top + if (title.isEmpty()) PAD else HEADER

    fun stack(tallest: Float) =
        apply {
            val height = ((box.bottom - PAD - content) / rows.size).coerceAtMost(tallest)
            rows.forEachIndexed { i, row ->
                val top = content + i * height
                row.box.set(box.left + PAD, top, box.right - PAD, top + height)
            }
        }
}

/** Draws in a 1920x1080 space scaled to the view. */
class HomeView(
    private val home: HomeActivity,
    private val config: Config,
) : View(home) {
    private val ease = PathInterpolator(0.23f, 1f, 0.32f, 1f)
    private val text = TextPaint(Paint.ANTI_ALIAS_FLAG)
    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val image = Paint(Paint.FILTER_BITMAP_FLAG)
    private val frost = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val tint = Paint(Paint.FILTER_BITMAP_FLAG)
    private val screen = RectF(0f, 0f, 1920f, 1080f)
    private val area = RectF()
    private val from = RectF()
    private val mark = RectF()
    private val focus = mutableMapOf<Int, String>()

    private lateinit var theme: Theme
    private lateinit var wallpaper: Bitmap
    private var panes = emptyList<Pane>()
    private var selected: Row? = null
    private var playing: Playing? = null
    private var signal: Int? = null
    private var workspace = 1
    private var scroll = 0
    private var direction = 0
    private var moved = 0L
    private var switched = 0L

    init {
        load()
    }

    private fun load() {
        theme = config.theme
        wallpaper = config.wallpaper(theme)
        val blur = config.blur(theme)
        frost.shader =
            BitmapShader(blur, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply { setScale(1920f / blur.width, 1080f / blur.height) })
            }
    }

    fun refresh() {
        playing = MediaAccess.current(home)
        signal = home.signal()
        panes =
            when (workspace) {
                1 -> watch()
                2 -> listOf(apps())
                else -> system()
            }
        val rows = panes.flatMap { it.rows }
        val wanted = focus[workspace] ?: theme.title
        selected = rows.find { it.label == wanted } ?: rows.firstOrNull()
        invalidate()
    }

    fun refreshSignal() {
        val next = home.signal()
        if (next == signal) return
        signal = next
        invalidate()
    }

    private fun watch(): List<Pane> {
        val apps = home.homeApps().map { Row(it.label, size = 50f, icon = config.icon(it.pkg)) { home.launch(it.pkg) } }
        val inputs = inputs()
        val split = if (inputs.isEmpty()) 1f else 1 - (HEADER + PAD + INPUT_ROW * inputs.size) / HEIGHT
        return listOfNotNull(
            Pane("", 0f, 0f, 0.62f, 1f, apps).stack(152f),
            Pane("", 0.62f, 0f, 0.38f, split, clock = true),
            if (inputs.isEmpty()) null else Pane("Inputs", 0.62f, split, 0.38f, 1 - split, inputs).stack(INPUT_ROW),
        )
    }

    private fun apps(): Pane {
        val rows = home.allApps().map { Row(it.label, size = 38f, icon = config.icon(it.pkg)) { home.launch(it.pkg) } }
        return Pane("Apps", 0f, 0f, 1f, 1f, rows).apply {
            val column = (box.width() - 3 * PAD) / 2
            rows.forEachIndexed { i, row ->
                val x = box.left + PAD + i % 2 * (column + PAD)
                val y = content + (i / 2 - scroll) * APP_ROW
                row.box.set(x, y, x + column, y + APP_ROW)
            }
        }
    }

    private fun inputs() =
        home.inputs().map {
            Row(it.label, note = if (it.connected) "Connected" else "", size = 34f) { home.open(it.intent) }
        }

    private fun system(): List<Pane> {
        val themes = config.themes.map { Row(it.title, swatches = it.swatches, size = 42f) { choose(it) } }
        val actions =
            listOf(
                Row("Settings", size = 42f) { home.open(Intent(Settings.ACTION_SETTINGS)) },
                Row("Network", size = 42f) { home.open(Intent(Settings.ACTION_WIFI_SETTINGS)) },
            )
        return listOf(
            Pane("Theme", 0f, 0f, 0.62f, 1f, themes).stack(130f),
            Pane("System", 0.62f, 0f, 0.38f, 1f, actions).stack(130f),
        )
    }

    private fun choose(next: Theme) {
        config.theme = next
        load()
        refresh()
    }

    fun show(next: Int) {
        if (next !in 1..PAGES || next == workspace) return
        direction = (next - workspace).sign
        workspace = next
        switched = SystemClock.uptimeMillis()
        moved = 0
        scroll = 0
        focus.remove(next)
        refresh()
    }

    fun press() {
        selected?.action?.invoke()
    }

    fun move(
        dx: Int,
        dy: Int,
    ) {
        val row = selected
        val next = row?.let { nearest(it, dx, dy) }
        if (row == null || next == null) {
            if (dx != 0) show(workspace + dx)
            return
        }
        val pane = panes.first { next in it.rows }
        from.set(if (row in pane.rows) row.box else next.box)
        moved = SystemClock.uptimeMillis()
        selected = next
        focus[workspace] = next.label
        if (workspace == 2) scrollTo(pane.rows.indexOf(next) / 2)
        invalidate()
    }

    private fun scrollTo(line: Int) {
        val next = scroll.coerceIn(max(0, line - APP_LINES + 1), line)
        if (next == scroll) return
        from.offset(0f, (scroll - next) * APP_ROW)
        scroll = next
        refresh()
    }

    private fun nearest(
        row: Row,
        dx: Int,
        dy: Int,
    ): Row? {
        val a = row.box

        fun cost(b: RectF): Float? {
            val ahead =
                when {
                    dx > 0 -> b.left - a.right
                    dx < 0 -> a.left - b.right
                    dy > 0 -> b.top - a.bottom
                    else -> a.top - b.bottom
                }
            val apart = if (dx != 0) max(b.top - a.bottom, a.top - b.bottom) else max(b.left - a.right, a.left - b.right)
            val offset = if (dx != 0) b.centerY() - a.centerY() else b.centerX() - a.centerX()
            if (ahead < -2 || (dy != 0 && apart > 0)) return null
            return ahead + max(0f, apart) * 4 + abs(offset) * 0.3f
        }
        return panes
            .flatMap { it.rows }
            .filter { it !== row }
            .mapNotNull { other -> cost(other.box)?.let { other to it } }
            .minByOrNull { it.second }
            ?.first
    }

    override fun onDraw(canvas: Canvas) {
        val now = SystemClock.uptimeMillis()
        val date = LocalDateTime.now()
        val enter = progress(now - switched, SWITCH_MS)
        val slide = progress(now - moved, MOVE_MS)
        selected?.box?.let {
            mark.set(
                mix(from.left, it.left, slide),
                mix(from.top, it.top, slide),
                mix(from.right, it.right, slide),
                mix(from.bottom, it.bottom, slide),
            )
        }
        canvas.scale(width / 1920f, height / 1080f)
        canvas.drawBitmap(wallpaper, null, screen, image)
        val saved = canvas.save()
        canvas.translate((1 - enter) * 70 * direction, 0f)
        panes.forEach { canvas.pane(it, date) }
        canvas.restoreToCount(saved)
        canvas.status(date)
        canvas.pages()
        if (enter < 1 || slide < 1) postInvalidateOnAnimation()
    }

    private fun progress(
        elapsed: Long,
        duration: Float,
    ) = ease.getInterpolation((elapsed / duration).coerceAtMost(1f))

    private fun mix(
        a: Float,
        b: Float,
        t: Float,
    ) = a + (b - a) * t

    private fun Int.fade(alpha: Float) = (this and 0xffffff) or ((alpha * 255).toInt() shl 24)

    private fun Canvas.glass(
        box: RectF,
        radius: Float,
        active: Boolean = false,
    ) {
        drawRoundRect(box, radius, radius, frost)
        fill.color = theme.bg.fade(0.63f)
        drawRoundRect(box, radius, radius, fill)
        fill.style = Paint.Style.STROKE
        fill.strokeWidth = if (active) 2f else 1f
        fill.color = if (active) theme.accent else 0x1cffffff
        drawRoundRect(box, radius, radius, fill)
        fill.style = Paint.Style.FILL
    }

    private fun Canvas.write(
        s: String,
        x: Float,
        middle: Float,
        size: Float,
        color: Int,
        face: Typeface = config.regular,
    ) {
        text.typeface = face
        text.textSize = size
        text.color = color
        drawText(s, x, middle - (text.ascent() + text.descent()) / 2, text)
    }

    private fun measure(
        s: String,
        size: Float,
        face: Typeface = config.regular,
    ): Float {
        text.typeface = face
        text.textSize = size
        return text.measureText(s)
    }

    private fun Canvas.pane(
        pane: Pane,
        date: LocalDateTime,
    ) {
        val box = pane.box
        val active = selected in pane.rows
        val x = box.left + 30
        glass(box, RADIUS, active)
        write(pane.title, x, box.top + 46, 28f, if (active) theme.accent else theme.fg, config.bold)
        if (pane.clock) clock(box, x, date)
        if (active) {
            val inset = mark.height() * 0.22f
            fill.color = theme.accent.fade(0.22f)
            drawRoundRect(mark, RADIUS, RADIUS, fill)
            fill.color = theme.accent
            drawRoundRect(mark.left + 20, mark.top + inset, mark.left + 25, mark.bottom - inset, 3f, 3f, fill)
        }
        pane.rows.filter { it.box.top >= pane.content - 1 && it.box.bottom <= box.bottom }.forEach { row(it) }
    }

    private fun Canvas.clock(
        box: RectF,
        x: Float,
        date: LocalDateTime,
    ) {
        write(date.clock, x - 6, box.top + 112, 170f, theme.bright, config.thin)
        write(date.day, x, box.top + 232, 34f, theme.fg)
        val media = playing ?: return
        write(home.label(media.pkg) + if (media.paused) " · paused" else "", x, box.bottom - 92, 27f, theme.accent)
        measure(media.title, 31f)
        val title = TextUtils.ellipsize(media.title, text, box.width() - 60, TextUtils.TruncateAt.END).toString()
        write(title, x, box.bottom - 48, 31f, theme.bright)
    }

    private fun Canvas.row(row: Row) {
        val y = row.box.centerY()
        val color = if (row === selected) theme.bright else theme.fg
        var x = row.box.left + 47
        row.icon?.let {
            val side = row.size * 1.3f
            tint.colorFilter = PorterDuffColorFilter(color, PorterDuff.Mode.SRC_IN)
            area.set(x, y - side / 2, x + side, y + side / 2)
            drawBitmap(it, null, area, tint)
            x += side + row.size * 0.6f
        }
        write(row.label, x, y, row.size, color, if (row === selected) config.bold else config.regular)
        if (row.note.isNotEmpty()) {
            write(row.note, row.box.right - 20 - measure(row.note, 27f), y, 27f, color.fade(0.85f))
        }
        row.swatches.asReversed().forEachIndexed { i, swatch ->
            fill.color = swatch
            drawCircle(row.box.right - 33 - 34 * i, y, 13f, fill)
        }
    }

    private fun Canvas.status(date: LocalDateTime) {
        val right = LEFT + WIDTH - 30
        val y = TOP + 46
        wifi(right - 25, y + 15)
        if (workspace == 1) return
        write(date.clock, right - 70 - measure(date.clock, 30f, config.bold), y, 30f, theme.bright, config.bold)
    }

    private fun Canvas.wifi(
        x: Float,
        y: Float,
    ) {
        val level = signal
        for (i in 1..WIFI_LEVELS) {
            fill.color = if (level != null && i <= level) theme.bright else theme.bright.fade(0.28f)
            if (i == 1) {
                drawCircle(x, y, 4f, fill)
                continue
            }
            val radius = (i - 1) * 11f
            fill.style = Paint.Style.STROKE
            fill.strokeWidth = 5f
            fill.strokeCap = Paint.Cap.ROUND
            area.set(x - radius, y - radius, x + radius, y + radius)
            drawArc(area, 225f, 90f, false, fill)
            fill.style = Paint.Style.FILL
        }
        if (level == null) {
            fill.color = theme.accent
            fill.strokeWidth = 5f
            drawLine(x - 20, y - 32, x + 20, y + 4, fill)
        }
    }

    private fun Canvas.pages() {
        for (i in 1..PAGES) {
            val x = 960f + (i - 2) * 40
            val half = if (i == workspace) 14f else 4f
            fill.color = if (i == workspace) theme.accent else theme.bright.fade(0.4f)
            drawRoundRect(x - half, 1044f, x + half, 1052f, 4f, 4f, fill)
        }
    }
}
