use axum::http::HeaderMap;
use rand::RngCore;
use sqlx::{MySqlPool, Row};

/// Verifies both Rust `$2b$`/`$2a$` and existing PHP `password_hash()` `$2y$` bcrypt hashes seamlessly!
pub fn verify_password(password: &str, stored_hash: &str) -> bool {
    let normalized = if let Some(rest) = stored_hash.strip_prefix("$2y$") {
        format!("$2b${rest}")
    } else {
        stored_hash.to_string()
    };
    bcrypt::verify(password, &normalized).unwrap_or(false)
}

pub fn hash_password(password: &str) -> Result<String, bcrypt::BcryptError> {
    bcrypt::hash(password, 10)
}

pub fn generate_session_token() -> String {
    let mut bytes = [0u8; 32];
    rand::thread_rng().fill_bytes(&mut bytes);
    hex::encode(bytes)
}

pub fn extract_bearer(headers: &HeaderMap) -> Option<String> {
    let auth = headers.get("authorization")?.to_str().ok()?;
    let trimmed = auth.trim();
    if let Some(rest) = trimmed.strip_prefix("Bearer ").or_else(|| trimmed.strip_prefix("bearer ")) {
        let tok = rest.trim();
        if !tok.is_empty() && tok.chars().all(|c| c.is_ascii_alphanumeric() || "._-".contains(c)) {
            return Some(tok.to_string());
        }
    }
    None
}

#[derive(Debug, Clone)]
pub struct AuthUser {
    pub id: i64,
    pub username: String,
    pub email: String,
    pub display_name: String,
    pub phone: String,
    pub status_text: String,
    pub avatar_color: String,
    pub coach_id: String,
    pub meal_target: i32,
    pub water_target: i32,
    pub sugar_target: i32,
    pub meal_reminder: bool,
    pub run_reminder: bool,
    pub bot_auto_join: bool,
    pub xp: i32,
    pub streak_days: i32,
}

impl AuthUser {
    pub fn to_json(&self) -> serde_json::Value {
        serde_json::json!({
            "id": self.id,
            "username": self.username,
            "email": self.email,
            "displayName": self.display_name,
            "phone": self.phone,
            "statusText": self.status_text,
            "avatarColor": self.avatar_color,
            "coachId": self.coach_id,
            "mealTarget": self.meal_target,
            "waterTarget": self.water_target,
            "sugarTarget": self.sugar_target,
            "mealReminder": self.meal_reminder,
            "runReminder": self.run_reminder,
            "botAutoJoin": self.bot_auto_join,
            "xp": self.xp,
            "streakDays": self.streak_days,
            "online": true
        })
    }
}

pub async fn require_user(pool: &MySqlPool, token: &str) -> Result<AuthUser, ()> {
    let row = sqlx::query(
        "SELECT u.id, u.username, u.email, u.display_name, u.phone, u.status_text, u.avatar_color, \
                u.coach_id, u.meal_target, u.water_target, COALESCE(u.sugar_target, 25) AS sugar_target, \
                u.meal_reminder, u.run_reminder, u.bot_auto_join, u.xp, u.streak_days \
         FROM sessions s JOIN users u ON u.id = s.user_id \
         WHERE s.token = ? AND s.expires_at > NOW() LIMIT 1",
    )
    .bind(token)
    .fetch_optional(pool)
    .await
    .map_err(|_| ())?
    .ok_or(())?;

    let uid: i64 = row.get::<i32, _>("id") as i64;
    let _ = sqlx::query("UPDATE users SET last_seen = NOW() WHERE id = ?")
        .bind(uid)
        .execute(pool)
        .await;

    Ok(AuthUser {
        id: uid,
        username: row.get("username"),
        email: row.get("email"),
        display_name: row.get("display_name"),
        phone: row.try_get("phone").unwrap_or_default(),
        status_text: row.try_get("status_text").unwrap_or_else(|_| "Aktif di Balay!".to_string()),
        avatar_color: row.try_get("avatar_color").unwrap_or_else(|_| "#98DCF5".to_string()),
        coach_id: row.try_get("coach_id").unwrap_or_else(|_| "kiko".to_string()),
        meal_target: row.try_get("meal_target").unwrap_or(3),
        water_target: row.try_get("water_target").unwrap_or(8),
        sugar_target: row.try_get("sugar_target").unwrap_or(25),
        meal_reminder: row.try_get::<i8, _>("meal_reminder").unwrap_or(1) != 0,
        run_reminder: row.try_get::<i8, _>("run_reminder").unwrap_or(1) != 0,
        bot_auto_join: row.try_get::<i8, _>("bot_auto_join").unwrap_or(1) != 0,
        xp: row.try_get("xp").unwrap_or(100),
        streak_days: row.try_get("streak_days").unwrap_or(1),
    })
}
