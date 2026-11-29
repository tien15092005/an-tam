-- Why a session ended: after a possible lost reply (REUSED) a parent's phone keeps reminding; after REPLACED,
-- SIGNED_OUT or PASSWORD_CHANGED it forgets everything (e.g. a lost phone signed out by the family).
ALTER TABLE refresh_tokens ADD COLUMN revoke_reason VARCHAR(20);

-- Goes up each time all of a user's sessions end; access tokens carry it, an older one is refused at once
-- (no 15-minute tail after a lost phone is signed out or the password changes).
ALTER TABLE users ADD COLUMN token_version INT NOT NULL DEFAULT 0;
