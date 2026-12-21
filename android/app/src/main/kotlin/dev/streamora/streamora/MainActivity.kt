package dev.streamora.streamora

import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Picture-in-picture for the player: Dart asks over a method channel,
 * the whole activity (Flutter texture included) shrinks into the
 * system floating window, so media_kit keeps playing untouched.
 *
 * Tapping the window shows the system controls (settings top-left,
 * close top-right, expand bottom-right) plus one centred action of
 * ours: pause while playing, play while paused.
 */
class MainActivity : FlutterActivity() {
    private var pipChannel: MethodChannel? = null

    // Armed by Dart while a video plays: leaving the app floats it.
    private var pipAutoEnter = false
    private var pipPlaying = false
    private var pipAspectRatio = 16.0 / 9.0

    private val pipSupported: Boolean
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    // The centred pause/play button in the floating window.
    private val pipActionReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == ACTION_PIP_PLAY_PAUSE) {
                pipChannel?.invokeMethod("playPause", null)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val filter = IntentFilter(ACTION_PIP_PLAY_PAUSE)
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
                    "setPlaying" -> {
                        pipPlaying = call.argument<Boolean>("playing") ?: pipPlaying
                        pipAspectRatio = call.argument<Double>("aspectRatio") ?: pipAspectRatio
                        // Swap the centred icon between pause and play,
                        // also while the window is already floating.
                        if (pipSupported) {
                            try {
                                setPictureInPictureParams(pipParams())
                            } catch (e: IllegalStateException) {
                                // Not in a state that accepts new params;
                                // the next enter picks the icon up.
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun pipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational((pipAspectRatio * 1000).toInt(), 1000))
            .setActions(listOf(pipPlayPauseAction()))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(pipAutoEnter)
            builder.setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    private fun pipPlayPauseAction(): RemoteAction {
        val intent = Intent(ACTION_PIP_PLAY_PAUSE).setPackage(packageName)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val icon = Icon.createWithResource(
            this,
            if (pipPlaying) {
                android.R.drawable.ic_media_pause
            } else {
                android.R.drawable.ic_media_play
            },
        )
        val title = if (pipPlaying) "Pausar" else "Reproducir"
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
    }
}
