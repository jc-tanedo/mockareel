package dev.mockareel.mockareel

import org.junit.Assert.*
import org.junit.Test

class M3MotionTest {
    @Test fun plannedSpringUsesExactPresentationTimeAndSettles() {
        val spring = M3Spring(.8, 380.0, .50)
        assertEquals(0.0, spring.at(0.0, .35), 0.0)
        assertEquals(1.0139572459460215, spring.at(.175, .35), 1e-10)
        assertEquals(1.0, spring.at(.35, .35), 0.0)
        assertEquals(1.0, spring.at(.4, .35), 0.0)
    }
}
