package dev.dotfiles.tvhome

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent

/** Sees remote buttons before Android sends them to the disabled stock home. */
class RemoteKeys : AccessibilityService() {
    private val keys by lazy { Config(this).keys }

    override fun onKeyEvent(event: KeyEvent): Boolean {
        val pkg = keys[event.keyCode] ?: return false
        if (event.action == KeyEvent.ACTION_DOWN && event.repeatCount == 0) {
            packageManager
                .getLeanbackLaunchIntentForPackage(pkg)
                ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                ?.let(::startActivity)
        }
        return true
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) = Unit

    override fun onInterrupt() = Unit
}
