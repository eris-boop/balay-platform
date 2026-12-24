use std::env;

#[derive(Clone, Debug)]
pub struct AppConfig {
    pub database_url: String,
    pub bind_addr: String,
    pub ai_base_url: String,
    pub ai_api_key: String,
    pub ai_model: String,
    pub public_base_url: String,
    pub uploads_dir: String,
    pub downloads_dir: String,
}

impl AppConfig {
    pub fn from_env() -> Result<Self, String> {
        let _ = dotenvy::dotenv();
        let database_url = env::var("DATABASE_URL")
            .map_err(|_| "DATABASE_URL wajib diisi di .env".to_string())?;
        Ok(Self {
            database_url,
            bind_addr: env::var("BIND_ADDR").unwrap_or_else(|_| "0.0.0.0:8080".to_string()),
            ai_base_url: env::var("AI_BASE_URL").unwrap_or_default().trim_end_matches('/').to_string(),
            ai_api_key: env::var("AI_API_KEY").unwrap_or_default().trim().to_string(),
            ai_model: env::var("AI_MODEL").unwrap_or_else(|_| "lucif-flash".to_string()),
            public_base_url: env::var("PUBLIC_BASE_URL")
                .unwrap_or_else(|_| "https://api.example.com".to_string())
                .trim_end_matches('/')
                .to_string(),
            uploads_dir: env::var("UPLOADS_DIR").unwrap_or_else(|_| "./uploads".to_string()),
            downloads_dir: env::var("DOWNLOADS_DIR").unwrap_or_else(|_| "./downloads".to_string()),
        })
    }
}
