<?php
if (basename($_SERVER['SCRIPT_FILENAME'] ?? '') === 'schema.php') {
    http_response_code(403);
    exit('Forbidden');
}

function balay_ensure_schema(PDO $pdo): void {
    $queries = [
        "CREATE TABLE IF NOT EXISTS users (
            id INT AUTO_INCREMENT PRIMARY KEY,
            username VARCHAR(40) NOT NULL UNIQUE,
            email VARCHAR(190) NOT NULL UNIQUE,
            password_hash VARCHAR(255) NOT NULL,
            display_name VARCHAR(80) NOT NULL,
            phone VARCHAR(30) DEFAULT '',
            status_text VARCHAR(160) DEFAULT 'Aktif di Balay!',
            avatar_color VARCHAR(16) DEFAULT '#98DCF5',
            coach_id VARCHAR(20) DEFAULT 'kiko',
            meal_target INT DEFAULT 3,
            water_target INT DEFAULT 8,
            meal_reminder TINYINT(1) DEFAULT 1,
            run_reminder TINYINT(1) DEFAULT 1,
            bot_auto_join TINYINT(1) DEFAULT 1,
            xp INT DEFAULT 100,
            streak_days INT DEFAULT 1,
            last_seen DATETIME DEFAULT CURRENT_TIMESTAMP,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS sessions (
            token VARCHAR(96) PRIMARY KEY,
            user_id INT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            expires_at DATETIME NOT NULL,
            INDEX idx_sessions_user (user_id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS friendships (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            friend_id INT NOT NULL,
            status ENUM('pending','accepted') NOT NULL DEFAULT 'pending',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY uq_pair (user_id, friend_id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
            FOREIGN KEY (friend_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS threads (
            id INT AUTO_INCREMENT PRIMARY KEY,
            kind ENUM('direct','group') NOT NULL DEFAULT 'direct',
            title VARCHAR(100) NOT NULL,
            accent_color VARCHAR(16) DEFAULT '#6C5CE7',
            has_bot TINYINT(1) DEFAULT 1,
            created_by INT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS thread_members (
            thread_id INT NOT NULL,
            user_id INT NOT NULL,
            last_read_msg_id INT DEFAULT 0,
            joined_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (thread_id, user_id),
            FOREIGN KEY (thread_id) REFERENCES threads(id) ON DELETE CASCADE,
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS messages (
            id INT AUTO_INCREMENT PRIMARY KEY,
            thread_id INT NOT NULL,
            sender_id INT NULL,
            sender_name VARCHAR(80) NOT NULL,
            is_bot TINYINT(1) DEFAULT 0,
            text TEXT NOT NULL,
            reply_preview VARCHAR(240) NULL,
            card_json TEXT NULL,
            reaction VARCHAR(16) NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_msg_thread (thread_id, id),
            FOREIGN KEY (thread_id) REFERENCES threads(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_notes (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            title VARCHAR(180) NOT NULL,
            detail TEXT,
            time_label VARCHAR(20) DEFAULT '',
            category VARCHAR(20) DEFAULT 'harian',
            done TINYINT(1) DEFAULT 0,
            important TINYINT(1) DEFAULT 0,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_notes_user (user_id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_meal_slots (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            type VARCHAR(20) NOT NULL,
            time_label VARCHAR(20) NOT NULL,
            menu_hint VARCHAR(180) DEFAULT '',
            enabled TINYINT(1) DEFAULT 1,
            UNIQUE KEY uq_slot (user_id, type),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_meal_logs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            type VARCHAR(20) NOT NULL,
            name VARCHAR(160) NOT NULL,
            calories INT DEFAULT 400,
            logged_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_meals_user_date (user_id, logged_at),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_water (
            user_id INT NOT NULL,
            day_key VARCHAR(12) NOT NULL,
            glasses INT DEFAULT 0,
            PRIMARY KEY (user_id, day_key),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_runs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            title VARCHAR(160) NOT NULL,
            day_label VARCHAR(40) DEFAULT 'Hari ini',
            time_label VARCHAR(20) DEFAULT '17:00',
            target_km DECIMAL(5,2) DEFAULT 3.50,
            target_minutes INT DEFAULT 25,
            location VARCHAR(120) DEFAULT 'Taman Kota',
            completed TINYINT(1) DEFAULT 0,
            actual_seconds INT DEFAULT 0,
            friend_ids_json TEXT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_runs_user (user_id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS bot_messages (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            sender_is_bot TINYINT(1) DEFAULT 0,
            sender_name VARCHAR(80) NOT NULL,
            text TEXT NOT NULL,
            card_json TEXT NULL,
            reaction VARCHAR(16) NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_bot_user (user_id, id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_events (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            title VARCHAR(180) NOT NULL,
            notes TEXT,
            event_date VARCHAR(12) NOT NULL,
            start_time VARCHAR(10) NOT NULL DEFAULT '09:00',
            end_time VARCHAR(10) NOT NULL DEFAULT '10:00',
            location VARCHAR(120) DEFAULT '',
            color_hex VARCHAR(16) DEFAULT '#9AB4FF',
            category VARCHAR(24) DEFAULT 'kegiatan',
            completed TINYINT(1) DEFAULT 0,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_events_user_date (user_id, event_date),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_learning (
            user_id INT NOT NULL,
            lang VARCHAR(8) NOT NULL,
            level INT DEFAULT 1,
            xp INT DEFAULT 0,
            completed_nodes_json TEXT NULL,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (user_id, lang),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",
        "CREATE TABLE IF NOT EXISTS user_habits (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            title VARCHAR(140) NOT NULL,
            icon_key VARCHAR(24) DEFAULT 'star',
            color_hex VARCHAR(16) DEFAULT '#7BE2BA',
            streak INT DEFAULT 0,
            last_done_date VARCHAR(12) DEFAULT '',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_habits_user (user_id),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS user_focus_logs (
            id INT AUTO_INCREMENT PRIMARY KEY,
            user_id INT NOT NULL,
            label VARCHAR(120) DEFAULT 'Fokus Belajar',
            minutes INT DEFAULT 25,
            day_key VARCHAR(12) NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_focus_user_day (user_id, day_key),
            FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS calls (
            id INT AUTO_INCREMENT PRIMARY KEY,
            thread_id INT NULL,
            caller_id INT NOT NULL,
            callee_id INT NOT NULL,
            kind VARCHAR(16) DEFAULT 'audio',
            status VARCHAR(20) DEFAULT 'ringing',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            INDEX idx_calls_callee (callee_id, status),
            INDEX idx_calls_caller (caller_id, status),
            FOREIGN KEY (caller_id) REFERENCES users(id) ON DELETE CASCADE,
            FOREIGN KEY (callee_id) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",

        "CREATE TABLE IF NOT EXISTS call_signals (
            id INT AUTO_INCREMENT PRIMARY KEY,
            call_id INT NOT NULL,
            sender_id INT NOT NULL,
            signal_type VARCHAR(24) NOT NULL,
            payload_json MEDIUMTEXT NOT NULL,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            INDEX idx_sig_call (call_id, id),
            FOREIGN KEY (call_id) REFERENCES calls(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci",
    ];

    foreach ($queries as $sql) {
        $pdo->exec($sql);
    }

    // Safe idempotent migrations for v5.0.0 & v6.0.0 (macros + sugar + sodium + recurring events!)
    $migrations = [
        "ALTER TABLE users ADD COLUMN sugar_target INT DEFAULT 25",
        "ALTER TABLE user_meal_logs ADD COLUMN carbs_g INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN sugar_g INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN protein_g INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN fat_g INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN fiber_g INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN sodium_mg INT DEFAULT 0",
        "ALTER TABLE user_meal_logs ADD COLUMN health_score INT DEFAULT 7",
        "ALTER TABLE user_meal_logs ADD COLUMN glycemic_level VARCHAR(16) DEFAULT 'sedang'",
        "ALTER TABLE user_meal_logs ADD COLUMN ai_tip VARCHAR(240) DEFAULT ''",
        "ALTER TABLE user_events ADD COLUMN repeat_days VARCHAR(32) DEFAULT ''",
        "ALTER TABLE user_events ADD COLUMN completed_dates_json TEXT NULL",
    ];
    foreach ($migrations as $m) {
        try {
            $pdo->exec($m);
        } catch (Throwable $ignore) {
            // Column already exists
        }
    }
}
