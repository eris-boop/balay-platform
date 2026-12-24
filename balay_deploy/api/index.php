<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');

if (($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

$cfg = require __DIR__ . '/config.php';
require_once __DIR__ . '/schema.php';
require_once __DIR__ . '/ai_service.php';

function json_out(array $data, int $code = 200): void
{
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function get_json_body(): array
{
    $raw = file_get_contents('php://input');
    if (!$raw)
        return [];
    $d = json_decode($raw, true);
    return is_array($d) ? $d : [];
}

function get_bearer_token(): string
{
    $hdr = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if (function_exists('getallheaders')) {
        foreach (getallheaders() as $k => $v) {
            if (strtolower($k) === 'authorization') {
                $hdr = $v;
                break;
            }
        }
    }
    if (preg_match('/Bearer\s+([A-Za-z0-9._-]+)/i', $hdr, $m)) {
        return $m[1];
    }
    return '';
}

function today_key(): string
{
    return date('Y-m-d');
}

function connect_db(array $cfg): PDO
{
    $dsn = sprintf(
        'mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4',
        $cfg['db_host'],
        (int) $cfg['db_port'],
        $cfg['db_name']
    );
    return new PDO($dsn, $cfg['db_user'], $cfg['db_pass'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
}

function format_user(array $u): array
{
    return [
        'id' => (int) $u['id'],
        'username' => $u['username'],
        'email' => $u['email'],
        'displayName' => $u['display_name'],
        'phone' => $u['phone'] ?? '',
        'statusText' => $u['status_text'] ?? 'Aktif di Balay!',
        'avatarColor' => $u['avatar_color'] ?? '#98DCF5',
        'coachId' => $u['coach_id'] ?? 'kiko',
        'mealTarget' => (int) ($u['meal_target'] ?? 3),
        'waterTarget' => (int) ($u['water_target'] ?? 8),
        'sugarTarget' => (int) ($u['sugar_target'] ?? 25),
        'mealReminder' => (bool) ($u['meal_reminder'] ?? 1),
        'runReminder' => (bool) ($u['run_reminder'] ?? 1),
        'botAutoJoin' => (bool) ($u['bot_auto_join'] ?? 1),
        'xp' => (int) ($u['xp'] ?? 100),
        'streakDays' => (int) ($u['streak_days'] ?? 1),
        'online' => !empty($u['last_seen']) && (time() - strtotime((string) $u['last_seen'])) < 180,
    ];
}

function require_auth(PDO $pdo): array
{
    $tok = get_bearer_token();
    if ($tok === '') {
        json_out(['ok' => false, 'error' => 'Silakan login terlebih dahulu.'], 401);
    }
    $stmt = $pdo->prepare(
        'SELECT u.* FROM sessions s JOIN users u ON u.id = s.user_id
         WHERE s.token = ? AND s.expires_at > NOW() LIMIT 1'
    );
    $stmt->execute([$tok]);
    $u = $stmt->fetch();
    if (!$u) {
        json_out(['ok' => false, 'error' => 'Sesi login berakhir. Silakan masuk ulang.'], 401);
    }
    $pdo->prepare('UPDATE users SET last_seen = NOW() WHERE id = ?')->execute([(int) $u['id']]);
    return $u;
}

function create_session(PDO $pdo, int $userId): string
{
    $tok = bin2hex(random_bytes(32));
    $exp = date('Y-m-d H:i:s', time() + 60 * 60 * 24 * 60); // 60 days
    $pdo->prepare('INSERT INTO sessions (token, user_id, expires_at) VALUES (?, ?, ?)')
        ->execute([$tok, $userId, $exp]);
    return $tok;
}

function seed_new_user_defaults(PDO $pdo, int $userId, string $displayName, string $coachId): void
{
    $slots = [
        ['sarapan', '07:30', 'Oatmeal / roti telur & buah'],
        ['siang', '12:30', 'Nasi merah, ayam & sayur'],
        ['camilan', '15:30', 'Pisang / yogurt & air putih'],
        ['malam', '19:30', 'Sup bening / tahu tempe'],
    ];
    $st = $pdo->prepare(
        'INSERT IGNORE INTO user_meal_slots (user_id, type, time_label, menu_hint, enabled) VALUES (?, ?, ?, ?, 1)'
    );
    foreach ($slots as $s) {
        $st->execute([$userId, $s[0], $s[1], $s[2]]);
    }

    $pdo->prepare(
        'INSERT INTO user_notes (user_id, title, detail, time_label, category, done, important) VALUES (?, ?, ?, ?, ?, 0, 1)'
    )->execute([
                $userId,
                'Coba chat @balay atau tambah teman!',
                'Cari @username temanmu di tab Obrolan biar bisa bikin grup bareng',
                '09:00',
                'harian',
            ]);

    $pdo->prepare(
        'INSERT INTO user_runs (user_id, title, day_label, time_label, target_km, target_minutes, location) VALUES (?, ?, ?, ?, ?, ?, ?)'
    )->execute([$userId, 'Lari Sore Santai', 'Hari ini', '17:00', 3.5, 25, 'Taman Kota']);

    $coach = balay_coach_name($coachId);
    $welcomeCard = json_encode([
        'kind' => 'plan',
        'title' => 'SELAMAT DATANG',
        'subtitle' => 'Akun Balay Cloud aktif & tersinkron!',
        'badge' => 'ONLINE',
        'lines' => [
            '1. Catat makan: "aku sudah makan nasi goreng"',
            '2. Tambah catatan: "catat jam 16:30 beli buah"',
            '3. Jadwal lari: "lari 17:00 5 km"',
            '4. Ajak teman di tab Obrolan pakai @username',
        ],
    ], JSON_UNESCAPED_UNICODE);

    $pdo->prepare(
        'INSERT INTO bot_messages (user_id, sender_is_bot, sender_name, text, card_json) VALUES (?, 1, ?, ?, ?)'
    )->execute([
                $userId,
                $coach,
                "Halo {$displayName}! Aku {$coach}, asisten harian Balay kamu. Mau catat makan, jadwal lari, atau bikin catatan hari ini?",
                $welcomeCard,
            ]);
}

function build_user_context(PDO $pdo, array $u): array
{
    $uid = (int) $u['id'];
    $dk = today_key();

    $meals = $pdo->prepare('SELECT * FROM user_meal_logs WHERE user_id = ? AND DATE(logged_at) = ? ORDER BY logged_at DESC');
    $meals->execute([$uid, $dk]);
    $mealRows = $meals->fetchAll();
    $mealCount = count($mealRows);
    $totalCal = array_sum(array_map(fn($r) => (int) $r['calories'], $mealRows));

    $wStmt = $pdo->prepare('SELECT glasses FROM user_water WHERE user_id = ? AND day_key = ?');
    $wStmt->execute([$uid, $dk]);
    $water = (int) ($wStmt->fetchColumn() ?: 0);

    $nStmt = $pdo->prepare('SELECT title, done, time_label FROM user_notes WHERE user_id = ? ORDER BY id DESC LIMIT 12');
    $nStmt->execute([$uid]);
    $noteRows = $nStmt->fetchAll();
    $notesDone = count(array_filter($noteRows, fn($r) => (int) $r['done'] === 1));

    $rStmt = $pdo->prepare('SELECT title, day_label, time_label, target_km, completed FROM user_runs WHERE user_id = ? AND completed = 0 ORDER BY id DESC LIMIT 3');
    $rStmt->execute([$uid]);
    $nextRun = $rStmt->fetch();

    $summary = sprintf(
        'Nama: %s. Makan hari ini: %d/%d kali (%d kkal). Air: %d/%d gelas. Catatan selesai: %d/%d. %s',
        $u['display_name'],
        $mealCount,
        (int) $u['meal_target'],
        $totalCal,
        $water,
        (int) $u['water_target'],
        $notesDone,
        count($noteRows),
        $nextRun ? "Lari berikutnya: {$nextRun['day_label']} {$nextRun['time_label']} ({$nextRun['target_km']} km)." : 'Belum ada jadwal lari.'
    );

    return [
        'summary' => $summary,
        'mealCount' => $mealCount,
        'totalCal' => $totalCal,
        'water' => $water,
        'notesDone' => $notesDone,
        'notesTotal' => count($noteRows),
        'nextRun' => $nextRun,
    ];
}

function execute_bot_action(PDO $pdo, array $cfg, array $user, string $prompt, bool $isGroup): array
{
    $uid = (int) $user['id'];
    $coach = balay_coach_name($user['coach_id'] ?? 'kiko');
    $ctx = build_user_context($pdo, $user);

    $ai = balay_call_lucif_ai($cfg, $user, $prompt, $ctx['summary'], $isGroup);
    $usedAi = $ai !== null;
    if (!$ai) {
        $ai = balay_fallback_action($prompt, $isGroup, $coach);
    }

    $action = (string) ($ai['action'] ?? 'none');
    $replyText = trim((string) ($ai['reply'] ?? 'Siap, aku sudah catat!'));
    $card = null;
    $xpGain = 0;

    if ($action === 'log_meal' && is_array($ai['meal'] ?? null)) {
        $m = $ai['meal'];
        $type = in_array($m['type'] ?? '', ['sarapan', 'siang', 'camilan', 'malam'], true) ? $m['type'] : 'siang';
        $name = trim((string) ($m['name'] ?? '')) ?: ucfirst($type);
        $cal = max(50, min(3000, (int) ($m['calories'] ?? 450)));
        $pdo->prepare('INSERT INTO user_meal_logs (user_id, type, name, calories) VALUES (?, ?, ?, ?)')
            ->execute([$uid, $type, $name, $cal]);
        $newCount = $ctx['mealCount'] + 1;
        $xpGain = 15;
        $card = [
            'kind' => 'mealLogged',
            'title' => 'MAKAN TERCATAT +1',
            'subtitle' => ucfirst($type) . ' • ' . $name,
            'badge' => "~{$cal} kkal",
            'lines' => ["Total hari ini: {$newCount} / {$user['meal_target']} kali makan"],
        ];
    } elseif ($action === 'add_note' && is_array($ai['note'] ?? null)) {
        $n = $ai['note'];
        $title = trim((string) ($n['title'] ?? '')) ?: 'Catatan baru';
        $tl = trim((string) ($n['time_label'] ?? ''));
        $cat = in_array($n['category'] ?? '', ['harian', 'kerja', 'belanja', 'kesehatan'], true) ? $n['category'] : 'harian';
        $imp = !empty($n['important']) ? 1 : 0;
        $pdo->prepare('INSERT INTO user_notes (user_id, title, detail, time_label, category, done, important) VALUES (?, ?, ?, ?, ?, 0, ?)')
            ->execute([$uid, $title, 'Ditambahkan oleh ' . $coach, $tl, $cat, $imp]);
        $xpGain = 10;
        $card = [
            'kind' => 'noteAdded',
            'title' => 'CATATAN TERSIMPAN',
            'subtitle' => $tl !== '' ? "{$title} • Jam {$tl}" : $title,
            'badge' => strtoupper($cat),
        ];
    } elseif ($action === 'add_run' && is_array($ai['run'] ?? null)) {
        $r = $ai['run'];
        $title = trim((string) ($r['title'] ?? '')) ?: ($isGroup ? 'Lari Bareng Grup' : 'Sesi Lari Baru');
        $day = trim((string) ($r['day_label'] ?? 'Hari ini')) ?: 'Hari ini';
        $tl = trim((string) ($r['time_label'] ?? '17:00')) ?: '17:00';
        $km = max(0.5, min(50.0, (float) ($r['target_km'] ?? 4.0)));
        $loc = trim((string) ($r['location'] ?? 'Taman Kota')) ?: 'Taman Kota';
        $mins = max(10, min(240, (int) round($km * 7.5)));
        $pdo->prepare('INSERT INTO user_runs (user_id, title, day_label, time_label, target_km, target_minutes, location) VALUES (?, ?, ?, ?, ?, ?, ?)')
            ->execute([$uid, $title, $day, $tl, $km, $mins, $loc]);
        $xpGain = 15;
        $card = [
            'kind' => $isGroup ? 'runPoll' : 'runAdded',
            'title' => $isGroup ? 'AJAK LARI BARENG' : 'JADWAL LARI BARU',
            'subtitle' => "{$day} • {$tl} • {$km} km ({$loc})",
            'badge' => $isGroup ? 'RSVP' : 'LARI',
            'linkedTime' => $tl,
            'linkedKm' => $km,
            'pollJoinedIds' => $isGroup ? [(string) $uid] : [],
        ];
    } elseif ($action === 'add_water') {
        $qty = max(1, min(10, (int) ($ai['water_glasses'] ?? 1)));
        $dk = today_key();
        $newW = min(20, $ctx['water'] + $qty);
        $pdo->prepare('INSERT INTO user_water (user_id, day_key, glasses) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE glasses = ?')
            ->execute([$uid, $dk, $newW, $newW]);
        $xpGain = 5;
        $card = [
            'kind' => 'mealLogged',
            'title' => "HIDRASI +{$qty} GELAS",
            'subtitle' => 'Progres air putih hari ini',
            'badge' => "{$newW}/{$user['water_target']}",
        ];
    } elseif ($action === 'summary') {
        $nr = $ctx['nextRun'];
        $lines = [
            "Makan: {$ctx['mealCount']} / {$user['meal_target']} kali ({$ctx['totalCal']} kkal)",
            "Air putih: {$ctx['water']} / {$user['water_target']} gelas",
            "Catatan selesai: {$ctx['notesDone']} / {$ctx['notesTotal']}",
        ];
        if ($nr)
            $lines[] = "Lari berikutnya: {$nr['day_label']} {$nr['time_label']} ({$nr['target_km']} km)";
        $card = [
            'kind' => 'summary',
            'title' => 'REKAP HARI INI',
            'subtitle' => "Update oleh {$coach}",
            'badge' => "{$ctx['notesDone']}/{$ctx['notesTotal']} NOTE",
            'lines' => $lines,
        ];
    } elseif ($action === 'meal_schedule') {
        $st = $pdo->prepare('SELECT * FROM user_meal_slots WHERE user_id = ? ORDER BY time_label ASC');
        $st->execute([$uid]);
        $lines = [];
        foreach ($st->fetchAll() as $s) {
            $lines[] = "{$s['time_label']} • " . ucfirst($s['type']) . " ({$s['menu_hint']})";
        }
        $card = [
            'kind' => 'plan',
            'title' => 'JADWAL MAKAN',
            'subtitle' => "Sudah makan {$ctx['mealCount']} / {$user['meal_target']} kali",
            'badge' => "{$ctx['mealCount']}/{$user['meal_target']}",
            'lines' => $lines,
        ];
    }

    if ($xpGain > 0) {
        $pdo->prepare('UPDATE users SET xp = xp + ? WHERE id = ?')->execute([$xpGain, $uid]);
    }

    return [
        'reply' => $replyText,
        'card' => $card,
        'xpGain' => $xpGain,
        'coachName' => $coach,
        'usedAi' => $usedAi,
    ];
}

function fetch_threads_for_user(PDO $pdo, int $uid): array
{
    $st = $pdo->prepare(
        'SELECT t.*, tm.last_read_msg_id
         FROM thread_members tm
         JOIN threads t ON t.id = tm.thread_id
         WHERE tm.user_id = ?
         ORDER BY t.id DESC'
    );
    $st->execute([$uid]);
    $rows = $st->fetchAll();

    $out = [];
    foreach ($rows as $t) {
        $tid = (int) $t['id'];
        $mSt = $pdo->prepare(
            'SELECT u.id, u.username, u.display_name, u.avatar_color, u.phone, u.status_text, u.last_seen
             FROM thread_members tm JOIN users u ON u.id = tm.user_id
             WHERE tm.thread_id = ?'
        );
        $mSt->execute([$tid]);
        $members = [];
        $otherUser = null;
        foreach ($mSt->fetchAll() as $m) {
            $online = !empty($m['last_seen']) && (time() - strtotime((string) $m['last_seen'])) < 180;
            $item = [
                'id' => (int) $m['id'],
                'username' => $m['username'],
                'displayName' => $m['display_name'],
                'avatarColor' => $m['avatar_color'],
                'phone' => $m['phone'] ?? '',
                'statusText' => $m['status_text'] ?? '',
                'online' => $online,
            ];
            $members[] = $item;
            if ((int) $m['id'] !== $uid)
                $otherUser = $item;
        }

        $lastSt = $pdo->prepare('SELECT * FROM messages WHERE thread_id = ? ORDER BY id DESC LIMIT 1');
        $lastSt->execute([$tid]);
        $lastMsg = $lastSt->fetch();

        $uSt = $pdo->prepare('SELECT COUNT(*) FROM messages WHERE thread_id = ? AND id > ? AND (sender_id IS NULL OR sender_id != ?)');
        $uSt->execute([$tid, (int) $t['last_read_msg_id'], $uid]);
        $unread = (int) $uSt->fetchColumn();

        $title = $t['kind'] === 'direct' && $otherUser ? $otherUser['displayName'] : $t['title'];
        $subtitle = $t['kind'] === 'direct' && $otherUser
            ? ($otherUser['online'] ? 'Online' : 'Offline') . ' • @' . $otherUser['username']
            : implode(', ', array_map(fn($x) => explode(' ', $x['displayName'])[0], $members)) . ($t['has_bot'] ? ', @balay' : '');

        $out[] = [
            'id' => $tid,
            'kind' => $t['kind'],
            'title' => $title,
            'subtitle' => $subtitle,
            'accentColor' => $t['kind'] === 'direct' && $otherUser ? $otherUser['avatarColor'] : $t['accent_color'],
            'hasBot' => (bool) $t['has_bot'],
            'unreadCount' => $unread,
            'members' => $members,
            'lastMessage' => $lastMsg ? format_message($lastMsg, $uid) : null,
        ];
    }
    return $out;
}

function format_message(array $m, int $myUid): array
{
    $isBot = (int) ($m['is_bot'] ?? 0) === 1;
    $senderId = $isBot ? 'bot' : ((int) ($m['sender_id'] ?? 0) === $myUid ? 'me' : (string) $m['sender_id']);
    return [
        'id' => (int) $m['id'],
        'senderId' => $senderId,
        'senderName' => $m['sender_name'],
        'isBot' => $isBot,
        'text' => $m['text'],
        'replyPreview' => $m['reply_preview'] ?? null,
        'card' => !empty($m['card_json']) ? json_decode((string) $m['card_json'], true) : null,
        'reaction' => $m['reaction'] ?? null,
        'sentAt' => $m['created_at'],
    ];
}

function fetch_friends_and_requests(PDO $pdo, int $uid): array
{
    $accepted = $pdo->prepare(
        'SELECT u.id, u.username, u.display_name, u.phone, u.status_text, u.avatar_color, u.last_seen
         FROM friendships f
         JOIN users u ON u.id = IF(f.user_id = ?, f.friend_id, f.user_id)
         WHERE (f.user_id = ? OR f.friend_id = ?) AND f.status = "accepted"
         ORDER BY u.display_name ASC'
    );
    $accepted->execute([$uid, $uid, $uid]);
    $friends = [];
    foreach ($accepted->fetchAll() as $u) {
        $friends[] = [
            'id' => (int) $u['id'],
            'username' => $u['username'],
            'displayName' => $u['display_name'],
            'phone' => $u['phone'] ?? '',
            'statusText' => $u['status_text'] ?? 'Aktif di Balay!',
            'avatarColor' => $u['avatar_color'] ?? '#98DCF5',
            'online' => !empty($u['last_seen']) && (time() - strtotime((string) $u['last_seen'])) < 180,
        ];
    }

    $incoming = $pdo->prepare(
        'SELECT f.id AS request_id, u.id, u.username, u.display_name, u.avatar_color, u.status_text
         FROM friendships f JOIN users u ON u.id = f.user_id
         WHERE f.friend_id = ? AND f.status = "pending"
         ORDER BY f.id DESC'
    );
    $incoming->execute([$uid]);
    $reqs = [];
    foreach ($incoming->fetchAll() as $r) {
        $reqs[] = [
            'requestId' => (int) $r['request_id'],
            'userId' => (int) $r['id'],
            'username' => $r['username'],
            'displayName' => $r['display_name'],
            'avatarColor' => $r['avatar_color'],
            'statusText' => $r['status_text'] ?? '',
        ];
    }

    return ['friends' => $friends, 'requests' => $reqs];
}

// =========================================================================
// MAIN ROUTER
// =========================================================================
try {
    $pdo = connect_db($cfg);
    balay_ensure_schema($pdo);
} catch (Throwable $e) {
    json_out(['ok' => false, 'error' => 'Koneksi database gagal: ' . $e->getMessage()], 500);
}

$route = trim((string) ($_GET['route'] ?? ''), '/');
$method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
$body = get_json_body();

try {
    // Health check
    if ($route === '' || $route === 'health') {
        $cnt = (int) $pdo->query('SELECT COUNT(*) FROM users')->fetchColumn();
        json_out([
            'ok' => true,
            'app' => 'Balay API',
            'engine' => 'php+wasm',
            'version' => '13.0.0',
            'wasm' => '/wasm/balay_core.wasm',
            'users' => $cnt,
            'time' => date('c'),
        ]);
    }

    // Public App Auto-Update manifest (reads downloads/version.json)
    if ($route === 'app/version' && $method === 'GET') {
        $vFile = dirname(__DIR__) . '/downloads/version.json';
        if (is_file($vFile)) {
            $parsed = json_decode((string) file_get_contents($vFile), true);
            if (is_array($parsed)) {
                $parsed['ok'] = true;
                json_out($parsed);
            }
        }
        json_out([
            'ok' => true,
            'version' => '6.0.0',
            'build' => 6,
            'apkUrl' => 'https://humble-lavenderblush-eagle-95.hostingersite.com/downloads/Balay-latest.apk',
            'apkSizeMb' => 52.0,
            'forceUpdate' => false,
            'releasedAt' => date('Y-m-d'),
            'changelog' => ['Pelacak gula & gizi lengkap', 'Pembaruan APK otomatis dari aplikasi'],
        ]);
    }

    // AUTH: Register
    if ($route === 'auth/register' && $method === 'POST') {
        $username = strtolower(trim((string) ($body['username'] ?? '')));
        $username = ltrim($username, '@');
        $email = strtolower(trim((string) ($body['email'] ?? '')));
        $password = (string) ($body['password'] ?? '');
        $displayName = trim((string) ($body['displayName'] ?? $username));
        $phone = preg_replace('/[^0-9]/', '', (string) ($body['phone'] ?? ''));

        if (!preg_match('/^[a-z0-9._]{3,24}$/', $username)) {
            json_out(['ok' => false, 'error' => 'Username 3–24 karakter (huruf kecil, angka, titik, underscore).'], 422);
        }
        if (!filter_var($email, FILTER_VALIDATE_EMAIL)) {
            json_out(['ok' => false, 'error' => 'Format email tidak valid.'], 422);
        }
        if (strlen($password) < 6) {
            json_out(['ok' => false, 'error' => 'Password minimal 6 karakter.'], 422);
        }
        if ($displayName === '')
            $displayName = $username;

        $check = $pdo->prepare('SELECT id FROM users WHERE username = ? OR email = ? LIMIT 1');
        $check->execute([$username, $email]);
        if ($check->fetch()) {
            json_out(['ok' => false, 'error' => 'Username atau email sudah terdaftar.'], 409);
        }

        $palette = ['#98DCF5', '#F6A7D8', '#7BE2BA', '#FFF3CC', '#ECE9FD', '#D9EE7C'];
        $color = $palette[random_int(0, count($palette) - 1)];
        $hash = password_hash($password, PASSWORD_DEFAULT);

        $pdo->prepare(
            'INSERT INTO users (username, email, password_hash, display_name, phone, avatar_color) VALUES (?, ?, ?, ?, ?, ?)'
        )->execute([$username, $email, $hash, strtoupper($displayName), $phone, $color]);
        $uid = (int) $pdo->lastInsertId();

        seed_new_user_defaults($pdo, $uid, $displayName, 'kiko');
        $token = create_session($pdo, $uid);
        $u = $pdo->query("SELECT * FROM users WHERE id = {$uid}")->fetch();
        json_out(['ok' => true, 'token' => $token, 'user' => format_user($u)], 201);
    }

    // AUTH: Login
    if ($route === 'auth/login' && $method === 'POST') {
        $idInput = strtolower(trim((string) ($body['identifier'] ?? $body['email'] ?? $body['username'] ?? '')));
        $idInput = ltrim($idInput, '@');
        $password = (string) ($body['password'] ?? '');
        if ($idInput === '' || $password === '') {
            json_out(['ok' => false, 'error' => 'Isi username/email dan password.'], 422);
        }
        $st = $pdo->prepare('SELECT * FROM users WHERE username = ? OR email = ? LIMIT 1');
        $st->execute([$idInput, $idInput]);
        $u = $st->fetch();
        if (!$u || !password_verify($password, (string) $u['password_hash'])) {
            json_out(['ok' => false, 'error' => 'Username/email atau password salah.'], 401);
        }
        $token = create_session($pdo, (int) $u['id']);
        $pdo->prepare('UPDATE users SET last_seen = NOW() WHERE id = ?')->execute([(int) $u['id']]);
        json_out(['ok' => true, 'token' => $token, 'user' => format_user($u)]);
    }

    // AUTH: Logout
    if ($route === 'auth/logout' && $method === 'POST') {
        $tok = get_bearer_token();
        if ($tok !== '') {
            $pdo->prepare('DELETE FROM sessions WHERE token = ?')->execute([$tok]);
        }
        json_out(['ok' => true]);
    }

    // All routes below require authentication
    $user = require_auth($pdo);
    $uid = (int) $user['id'];

    // Profile
    if ($route === 'me' && $method === 'GET') {
        json_out(['ok' => true, 'user' => format_user($user)]);
    }
    if ($route === 'me' && ($method === 'PUT' || $method === 'POST')) {
        $name = isset($body['displayName']) ? strtoupper(trim((string) $body['displayName'])) : $user['display_name'];
        $phone = isset($body['phone']) ? preg_replace('/[^0-9]/', '', (string) $body['phone']) : $user['phone'];
        $status = isset($body['statusText']) ? trim((string) $body['statusText']) : $user['status_text'];
        $coach = isset($body['coachId']) && in_array($body['coachId'], ['kiko', 'stella', 'wendy', 'emily'], true)
            ? $body['coachId'] : $user['coach_id'];
        $mt = isset($body['mealTarget']) ? max(1, min(8, (int) $body['mealTarget'])) : (int) $user['meal_target'];
        $wt = isset($body['waterTarget']) ? max(4, min(16, (int) $body['waterTarget'])) : (int) $user['water_target'];
        $stGoal = isset($body['sugarTarget']) ? max(10, min(100, (int) $body['sugarTarget'])) : (int) ($user['sugar_target'] ?? 25);
        $mr = isset($body['mealReminder']) ? ((bool) $body['mealReminder'] ? 1 : 0) : (int) $user['meal_reminder'];
        $rr = isset($body['runReminder']) ? ((bool) $body['runReminder'] ? 1 : 0) : (int) $user['run_reminder'];
        $ba = isset($body['botAutoJoin']) ? ((bool) $body['botAutoJoin'] ? 1 : 0) : (int) $user['bot_auto_join'];

        $pdo->prepare(
            'UPDATE users SET display_name=?, phone=?, status_text=?, coach_id=?, meal_target=?, water_target=?, sugar_target=?, meal_reminder=?, run_reminder=?, bot_auto_join=? WHERE id=?'
        )->execute([$name, $phone, $status, $coach, $mt, $wt, $stGoal, $mr, $rr, $ba, $uid]);
        $fresh = $pdo->query("SELECT * FROM users WHERE id = {$uid}")->fetch();
        json_out(['ok' => true, 'user' => format_user($fresh)]);
    }

    // Full cloud state bootstrap
    if ($route === 'state' && $method === 'GET') {
        $notes = $pdo->prepare('SELECT * FROM user_notes WHERE user_id = ? ORDER BY id DESC');
        $notes->execute([$uid]);
        $slots = $pdo->prepare('SELECT * FROM user_meal_slots WHERE user_id = ? ORDER BY id ASC');
        $slots->execute([$uid]);
        $meals = $pdo->prepare('SELECT * FROM user_meal_logs WHERE user_id = ? ORDER BY logged_at DESC LIMIT 60');
        $meals->execute([$uid]);
        $runs = $pdo->prepare('SELECT * FROM user_runs WHERE user_id = ? ORDER BY id DESC');
        $runs->execute([$uid]);
        $wSt = $pdo->prepare('SELECT glasses FROM user_water WHERE user_id = ? AND day_key = ?');
        $wSt->execute([$uid, today_key()]);
        $water = (int) ($wSt->fetchColumn() ?: 0);

        $bSt = $pdo->prepare('SELECT * FROM bot_messages WHERE user_id = ? ORDER BY id ASC LIMIT 80');
        $bSt->execute([$uid]);
        $botMsgs = array_map(fn($m) => [
            'id' => (int) $m['id'],
            'senderId' => (int) $m['sender_is_bot'] === 1 ? 'bot' : 'me',
            'senderName' => $m['sender_name'],
            'isBot' => (int) $m['sender_is_bot'] === 1,
            'text' => $m['text'],
            'card' => !empty($m['card_json']) ? json_decode((string) $m['card_json'], true) : null,
            'reaction' => $m['reaction'] ?? null,
            'sentAt' => $m['created_at'],
        ], $bSt->fetchAll());

        $fr = fetch_friends_and_requests($pdo, $uid);
        $threads = fetch_threads_for_user($pdo, $uid);

        $evSt = $pdo->prepare('SELECT * FROM user_events WHERE user_id = ? ORDER BY event_date ASC, start_time ASC');
        $evSt->execute([$uid]);
        $events = array_map(fn($e) => [
            'id' => (string) $e['id'],
            'title' => $e['title'],
            'notes' => $e['notes'] ?? '',
            'eventDate' => $e['event_date'],
            'startTime' => $e['start_time'],
            'endTime' => $e['end_time'],
            'location' => $e['location'] ?? '',
            'colorHex' => $e['color_hex'] ?? '#9AB4FF',
            'category' => $e['category'] ?? 'kegiatan',
            'completed' => (bool) $e['completed'],
            'repeatDays' => (string) ($e['repeat_days'] ?? ''),
            'completedDates' => !empty($e['completed_dates_json']) ? json_decode((string) $e['completed_dates_json'], true) : [],
        ], $evSt->fetchAll());

        $lrSt = $pdo->prepare('SELECT * FROM user_learning WHERE user_id = ?');
        $lrSt->execute([$uid]);
        $learning = [];
        foreach ($lrSt->fetchAll() as $row) {
            $learning[$row['lang']] = [
                'lang' => $row['lang'],
                'level' => (int) $row['level'],
                'xp' => (int) $row['xp'],
                'completedNodes' => !empty($row['completed_nodes_json']) ? json_decode((string) $row['completed_nodes_json'], true) : [],
            ];
        }

        $hbSt = $pdo->prepare('SELECT * FROM user_habits WHERE user_id = ? ORDER BY id ASC');
        $hbSt->execute([$uid]);
        $today = today_key();
        $habits = array_map(fn($h) => [
            'id' => (string) $h['id'],
            'title' => $h['title'],
            'iconKey' => $h['icon_key'] ?? 'star',
            'colorHex' => $h['color_hex'] ?? '#7BE2BA',
            'streak' => (int) ($h['streak'] ?? 0),
            'lastDoneDate' => (string) ($h['last_done_date'] ?? ''),
            'doneToday' => ($h['last_done_date'] ?? '') === $today,
        ], $hbSt->fetchAll());

        $fcSt = $pdo->prepare('SELECT COALESCE(SUM(minutes), 0) FROM user_focus_logs WHERE user_id = ? AND day_key = ?');
        $fcSt->execute([$uid, $today]);
        $focusMinToday = (int) $fcSt->fetchColumn();

        json_out([
            'ok' => true,
            'user' => format_user($user),
            'notes' => array_map(fn($n) => [
                'id' => (string) $n['id'],
                'title' => $n['title'],
                'detail' => $n['detail'] ?? '',
                'timeLabel' => $n['time_label'] ?? '',
                'category' => $n['category'] ?? 'harian',
                'done' => (bool) $n['done'],
                'important' => (bool) $n['important'],
                'createdAt' => $n['created_at'],
            ], $notes->fetchAll()),
            'mealSchedule' => array_map(fn($s) => [
                'id' => (string) $s['id'],
                'type' => $s['type'],
                'timeLabel' => $s['time_label'],
                'menuHint' => $s['menu_hint'] ?? '',
                'enabled' => (bool) $s['enabled'],
            ], $slots->fetchAll()),
            'mealLogs' => array_map(fn($m) => [
                'id' => (string) $m['id'],
                'type' => $m['type'],
                'name' => $m['name'],
                'calories' => (int) $m['calories'],
                'carbsG' => (int) ($m['carbs_g'] ?? 0),
                'sugarG' => (int) ($m['sugar_g'] ?? 0),
                'proteinG' => (int) ($m['protein_g'] ?? 0),
                'fatG' => (int) ($m['fat_g'] ?? 0),
                'fiberG' => (int) ($m['fiber_g'] ?? 0),
                'sodiumMg' => (int) ($m['sodium_mg'] ?? 0),
                'healthScore' => (int) ($m['health_score'] ?? 7),
                'glycemicLevel' => (string) ($m['glycemic_level'] ?? 'sedang'),
                'aiTip' => (string) ($m['ai_tip'] ?? ''),
                'loggedAt' => $m['logged_at'],
            ], $meals->fetchAll()),
            'waterGlasses' => $water,
            'focusMinutesToday' => $focusMinToday,
            'habits' => $habits,
            'runs' => array_map(fn($r) => [
                'id' => (string) $r['id'],
                'title' => $r['title'],
                'dayLabel' => $r['day_label'],
                'timeLabel' => $r['time_label'],
                'targetKm' => (float) $r['target_km'],
                'targetMinutes' => (int) $r['target_minutes'],
                'location' => $r['location'] ?? 'Taman Kota',
                'completed' => (bool) $r['completed'],
                'actualSeconds' => (int) $r['actual_seconds'],
                'friendIds' => !empty($r['friend_ids_json']) ? json_decode((string) $r['friend_ids_json'], true) : [],
            ], $runs->fetchAll()),
            'friends' => $fr['friends'],
            'friendRequests' => $fr['requests'],
            'botMessages' => $botMsgs,
            'threads' => $threads,
            'events' => $events,
            'learning' => $learning,
        ]);
    }

    // CALENDAR EVENTS (Google Calendar style + Recurring Mon–Sun days!)
    if ($route === 'events/add' && $method === 'POST') {
        $title = trim((string) ($body['title'] ?? ''));
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Judul kegiatan wajib diisi.'], 422);
        $pdo->prepare(
            'INSERT INTO user_events (user_id, title, notes, event_date, start_time, end_time, location, color_hex, category, repeat_days, completed)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)'
        )->execute([
                    $uid,
                    $title,
                    trim((string) ($body['notes'] ?? '')),
                    trim((string) ($body['eventDate'] ?? date('Y-m-d'))),
                    trim((string) ($body['startTime'] ?? '09:00')),
                    trim((string) ($body['endTime'] ?? '10:00')),
                    trim((string) ($body['location'] ?? '')),
                    trim((string) ($body['colorHex'] ?? '#9AB4FF')),
                    trim((string) ($body['category'] ?? 'kegiatan')),
                    preg_replace('/[^0-9,]/', '', (string) ($body['repeatDays'] ?? '')),
                ]);
        $eid = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE users SET xp = xp + 10 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'id' => (string) $eid]);
    }
    if ($route === 'events/update' && $method === 'POST') {
        $eid = (int) ($body['id'] ?? 0);
        $title = trim((string) ($body['title'] ?? ''));
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Judul wajib diisi.'], 422);
        $pdo->prepare(
            'UPDATE user_events SET title=?, notes=?, event_date=?, start_time=?, end_time=?, location=?, color_hex=?, category=?, repeat_days=? WHERE id=? AND user_id=?'
        )->execute([
                    $title,
                    trim((string) ($body['notes'] ?? '')),
                    trim((string) ($body['eventDate'] ?? date('Y-m-d'))),
                    trim((string) ($body['startTime'] ?? '09:00')),
                    trim((string) ($body['endTime'] ?? '10:00')),
                    trim((string) ($body['location'] ?? '')),
                    trim((string) ($body['colorHex'] ?? '#9AB4FF')),
                    trim((string) ($body['category'] ?? 'kegiatan')),
                    preg_replace('/[^0-9,]/', '', (string) ($body['repeatDays'] ?? '')),
                    $eid,
                    $uid,
                ]);
        json_out(['ok' => true]);
    }
    if ($route === 'events/toggle' && $method === 'POST') {
        $eid = (int) ($body['id'] ?? 0);
        $targetDate = trim((string) ($body['date'] ?? ''));
        if ($targetDate !== '') {
            $st = $pdo->prepare('SELECT completed_dates_json FROM user_events WHERE id = ? AND user_id = ? LIMIT 1');
            $st->execute([$eid, $uid]);
            $rawDates = $st->fetchColumn();
            $list = !empty($rawDates) ? (json_decode((string) $rawDates, true) ?: []) : [];
            if (in_array($targetDate, $list, true)) {
                $list = array_values(array_filter($list, fn($d) => $d !== $targetDate));
            } else {
                $list[] = $targetDate;
                $pdo->prepare('UPDATE users SET xp = xp + 10 WHERE id = ?')->execute([$uid]);
            }
            $pdo->prepare('UPDATE user_events SET completed_dates_json = ? WHERE id = ? AND user_id = ?')
                ->execute([json_encode($list), $eid, $uid]);
            json_out(['ok' => true, 'completedDates' => $list]);
        }
        $pdo->prepare('UPDATE user_events SET completed = IF(completed=1,0,1) WHERE id = ? AND user_id = ?')->execute([$eid, $uid]);
        $pdo->prepare('UPDATE users SET xp = xp + 10 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true]);
    }
    if ($route === 'events/delete' && $method === 'POST') {
        $pdo->prepare('DELETE FROM user_events WHERE id = ? AND user_id = ?')->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }

    // LANGUAGE LEARNING PROGRESS & TUTOR (EN / DE / JA / ZH)
    if ($route === 'learning/progress' && $method === 'POST') {
        $lang = (string) ($body['lang'] ?? 'en');
        if (!in_array($lang, ['en', 'de', 'ja', 'zh'], true)) {
            json_out(['ok' => false, 'error' => 'Bahasa tidak didukung.'], 422);
        }
        $level = max(1, min(50, (int) ($body['level'] ?? 1)));
        $xpVal = max(0, (int) ($body['xp'] ?? 0));
        $nodesJson = json_encode($body['completedNodes'] ?? []);
        $xpGain = max(0, min(100, (int) ($body['xpGain'] ?? 0)));

        $pdo->prepare(
            'INSERT INTO user_learning (user_id, lang, level, xp, completed_nodes_json) VALUES (?, ?, ?, ?, ?)
             ON DUPLICATE KEY UPDATE level=VALUES(level), xp=VALUES(xp), completed_nodes_json=VALUES(completed_nodes_json)'
        )->execute([$uid, $lang, $level, $xpVal, $nodesJson]);
        if ($xpGain > 0) {
            $pdo->prepare('UPDATE users SET xp = xp + ? WHERE id = ?')->execute([$xpGain, $uid]);
        }
        json_out(['ok' => true]);
    }
    if ($route === 'learning/tutor' && $method === 'POST') {
        $lang = (string) ($body['lang'] ?? 'en');
        if (!in_array($lang, ['en', 'de', 'ja', 'zh'], true))
            $lang = 'en';
        $level = max(1, min(50, (int) ($body['level'] ?? 1)));
        $prompt = trim((string) ($body['prompt'] ?? ''));
        $mode = (string) ($body['mode'] ?? 'chat');
        if ($prompt === '')
            json_out(['ok' => false, 'error' => 'Pesan kosong.'], 422);
        $res = balay_call_language_tutor($cfg, $lang, $level, $prompt, $mode);
        json_out($res);
    }

    // NOTES
    if ($route === 'notes/add' && $method === 'POST') {
        $title = trim((string) ($body['title'] ?? ''));
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Judul wajib diisi.'], 422);
        $pdo->prepare('INSERT INTO user_notes (user_id, title, detail, time_label, category, done, important) VALUES (?, ?, ?, ?, ?, 0, ?)')
            ->execute([$uid, $title, trim((string) ($body['detail'] ?? '')), trim((string) ($body['timeLabel'] ?? '')), (string) ($body['category'] ?? 'harian'), !empty($body['important']) ? 1 : 0]);
        $nid = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE users SET xp = xp + 10 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'id' => (string) $nid]);
    }
    if ($route === 'notes/update' && $method === 'POST') {
        $nid = (int) ($body['id'] ?? 0);
        $title = trim((string) ($body['title'] ?? ''));
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Judul wajib diisi.'], 422);
        $pdo->prepare('UPDATE user_notes SET title=?, detail=?, time_label=?, category=?, important=? WHERE id=? AND user_id=?')
            ->execute([
                $title,
                trim((string) ($body['detail'] ?? '')),
                trim((string) ($body['timeLabel'] ?? '')),
                (string) ($body['category'] ?? 'harian'),
                !empty($body['important']) ? 1 : 0,
                $nid,
                $uid,
            ]);
        json_out(['ok' => true]);
    }
    if ($route === 'notes/toggle' && $method === 'POST') {
        $nid = (int) ($body['id'] ?? 0);
        $pdo->prepare('UPDATE user_notes SET done = IF(done=1,0,1) WHERE id = ? AND user_id = ?')->execute([$nid, $uid]);
        $pdo->prepare('UPDATE users SET xp = xp + 8 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true]);
    }
    if ($route === 'notes/delete' && $method === 'POST') {
        $pdo->prepare('DELETE FROM user_notes WHERE id = ? AND user_id = ?')->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }

    // MEALS & AI NUTRITION ANALYZER
    if ($route === 'meals/analyze' && $method === 'POST') {
        $foodText = trim((string) ($body['text'] ?? ''));
        if ($foodText === '')
            json_out(['ok' => false, 'error' => 'Tulis dulu makanan/minuman yang kamu makan.'], 422);
        $res = balay_analyze_meal_nutrition($cfg, $foodText);
        json_out($res);
    }
    if ($route === 'meals/log' && $method === 'POST') {
        $type = in_array($body['type'] ?? '', ['sarapan', 'siang', 'camilan', 'malam'], true) ? $body['type'] : 'siang';
        $name = trim((string) ($body['name'] ?? '')) ?: ucfirst($type);
        $cal = max(10, min(5000, (int) ($body['calories'] ?? 450)));
        $carb = max(0, min(800, (int) ($body['carbsG'] ?? 0)));
        $sugar = max(0, min(300, (int) ($body['sugarG'] ?? 0)));
        $pro = max(0, min(400, (int) ($body['proteinG'] ?? 0)));
        $fat = max(0, min(400, (int) ($body['fatG'] ?? 0)));
        $fib = max(0, min(150, (int) ($body['fiberG'] ?? 0)));
        $sodium = max(0, min(6000, (int) ($body['sodiumMg'] ?? 0)));
        $hScore = max(1, min(10, (int) ($body['healthScore'] ?? 7)));
        $gly = in_array($body['glycemicLevel'] ?? '', ['rendah', 'sedang', 'tinggi'], true) ? $body['glycemicLevel'] : 'sedang';
        $tip = trim((string) ($body['aiTip'] ?? ''));
        $pdo->prepare('INSERT INTO user_meal_logs (user_id, type, name, calories, carbs_g, sugar_g, protein_g, fat_g, fiber_g, sodium_mg, health_score, glycemic_level, ai_tip) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)')
            ->execute([$uid, $type, $name, $cal, $carb, $sugar, $pro, $fat, $fib, $sodium, $hScore, $gly, $tip]);
        $mid = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE users SET xp = xp + 15 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'id' => (string) $mid]);
    }
    if ($route === 'meals/delete' && $method === 'POST') {
        $pdo->prepare('DELETE FROM user_meal_logs WHERE id = ? AND user_id = ?')->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }

    // DAILY HABITS (streak micro-habits)
    if ($route === 'habits/add' && $method === 'POST') {
        $title = trim((string) ($body['title'] ?? ''));
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Nama kebiasaan wajib diisi.'], 422);
        $pdo->prepare('INSERT INTO user_habits (user_id, title, icon_key, color_hex) VALUES (?, ?, ?, ?)')
            ->execute([
                $uid,
                $title,
                trim((string) ($body['iconKey'] ?? 'star')),
                trim((string) ($body['colorHex'] ?? '#7BE2BA')),
            ]);
        $hid = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE users SET xp = xp + 5 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'id' => (string) $hid]);
    }
    if ($route === 'habits/toggle' && $method === 'POST') {
        $hid = (int) ($body['id'] ?? 0);
        $st = $pdo->prepare('SELECT streak, last_done_date FROM user_habits WHERE id = ? AND user_id = ? LIMIT 1');
        $st->execute([$hid, $uid]);
        $row = $st->fetch();
        if (!$row)
            json_out(['ok' => false, 'error' => 'Kebiasaan tidak ditemukan.'], 404);
        $today = today_key();
        $yesterday = date('Y-m-d', time() - 86400);
        if (($row['last_done_date'] ?? '') === $today) {
            $newStreak = max(0, (int) $row['streak'] - 1);
            $pdo->prepare('UPDATE user_habits SET streak = ?, last_done_date = "" WHERE id = ? AND user_id = ?')
                ->execute([$newStreak, $hid, $uid]);
            json_out(['ok' => true, 'doneToday' => false, 'streak' => $newStreak]);
        } else {
            $newStreak = (($row['last_done_date'] ?? '') === $yesterday) ? (int) $row['streak'] + 1 : 1;
            $pdo->prepare('UPDATE user_habits SET streak = ?, last_done_date = ? WHERE id = ? AND user_id = ?')
                ->execute([$newStreak, $today, $hid, $uid]);
            $pdo->prepare('UPDATE users SET xp = xp + 12 WHERE id = ?')->execute([$uid]);
            json_out(['ok' => true, 'doneToday' => true, 'streak' => $newStreak]);
        }
    }
    if ($route === 'habits/delete' && $method === 'POST') {
        $pdo->prepare('DELETE FROM user_habits WHERE id = ? AND user_id = ?')->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }

    // FOCUS / POMODORO LOGS
    if ($route === 'focus/log' && $method === 'POST') {
        $mins = max(1, min(180, (int) ($body['minutes'] ?? 25)));
        $label = trim((string) ($body['label'] ?? 'Fokus'));
        $pdo->prepare('INSERT INTO user_focus_logs (user_id, label, minutes, day_key) VALUES (?, ?, ?, ?)')
            ->execute([$uid, $label, $mins, today_key()]);
        $xpGain = max(10, min(60, $mins));
        $pdo->prepare('UPDATE users SET xp = xp + ? WHERE id = ?')->execute([$xpGain, $uid]);
        json_out(['ok' => true, 'xpGain' => $xpGain]);
    }

    // ==================== UNIFIED NOTIFICATION POLL (Calls + Messages + Friend Requests) ====================
    if ($route === 'notifications/poll' && $method === 'GET') {
        // Auto-expire ringing calls older than 45 seconds
        $pdo->exec("UPDATE calls SET status = 'missed' WHERE status = 'ringing' AND created_at < DATE_SUB(NOW(), INTERVAL 45 SECOND)");

        // Incoming ringing call for this user
        $cSt = $pdo->prepare(
            "SELECT c.*, u.display_name AS caller_name, u.username AS caller_username, u.avatar_color AS caller_color, u.phone AS caller_phone
             FROM calls c JOIN users u ON u.id = c.caller_id
             WHERE c.callee_id = ? AND c.status = 'ringing'
             ORDER BY c.id DESC LIMIT 1"
        );
        $cSt->execute([$uid]);
        $incRow = $cSt->fetch();
        $incomingCall = $incRow ? [
            'id' => (int) $incRow['id'],
            'threadId' => $incRow['thread_id'] ? (int) $incRow['thread_id'] : null,
            'callerId' => (int) $incRow['caller_id'],
            'callerName' => $incRow['caller_name'],
            'callerUsername' => $incRow['caller_username'],
            'callerColor' => $incRow['caller_color'] ?? '#98DCF5',
            'callerPhone' => $incRow['caller_phone'] ?? '',
            'kind' => $incRow['kind'] ?? 'audio',
            'status' => $incRow['status'],
        ] : null;

        // Latest unread message from someone else (used for real phone heads-up banner!)
        $afterMsgId = (int) ($_GET['afterMsgId'] ?? 0);
        $mSt = $pdo->prepare(
            "SELECT m.id, m.thread_id, m.sender_name, m.text, m.is_bot, t.kind AS thread_kind, t.title AS thread_title
             FROM messages m
             JOIN thread_members tm ON tm.thread_id = m.thread_id AND tm.user_id = ?
             JOIN threads t ON t.id = m.thread_id
             WHERE m.id > ? AND (m.sender_id IS NULL OR m.sender_id != ?) AND m.is_bot = 0
             ORDER BY m.id DESC LIMIT 5"
        );
        $mSt->execute([$uid, $afterMsgId, $uid]);
        $newMessages = array_map(fn($r) => [
            'id' => (int) $r['id'],
            'threadId' => (int) $r['thread_id'],
            'senderName' => $r['sender_name'],
            'title' => $r['thread_kind'] === 'group' ? ($r['thread_title'] . ' • ' . $r['sender_name']) : $r['sender_name'],
            'text' => mb_substr((string) $r['text'], 0, 140),
        ], $mSt->fetchAll());

        // Latest incoming friend requests
        $rSt = $pdo->prepare(
            "SELECT f.id AS request_id, u.display_name, u.username
             FROM friendships f JOIN users u ON u.id = f.user_id
             WHERE f.friend_id = ? AND f.status = 'pending'
             ORDER BY f.id DESC LIMIT 5"
        );
        $rSt->execute([$uid]);
        $requests = array_map(fn($r) => [
            'requestId' => (int) $r['request_id'],
            'displayName' => $r['display_name'],
            'username' => $r['username'],
        ], $rSt->fetchAll());

        json_out([
            'ok' => true,
            'incomingCall' => $incomingCall,
            'newMessages' => $newMessages,
            'friendRequests' => $requests,
        ]);
    }

    // ==================== REAL WEBRTC VOICE CALL SIGNALING ====================
    if ($route === 'calls/start' && $method === 'POST') {
        $calleeId = (int) ($body['calleeId'] ?? 0);
        $threadId = isset($body['threadId']) && (int) $body['threadId'] > 0 ? (int) $body['threadId'] : null;
        if ($calleeId <= 0 || $calleeId === $uid) {
            json_out(['ok' => false, 'error' => 'Penerima telepon tidak valid.'], 422);
        }
        $uSt = $pdo->prepare('SELECT id, display_name, username, avatar_color, phone FROM users WHERE id = ? LIMIT 1');
        $uSt->execute([$calleeId]);
        $callee = $uSt->fetch();
        if (!$callee) {
            json_out(['ok' => false, 'error' => 'Akun teman tidak ditemukan.'], 404);
        }
        // End any stale active calls started by me
        $pdo->prepare("UPDATE calls SET status = 'ended' WHERE caller_id = ? AND status IN ('ringing','accepted')")->execute([$uid]);
        $pdo->prepare("INSERT INTO calls (thread_id, caller_id, callee_id, kind, status) VALUES (?, ?, ?, 'audio', 'ringing')")
            ->execute([$threadId, $uid, $calleeId]);
        $callId = (int) $pdo->lastInsertId();
        json_out([
            'ok' => true,
            'call' => [
                'id' => $callId,
                'threadId' => $threadId,
                'callerId' => $uid,
                'calleeId' => $calleeId,
                'calleeName' => $callee['display_name'],
                'calleeUsername' => $callee['username'],
                'calleeColor' => $callee['avatar_color'] ?? '#98DCF5',
                'calleePhone' => $callee['phone'] ?? '',
                'status' => 'ringing',
            ],
        ]);
    }
    if ($route === 'calls/answer' && $method === 'POST') {
        $cid = (int) ($body['callId'] ?? 0);
        $pdo->prepare("UPDATE calls SET status = 'accepted' WHERE id = ? AND callee_id = ? AND status = 'ringing'")
            ->execute([$cid, $uid]);
        $row = $pdo->prepare("SELECT status FROM calls WHERE id = ? LIMIT 1");
        $row->execute([$cid]);
        json_out(['ok' => true, 'status' => (string) ($row->fetchColumn() ?: 'ended')]);
    }
    if ($route === 'calls/reject' && $method === 'POST') {
        $cid = (int) ($body['callId'] ?? 0);
        $pdo->prepare("UPDATE calls SET status = 'rejected' WHERE id = ? AND (callee_id = ? OR caller_id = ?)")
            ->execute([$cid, $uid, $uid]);
        json_out(['ok' => true, 'status' => 'rejected']);
    }
    if ($route === 'calls/end' && $method === 'POST') {
        $cid = (int) ($body['callId'] ?? 0);
        if ($cid > 0) {
            $pdo->prepare("UPDATE calls SET status = 'ended' WHERE id = ? AND (callee_id = ? OR caller_id = ?)")
                ->execute([$cid, $uid, $uid]);
        }
        json_out(['ok' => true, 'status' => 'ended']);
    }

    // ==================== SAFE PHOTO & FILE UPLOADS (max 10 MB) ====================
    if ($route === 'uploads' && $method === 'POST') {
        $maxBytes = 10 * 1024 * 1024; // 10 MB strict limit
        if (empty($_FILES['file']) || !is_array($_FILES['file'])) {
            json_out(['ok' => false, 'error' => 'File tidak ditemukan (gunakan field "file").'], 422);
        }
        $f = $_FILES['file'];
        if (($f['error'] ?? UPLOAD_ERR_OK) !== UPLOAD_ERR_OK) {
            $errCode = (int) ($f['error'] ?? 0);
            $msg = ($errCode === UPLOAD_ERR_INI_SIZE || $errCode === UPLOAD_ERR_FORM_SIZE)
                ? 'Ukuran file melebihi batas maksimal 10 MB.'
                : 'Gagal mengunggah file (kode ' . $errCode . ').';
            json_out(['ok' => false, 'error' => $msg], 413);
        }
        $size = (int) ($f['size'] ?? 0);
        if ($size <= 0 || $size > $maxBytes) {
            json_out(['ok' => false, 'error' => 'Ukuran file maksimal 10 MB.'], 413);
        }
        $origName = basename((string) ($f['name'] ?? 'file'));
        $ext = strtolower(pathinfo($origName, PATHINFO_EXTENSION));
        $imageExts = ['jpg', 'jpeg', 'png', 'webp', 'gif'];
        $docExts = ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'zip', 'mp3', 'm4a', 'mp4'];
        if (!in_array($ext, array_merge($imageExts, $docExts), true)) {
            json_out(['ok' => false, 'error' => 'Format file tidak didukung. Gunakan foto, PDF, dokumen, ZIP, audio, atau MP4.'], 422);
        }
        $uploadDir = dirname(__DIR__) . '/uploads';
        if (!is_dir($uploadDir)) {
            mkdir($uploadDir, 0755, true);
        }
        $safeFile = bin2hex(random_bytes(12)) . '.' . $ext;
        $dest = $uploadDir . '/' . $safeFile;
        if (!move_uploaded_file((string) $f['tmp_name'], $dest)) {
            json_out(['ok' => false, 'error' => 'Gagal menyimpan file di server.'], 500);
        }
        $isImage = in_array($ext, $imageExts, true);
        $mime = (string) ($f['type'] ?? ($isImage ? "image/{$ext}" : 'application/octet-stream'));
        $publicUrl = 'https://humble-lavenderblush-eagle-95.hostingersite.com/uploads/' . $safeFile;
        json_out([
            'ok' => true,
            'attachment' => [
                'url' => $publicUrl,
                'name' => mb_substr($origName, 0, 120),
                'mime' => $mime,
                'sizeBytes' => $size,
                'kind' => $isImage ? 'image' : 'file',
                'ext' => $ext,
            ],
        ]);
    }
    if ($route === 'calls/signal' && $method === 'POST') {
        $cid = (int) ($body['callId'] ?? 0);
        $sigType = trim((string) ($body['type'] ?? ''));
        $payload = $body['payload'] ?? null;
        if ($cid <= 0 || !in_array($sigType, ['offer', 'answer', 'candidate'], true) || $payload === null) {
            json_out(['ok' => false, 'error' => 'Signal tidak valid.'], 422);
        }
        $chk = $pdo->prepare('SELECT 1 FROM calls WHERE id = ? AND (caller_id = ? OR callee_id = ?) LIMIT 1');
        $chk->execute([$cid, $uid, $uid]);
        if (!$chk->fetch())
            json_out(['ok' => false, 'error' => 'Akses ditolak.'], 403);
        $pdo->prepare('INSERT INTO call_signals (call_id, sender_id, signal_type, payload_json) VALUES (?, ?, ?, ?)')
            ->execute([$cid, $uid, $sigType, json_encode($payload, JSON_UNESCAPED_SLASHES)]);
        json_out(['ok' => true, 'id' => (int) $pdo->lastInsertId()]);
    }
    if ($route === 'calls/poll' && $method === 'GET') {
        $cid = (int) ($_GET['callId'] ?? 0);
        $after = (int) ($_GET['afterId'] ?? 0);
        $cSt = $pdo->prepare('SELECT * FROM calls WHERE id = ? AND (caller_id = ? OR callee_id = ?) LIMIT 1');
        $cSt->execute([$cid, $uid, $uid]);
        $call = $cSt->fetch();
        if (!$call)
            json_out(['ok' => false, 'error' => 'Panggilan tidak ditemukan.'], 404);
        // Auto-expire ringing call after 45s
        if ($call['status'] === 'ringing' && (time() - strtotime((string) $call['created_at'])) > 45) {
            $pdo->prepare("UPDATE calls SET status = 'missed' WHERE id = ?")->execute([$cid]);
            $call['status'] = 'missed';
        }
        $sSt = $pdo->prepare('SELECT id, sender_id, signal_type, payload_json FROM call_signals WHERE call_id = ? AND id > ? AND sender_id != ? ORDER BY id ASC LIMIT 80');
        $sSt->execute([$cid, $after, $uid]);
        $signals = array_map(fn($s) => [
            'id' => (int) $s['id'],
            'senderId' => (int) $s['sender_id'],
            'type' => $s['signal_type'],
            'payload' => json_decode((string) $s['payload_json'], true),
        ], $sSt->fetchAll());
        json_out([
            'ok' => true,
            'status' => $call['status'],
            'signals' => $signals,
        ]);
    }
    if ($route === 'meals/slot' && $method === 'POST') {
        $pdo->prepare('UPDATE user_meal_slots SET time_label = ?, menu_hint = ? WHERE id = ? AND user_id = ?')
            ->execute([trim((string) ($body['timeLabel'] ?? '07:30')), trim((string) ($body['menuHint'] ?? '')), (int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }
    if ($route === 'water/set' && $method === 'POST') {
        $glasses = max(0, min(20, (int) ($body['glasses'] ?? 0)));
        $pdo->prepare('INSERT INTO user_water (user_id, day_key, glasses) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE glasses = ?')
            ->execute([$uid, today_key(), $glasses, $glasses]);
        json_out(['ok' => true, 'glasses' => $glasses]);
    }

    // RUNS
    if ($route === 'runs/add' && $method === 'POST') {
        $pdo->prepare('INSERT INTO user_runs (user_id, title, day_label, time_label, target_km, target_minutes, location, friend_ids_json) VALUES (?, ?, ?, ?, ?, ?, ?, ?)')
            ->execute([
                $uid,
                trim((string) ($body['title'] ?? 'Sesi Lari')),
                trim((string) ($body['dayLabel'] ?? 'Hari ini')),
                trim((string) ($body['timeLabel'] ?? '17:00')),
                (float) ($body['targetKm'] ?? 3.5),
                (int) ($body['targetMinutes'] ?? 25),
                trim((string) ($body['location'] ?? 'Taman Kota')),
                json_encode($body['friendIds'] ?? []),
            ]);
        $rid = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE users SET xp = xp + 12 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'id' => (string) $rid]);
    }
    if ($route === 'runs/complete' && $method === 'POST') {
        $pdo->prepare('UPDATE user_runs SET completed = 1, actual_seconds = ? WHERE id = ? AND user_id = ?')
            ->execute([(int) ($body['actualSeconds'] ?? 1500), (int) ($body['id'] ?? 0), $uid]);
        $pdo->prepare('UPDATE users SET xp = xp + 35 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true]);
    }
    if ($route === 'runs/toggle' && $method === 'POST') {
        $pdo->prepare('UPDATE user_runs SET completed = IF(completed=1,0,1) WHERE id = ? AND user_id = ?')
            ->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }
    if ($route === 'runs/delete' && $method === 'POST') {
        $pdo->prepare('DELETE FROM user_runs WHERE id = ? AND user_id = ?')->execute([(int) ($body['id'] ?? 0), $uid]);
        json_out(['ok' => true]);
    }

    // REAL ONLINE USER SEARCH & FRIENDSHIPS (never dumps stranger accounts on empty query!)
    if ($route === 'users/search' && $method === 'GET') {
        $q = ltrim(strtolower(trim((string) ($_GET['q'] ?? ''))), '@');
        if (mb_strlen($q) < 2) {
            json_out(['ok' => true, 'users' => [], 'hint' => 'Ketik minimal 2 huruf @username temanmu.']);
        }
        $like = '%' . $q . '%';
        $st = $pdo->prepare('SELECT id, username, display_name, status_text, avatar_color, last_seen FROM users WHERE id != ? AND (LOWER(username) LIKE ? OR LOWER(display_name) LIKE ?) LIMIT 20');
        $st->execute([$uid, $like, $like]);
        $results = [];
        foreach ($st->fetchAll() as $u) {
            $fid = (int) $u['id'];
            $fs = $pdo->prepare('SELECT user_id, friend_id, status FROM friendships WHERE (user_id=? AND friend_id=?) OR (user_id=? AND friend_id=?) LIMIT 1');
            $fs->execute([$uid, $fid, $fid, $uid]);
            $rel = $fs->fetch();
            $relation = 'none';
            if ($rel) {
                $relation = $rel['status'] === 'accepted'
                    ? 'accepted'
                    : ((int) $rel['user_id'] === $uid ? 'pending_out' : 'pending_in');
            }
            $results[] = [
                'id' => $fid,
                'username' => $u['username'],
                'displayName' => $u['display_name'],
                'statusText' => $u['status_text'] ?? 'Aktif di Balay!',
                'avatarColor' => $u['avatar_color'],
                'online' => !empty($u['last_seen']) && (time() - strtotime((string) $u['last_seen'])) < 180,
                'relation' => $relation,
            ];
        }
        json_out(['ok' => true, 'users' => $results]);
    }

    if ($route === 'friends/request' && $method === 'POST') {
        $targetId = (int) ($body['userId'] ?? 0);
        if ($targetId === 0 && !empty($body['username'])) {
            $un = ltrim(strtolower(trim((string) $body['username'])), '@');
            $find = $pdo->prepare('SELECT id FROM users WHERE username = ? LIMIT 1');
            $find->execute([$un]);
            $targetId = (int) ($find->fetchColumn() ?: 0);
        }
        if ($targetId <= 0 || $targetId === $uid) {
            json_out(['ok' => false, 'error' => 'Akun teman tidak ditemukan.'], 404);
        }
        $check = $pdo->prepare('SELECT * FROM friendships WHERE (user_id=? AND friend_id=?) OR (user_id=? AND friend_id=?) LIMIT 1');
        $check->execute([$uid, $targetId, $targetId, $uid]);
        $ex = $check->fetch();
        if ($ex) {
            if ($ex['status'] === 'pending' && (int) $ex['friend_id'] === $uid) {
                // Mutual add -> auto accept!
                $pdo->prepare('UPDATE friendships SET status = "accepted" WHERE id = ?')->execute([(int) $ex['id']]);
                $tid = _ensure_direct_thread($pdo, $uid, $targetId);
                json_out(['ok' => true, 'status' => 'accepted', 'threadId' => $tid]);
            }
            json_out(['ok' => true, 'status' => $ex['status']]);
        }
        $pdo->prepare('INSERT INTO friendships (user_id, friend_id, status) VALUES (?, ?, "pending")')
            ->execute([$uid, $targetId]);
        $pdo->prepare('UPDATE users SET xp = xp + 5 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'status' => 'pending']);
    }

    if ($route === 'friends/respond' && $method === 'POST') {
        $reqId = (int) ($body['requestId'] ?? 0);
        $accept = !empty($body['accept']);
        $st = $pdo->prepare('SELECT * FROM friendships WHERE id = ? AND friend_id = ? LIMIT 1');
        $st->execute([$reqId, $uid]);
        $req = $st->fetch();
        if (!$req)
            json_out(['ok' => false, 'error' => 'Permintaan tidak ditemukan.'], 404);

        if ($accept) {
            $pdo->prepare('UPDATE friendships SET status = "accepted" WHERE id = ?')->execute([$reqId]);
            $tid = _ensure_direct_thread($pdo, $uid, (int) $req['user_id']);
            $pdo->prepare('UPDATE users SET xp = xp + 15 WHERE id = ?')->execute([$uid]);
            json_out(['ok' => true, 'accepted' => true, 'threadId' => $tid]);
        } else {
            $pdo->prepare('DELETE FROM friendships WHERE id = ?')->execute([$reqId]);
            json_out(['ok' => true, 'accepted' => false]);
        }
    }

    // THREADS & REAL CHAT
    if ($route === 'threads' && $method === 'GET') {
        $fr = fetch_friends_and_requests($pdo, $uid);
        json_out([
            'ok' => true,
            'threads' => fetch_threads_for_user($pdo, $uid),
            'friends' => $fr['friends'],
            'friendRequests' => $fr['requests'],
        ]);
    }

    if ($route === 'threads/group' && $method === 'POST') {
        $title = trim((string) ($body['title'] ?? ''));
        $memberIds = array_values(array_unique(array_map('intval', $body['memberIds'] ?? [])));
        $hasBot = !isset($body['hasBot']) || (bool) $body['hasBot'];
        $color = (string) ($body['accentColor'] ?? '#6C5CE7');
        if ($title === '')
            json_out(['ok' => false, 'error' => 'Nama grup wajib diisi.'], 422);

        $pdo->prepare('INSERT INTO threads (kind, title, accent_color, has_bot, created_by) VALUES ("group", ?, ?, ?, ?)')
            ->execute([$title, $color, $hasBot ? 1 : 0, $uid]);
        $tid = (int) $pdo->lastInsertId();
        $ins = $pdo->prepare('INSERT IGNORE INTO thread_members (thread_id, user_id) VALUES (?, ?)');
        $ins->execute([$tid, $uid]);
        foreach ($memberIds as $mid) {
            if ($mid > 0)
                $ins->execute([$tid, $mid]);
        }

        $coach = balay_coach_name($user['coach_id'] ?? 'kiko');
        $welcome = $hasBot
            ? "Yeay grup \"{$title}\" sudah aktif! Tag @balay atau @kiko kapan aja buat rekap makan, catatan, atau bikin ajakan lari bareng!"
            : "Grup \"{$title}\" berhasil dibuat!";
        $pdo->prepare('INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text) VALUES (?, NULL, ?, ?, ?)')
            ->execute([$tid, $hasBot ? $coach : $user['display_name'], $hasBot ? 1 : 0, $welcome]);
        $pdo->prepare('UPDATE users SET xp = xp + 20 WHERE id = ?')->execute([$uid]);
        json_out(['ok' => true, 'threadId' => $tid]);
    }

    if ($route === 'threads/toggle-bot' && $method === 'POST') {
        $tid = (int) ($body['threadId'] ?? 0);
        $pdo->prepare('UPDATE threads SET has_bot = IF(has_bot=1,0,1) WHERE id = ?')->execute([$tid]);
        $on = (bool) $pdo->query("SELECT has_bot FROM threads WHERE id = {$tid}")->fetchColumn();
        $coach = balay_coach_name($user['coach_id'] ?? 'kiko');
        $pdo->prepare('INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text) VALUES (?, NULL, ?, 1, ?)')
            ->execute([$tid, $coach, $on ? "{$coach} bergabung kembali! Tag @balay buat minta bantuan." : "{$coach} pamit sementara dari grup."]);
        json_out(['ok' => true, 'hasBot' => $on]);
    }

    if ($route === 'threads/messages' && $method === 'GET') {
        $tid = (int) ($_GET['threadId'] ?? 0);
        $after = (int) ($_GET['afterId'] ?? 0);
        $mem = $pdo->prepare('SELECT 1 FROM thread_members WHERE thread_id=? AND user_id=?');
        $mem->execute([$tid, $uid]);
        if (!$mem->fetch())
            json_out(['ok' => false, 'error' => 'Akses ditolak.'], 403);

        $st = $pdo->prepare('SELECT * FROM messages WHERE thread_id = ? AND id > ? ORDER BY id ASC LIMIT 120');
        $st->execute([$tid, $after]);
        $msgs = array_map(fn($m) => format_message($m, $uid), $st->fetchAll());
        if (!empty($msgs)) {
            $maxId = end($msgs)['id'];
            $pdo->prepare('UPDATE thread_members SET last_read_msg_id = GREATEST(last_read_msg_id, ?) WHERE thread_id=? AND user_id=?')
                ->execute([$maxId, $tid, $uid]);
        }
        json_out(['ok' => true, 'messages' => $msgs]);
    }

    if ($route === 'messages/send' && $method === 'POST') {
        $tid = (int) ($body['threadId'] ?? 0);
        $text = trim((string) ($body['text'] ?? ''));
        $replyPreview = isset($body['replyPreview']) ? (string) $body['replyPreview'] : null;
        $customCard = isset($body['card']) && is_array($body['card']) ? json_encode($body['card'], JSON_UNESCAPED_UNICODE) : null;

        if ($text === '' && $customCard === null)
            json_out(['ok' => false, 'error' => 'Pesan kosong.'], 422);
        $mem = $pdo->prepare('SELECT t.kind, t.has_bot FROM thread_members tm JOIN threads t ON t.id=tm.thread_id WHERE tm.thread_id=? AND tm.user_id=?');
        $mem->execute([$tid, $uid]);
        $th = $mem->fetch();
        if (!$th)
            json_out(['ok' => false, 'error' => 'Obrolan tidak ditemukan.'], 404);

        $firstName = explode(' ', $user['display_name'])[0];
        $pdo->prepare('INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text, reply_preview, card_json) VALUES (?, ?, ?, 0, ?, ?, ?)')
            ->execute([$tid, $uid, $firstName, $text, $replyPreview, $customCard]);
        $msgId = (int) $pdo->lastInsertId();
        $pdo->prepare('UPDATE thread_members SET last_read_msg_id = ? WHERE thread_id=? AND user_id=?')->execute([$msgId, $tid, $uid]);

        $savedUser = $pdo->query("SELECT * FROM messages WHERE id = {$msgId}")->fetch();
        $botMsgOut = null;

        if ((int) $th['has_bot'] === 1 && balay_mentions_bot($text)) {
            $res = execute_bot_action($pdo, $cfg, $user, $text, $th['kind'] === 'group');
            $cJson = $res['card'] ? json_encode($res['card'], JSON_UNESCAPED_UNICODE) : null;
            $pdo->prepare('INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text, card_json) VALUES (?, NULL, ?, 1, ?, ?)')
                ->execute([$tid, $res['coachName'], $res['reply'], $cJson]);
            $bid = (int) $pdo->lastInsertId();
            $pdo->prepare('UPDATE thread_members SET last_read_msg_id = ? WHERE thread_id=? AND user_id=?')->execute([$bid, $tid, $uid]);
            $botMsgOut = format_message($pdo->query("SELECT * FROM messages WHERE id = {$bid}")->fetch(), $uid);
        }

        json_out([
            'ok' => true,
            'message' => format_message($savedUser, $uid),
            'botMessage' => $botMsgOut,
        ]);
    }

    if ($route === 'messages/react' && $method === 'POST') {
        $mid = (int) ($body['messageId'] ?? 0);
        $emoji = trim((string) ($body['emoji'] ?? ''));
        $pdo->prepare('UPDATE messages SET reaction = IF(reaction = ?, NULL, ?) WHERE id = ?')
            ->execute([$emoji, $emoji, $mid]);
        json_out(['ok' => true]);
    }

    if ($route === 'messages/rsvp' && $method === 'POST') {
        $mid = (int) ($body['messageId'] ?? 0);
        $st = $pdo->prepare('SELECT card_json FROM messages WHERE id = ? LIMIT 1');
        $st->execute([$mid]);
        $rawCard = $st->fetchColumn();
        if (!$rawCard)
            json_out(['ok' => false, 'error' => 'Polling tidak ditemukan.'], 404);
        $card = json_decode((string) $rawCard, true) ?: [];
        $ids = array_map('strval', $card['pollJoinedIds'] ?? []);
        $myKey = (string) $uid;
        if (in_array($myKey, $ids, true)) {
            $ids = array_values(array_filter($ids, fn($x) => $x !== $myKey));
        } else {
            $ids[] = $myKey;
            $pdo->prepare('UPDATE users SET xp = xp + 10 WHERE id = ?')->execute([$uid]);
        }
        $card['pollJoinedIds'] = $ids;
        $pdo->prepare('UPDATE messages SET card_json = ? WHERE id = ?')
            ->execute([json_encode($card, JSON_UNESCAPED_UNICODE), $mid]);
        json_out(['ok' => true, 'card' => $card]);
    }

    // DIRECT BOT CHAT (Lucif AI!)
    if ($route === 'bot/send' && $method === 'POST') {
        $text = trim((string) ($body['text'] ?? ''));
        if ($text === '')
            json_out(['ok' => false, 'error' => 'Pesan kosong.'], 422);

        $pdo->prepare('INSERT INTO bot_messages (user_id, sender_is_bot, sender_name, text) VALUES (?, 0, ?, ?)')
            ->execute([$uid, explode(' ', $user['display_name'])[0], $text]);

        $res = execute_bot_action($pdo, $cfg, $user, $text, false);
        $cJson = $res['card'] ? json_encode($res['card'], JSON_UNESCAPED_UNICODE) : null;
        $pdo->prepare('INSERT INTO bot_messages (user_id, sender_is_bot, sender_name, text, card_json) VALUES (?, 1, ?, ?, ?)')
            ->execute([$uid, $res['coachName'], $res['reply'], $cJson]);
        $bid = (int) $pdo->lastInsertId();

        json_out([
            'ok' => true,
            'usedAi' => $res['usedAi'],
            'xpGain' => $res['xpGain'],
            'botMessage' => [
                'id' => $bid,
                'senderId' => 'bot',
                'senderName' => $res['coachName'],
                'isBot' => true,
                'text' => $res['reply'],
                'card' => $res['card'],
                'sentAt' => date('Y-m-d H:i:s'),
            ],
        ]);
    }

    json_out(['ok' => false, 'error' => "Route tidak ditemukan: {$route}"], 404);
} catch (Throwable $e) {
    json_out(['ok' => false, 'error' => 'Server error: ' . $e->getMessage()], 500);
}

function _ensure_direct_thread(PDO $pdo, int $u1, int $u2): int
{
    $st = $pdo->prepare(
        'SELECT t.id FROM threads t
         JOIN thread_members m1 ON m1.thread_id = t.id AND m1.user_id = ?
         JOIN thread_members m2 ON m2.thread_id = t.id AND m2.user_id = ?
         WHERE t.kind = "direct" LIMIT 1'
    );
    $st->execute([$u1, $u2]);
    $existing = (int) ($st->fetchColumn() ?: 0);
    if ($existing > 0)
        return $existing;

    $pdo->prepare('INSERT INTO threads (kind, title, accent_color, has_bot, created_by) VALUES ("direct", "DM", "#6C5CE7", 1, ?)')
        ->execute([$u1]);
    $tid = (int) $pdo->lastInsertId();
    $ins = $pdo->prepare('INSERT IGNORE INTO thread_members (thread_id, user_id) VALUES (?, ?)');
    $ins->execute([$tid, $u1]);
    $ins->execute([$tid, $u2]);

    $pdo->prepare('INSERT INTO messages (thread_id, sender_id, sender_name, is_bot, text) VALUES (?, NULL, "BALAY", 1, ?)')
        ->execute([$tid, 'Kalian sekarang sudah berteman! Coba sapa atau tag @balay buat atur makan & lari bareng!']);
    return $tid;
}
