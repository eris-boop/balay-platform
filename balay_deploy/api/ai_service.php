<?php
if (basename($_SERVER['SCRIPT_FILENAME'] ?? '') === 'ai_service.php') {
    http_response_code(403);
    exit('Forbidden');
}

function balay_coach_name(string $coachId): string {
    $map = [
        'kiko'   => 'KIKO',
        'stella' => 'STELLA',
        'wendy'  => 'WENDY',
        'emily'  => 'EMILY',
    ];
    return $map[strtolower($coachId)] ?? 'KIKO';
}

function balay_mentions_bot(string $text): bool {
    return (bool) preg_match('/@(balay|kiko|stella|wendy|emily|bot)\b/i', $text);
}

/**
 * Calls the custom OpenAI-compatible Lucif AI endpoint server-side
 * and asks for a compact JSON reply with optional side-effect action.
 */
function balay_call_lucif_ai(array $cfg, array $user, string $prompt, string $context, bool $isGroup): ?array {
    $base = rtrim($cfg['ai_base_url'] ?? '', '/');
    $key  = trim($cfg['ai_api_key'] ?? '');
    $model = $cfg['ai_model'] ?? 'lucif-flash';
    if ($base === '' || $key === '') {
        return null;
    }

    $coach = balay_coach_name($user['coach_id'] ?? 'kiko');
    $system =
        "Kamu adalah {$coach}, maskot asisten AI pintar & ceria di aplikasi Android 'Balay'. " .
        "Bahasa Indonesia santai, singkat (maks 2-3 kalimat), hangat, membantu. " .
        ($isGroup ? "Kamu sedang ditag di dalam GRUP chat bersama teman-teman. " : "Kamu sedang chat 1-on-1 dengan pengguna. ") .
        "Konteks hari ini: {$context}\n" .
        "WAJIB balas JSON VALID saja (tanpa markdown code fence) dengan format:\n" .
        '{"reply":"pesan ramah","action":"none|log_meal|add_note|add_run|add_water|summary|meal_schedule",' .
        '"meal":{"type":"sarapan|siang|camilan|malam","name":"","calories":450},' .
        '"note":{"title":"","time_label":"","category":"harian|kerja|belanja|kesehatan","important":false},' .
        '"run":{"title":"Lari Sore","day_label":"Hari ini","time_label":"17:00","target_km":4.0,"location":"Taman Kota"},' .
        '"water_glasses":0}';

    $payload = json_encode([
        'model' => $model,
        'messages' => [
            ['role' => 'system', 'content' => $system],
            ['role' => 'user', 'content' => $prompt],
        ],
        'temperature' => 0.55,
        'max_tokens' => 380,
    ]);

    $ch = curl_init($base . '/chat/completions');
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_POST => true,
        CURLOPT_HTTPHEADER => [
            'Content-Type: application/json',
            'Authorization: Bearer ' . $key,
        ],
        CURLOPT_POSTFIELDS => $payload,
        CURLOPT_TIMEOUT => 22,
        CURLOPT_CONNECTTIMEOUT => 8,
    ]);
    $raw = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);

    if (!$raw || $code < 200 || $code >= 300) {
        return null;
    }

    $data = json_decode($raw, true);
    $content = trim((string) ($data['choices'][0]['message']['content'] ?? ''));
    if ($content === '') {
        return null;
    }

    // Strip optional ```json ... ``` wrapper
    $clean = preg_replace('/^```(?:json)?\s*|\s*```$/is', '', $content);
    $parsed = json_decode($clean, true);
    if (is_array($parsed) && isset($parsed['reply'])) {
        return $parsed;
    }

    // Try extracting embedded JSON object
    if (preg_match('/\{[\s\S]*\}/', $clean, $m)) {
        $parsed2 = json_decode($m[0], true);
        if (is_array($parsed2) && isset($parsed2['reply'])) {
            return $parsed2;
        }
    }

    return [
        'reply' => $content,
        'action' => 'none',
    ];
}

/**
 * Reliable fallback parser when AI endpoint is slow/unreachable.
 */
function balay_fallback_action(string $prompt, bool $isGroup, string $coach): array {
    $clean = trim(preg_replace('/@(balay|kiko|stella|wendy|emily|bot)\b/i', '', $prompt));
    $l = mb_strtolower($clean);
    $time = null;
    if (preg_match('/\b([01]?\d|2[0-3])[:.]([0-5]\d)\b/', $clean, $tm)) {
        $time = str_pad($tm[1], 2, '0', STR_PAD_LEFT) . ':' . $tm[2];
    }
    $km = 4.0;
    if (preg_match('/(\d+(?:[.,]\d+)?)\s*(?:km|kilo)\b/i', $clean, $kmM)) {
        $km = (float) str_replace(',', '.', $kmM[1]);
    }

    if (preg_match('/rekap|summary|ringkasan|status|laporan/', $l)) {
        return ['reply' => "Ini rekap aktivitas hari ini biar makin semangat!", 'action' => 'summary'];
    }
    if (preg_match('/jadwal makan|kapan makan|jam makan/', $l)) {
        return ['reply' => "Ini jadwal makan harian kamu ya!", 'action' => 'meal_schedule'];
    }
    if (preg_match('/ajak lari|lari bareng|poll lari/', $l) || ($isGroup && preg_match('/\blari\b|jogging/', $l))) {
        return [
            'reply' => "Gaspol! Polling lari bareng sudah {$coach} buatin. Tap Ikut! ya!",
            'action' => 'add_run',
            'run' => [
                'title' => $isGroup ? 'Lari Bareng Grup' : 'Sesi Lari Baru',
                'day_label' => str_contains($l, 'besok') ? 'Besok' : 'Hari ini',
                'time_label' => $time ?? '17:00',
                'target_km' => $km,
                'location' => str_contains($l, 'gbk') ? 'GBK Loop' : 'Taman Kota',
            ],
        ];
    }
    if (preg_match('/sudah makan|udah makan|habis makan|sarapan|nyemil|makan /', $l)) {
        $food = trim(preg_replace('/\b(aku|saya|gue|gw|sudah|udah|baru|habis|tolong|catat|makan|pagi|siang|malam|tadi|dong|ya|nih)\b/i', '', $clean));
        if (mb_strlen($food) < 2) $food = 'Makanan harian';
        $type = str_contains($l, 'sarapan') || str_contains($l, 'pagi') ? 'sarapan'
            : (str_contains($l, 'camil') || str_contains($l, 'nyemil') ? 'camilan'
            : (str_contains($l, 'malam') ? 'malam' : 'siang'));
        return [
            'reply' => "Noted! {$food} sudah masuk hitungan makan hari ini!",
            'action' => 'log_meal',
            'meal' => ['type' => $type, 'name' => ucfirst($food), 'calories' => $type === 'camilan' ? 200 : 520],
        ];
    }
    if (preg_match('/minum|air putih|gelas/', $l)) {
        $qty = 1;
        if (preg_match('/(\d+)\s*(?:gelas|cup)/i', $l, $gm)) $qty = max(1, min(10, (int) $gm[1]));
        return ['reply' => "Mantap! +{$qty} gelas air putih sudah dicatat!", 'action' => 'add_water', 'water_glasses' => $qty];
    }
    if (preg_match('/\blari\b|jogging/', $l)) {
        return [
            'reply' => "Siap! Jadwal lari {$km} km sudah ditambahkan!",
            'action' => 'add_run',
            'run' => [
                'title' => 'Lari Terjadwal',
                'day_label' => str_contains($l, 'besok') ? 'Besok' : 'Hari ini',
                'time_label' => $time ?? '17:00',
                'target_km' => $km,
                'location' => 'Taman Kota',
            ],
        ];
    }
    if (preg_match('/catat|note|tambah|ingetin|ingatkan|beli|tugas/', $l)) {
        $task = trim(preg_replace('/\b(tolong|bantu|catat|note|tambah|ingetin|ingatkan|jam|dong|ya|hari ini)\b/i', '', preg_replace('/\b([01]?\d|2[0-3])[:.]([0-5]\d)\b/', '', $clean)));
        if (mb_strlen($task) < 2) $task = 'Catatan dari ' . $coach;
        $cat = preg_match('/beli|belanja|buah/', $l) ? 'belanja'
            : (preg_match('/kerja|tugas|meeting|kuliah/', $l) ? 'kerja'
            : (preg_match('/vitamin|obat|sehat/', $l) ? 'kesehatan' : 'harian'));
        return [
            'reply' => "Beres! Catatan \"{$task}\" sudah tersimpan!",
            'action' => 'add_note',
            'note' => [
                'title' => ucfirst($task),
                'time_label' => $time ?? '',
                'category' => $cat,
                'important' => str_contains($l, 'penting'),
            ],
        ];
    }

    return [
        'reply' => "Siap! Aku {$coach} siap bantu. Coba bilang \"sudah makan nasi goreng\", \"catat jam 16:30 beli buah\", \"ajak lari 17:00 5 km\", atau \"rekap hari ini\"!",
        'action' => 'none',
    ];
}

/**
 * Language tutor endpoint (English / German / Japanese / Mandarin) via custom AI endpoint.
 * Never exposes vendor/model names to the client.
 */
function balay_call_language_tutor(array $cfg, string $langCode, int $level, string $prompt, string $mode = 'chat'): array {
    $langNames = [
        'en' => 'Bahasa Inggris (English)',
        'de' => 'Bahasa Jerman (Deutsch)',
        'ja' => 'Bahasa Jepang (日本語, sertakan hiragana/kanji + romaji)',
        'zh' => 'Bahasa Mandarin (中文, sertakan hanzi + pinyin bernada)',
    ];
    $langLabel = $langNames[$langCode] ?? 'Bahasa Inggris';
    $base = rtrim($cfg['ai_base_url'] ?? '', '/');
    $key  = trim($cfg['ai_api_key'] ?? '');
    $model = $cfg['ai_model'] ?? 'lucif-flash';

    if ($base !== '' && $key !== '') {
        if ($mode === 'quiz') {
            $system = "Kamu tutor {$langLabel} level {$level} untuk pelajar Indonesia. " .
                "Buat 1 soal pilihan ganda singkat dan seru. WAJIB balas JSON valid saja:\n" .
                '{"question":"...","options":["A","B","C","D"],"answerIndex":0,"pronunciation":"...","explanation":"penjelasan singkat Indonesia"}';
        } else {
            $system = "Kamu adalah Tutor Balay untuk {$langLabel} (Level pengguna: {$level}). " .
                "Jawab singkat, jelas, ramah untuk penutur Indonesia: beri contoh kalimat dalam {$langLabel}, " .
                "cara baca/romaji/pinyin jika Jepang/Mandarin, dan artinya dalam Bahasa Indonesia. " .
                "Jika pengguna menulis kalimat, koreksi dengan lembut & beri versi natural. Maks 4 baris.";
        }

        $ch = curl_init($base . '/chat/completions');
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_POST => true,
            CURLOPT_HTTPHEADER => [
                'Content-Type: application/json',
                'Authorization: Bearer ' . $key,
            ],
            CURLOPT_POSTFIELDS => json_encode([
                'model' => $model,
                'messages' => [
                    ['role' => 'system', 'content' => $system],
                    ['role' => 'user', 'content' => $prompt],
                ],
                'temperature' => 0.6,
                'max_tokens' => 420,
            ]),
            CURLOPT_TIMEOUT => 22,
            CURLOPT_CONNECTTIMEOUT => 8,
        ]);
        $raw = curl_exec($ch);
        $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($raw && $code >= 200 && $code < 300) {
            $data = json_decode($raw, true);
            $content = trim((string) ($data['choices'][0]['message']['content'] ?? ''));
            if ($content !== '') {
                if ($mode === 'quiz') {
                    $clean = preg_replace('/^```(?:json)?\s*|\s*```$/is', '', $content);
                    $parsed = json_decode($clean, true);
                    if (!is_array($parsed) && preg_match('/\{[\s\S]*\}/', $clean, $m)) {
                        $parsed = json_decode($m[0], true);
                    }
                    if (is_array($parsed) && !empty($parsed['question']) && !empty($parsed['options'])) {
                        return ['ok' => true, 'quiz' => $parsed];
                    }
                }
                return ['ok' => true, 'reply' => $content];
            }
        }
    }

    return [
        'ok' => true,
        'reply' => "Latihan {$langLabel} Level {$level}: Coba ulangi salam & perkenalkan dirimu dalam 1 kalimat, lalu kirim ke sini buat aku koreksi!",
    ];
}

/**
 * Analyzes ANY free-text Indonesian food/drink description and returns structured macros
 * including calories, carbs, SUGAR (g), protein, fat, fiber, sodium (mg), glycemic level,
 * healthScore, sugarWarning, itemized breakdown, and tip. Server-side only.
 */
function balay_analyze_meal_nutrition(array $cfg, string $foodText): array {
    $base = rtrim($cfg['ai_base_url'] ?? '', '/');
    $key  = trim($cfg['ai_api_key'] ?? '');
    $model = $cfg['ai_model'] ?? 'lucif-flash';

    if ($base !== '' && $key !== '') {
        $system = "Kamu adalah ahli gizi Indonesia yang ramah, teliti, dan akurat. " .
            "Hitung perkiraan total nutrisi dari semua makanan/minuman yang ditulis pengguna, " .
            "TERMASUK kandungan GULA (sugar_g) dan NATRIUM/GARAM (sodium_mg) serta level glikemik. " .
            "WAJIB balas JSON VALID saja (tanpa markdown code fence):\n" .
            '{"name":"ringkasan nama makanan rapi","type":"sarapan|siang|camilan|malam",' .
            '"calories":550,"carbs_g":65,"sugar_g":18,"protein_g":22,"fat_g":18,"fiber_g":4,"sodium_mg":620,' .
            '"glycemic_level":"rendah|sedang|tinggi","health_score":7,' .
            '"sugar_warning":"peringatan singkat bila gula tinggi atau kosong bila aman",' .
            '"items":[{"label":"Nasi putih 1 porsi","calories":200,"carbs_g":44,"sugar_g":0}],' .
            '"tip":"1 saran gizi singkat ramah bahasa Indonesia"}';

        $ch = curl_init($base . '/chat/completions');
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_POST => true,
            CURLOPT_HTTPHEADER => [
                'Content-Type: application/json',
                'Authorization: Bearer ' . $key,
            ],
            CURLOPT_POSTFIELDS => json_encode([
                'model' => $model,
                'messages' => [
                    ['role' => 'system', 'content' => $system],
                    ['role' => 'user', 'content' => $foodText],
                ],
                'temperature' => 0.28,
                'max_tokens' => 540,
            ]),
            CURLOPT_TIMEOUT => 22,
            CURLOPT_CONNECTTIMEOUT => 8,
        ]);
        $raw = curl_exec($ch);
        $code = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($raw && $code >= 200 && $code < 300) {
            $data = json_decode($raw, true);
            $content = trim((string) ($data['choices'][0]['message']['content'] ?? ''));
            $clean = preg_replace('/^```(?:json)?\s*|\s*```$/is', '', $content);
            $parsed = json_decode($clean, true);
            if (!is_array($parsed) && preg_match('/\{[\s\S]*\}/', $clean, $m)) {
                $parsed = json_decode($m[0], true);
            }
            if (is_array($parsed) && isset($parsed['calories'])) {
                $sugar = max(0, min(300, (int) ($parsed['sugar_g'] ?? 0)));
                $gly = strtolower(trim((string) ($parsed['glycemic_level'] ?? 'sedang')));
                if (!in_array($gly, ['rendah', 'sedang', 'tinggi'], true)) $gly = $sugar >= 16 ? 'tinggi' : ($sugar >= 7 ? 'sedang' : 'rendah');
                $warn = trim((string) ($parsed['sugar_warning'] ?? ''));
                if ($warn === '' && $sugar >= 18) {
                    $warn = "Gula cukup tinggi (~" . round($sugar / 4.2, 1) . " sdt). Imbangi air putih!";
                }
                return [
                    'ok' => true,
                    'nutrition' => [
                        'name' => trim((string) ($parsed['name'] ?? $foodText)),
                        'type' => in_array($parsed['type'] ?? '', ['sarapan', 'siang', 'camilan', 'malam'], true) ? $parsed['type'] : 'siang',
                        'calories' => max(10, min(5000, (int) ($parsed['calories'] ?? 450))),
                        'carbsG' => max(0, min(800, (int) ($parsed['carbs_g'] ?? 55))),
                        'sugarG' => $sugar,
                        'proteinG' => max(0, min(400, (int) ($parsed['protein_g'] ?? 18))),
                        'fatG' => max(0, min(400, (int) ($parsed['fat_g'] ?? 15))),
                        'fiberG' => max(0, min(150, (int) ($parsed['fiber_g'] ?? 4))),
                        'sodiumMg' => max(0, min(6000, (int) ($parsed['sodium_mg'] ?? 480))),
                        'glycemicLevel' => $gly,
                        'healthScore' => max(1, min(10, (int) ($parsed['health_score'] ?? 7))),
                        'sugarWarning' => $warn,
                        'items' => is_array($parsed['items'] ?? null) ? $parsed['items'] : [],
                        'tip' => trim((string) ($parsed['tip'] ?? 'Imbangi dengan air putih & sayur ya!')),
                    ],
                ];
            }
        }
    }

    // Reliable fallback estimator with Indonesian sugar & sodium awareness
    $l = mb_strtolower($foodText);
    $cal = 280; $carb = 34; $sugar = 3; $pro = 12; $fat = 9; $fib = 2; $sodium = 320; $score = 7;
    if (preg_match('/nasi|mie|kwetiau|bihun|roti|kentang|pasta/', $l)) { $cal += 200; $carb += 42; $sodium += 210; }
    if (preg_match('/ayam|ikan|telur|daging|rendang|sate|tempe|tahu|bakso/', $l)) { $cal += 160; $pro += 20; $fat += 8; $sodium += 260; }
    if (preg_match('/goreng|padang|soto|seblak|instan|keripik/', $l)) { $fat += 10; $sodium += 420; $score -= 1; }
    if (preg_match('/es teh|teh manis/', $l)) { $cal += 90; $carb += 22; $sugar += 19; $score -= 1; }
    if (preg_match('/boba|brown sugar|thai tea|milk tea/', $l)) { $cal += 240; $carb += 46; $sugar += 34; $score -= 2; }
    if (preg_match('/kopi susu|latte|caramel|frappe/', $l)) { $cal += 150; $carb += 20; $sugar += 16; $fat += 4; }
    if (preg_match('/soda|cola|sirup|jus manis|donat|kue|cake|martabak|cokelat|es krim/', $l)) { $cal += 190; $carb += 34; $sugar += 26; $score -= 2; }
    if (preg_match('/sayur|salad|buah|apel|pisang|alpukat|brokoli|bayam/', $l)) { $fib += 5; $sugar += 5; $score += 2; }
    if (preg_match('/tawar|tanpa gula|zero|air putih/', $l)) { $sugar = max(0, $sugar - 15); $score += 1; }
    $score = max(1, min(10, $score));
    $gly = $sugar >= 18 ? 'tinggi' : ($sugar >= 8 ? 'sedang' : 'rendah');
    $warn = $sugar >= 18 ? "Gula cukup tinggi (~" . round($sugar / 4.2, 1) . " sdt). Kurangi minuman manis hari ini!" : '';
    return [
        'ok' => true,
        'nutrition' => [
            'name' => ucfirst(trim($foodText)),
            'type' => preg_match('/es teh|boba|kopi|donat|kue|pisang|buah/', $l) && !preg_match('/nasi|mie|bakso|ayam|soto/', $l) ? 'camilan' : 'siang',
            'calories' => $cal,
            'carbsG' => $carb,
            'sugarG' => $sugar,
            'proteinG' => $pro,
            'fatG' => $fat,
            'fiberG' => $fib,
            'sodiumMg' => $sodium,
            'glycemicLevel' => $gly,
            'healthScore' => $score,
            'sugarWarning' => $warn,
            'items' => [],
            'tip' => $sugar >= 18
                ? 'Trik sehat: imbangi dengan 2 gelas air putih & jalan kaki 10 menit setelah makan.'
                : 'Perkiraan otomatis tersimpan. Tambahkan sayur & cukup air putih ya!',
        ],
    ];
}
