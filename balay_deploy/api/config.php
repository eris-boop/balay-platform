<?php
// Configure these variables in the server environment.
return [
    'db_host' => getenv('DB_HOST') ?: '127.0.0.1',
    'db_port' => (int) (getenv('DB_PORT') ?: 3306),
    'db_name' => getenv('DB_NAME') ?: '',
    'db_user' => getenv('DB_USER') ?: '',
    'db_pass' => getenv('DB_PASS') ?: '',
    'ai_base_url' => getenv('AI_BASE_URL') ?: '',
    'ai_api_key' => getenv('AI_API_KEY') ?: '',
    'ai_model' => getenv('AI_MODEL') ?: 'lucif-flash',
];
