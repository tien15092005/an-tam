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

    private static final List<Cidr> TRUSTED = trustedFromEnvironment();

    /** A mistyped TRUSTED_PROXIES must not break login and pairing: bad entries are skipped, none left = default. */
    private static List<Cidr> trustedFromEnvironment() {
        String spec = System.getenv().getOrDefault("TRUSTED_PROXIES", DEFAULT_TRUSTED);
        List<Cidr> parsed = parse(spec);
        if (parsed.isEmpty()) {
            org.slf4j.LoggerFactory.getLogger(ClientIp.class).warn("TRUSTED_PROXIES has no valid network; using {}", DEFAULT_TRUSTED);
            return parse(DEFAULT_TRUSTED);
        }
        return parsed;
    }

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

    /** Valid networks of a comma-separated list; malformed entries (bad address, prefix out of range) are left out. */
    static List<Cidr> parse(String spec) {
        return Arrays.stream(spec.split(",")).map(String::trim).filter(s -> !s.isEmpty())
                .map(Cidr::tryOf).filter(java.util.Objects::nonNull).toList();
    }

    /** One network such as 172.16.0.0/12. */
    record Cidr(byte[] network, int prefix) {
        static Cidr tryOf(String text) {
            try {
                String[] parts = text.split("/");
                if (parts.length > 2 || parts[0].isBlank()) return null;
                byte[] net = InetAddress.ofLiteral(parts[0]).getAddress();
                int prefix = parts.length > 1 ? Integer.parseInt(parts[1].trim()) : net.length * 8;
                if (prefix < 0 || prefix > net.length * 8) return null;
                return new Cidr(net, prefix);
            } catch (IllegalArgumentException e) {
                return null; // includes NumberFormatException
            }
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
