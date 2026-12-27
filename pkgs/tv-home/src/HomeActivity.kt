package dev.dotfiles.tvhome

import android.app.Activity
import android.app.ActivityManager
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.media.tv.TvContract
import android.media.tv.TvInputInfo
import android.media.tv.TvInputManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.Settings
import android.view.KeyEvent
import java.util.Locale
import kotlin.math.roundToInt

class App(
    val pkg: String,
    val label: String,
)

class Input(
    val label: String,
    val connected: Boolean,
    val intent: Intent?,
)

class HomeActivity : Activity() {
    private val main = Handler(Looper.getMainLooper())
    private val inputManager: TvInputManager? by lazy { getSystemService(TvInputManager::class.java) }
    private val connectivity by lazy { getSystemService(ConnectivityManager::class.java) }
    private val wifi by lazy { getSystemService(WifiManager::class.java) }
    private lateinit var config: Config
    private lateinit var view: HomeView

    private val changes =
        object : BroadcastReceiver() {
            override fun onReceive(
                context: Context,
                intent: Intent,
            ) = view.refresh()
        }

    private val inputChanges =
        object : TvInputManager.TvInputCallback() {
            override fun onInputStateChanged(
                inputId: String,
                state: Int,
            ) = view.refresh()
        }

    private val networkChanges =
        object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(
                network: Network,
                capabilities: NetworkCapabilities,
            ) = view.refreshSignal()

            override fun onLost(network: Network) = view.refreshSignal()
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        config = Config(this)
        view = HomeView(this, config)
        setContentView(view)
    }

    override fun onStart() {
        super.onStart()
        registerReceiver(
            changes,
            IntentFilter(Intent.ACTION_TIME_TICK).apply {
                addAction(Intent.ACTION_TIME_CHANGED)
                addAction(Intent.ACTION_TIMEZONE_CHANGED)
            },
        )
        registerReceiver(
            changes,
            IntentFilter(Intent.ACTION_PACKAGE_ADDED).apply {
                addAction(Intent.ACTION_PACKAGE_REMOVED)
                addAction(Intent.ACTION_PACKAGE_CHANGED)
                addDataScheme("package")
            },
        )
        inputManager?.registerCallback(inputChanges, main)
        connectivity.registerDefaultNetworkCallback(networkChanges, main)
        view.refresh()
    }

    override fun onStop() {
        super.onStop()
        unregisterReceiver(changes)
        inputManager?.unregisterCallback(inputChanges)
        connectivity.unregisterNetworkCallback(networkChanges)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        view.show(1)
    }

    override fun onKeyDown(
        keyCode: Int,
        event: KeyEvent,
    ): Boolean {
        when (keyCode) {
            KeyEvent.KEYCODE_DPAD_LEFT -> view.move(-1, 0)
            KeyEvent.KEYCODE_DPAD_RIGHT -> view.move(1, 0)
            KeyEvent.KEYCODE_DPAD_UP -> view.move(0, -1)
            KeyEvent.KEYCODE_DPAD_DOWN -> view.move(0, 1)
            KeyEvent.KEYCODE_DPAD_CENTER, KeyEvent.KEYCODE_ENTER -> if (event.repeatCount == 0) view.press()
            KeyEvent.KEYCODE_BACK -> view.show(1)
            KeyEvent.KEYCODE_NOTIFICATION, KeyEvent.KEYCODE_SETTINGS -> open(Intent(Settings.ACTION_SETTINGS))
            else -> return super.onKeyDown(keyCode, event)
        }
        return true
    }

    fun homeApps() = installed().let { all -> config.home.filter(all::contains).map(::app) }

    fun allApps() =
        installed().let { all ->
            (config.home + config.more)
                .filter(all::contains)
                .union(all)
                .minus(config.hidden)
                .map(::app)
        }

    private fun installed(): Set<String> {
        val query = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LEANBACK_LAUNCHER)
        return packageManager.queryIntentActivities(query, 0).mapTo(linkedSetOf()) { it.activityInfo.packageName }
    }

    private fun app(pkg: String) = App(pkg, label(pkg))

    fun label(pkg: String): String =
        config.labels[pkg] ?: try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
        } catch (_: PackageManager.NameNotFoundException) {
            pkg
        }

    fun inputs(): List<Input> {
        if (config.sampleInputs.isNotEmpty()) return config.sampleInputs.map { Input(it, false, null) }
        val manager = inputManager ?: return emptyList()
        val all = manager.tvInputList.sortedBy { it.id }
        val hdmi =
            all.filter { it.type == TvInputInfo.TYPE_HDMI && it.isPassthroughInput }.mapIndexed { i, info ->
                Input(
                    "HDMI ${i + 1}",
                    // This set reports empty HDMI ports as CONNECTED_STANDBY.
                    manager.getInputState(info.id) == TvInputManager.INPUT_STATE_CONNECTED,
                    Intent(Intent.ACTION_VIEW, TvContract.buildChannelUriForPassthroughInput(info.id)),
                )
            }
        val hasTuner =
            all.any { it.type == TvInputInfo.TYPE_TUNER && it.serviceInfo.applicationInfo.flags and ApplicationInfo.FLAG_SYSTEM != 0 }
        val antenna = Input("Antenna", false, packageManager.getLeanbackLaunchIntentForPackage(config.liveTv))
        return if (hasTuner) hdmi + antenna else hdmi
    }

    /** Wi-Fi level from 1 to 4, or null when offline. Ethernet counts as full. */
    fun signal(): Int? {
        val active = connectivity.getNetworkCapabilities(connectivity.activeNetwork) ?: return null
        val strength = active.signalStrength
        if (strength == NetworkCapabilities.SIGNAL_STRENGTH_UNSPECIFIED) return 4
        return wifi.calculateSignalLevel(strength).coerceIn(1, 4)
    }

    fun launch(pkg: String) = open(packageManager.getLeanbackLaunchIntentForPackage(pkg))

    fun open(intent: Intent?) {
        try {
            intent?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)?.let(::startActivity)
        } catch (_: ActivityNotFoundException) {
            view.refresh()
        } catch (_: SecurityException) {
            view.refresh()
        }
    }
}
