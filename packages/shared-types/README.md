# Shared types

This package is reserved for stable **TypeScript types used by EMRA's frontend packages and applications**.

It currently contains documentation only. There is no package manifest, type source, generator, or published API.

## What belongs here

Keep types that express frontend-facing concepts and are consumed by more than one TypeScript package:

- Cluster and device view models.
- Workload and job summaries used by the interface.
- Resource telemetry presentation models.
- Shared identifiers, discriminated unions, and frontend error shapes.
- TypeScript types generated from versioned API or schema contracts, when those types are needed by frontend code.

Prefer small, named, cohesive modules over a single global types file.

## Source of truth

Cross-language contracts are owned by schemas/. Rust, Kotlin, and TypeScript must agree on wire formats through those versioned definitions.

Do not copy protocol message definitions into this package and maintain them by hand. Generate TypeScript wire types from the schema or API contract, then keep them clearly separated from frontend view models.

A protocol message and a UI model are not necessarily the same thing. The UI may need formatted labels, derived status, optional presentation fields, or normalized state. Keep those mappings explicit rather than changing the wire format to satisfy a component.

## What does not belong here

Do not place:

- Rust or Kotlin implementation types.
- Database entities or private coordinator state.
- React components or hooks.
- API transport logic, fetch wrappers, or event subscriptions.
- Workload scheduling and resource-allocation algorithms.
- Generated files intended to be compiled only by Rust or Gradle.

Keep domain logic in the system that owns it. Shared TypeScript types describe frontend contracts; they do not make TypeScript the authority for cluster behavior.

## Package integration

When actual consumers exist, create the package manifest under packages/shared-types and export deliberate entry points. The root pnpm workspace already includes packages/*.

Avoid adding dependencies unless a concrete type-generation or validation requirement justifies them. Keep generated files reproducible, identify their source schemas, and never edit generated output manually.

## Compatibility

Treat exported types as a public contract between frontend packages. Prefer additive changes, explicit deprecation, and versioned boundaries where a breaking change is unavoidable.

Use discriminated unions for state variants and errors where that improves exhaustiveness. Avoid weakening types with broad any, unexplained optional properties, or duplicated string literals.
