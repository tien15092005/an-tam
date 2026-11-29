package vn.antam.auth;

import java.io.IOException;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * An access token stays valid for a few minutes after it is issued. When an admin locks an account, this
 * makes the lock take effect on the very next request instead (plan §10: "khóa làm mất phiên").
 */
public class DisabledAccountFilter extends OncePerRequestFilter {

    private final JdbcTemplate jdbc;

    public DisabledAccountFilter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.isAuthenticated() && auth.getName() != null && auth.getName().matches("\\d+")) {
            int[] version = {0};
            Boolean disabled = jdbc.query("SELECT disabled, token_version FROM users WHERE id = ?", rs -> {
                if (!rs.next()) return Boolean.TRUE;
                version[0] = rs.getInt(2);
                return rs.getBoolean(1);
            }, Long.valueOf(auth.getName()));
            // Sessions ended after this token was issued (lost phone, new password): refuse it now, not in 15 minutes.
            Object claim = auth instanceof org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken jwt
                    ? jwt.getToken().getClaims().get("ver") : null;
            int issuedWith = claim instanceof Number n ? n.intValue() : 0;
            if (!Boolean.TRUE.equals(disabled) && issuedWith != version[0]) {
                SecurityContextHolder.clearContext();
                res.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                res.setContentType("application/json;charset=UTF-8");
                res.getWriter().write("{\"code\":\"invalid_session\",\"detail\":\"Phiên đăng nhập đã kết thúc.\"}");
                return;
            }
            if (Boolean.TRUE.equals(disabled)) {
                SecurityContextHolder.clearContext();
                res.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                res.setContentType("application/json;charset=UTF-8");
                res.getWriter().write("{\"code\":\"account_disabled\",\"detail\":\"Tài khoản đã bị khóa.\"}");
                return;
            }
        }
        chain.doFilter(req, res);
    }
}
