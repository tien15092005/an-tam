package vn.antam.care;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;

import org.junit.jupiter.api.Test;

class AlertTest {

    @Test
    void aboutDoseTruncatesMedicationNamesToColumnLimit() {
        Alert a = new Alert(1L, 2L, Alert.Kind.OUT_OF_MEDICINE, null, Instant.parse("2026-11-28T01:00:00Z"));
        a.aboutDose(10L, null, "A".repeat(400), LocalDate.of(2026, 11, 28), LocalTime.of(8, 0));
        assertThat(a.getMedicationNames()).hasSize(400).doesNotEndWith("...");

        a.aboutDose(10L, null, "B".repeat(550), LocalDate.of(2026, 11, 28), LocalTime.of(8, 0));
        assertThat(a.getMedicationNames()).hasSize(400).endsWith("...");

        a.aboutDose(10L, null, null, LocalDate.of(2026, 11, 28), LocalTime.of(8, 0));
        assertThat(a.getMedicationNames()).isNull();
    }
}
