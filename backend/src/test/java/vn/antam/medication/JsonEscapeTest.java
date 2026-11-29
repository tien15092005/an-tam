package vn.antam.medication;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class JsonEscapeTest {

    @Test
    void notesWithLineBreaksTabsAndQuotesStayValidJson() {
        String note = "uống \"sau\" ăn" + '\n' + "nhớ" + '\t' + "mang theo" + '\\';
        String expected = "uống " + '\\' + '"' + "sau" + '\\' + '"' + " ăn" + '\\' + 'n' + "nhớ" + '\\' + 't' + "mang theo"
                + '\\' + '\\';
        assertThat(MedicationService.jsonEscape(note)).isEqualTo(expected);
        assertThat(MedicationService.jsonEscape("a" + (char) 1 + "b")).isEqualTo("a" + '\\' + "u0001b");
    }
}
