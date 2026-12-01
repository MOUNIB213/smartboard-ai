package com.smartboard.ai

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.util.DisplayMetrics
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.smartboard.ai/native"
        private const val SCREEN_RECORD_REQUEST_CODE = 4201
    }

    private var pendingResult: MethodChannel.Result? = null
    private var projectionManager: MediaProjectionManager? = null
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var mediaRecorder: MediaRecorder? = null
    private var outputFilePath: String? = null
    private var isRecording = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        projectionManager =
            getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDeviceCapabilities" -> {
                        val pm = packageManager
                        val hasStylus = pm.hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN_MULTITOUCH_JAZZHAND) ||
                            pm.hasSystemFeature("android.hardware.stylus")
                        val info = mapOf(
                            "sdkInt" to Build.VERSION.SDK_INT,
                            "manufacturer" to Build.MANUFACTURER,
                            "model" to Build.MODEL,
                            "supportsStylusHint" to hasStylus,
                            "supportsMediaProjection" to true,
                            "isTablet" to isTabletDevice()
                        )
                        result.success(info)
                    }

                    "startScreenRecording" -> {
                        if (isRecording) {
                            result.error("ALREADY_RECORDING", "Screen recording is already active", null)
                            return@setMethodCallHandler
                        }
                        val path = call.argument<String>("outputPath")
                            ?: File(cacheDir, "smartboard_session_${System.currentTimeMillis()}.mp4").absolutePath
                        outputFilePath = path
                        pendingResult = result
                        val intent = projectionManager?.createScreenCaptureIntent()
                        if (intent != null) {
                            startActivityForResult(intent, SCREEN_RECORD_REQUEST_CODE)
                        } else {
                            pendingResult = null
                            result.error("UNAVAILABLE", "MediaProjectionManager unavailable", null)
                        }
                    }

                    "stopScreenRecording" -> {
                        val savedPath = stopRecordingInternal()
                        result.success(savedPath)
                    }

                    "isScreenRecording" -> {
                        result.success(isRecording)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun isTabletDevice(): Boolean {
        val metrics = resources.displayMetrics
        val widthDp = metrics.widthPixels / metrics.density
        val heightDp = metrics.heightPixels / metrics.density
        return minOf(widthDp, heightDp) >= 600f
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == SCREEN_RECORD_REQUEST_CODE) {
            val res = pendingResult
            pendingResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                try {
                    startRecordingWithProjection(resultCode, data)
                    res?.success(mapOf("started" to true, "outputPath" to outputFilePath))
                } catch (e: Exception) {
                    res?.error("RECORD_INIT_FAILED", e.message, null)
                }
            } else {
                res?.success(mapOf("started" to false, "reason" to "USER_DENIED"))
            }
        }
    }

    private fun startRecordingWithProjection(resultCode: Int, data: Intent) {
        val metrics = DisplayMetrics()
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        @Suppress("DEPRECATION")
        wm.defaultDisplay.getRealMetrics(metrics)

        val width = (metrics.widthPixels / 2) * 2
        val height = (metrics.heightPixels / 2) * 2
        val density = metrics.densityDpi

        mediaRecorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(this)
        } else {
            @Suppress("DEPRECATION")
            MediaRecorder()
        }.apply {
            setAudioSource(MediaRecorder.AudioSource.MIC)
            setVideoSource(MediaRecorder.VideoSource.SURFACE)
            setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            setOutputFile(outputFilePath)
            setVideoSize(width, height)
            setVideoEncoder(MediaRecorder.VideoEncoder.H264)
            setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            setVideoEncodingBitRate(6_000_000)
            setVideoFrameRate(30)
            prepare()
        }

        mediaProjection = projectionManager?.getMediaProjection(resultCode, data)
        virtualDisplay = mediaProjection?.createVirtualDisplay(
            "SmartBoardAI_ScreenRecord",
            width,
            height,
            density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            mediaRecorder?.surface,
            null,
            null
        )

        mediaRecorder?.start()
        isRecording = true
    }

    private fun stopRecordingInternal(): String? {
        if (!isRecording) return null
        try {
            mediaRecorder?.stop()
        } catch (_: Exception) {
        } finally {
            mediaRecorder?.reset()
            mediaRecorder?.release()
            mediaRecorder = null
            virtualDisplay?.release()
            virtualDisplay = null
            mediaProjection?.stop()
            mediaProjection = null
            isRecording = false
        }
        return outputFilePath
    }

    override fun onDestroy() {
        stopRecordingInternal()
        super.onDestroy()
    }
}
