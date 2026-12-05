package dev.mockareel.mockareel

import org.junit.Assert.*
import org.junit.Test

class StreetviewMotionTest {
    @Test fun selectsNearestFrameAndHoldsTheLast() {
        val frames = floatArrayOf(.25f, -.7f, -.6f, .9f, -.1f, 0f)
        assertArrayEquals(floatArrayOf(.25f, -.7f, -.6f), StreetviewMotion.frame(frames, .008, 3), 0f)
        assertArrayEquals(floatArrayOf(.9f, -.1f, 0f), StreetviewMotion.frame(frames, .009, 3), 0f)
        assertArrayEquals(floatArrayOf(.9f, -.1f, 0f), StreetviewMotion.frame(frames, 40.0, 3), 0f)
    }
}
