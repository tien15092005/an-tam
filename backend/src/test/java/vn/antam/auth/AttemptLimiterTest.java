package vn.antam.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;

import org.junit.jupiter.api.Test;

import vn.antam.common.ApiException;

class AttemptLimiterTest {

    /** A clock the test moves by hand. */
    static final class TestClock extends Clock {
        Instant now = Instant.parse("2026-11-30T01:00:00Z");

        @Override public ZoneOffset getZone() { return ZoneOffset.UTC; }
        @Override public Clock withZone(java.time.ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }
    }

    @Test
    void attemptsOutsideTheWindowNoLongerCount() {
        TestClock clock = new TestClock();
        AttemptLimiter limiter = new AttemptLimiter(clock);
        for (int i = 0; i < 3; i++) limiter.check("k", 3, Duration.ofMinutes(10));
        assertThatThrownBy(() -> limiter.check("k", 3, Duration.ofMinutes(10))).isInstanceOf(ApiException.class);
        clock.now = clock.now.plus(Duration.ofMinutes(11));
        limiter.check("k", 3, Duration.ofMinutes(10)); // allowed again
    }

    @Test
    void wrongCodesAreCountedOnlyWhenRecordedAndIdleKeysAreForgotten() {
        TestClock clock = new TestClock();
        AttemptLimiter limiter = new AttemptLimiter(clock);
        limiter.requireUnder("pair:fail", 2, Duration.ofMinutes(10)); // a right code never counts
        limiter.record("pair:fail");
        limiter.record("pair:fail");
        assertThatThrownBy(() -> limiter.requireUnder("pair:fail", 2, Duration.ofMinutes(10))).isInstanceOf(ApiException.class);
        limiter.check("login:someone", 8, Duration.ofMinutes(10));
        clock.now = clock.now.plus(Duration.ofHours(2));
        assertThat(limiter.evictIdle(Duration.ofHours(1))).isEqualTo(2);
        limiter.requireUnder("pair:fail", 2, Duration.ofMinutes(10));
    }
}
