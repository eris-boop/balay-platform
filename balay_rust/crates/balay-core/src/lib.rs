//! Balay Core Engine (Pure Rust, zero-bloat, Android FFI + WASM + Server shared library)
//!
//! Covers:
//! - Strava-grade GPS anti-drift filtering, Haversine distance, rolling pace & Douglas-Peucker simplification
//! - WHO Nutrition, Sugar (g + teaspoons), Sodium, Fiber & Glycemic estimator for Indonesian foods
//! - Recurring Calendar weekday expansion & per-date completion tracking
//! - Fast Indonesian `@balay` assistant command parser
//! - C ABI exports (`extern "C"`) for Android JNI/Dart FFI integration

use serde::{Deserialize, Serialize};
use std::f64::consts::PI;

pub const CORE_VERSION: &str = "13.0.0-rust";
const EARTH_RADIUS_M: f64 = 6_371_000.0;

// =========================================================================
// 1. GPS ANTI-DRIFT FILTER, HAVERSINE & ROUTE SIMPLIFICATION
// =========================================================================

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq)]
pub struct GeoPoint {
    pub lat: f64,
    pub lng: f64,
    pub accuracy_m: f64,
    pub timestamp_ms: i64,
    #[serde(default)]
    pub speed_ms: f64,
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum ActivityMode {
    Run,
    Walk,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GpsFilterResult {
    pub accepted: bool,
    pub delta_m: f64,
    pub total_m: f64,
    pub speed_ms: f64,
    pub status: String,
    pub crossed_km_split: Option<u32>,
}

/// Stateful Strava-grade GPS filter eliminating standing drift, coarse fixes & teleport spikes.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GpsFilter {
    pub last_valid: Option<GeoPoint>,
    pub total_meters: f64,
    pub last_split_km: u32,
    pub mode: ActivityMode,
    pub max_accuracy_m: f64,
    pub max_speed_ms: f64,
}

impl Default for GpsFilter {
    fn default() -> Self {
        Self::new(ActivityMode::Run)
    }
}

impl GpsFilter {
    pub fn new(mode: ActivityMode) -> Self {
        Self {
            last_valid: None,
            total_meters: 0.0,
            last_split_km: 0,
            mode,
            max_accuracy_m: 28.0,
            max_speed_ms: match mode {
                ActivityMode::Run => 12.0,
                ActivityMode::Walk => 6.0,
            },
        }
    }

    pub fn set_mode(&mut self, mode: ActivityMode) {
        self.mode = mode;
        self.max_speed_ms = match mode {
            ActivityMode::Run => 12.0,
            ActivityMode::Walk => 6.0,
        };
    }

    pub fn reset_anchor(&mut self) {
        self.last_valid = None;
    }

    pub fn push(&mut self, pt: GeoPoint) -> GpsFilterResult {
        if !pt.accuracy_m.is_finite() || pt.accuracy_m <= 0.0 || pt.accuracy_m > self.max_accuracy_m {
            return GpsFilterResult {
                accepted: false,
                delta_m: 0.0,
                total_m: self.total_meters,
                speed_ms: 0.0,
                status: format!("GPS Lemah (±{}m)", pt.accuracy_m.round().max(0.0) as i64),
                crossed_km_split: None,
            };
        }

        let status = if pt.accuracy_m <= 10.0 {
            format!("GPS Akurat (±{}m)", pt.accuracy_m.round() as i64)
        } else {
            format!("GPS Stabil (±{}m)", pt.accuracy_m.round() as i64)
        };

        let Some(prev) = self.last_valid else {
            self.last_valid = Some(pt);
            return GpsFilterResult {
                accepted: true,
                delta_m: 0.0,
                total_m: self.total_meters,
                speed_ms: pt.speed_ms.max(0.0),
                status,
                crossed_km_split: None,
            };
        };

        let delta_m = haversine_meters(prev.lat, prev.lng, pt.lat, pt.lng);
        let dt_sec = ((pt.timestamp_ms - prev.timestamp_ms) as f64 / 1000.0).max(0.5);
        let calc_speed = delta_m / dt_sec;

        // Dead-zone standing jitter suppression
        let min_move = (2.2_f64).max(pt.accuracy_m * 0.42);
        if delta_m < min_move {
            return GpsFilterResult {
                accepted: false,
                delta_m: 0.0,
                total_m: self.total_meters,
                speed_ms: 0.0,
                status,
                crossed_km_split: None,
            };
        }

        // Anti-teleport speed ceiling
        if calc_speed > self.max_speed_ms {
            return GpsFilterResult {
                accepted: false,
                delta_m: 0.0,
                total_m: self.total_meters,
                speed_ms: 0.0,
                status,
                crossed_km_split: None,
            };
        }

        self.total_meters += delta_m;
        self.last_valid = Some(pt);

        let cur_km = (self.total_meters / 1000.0) as u32;
        let crossed = if cur_km > self.last_split_km {
            self.last_split_km = cur_km;
            Some(cur_km)
        } else {
            None
        };

        let speed = if pt.speed_ms > 0.35 {
            pt.speed_ms
        } else {
            calc_speed
        };

        GpsFilterResult {
            accepted: true,
            delta_m,
            total_m: self.total_meters,
            speed_ms: speed,
            status,
            crossed_km_split: crossed,
        }
    }
}

/// Accurate Haversine great-circle distance in meters.
pub fn haversine_meters(lat1: f64, lon1: f64, lat2: f64, lon2: f64) -> f64 {
    let d_lat = (lat2 - lat1) * PI / 180.0;
    let d_lon = (lon2 - lon1) * PI / 180.0;
    let r_lat1 = lat1 * PI / 180.0;
    let r_lat2 = lat2 * PI / 180.0;

    let a = (d_lat / 2.0).sin().powi(2)
        + r_lat1.cos() * r_lat2.cos() * (d_lon / 2.0).sin().powi(2);
    let c = 2.0 * a.sqrt().atan2((1.0 - a).max(0.0).sqrt());
    EARTH_RADIUS_M * c
}

/// Pace in seconds per km (returns 0 when standing still).
pub fn compute_pace_sec_per_km(elapsed_sec: u32, distance_m: f64, speed_ms: f64) -> u32 {
    let dist_km = distance_m / 1000.0;
    if dist_km >= 0.02 {
        ((elapsed_sec as f64 / dist_km) as u32).clamp(150, 1800)
    } else if speed_ms > 0.6 {
        ((1000.0 / speed_ms) as u32).clamp(150, 1800)
    } else {
        0
    }
}

pub fn estimate_calories(distance_m: f64, mode: ActivityMode) -> u32 {
    let factor = match mode {
        ActivityMode::Run => 62.0,
        ActivityMode::Walk => 46.0,
    };
    ((distance_m / 1000.0) * factor).round().max(0.0) as u32
}

pub fn estimate_steps(distance_m: f64, mode: ActivityMode) -> u32 {
    let per_km = match mode {
        ActivityMode::Run => 1120.0,
        ActivityMode::Walk => 1320.0,
    };
    ((distance_m / 1000.0) * per_km).round().max(0.0) as u32
}

/// Douglas-Peucker simplification keeping OpenStreetMap polylines crisp & compact on-device.
pub fn simplify_route(points: &[(f64, f64)], epsilon_m: f64) -> Vec<(f64, f64)> {
    if points.len() <= 2 {
        return points.to_vec();
    }
    let mut keep = vec![false; points.len()];
    keep[0] = true;
    keep[points.len() - 1] = true;
    dp_recurse(points, 0, points.len() - 1, epsilon_m, &mut keep);
    points
        .iter()
        .enumerate()
        .filter_map(|(i, &p)| if keep[i] { Some(p) } else { None })
        .collect()
}

fn dp_recurse(pts: &[(f64, f64)], start: usize, end: usize, eps: f64, keep: &mut [bool]) {
    if end <= start + 1 {
        return;
    }
    let mut max_d = 0.0;
    let mut idx = start;
    for i in (start + 1)..end {
        let d = perpendicular_dist_m(pts[i], pts[start], pts[end]);
        if d > max_d {
            max_d = d;
            idx = i;
        }
    }
    if max_d > eps {
        keep[idx] = true;
        dp_recurse(pts, start, idx, eps, keep);
        dp_recurse(pts, idx, end, eps, keep);
    }
}

fn perpendicular_dist_m(p: (f64, f64), a: (f64, f64), b: (f64, f64)) -> f64 {
    let mean_lat = ((a.0 + b.0) * 0.5).to_radians().cos();
    let m_per_deg_lat = 111_320.0;
    let m_per_deg_lng = 111_320.0 * mean_lat;
    let ax = a.1 * m_per_deg_lng;
    let ay = a.0 * m_per_deg_lat;
    let bx = b.1 * m_per_deg_lng;
    let by = b.0 * m_per_deg_lat;
    let px = p.1 * m_per_deg_lng;
    let py = p.0 * m_per_deg_lat;
    let dx = bx - ax;
    let dy = by - ay;
    let len_sq = dx * dx + dy * dy;
    if len_sq < 1e-6 {
        return ((px - ax).powi(2) + (py - ay).powi(2)).sqrt();
    }
    let t = (((px - ax) * dx + (py - ay) * dy) / len_sq).clamp(0.0, 1.0);
    let cx = ax + t * dx;
    let cy = ay + t * dy;
    ((px - cx).powi(2) + (py - cy).powi(2)).sqrt()
}

// =========================================================================
// 2. WHO NUTRITION, SUGAR & GLYCEMIC ESTIMATOR (INDONESIAN FOODS)
// =========================================================================

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "camelCase")]
pub struct NutritionEstimate {
    pub name: String,
    #[serde(rename = "type")]
    pub meal_type: String,
    pub calories: i32,
    pub carbs_g: i32,
    pub sugar_g: i32,
    pub protein_g: i32,
    pub fat_g: i32,
    pub fiber_g: i32,
    pub sodium_mg: i32,
    pub glycemic_level: String,
    pub health_score: i32,
    pub sugar_warning: String,
    pub items: Vec<String>,
    pub tip: String,
}

pub fn sugar_teaspoons(sugar_g: i32) -> f64 {
    ((sugar_g as f64) / 4.2 * 10.0).round() / 10.0
}

pub fn sugar_status(sugar_g: i32, target_g: i32) -> &'static str {
    let safe = target_g.clamp(10, 100) as f64;
    let ratio = (sugar_g.max(0) as f64) / safe;
    if ratio >= 1.0 {
        "berlebih"
    } else if ratio >= 0.72 {
        "waspada"
    } else {
        "aman"
    }
}

fn contains_any(text: &str, words: &[&str]) -> bool {
    words.iter().any(|w| text.contains(w))
}

pub fn analyze_nutrition_text(food_text: &str) -> NutritionEstimate {
    let trimmed = food_text.trim();
    let l = trimmed.to_lowercase();

    let mut cal = 260;
    let mut carb = 30;
    let mut sugar = 3;
    let mut pro = 10;
    let mut fat = 8;
    let mut fib = 2;
    let mut sodium = 290;
    let mut score = 7;

    if contains_any(&l, &["nasi", "mie", "kwetiau", "bihun", "roti", "kentang", "pasta", "lontong"]) {
        cal += 210;
        carb += 44;
        sodium += 210;
    }
    if contains_any(&l, &["ayam", "ikan", "telur", "daging", "rendang", "sate", "tempe", "tahu", "bakso", "udang"]) {
        cal += 165;
        pro += 21;
        fat += 8;
        sodium += 260;
    }
    if contains_any(&l, &["goreng", "padang", "soto", "seblak", "instan", "keripik", "santan"]) {
        fat += 10;
        sodium += 420;
        score -= 1;
    }
    if contains_any(&l, &["es teh", "teh manis"]) && !contains_any(&l, &["tawar", "tanpa gula"]) {
        cal += 95;
        carb += 22;
        sugar += 19;
        score -= 1;
    }
    if contains_any(&l, &["boba", "brown sugar", "thai tea", "milk tea", "cendol"]) {
        cal += 250;
        carb += 48;
        sugar += 34;
        score -= 2;
    }
    if contains_any(&l, &["kopi susu", "latte", "caramel", "frappe", "cappuccino manis"]) {
        cal += 155;
        carb += 21;
        sugar += 16;
        fat += 4;
    }
    if contains_any(&l, &["soda", "cola", "sirup", "jus manis", "donat", "kue", "cake", "martabak", "cokelat", "es krim"]) {
        cal += 195;
        carb += 35;
        sugar += 26;
        score -= 2;
    }
    if contains_any(&l, &["sayur", "salad", "buah", "apel", "pisang", "alpukat", "brokoli", "bayam", "oatmeal"]) {
        fib += 5;
        sugar += 4;
        score += 2;
    }
    if contains_any(&l, &["tawar", "tanpa gula", "zero", "air putih", "less sugar"]) {
        sugar = (sugar - 12).max(0);
        score += 1;
    }

    score = score.clamp(1, 10);
    let glycemic_level = if sugar >= 18 {
        "tinggi"
    } else if sugar >= 8 {
        "sedang"
    } else {
        "rendah"
    }
    .to_string();

    let sugar_warning = if sugar >= 18 {
        format!("Gula cukup tinggi (~{} sdt). Kurangi minuman manis hari ini!", sugar_teaspoons(sugar))
    } else {
        String::new()
    };

    let meal_type = if contains_any(&l, &["sarapan", "bubur", "oatmeal", "roti"]) {
        "sarapan"
    } else if contains_any(&l, &["es teh", "boba", "kopi", "donat", "kue", "pisang", "buah"])
        && !contains_any(&l, &["nasi", "mie", "bakso", "ayam", "soto"])
    {
        "camilan"
    } else if contains_any(&l, &["malam"]) {
        "malam"
    } else {
        "siang"
    }
    .to_string();

    let tip = if sugar >= 18 {
        "Trik sehat: imbangi dengan 2 gelas air putih & jalan kaki 10 menit setelah makan.".to_string()
    } else {
        "Estimasi cepat dari Balay Core. Lengkapi sayur & air putih ya!".to_string()
    };

    let mut chars = trimmed.chars();
    let name = match chars.next() {
        None => "Makanan harian".to_string(),
        Some(f) => f.to_uppercase().collect::<String>() + chars.as_str(),
    };

    NutritionEstimate {
        name,
        meal_type,
        calories: cal.clamp(10, 5000),
        carbs_g: carb.clamp(0, 800),
        sugar_g: sugar.clamp(0, 300),
        protein_g: pro.clamp(0, 400),
        fat_g: fat.clamp(0, 400),
        fiber_g: fib.clamp(0, 150),
        sodium_mg: sodium.clamp(0, 6000),
        glycemic_level,
        health_score: score,
        sugar_warning,
        items: vec![],
        tip,
    }
}

// =========================================================================
// 3. RECURRING CALENDAR RULES (ISO WEEKDAYS 1=MON .. 7=SUN)
// =========================================================================

pub fn parse_repeat_days(repeat_csv: &str) -> Vec<u8> {
    let mut days: Vec<u8> = repeat_csv
        .split(',')
        .filter_map(|s| s.trim().parse::<u8>().ok())
        .filter(|&d| (1..=7).contains(&d))
        .collect();
    days.sort_unstable();
    days.dedup();
    days
}

pub fn format_repeat_label(repeat_csv: &str) -> String {
    let d = parse_repeat_days(repeat_csv);
    if d.is_empty() {
        return "Sekali".to_string();
    }
    if d.len() == 7 {
        return "Setiap hari".to_string();
    }
    if d == [1, 2, 3, 4, 5] {
        return "Sen–Jum".to_string();
    }
    if d == [6, 7] {
        return "Sab–Min".to_string();
    }
    let names = ["", "Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"];
    d.iter()
        .map(|&i| names[i as usize])
        .collect::<Vec<_>>()
        .join(", ")
}

/// Returns true if an event starting at `event_date` (YYYY-MM-DD) occurs on `target_date`.
/// `target_iso_weekday` uses ISO 1=Mon..7=Sun.
pub fn event_occurs_on(event_date: &str, repeat_csv: &str, target_date: &str, target_iso_weekday: u8) -> bool {
    let days = parse_repeat_days(repeat_csv);
    if days.is_empty() {
        return event_date == target_date;
    }
    if target_date < event_date {
        return false;
    }
    days.contains(&target_iso_weekday)
}

// =========================================================================
// 4. @BALAY FAST BOT COMMAND PARSER
// =========================================================================

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "snake_case")]
pub enum BotActionKind {
    None,
    Summary,
    MealSchedule,
    LogMeal,
    AddWater,
    AddRun,
    AddNote,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ParsedBotCommand {
    pub action: BotActionKind,
    pub cleaned_text: String,
    pub water_glasses: i32,
    pub target_km: f64,
    pub meal_type: Option<String>,
}

pub fn mentions_bot(text: &str) -> bool {
    let l = text.to_lowercase();
    ["@balay", "@kiko", "@stella", "@wendy", "@emily", "@bot"]
        .iter()
        .any(|tag| l.contains(tag))
}

pub fn parse_bot_command(raw: &str, is_group: bool) -> ParsedBotCommand {
    let mut cleaned = raw.trim().to_string();
    for tag in ["@balay", "@kiko", "@stella", "@wendy", "@emily", "@bot", "@BALAY", "@KIKO"] {
        cleaned = cleaned.replace(tag, "");
    }
    let cleaned = cleaned.trim().to_string();
    let l = cleaned.to_lowercase();

    if contains_any(&l, &["rekap", "summary", "ringkasan", "laporan", "status"]) {
        return ParsedBotCommand {
            action: BotActionKind::Summary,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: 0.0,
            meal_type: None,
        };
    }
    if contains_any(&l, &["jadwal makan", "kapan makan", "jam makan"]) {
        return ParsedBotCommand {
            action: BotActionKind::MealSchedule,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: 0.0,
            meal_type: None,
        };
    }
    if contains_any(&l, &["ajak lari", "lari bareng", "poll lari"]) || (is_group && contains_any(&l, &["lari", "jogging"])) {
        let km = extract_km(&l).unwrap_or(4.0);
        return ParsedBotCommand {
            action: BotActionKind::AddRun,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: km,
            meal_type: None,
        };
    }
    if contains_any(&l, &["sudah makan", "udah makan", "habis makan", "sarapan", "nyemil", "makan "]) {
        let mt = if contains_any(&l, &["sarapan", "pagi"]) {
            "sarapan"
        } else if contains_any(&l, &["camil", "nyemil"]) {
            "camilan"
        } else if l.contains("malam") {
            "malam"
        } else {
            "siang"
        };
        return ParsedBotCommand {
            action: BotActionKind::LogMeal,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: 0.0,
            meal_type: Some(mt.to_string()),
        };
    }
    if contains_any(&l, &["minum", "air putih", "gelas"]) {
        let qty = extract_leading_int(&l).unwrap_or(1).clamp(1, 10);
        return ParsedBotCommand {
            action: BotActionKind::AddWater,
            cleaned_text: cleaned,
            water_glasses: qty,
            target_km: 0.0,
            meal_type: None,
        };
    }
    if contains_any(&l, &["lari", "jogging"]) {
        return ParsedBotCommand {
            action: BotActionKind::AddRun,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: extract_km(&l).unwrap_or(4.0),
            meal_type: None,
        };
    }
    if contains_any(&l, &["catat", "note", "tambah", "ingetin", "ingatkan", "beli", "tugas"]) {
        return ParsedBotCommand {
            action: BotActionKind::AddNote,
            cleaned_text: cleaned,
            water_glasses: 0,
            target_km: 0.0,
            meal_type: None,
        };
    }

    ParsedBotCommand {
        action: BotActionKind::None,
        cleaned_text: cleaned,
        water_glasses: 0,
        target_km: 0.0,
        meal_type: None,
    }
}

fn extract_km(s: &str) -> Option<f64> {
    let tokens: Vec<&str> = s.split_whitespace().collect();
    for (i, t) in tokens.iter().enumerate() {
        if *t == "km" || *t == "kilo" {
            if i > 0 {
                let norm = tokens[i - 1].replace(',', ".");
                if let Ok(v) = norm.parse::<f64>() {
                    return Some(v.clamp(0.5, 42.2));
                }
            }
        } else if let Some(prefix) = t.strip_suffix("km") {
            let norm = prefix.replace(',', ".");
            if let Ok(v) = norm.parse::<f64>() {
                return Some(v.clamp(0.5, 42.2));
            }
        }
    }
    None
}

fn extract_leading_int(s: &str) -> Option<i32> {
    s.split_whitespace().find_map(|t| t.parse::<i32>().ok())
}

// =========================================================================
// 5. C ABI FFI + ZERO-POINTER JNI EXPORTS (ANDROID .SO / DART FFI / WASM)
// =========================================================================

use std::alloc::{alloc, dealloc, Layout};
use std::os::raw::c_void;

/// 8-byte aligned allocator so Dart FFI & WASM callers need zero extra packages.
#[no_mangle]
pub extern "C" fn balay_alloc(size: usize) -> *mut u8 {
    let sz = size.max(1);
    let Ok(layout) = Layout::from_size_align(sz, 8) else {
        return std::ptr::null_mut();
    };
    unsafe { alloc(layout) }
}

#[no_mangle]
pub extern "C" fn balay_free(ptr: *mut u8, size: usize) {
    if ptr.is_null() {
        return;
    }
    let sz = size.max(1);
    if let Ok(layout) = Layout::from_size_align(sz, 8) {
        unsafe { dealloc(ptr, layout) };
    }
}

#[no_mangle]
pub extern "C" fn balay_haversine_m(lat1: f64, lon1: f64, lat2: f64, lon2: f64) -> f64 {
    haversine_meters(lat1, lon1, lat2, lon2)
}

/// Evaluates one GPS fix against the previous valid anchor.
/// Returns accepted delta in meters (>= 0.0), or -1.0 if rejected (coarse, jitter, or teleport spike).
pub fn gps_step_delta_m(
    prev_lat: f64,
    prev_lng: f64,
    prev_ms: i64,
    lat: f64,
    lng: f64,
    cur_ms: i64,
    acc_m: f64,
    is_walk: bool,
) -> f64 {
    if !acc_m.is_finite() || acc_m <= 0.0 || acc_m > 28.0 {
        return -1.0;
    }
    let delta_m = haversine_meters(prev_lat, prev_lng, lat, lng);
    let dt_sec = ((cur_ms - prev_ms) as f64 / 1000.0).max(0.5);
    let calc_speed = delta_m / dt_sec;
    let min_move = (2.2_f64).max(acc_m * 0.42);
    if delta_m < min_move {
        return -1.0;
    }
    let max_speed = if is_walk { 6.0 } else { 12.0 };
    if calc_speed > max_speed {
        return -1.0;
    }
    delta_m
}

#[no_mangle]
pub extern "C" fn balay_gps_step_delta_m(
    prev_lat: f64,
    prev_lng: f64,
    prev_ms: i64,
    lat: f64,
    lng: f64,
    cur_ms: i64,
    acc_m: f64,
    is_walk: i32,
) -> f64 {
    gps_step_delta_m(prev_lat, prev_lng, prev_ms, lat, lng, cur_ms, acc_m, is_walk != 0)
}

#[no_mangle]
pub extern "C" fn balay_sugar_teaspoons_x10(sugar_g: i32) -> i32 {
    (sugar_teaspoons(sugar_g) * 10.0).round() as i32
}

/// Returns 0 = aman, 1 = waspada, 2 = berlebih.
#[no_mangle]
pub extern "C" fn balay_sugar_status_code(sugar_g: i32, target_g: i32) -> i32 {
    match sugar_status(sugar_g, target_g) {
        "berlebih" => 2,
        "waspada" => 1,
        _ => 0,
    }
}

#[no_mangle]
pub extern "C" fn balay_estimate_calories(distance_m: f64, is_walk: i32) -> u32 {
    estimate_calories(
        distance_m,
        if is_walk != 0 { ActivityMode::Walk } else { ActivityMode::Run },
    )
}

#[no_mangle]
pub extern "C" fn balay_estimate_steps(distance_m: f64, is_walk: i32) -> u32 {
    estimate_steps(
        distance_m,
        if is_walk != 0 { ActivityMode::Walk } else { ActivityMode::Run },
    )
}

#[no_mangle]
pub extern "C" fn balay_pace_sec_per_km(elapsed_sec: u32, distance_m: f64, speed_ms: f64) -> u32 {
    compute_pace_sec_per_km(elapsed_sec, distance_m, speed_ms)
}

/// Douglas-Peucker route simplification over flat [lat0, lng0, lat1, lng1, ...] arrays.
/// Returns the number of output coordinate pairs written to `out_xy`.
#[no_mangle]
pub extern "C" fn balay_simplify_route_xy(
    in_xy: *const f64,
    pair_count: usize,
    epsilon_m: f64,
    out_xy: *mut f64,
    max_out_pairs: usize,
) -> usize {
    if in_xy.is_null() || out_xy.is_null() || pair_count == 0 || max_out_pairs == 0 {
        return 0;
    }
    let slice = unsafe { std::slice::from_raw_parts(in_xy, pair_count * 2) };
    let mut pts = Vec::with_capacity(pair_count);
    for i in 0..pair_count {
        pts.push((slice[i * 2], slice[i * 2 + 1]));
    }
    let simplified = simplify_route(&pts, epsilon_m.max(0.5));
    let n = simplified.len().min(max_out_pairs);
    let out = unsafe { std::slice::from_raw_parts_mut(out_xy, n * 2) };
    for i in 0..n {
        out[i * 2] = simplified[i].0;
        out[i * 2 + 1] = simplified[i].1;
    }
    n
}

/// Instant offline Indonesian WHO nutrition analysis.
/// Writes 10 i32 values into `out_i32`:
/// [0] calories, [1] carbs_g, [2] sugar_g, [3] protein_g, [4] fat_g,
/// [5] fiber_g, [6] sodium_mg, [7] health_score,
/// [8] glycemic (0=rendah, 1=sedang, 2=tinggi),
/// [9] meal_type (0=sarapan, 1=siang, 2=camilan, 3=malam).
#[no_mangle]
pub extern "C" fn balay_analyze_nutrition_packed(
    utf8_ptr: *const u8,
    len: usize,
    out_i32: *mut i32,
) -> i32 {
    if utf8_ptr.is_null() || out_i32.is_null() || len == 0 {
        return 0;
    }
    let bytes = unsafe { std::slice::from_raw_parts(utf8_ptr, len) };
    let text = match std::str::from_utf8(bytes) {
        Ok(s) => s,
        Err(_) => return 0,
    };
    let n = analyze_nutrition_text(text);
    let gly = match n.glycemic_level.as_str() {
        "tinggi" => 2,
        "sedang" => 1,
        _ => 0,
    };
    let mt = match n.meal_type.as_str() {
        "sarapan" => 0,
        "camilan" => 2,
        "malam" => 3,
        _ => 1,
    };
    let out = unsafe { std::slice::from_raw_parts_mut(out_i32, 10) };
    out[0] = n.calories;
    out[1] = n.carbs_g;
    out[2] = n.sugar_g;
    out[3] = n.protein_g;
    out[4] = n.fat_g;
    out[5] = n.fiber_g;
    out[6] = n.sodium_mg;
    out[7] = n.health_score;
    out[8] = gly;
    out[9] = mt;
    1
}

#[no_mangle]
pub extern "C" fn balay_mentions_bot_utf8(utf8_ptr: *const u8, len: usize) -> i32 {
    if utf8_ptr.is_null() || len == 0 {
        return 0;
    }
    let bytes = unsafe { std::slice::from_raw_parts(utf8_ptr, len) };
    match std::str::from_utf8(bytes) {
        Ok(s) if mentions_bot(s) => 1,
        _ => 0,
    }
}

/// Parses `@balay` intent offline into 4 i32 values:
/// [0] action (0=none, 1=summary, 2=mealSchedule, 3=logMeal, 4=addWater, 5=addRun, 6=addNote),
/// [1] water_glasses, [2] target_km_x10, [3] meal_type (0..3 or -1).
#[no_mangle]
pub extern "C" fn balay_parse_bot_action_utf8(
    utf8_ptr: *const u8,
    len: usize,
    is_group: i32,
    out_i32: *mut i32,
) -> i32 {
    if utf8_ptr.is_null() || out_i32.is_null() || len == 0 {
        return 0;
    }
    let bytes = unsafe { std::slice::from_raw_parts(utf8_ptr, len) };
    let text = match std::str::from_utf8(bytes) {
        Ok(s) => s,
        Err(_) => return 0,
    };
    let p = parse_bot_command(text, is_group != 0);
    let act = match p.action {
        BotActionKind::None => 0,
        BotActionKind::Summary => 1,
        BotActionKind::MealSchedule => 2,
        BotActionKind::LogMeal => 3,
        BotActionKind::AddWater => 4,
        BotActionKind::AddRun => 5,
        BotActionKind::AddNote => 6,
    };
    let mt = match p.meal_type.as_deref() {
        Some("sarapan") => 0,
        Some("siang") => 1,
        Some("camilan") => 2,
        Some("malam") => 3,
        _ => -1,
    };
    let out = unsafe { std::slice::from_raw_parts_mut(out_i32, 4) };
    out[0] = act;
    out[1] = p.water_glasses;
    out[2] = (p.target_km * 10.0).round() as i32;
    out[3] = mt;
    1
}

#[no_mangle]
pub extern "C" fn balay_core_api_level() -> u32 {
    13
}

// --- Zero-pointer JNI entrypoints directly called by BalayRunService.kt ---

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativeHaversineM(
    _env: *mut c_void,
    _clazz: *mut c_void,
    lat1: f64,
    lon1: f64,
    lat2: f64,
    lon2: f64,
) -> f64 {
    haversine_meters(lat1, lon1, lat2, lon2)
}

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativeGpsStepDeltaM(
    _env: *mut c_void,
    _clazz: *mut c_void,
    prev_lat: f64,
    prev_lng: f64,
    prev_ms: i64,
    lat: f64,
    lng: f64,
    cur_ms: i64,
    acc_m: f64,
    is_walk: i32,
) -> f64 {
    gps_step_delta_m(prev_lat, prev_lng, prev_ms, lat, lng, cur_ms, acc_m, is_walk != 0)
}

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativeEstimateCalories(
    _env: *mut c_void,
    _clazz: *mut c_void,
    distance_m: f64,
    is_walk: i32,
) -> i32 {
    estimate_calories(
        distance_m,
        if is_walk != 0 { ActivityMode::Walk } else { ActivityMode::Run },
    ) as i32
}

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativeEstimateSteps(
    _env: *mut c_void,
    _clazz: *mut c_void,
    distance_m: f64,
    is_walk: i32,
) -> i32 {
    estimate_steps(
        distance_m,
        if is_walk != 0 { ActivityMode::Walk } else { ActivityMode::Run },
    ) as i32
}

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativePaceSecPerKm(
    _env: *mut c_void,
    _clazz: *mut c_void,
    elapsed_sec: i32,
    distance_m: f64,
    speed_ms: f64,
) -> i32 {
    compute_pace_sec_per_km(elapsed_sec.max(0) as u32, distance_m, speed_ms) as i32
}

#[no_mangle]
pub extern "C" fn Java_com_kikoday_app_kikoday_BalayRunService_nativeCoreApiLevel(
    _env: *mut c_void,
    _clazz: *mut c_void,
) -> i32 {
    13
}

// =========================================================================
// UNIT TESTS
// =========================================================================

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn haversine_and_gps_filter_suppress_jitter_and_spikes() {
        let mut f = GpsFilter::new(ActivityMode::Run);
        // Coarse reading rejected
        let r0 = f.push(GeoPoint { lat: -6.2, lng: 106.8, accuracy_m: 60.0, timestamp_ms: 0, speed_ms: 0.0 });
        assert!(!r0.accepted);

        // Initial lock accepted
        let r1 = f.push(GeoPoint { lat: -6.20000, lng: 106.80000, accuracy_m: 4.0, timestamp_ms: 1000, speed_ms: 0.0 });
        assert!(r1.accepted);
        assert_eq!(r1.total_m, 0.0);

        // Tiny standing drift (~0.5m) ignored
        let r2 = f.push(GeoPoint { lat: -6.200004, lng: 106.80000, accuracy_m: 4.0, timestamp_ms: 2000, speed_ms: 0.0 });
        assert!(!r2.accepted);

        // Real 15m run step accepted (~15m north in 5s = 3 m/s)
        let r3 = f.push(GeoPoint { lat: -6.19986, lng: 106.80000, accuracy_m: 5.0, timestamp_ms: 6000, speed_ms: 3.0 });
        assert!(r3.accepted);
        assert!(r3.delta_m > 14.0 && r3.delta_m < 17.0);

        // Impossible teleport spike rejected
        let r4 = f.push(GeoPoint { lat: -6.21000, lng: 106.80000, accuracy_m: 5.0, timestamp_ms: 7000, speed_ms: 0.0 });
        assert!(!r4.accepted);
    }

    #[test]
    fn route_simplifier_compacts_collinear_points() {
        let line = vec![
            (-6.2000, 106.8000),
            (-6.2005, 106.8000),
            (-6.2010, 106.8000),
            (-6.2015, 106.8000),
            (-6.2015, 106.8010),
        ];
        let out = simplify_route(&line, 3.0);
        assert_eq!(out.len(), 3);
    }

    #[test]
    fn nutrition_detects_boba_high_sugar_and_warnings() {
        let n = analyze_nutrition_text("Nasi goreng ayam + boba brown sugar");
        assert!(n.sugar_g >= 30);
        assert_eq!(n.glycemic_level, "tinggi");
        assert!(!n.sugar_warning.is_empty());
        assert_eq!(sugar_status(n.sugar_g, 25), "berlebih");
    }

    #[test]
    fn calendar_repeat_rules_match_iso_weekdays() {
        assert_eq!(format_repeat_label("1,2,3,4,5"), "Sen–Jum");
        assert_eq!(format_repeat_label("1,2,3,4,5,6,7"), "Setiap hari");
        assert!(event_occurs_on("2026-12-21", "1,3,5", "2026-12-25", 5));
        assert!(!event_occurs_on("2026-12-21", "1,3,5", "2026-12-26", 6));
        assert!(!event_occurs_on("2026-12-21", "1,3,5", "2026-12-18", 5));
    }

    #[test]
    fn bot_command_parser_extracts_actions_and_km() {
        assert!(mentions_bot("halo @balay rekap"));
        let r = parse_bot_command("@balay ajak lari 5 km sore", true);
        assert_eq!(r.action, BotActionKind::AddRun);
        assert!((r.target_km - 5.0).abs() < 0.01);

        let w = parse_bot_command("@balay minum 2 gelas air putih", false);
        assert_eq!(w.action, BotActionKind::AddWater);
        assert_eq!(w.water_glasses, 2);
    }
}
