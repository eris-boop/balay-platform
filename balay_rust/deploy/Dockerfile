FROM rust:stable-slim-bookworm AS builder
WORKDIR /app
RUN apt-get update && apt-get install -y pkg-config libssl-dev && rm -rf /var/lib/apt/lists/*
COPY Cargo.toml Cargo.lock ./
COPY crates/balay-core ./crates/balay-core
COPY crates/balay-api-rs ./crates/balay-api-rs
RUN cargo build --locked --release --bin balay-api-rs

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y ca-certificates libssl3 && rm -rf /var/lib/apt/lists/*
WORKDIR /srv/balay
COPY --from=builder /app/target/release/balay-api-rs /usr/local/bin/balay-api-rs
RUN mkdir -p /srv/balay/uploads /srv/balay/downloads
ENV BIND_ADDR=0.0.0.0:8080
EXPOSE 8080
CMD ["balay-api-rs"]
