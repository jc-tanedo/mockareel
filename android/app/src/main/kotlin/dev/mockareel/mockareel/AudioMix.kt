package dev.mockareel.mockareel

import kotlin.math.*

internal data class MusicSegment(val startMs: Long, val endMs: Long, val timelineOffsetMs: Long)

/** Applies an export music plan at Media3 audio sample positions. */
internal object AudioMix {
    fun fadeOutGain(timelineMs: Double, totalAudioMs: Double, volume: Float, fadeOutMs: Double): Float {
        val vol = if (volume.isFinite()) volume.coerceIn(0f, 1f) else 0f
        val fade = if (fadeOutMs.isFinite()) min(fadeOutMs.coerceIn(0.0, 5000.0), max(0.0, totalAudioMs)) else 0.0
        if (fade <= 0.0 || totalAudioMs <= 0.0 || timelineMs <= totalAudioMs - fade) return vol
        val remaining = ((totalAudioMs - timelineMs) / fade).coerceIn(0.0, 1.0)
        return (vol * 0.5 * (1.0 - cos(remaining * PI))).toFloat()
    }

    fun isUnity(volume: Float, fadeOutMs: Double): Boolean =
        (!fadeOutMs.isFinite() || fadeOutMs <= 0.0) && volume.isFinite() && volume >= 0.999f

    fun decodeMusicSegments(segments: List<Map<String, Number>>): List<MusicSegment> =
        segments.map {
            MusicSegment(
                it.getValue("startMs").toLong(),
                it.getValue("endMs").toLong(),
                it.getValue("timelineOffsetMs").toLong(),
            )
        }
}
