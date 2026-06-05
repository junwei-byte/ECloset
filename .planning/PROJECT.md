# ECloset

## What This Is

ECloset is a family electronic wardrobe app for iOS, positioned as a lightweight household ERP and storage dispatch system rather than a fashion styling product. It helps families map physical storage spaces, register clothing assets, search inventory globally, locate where items are stored, and track state changes across the household.

The primary users are households managing clothes across family members of different ages and needs. The product focuses on finding clothes, managing seasonal organization, handling size and fit changes, and deciding what should be washed, lent out, kept, or decluttered.

## Core Value

Family members can quickly know what clothes exist, who they belong to, what state they are in, and exactly where they are physically stored.

## Current State

v1.1 shipped on 2026-06-05 as the `iCloset` UI Refresh + MinIO Photos milestone. The product now has the v1.0 household wardrobe ERP foundation plus a refined iOS/iPadOS `iCloset` interface and a MinIO/S3-compatible private garment photo chain.

Implemented milestone archives:

- v1.0 MVP: `.planning/milestones/v1.0-ROADMAP.md`
- v1.1 iCloset UI Refresh + MinIO Photos: `.planning/milestones/v1.1-ROADMAP.md`

The current codebase has about 21k lines across Swift, TypeScript, shell, OpenAPI, and support scripts. Backend tests, OpenAPI/Prisma validation, XcodeBuildMCP iPhone/iPad simulator tests, backend-up photo smoke, and 28/28 Phase 13 screenshot evidence passed for v1.1. The remaining non-blocking operational caveat is to rerun `./scripts/verify-release.sh` in an unrestricted local shell before final release tagging because Corepack cache initialization is blocked in the Codex sandbox.

## Requirements

### Validated

- Custom tree-based physical storage mapping, such as master bedroom -> wardrobe -> drawer A. - v1.0
- Low-friction clothing asset intake with owner, category, season, size status, lifecycle state, current physical location, and protected photos. - v1.0
- Family member model that supports assigning clothes to different people in the same household. - v1.0
- Dynamic size and fit-status tracking for household garments across family members. - v1.0
- Multi-dimensional global search by owner, season, category, state, size status, and storage location. - v1.0
- Search results directly show or navigate to the physical storage path for each garment. - v1.0
- Clothing state transitions covering in closet, to wash, lent out, and declutter candidate, with history. - v1.0
- Cloud-backed household data sync boundary with bootstrap cache and simple last-write-wins conflict policy. - v1.0
- Backend API and data model designed around household inventory, storage nodes, garments, family members, and state history. - v1.0
- iOS client for v1 supports both iPhone and iPad. - v1.0
- User-visible app branding consistently presents `iCloset` while internal technical identifiers remain intentionally unchanged. - v1.1
- Shared iCloset visual system provides tokens, components, availability-gated Liquid Glass primitives, accessibility floors, and light/dark support. - v1.1
- Core iPhone/iPad inventory screens are refreshed around the selected Swiss inventory command-center direction while preserving household workflows. - v1.1
- Backend garment photos use MinIO/S3-compatible object storage with PostgreSQL metadata, household-scoped authorization, OpenAPI coverage, tests, and cleanup. - v1.1
- iOS photo intake/display uses backend-authorized upload intents, temporary PUT, confirm-upload, read-access refresh, retry/remove, set-primary, and remote thumbnails without exposing storage internals. - v1.1
- v1.1 release verification covers iPhone/iPad light/dark screenshots, backend-up photo smoke, storage leakage scans, and generic remote photo failure recovery. - v1.1

### Active

- [ ] Define the next milestone requirements.
- [ ] Decide production deployment target for backend, PostgreSQL, and object storage.
- [ ] Decide minimum supported iOS/iPadOS version before App Store preparation.
- [ ] Complete real-device/manual release checklist sign-off for PhotosPicker/camera, privacy copy, Apple Sign In provider behavior, and release owner approval.

### Out of Scope

- Android client - v1 is iOS-only to keep mobile implementation focused.
- Web management console - useful later for bulk operations, but not required for the first mobile workflow.
- Fashion outfit recommendation or styling feed - deliberately outside the core household ERP positioning.
- Marketplace resale, donation logistics, or external shipping flows - decluttering can be tracked, but external disposal workflows are deferred.
- Real-time collaborative editing - v1 can use normal cloud sync and simple last-write conflict handling.
- Smart closet hardware, RFID, NFC, or QR label dependency - physical storage must work without additional hardware.

## Context

The product solves a household operations problem: clothing inventory grows faster than memory can track, different family members have different categories and seasonal storage needs, sizes and fit can change over time, and family members often know an item exists but not where it is. Existing wardrobe apps often emphasize style, outfits, or personal fashion catalogs; this project instead treats garments as household assets stored in physical locations.

The first implementation should support a complete ERP foundation: storage nodes, assets, family members, searchable attributes, state transitions, and cloud synchronization. The v1 client should support both iPhone and iPad because clothing browsing and storage review may benefit from the larger iPad display. The system should include a backend API because the selected product direction requires cloud sync and household sharing across multiple iOS devices.

The data model is central. Storage locations are a user-defined tree. Garments are assets linked to owner, category, season, dynamic size status, current storage node, and lifecycle state. State changes should be recorded so important transitions such as lent out, to wash, or declutter candidate are auditable enough for household use.

## Next Milestone Goals

The next milestone is not defined yet. Likely candidates to discuss are production deployment/release readiness, real-device App Store preparation, object-storage thumbnail variants, sync conflict policy hardening, or post-v1.1 UI polish. Start the next milestone through `$gsd-new-milestone` so requirements and roadmap are freshly scoped instead of inheriting v1.1 assumptions.

## Constraints

- **Client platform**: v1 supports iOS on both iPhone and iPad - no Android or Web product surface in the first release.
- **Architecture**: Build iOS App plus backend API - cloud sync and household sharing require server-side identity, persistence, and synchronization.
- **Product positioning**: Household ERP and storage dispatch first - do not let fashion styling features drive the core roadmap.
- **Data structure**: Storage must be represented as a custom tree - fixed room/closet templates are insufficient.
- **Domain model**: Clothing size and fit status must support household members regardless of gender or age.
- **Modularity**: Code should be modular, high cohesion, low coupling, and aligned with mainstream design patterns.
- **v1 conflict handling**: Multi-device sync can use a simple deterministic policy such as last-write-wins plus state history; real-time collaborative conflict resolution is deferred.

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Position as household lightweight ERP, not fashion styling | The core pain is finding, organizing, and operating clothing inventory at home | Validated in v1.0 |
| Build iOS client for both iPhone and iPad in v1 | iPhone supports fast daily entry and lookup; iPad provides a better browsing and review surface | Validated in v1.0 |
| Include backend API and cloud sync from v1 | Household sharing and multi-device usage need a server-side identity and sync boundary | Validated in v1.0 |
| Treat physical storage as a custom tree | Real homes have nested and irregular storage structures | Validated in v1.0 |
| Model clothing as household assets | Enables search, ownership, state transitions, and location dispatch | Validated in v1.0 |
| Include full ERP foundation in v1 | User selected the Full ERP Base scope rather than a narrow inventory-only MVP | Validated in v1.0 |
| Exclude styling and outfit recommendation from v1 | Prevents scope drift away from the household operations problem | Validated in v1.0 |
| Define the target user as the household, not a gender or age group | The app manages clothes across family members with different ages and needs | Validated in v1.0 |
| Use `iCloset` as the user-visible app name from v1.1 | The name better matches Apple-style iOS app naming while preserving the existing ECloset project/repo identity for now | Validated in Phase 9 |
| Apply Liquid Glass selectively | Apple-style glass should support interaction and hierarchy, not reduce inventory readability by making every content card translucent | Validated in Phase 9 |
| Use backend-authorized MinIO/S3-compatible storage for garment photos | Keeps private photo bytes outside PostgreSQL and prevents client-side storage credentials | Validated in v1.1 |
| Use XcodeBuildMCP as iOS simulator authority in this environment | Direct shell simulator access is unreliable in Codex sandbox; XcodeBuildMCP produced stable iPhone/iPad build, test, UI-tree, and screenshot evidence | Validated in v1.1 |
| Keep remote photo user errors generic | Confirmation failures, URL expiry, and provider internals should be visible in backend audit/debug evidence, not surfaced to users | Validated in v1.1 |

## Evolution

This document evolves at phase transitions and milestone boundaries.

**After each phase transition** (via `$gsd-transition`):
1. Requirements invalidated? -> Move to Out of Scope with reason
2. Requirements validated? -> Move to Validated with phase reference
3. New requirements emerged? -> Add to Active
4. Decisions to log? -> Add to Key Decisions
5. "What This Is" still accurate? -> Update if drifted

**After each milestone** (via `$gsd-complete-milestone`):
1. Full review of all sections
2. Core Value check - still the right priority?
3. Audit Out of Scope - reasons still valid?
4. Update Context with current state

---
*Last updated: 2026-06-05 after v1.1 milestone archive*
