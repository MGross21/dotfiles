package dev.dotfiles.tvhome

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.Typeface
import org.json.JSONArray
import org.json.JSONObject

class Theme(
    val name: String,
    val bg: Int,
    val fg: Int,
    val bright: Int,
    val accent: Int,
    val swatches: List<Int>,
) {
    val title = name.split('-').joinToString(" ") { it.replaceFirstChar(Char::uppercase) }
}

class Config(
    private val context: Context,
) {
    private val prefs = context.getSharedPreferences("home", Context.MODE_PRIVATE)
    private val json =
        JSONObject(
            context.assets
                .open("config.json")
                .bufferedReader()
                .use { it.readText() },
        )

    val regular = geist(430)
    val bold = geist(600)
    val thin = geist(150)

    val liveTv: String = json.getString("liveTv")
    val home = apps("home")
    val more = apps("more")
    val hidden = apps("hidden").toSet()
    private val icons = mutableMapOf<String, Bitmap>()

    /** Set only in builds for the emulator, which has no HDMI ports. */
    val sampleInputs = json.optJSONArray("sampleInputs")?.strings().orEmpty()
    val labels = json.getJSONObject("labels").strings()
    val keys = json.getJSONObject("keys").strings().mapKeys { it.key.toInt() }

    val themes =
        json.getJSONArray("themes").let { list ->
            List(list.length()) { i ->
                with(list.getJSONObject(i)) {
                    Theme(
                        getString("name"),
                        color("bg"),
                        color("fg"),
                        color("bright"),
                        color("accent"),
                        getJSONArray("swatches").strings().map(Color::parseColor),
                    )
                }
            }
        }

    /** A choice made on the TV lasts until the configured default changes. */
    var theme: Theme
        get() {
            val default = json.getString("theme")
            val chosen = prefs.getString("theme", null).takeIf { prefs.getString("default", null) == default }
            return themes.find { it.name == (chosen ?: default) } ?: themes.first()
        }
        set(value) =
            prefs
                .edit()
                .putString("theme", value.name)
                .putString("default", json.getString("theme"))
                .apply()

    fun wallpaper(theme: Theme) = image("${theme.name}-wall.jpg")

    fun blur(theme: Theme) = image("${theme.name}-blur.png")

    fun icon(pkg: String) = icons.getOrPut(pkg) { image("icon-${json.getJSONObject("icons").optString(pkg, "apps")}.png") }

    private fun image(file: String): Bitmap {
        val options = BitmapFactory.Options().apply { inPreferredConfig = Bitmap.Config.HARDWARE }
        return context.assets.open(file).use { checkNotNull(BitmapFactory.decodeStream(it, null, options)) }
    }

    private fun geist(weight: Int): Typeface =
        Typeface.Builder(context.assets, "sans.ttf").setFontVariationSettings("'wght' $weight").build()

    private fun apps(group: String) = json.getJSONObject("apps").getJSONArray(group).strings()

    private fun JSONObject.color(key: String) = Color.parseColor(getString(key))

    private fun JSONObject.strings() = keys().asSequence().associateWith(::getString)

    private fun JSONArray.strings() = List(length(), ::getString)
}
