package vn.antam.user;

import java.util.List;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import vn.antam.auth.CurrentUser;
import vn.antam.common.ApiException;
import vn.antam.group.GroupDtos.GroupSummary;
import vn.antam.group.GroupService;

@RestController
public class MeController {

    public record MeResponse(Long id, AccountType accountType, String displayName, String email, String phone,
                             List<GroupSummary> groups) {
    }

    public record UpdateMeRequest(@NotBlank @Size(max = 100) String displayName, @Size(max = 20) String phone) {
    }

    private final UserRepository users;
    private final GroupService groups;

    public MeController(UserRepository users, GroupService groups) {
        this.users = users;
        this.groups = groups;
    }

    @GetMapping("/api/me")
    public MeResponse me(@CurrentUser Long me) {
        User u = users.findById(me).orElseThrow(() -> ApiException.notFound("tài khoản"));
        return new MeResponse(u.getId(), u.getAccountType(), u.getDisplayName(), u.getEmail(), u.getPhone(), groups.myGroups(me));
    }

    @PatchMapping("/api/me")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void updateMe(@CurrentUser Long me, @Valid @RequestBody UpdateMeRequest r) {
        User u = users.findById(me).orElseThrow(() -> ApiException.notFound("tài khoản"));
        if (u.getAccountType() == AccountType.ELDER) {
            throw ApiException.forbidden("Hồ sơ của bố mẹ do trưởng nhóm cập nhật.");
        }
        String phone = r.phone() == null || r.phone().isBlank() ? null : r.phone().trim();
        u.rename(r.displayName().trim(), phone);
    }
}
