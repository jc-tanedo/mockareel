package dev.mockareel.mockareel

import kotlin.math.roundToInt

/** Selects an export pose using the current Media3 presentation timestamp. */
internal object StreetviewMotion {
    fun frame(frames: FloatArray, elapsed: Double, stride: Int, count: Int = frames.size / stride): FloatArray {
        require(count > 0 && count <= frames.size / stride && frames.size % stride == 0) { "Invalid motion frame plan" }
        val index = (elapsed * M3Motion.EXPORT_FPS).roundToInt().coerceIn(0, count - 1)
        val start = index * stride
        return frames.copyOfRange(start, start + stride)
    }
}
