mod ai;
mod auth;
mod config;
mod db;
mod social_routes;
mod ws;

use axum::{
    extract::{
        ws::{Message as WsMessage, WebSocket, WebSocketUpgrade},
        DefaultBodyLimit, Multipart, Query, State,
    },
    http::{HeaderMap, StatusCode},
    response::IntoResponse,
    routing::{get, post},
    Json, Router,
};
use chrono::Utc;
use futures_util::{SinkExt, StreamExt};
use serde_json::{json, Value};
use sqlx::{mysql::MySqlPoolOptions, MySqlPool, Row};
use std::{collections::HashMap, net::SocketAddr, path::PathBuf, sync::Arc};
use tokio::fs;
use tower_http::{cors::CorsLayer, services::ServeDir};
use tracing::info;

use crate::{
    auth::{extract_bearer, generate_session_token, hash_password, require_user, verify_password, AuthUser},
    config::AppConfig,
    ws::WsHub,
};

#[derive(Clone)]
struct AppState {
    pool: MySqlPool,
    cfg: Arc<AppConfig>,
    ws_hub: WsHub,
}

fn err_json(code: StatusCode, msg: impl Into<String>) -> (StatusCode, Json<Value>) {
    (code, Json(json!({ "ok": false, "error": msg.into() })))
}

fn today_key() -> String {
    Utc::now().format("%Y-%m-%d").to_string()
}

async fn authenticate(state: &AppState, headers: &HeaderMap) -> Result<AuthUser, (StatusCode, Json<Value>)> {
    let tok = extract_bearer(headers)
        .ok_or_else(|| err_json(StatusCode::UNAUTHORIZED, "Silakan login terlebih dahulu."))?;
    require_user(&state.pool, &tok)
        .await
        .map_err(|_| err_json(StatusCode::UNAUTHORIZED, "Sesi login berakhir. Silakan masuk ulang."))
}

// ---------------- HEALTH & AUTO-UPDATE ----------------

async fn health(State(st): State<AppState>) -> impl IntoResponse {
    let count: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM users")
        .fetch_one(&st.pool)
        .await
        .unwrap_or(0);
    Json(json!({
        "ok": true,
        "app": "Balay API",
        "engine": "rust-axum",
        "core": balay_core::CORE_VERSION,
        "version": "12.0.0",
        "users": count,
        "time": Utc::now().to_rfc3339()
    }))
}

async fn app_version(State(st): State<AppState>) -> impl IntoResponse {
    let path = PathBuf::from(&st.cfg.downloads_dir).join("version.json");
    if let Ok(raw) = fs::read_to_string(&path).await {
        if let Ok(mut v) = serde_json::from_str::<Value>(&raw) {
            v["ok"] = json!(true);
            return Json(v);
        }
    }
    Json(json!({
        "ok": true,
        "version": "12.0.0",
        "build": 12,
        "apkUrl": format!("{}/downloads/Balay-latest.apk", st.cfg.public_base_url),
        "apkSizeMb": 53.3,
        "forceUpdate": false,
        "releasedAt": today_key(),
        "changelog": ["Balay Rust Backend API (Axum + WebSocket) + Balay Core Engine!"]
    }))
}

// ---------------- WEBSOCKET REAL-TIME HUB ----------------

async fn ws_handler(
    ws: WebSocketUpgrade,
    Query(q): Query<HashMap<String, String>>,
    State(st): State<AppState>,
) -> impl IntoResponse {
    let token = q.get("token").cloned().unwrap_or_default();
    let Ok(user) = require_user(&st.pool, &token).await else {
        return err_json(StatusCode::UNAUTHORIZED, "Token WebSocket tidak valid.").into_response();
    };
    ws.on_upgrade(move |socket| handle_ws_socket(socket, user.id, st.ws_hub)).into_response()
}

async fn handle_ws_socket(socket: WebSocket, user_id: i64, hub: WsHub) {
    let (mut sender, mut receiver) = socket.split();
    let mut rx = hub.subscribe();
    let welcome = json!({ "event": "connected", "userId": user_id, "engine": "rust-ws" });
    let _ = sender.send(WsMessage::Text(welcome.to_string().into())).await;

    let send_task = tokio::spawn(async move {
        while let Ok(evt) = rx.recv().await {
            if evt.target_user_id == user_id {
                let txt = json!({ "event": evt.event, "payload": evt.payload }).to_string();
                if sender.send(WsMessage::Text(txt.into())).await.is_err() {
                    break;
                }
            }
        }
    });

    while let Some(Ok(msg)) = receiver.next().await {
        if matches!(msg, WsMessage::Close(_)) {
            break;
        }
    }
    send_task.abort();
}

// ---------------- AUTH ----------------

async fn auth_register(State(st): State<AppState>, Json(b): Json<Value>) -> impl IntoResponse {
    let username = b["username"].as_str().unwrap_or("").trim().trim_start_matches('@').to_lowercase();
    let email = b["email"].as_str().unwrap_or("").trim().to_lowercase();
    let password = b["password"].as_str().unwrap_or("");
    let display = b["displayName"].as_str().unwrap_or(&username).trim().to_uppercase();
    let phone: String = b["phone"].as_str().unwrap_or("").chars().filter(|c| c.is_ascii_digit()).collect();

    if username.len() < 3 || username.len() > 24 || !username.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '.' || c == '_') {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Username 3–24 karakter (huruf kecil, angka, titik, underscore).");
    }
    if !email.contains('@') || !email.contains('.') {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Format email tidak valid.");
    }
    if password.len() < 6 {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Password minimal 6 karakter.");
    }

    let exists: Option<i32> = sqlx::query_scalar("SELECT id FROM users WHERE username = ? OR email = ? LIMIT 1")
        .bind(&username)
        .bind(&email)
        .fetch_optional(&st.pool)
        .await
        .unwrap_or(None);
    if exists.is_some() {
        return err_json(StatusCode::CONFLICT, "Username atau email sudah terdaftar.");
    }

    let Ok(hash) = hash_password(password) else {
        return err_json(StatusCode::INTERNAL_SERVER_ERROR, "Gagal memproses password.");
    };
    let res = sqlx::query(
        "INSERT INTO users (username, email, password_hash, display_name, phone, avatar_color) VALUES (?, ?, ?, ?, ?, '#98DCF5')",
    )
    .bind(&username)
    .bind(&email)
    .bind(&hash)
    .bind(if display.is_empty() { username.to_uppercase() } else { display })
    .bind(&phone)
    .execute(&st.pool)
    .await;

    let Ok(done) = res else {
        return err_json(StatusCode::INTERNAL_SERVER_ERROR, "Gagal membuat akun.");
    };
    let uid = done.last_insert_id() as i64;
    let tok = generate_session_token();
    let _ = sqlx::query("INSERT INTO sessions (token, user_id, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 60 DAY))")
        .bind(&tok)
        .bind(uid)
        .execute(&st.pool)
        .await;

    // Seed default meal slots
    for (tp, tm, hint) in [
        ("sarapan", "07:30", "Oatmeal / roti telur & buah"),
        ("siang", "12:30", "Nasi merah, ayam & sayur"),
        ("camilan", "15:30", "Pisang / yogurt & air putih"),
        ("malam", "19:30", "Sup bening / tahu tempe"),
    ] {
        let _ = sqlx::query("INSERT IGNORE INTO user_meal_slots (user_id, type, time_label, menu_hint, enabled) VALUES (?, ?, ?, ?, 1)")
            .bind(uid)
            .bind(tp)
            .bind(tm)
            .bind(hint)
            .execute(&st.pool)
            .await;
    }

    let user = require_user(&st.pool, &tok).await.unwrap();
    (StatusCode::CREATED, Json(json!({ "ok": true, "token": tok, "user": user.to_json() })))
}

async fn auth_login(State(st): State<AppState>, Json(b): Json<Value>) -> impl IntoResponse {
    let ident = b["identifier"]
        .as_str()
        .or_else(|| b["email"].as_str())
        .or_else(|| b["username"].as_str())
        .unwrap_or("")
        .trim()
        .trim_start_matches('@')
        .to_lowercase();
    let password = b["password"].as_str().unwrap_or("");
    if ident.is_empty() || password.is_empty() {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Isi username/email dan password.");
    }
    let row = sqlx::query("SELECT id, password_hash FROM users WHERE username = ? OR email = ? LIMIT 1")
        .bind(&ident)
        .bind(&ident)
        .fetch_optional(&st.pool)
        .await
        .ok()
        .flatten();
    let Some(r) = row else {
        return err_json(StatusCode::UNAUTHORIZED, "Username/email atau password salah.");
    };
    let hash: String = r.get("password_hash");
    if !verify_password(password, &hash) {
        return err_json(StatusCode::UNAUTHORIZED, "Username/email atau password salah.");
    }
    let uid = r.get::<i32, _>("id") as i64;
    let tok = generate_session_token();
    let _ = sqlx::query("INSERT INTO sessions (token, user_id, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 60 DAY))")
        .bind(&tok)
        .bind(uid)
        .execute(&st.pool)
        .await;
    let user = require_user(&st.pool, &tok).await.unwrap();
    (StatusCode::OK, Json(json!({ "ok": true, "token": tok, "user": user.to_json() })))
}

async fn auth_logout(State(st): State<AppState>, headers: HeaderMap) -> impl IntoResponse {
    if let Some(tok) = extract_bearer(&headers) {
        let _ = sqlx::query("DELETE FROM sessions WHERE token = ?").bind(&tok).execute(&st.pool).await;
    }
    Json(json!({ "ok": true }))
}

// ---------------- PROFILE & STATE ----------------

async fn get_me(State(st): State<AppState>, headers: HeaderMap) -> impl IntoResponse {
    match authenticate(&st, &headers).await {
        Ok(u) => (StatusCode::OK, Json(json!({ "ok": true, "user": u.to_json() }))),
        Err(e) => e,
    }
}

async fn update_me(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let name = b["displayName"].as_str().map(|s| s.trim().to_uppercase()).unwrap_or_else(|| u.display_name.clone());
    let meal_t = b["mealTarget"].as_i64().unwrap_or(u.meal_target as i64).clamp(1, 8) as i32;
    let water_t = b["waterTarget"].as_i64().unwrap_or(u.water_target as i64).clamp(4, 16) as i32;
    let sugar_t = b["sugarTarget"].as_i64().unwrap_or(u.sugar_target as i64).clamp(10, 100) as i32;
    let coach = b["coachId"].as_str().filter(|c| matches!(*c, "kiko" | "stella" | "wendy" | "emily")).unwrap_or(&u.coach_id);
    let _ = sqlx::query(
        "UPDATE users SET display_name=?, coach_id=?, meal_target=?, water_target=?, sugar_target=? WHERE id=?",
    )
    .bind(&name)
    .bind(coach)
    .bind(meal_t)
    .bind(water_t)
    .bind(sugar_t)
    .bind(u.id)
    .execute(&st.pool)
    .await;
    let tok = extract_bearer(&headers).unwrap_or_default();
    let fresh = require_user(&st.pool, &tok).await.unwrap_or(u);
    (StatusCode::OK, Json(json!({ "ok": true, "user": fresh.to_json() })))
}

async fn get_state(State(st): State<AppState>, headers: HeaderMap) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let today = today_key();
    let water: i32 = sqlx::query_scalar("SELECT glasses FROM user_water WHERE user_id=? AND day_key=?")
        .bind(u.id).bind(&today).fetch_optional(&st.pool).await.ok().flatten().unwrap_or(0);
    let focus_min: i64 = sqlx::query_scalar("SELECT COALESCE(SUM(minutes),0) FROM user_focus_logs WHERE user_id=? AND day_key=?")
        .bind(u.id).bind(&today).fetch_one(&st.pool).await.unwrap_or(0);

    let meal_rows = sqlx::query("SELECT id, type, name, calories, COALESCE(carbs_g,0) carbs_g, COALESCE(sugar_g,0) sugar_g, COALESCE(protein_g,0) protein_g, COALESCE(fat_g,0) fat_g, COALESCE(fiber_g,0) fiber_g, COALESCE(sodium_mg,0) sodium_mg, COALESCE(health_score,7) health_score, COALESCE(glycemic_level,'sedang') glycemic_level, COALESCE(ai_tip,'') ai_tip, CAST(logged_at AS CHAR) logged_at FROM user_meal_logs WHERE user_id=? ORDER BY id DESC LIMIT 60")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let meal_logs: Vec<Value> = meal_rows.iter().map(|r| json!({
        "id": r.get::<i32,_>("id").to_string(),
        "type": r.get::<String,_>("type"),
        "name": r.get::<String,_>("name"),
        "calories": r.get::<i32,_>("calories"),
        "carbsG": r.get::<i32,_>("carbs_g"),
        "sugarG": r.get::<i32,_>("sugar_g"),
        "proteinG": r.get::<i32,_>("protein_g"),
        "fatG": r.get::<i32,_>("fat_g"),
        "fiberG": r.get::<i32,_>("fiber_g"),
        "sodiumMg": r.get::<i32,_>("sodium_mg"),
        "healthScore": r.get::<i32,_>("health_score"),
        "glycemicLevel": r.get::<String,_>("glycemic_level"),
        "aiTip": r.get::<String,_>("ai_tip"),
        "loggedAt": r.get::<String,_>("logged_at"),
    })).collect();

    let ev_rows = sqlx::query("SELECT id, title, COALESCE(notes,'') notes, event_date, start_time, end_time, COALESCE(location,'') location, COALESCE(color_hex,'#97B2FF') color_hex, COALESCE(category,'kegiatan') category, COALESCE(repeat_days,'') repeat_days, completed, COALESCE(completed_dates_json,'[]') completed_dates_json FROM user_events WHERE user_id=? ORDER BY event_date ASC, start_time ASC")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let events: Vec<Value> = ev_rows.iter().map(|r| {
        let cd_raw: String = r.get("completed_dates_json");
        let cd: Value = serde_json::from_str(&cd_raw).unwrap_or_else(|_| json!([]));
        json!({
            "id": r.get::<i32,_>("id").to_string(),
            "title": r.get::<String,_>("title"),
            "notes": r.get::<String,_>("notes"),
            "eventDate": r.get::<String,_>("event_date"),
            "startTime": r.get::<String,_>("start_time"),
            "endTime": r.get::<String,_>("end_time"),
            "location": r.get::<String,_>("location"),
            "colorHex": r.get::<String,_>("color_hex"),
            "category": r.get::<String,_>("category"),
            "repeatDays": r.get::<String,_>("repeat_days"),
            "completed": r.get::<i8,_>("completed") != 0,
            "completedDates": cd,
        })
    }).collect();

    let (friends, friend_requests) = social_routes::fetch_friends_and_requests(&st.pool, u.id).await;
    let threads = social_routes::fetch_threads_for_user(&st.pool, u.id).await;

    let note_rows = sqlx::query("SELECT id, title, COALESCE(detail,'') detail, COALESCE(time_label,'') time_label, COALESCE(category,'harian') category, done, important, CAST(created_at AS CHAR) created_at FROM user_notes WHERE user_id=? ORDER BY id DESC")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let notes: Vec<Value> = note_rows.iter().map(|r| json!({
        "id": r.get::<i32,_>("id").to_string(), "title": r.get::<String,_>("title"),
        "detail": r.get::<String,_>("detail"), "timeLabel": r.get::<String,_>("time_label"),
        "category": r.get::<String,_>("category"), "done": r.get::<i8,_>("done") != 0,
        "important": r.get::<i8,_>("important") != 0, "createdAt": r.get::<String,_>("created_at")
    })).collect();

    let slot_rows = sqlx::query("SELECT id, type, time_label, COALESCE(menu_hint,'') menu_hint, enabled FROM user_meal_slots WHERE user_id=? ORDER BY id ASC")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let meal_schedule: Vec<Value> = slot_rows.iter().map(|r| json!({
        "id": r.get::<i32,_>("id").to_string(), "type": r.get::<String,_>("type"),
        "timeLabel": r.get::<String,_>("time_label"), "menuHint": r.get::<String,_>("menu_hint"),
        "enabled": r.get::<i8,_>("enabled") != 0
    })).collect();

    let run_rows = sqlx::query("SELECT id, title, day_label, time_label, CAST(target_km AS DOUBLE) target_km, target_minutes, COALESCE(location,'Taman Kota') location, completed, actual_seconds, COALESCE(friend_ids_json,'[]') fids FROM user_runs WHERE user_id=? ORDER BY id DESC")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let runs: Vec<Value> = run_rows.iter().map(|r| json!({
        "id": r.get::<i32,_>("id").to_string(), "title": r.get::<String,_>("title"),
        "dayLabel": r.get::<String,_>("day_label"), "timeLabel": r.get::<String,_>("time_label"),
        "targetKm": r.get::<f64,_>("target_km"), "targetMinutes": r.get::<i32,_>("target_minutes"),
        "location": r.get::<String,_>("location"), "completed": r.get::<i8,_>("completed") != 0,
        "actualSeconds": r.get::<i32,_>("actual_seconds"),
        "friendIds": serde_json::from_str::<Value>(&r.get::<String,_>("fids")).unwrap_or(json!([]))
    })).collect();

    let hb_rows = sqlx::query("SELECT id, title, COALESCE(icon_key,'star') icon_key, COALESCE(color_hex,'#7BE2BA') color_hex, streak, COALESCE(last_done_date,'') ld FROM user_habits WHERE user_id=? ORDER BY id ASC")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let habits: Vec<Value> = hb_rows.iter().map(|r| {
        let ld: String = r.get("ld");
        json!({
            "id": r.get::<i32,_>("id").to_string(), "title": r.get::<String,_>("title"),
            "iconKey": r.get::<String,_>("icon_key"), "colorHex": r.get::<String,_>("color_hex"),
            "streak": r.get::<i32,_>("streak"), "doneToday": ld == today
        })
    }).collect();

    let lr_rows = sqlx::query("SELECT lang, level, xp, COALESCE(completed_nodes_json,'[]') nodes FROM user_learning WHERE user_id=?")
        .bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let mut learning = serde_json::Map::new();
    for r in lr_rows {
        let lang: String = r.get("lang");
        learning.insert(lang.clone(), json!({
            "lang": lang, "level": r.get::<i32,_>("level"), "xp": r.get::<i32,_>("xp"),
            "completedNodes": serde_json::from_str::<Value>(&r.get::<String,_>("nodes")).unwrap_or(json!([]))
        }));
    }

    (StatusCode::OK, Json(json!({
        "ok": true,
        "engine": "rust-axum",
        "user": u.to_json(),
        "mealLogs": meal_logs,
        "events": events,
        "waterGlasses": water,
        "focusMinutesToday": focus_min,
        "notes": notes,
        "mealSchedule": meal_schedule,
        "runs": runs,
        "habits": habits,
        "friends": friends,
        "friendRequests": friend_requests,
        "threads": threads,
        "botMessages": [],
        "learning": Value::Object(learning)
    })))
}

// ---------------- MEALS, WATER, HABITS, FOCUS ----------------

async fn meals_analyze(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    if let Err(e) = authenticate(&st, &headers).await {
        return e;
    }
    let text = b["text"].as_str().unwrap_or("").trim();
    if text.is_empty() {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Tulis dulu makanan yang kamu makan.");
    }
    (StatusCode::OK, Json(ai::analyze_meal_nutrition(&st.cfg, text).await))
}

async fn meals_log(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let tp = b["type"].as_str().filter(|t| matches!(*t, "sarapan" | "siang" | "camilan" | "malam")).unwrap_or("siang");
    let name = b["name"].as_str().unwrap_or(tp).trim();
    let res = sqlx::query("INSERT INTO user_meal_logs (user_id, type, name, calories, carbs_g, sugar_g, protein_g, fat_g, fiber_g, sodium_mg, health_score, glycemic_level, ai_tip) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)")
        .bind(u.id).bind(tp).bind(name)
        .bind(b["calories"].as_i64().unwrap_or(450).clamp(10, 5000) as i32)
        .bind(b["carbsG"].as_i64().unwrap_or(0).clamp(0, 800) as i32)
        .bind(b["sugarG"].as_i64().unwrap_or(0).clamp(0, 300) as i32)
        .bind(b["proteinG"].as_i64().unwrap_or(0).clamp(0, 400) as i32)
        .bind(b["fatG"].as_i64().unwrap_or(0).clamp(0, 400) as i32)
        .bind(b["fiberG"].as_i64().unwrap_or(0).clamp(0, 150) as i32)
        .bind(b["sodiumMg"].as_i64().unwrap_or(0).clamp(0, 6000) as i32)
        .bind(b["healthScore"].as_i64().unwrap_or(7).clamp(1, 10) as i32)
        .bind(b["glycemicLevel"].as_str().unwrap_or("sedang"))
        .bind(b["aiTip"].as_str().unwrap_or(""))
        .execute(&st.pool).await;
    let id = res.map(|r| r.last_insert_id()).unwrap_or(0);
    let _ = sqlx::query("UPDATE users SET xp = xp + 15 WHERE id = ?").bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "id": id.to_string() })))
}

async fn water_set(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let g = b["glasses"].as_i64().unwrap_or(0).clamp(0, 20) as i32;
    let _ = sqlx::query("INSERT INTO user_water (user_id, day_key, glasses) VALUES (?,?,?) ON DUPLICATE KEY UPDATE glasses=?")
        .bind(u.id).bind(today_key()).bind(g).bind(g).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "glasses": g })))
}

async fn focus_log(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let mins = b["minutes"].as_i64().unwrap_or(25).clamp(1, 180) as i32;
    let label = b["label"].as_str().unwrap_or("Fokus");
    let _ = sqlx::query("INSERT INTO user_focus_logs (user_id, label, minutes, day_key) VALUES (?,?,?,?)")
        .bind(u.id).bind(label).bind(mins).bind(today_key()).execute(&st.pool).await;
    let gain = mins.clamp(10, 60);
    let _ = sqlx::query("UPDATE users SET xp = xp + ? WHERE id = ?").bind(gain).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "xpGain": gain })))
}

async fn bot_send(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let text = b["text"].as_str().unwrap_or("").trim();
    if text.is_empty() {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Pesan kosong.");
    }
    let (res, used_ai) = ai::assistant_reply(&st.cfg, &u.coach_id, text, "Aktif di Balay Rust API", false).await;
    let reply = res["reply"].as_str().unwrap_or("Siap!").to_string();
    (StatusCode::OK, Json(json!({
        "ok": true,
        "usedAi": used_ai,
        "botMessage": {
            "id": Utc::now().timestamp_millis(),
            "senderId": "bot",
            "senderName": u.coach_id.to_uppercase(),
            "isBot": true,
            "text": reply,
            "sentAt": Utc::now().to_rfc3339()
        }
    })))
}

async fn learning_tutor(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    if let Err(e) = authenticate(&st, &headers).await {
        return e;
    }
    let lang = b["lang"].as_str().unwrap_or("en");
    let level = b["level"].as_i64().unwrap_or(1).clamp(1, 50) as i32;
    let prompt = b["prompt"].as_str().unwrap_or("");
    let mode = b["mode"].as_str().unwrap_or("chat");
    (StatusCode::OK, Json(ai::language_tutor(&st.cfg, lang, level, prompt, mode).await))
}

// ---------------- CALLS (WITH INSTANT WEBSOCKET PUSH!) ----------------

async fn calls_start(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let callee_id = b["calleeId"].as_i64().unwrap_or(0);
    if callee_id <= 0 || callee_id == u.id {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Penerima telepon tidak valid.");
    }
    let _ = sqlx::query("UPDATE calls SET status='ended' WHERE caller_id=? AND status IN ('ringing','accepted')")
        .bind(u.id).execute(&st.pool).await;
    let res = sqlx::query("INSERT INTO calls (thread_id, caller_id, callee_id, kind, status) VALUES (?, ?, ?, 'audio', 'ringing')")
        .bind(b["threadId"].as_i64()).bind(u.id).bind(callee_id).execute(&st.pool).await;
    let cid = res.map(|r| r.last_insert_id() as i64).unwrap_or(0);
    let payload = json!({
        "id": cid, "callerId": u.id, "callerName": u.display_name, "callerUsername": u.username,
        "callerColor": u.avatar_color, "status": "ringing"
    });
    st.ws_hub.push(callee_id, "incoming_call", payload.clone());
    (StatusCode::OK, Json(json!({ "ok": true, "call": payload })))
}

async fn calls_end(State(st): State<AppState>, headers: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let cid = b["callId"].as_i64().unwrap_or(0);
    if let Ok(Some(row)) = sqlx::query("SELECT caller_id, callee_id FROM calls WHERE id=? LIMIT 1")
        .bind(cid).fetch_optional(&st.pool).await
    {
        let caller = row.get::<i32, _>("caller_id") as i64;
        let callee = row.get::<i32, _>("callee_id") as i64;
        if caller == u.id || callee == u.id {
            let _ = sqlx::query("UPDATE calls SET status='ended' WHERE id=?").bind(cid).execute(&st.pool).await;
            let other = if caller == u.id { callee } else { caller };
            st.ws_hub.push(other, "call_ended", json!({ "callId": cid, "status": "ended" }));
        }
    }
    (StatusCode::OK, Json(json!({ "ok": true, "status": "ended" })))
}

async fn calls_poll(State(st): State<AppState>, headers: HeaderMap, Query(q): Query<HashMap<String, String>>) -> impl IntoResponse {
    let u = match authenticate(&st, &headers).await {
        Ok(u) => u,
        Err(e) => return e,
    };
    let cid: i64 = q.get("callId").and_then(|s| s.parse().ok()).unwrap_or(0);
    let after: i64 = q.get("afterId").and_then(|s| s.parse().ok()).unwrap_or(0);
    let Some(call) = sqlx::query("SELECT status FROM calls WHERE id=? AND (caller_id=? OR callee_id=?) LIMIT 1")
        .bind(cid).bind(u.id).bind(u.id).fetch_optional(&st.pool).await.ok().flatten()
    else {
        return err_json(StatusCode::NOT_FOUND, "Panggilan tidak ditemukan.");
    };
    let status: String = call.get("status");
    let sig_rows = sqlx::query("SELECT id, sender_id, signal_type, payload_json FROM call_signals WHERE call_id=? AND id>? AND sender_id!=? ORDER BY id ASC LIMIT 80")
        .bind(cid).bind(after).bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let signals: Vec<Value> = sig_rows.iter().map(|s| json!({
        "id": s.get::<i32,_>("id"),
        "senderId": s.get::<i32,_>("sender_id"),
        "type": s.get::<String,_>("signal_type"),
        "payload": serde_json::from_str::<Value>(&s.get::<String,_>("payload_json")).unwrap_or(json!({}))
    })).collect();
    (StatusCode::OK, Json(json!({ "ok": true, "status": status, "signals": signals })))
}

// ---------------- SAFE 10 MB UPLOADS ----------------

async fn upload_file(State(st): State<AppState>, headers: HeaderMap, mut mp: Multipart) -> impl IntoResponse {
    if let Err(e) = authenticate(&st, &headers).await {
        return e;
    }
    const MAX_BYTES: usize = 10 * 1024 * 1024;
    let img_exts = ["jpg", "jpeg", "png", "webp", "gif"];
    let doc_exts = ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "csv", "zip", "mp3", "m4a", "mp4"];

    while let Ok(Some(field)) = mp.next_field().await {
        if field.name() != Some("file") {
            continue;
        }
        let orig = field.file_name().unwrap_or("file").to_string();
        let ext = orig.rsplit('.').next().unwrap_or("").to_lowercase();
        let is_img = img_exts.contains(&ext.as_str());
        if !is_img && !doc_exts.contains(&ext.as_str()) {
            return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Format file tidak didukung.");
        }
        let mime = field.content_type().unwrap_or("application/octet-stream").to_string();
        let Ok(bytes) = field.bytes().await else {
            return err_json(StatusCode::BAD_REQUEST, "Gagal membaca data file.");
        };
        if bytes.is_empty() || bytes.len() > MAX_BYTES {
            return err_json(StatusCode::PAYLOAD_TOO_LARGE, "Ukuran file maksimal 10 MB.");
        }
        let _ = fs::create_dir_all(&st.cfg.uploads_dir).await;
        let mut rnd = [0u8; 12];
        rand::RngCore::fill_bytes(&mut rand::thread_rng(), &mut rnd);
        let safe_name = format!("{}.{}", hex::encode(rnd), ext);
        let dest = PathBuf::from(&st.cfg.uploads_dir).join(&safe_name);
        if fs::write(&dest, &bytes).await.is_err() {
            return err_json(StatusCode::INTERNAL_SERVER_ERROR, "Gagal menyimpan file.");
        }
        return (StatusCode::OK, Json(json!({
            "ok": true,
            "attachment": {
                "url": format!("{}/uploads/{}", st.cfg.public_base_url, safe_name),
                "name": orig,
                "mime": mime,
                "sizeBytes": bytes.len(),
                "kind": if is_img { "image" } else { "file" },
                "ext": ext
            }
        })));
    }
    err_json(StatusCode::UNPROCESSABLE_ENTITY, "Field 'file' tidak ditemukan.")
}

// ---------------- MAIN ----------------

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(tracing_subscriber::EnvFilter::from_default_env().add_directive("info".parse().unwrap()))
        .init();

    let cfg = AppConfig::from_env().expect("Konfigurasi .env tidak lengkap");
    let pool = MySqlPoolOptions::new()
        .max_connections(16)
        .connect(&cfg.database_url)
        .await
        .expect("Gagal koneksi MySQL");

    db::ensure_schema(&pool).await.expect("Gagal migrasi schema MySQL");

    let uploads_dir = cfg.uploads_dir.clone();
    let downloads_dir = cfg.downloads_dir.clone();
    let bind_addr = cfg.bind_addr.clone();

    let state = AppState {
        pool,
        cfg: Arc::new(cfg),
        ws_hub: WsHub::new(),
    };

    let app = Router::new()
        .route("/api/health", get(health))
        .route("/api/app/version", get(app_version))
        .route("/api/ws", get(ws_handler))
        .route("/api/auth/register", post(auth_register))
        .route("/api/auth/login", post(auth_login))
        .route("/api/auth/logout", post(auth_logout))
        .route("/api/me", get(get_me).put(update_me).post(update_me))
        .route("/api/state", get(get_state))
        .route("/api/meals/analyze", post(meals_analyze))
        .route("/api/meals/log", post(meals_log))
        .route("/api/water/set", post(water_set))
        .route("/api/focus/log", post(focus_log))
        .route("/api/bot/send", post(bot_send))
        .route("/api/learning/tutor", post(learning_tutor))
        .route("/api/calls/start", post(calls_start))
        .route("/api/calls/answer", post(social_routes::calls_answer))
        .route("/api/calls/reject", post(social_routes::calls_reject))
        .route("/api/calls/end", post(calls_end))
        .route("/api/calls/signal", post(social_routes::calls_signal))
        .route("/api/calls/poll", get(calls_poll))
        .route("/api/notifications/poll", get(social_routes::notifications_poll))
        .route("/api/notes/add", post(social_routes::notes_add))
        .route("/api/notes/update", post(social_routes::notes_update))
        .route("/api/notes/toggle", post(social_routes::notes_toggle))
        .route("/api/notes/delete", post(social_routes::notes_delete))
        .route("/api/events/add", post(social_routes::events_add))
        .route("/api/events/update", post(social_routes::events_update))
        .route("/api/events/toggle", post(social_routes::events_toggle))
        .route("/api/events/delete", post(social_routes::events_delete))
        .route("/api/meals/delete", post(social_routes::meals_delete))
        .route("/api/meals/slot", post(social_routes::meals_slot))
        .route("/api/habits/add", post(social_routes::habits_add))
        .route("/api/habits/toggle", post(social_routes::habits_toggle))
        .route("/api/habits/delete", post(social_routes::habits_delete))
        .route("/api/runs/add", post(social_routes::runs_add))
        .route("/api/runs/complete", post(social_routes::runs_complete))
        .route("/api/runs/toggle", post(social_routes::runs_toggle))
        .route("/api/runs/delete", post(social_routes::runs_delete))
        .route("/api/learning/progress", post(social_routes::learning_progress))
        .route("/api/users/search", get(social_routes::users_search))
        .route("/api/friends/request", post(social_routes::friends_request))
        .route("/api/friends/respond", post(social_routes::friends_respond))
        .route("/api/threads", get(social_routes::threads_list))
        .route("/api/threads/group", post(social_routes::threads_group))
        .route("/api/threads/toggle-bot", post(social_routes::threads_toggle_bot))
        .route("/api/threads/messages", get(social_routes::threads_messages))
        .route("/api/messages/send", post(social_routes::messages_send))
        .route("/api/messages/react", post(social_routes::messages_react))
        .route("/api/messages/rsvp", post(social_routes::messages_rsvp))
        .route("/api/uploads", post(upload_file))
        .nest_service("/uploads", ServeDir::new(uploads_dir))
        .nest_service("/downloads", ServeDir::new(downloads_dir))
        .layer(DefaultBodyLimit::max(10 * 1024 * 1024 + 65_536))
        .layer(CorsLayer::permissive())
        .with_state(state);

    let addr: SocketAddr = bind_addr.parse().expect("BIND_ADDR tidak valid");
    info!("Balay Rust API v12.0.0 listening on http://{addr}");
    let listener = tokio::net::TcpListener::bind(addr).await.unwrap();
    axum::serve(listener, app).await.unwrap();
}
