use std::{
    env,
    error::Error,
    net::SocketAddr,
    process,
    sync::Arc,
    time::Instant,
};

use axum::{
    extract::State,
    http::StatusCode,
    response::Json,
    routing::get,
    Router,
};
use serde_json::{json, Value};
use tokio::net::TcpListener;

const DEFAULT_BIND_ADDRESS: &str = "127.0.0.1:4765";

#[tokio::main]
async fn main() {
    if let Err(error) = run().await {
        eprintln!("emra-daemon: {error}");
        process::exit(1);
    }
}

async fn run() -> Result<(), Box<dyn Error>> {
    let bind_address = configured_bind_address().map_err(|error| {\n        std::io::Error::new(std::io::ErrorKind::InvalidInput, error)\n    })?;
    let listener = TcpListener::bind(bind_address).await?;
    let local_address = listener.local_addr()?;
    let started_at = Arc::new(Instant::now());

    let app = Router::new()
        .route("/healthz", get(health))
        .route("/v1/status", get(status))
        .with_state(started_at);

    println!("EMRA-D listening on http://{local_address}");
    println!("The initial API is read-only and bound to loopback.");

    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await?;

    println!("EMRA-D stopped cleanly.");
    Ok(())
}

fn configured_bind_address() -> Result<SocketAddr, String> {
    let mut address = env::var("EMRA_DAEMON_BIND")
        .unwrap_or_else(|_| DEFAULT_BIND_ADDRESS.to_owned());
    let mut args = env::args().skip(1);

    while let Some(argument) = args.next() {
        match argument.as_str() {
            "--bind" => {
                address = args
                    .next()
                    .ok_or_else(|| "expected an address after --bind".to_owned())?;
            }
            "--help" | "-h" => {
                println!(
                    "EMRA-D local coordinator daemon\n\n\
                     Usage: emra-daemon [--bind 127.0.0.1:4765]\n\n\
                     Environment: EMRA_DAEMON_BIND (default: {DEFAULT_BIND_ADDRESS})\n\n\
                     Only loopback addresses are accepted until authenticated remote access exists."
                );
                process::exit(0);
            }
            "--version" | "-V" => {
                println!("emra-daemon {}", env!("CARGO_PKG_VERSION"));
                process::exit(0);
            }
            unknown => return Err(format!("unknown argument: {unknown}")),
        }
    }

    parse_loopback_address(&address)
}

fn parse_loopback_address(value: &str) -> Result<SocketAddr, String> {
    let address: SocketAddr = value
        .parse()
        .map_err(|error| format!("invalid bind address {value:?}: {error}"))?;

    if !address.ip().is_loopback() {
        return Err(format!(
            "refusing non-loopback bind address {address}; remote access is disabled until device authentication is implemented"
        ));
    }

    Ok(address)
}

async fn health() -> StatusCode {
    StatusCode::NO_CONTENT
}

async fn status(State(started_at): State<Arc<Instant>>) -> Json<Value> {
    Json(json!({
        "service": "emra-daemon",
        "version": env!("CARGO_PKG_VERSION"),
        "apiVersion": "v1",
        "state": "ready",
        "uptimeSeconds": started_at.elapsed().as_secs(),
        "capabilities": {
            "health": true,
            "status": true,
            "devicePairing": false,
            "jobSubmission": false,
            "scheduling": false,
            "workerExecution": false
        }
    }))
}

async fn shutdown_signal() {
    let ctrl_c = async {
        if let Err(error) = tokio::signal::ctrl_c().await {
            eprintln!("failed to listen for Ctrl-C: {error}");
        }
    };

    #[cfg(unix)]
    {
        let mut terminate = tokio::signal::unix::signal(
            tokio::signal::unix::SignalKind::terminate(),
        )
        .expect("failed to register SIGTERM handler");

        tokio::select! {
            _ = ctrl_c => {},
            _ = terminate.recv() => {},
        }
    }

    #[cfg(not(unix))]
    ctrl_c.await;
}

#[cfg(test)]
mod tests {
    use super::parse_loopback_address;

    #[test]
    fn accepts_ipv4_loopback() {
        assert_eq!(
            parse_loopback_address("127.0.0.1:4765").unwrap().to_string(),
            "127.0.0.1:4765"
        );
    }

    #[test]
    fn accepts_ipv6_loopback() {
        assert_eq!(
            parse_loopback_address("[::1]:4765").unwrap().to_string(),
            "[::1]:4765"
        );
    }

    #[test]
    fn rejects_network_interfaces() {
        assert!(parse_loopback_address("0.0.0.0:4765").is_err());
        assert!(parse_loopback_address("192.168.1.10:4765").is_err());
    }

    #[test]
    fn rejects_invalid_addresses() {
        assert!(parse_loopback_address("localhost:4765").is_err());
        assert!(parse_loopback_address("not-an-address").is_err());
    }
}
