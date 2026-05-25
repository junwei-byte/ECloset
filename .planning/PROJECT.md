# ECloset

## What This Is

ECloset is a family electronic wardrobe app for iOS, positioned as a lightweight household ERP and storage dispatch system rather than a fashion styling product. It helps families map physical storage spaces, register clothing assets, search inventory globally, locate where items are stored, and track state changes across the household.

The primary users are households managing clothes across family members of different ages and needs. The product focuses on finding clothes, managing seasonal organization, handling size and fit changes, and deciding what should be washed, lent out, kept, or decluttered.

## Core Value

Family members can quickly know what clothes exist, who they belong to, what state they are in, and exactly where they are physically stored.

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

### Active

- [ ] Define v1.1 requirements through `$gsd-new-milestone`.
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

## Current State

v1.0 MVP shipped on 2026-05-25 as a local milestone archive. The implemented system includes the universal iOS/iPadOS app, NestJS backend, OpenAPI contract, Prisma/PostgreSQL schema, household identity and authorization boundary, storage tree, garment intake with protected photos, search/path navigation, garment state transitions/history, review organization, and release-hardening evidence.

The current codebase has about 14k lines of Swift/TypeScript/Python source and tests. Backend automated tests and OpenAPI/Prisma validation pass in the recorded release evidence. iPhone and iPad simulator suites pass through XcodeBuildMCP. Direct shell `corepack pnpm verify:release` remains blocked in the Codex sandbox at CoreSimulator access and should be rerun outside this sandbox or replaced by the XcodeBuildMCP evidence for local audit purposes.

## Next Milestone Goals

The next milestone should start from fresh requirements. Candidate areas are production deployment, real-device release sign-off, production object storage, provider-level Sign in with Apple validation, CI wiring for the release gate, and any product refinements discovered during household usage.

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
*Last updated: 2026-05-25 after v1.0 milestone completion*
