package qa.safedrive.safedrive_ai

import android.annotation.SuppressLint
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.view.Surface
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.Face
import com.google.mlkit.vision.face.FaceContour
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import io.flutter.plugin.common.EventChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Attention camera used while the app is in the background (the driver is
 * in maps or another app). The Flutter camera plugin cannot be used there:
 * it always attaches an on-screen preview, and Android releases the screen
 * surface when the app leaves the screen, which stops the camera session.
 *
 * This camera has NO preview: front camera + ML Kit face detection only,
 * on its own lifecycle (not the activity's). It runs only while the
 * monitoring foreground service of type "camera" holds the camera
 * (started while the app was on screen; Android shows its camera indicator
 * and the ongoing notification), and only between [start] and [stop].
 *
 * Per frame it sends Dart the raw face values (eye-open probabilities,
 * eye/lip contours, head angles, face width); Dart computes the eye/mouth
 * measures with the same code as in the app, so one set of rules applies.
 * Nothing is stored or sent off the device; no image leaves this class.
 */
object BackgroundFaceCamera {
    private const val MIN_GAP_MS = 80L

    @Volatile
    var sink: EventChannel.EventSink? = null

    private val main = Handler(Looper.getMainLooper())
    private var owner: Owner? = null
    private var provider: ProcessCameraProvider? = null
    private var useCase: ImageAnalysis? = null
    private var executor: ExecutorService? = null
    private var detector: FaceDetector? = null
    @Volatile private var lastMs = 0L
    @Volatile private var busy = false

    /** Lifecycle owned by this camera only: RESUMED between start and stop. */
    private class Owner : LifecycleOwner {
        val registry = LifecycleRegistry(this)
        override val lifecycle: Lifecycle get() = registry
    }

    val running: Boolean get() = owner != null

    /** Starts the front (or back) camera; result via [onResult] ("ok" or "error:<reason>"). */
    fun start(c: Context, front: Boolean, onResult: (String) -> Unit) {
        val app = c.applicationContext
        if (owner != null) { onResult("ok"); return }
        if (!MonitoringService.granted(app, android.Manifest.permission.CAMERA)) {
            onResult("error:permission"); return
        }
        val future = ProcessCameraProvider.getInstance(app)
        future.addListener({
            try {
                val p = future.get()
                provider = p
                val o = Owner().also { it.registry.currentState = Lifecycle.State.RESUMED }
                val ex = Executors.newSingleThreadExecutor()
                val det = FaceDetection.getClient(
                    FaceDetectorOptions.Builder()
                        .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                        .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
                        .setContourMode(FaceDetectorOptions.CONTOUR_MODE_ALL)
                        .setMinFaceSize(0.15f)
                        .build()
                )
                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(
                        ResolutionSelector.Builder()
                            .setResolutionStrategy(
                                ResolutionStrategy(Size(640, 480), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)
                            ).build()
                    )
                    // App is portrait-only: frames rotated for an upright phone.
                    .setTargetRotation(Surface.ROTATION_0)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                analysis.setAnalyzer(ex) { img -> analyze(img, det) }
                val selector = if (front) CameraSelector.DEFAULT_FRONT_CAMERA else CameraSelector.DEFAULT_BACK_CAMERA
                p.bindToLifecycle(o, selector, analysis)
                useCase = analysis
                owner = o
                executor = ex
                detector = det
                onResult("ok")
            } catch (e: Exception) {
                stopInternal()
                onResult("error:${e.javaClass.simpleName}")
            }
        }, ContextCompat.getMainExecutor(app))
    }

    fun stop() {
        if (Looper.myLooper() == Looper.getMainLooper()) stopInternal() else main.post { stopInternal() }
    }

    private fun stopInternal() {
        // Only our own use case: never the in-app camera's.
        useCase?.let { u -> runCatching { provider?.unbind(u) } }
        useCase = null
        owner?.registry?.currentState = Lifecycle.State.DESTROYED
        owner = null
        executor?.shutdown()
        executor = null
        runCatching { detector?.close() }
        detector = null
        busy = false
    }

    @SuppressLint("UnsafeOptInUsageError")
    private fun analyze(img: ImageProxy, det: FaceDetector) {
        val now = System.currentTimeMillis()
        val media = img.image
        if (busy || media == null || now - lastMs < MIN_GAP_MS || owner == null) {
            img.close(); return
        }
        busy = true
        lastMs = now
        val rot = img.imageInfo.rotationDegrees
        val upright = rot == 90 || rot == 270
        val w = if (upright) img.height else img.width
        val h = if (upright) img.width else img.height
        det.process(InputImage.fromMediaImage(media, rot))
            .addOnSuccessListener { faces -> emit(toEvent(faces, now, w, h)) }
            .addOnFailureListener { emit(mapOf("time" to now, "error" to true)) }
            .addOnCompleteListener {
                img.close()
                busy = false
            }
    }

    private fun emit(event: Map<String, Any?>) {
        val s = sink ?: return
        main.post { runCatching { s.success(event) } }
    }

    private fun pts(f: Face, type: Int): List<Double> =
        f.getContour(type)?.points?.flatMap { listOf(it.x.toDouble(), it.y.toDouble()) } ?: emptyList()

    private fun toEvent(faces: List<Face>, now: Long, w: Int, h: Int): Map<String, Any?> {
        val f = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
            ?: return mapOf("time" to now, "face" to false, "w" to w, "h" to h)
        return mapOf(
            "time" to now,
            "face" to true,
            "w" to w,
            "h" to h,
            "boxW" to f.boundingBox.width().toDouble(),
            "lp" to f.leftEyeOpenProbability?.toDouble(),
            "rp" to f.rightEyeOpenProbability?.toDouble(),
            "pitch" to f.headEulerAngleX.toDouble(),
            "yaw" to f.headEulerAngleY.toDouble(),
            "roll" to f.headEulerAngleZ.toDouble(),
            "leftEye" to pts(f, FaceContour.LEFT_EYE),
            "rightEye" to pts(f, FaceContour.RIGHT_EYE),
            "upperLipBottom" to pts(f, FaceContour.UPPER_LIP_BOTTOM),
            "lowerLipTop" to pts(f, FaceContour.LOWER_LIP_TOP),
        )
    }
}
