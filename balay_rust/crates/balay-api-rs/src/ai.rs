use crate::config::AppConfig;
use balay_core::{analyze_nutrition_text, parse_bot_command, BotActionKind};
use serde_json::{json, Value};

fn extract_json_object(raw: &str) -> Option<Value> {
    let trimmed = raw
        .trim()
        .trim_start_matches("```json")
        .trim_start_matches("```")
        .trim_end_matches("```")
        .trim();
    if let Ok(v) = serde_json::from_str::<Value>(trimmed) {
        return Some(v);
    }
    let start = trimmed.find('{')?;
    let end = trimmed.rfind('}')?;
    if end > start {
        return serde_json::from_str::<Value>(&trimmed[start..=end]).ok();
    }
    None
}

async fn call_openai_compatible(cfg: &AppConfig, system: &str, user_prompt: &str, temp: f32, max_tokens: u32) -> Option<String> {
    if cfg.ai_base_url.is_empty() || cfg.ai_api_key.is_empty() {
        return None;
    }
    let client = reqwest::Client::builder()
        .timeout(std::time::Duration::from_secs(22))
        .build()
        .ok()?;
    let resp = client
        .post(format!("{}/chat/completions", cfg.ai_base_url))
        .bearer_auth(&cfg.ai_api_key)
        .json(&json!({
            "model": cfg.ai_model,
            "messages": [
                { "role": "system", "content": system },
                { "role": "user", "content": user_prompt }
            ],
            "temperature": temp,
            "max_tokens": max_tokens
        }))
        .send()
        .await
        .ok()?;

    if !resp.status().is_success() {
        return None;
    }
    let body: Value = resp.json().await.ok()?;
    body["choices"][0]["message"]["content"]
        .as_str()
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
}

pub async fn analyze_meal_nutrition(cfg: &AppConfig, food_text: &str) -> Value {
    let system = "Kamu adalah ahli gizi Indonesia yang ramah, teliti, dan akurat. \
Hitung perkiraan total nutrisi dari semua makanan/minuman yang ditulis pengguna, TERMASUK kandungan GULA (sugar_g) dan NATRIUM (sodium_mg) serta level glikemik. \
WAJIB balas JSON VALID saja tanpa markdown:\n\
{\"name\":\"...\",\"type\":\"sarapan|siang|camilan|malam\",\"calories\":550,\"carbs_g\":65,\"sugar_g\":18,\"protein_g\":22,\"fat_g\":18,\"fiber_g\":4,\"sodium_mg\":620,\"glycemic_level\":\"rendah|sedang|tinggi\",\"health_score\":7,\"sugar_warning\":\"\",\"items\":[{\"label\":\"...\",\"calories\":200,\"sugar_g\":0}],\"tip\":\"...\"}";

    if let Some(raw) = call_openai_compatible(cfg, system, food_text, 0.28, 540).await {
        if let Some(p) = extract_json_object(&raw) {
            if p.get("calories").is_some() {
                let sugar = p["sugar_g"].as_i64().unwrap_or(0).clamp(0, 300) as i32;
                let gly_raw = p["glycemic_level"].as_str().unwrap_or("sedang").to_lowercase();
                let gly = match gly_raw.as_str() {
                    "rendah" | "sedang" | "tinggi" => gly_raw,
                    _ if sugar >= 16 => "tinggi".to_string(),
                    _ if sugar >= 7 => "sedang".to_string(),
                    _ => "rendah".to_string(),
                };
                let mut warn = p["sugar_warning"].as_str().unwrap_or("").trim().to_string();
                if warn.is_empty() && sugar >= 18 {
                    warn = format!("Gula cukup tinggi (~{} sdt). Imbangi air putih!", balay_core::sugar_teaspoons(sugar));
                }
                let mt = match p["type"].as_str().unwrap_or("siang") {
                    "sarapan" | "siang" | "camilan" | "malam" => p["type"].as_str().unwrap_or("siang"),
                    _ => "siang",
                };
                return json!({
                    "ok": true,
                    "nutrition": {
                        "name": p["name"].as_str().unwrap_or(food_text),
                        "type": mt,
                        "calories": p["calories"].as_i64().unwrap_or(450).clamp(10, 5000),
                        "carbsG": p["carbs_g"].as_i64().unwrap_or(55).clamp(0, 800),
                        "sugarG": sugar,
                        "proteinG": p["protein_g"].as_i64().unwrap_or(18).clamp(0, 400),
                        "fatG": p["fat_g"].as_i64().unwrap_or(15).clamp(0, 400),
                        "fiberG": p["fiber_g"].as_i64().unwrap_or(4).clamp(0, 150),
                        "sodiumMg": p["sodium_mg"].as_i64().unwrap_or(480).clamp(0, 6000),
                        "glycemicLevel": gly,
                        "healthScore": p["health_score"].as_i64().unwrap_or(7).clamp(1, 10),
                        "sugarWarning": warn,
                        "items": p["items"].as_array().cloned().unwrap_or_default(),
                        "tip": p["tip"].as_str().unwrap_or("Imbangi dengan air putih & sayur ya!")
                    }
                });
            }
        }
    }

    // Fast deterministic Rust fallback powered by balay_core!
    let est = analyze_nutrition_text(food_text);
    json!({ "ok": true, "nutrition": est })
}

pub async fn language_tutor(cfg: &AppConfig, lang: &str, level: i32, prompt: &str, mode: &str) -> Value {
    let lang_label = match lang {
        "de" => "Bahasa Jerman (Deutsch)",
        "ja" => "Bahasa Jepang (日本語 + romaji)",
        "zh" => "Bahasa Mandarin (中文 + pinyin bernada)",
        _ => "Bahasa Inggris (English)",
    };
    let system = if mode == "quiz" {
        format!(
            "Kamu tutor {lang_label} level {level} untuk pelajar Indonesia. \
Buat 1 soal pilihan ganda singkat. WAJIB balas JSON valid saja:\n\
{{\"question\":\"...\",\"options\":[\"A\",\"B\",\"C\",\"D\"],\"answerIndex\":0,\"pronunciation\":\"...\",\"explanation\":\"...\"}}"
        )
    } else {
        format!(
            "Kamu adalah Tutor Balay untuk {lang_label} (Level: {level}). \
Jawab singkat, jelas, ramah untuk penutur Indonesia (maks 4 baris)."
        )
    };
    if let Some(raw) = call_openai_compatible(cfg, &system, prompt, 0.6, 420).await {
        if mode == "quiz" {
            if let Some(q) = extract_json_object(&raw) {
                if q.get("question").is_some() && q.get("options").is_some() {
                    return json!({ "ok": true, "quiz": q });
                }
            }
        }
        return json!({ "ok": true, "reply": raw });
    }
    json!({
        "ok": true,
        "reply": format!("Latihan {lang_label} Level {level}: Coba perkenalkan dirimu dalam 1 kalimat, nanti aku koreksi!")
    })
}

pub async fn assistant_reply(cfg: &AppConfig, coach_id: &str, prompt: &str, context: &str, is_group: bool) -> (Value, bool) {
    let coach = match coach_id.to_lowercase().as_str() {
        "stella" => "STELLA",
        "wendy" => "WENDY",
        "emily" => "EMILY",
        _ => "KIKO",
    };
    let system = format!(
        "Kamu adalah {coach}, asisten AI pintar & ceria di aplikasi Balay. Bahasa Indonesia santai, maks 2-3 kalimat. {} \
Konteks hari ini: {context}\n\
Balas JSON VALID saja: \
{{\"reply\":\"...\",\"action\":\"none|log_meal|add_note|add_run|add_water|summary|meal_schedule\",\"meal\":{{\"type\":\"siang\",\"name\":\"\",\"calories\":450}},\"note\":{{\"title\":\"\",\"time_label\":\"\",\"category\":\"harian\",\"important\":false}},\"run\":{{\"title\":\"Lari Sore\",\"day_label\":\"Hari ini\",\"time_label\":\"17:00\",\"target_km\":4.0,\"location\":\"Taman Kota\"}},\"water_glasses\":0}}",
        if is_group { "Sedang ditag di GRUP chat." } else { "Chat 1-on-1." }
    );

    if let Some(raw) = call_openai_compatible(cfg, &system, prompt, 0.55, 380).await {
        if let Some(v) = extract_json_object(&raw) {
            if v.get("reply").is_some() {
                return (v, true);
            }
        }
        return (json!({ "reply": raw, "action": "none" }), true);
    }

    // Fast pure-Rust fallback command parser
    let parsed = parse_bot_command(prompt, is_group);
    let reply = match parsed.action {
        BotActionKind::Summary => json!({ "reply": "Ini rekap aktivitas hari ini biar makin semangat!", "action": "summary" }),
        BotActionKind::MealSchedule => json!({ "reply": "Ini jadwal makan harian kamu ya!", "action": "meal_schedule" }),
        BotActionKind::AddWater => json!({
            "reply": format!("Mantap! +{} gelas air putih sudah dicatat!", parsed.water_glasses),
            "action": "add_water",
            "water_glasses": parsed.water_glasses
        }),
        BotActionKind::AddRun => json!({
            "reply": format!("Siap! Jadwal lari {} km sudah ditambahkan!", parsed.target_km),
            "action": "add_run",
            "run": { "title": "Lari Bareng", "day_label": "Hari ini", "time_label": "17:00", "target_km": parsed.target_km, "location": "Taman Kota" }
        }),
        BotActionKind::LogMeal => {
            let est = analyze_nutrition_text(&parsed.cleaned_text);
            json!({
                "reply": format!("Noted! {} (~{} kkal, gula {}g) sudah masuk hitungan!", est.name, est.calories, est.sugar_g),
                "action": "log_meal",
                "meal": { "type": parsed.meal_type.unwrap_or(est.meal_type), "name": est.name, "calories": est.calories }
            })
        }
        BotActionKind::AddNote => json!({
            "reply": format!("Beres! Catatan \"{}\" tersimpan!", parsed.cleaned_text),
            "action": "add_note",
            "note": { "title": parsed.cleaned_text, "time_label": "", "category": "harian", "important": false }
        }),
        BotActionKind::None => json!({
            "reply": format!("Siap! Aku {coach}. Coba bilang \"sudah makan nasi goreng\", \"minum 2 gelas air\", \"ajak lari 5 km\", atau \"rekap hari ini\"!"),
            "action": "none"
        }),
    };
    (reply, false)
}
