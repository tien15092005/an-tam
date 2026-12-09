package vn.antam.group;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MvcResult;

import vn.antam.IntegrationTest;

/**
 * The permission matrix of SKILL_AN_TAM.md §5, checked cell by cell against a real database:
 * owner, member, elder and outsider each try every group action.
 */
class GroupAuthorizationTest extends IntegrationTest {

    @org.springframework.beans.factory.annotation.Autowired
    org.springframework.jdbc.core.JdbcTemplate jdbc;

    Account owner;
    Account member;
    Account outsider;
    Account elder;
    Long groupId;
    Long elderId;

    @BeforeEach
    void family() throws Exception {
        owner = registerCaregiver("Chi Hoa");
        member = registerCaregiver("Anh Nam");
        outsider = registerCaregiver("Nguoi La");

        groupId = readId(body(mvc.perform(json(as(owner, post("/api/groups")), "{\"name\":\"Nhà bà Lan\"}"))
                .andExpect(status().isCreated()).andReturn()), "$.id");

        String invite = read(body(mvc.perform(as(owner, post("/api/groups/" + groupId + "/invites")))
                .andExpect(status().isCreated()).andReturn()), "$.code");
        mvc.perform(json(as(member, post("/api/invites/accept")), "{\"code\":\"" + invite + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.myRole").value("MEMBER"));

        elderId = readId(body(mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/elders")),
                "{\"callName\":\"Bà Lan\",\"birthYear\":1952}")).andExpect(status().isCreated()).andReturn()), "$.userId");
        elder = pairElder(pairingCode(owner, groupId, elderId));
    }

    @Test
    void everyMemberCanViewTheGroupButOutsidersCannotEvenSeeIt() throws Exception {
        for (Account a : List.of(owner, member, elder)) {
            mvc.perform(as(a, get("/api/groups/" + groupId))).andExpect(status().isOk())
                    .andExpect(jsonPath("$.members.length()").value(3));
        }
        mvc.perform(as(outsider, get("/api/groups/" + groupId))).andExpect(status().isNotFound());
        mvc.perform(get("/api/groups/" + groupId)).andExpect(status().isUnauthorized());
    }

    @Test
    void onlyTheOwnerManagesTheGroup() throws Exception {
        String elderBody = "{\"callName\":\"Ông Tư\"}";
        String transfer = "{\"userId\":" + member.id() + "}";
        for (Account a : List.of(member, elder)) {
            mvc.perform(json(as(a, post("/api/groups/" + groupId + "/elders")), elderBody)).andExpect(status().isForbidden());
            mvc.perform(json(as(a, patch("/api/groups/" + groupId + "/elders/" + elderId)), elderBody)).andExpect(status().isForbidden());
            mvc.perform(as(a, post("/api/groups/" + groupId + "/elders/" + elderId + "/pairing-code"))).andExpect(status().isForbidden());
            mvc.perform(as(a, post("/api/groups/" + groupId + "/invites"))).andExpect(status().isForbidden());
            mvc.perform(json(as(a, post("/api/groups/" + groupId + "/transfer-ownership")), transfer)).andExpect(status().isForbidden());
            mvc.perform(as(a, delete("/api/groups/" + groupId + "/members/" + member.id()))).andExpect(status().isForbidden());
            mvc.perform(json(as(a, patch("/api/groups/" + groupId)), "{\"name\":\"X\"}")).andExpect(status().isForbidden());
        }
        // Outsiders get 404 for owner actions too, so group ids cannot be probed.
        mvc.perform(as(outsider, post("/api/groups/" + groupId + "/invites"))).andExpect(status().isNotFound());
        mvc.perform(json(as(outsider, post("/api/groups/" + groupId + "/elders")), elderBody)).andExpect(status().isNotFound());
        // The owner can do all of it.
        mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/elders")), elderBody)).andExpect(status().isCreated());
        mvc.perform(json(as(owner, patch("/api/groups/" + groupId)), "{\"name\":\"Nhà ông bà\"}")).andExpect(status().isNoContent());
    }

    @Test
    void eldersCannotCreateOrJoinGroupsOrLeave() throws Exception {
        mvc.perform(json(as(elder, post("/api/groups")), "{\"name\":\"X\"}")).andExpect(status().isForbidden());
        String invite = read(body(mvc.perform(as(owner, post("/api/groups/" + groupId + "/invites"))).andReturn()), "$.code");
        mvc.perform(json(as(elder, post("/api/invites/accept")), "{\"code\":\"" + invite + "\"}")).andExpect(status().isForbidden());
        mvc.perform(as(elder, post("/api/groups/" + groupId + "/leave"))).andExpect(status().isForbidden());
        mvc.perform(as(elder, get("/api/me"))).andExpect(jsonPath("$.accountType").value("ELDER"))
                .andExpect(jsonPath("$.groups[0].myRole").value("ELDER"));
    }

    @Test
    void aCaregiverCanBeInSeveralGroupsAndSwitchBetweenThem() throws Exception {
        mvc.perform(json(as(member, post("/api/groups")), "{\"name\":\"Nhà ông bà ngoại\"}")).andExpect(status().isCreated());
        mvc.perform(as(member, get("/api/groups"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[?(@.myRole == 'OWNER')]").exists())
                .andExpect(jsonPath("$[?(@.myRole == 'MEMBER')]").exists());
    }

    @Test
    void inviteCodesWorkOnceAndAreCaseInsensitive() throws Exception {
        String code = read(body(mvc.perform(as(owner, post("/api/groups/" + groupId + "/invites"))).andReturn()), "$.code");
        Account second = registerCaregiver("Em Ut");
        mvc.perform(json(as(second, post("/api/invites/accept")), "{\"code\":\"" + code.toLowerCase() + "\"}")).andExpect(status().isOk());
        Account third = registerCaregiver("Chau");
        mvc.perform(json(as(third, post("/api/invites/accept")), "{\"code\":\"" + code + "\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("invalid_code"));
        mvc.perform(json(as(member, post("/api/invites/accept")), "{\"code\":\"" + code + "\"}")).andExpect(status().isBadRequest());
    }

    @Test
    void transferringOwnershipMovesTheRights() throws Exception {
        mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/transfer-ownership")), "{\"userId\":" + elderId + "}"))
                .andExpect(status().isBadRequest());
        mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/transfer-ownership")), "{\"userId\":" + member.id() + "}"))
                .andExpect(status().isNoContent());
        mvc.perform(as(owner, post("/api/groups/" + groupId + "/invites"))).andExpect(status().isForbidden());
        mvc.perform(as(member, post("/api/groups/" + groupId + "/invites"))).andExpect(status().isCreated());
        mvc.perform(as(member, get("/api/groups/" + groupId))).andExpect(jsonPath("$.myRole").value("OWNER"));
    }

    @Test
    void ownerMustHandOverBeforeLeavingAndTheLastCaregiverDeletesTheGroup() throws Exception {
        mvc.perform(as(owner, post("/api/groups/" + groupId + "/leave")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("transfer_required"));
        mvc.perform(as(member, post("/api/groups/" + groupId + "/leave"))).andExpect(status().isNoContent());
        mvc.perform(as(member, get("/api/groups/" + groupId))).andExpect(status().isNotFound());

        mvc.perform(as(owner, post("/api/groups/" + groupId + "/leave")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("confirm_delete_required"));
        mvc.perform(as(owner, post("/api/groups/" + groupId + "/leave").param("confirmDelete", "true"))).andExpect(status().isNoContent());
        mvc.perform(as(owner, get("/api/groups/" + groupId))).andExpect(status().isNotFound());
        // The elder's phone is signed out with the group gone.
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized());
    }

    @Test
    void ownerCanRemoveMembersButNotElders() throws Exception {
        mvc.perform(as(owner, delete("/api/groups/" + groupId + "/members/" + elderId))).andExpect(status().isBadRequest());
        mvc.perform(as(owner, delete("/api/groups/" + groupId + "/members/" + member.id()))).andExpect(status().isNoContent());
        mvc.perform(as(member, get("/api/groups/" + groupId))).andExpect(status().isNotFound());
    }

    @Test
    void pairingCodesAreSingleUseAndANewPhoneSignsOutTheOldOne() throws Exception {
        String code = pairingCode(owner, groupId, elderId);
        Account newPhone = pairElder(code);
        mvc.perform(json(post("/api/auth/elder-pair"), "{\"code\":\"" + code + "\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("invalid_code"));
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized());
        refresh(newPhone.refreshToken()).andExpect(status().isOk());
    }

    @Test
    void creatingANewPairingCodeCancelsTheOldOne() throws Exception {
        String first = pairingCode(owner, groupId, elderId);
        pairingCode(owner, groupId, elderId);
        mvc.perform(json(post("/api/auth/elder-pair"), "{\"code\":\"" + first + "\"}")).andExpect(status().isBadRequest());
    }

    @Test
    void refreshTokensRotateAndReplayRevokesEverySession() throws Exception {
        String second = read(body(refresh(owner.refreshToken()).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        String third = read(body(refresh(second).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        refresh(owner.refreshToken()).andExpect(status().isUnauthorized()); // replay after the next token was used
        refresh(third).andExpect(status().isUnauthorized());                 // so every session is revoked
    }

    @Test
    void aRefreshWhoseReplyWasLostCanBeSentAgainWithoutSigningTheElderOut() throws Exception {
        // The reply carrying the second token never reached the phone (bad network), so it sends the first again.
        String lost = read(body(refresh(elder.refreshToken()).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        String retried = read(body(refresh(elder.refreshToken()).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        refresh(lost).andExpect(status().isUnauthorized());     // the reply nobody received is dropped
        refresh(retried).andExpect(status().isOk());            // the phone carries on
    }

    @Test
    void aLateRetryOfAnOldRefreshTokenIsTreatedAsStolen() throws Exception {
        String second = read(body(refresh(elder.refreshToken()).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        jdbc.update("UPDATE refresh_tokens SET rotated_at = rotated_at - interval '10 minutes' WHERE user_id = ? "
                + "AND rotated_at IS NOT NULL", elderId);
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized());
        refresh(second).andExpect(status().isUnauthorized());
    }

    @Test
    void aSiblingCanResetAForgottenPasswordWithAOneTimeCode() throws Exception {
        String email = read(body(mvc.perform(as(owner, get("/api/me"))).andReturn()), "$.email");
        String code = read(body(mvc.perform(as(member, post("/api/groups/" + groupId + "/members/" + owner.id() + "/password-reset")))
                .andExpect(status().isCreated()).andReturn()), "$.code");
        String reset = "{\"email\":\"" + email + "\",\"code\":\"" + code + "\",\"newPassword\":\"matkhaumoi456\"}";
        mvc.perform(json(post("/api/auth/password-reset"), reset)).andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken").exists());
        mvc.perform(json(post("/api/auth/password-reset"), reset)).andExpect(status().isBadRequest()); // once only
        refresh(owner.refreshToken()).andExpect(status().isUnauthorized());                         // old sessions end
        mvc.perform(json(post("/api/auth/login"), "{\"email\":\"" + email + "\",\"password\":\"matkhaumoi456\"}"))
                .andExpect(status().isOk());
        // Someone outside the family cannot create codes, nor can a parent's account be reset this way.
        mvc.perform(as(outsider, post("/api/groups/" + groupId + "/members/" + owner.id() + "/password-reset")))
                .andExpect(status().isNotFound());
        mvc.perform(as(member, post("/api/groups/" + groupId + "/members/" + elderId + "/password-reset")))
                .andExpect(status().isNotFound());
    }

    @Test
    void anOrdinaryMemberCannotMakeAResetCodeForAnotherMemberAndTheOwnerIsToldAboutEveryCode() throws Exception {
        Account second = registerCaregiver("Chi Mai");
        String invite = read(body(mvc.perform(as(owner, post("/api/groups/" + groupId + "/invites"))).andReturn()), "$.code");
        mvc.perform(json(as(second, post("/api/invites/accept")), "{\"code\":\"" + invite + "\"}")).andExpect(status().isOk());
        mvc.perform(as(member, post("/api/groups/" + groupId + "/members/" + second.id() + "/password-reset")))
                .andExpect(status().isForbidden());
        mvc.perform(as(owner, post("/api/groups/" + groupId + "/members/" + second.id() + "/password-reset")))
                .andExpect(status().isCreated());
        mvc.perform(as(member, post("/api/groups/" + groupId + "/members/" + owner.id() + "/password-reset")))
                .andExpect(status().isCreated());
        assertThat(jdbc.queryForObject("SELECT count(*) FROM notification_outbox WHERE user_id = ? AND kind = 'ACCOUNT'",
                Integer.class, owner.id())).isEqualTo(1);
        assertThat(jdbc.queryForObject("SELECT count(*) FROM audit_logs WHERE group_id = ? AND action = 'PASSWORD_RESET_CODE'",
                Integer.class, groupId)).isEqualTo(2);
    }

    @Test
    void aReplayedTokenKeepsTheElderPhoneButAPairedReplacementSignsTheOldOneOut() throws Exception {
        String second = read(body(refresh(elder.refreshToken()).andExpect(status().isOk()).andReturn()), "$.refreshToken");
        refresh(second).andExpect(status().isOk());
        refresh(elder.refreshToken()).andExpect(jsonPath("$.code").value("invalid_session")); // maybe a lost reply
        Account fresh = pairElder(pairingCode(owner, groupId, elderId));
        Account newPhone = pairElder(pairingCode(owner, groupId, elderId));
        refresh(fresh.refreshToken()).andExpect(jsonPath("$.code").value("device_signed_out"));  // replaced phone
        refresh(newPhone.refreshToken()).andExpect(status().isOk());
    }

    @Test
    void anOldPhoneWithALostReplyIsWipedAndDoesNotSignOutTheNewPhone() throws Exception {
        // T0 -> T1 but the reply was lost: the old phone still holds T0.
        refresh(elder.refreshToken()).andExpect(status().isOk());
        Account newPhone = pairElder(pairingCode(owner, groupId, elderId));   // the family pairs a new phone
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized())     // the old phone sends T0 again
                .andExpect(jsonPath("$.code").value("device_signed_out"));
        refresh(newPhone.refreshToken()).andExpect(status().isOk());          // the new phone keeps working
    }

    @Test
    void theOwnerSeesResetCodesMadeForThemInTheApp() throws Exception {
        mvc.perform(as(member, post("/api/groups/" + groupId + "/members/" + owner.id() + "/password-reset")))
                .andExpect(status().isCreated());
        mvc.perform(as(owner, get("/api/me/account-events"))).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].action").value("PASSWORD_RESET_CODE"))
                .andExpect(jsonPath("$[0].byName").value("Anh Nam"));
    }

    @Test
    void changingThePasswordNeedsTheCurrentOneAndEndsOtherSessions() throws Exception {
        mvc.perform(json(as(member, post("/api/me/password")), "{\"currentPassword\":\"sai-roi-123\",\"newPassword\":\"matkhaumoi456\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("wrong_password"));
        mvc.perform(json(as(member, post("/api/me/password")), "{\"currentPassword\":\"matkhau123\",\"newPassword\":\"matkhaumoi456\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.refreshToken").exists());
        refresh(member.refreshToken()).andExpect(status().isUnauthorized());
    }

    @Test
    void aVietnamesePasswordOverBcryptsLimitIsRefusedClearly() throws Exception {
        String longVietnamese = "Đường-về-nhà-bà-ngoại-thật-là-xa-ơi-hỡi-người-ở-lại-đừng-buồn"; // under 72 characters, over 72 bytes
        mvc.perform(json(post("/api/auth/register"), "{\"email\":\"dai." + java.util.UUID.randomUUID().toString().substring(0, 6)
                        + "@test.vn\",\"password\":\"" + longVietnamese + "\",\"displayName\":\"Dài\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("password_too_long"));
    }

    @Test
    void theOwnerCanSignOutALostElderPhone() throws Exception {
        mvc.perform(as(member, post("/api/groups/" + groupId + "/elders/" + elderId + "/sign-out"))).andExpect(status().isForbidden());
        mvc.perform(as(owner, post("/api/groups/" + groupId + "/elders/" + elderId + "/sign-out"))).andExpect(status().isNoContent());
        // The lost phone is told to forget everything, not just to pair again...
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("device_signed_out"));
        // ...and its access token stops working at once, not after 15 minutes.
        mvc.perform(as(elder, get("/api/me/schedule"))).andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("invalid_session"));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM devices WHERE user_id = ?", Integer.class, elderId)).isZero();
        mvc.perform(as(owner, get("/api/groups/" + groupId))).andExpect(jsonPath("$.members.length()").value(3)); // data stays
    }

    @Test
    void anElderWithAnUnknownTimeZoneIsRejected() throws Exception {
        mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/elders")),
                        "{\"callName\":\"Ông Ba\",\"timezone\":\"Asia/HoChiMinh\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("invalid_timezone"));
    }

    @Test
    void guessingPairingCodesIsStoppedAfterTenTries() throws Exception {
        clearAttemptLimits(); // setup already paired one phone from this address
        for (int i = 0; i < 10; i++) {
            mvc.perform(json(post("/api/auth/elder-pair"), "{\"code\":\"00000" + i + "\"}")).andExpect(status().isBadRequest());
        }
        mvc.perform(json(post("/api/auth/elder-pair"), "{\"code\":\"123456\"}"))
                .andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("too_many_attempts"));
    }

    @Test
    void anOldPhoneSigningInAgainDoesNotSignOutTheNewOne() throws Exception {
        Account newPhone = pairElder(pairingCode(owner, groupId, elderId));
        refresh(elder.refreshToken()).andExpect(status().isUnauthorized());
        refresh(newPhone.refreshToken()).andExpect(status().isOk());
    }

    @Test
    void loginChecksThePassword() throws Exception {
        String email = read(body(mvc.perform(as(owner, get("/api/me"))).andReturn()), "$.email");
        mvc.perform(json(post("/api/auth/login"), "{\"email\":\"" + email + "\",\"password\":\"sai-mat-khau\"}"))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("bad_credentials"));
        mvc.perform(json(post("/api/auth/login"), "{\"email\":\"" + email.toUpperCase() + "\",\"password\":\"matkhau123\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.accessToken").exists());
    }

    @Test
    void registeringTheSameEmailTwiceIsRejected() throws Exception {
        String email = read(body(mvc.perform(as(owner, get("/api/me"))).andReturn()), "$.email");
        mvc.perform(json(post("/api/auth/register"),
                        "{\"email\":\"" + email + "\",\"password\":\"matkhau123\",\"displayName\":\"Trung\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("email_taken"));
    }

    @Test
    void transferringOwnershipWithoutUserIdReturnsBadRequest() throws Exception {
        mvc.perform(json(as(owner, post("/api/groups/" + groupId + "/transfer-ownership")), "{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation"));
    }

    @Test
    void caregiversCanUpdateOwnProfileAndEldersCannot() throws Exception {
        mvc.perform(json(as(owner, patch("/api/me")), "{\"displayName\":\"  Chị Hoa Mới  \",\"phone\":\" 0987654321 \"}"))
                .andExpect(status().isNoContent());
        mvc.perform(as(owner, get("/api/me")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Chị Hoa Mới"))
                .andExpect(jsonPath("$.phone").value("0987654321"));

        // Blank/whitespace phone normalizes to null.
        mvc.perform(json(as(owner, patch("/api/me")), "{\"displayName\":\"Chị Hoa\",\"phone\":\"   \"}"))
                .andExpect(status().isNoContent());
        mvc.perform(as(owner, get("/api/me")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Chị Hoa"))
                .andExpect(jsonPath("$.phone").doesNotExist());

        // Blank displayName rejected with 400.
        mvc.perform(json(as(owner, patch("/api/me")), "{\"displayName\":\"   \",\"phone\":\"0900\"}"))
                .andExpect(status().isBadRequest());

        // Elder rejected with 403.
        mvc.perform(json(as(elder, patch("/api/me")), "{\"displayName\":\"Bà Lan\",\"phone\":\"0900\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    void pairingAReplacementElderPhoneForgetsOldDeviceTokens() throws Exception {
        mvc.perform(json(as(elder, put("/api/me/device")), "{\"fcmToken\":\"old-elder-tok-" + elderId + "\",\"platform\":\"ANDROID\"}"))
                .andExpect(status().isNoContent());
        assertThat(jdbc.queryForObject("SELECT count(*) FROM devices WHERE user_id = ?", Integer.class, elderId)).isEqualTo(1);

        pairElder(pairingCode(owner, groupId, elderId));
        assertThat(jdbc.queryForObject("SELECT count(*) FROM devices WHERE user_id = ?", Integer.class, elderId)).isZero();
    }

    private org.springframework.test.web.servlet.ResultActions refresh(String refreshToken) throws Exception {
        return mvc.perform(post("/api/auth/refresh").contentType(MediaType.APPLICATION_JSON)
                .content("{\"refreshToken\":\"" + refreshToken + "\"}"));
    }
}
