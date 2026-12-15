# Schemas and protocol definitions

This directory owns EMRA's **versioned, language-independent contracts**. Rust, Kotlin, and TypeScript implementations should derive their wire formats from the definitions here rather than maintain parallel copies.

The directory currently contains documentation only. No protocol files, generated bindings, or code-generation configuration have been added.

## Organization

Keep contracts grouped by format and compatibility boundary:

~~~text
schemas/
  protobuf/
    v1/
  json-schema/
~~~

Use Protocol Buffers for versioned device, coordinator, job, task, and worker messages where compact, typed cross-language communication is required.

Use JSON Schema for declarative documents such as workload manifests, configuration files, adapter metadata, and other JSON documents that need independent validation.

Do not place runtime implementation code, database migrations, generated language bindings, or application-specific UI models here.

## Contract ownership

Treat schemas as the source of truth for:

- Device identity and capability reports.
- Pairing and session-control messages.
- Workload submission and job lifecycle.
- Task dispatch, acknowledgement, progress, cancellation, and completion.
- Resource telemetry and policy declarations.
- Artifact metadata and transfer coordination.
- Versioned adapter manifests and configuration.

Keep protocol messages focused on data exchanged across process and language boundaries. Internal Rust structs, Kotlin UI state, and TypeScript view models may have different shapes, provided their mapping to the public contract is explicit.

## Versioning and compatibility

Version contracts deliberately. Prefer additive changes and define how older clients and workers behave when they encounter fields or enum values introduced by a newer version.

For Protocol Buffers:

- Never reuse a field number.
- Reserve removed field numbers and names.
- Prefer additive fields over changing the meaning or wire type of existing fields.
- Treat enum values and default behavior as compatibility-sensitive.
- Document when a new protocol version requires a coordinated rollout.

For JSON Schema:

- Give each independently versioned document a stable schema identifier.
- Define required and optional properties intentionally.
- Constrain values, formats, and extension points.
- Avoid silently changing the meaning of an existing field.
- Keep example documents valid against the schema they demonstrate.

A version in a path is a compatibility boundary, not a signal to create a new version for every minor extension.

## Code generation and validation

Generated bindings belong with their language-specific consumers or in an explicitly designated generated-code location. Mark generated files and record the schema and generator version used to produce them. Do not edit generated output manually.

Add reproducible generation and validation commands when the first contracts are introduced. The eventual workflow should:

1. Lint schema sources.
2. Check breaking changes against the previous released contract.
3. Generate Rust, Kotlin, and TypeScript bindings.
4. Fail CI when committed generated output is stale.
5. Run serialization and compatibility tests across languages.

Buf is a suitable tool to evaluate for Protocol Buffer linting and breaking-change checks. Select a standards-compliant JSON Schema validator with the first manifest implementation. Neither tool is installed or configured yet.

## Security considerations

A valid schema does not make a message trusted. Validate authorization, identity, bounds, paths, capabilities, and resource limits at runtime.

Avoid embedding secrets, access tokens, local credentials, or private machine paths in schemas or checked-in examples. Treat workload manifests and adapter metadata as untrusted input until validated by the coordinator and constrained by worker policy.

## Change process

When changing a contract, identify its producers and consumers before editing. Include a migration note for any compatibility-sensitive change, update cross-language fixtures, regenerate bindings, and test old/new combinations that are intended to interoperate.

Keep the canonical schema small and stable. Put implementation guidance in the relevant crate or application README rather than using protocol definitions as a substitute for architecture documentation.
