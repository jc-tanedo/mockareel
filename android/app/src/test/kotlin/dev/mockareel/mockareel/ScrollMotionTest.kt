package dev.mockareel.mockareel

import org.junit.Assert.*
import org.junit.Test

class ScrollMotionTest {
    @Test fun incomingCardUsesM3DefaultSpatialAndSnapsToGalleryLeft() {
        val scroll = ScrollMotion(M3Spring(.8, 380.0, .50))
        // Reference contract: two half-width cards, 1080p export, 8 logical-pixel gap.
        assertEquals(516f, scroll.entryOffset(492f, 24f, 0.0, .35), .001f)
        assertEquals(-7.2019f, scroll.entryOffset(492f, 24f, .175, .35), .001f)
        assertEquals(0f, scroll.entryOffset(492f, 24f, .35, .35), .001f)
        assertEquals(0f, scroll.entryOffset(492f, 24f, 1.56, .35), .001f)
    }

    @Test fun introTextureAndPngUseSame60FpsFrameDespiteMicrosecondRounding() {
        val sheet = SheetMotion(.65, FloatArray(39) { it.toFloat() })
        assertEquals(1, sheet.frame(.016667))
        assertEquals(38, sheet.frame(.649999))
        assertEquals(38f, sheet.offset(.649999), 0f)
        assertEquals(-1, sheet.frame(1.2))
        assertEquals(0f, sheet.offset(1.2), 0f)
        assertEquals(14, SheetMotion(.65, FloatArray(15)).frame(.249999))
    }

    @Test fun trimmedOrConcatenatedInputTimestampsDoNotSkipTheEntryAnimation() {
        val clock = ClipClock()
        assertEquals(0.0, clock.elapsed(9_000_000), .000001)
        clock.begin(9_000_000)
        clock.begin(9_100_000)
        assertEquals(.1, clock.elapsed(9_100_000), .000001)
        assertEquals(0.0, clock.elapsed(8_000_000), .000001)
    }

    @Test fun feedOverlayUsesNearestFrameAndHoldsTheLast() {
        assertEquals(1, FeedMotion.frame(.016667, 24))
        assertEquals(23, FeedMotion.frame(.399999, 24))
        assertEquals(-1, FeedMotion.frame(0.0, 0))
    }
}
