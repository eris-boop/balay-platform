use axum::{
    extract::{Query, State},
    http::{HeaderMap, StatusCode},
    response::IntoResponse,
    Json,
};
use serde_json::{json, Value};
use sqlx::{MySqlPool, Row};
use std::collections::HashMap;

use crate::{ai, authenticate, err_json, today_key, AppState};

fn parse_id(v: &Value, key: &str) -> i64 {
    v[key]
        .as_str()
        .and_then(|s| s.parse::<i64>().ok())
        .or_else(|| v[key].as_i64())
        .unwrap_or(0)
}

pub async fn fetch_friends_and_requests(pool: &MySqlPool, uid: i64) -> (Vec<Value>, Vec<Value>) {
    let f_rows = sqlx::query(
        "SELECT u.id, u.username, u.display_name, COALESCE(u.phone,'') phone, COALESCE(u.status_text,'Aktif di Balay!') status_text, COALESCE(u.avatar_color,'#98DCF5') color \
         FROM friendships f JOIN users u ON u.id = IF(f.user_id=?, f.friend_id, f.user_id) \
         WHERE (f.user_id=? OR f.friend_id=?) AND f.status='accepted' ORDER BY u.display_name ASC",
    )
    .bind(uid).bind(uid).bind(uid).fetch_all(pool).await.unwrap_or_default();
    let friends = f_rows.iter().map(|u| json!({
        "id": u.get::<i32,_>("id"),
        "username": u.get::<String,_>("username"),
        "displayName": u.get::<String,_>("display_name"),
        "phone": u.get::<String,_>("phone"),
        "statusText": u.get::<String,_>("status_text"),
        "avatarColor": u.get::<String,_>("color"),
        "online": true
    })).collect();

    let r_rows = sqlx::query(
        "SELECT f.id req_id, u.id, u.username, u.display_name, COALESCE(u.avatar_color,'#98DCF5') color, COALESCE(u.status_text,'') status_text \
         FROM friendships f JOIN users u ON u.id=f.user_id WHERE f.friend_id=? AND f.status='pending' ORDER BY f.id DESC",
    )
    .bind(uid).fetch_all(pool).await.unwrap_or_default();
    let reqs = r_rows.iter().map(|r| json!({
        "requestId": r.get::<i32,_>("req_id"),
        "userId": r.get::<i32,_>("id"),
        "username": r.get::<String,_>("username"),
        "displayName": r.get::<String,_>("display_name"),
        "avatarColor": r.get::<String,_>("color"),
        "statusText": r.get::<String,_>("status_text")
    })).collect();
    (friends, reqs)
}

pub async fn fetch_threads_for_user(pool: &MySqlPool, uid: i64) -> Vec<Value> {
    let t_rows = sqlx::query(
        "SELECT t.id, t.kind, t.title, COALESCE(t.accent_color,'#6C5CE7') color, t.has_bot, COALESCE(tm.last_read_msg_id,0) last_read \
         FROM threads t JOIN thread_members tm ON tm.thread_id=t.id WHERE tm.user_id=? ORDER BY t.id DESC",
    )
    .bind(uid).fetch_all(pool).await.unwrap_or_default();

    let mut out = Vec::with_capacity(t_rows.len());
    for t in t_rows {
        let tid = t.get::<i32, _>("id") as i64;
        let kind: String = t.get("kind");
        let last_read: i32 = t.get("last_read");

        let m_rows = sqlx::query(
            "SELECT u.id, u.username, u.display_name, COALESCE(u.avatar_color,'#98DCF5') color, COALESCE(u.phone,'') phone, COALESCE(u.status_text,'') status_text \
             FROM thread_members tm JOIN users u ON u.id=tm.user_id WHERE tm.thread_id=?",
        )
        .bind(tid).fetch_all(pool).await.unwrap_or_default();

        let mut other_name: Option<String> = None;
        let mut other_user: Option<String> = None;
        let mut other_color: Option<String> = None;
        let members: Vec<Value> = m_rows.iter().map(|m| {
            let mid = m.get::<i32,_>("id") as i64;
            let dn: String = m.get("display_name");
            let un: String = m.get("username");
            let cl: String = m.get("color");
            if mid != uid {
                other_name = Some(dn.clone());
                other_user = Some(un.clone());
                other_color = Some(cl.clone());
            }
            json!({
                "id": mid, "username": un, "displayName": dn,
                "avatarColor": cl, "phone": m.get::<String,_>("phone"),
                "statusText": m.get::<String,_>("status_text"), "online": true
            })
        }).collect();

        let last_msg = sqlx::query(
            "SELECT id, sender_id, sender_name, is_bot, text, reply_preview, card_json, reaction, CAST(created_at AS CHAR) created_at \
             FROM messages WHERE thread_id=? ORDER BY id DESC LIMIT 1",
        ).bind(tid).fetch_optional(pool).await.ok().flatten().map(|m| format_msg(&m, uid));

        let unread: i64 = sqlx::query_scalar(
            "SELECT COUNT(*) FROM messages WHERE thread_id=? AND id>? AND (sender_id IS NULL OR sender_id!=?)",
        ).bind(tid).bind(last_read).bind(uid).fetch_one(pool).await.unwrap_or(0);

        let title = if kind == "direct" { other_name.unwrap_or_else(|| t.get("title")) } else { t.get("title") };
        let subtitle = if kind == "direct" {
            format!("Online • @{}", other_user.unwrap_or_default())
        } else {
            "Grup Balay".to_string()
        };
        let accent = if kind == "direct" { other_color.unwrap_or_else(|| t.get("color")) } else { t.get("color") };

        out.push(json!({
            "id": tid, "kind": kind, "title": title, "subtitle": subtitle,
            "accentColor": accent, "hasBot": t.get::<i8,_>("has_bot") != 0,
            "unreadCount": unread, "members": members, "lastMessage": last_msg
        }));
    }
    out
}

fn format_msg(m: &sqlx::mysql::MySqlRow, my_uid: i64) -> Value {
    let is_bot = m.try_get::<i8, _>("is_bot").unwrap_or(0) != 0;
    let sid_opt: Option<i32> = m.try_get("sender_id").ok().flatten();
    let sender_id = if is_bot {
        "bot".to_string()
    } else if sid_opt.map(|x| x as i64) == Some(my_uid) {
        "me".to_string()
    } else {
        sid_opt.unwrap_or(0).to_string()
    };
    let card_raw: Option<String> = m.try_get("card_json").ok().flatten();
    let card = card_raw.and_then(|s| serde_json::from_str::<Value>(&s).ok());
    json!({
        "id": m.get::<i32,_>("id"),
        "senderId": sender_id,
        "senderName": m.get::<String,_>("sender_name"),
        "isBot": is_bot,
        "text": m.get::<String,_>("text"),
        "replyPreview": m.try_get::<Option<String>,_>("reply_preview").ok().flatten(),
        "card": card,
        "reaction": m.try_get::<Option<String>,_>("reaction").ok().flatten(),
        "sentAt": m.try_get::<String,_>("created_at").unwrap_or_default()
    })
}

async fn ensure_direct_thread(pool: &MySqlPool, u1: i64, u2: i64) -> i64 {
    if let Ok(Some(id)) = sqlx::query_scalar::<_, i32>(
        "SELECT t.id FROM threads t JOIN thread_members m1 ON m1.thread_id=t.id AND m1.user_id=? \
         JOIN thread_members m2 ON m2.thread_id=t.id AND m2.user_id=? WHERE t.kind='direct' LIMIT 1",
    ).bind(u1).bind(u2).fetch_optional(pool).await {
        return id as i64;
    }
    let res = sqlx::query("INSERT INTO threads (kind, title, accent_color, has_bot, created_by) VALUES ('direct','DM','#6C5CE7',1,?)")
        .bind(u1).execute(pool).await;
    let tid = res.map(|r| r.last_insert_id() as i64).unwrap_or(0);
    let _ = sqlx::query("INSERT IGNORE INTO thread_members (thread_id, user_id) VALUES (?,?),(?,?)")
        .bind(tid).bind(u1).bind(tid).bind(u2).execute(pool).await;
    let _ = sqlx::query("INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text) VALUES (?,NULL,'BALAY',1,'Kalian sekarang sudah berteman! Coba sapa atau tag @balay!')")
        .bind(tid).execute(pool).await;
    tid
}

// ---------------- NOTES ----------------
pub async fn notes_add(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let title = b["title"].as_str().unwrap_or("").trim();
    if title.is_empty() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Judul wajib diisi."); }
    let res = sqlx::query("INSERT INTO user_notes (user_id, title, detail, time_label, category, done, important) VALUES (?,?,?,?,?,0,?)")
        .bind(u.id).bind(title).bind(b["detail"].as_str().unwrap_or(""))
        .bind(b["timeLabel"].as_str().unwrap_or("")).bind(b["category"].as_str().unwrap_or("harian"))
        .bind(if b["important"].as_bool().unwrap_or(false) { 1i8 } else { 0i8 })
        .execute(&st.pool).await;
    let id = res.map(|r| r.last_insert_id()).unwrap_or(0);
    let _ = sqlx::query("UPDATE users SET xp = xp + 10 WHERE id=?").bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "id": id.to_string() })))
}

pub async fn notes_update(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let nid = parse_id(&b, "id");
    let title = b["title"].as_str().unwrap_or("").trim();
    if title.is_empty() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Judul wajib diisi."); }
    let _ = sqlx::query("UPDATE user_notes SET title=?, detail=?, time_label=?, category=?, important=? WHERE id=? AND user_id=?")
        .bind(title).bind(b["detail"].as_str().unwrap_or(""))
        .bind(b["timeLabel"].as_str().unwrap_or("")).bind(b["category"].as_str().unwrap_or("harian"))
        .bind(if b["important"].as_bool().unwrap_or(false) { 1i8 } else { 0i8 })
        .bind(nid).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn notes_toggle(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("UPDATE user_notes SET done = IF(done=1,0,1) WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn notes_delete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("DELETE FROM user_notes WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

// ---------------- CALENDAR EVENTS ----------------
pub async fn events_add(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let title = b["title"].as_str().unwrap_or("").trim();
    if title.is_empty() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Judul wajib diisi."); }
    let repeat: String = b["repeatDays"].as_str().unwrap_or("").chars().filter(|c| c.is_ascii_digit() || *c == ',').collect();
    let res = sqlx::query("INSERT INTO user_events (user_id, title, notes, event_date, start_time, end_time, location, color_hex, category, repeat_days, completed) VALUES (?,?,?,?,?,?,?,?,?,?,0)")
        .bind(u.id).bind(title).bind(b["notes"].as_str().unwrap_or(""))
        .bind(b["eventDate"].as_str().unwrap_or(&today_key()))
        .bind(b["startTime"].as_str().unwrap_or("09:00")).bind(b["endTime"].as_str().unwrap_or("10:00"))
        .bind(b["location"].as_str().unwrap_or("")).bind(b["colorHex"].as_str().unwrap_or("#97B2FF"))
        .bind(b["category"].as_str().unwrap_or("kegiatan")).bind(&repeat).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "id": res.map(|r| r.last_insert_id()).unwrap_or(0).to_string() })))
}

pub async fn events_update(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let repeat: String = b["repeatDays"].as_str().unwrap_or("").chars().filter(|c| c.is_ascii_digit() || *c == ',').collect();
    let _ = sqlx::query("UPDATE user_events SET title=?, notes=?, event_date=?, start_time=?, end_time=?, location=?, color_hex=?, category=?, repeat_days=? WHERE id=? AND user_id=?")
        .bind(b["title"].as_str().unwrap_or("")).bind(b["notes"].as_str().unwrap_or(""))
        .bind(b["eventDate"].as_str().unwrap_or(&today_key()))
        .bind(b["startTime"].as_str().unwrap_or("09:00")).bind(b["endTime"].as_str().unwrap_or("10:00"))
        .bind(b["location"].as_str().unwrap_or("")).bind(b["colorHex"].as_str().unwrap_or("#97B2FF"))
        .bind(b["category"].as_str().unwrap_or("kegiatan")).bind(&repeat)
        .bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn events_toggle(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let eid = parse_id(&b, "id");
    if let Some(d) = b["date"].as_str().filter(|s| !s.is_empty()) {
        if let Ok(Some(row)) = sqlx::query("SELECT COALESCE(completed_dates_json,'[]') cd FROM user_events WHERE id=? AND user_id=?")
            .bind(eid).bind(u.id).fetch_optional(&st.pool).await
        {
            let mut list: Vec<String> = serde_json::from_str(&row.get::<String, _>("cd")).unwrap_or_default();
            if list.contains(&d.to_string()) { list.retain(|x| x != d); } else { list.push(d.to_string()); }
            let js = serde_json::to_string(&list).unwrap_or_else(|_| "[]".to_string());
            let _ = sqlx::query("UPDATE user_events SET completed_dates_json=? WHERE id=? AND user_id=?").bind(js).bind(eid).bind(u.id).execute(&st.pool).await;
            return (StatusCode::OK, Json(json!({ "ok": true, "completedDates": list })));
        }
    }
    let _ = sqlx::query("UPDATE user_events SET completed = IF(completed=1,0,1) WHERE id=? AND user_id=?").bind(eid).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn events_delete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("DELETE FROM user_events WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

// ---------------- MEALS, HABITS, RUNS, LEARNING ----------------
pub async fn meals_delete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("DELETE FROM user_meal_logs WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn meals_slot(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("UPDATE user_meal_slots SET time_label=?, menu_hint=? WHERE id=? AND user_id=?")
        .bind(b["timeLabel"].as_str().unwrap_or("07:30")).bind(b["menuHint"].as_str().unwrap_or(""))
        .bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn habits_add(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let title = b["title"].as_str().unwrap_or("").trim();
    if title.is_empty() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Nama kebiasaan wajib diisi."); }
    let res = sqlx::query("INSERT INTO user_habits (user_id, title, icon_key, color_hex) VALUES (?,?,?,?)")
        .bind(u.id).bind(title).bind(b["iconKey"].as_str().unwrap_or("star")).bind(b["colorHex"].as_str().unwrap_or("#7BE2BA"))
        .execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "id": res.map(|r| r.last_insert_id()).unwrap_or(0).to_string() })))
}

pub async fn habits_toggle(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let hid = parse_id(&b, "id");
    let Some(row) = sqlx::query("SELECT streak, COALESCE(last_done_date,'') ld FROM user_habits WHERE id=? AND user_id=?")
        .bind(hid).bind(u.id).fetch_optional(&st.pool).await.ok().flatten()
    else { return err_json(StatusCode::NOT_FOUND, "Kebiasaan tidak ditemukan."); };
    let today = today_key();
    let streak: i32 = row.get("streak");
    let ld: String = row.get("ld");
    if ld == today {
        let next = (streak - 1).max(0);
        let _ = sqlx::query("UPDATE user_habits SET streak=?, last_done_date='' WHERE id=? AND user_id=?").bind(next).bind(hid).bind(u.id).execute(&st.pool).await;
        (StatusCode::OK, Json(json!({ "ok": true, "doneToday": false, "streak": next })))
    } else {
        let next = streak + 1;
        let _ = sqlx::query("UPDATE user_habits SET streak=?, last_done_date=? WHERE id=? AND user_id=?").bind(next).bind(&today).bind(hid).bind(u.id).execute(&st.pool).await;
        let _ = sqlx::query("UPDATE users SET xp = xp + 12 WHERE id=?").bind(u.id).execute(&st.pool).await;
        (StatusCode::OK, Json(json!({ "ok": true, "doneToday": true, "streak": next })))
    }
}

pub async fn habits_delete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("DELETE FROM user_habits WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn runs_add(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let res = sqlx::query("INSERT INTO user_runs (user_id, title, day_label, time_label, target_km, target_minutes, location, friend_ids_json) VALUES (?,?,?,?,?,?,?,?)")
        .bind(u.id).bind(b["title"].as_str().unwrap_or("Sesi Lari"))
        .bind(b["dayLabel"].as_str().unwrap_or("Hari ini")).bind(b["timeLabel"].as_str().unwrap_or("17:00"))
        .bind(b["targetKm"].as_f64().unwrap_or(3.5)).bind(b["targetMinutes"].as_i64().unwrap_or(25) as i32)
        .bind(b["location"].as_str().unwrap_or("Taman Kota"))
        .bind(serde_json::to_string(&b["friendIds"]).unwrap_or_else(|_| "[]".to_string()))
        .execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "id": res.map(|r| r.last_insert_id()).unwrap_or(0).to_string() })))
}

pub async fn runs_complete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("UPDATE user_runs SET completed=1, actual_seconds=? WHERE id=? AND user_id=?")
        .bind(b["actualSeconds"].as_i64().unwrap_or(1500) as i32).bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    let _ = sqlx::query("UPDATE users SET xp = xp + 35 WHERE id=?").bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn runs_toggle(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("UPDATE user_runs SET completed=IF(completed=1,0,1) WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn runs_delete(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("DELETE FROM user_runs WHERE id=? AND user_id=?").bind(parse_id(&b, "id")).bind(u.id).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn learning_progress(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let lang = b["lang"].as_str().unwrap_or("en");
    if !matches!(lang, "en" | "de" | "ja" | "zh") {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Bahasa tidak didukung.");
    }
    let level = b["level"].as_i64().unwrap_or(1).clamp(1, 50) as i32;
    let xp_val = b["xp"].as_i64().unwrap_or(0).max(0) as i32;
    let gain = b["xpGain"].as_i64().unwrap_or(0).clamp(0, 100) as i32;
    let nodes = serde_json::to_string(&b["completedNodes"]).unwrap_or_else(|_| "[]".to_string());
    let _ = sqlx::query(
        "INSERT INTO user_learning (user_id, lang, level, xp, completed_nodes_json) VALUES (?,?,?,?,?) \
         ON DUPLICATE KEY UPDATE level=VALUES(level), xp=VALUES(xp), completed_nodes_json=VALUES(completed_nodes_json)",
    ).bind(u.id).bind(lang).bind(level).bind(xp_val).bind(&nodes).execute(&st.pool).await;
    if gain > 0 {
        let _ = sqlx::query("UPDATE users SET xp = xp + ? WHERE id=?").bind(gain).bind(u.id).execute(&st.pool).await;
    }
    (StatusCode::OK, Json(json!({ "ok": true })))
}

// ---------------- FRIENDS, THREADS & MESSAGES ----------------
pub async fn users_search(State(st): State<AppState>, h: HeaderMap, Query(q): Query<HashMap<String, String>>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let term = q.get("q").map(|s| s.trim().trim_start_matches('@').to_lowercase()).unwrap_or_default();
    if term.len() < 2 {
        return (StatusCode::OK, Json(json!({ "ok": true, "users": [], "hint": "Ketik minimal 2 huruf @username temanmu." })));
    }
    let like = format!("%{term}%");
    let rows = sqlx::query("SELECT id, username, display_name, COALESCE(status_text,'') status_text, COALESCE(avatar_color,'#98DCF5') color FROM users WHERE id!=? AND (LOWER(username) LIKE ? OR LOWER(display_name) LIKE ?) LIMIT 20")
        .bind(u.id).bind(&like).bind(&like).fetch_all(&st.pool).await.unwrap_or_default();
    let mut users = Vec::new();
    for r in rows {
        let fid = r.get::<i32, _>("id") as i64;
        let rel = sqlx::query("SELECT user_id, status FROM friendships WHERE (user_id=? AND friend_id=?) OR (user_id=? AND friend_id=?) LIMIT 1")
            .bind(u.id).bind(fid).bind(fid).bind(u.id).fetch_optional(&st.pool).await.ok().flatten();
        let relation = match rel {
            None => "none",
            Some(rr) if rr.get::<String, _>("status") == "accepted" => "accepted",
            Some(rr) if rr.get::<i32, _>("user_id") as i64 == u.id => "pending_out",
            _ => "pending_in",
        };
        users.push(json!({
            "id": fid, "username": r.get::<String,_>("username"),
            "displayName": r.get::<String,_>("display_name"), "statusText": r.get::<String,_>("status_text"),
            "avatarColor": r.get::<String,_>("color"), "online": true, "relation": relation
        }));
    }
    (StatusCode::OK, Json(json!({ "ok": true, "users": users })))
}

pub async fn friends_request(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let mut target_id = parse_id(&b, "userId");
    if target_id == 0 {
        if let Some(un) = b["username"].as_str() {
            let clean = un.trim().trim_start_matches('@').to_lowercase();
            target_id = sqlx::query_scalar::<_, i32>("SELECT id FROM users WHERE username=? LIMIT 1")
                .bind(&clean).fetch_optional(&st.pool).await.ok().flatten().unwrap_or(0) as i64;
        }
    }
    if target_id <= 0 || target_id == u.id {
        return err_json(StatusCode::NOT_FOUND, "Akun teman tidak ditemukan.");
    }
    if let Ok(Some(ex)) = sqlx::query("SELECT id, user_id, friend_id, status FROM friendships WHERE (user_id=? AND friend_id=?) OR (user_id=? AND friend_id=?) LIMIT 1")
        .bind(u.id).bind(target_id).bind(target_id).bind(u.id).fetch_optional(&st.pool).await
    {
        let status: String = ex.get("status");
        if status == "pending" && ex.get::<i32, _>("friend_id") as i64 == u.id {
            let _ = sqlx::query("UPDATE friendships SET status='accepted' WHERE id=?").bind(ex.get::<i32, _>("id")).execute(&st.pool).await;
            let tid = ensure_direct_thread(&st.pool, u.id, target_id).await;
            return (StatusCode::OK, Json(json!({ "ok": true, "status": "accepted", "threadId": tid })));
        }
        return (StatusCode::OK, Json(json!({ "ok": true, "status": status })));
    }
    let _ = sqlx::query("INSERT INTO friendships (user_id, friend_id, status) VALUES (?,?,'pending')").bind(u.id).bind(target_id).execute(&st.pool).await;
    st.ws_hub.push(target_id, "friend_request", json!({ "from": u.username, "displayName": u.display_name }));
    (StatusCode::OK, Json(json!({ "ok": true, "status": "pending" })))
}

pub async fn friends_respond(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let req_id = parse_id(&b, "requestId");
    let accept = b["accept"].as_bool().unwrap_or(false);
    let Some(req) = sqlx::query("SELECT user_id FROM friendships WHERE id=? AND friend_id=? LIMIT 1")
        .bind(req_id).bind(u.id).fetch_optional(&st.pool).await.ok().flatten()
    else { return err_json(StatusCode::NOT_FOUND, "Permintaan tidak ditemukan."); };
    let from_uid = req.get::<i32, _>("user_id") as i64;
    if accept {
        let _ = sqlx::query("UPDATE friendships SET status='accepted' WHERE id=?").bind(req_id).execute(&st.pool).await;
        let tid = ensure_direct_thread(&st.pool, u.id, from_uid).await;
        let _ = sqlx::query("UPDATE users SET xp = xp + 15 WHERE id=?").bind(u.id).execute(&st.pool).await;
        (StatusCode::OK, Json(json!({ "ok": true, "accepted": true, "threadId": tid })))
    } else {
        let _ = sqlx::query("DELETE FROM friendships WHERE id=?").bind(req_id).execute(&st.pool).await;
        (StatusCode::OK, Json(json!({ "ok": true, "accepted": false })))
    }
}

pub async fn threads_list(State(st): State<AppState>, h: HeaderMap) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let (friends, reqs) = fetch_friends_and_requests(&st.pool, u.id).await;
    let threads = fetch_threads_for_user(&st.pool, u.id).await;
    (StatusCode::OK, Json(json!({ "ok": true, "threads": threads, "friends": friends, "friendRequests": reqs })))
}

pub async fn threads_group(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let title = b["title"].as_str().unwrap_or("").trim();
    if title.is_empty() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Nama grup wajib diisi."); }
    let has_bot = b["hasBot"].as_bool().unwrap_or(true);
    let color = b["accentColor"].as_str().unwrap_or("#6C5CE7");
    let res = sqlx::query("INSERT INTO threads (kind, title, accent_color, has_bot, created_by) VALUES ('group',?,?,?,?)")
        .bind(title).bind(color).bind(if has_bot { 1i8 } else { 0i8 }).bind(u.id).execute(&st.pool).await;
    let tid = res.map(|r| r.last_insert_id() as i64).unwrap_or(0);
    let _ = sqlx::query("INSERT IGNORE INTO thread_members (thread_id, user_id) VALUES (?,?)").bind(tid).bind(u.id).execute(&st.pool).await;
    if let Some(arr) = b["memberIds"].as_array() {
        for m in arr {
            if let Some(mid) = m.as_i64().filter(|&x| x > 0) {
                let _ = sqlx::query("INSERT IGNORE INTO thread_members (thread_id, user_id) VALUES (?,?)").bind(tid).bind(mid).execute(&st.pool).await;
            }
        }
    }
    (StatusCode::OK, Json(json!({ "ok": true, "threadId": tid })))
}

pub async fn threads_toggle_bot(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    if let Err(e) = authenticate(&st, &h).await { return e; }
    let tid = parse_id(&b, "threadId");
    let _ = sqlx::query("UPDATE threads SET has_bot = IF(has_bot=1,0,1) WHERE id=?").bind(tid).execute(&st.pool).await;
    let on = sqlx::query_scalar::<_, i8>("SELECT has_bot FROM threads WHERE id=?").bind(tid).fetch_optional(&st.pool).await.ok().flatten().unwrap_or(1) != 0;
    (StatusCode::OK, Json(json!({ "ok": true, "hasBot": on })))
}

pub async fn threads_messages(State(st): State<AppState>, h: HeaderMap, Query(q): Query<HashMap<String, String>>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let tid: i64 = q.get("threadId").and_then(|s| s.parse().ok()).unwrap_or(0);
    let after: i64 = q.get("afterId").and_then(|s| s.parse().ok()).unwrap_or(0);
    let rows = sqlx::query("SELECT id, sender_id, sender_name, is_bot, text, reply_preview, card_json, reaction, CAST(created_at AS CHAR) created_at FROM messages WHERE thread_id=? AND id>? ORDER BY id ASC LIMIT 120")
        .bind(tid).bind(after).fetch_all(&st.pool).await.unwrap_or_default();
    let msgs: Vec<Value> = rows.iter().map(|r| format_msg(r, u.id)).collect();
    if let Some(last) = rows.last() {
        let max_id = last.get::<i32, _>("id");
        let _ = sqlx::query("UPDATE thread_members SET last_read_msg_id = GREATEST(last_read_msg_id, ?) WHERE thread_id=? AND user_id=?")
            .bind(max_id).bind(tid).bind(u.id).execute(&st.pool).await;
    }
    (StatusCode::OK, Json(json!({ "ok": true, "messages": msgs })))
}

pub async fn messages_send(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let tid = parse_id(&b, "threadId");
    let text = b["text"].as_str().unwrap_or("").trim();
    let card_json = b.get("card").filter(|c| c.is_object()).and_then(|c| serde_json::to_string(c).ok());
    if text.is_empty() && card_json.is_none() { return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Pesan kosong."); }
    let first = u.display_name.split_whitespace().next().unwrap_or(&u.username);
    let res = sqlx::query("INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text, reply_preview, card_json) VALUES (?,?,?,0,?,?,?)")
        .bind(tid).bind(u.id).bind(first).bind(text)
        .bind(b["replyPreview"].as_str()).bind(&card_json).execute(&st.pool).await;
    let mid = res.map(|r| r.last_insert_id() as i64).unwrap_or(0);
    let saved = sqlx::query("SELECT id, sender_id, sender_name, is_bot, text, reply_preview, card_json, reaction, CAST(created_at AS CHAR) created_at FROM messages WHERE id=?")
        .bind(mid).fetch_one(&st.pool).await.ok().map(|r| format_msg(&r, u.id)).unwrap_or(json!({}));

    // Real-time WebSocket push to all other thread members!
    if let Ok(mems) = sqlx::query("SELECT user_id FROM thread_members WHERE thread_id=? AND user_id!=?").bind(tid).bind(u.id).fetch_all(&st.pool).await {
        for m in mems {
            st.ws_hub.push(m.get::<i32, _>("user_id") as i64, "new_message", json!({ "threadId": tid, "message": saved }));
        }
    }

    let mut bot_msg_out: Value = Value::Null;
    if balay_core::mentions_bot(text) {
        let (reply_json, _) = ai::assistant_reply(&st.cfg, &u.coach_id, text, "Pesan di obrolan Balay", true).await;
        let reply_txt = reply_json["reply"].as_str().unwrap_or("Siap!").to_string();
        if let Ok(bres) = sqlx::query("INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text) VALUES (?,NULL,?,1,?)")
            .bind(tid).bind(u.coach_id.to_uppercase()).bind(&reply_txt).execute(&st.pool).await
        {
            let bid = bres.last_insert_id() as i64;
            if let Ok(row) = sqlx::query("SELECT id, sender_id, sender_name, is_bot, text, reply_preview, card_json, reaction, CAST(created_at AS CHAR) created_at FROM messages WHERE id=?")
                .bind(bid).fetch_one(&st.pool).await
            {
                bot_msg_out = format_msg(&row, u.id);
            }
        }
    }
    (StatusCode::OK, Json(json!({ "ok": true, "message": saved, "botMessage": bot_msg_out })))
}

pub async fn messages_react(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    if let Err(e) = authenticate(&st, &h).await { return e; }
    let emoji = b["emoji"].as_str().unwrap_or("");
    let _ = sqlx::query("UPDATE messages SET reaction = IF(reaction=?, NULL, ?) WHERE id=?")
        .bind(emoji).bind(emoji).bind(parse_id(&b, "messageId")).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true })))
}

pub async fn messages_rsvp(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let mid = parse_id(&b, "messageId");
    let Some(raw) = sqlx::query_scalar::<_, Option<String>>("SELECT card_json FROM messages WHERE id=? LIMIT 1")
        .bind(mid).fetch_optional(&st.pool).await.ok().flatten().flatten()
    else { return err_json(StatusCode::NOT_FOUND, "Polling tidak ditemukan."); };
    let mut card: Value = serde_json::from_str(&raw).unwrap_or_else(|_| json!({}));
    let my_key = u.id.to_string();
    let mut ids: Vec<String> = card["pollJoinedIds"].as_array().map(|a| a.iter().filter_map(|x| x.as_str().map(String::from)).collect()).unwrap_or_default();
    if ids.contains(&my_key) { ids.retain(|x| x != &my_key); } else { ids.push(my_key); }
    card["pollJoinedIds"] = json!(ids);
    let _ = sqlx::query("UPDATE messages SET card_json=? WHERE id=?").bind(card.to_string()).bind(mid).execute(&st.pool).await;
    (StatusCode::OK, Json(json!({ "ok": true, "card": card })))
}

// ---------------- CALLS ANSWER / REJECT / SIGNAL & NOTIFICATIONS POLL ----------------
pub async fn calls_answer(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let cid = parse_id(&b, "callId");
    let _ = sqlx::query("UPDATE calls SET status='accepted' WHERE id=? AND callee_id=? AND status='ringing'")
        .bind(cid).bind(u.id).execute(&st.pool).await;
    if let Ok(Some(row)) = sqlx::query("SELECT caller_id, status FROM calls WHERE id=? LIMIT 1").bind(cid).fetch_optional(&st.pool).await {
        let caller = row.get::<i32, _>("caller_id") as i64;
        let status: String = row.get("status");
        st.ws_hub.push(caller, "call_answered", json!({ "callId": cid, "status": status }));
        return (StatusCode::OK, Json(json!({ "ok": true, "status": status })));
    }
    (StatusCode::OK, Json(json!({ "ok": true, "status": "ended" })))
}

pub async fn calls_reject(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let cid = parse_id(&b, "callId");
    if let Ok(Some(row)) = sqlx::query("SELECT caller_id, callee_id FROM calls WHERE id=? LIMIT 1").bind(cid).fetch_optional(&st.pool).await {
        let caller = row.get::<i32, _>("caller_id") as i64;
        let callee = row.get::<i32, _>("callee_id") as i64;
        if caller == u.id || callee == u.id {
            let _ = sqlx::query("UPDATE calls SET status='rejected' WHERE id=?").bind(cid).execute(&st.pool).await;
            st.ws_hub.push(if caller == u.id { callee } else { caller }, "call_rejected", json!({ "callId": cid, "status": "rejected" }));
        }
    }
    (StatusCode::OK, Json(json!({ "ok": true, "status": "rejected" })))
}

pub async fn calls_signal(State(st): State<AppState>, h: HeaderMap, Json(b): Json<Value>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let cid = parse_id(&b, "callId");
    let sig_type = b["type"].as_str().unwrap_or("");
    if cid <= 0 || !matches!(sig_type, "offer" | "answer" | "candidate") || b.get("payload").is_none() {
        return err_json(StatusCode::UNPROCESSABLE_ENTITY, "Signal tidak valid.");
    }
    let payload_str = serde_json::to_string(&b["payload"]).unwrap_or_else(|_| "{}".to_string());
    let res = sqlx::query("INSERT INTO call_signals (call_id, sender_id, signal_type, payload_json) VALUES (?,?,?,?)")
        .bind(cid).bind(u.id).bind(sig_type).bind(&payload_str).execute(&st.pool).await;
    if let Ok(Some(row)) = sqlx::query("SELECT caller_id, callee_id FROM calls WHERE id=? LIMIT 1").bind(cid).fetch_optional(&st.pool).await {
        let other = if row.get::<i32, _>("caller_id") as i64 == u.id { row.get::<i32, _>("callee_id") as i64 } else { row.get::<i32, _>("caller_id") as i64 };
        st.ws_hub.push(other, "call_signal", json!({ "callId": cid, "type": sig_type, "payload": b["payload"] }));
    }
    (StatusCode::OK, Json(json!({ "ok": true, "id": res.map(|r| r.last_insert_id()).unwrap_or(0) })))
}

pub async fn notifications_poll(State(st): State<AppState>, h: HeaderMap, Query(q): Query<HashMap<String, String>>) -> impl IntoResponse {
    let u = match authenticate(&st, &h).await { Ok(u) => u, Err(e) => return e };
    let _ = sqlx::query("UPDATE calls SET status='missed' WHERE status='ringing' AND created_at < DATE_SUB(NOW(), INTERVAL 45 SECOND)").execute(&st.pool).await;
    let incoming = sqlx::query(
        "SELECT c.id, c.thread_id, c.caller_id, u.display_name, u.username, COALESCE(u.avatar_color,'#98DCF5') color, COALESCE(u.phone,'') phone \
         FROM calls c JOIN users u ON u.id=c.caller_id WHERE c.callee_id=? AND c.status='ringing' ORDER BY c.id DESC LIMIT 1",
    )
    .bind(u.id).fetch_optional(&st.pool).await.ok().flatten()
    .map(|r| json!({
        "id": r.get::<i32,_>("id"), "threadId": r.try_get::<Option<i32>,_>("thread_id").ok().flatten(),
        "callerId": r.get::<i32,_>("caller_id"), "callerName": r.get::<String,_>("display_name"),
        "callerUsername": r.get::<String,_>("username"), "callerColor": r.get::<String,_>("color"),
        "callerPhone": r.get::<String,_>("phone"), "kind": "audio", "status": "ringing"
    }));
    let after_msg: i64 = q.get("afterMsgId").and_then(|s| s.parse().ok()).unwrap_or(0);
    let m_rows = sqlx::query(
        "SELECT m.id, m.thread_id, m.sender_name, m.text, t.kind, t.title \
         FROM messages m JOIN thread_members tm ON tm.thread_id=m.thread_id AND tm.user_id=? \
         JOIN threads t ON t.id=m.thread_id \
         WHERE m.id>? AND (m.sender_id IS NULL OR m.sender_id!=?) AND m.is_bot=0 ORDER BY m.id DESC LIMIT 5",
    ).bind(u.id).bind(after_msg).bind(u.id).fetch_all(&st.pool).await.unwrap_or_default();
    let msgs: Vec<Value> = m_rows.iter().map(|r| {
        let kind: String = r.get("kind");
        let sname: String = r.get("sender_name");
        let ttitle: String = r.get("title");
        json!({
            "id": r.get::<i32,_>("id"), "threadId": r.get::<i32,_>("thread_id"), "senderName": sname,
            "title": if kind == "group" { format!("{ttitle} • {sname}") } else { sname },
            "text": r.get::<String,_>("text")
        })
    }).collect();
    let (_, reqs) = fetch_friends_and_requests(&st.pool, u.id).await;
    (StatusCode::OK, Json(json!({ "ok": true, "incomingCall": incoming, "newMessages": msgs, "friendRequests": reqs })))
}
