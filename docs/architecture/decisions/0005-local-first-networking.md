# ADR 0005: Local-first networking and device pairing

- **Status:** Accepted
- **Date:** 2026-12-14
- **Scope:** Discovery, pairing, control traffic, data transfer, and future transport extensions

## Context

EMRA's initial product must work between devices on a local network without requiring Internet access, hosted APIs, a cloud database, or an account service. The coordinating computer provides the local control point. Phones, tablets, and other computers connect to it and contribute only the capabilities their software and hardware support.

The connection experience should be simple for a non-technical user: open the desktop application, scan a QR code in the client, approve the device, and begin managing it. The user should not need to enter IP addresses, configure SSH, or use a terminal.

A local network is not automatically secure. Devices can be untrusted, the same Wi-Fi can contain unrelated clients, and QR codes can be photographed or replayed. Pairing, identity, authorization, and revocation must therefore be first-class features.

## Decision

Use a local-first network model with these properties:

- The coordinator service listens on local network interfaces only when a cluster is active and configured to accept peers.
- A device can bootstrap its first connection by scanning a short-lived QR invitation.
- Local discovery may use mDNS/DNS-SD, with Android Network Service Discovery APIs where available.
- QR pairing and automatic rediscovery are separate mechanisms. QR establishes trust; discovery helps a previously paired device find the coordinator again.
- Control traffic uses a versioned, language-independent protocol. Protocol Buffers are the preferred message schema; gRPC is the initial control-transport candidate.
- Bulk workload data uses a separate, bounded transfer path with chunking, integrity verification, and resumability.
- All paired devices have unique identities and can be individually revoked.
- No part of local operation depends on an Internet service.

The exact transport and discovery library may be adjusted during implementation, but the trust and local-first requirements are invariant.

## Connection model

### 1. Discovery

The desktop coordinator advertises a local service using a versioned service type. Compatible clients may discover it through mDNS/DNS-SD. Discovery records are hints, not proof of identity.

Networks that block multicast or isolate wireless clients may prevent automatic discovery or direct peer traffic. The UI must provide a clear connection-failure explanation and should support scanning a fresh QR invitation when discovery is unavailable. EMRA cannot bypass router client isolation or firewall rules.

### 2. QR invitation

The desktop creates a temporary pairing invitation. The QR payload should contain only the data required to reach and authenticate the one-time pairing exchange, such as:

- Protocol and invitation format version.
- Coordinator address and port on the local network.
- A cryptographically random, short-lived, single-use pairing token.
- Coordinator public-key or certificate fingerprint information.
- Invitation expiration.

The QR code must not contain a permanent shared password, a long-lived private key, or an unrestricted authorization token. Invitations expire and are invalidated after use or revocation.

The coordinator presents the identity of the joining device and requires explicit user approval unless the user has deliberately enabled a clearly scoped automatic-approval policy.

### 3. Authenticated session

The connection uses encrypted transport and verifies the coordinator identity established during pairing. Each worker receives its own identity credential. The coordinator authenticates the peer and applies an authorization policy before allowing it to report resources or receive work.

A practical implementation may use TLS with pinned or mutually authenticated device identity. The specific certificate lifecycle and cryptographic implementation must be reviewed before release. Do not invent a custom cryptographic protocol.

Credentials must be stored in platform-protected storage where available. Pairing tokens, private keys, and authorization material must never be written to ordinary logs or included in telemetry.

### 4. Reconnection and revocation

After pairing, a device should reconnect to the known coordinator identity when it is discoverable on the LAN. A changed IP address must not create a new trust relationship. The coordinator can revoke one device without resetting all other pairings.

The UI should show the device name, platform, last-seen time, connection state, resource-sharing policy, and a clear remove/revoke action.

## Control plane and data plane

The **control plane** carries pairing, identity, device capability reports, heartbeats, job submission, scheduling instructions, task states, cancellation, and policy updates. It should use bounded messages and explicit protocol versions.

The **data plane** moves project files, task inputs, intermediate outputs, and artifacts. It must support:

- Chunked transfers with configurable limits.
- Content hashes and integrity checks.
- Resume after a dropped connection.
- Duplicate suppression through content-addressed caching where useful.
- Per-job storage quotas and cleanup.
- Backpressure when the receiving device cannot accept more data.
- Authorization tied to the job and device identity.

Do not send large binary payloads as base64 fields inside ordinary JSON control messages. Task metadata and file contents have different performance, memory, and security requirements.

## Local-only operation

The coordinator must not require external DNS, hosted authentication, a vendor cloud, or remote model hosting to form a local cluster. A user can connect devices through a private router or supported local hotspot with no Internet connection.

Local operation still depends on network configuration. Guest networks, client isolation, restrictive firewalls, VPN routing, or different subnets may prevent peer-to-peer connectivity. EMRA should detect and explain these conditions where possible rather than silently falling back to an Internet service.

## Security requirements

- Default to binding on the intended LAN interfaces, not all public interfaces.
- Require authenticated pairing before accepting workload execution.
- Use per-device authorization and revocation.
- Validate every network message and enforce size, rate, and concurrency limits.
- Separate read-only telemetry from job-execution permissions.
- Do not expose arbitrary remote shell execution.
- Protect the coordinator's local API from unrelated local processes where the platform supports authenticated IPC.
- Log security-relevant events without logging secrets or sensitive workload contents.
- Treat workload inputs and files as untrusted, even when sent by a paired device.
- Apply OS firewall guidance and provide clear network diagnostics.

A trusted home network reduces some exposure but does not replace authentication or authorization.

## Future remote connectivity

Remote connectivity is explicitly outside the initial local-only implementation. If a future EMRA Cloud or remote relay is introduced, it must be an optional transport extension with separately documented consent, identity, access control, data handling, and billing implications.

The local coordinator, pairing model, workload contract, and local execution path must continue to work if the remote extension is disabled or unavailable. No core crate should require a cloud endpoint.

## Consequences

### Benefits

- Local clusters can operate without an Internet connection.
- QR pairing reduces onboarding friction.
- Device identity and authorization are explicit.
- Control and bulk data can be optimized independently.
- The network layer can support multiple device types without coupling the UI to transport details.

### Costs and constraints

- mDNS is not reliable on every network and cannot cross arbitrary routing or client-isolation boundaries.
- Certificate and key lifecycle management requires careful implementation.
- LAN transfer performance is constrained by Wi-Fi quality and device radios.
- Android background networking and process lifecycle remain OS-controlled.
- Protocol versioning and compatibility tests are required.

## Alternatives considered

- **Manual IP and port entry:** rejected as the primary onboarding flow because it is error-prone; it may remain as a troubleshooting option.
- **SSH-based worker management:** rejected as the general worker protocol. SSH does not provide the product-level pairing, capability advertisement, job contract, mobile lifecycle, or task authorization required by EMRA.
- **Cloud-coordinated discovery:** rejected because it would make local operation depend on Internet reachability and an external control plane.
- **One shared token for every device:** rejected because compromise of one device would expose the cluster and individual revocation would be difficult.

## Revisit when

Revisit transport details after interoperability tests across Linux, Windows, macOS, and Android. Revisit security details only through an explicit security review and threat model.

## References

- [Android Network Service Discovery](https://developer.android.com/develop/connectivity/wifi/use-nsd)
- [Protocol Buffers language guide](https://protobuf.dev/programming-guides/proto3/)
