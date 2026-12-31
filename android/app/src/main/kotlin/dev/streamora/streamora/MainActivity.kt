package dev.streamora.streamora

import android.app.PendingIntent
import android.app.UiModeManager
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Rational
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Picture-in-picture for the player: Dart asks over a method channel,
 * the whole activity (Flutter texture included) shrinks into the
 * system floating window, so media_kit keeps playing untouched.
 *
 * Tapping the window shows the system controls (settings top-left,
 * close top-right, expand centred) plus our actions in the bottom
 * row: pause/play, flanked by previous/next episode for series.
 *
 * The same channel carries the media session (title, play/pause,
 * previous/next and seek for the television remote, lock screen and
 * Bluetooth), keeps the screen on while playing, and reports
 * whether this is a television, where back leaves the player
 * instead of floating it.
 */
class MainActivity : FlutterActivity() {
    private var pipChannel: MethodChannel? = null
    private var reminders: ProgrammeReminderChannel? = null
    private var syncLinks: MethodChannel? = null
    private var mediaSession: MediaSession? = null

    // Armed by Dart while a video plays: leaving the app floats it.
    private var pipAutoEnter = false
    private var pipPlaying = false
    private var pipHasPrevious = false
    private var pipHasNext = false
    private var pipAspectRatio = 16.0 / 9.0

    private val pipSupported: Boolean
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    // The pause/play and previous/next buttons in the floating window.
    private val pipActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                ACTION_PIP_PLAY_PAUSE ->
                    pipChannel?.invokeMethod("playPause", null)
                ACTION_PIP_PREVIOUS ->
                    pipChannel?.invokeMethod("previous", null)
                ACTION_PIP_NEXT ->
                    pipChannel?.invokeMethod("next", null)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        reminders = ProgrammeReminderChannel(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        syncLinks = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.streamora.streamora/sync_link",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> result.success(takeSyncLink())
                    else -> result.notImplemented()
                }
            }
        }
        val filter = IntentFilter().apply {
            addAction(ACTION_PIP_PLAY_PAUSE)
            addAction(ACTION_PIP_PREVIOUS)
            addAction(ACTION_PIP_NEXT)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(pipActionReceiver, filter, RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(pipActionReceiver, filter)
        }
        pipChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.streamora.streamora/picture_in_picture",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "enter" -> {
                        pipAspectRatio = call.argument<Double>("aspectRatio") ?: pipAspectRatio
                        pipPlaying = call.argument<Boolean>("playing") ?: pipPlaying
                        pipHasPrevious =
                            call.argument<Boolean>("hasPrevious") ?: pipHasPrevious
                        pipHasNext =
                            call.argument<Boolean>("hasNext") ?: pipHasNext
                        result.success(enterPictureInPicture())
                    }
                    "setAutoEnter" -> {
                        pipAutoEnter = call.argument<Boolean>("enabled") ?: false
                        pipAspectRatio = call.argument<Double>("aspectRatio") ?: pipAspectRatio
                        // Android 12+ can float the window itself on the
                        // home gesture, with the seamless animation.
                        if (pipSupported && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            setPictureInPictureParams(pipParams())
                        }
                        result.success(null)
                    }
                    "isTelevision" -> result.success(isTelevision())
                    "setPlaying" -> {
                        pipPlaying = call.argument<Boolean>("playing") ?: pipPlaying
                        pipHasPrevious =
                            call.argument<Boolean>("hasPrevious") ?: pipHasPrevious
                        pipHasNext =
                            call.argument<Boolean>("hasNext") ?: pipHasNext
                        pipAspectRatio = call.argument<Double>("aspectRatio") ?: pipAspectRatio
                        // Swap the icon between pause and play and add or
                        // drop the previous/next episode buttons,
                        // also while the window is already floating.
                        if (pipSupported) {
                            try {
                                setPictureInPictureParams(pipParams())
                            } catch (e: IllegalStateException) {
                                // Not in a state that accepts new params;
                                // the next enter picks the icon up.
                            }
                        }
                        updateMediaSession(
                            pipPlaying,
                            call.argument<String>("title"),
                            call.argument<String>("subtitle"),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // Update notice: which download fits this device, and
        // handing the downloaded APK to the system installer. The
        // user always confirms there; nothing installs silently.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.streamora.streamora/update_installer",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "deviceInfo" -> result.success(
                    mapOf(
                        "isTelevision" to isTelevision(),
                        "primaryAbi" to Build.SUPPORTED_ABIS.firstOrNull(),
                    ),
                )
                "installApk" -> result.success(
                    installApk(call.argument<String>("path")),
                )
                else -> result.notImplemented()
            }
        }
    }

    // The link that opened the app, once. Reopening from recents delivers
    // the old intent again: ignore it.
    private fun takeSyncLink(): String? {
        val link = intent?.data?.takeIf { it.scheme == "streamore" } ?: return null
        intent.data = null
        val old = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        return if (old) null else link.toString()
    }

    private fun installApk(path: String?): String {
        if (path.isNullOrEmpty()) return "unsupported"
        // Android 8+ asks once whether this app may install apps;
        // send the user to that setting and let them tap Update
        // again afterwards.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            val settings = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            )
            // Some televisions lack that screen: open the settings.
            try {
                startActivity(settings)
            } catch (e: ActivityNotFoundException) {
                startActivity(Intent(Settings.ACTION_SETTINGS))
            }
            return "needsInstallPermission"
        }
        val file = File(path)
        if (!file.exists()) return "unsupported"
        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.update_file_provider",
            file,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_ACTIVITY_NEW_TASK,
            )
        }
        startActivity(intent)
        return "opened"
    }

    private fun isTelevision(): Boolean {
        val uiMode = getSystemService(UiModeManager::class.java)
        return uiMode?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION ||
            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
    }

    private fun updateMediaSession(
        playing: Boolean,
        title: String?,
        subtitle: String?,
    ) {
        if (playing) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        if (title.isNullOrEmpty()) {
            mediaSession?.isActive = false
            return
        }
        val session = mediaSession ?: MediaSession(this, "Streamore").also {
            it.setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    pipChannel?.invokeMethod("play", null)
                }

                override fun onPause() {
                    pipChannel?.invokeMethod("pause", null)
                }

                override fun onStop() {
                    pipChannel?.invokeMethod("stop", null)
                }

                override fun onSkipToNext() {
                    pipChannel?.invokeMethod("next", null)
                }

                override fun onSkipToPrevious() {
                    pipChannel?.invokeMethod("previous", null)
                }

                override fun onSeekTo(pos: Long) {
                    pipChannel?.invokeMethod("seek", pos.toInt())
                }
            })
            mediaSession = it
        }
        session.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, title)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, subtitle)
                .build(),
        )
        session.setPlaybackState(
            PlaybackState.Builder()
                .setActions(
                    PlaybackState.ACTION_PLAY or
                        PlaybackState.ACTION_PAUSE or
                        PlaybackState.ACTION_PLAY_PAUSE or
                        PlaybackState.ACTION_STOP or
                        PlaybackState.ACTION_SKIP_TO_NEXT or
                        PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                        PlaybackState.ACTION_SEEK_TO,
                )
                .setState(
                    if (playing) {
                        PlaybackState.STATE_PLAYING
                    } else {
                        PlaybackState.STATE_PAUSED
                    },
                    PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                    if (playing) 1f else 0f,
                )
                .build(),
        )
        session.isActive = true
    }

    private fun pipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational((pipAspectRatio * 1000).toInt(), 1000))
            .setActions(pipActions())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(pipAutoEnter)
            builder.setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    // Bottom row, like YouTube: previous, pause/play, next. Live TV
    // and movies only get pause/play.
    private fun pipActions(): List<RemoteAction> {
        val actions = mutableListOf<RemoteAction>()
        if (pipHasPrevious) {
            actions += pipAction(
                ACTION_PIP_PREVIOUS,
                1,
                android.R.drawable.ic_media_previous,
                "Episodio anterior",
            )
        }
        actions += pipAction(
            ACTION_PIP_PLAY_PAUSE,
            0,
            if (pipPlaying) {
                android.R.drawable.ic_media_pause
            } else {
                android.R.drawable.ic_media_play
            },
            if (pipPlaying) "Pausar" else "Reproducir",
        )
        if (pipHasNext) {
            actions += pipAction(
                ACTION_PIP_NEXT,
                2,
                android.R.drawable.ic_media_next,
                "Episodio siguiente",
            )
        }
        return actions
    }

    private fun pipAction(
        action: String,
        requestCode: Int,
        iconRes: Int,
        title: String,
    ): RemoteAction {
        val intent = Intent(action).setPackage(packageName)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = Icon.createWithResource(this, iconRes)
        return RemoteAction(icon, title, title, pendingIntent)
    }

    private fun enterPictureInPicture(): Boolean {
        if (!pipSupported || isInPictureInPictureMode) return pipSupported
        return try {
            enterPictureInPictureMode(pipParams())
        } catch (e: IllegalStateException) {
            // Some OEM builds refuse while another window is floating.
            false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // takeOpened reads the activity intent: keep it current, or a
        // later cold read would replay an older notification.
        setIntent(intent)
        reminders?.onNewIntent(intent)
        // Dart takes it when it can: signed out, it waits in the intent.
        if (intent.data?.scheme == "streamore") syncLinks?.invokeMethod("opened", null)
    }

    override fun onResume() {
        super.onResume()
        ProgrammeReminders.appVisible = true
    }

    override fun onPause() {
        ProgrammeReminders.appVisible = false
        super.onPause()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Home, recents or answering a message while a video plays:
        // float it instead of taking the picture away. On Android 12+
        // the system may already be doing this via auto-enter.
        if (pipAutoEnter) enterPictureInPicture()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("modeChanged", isInPictureInPictureMode)
    }

    override fun onDestroy() {
        mediaSession?.release()
        mediaSession = null
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        try {
            unregisterReceiver(pipActionReceiver)
        } catch (e: IllegalArgumentException) {
            // The engine was never configured, so nothing was registered.
        }
        super.onDestroy()
    }

    private companion object {
        const val ACTION_PIP_PLAY_PAUSE =
            "dev.streamora.streamora.PIP_PLAY_PAUSE"
        const val ACTION_PIP_PREVIOUS =
            "dev.streamora.streamora.PIP_PREVIOUS"
        const val ACTION_PIP_NEXT =
            "dev.streamora.streamora.PIP_NEXT"
    }
}
