package dev.streamora.streamora

import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Picture-in-picture for the player: Dart asks over a method channel,
 * the whole activity (Flutter texture included) shrinks into the
 * system floating window, so media_kit keeps playing untouched.
 */
class MainActivity : FlutterActivity() {
    private var pipChannel: MethodChannel? = null

    // Armed by Dart while a video plays: leaving the app floats it.
    private var pipAutoEnter = false
    private var pipAspectRatio = 16.0 / 9.0

    private val pipSupported: Boolean
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pipChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "dev.streamora.streamora/picture_in_picture",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "enter" -> {
                        pipAspectRatio = call.argument<Double>("aspectRatio") ?: pipAspectRatio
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
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun pipParams(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational((pipAspectRatio * 1000).toInt(), 1000))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(pipAutoEnter)
            builder.setSeamlessResizeEnabled(true)
        }
        return builder.build()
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
}
