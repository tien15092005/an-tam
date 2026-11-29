package vn.antam.common;

import java.net.InetAddress;
import java.util.Arrays;
import java.util.List;

import jakarta.servlet.http.HttpServletRequest;

/**
 * The address of the phone behind a request, for per-address attempt limits.
 * <p>
 * The backend is reached through cloudflared running on the same machine, so every request arrives from
 * localhost or the Docker bridge network. Cloudflare puts the real address in {@code CF-Connecting-IP}. That header
 * is trusted only when the request comes from one of those hops ({@code TRUSTED_PROXIES}, by default loopback and
 * Docker's 172.16.0.0/12). Not every private address: on a shared LAN or VPS network anyone could send the header
 * to dodge the limits. Set {@code TRUSTED_PROXIES} (comma-separated CIDRs) if the proxy lives elsewhere.
 */
public final class ClientIp {

    static final String HEADER = "CF-Connecting-IP";
    static final String DEFAULT_TRUSTED = "127.0.0.0/8,::1/128,172.16.0.0/12";

    private static final List<Cidr> TRUSTED = parse(System.getenv().getOrDefault("TRUSTED_PROXIES", DEFAULT_TRUSTED));

    private ClientIp() {
    }

    public static String of(HttpServletRequest request) {
        return of(request, TRUSTED);
    }

    static String of(HttpServletRequest request, List<Cidr> trusted) {
        String remote = request.getRemoteAddr();
        String forwarded = request.getHeader(HEADER);
        if (forwarded != null && !forwarded.isBlank() && isTrustedHop(remote, trusted)) return forwarded.trim();
        return remote;
    }

    static boolean isTrustedHop(String address, List<Cidr> trusted) {
        if (address == null || address.isBlank()) return false;
        try {
            byte[] ip = InetAddress.ofLiteral(address).getAddress(); // literal only: never a DNS lookup
            return trusted.stream().anyMatch(c -> c.contains(ip));
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    static List<Cidr> parse(String spec) {
        return Arrays.stream(spec.split(",")).map(String::trim).filter(s -> !s.isEmpty()).map(Cidr::of).toList();
    }

    /** One network such as 172.16.0.0/12. */
    record Cidr(byte[] network, int prefix) {
        static Cidr of(String text) {
            String[] parts = text.split("/");
            byte[] net = InetAddress.ofLiteral(parts[0]).getAddress();
            int prefix = parts.length > 1 ? Integer.parseInt(parts[1]) : net.length * 8;
            return new Cidr(net, prefix);
        }

        boolean contains(byte[] ip) {
            if (ip.length != network.length) return false;
            int full = prefix / 8;
            for (int i = 0; i < full; i++) if (ip[i] != network[i]) return false;
            int rest = prefix % 8;
            if (rest == 0) return true;
            int mask = 0xFF << (8 - rest) & 0xFF;
            return (ip[full] & mask) == (network[full] & mask);
        }
    }
}
