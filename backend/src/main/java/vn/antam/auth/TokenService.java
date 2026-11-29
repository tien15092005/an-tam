package vn.antam.auth;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import vn.antam.common.ApiException;
import vn.antam.user.AccountType;
import vn.antam.user.User;
import vn.antam.user.UserRepository;

/** Issues short-lived access tokens (JWT) and rotating refresh tokens. */
@Service
public class TokenService {

    public record TokenPair(String accessToken, String refreshToken, long expiresInSeconds) {
    }

    /**
     * Why sessions end. The phone treats them differently: after {@link #REUSED} (maybe just a lost reply on a bad
     * network) a parent's phone keeps reminding from its saved copy; after the others it must forget everything.
     */
    public enum Reason {
        /** An old refresh token came back: possibly stolen, possibly a lost reply. */
        REUSED,
        /** A new phone was paired for the parent: the old one stops. */
        REPLACED,
        /** "Đăng xuất máy", deletion, or an admin action: the phone stops and forgets. */
        SIGNED_OUT,
        /** The password changed: every other phone signs out. */
        PASSWORD_CHANGED;

        boolean wipesPhone() {
            return this != REUSED;
        }
    }

    private final JwtEncoder jwtEncoder;
    private final RefreshTokenRepository refreshTokens;
    private final UserRepository users;
    private final Secrets secrets;
    private final Clock clock;
    private final Duration accessTtl;
    private final Duration caregiverRefreshTtl;
    private final Duration elderRefreshTtl;
    private final Duration reuseGrace;

    public TokenService(JwtEncoder jwtEncoder, RefreshTokenRepository refreshTokens, UserRepository users,
                        Secrets secrets, Clock clock,
                        @Value("${antam.jwt.access-ttl:15m}") Duration accessTtl,
                        @Value("${antam.jwt.refresh-ttl:30d}") Duration caregiverRefreshTtl,
                        @Value("${antam.jwt.elder-refresh-ttl:365d}") Duration elderRefreshTtl,
                        @Value("${antam.jwt.refresh-reuse-grace:2m}") Duration reuseGrace) {
        this.jwtEncoder = jwtEncoder;
        this.refreshTokens = refreshTokens;
        this.users = users;
        this.secrets = secrets;
        this.clock = clock;
        this.accessTtl = accessTtl;
        this.caregiverRefreshTtl = caregiverRefreshTtl;
        this.elderRefreshTtl = elderRefreshTtl;
        this.reuseGrace = reuseGrace;
    }

    @Transactional
    public TokenPair issue(User user, String deviceName) {
        return issueSaving(user, deviceName).pair();
    }

    private record Issued(RefreshToken token, TokenPair pair) {
    }

    private Issued issueSaving(User user, String deviceName) {
        Instant now = clock.instant();
        // Elders pair once and should not be logged out for a year; caregivers re-login monthly.
        Duration refreshTtl = user.getAccountType() == AccountType.ELDER ? elderRefreshTtl : caregiverRefreshTtl;
        String refresh = secrets.refreshToken();
        RefreshToken saved = refreshTokens.save(
                new RefreshToken(user.getId(), secrets.hashToken(refresh), deviceName, now, now.plus(refreshTtl)));
        return new Issued(saved, new TokenPair(accessToken(user, now), refresh, accessTtl.toSeconds()));
    }

    /**
     * Swaps a refresh token for a new pair.
     * <p>
     * A token that was already exchanged is normally a copy being replayed, so every session of that user is
     * revoked. One exception: on a bad mobile network the reply to the first exchange can be lost, and the phone
     * sends the same token again. If that happens within {@code reuseGrace} and the token it was exchanged for has
     * never been used, the unused one is dropped and a new pair is issued instead of signing the phone out.
     * A token revoked for other reasons (logout, a new phone paired) is simply refused.
     */
    @Transactional(noRollbackFor = ApiException.class)
    public TokenPair refresh(String refreshToken) {
        Instant now = clock.instant();
        RefreshToken current = refreshTokens.findForUpdate(secrets.hashToken(refreshToken == null ? "" : refreshToken))
                .orElseThrow(TokenService::invalidSession);
        if (current.wasRotated()) {
            // The phone ended on purpose further down this token's chain (lost phone signed out, a new phone paired):
            // tell this copy to wipe itself, and never treat it as theft, which would sign out the new phone too.
            RefreshToken last = lastInChain(current);
            if (last.isRevoked() && last.getRevokeReason() != null && Reason.valueOf(last.getRevokeReason()).wipesPhone()) {
                throw signedOut();
            }
            RefreshToken next = current.getReplacedBy() == null ? null
                    : refreshTokens.findByIdForUpdate(current.getReplacedBy()).orElse(null);
            boolean lostReply = next != null && !next.wasRotated() && !next.isRevoked()
                    && Duration.between(current.getRotatedAt(), now).compareTo(reuseGrace) <= 0;
            if (!lostReply) {
                endAll(current.getUserId(), Reason.REUSED, now);
                throw invalidSession();
            }
            next.revoke(now);
        } else {
            if (current.isRevoked()) {
                String why = current.getRevokeReason();
                if (why != null && Reason.valueOf(why).wipesPhone()) throw signedOut();
                throw invalidSession();
            }
            if (current.isExpired(now)) throw invalidSession();
        }
        User user = users.findById(current.getUserId()).orElseThrow(TokenService::invalidSession);
        if (user.isDisabled()) throw new ApiException(HttpStatus.FORBIDDEN, "account_disabled", "Tài khoản đã bị khóa.");
        Issued issued = issueSaving(user, current.getDeviceName());
        current.rotate(now, issued.token().getId());
        return issued.pair();
    }

    /** Follows "exchanged for" links to the newest token of this session (bounded, in case of bad data). */
    private RefreshToken lastInChain(RefreshToken start) {
        RefreshToken t = start;
        for (int i = 0; i < 1000 && t.getReplacedBy() != null; i++) {
            RefreshToken n = refreshTokens.findById(t.getReplacedBy()).orElse(null);
            if (n == null) break;
            t = n;
        }
        return t;
    }

    @Transactional
    public void revoke(String refreshToken) {
        refreshTokens.findByTokenHash(secrets.hashToken(refreshToken == null ? "" : refreshToken))
                .ifPresent(t -> t.revoke(clock.instant()));
    }

    /** Ends every session of the user, refresh and access tokens alike. */
    @Transactional
    public void revokeAll(Long userId, Reason reason) {
        endAll(userId, reason, clock.instant());
    }

    private void endAll(Long userId, Reason reason, Instant now) {
        refreshTokens.revokeAllForUser(userId, now, reason.name());
        users.findById(userId).ifPresent(User::endSessions);
    }

    private String accessToken(User user, Instant now) {
        JwtClaimsSet claims = JwtClaimsSet.builder()
                .issuer("an-tam")
                .subject(String.valueOf(user.getId()))
                .issuedAt(now)
                .expiresAt(now.plus(accessTtl))
                .claim("typ", user.getAccountType().name())
                .claim("ver", user.getTokenVersion())
                .build();
        return jwtEncoder.encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(), claims)).getTokenValue();
    }

    private static ApiException signedOut() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "device_signed_out",
                "Máy này đã được đăng xuất. Nhờ con tạo mã mới nếu cần dùng lại.");
    }

    private static ApiException invalidSession() {
        return new ApiException(HttpStatus.UNAUTHORIZED, "invalid_session", "Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.");
    }
}
