package vn.antam.common;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;

class ClientIpTest {

    private static MockHttpServletRequest from(String remote, String cfHeader) {
        MockHttpServletRequest r = new MockHttpServletRequest();
        r.setRemoteAddr(remote);
        if (cfHeader != null) r.addHeader("CF-Connecting-IP", cfHeader);
        return r;
    }

    @Test
    void behindTheLocalTunnelEachPhoneGetsItsOwnAddress() {
        assertThat(ClientIp.of(from("172.18.0.1", "113.161.5.20"))).isEqualTo("113.161.5.20"); // Docker gateway
        assertThat(ClientIp.of(from("127.0.0.1", "14.232.1.9"))).isEqualTo("14.232.1.9");
    }

    @Test
    void aPublicSenderCannotChooseItsAddressWithTheHeader() {
        assertThat(ClientIp.of(from("203.0.113.7", "1.2.3.4"))).isEqualTo("203.0.113.7");
    }

    @Test
    void withoutTheHeaderTheConnectionAddressIsUsed() {
        assertThat(ClientIp.of(from("172.18.0.1", null))).isEqualTo("172.18.0.1");
    }

    @Test
    void anotherMachineOnTheSameLanCannotChooseItsAddressEither() {
        assertThat(ClientIp.of(from("192.168.1.20", "1.2.3.4"))).isEqualTo("192.168.1.20");
        assertThat(ClientIp.of(from("10.0.0.5", "1.2.3.4"))).isEqualTo("10.0.0.5");
    }

    @Test
    void networksAreMatchedBitByBit() {
        var docker = ClientIp.parse("172.16.0.0/12");
        assertThat(ClientIp.isTrustedHop("172.31.255.1", docker)).isTrue();
        assertThat(ClientIp.isTrustedHop("172.32.0.1", docker)).isFalse();
        assertThat(ClientIp.isTrustedHop("::1", ClientIp.parse(ClientIp.DEFAULT_TRUSTED))).isTrue();
    }

    @Test
    void aMistypedTrustedProxyListSkipsBadEntriesInsteadOfFailing() {
        assertThat(ClientIp.parse("10.0.0.0/33, /abc, 172.16.0.0/12, nonsense, ::1/129")).hasSize(1);
        assertThat(ClientIp.parse("garbage")).isEmpty();
    }
}
