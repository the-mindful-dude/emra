# API client

This package is reserved for the **typed TypeScript client** used by EMRA's React applications to communicate with the local coordinator and related services.

It currently contains documentation only. No API client, package manifest, generated code, or transport implementation exists yet.

## Purpose

Provide one well-defined frontend boundary for operations such as:

- Reading cluster status, device capabilities, worker availability, and resource telemetry.
- Pairing and revoking devices through authorized coordinator operations.
- Submitting workloads, inspecting jobs, requesting cancellation, and reading task progress.
- Listing artifact metadata and requesting upload or download operations.
- Receiving versioned state updates and execution events.

The client should make the local API predictable for the UI. It should not duplicate coordinator business rules or expose internal Rust structures as a public frontend contract.

## Transport boundary

Select the transport with the first coordinator API implementation. It may use a local HTTP API, a streaming transport, or a narrowly defined Tauri bridge for platform-specific operations.

Keep transport details behind the client API. React components should not construct raw URLs, manage protocol framing, or invoke arbitrary Tauri commands.

The control plane and bulk-data plane should remain separate. Small requests, metadata, and state changes belong in the control API. Large project files, model artifacts, and render outputs should use a dedicated transfer path with progress, integrity checks, cancellation, and resumable behavior where supported.

## Contract ownership

The canonical cross-language wire contract belongs under schemas/. TypeScript protocol types should be generated from those definitions or from a deliberately versioned API schema.

The API client owns frontend ergonomics:

- Typed request and response methods.
- Error normalization and request cancellation.
- Session handling and connection lifecycle.
- Event subscriptions and stream reconnection policy.
- Pagination and bounded result handling.
- Mapping from wire DTOs into stable frontend-facing models where needed.

Keep generated wire DTOs distinct from view models. Do not manually maintain a second copy of protocol definitions in this package.

## Security expectations

A local network is not a trust boundary. Establish device identity during pairing and authenticate coordinator sessions. Do not treat possession of a LAN address as authorization.

Never log pairing secrets, private keys, bearer tokens, or sensitive project paths. Do not provide a generic method that executes shell strings or arbitrary filesystem paths on a worker.

The coordinator and worker remain responsible for authorization, validation, capability checks, and resource enforcement. Frontend validation improves usability but does not replace server-side validation.

## Package integration

When implemented, add the package manifest under packages/api-client so it is picked up by the root packages/* pnpm workspace pattern. Export a small public API and use workspace dependencies for other repository packages.

The client may depend on packages/shared-types for stable UI-facing types. It should not depend on the React component package.

Keep the network and IPC implementation replaceable so a future mobile client can implement the same protocol in Kotlin without depending on this TypeScript package.

## Validation

Test request serialization, response decoding, authentication failures, disconnections, retry behavior, cancellation, event ordering, and version compatibility. Use contract fixtures generated from schema definitions rather than hand-written examples that can drift.
