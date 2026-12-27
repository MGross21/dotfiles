package dev.dotfiles.tvhome

import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.service.notification.NotificationListenerService

data class Playing(
    val pkg: String,
    val title: String,
    val paused: Boolean,
)

class MediaAccess : NotificationListenerService() {
    companion object {
        fun current(context: Context): Playing? {
            val manager = context.getSystemService(MediaSessionManager::class.java)
            val sessions =
                try {
                    manager.getActiveSessions(ComponentName(context, MediaAccess::class.java))
                } catch (_: SecurityException) {
                    return null
                }
            return sessions.firstNotNullOfOrNull { session ->
                val title = session.metadata?.getString(MediaMetadata.METADATA_KEY_TITLE)
                val state = session.playbackState?.state
                if (title == null || (state != PlaybackState.STATE_PLAYING && state != PlaybackState.STATE_PAUSED)) {
                    null
                } else {
                    Playing(session.packageName, title, state == PlaybackState.STATE_PAUSED)
                }
            }
        }
    }
}
