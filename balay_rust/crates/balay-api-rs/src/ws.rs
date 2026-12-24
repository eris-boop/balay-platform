use serde::Serialize;
use serde_json::Value;
use tokio::sync::broadcast;

#[derive(Clone, Debug, Serialize)]
pub struct WsEvent {
    pub target_user_id: i64,
    pub event: String,
    pub payload: Value,
}

#[derive(Clone)]
pub struct WsHub {
    tx: broadcast::Sender<WsEvent>,
}

impl Default for WsHub {
    fn default() -> Self {
        Self::new()
    }
}

impl WsHub {
    pub fn new() -> Self {
        let (tx, _) = broadcast::channel(512);
        Self { tx }
    }

    pub fn subscribe(&self) -> broadcast::Receiver<WsEvent> {
        self.tx.subscribe()
    }

    pub fn push(&self, target_user_id: i64, event: &str, payload: Value) {
        let _ = self.tx.send(WsEvent {
            target_user_id,
            event: event.to_string(),
            payload,
        });
    }
}
