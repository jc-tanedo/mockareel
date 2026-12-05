package dev.mockareel.mockareel

import kotlin.math.*

/**
 * Analytical Material 3 Expressive spring physics and 60 fps export clock.
 * Counterpart of Dart `lib/model/m3_motion.dart`.
 */
internal data class M3Spring(
    val damping: Double,
    val stiffness: Double,
    val naturalSeconds: Double,
) {
    fun eval(progress: Double): Double {
        if (!progress.isFinite() || progress <= 0.0) return 0.0
        if (progress >= 1.0) return 1.0
        val t = progress * naturalSeconds
        val w0 = sqrt(stiffness)
        if (damping >= 1.0) {
            fun crit(s: Double) = 1.0 - (1.0 + w0 * s) * exp(-w0 * s)
            return (crit(t) / crit(naturalSeconds)).coerceIn(0.0, 1.0)
        }
        val k = sqrt(1.0 - damping * damping)
        val wd = w0 * k
        val raw = 1.0 - exp(-damping * w0 * t) * (cos(wd * t) + (damping / k) * sin(wd * t))
        if (progress <= 0.90) return raw
        val s = (progress - 0.90) / 0.10
        val blend = s * s * (3.0 - 2.0 * s)
        return raw * (1.0 - blend) + blend
    }

    fun at(elapsed: Double, duration: Double): Double =
        if (duration <= 0.0) 1.0 else eval((elapsed / duration).coerceIn(0.0, 1.0))
}

internal object M3Motion {
    const val EXPORT_FPS = 60
}
