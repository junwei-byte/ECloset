<!-- GSD:project-start source:PROJECT.md -->
## Project

**ECloset**

ECloset is a family electronic wardrobe app for iOS, positioned as a lightweight household ERP and storage dispatch system rather than a fashion styling product. It helps families map physical storage spaces, register clothing assets, search inventory globally, locate where items are stored, and track state changes across the household.

The primary users are households managing clothes across family members of different ages and needs. The product focuses on finding clothes, managing seasonal organization, handling size and fit changes, and deciding what should be washed, lent out, kept, or decluttered.

**Core Value:** Family members can quickly know what clothes exist, who they belong to, what state they are in, and exactly where they are physically stored.

### Constraints

- **Client platform**: v1 supports iOS on both iPhone and iPad - no Android or Web product surface in the first release.
- **Architecture**: Build iOS App plus backend API - cloud sync and household sharing require server-side identity, persistence, and synchronization.
- **Product positioning**: Household ERP and storage dispatch first - do not let fashion styling features drive the core roadmap.
- **Data structure**: Storage must be represented as a custom tree - fixed room/closet templates are insufficient.
- **Domain model**: Clothing size and fit status must support household members regardless of gender or age.
- **Modularity**: Code should be modular, high cohesion, low coupling, and aligned with mainstream design patterns.
- **v1 conflict handling**: Multi-device sync can use a simple deterministic policy such as last-write-wins plus state history; real-time collaborative conflict resolution is deferred.
<!-- GSD:project-end -->

<!-- GSD:stack-start source:research/STACK.md -->
## Technology Stack

## Recommended Stack
### Core Technologies
| Technology | Version | Purpose | Why Recommended |
|------------|---------|---------|-----------------|
| Swift | Xcode 26.x toolchain | iOS/iPadOS app language | Native Apple development, strong type safety, best integration with SwiftUI and platform APIs |
| SwiftUI | Current iOS/iPadOS SDK | App UI across iPhone and iPad | Declarative UI, adaptive layout support, good fit for NavigationSplitView and inventory browsing |
| SwiftData | Current iOS/iPadOS SDK | Local persistence/cache | Native model persistence for offline read/write, draft creation, and later sync reconciliation |
| Node.js | 24 LTS | Backend runtime | Current LTS line, mature TypeScript ecosystem, good fit for modular API development |
| NestJS | Current stable | Backend application framework | Module/controller/service pattern maps cleanly to household, storage, garment, member, and state domains |
| PostgreSQL | 18 current docs line | Primary relational database | Strong constraints, transactions, recursive queries for storage trees, JSONB support for flexible metadata |
| Prisma ORM | Current stable | Database schema and migrations | Type-safe TypeScript access and migrations; supports PostgreSQL well |
| OpenAPI 3.1 | Current spec | API contract | Keeps iOS and backend integration explicit, testable, and documentation-friendly |
### Supporting Libraries and Platform APIs
| Library/API | Version | Purpose | When to Use |
|-------------|---------|---------|-------------|
| URLSession | Apple platform API | HTTP client | iOS API calls, async request/response, auth token handling |
| PhotosPicker | Apple PhotosUI API | Low-friction photo selection | Clothing image intake from user photo library |
| AVFoundation camera capture | Apple platform API | Direct photo capture | Capture garment photos during intake if PhotosPicker is insufficient |
| AuthenticationServices / Sign in with Apple | Apple platform API | Apple identity integration | Recommended if v1 uses Apple-first account creation on iOS |
| SwiftUI searchable | Apple platform API | In-app search | Global inventory search and filtered lists |
| S3-compatible object storage | Provider-specific | Garment image storage | Store original/resized images outside PostgreSQL; persist URLs/keys in database |
### Development Tools
| Tool | Purpose | Notes |
|------|---------|-------|
| Xcode 26.x | iOS/iPadOS build, testing, simulator | Build with current SDK; set deployment target during phase planning |
| Swift Package Manager | iOS dependency management | Prefer first-party APIs; keep external packages minimal |
| npm/pnpm | Backend package management | Use a locked package manager and lockfile from the first backend commit |
| Prisma Migrate | Database migrations | Schema changes must be migration-driven from day one |
| OpenAPI generator or typed client | iOS/backend contract sync | Generate or validate client DTOs after API contract stabilizes |
## Installation Shape
- SwiftUI lifecycle
- SwiftData enabled for local models/cache
- Universal iOS target for iPhone and iPad
## Alternatives Considered
| Recommended | Alternative | When to Use Alternative |
|-------------|-------------|-------------------------|
| Node.js + NestJS | Go + Gin/Fiber | Use Go if backend throughput and operational simplicity matter more than TypeScript DTO velocity |
| Node.js + NestJS | Java + Spring Boot | Use Spring if enterprise identity, strict layered architecture, or JVM deployment standards are required |
| PostgreSQL | MongoDB | Use document DB only if most entities are schema-fluid; ECloset has strong relational ownership/location/state relationships |
| Custom backend sync | CloudKit-only sync | CloudKit is viable for Apple-only personal apps, but custom backend gives better household identity, API control, and future extensibility |
| SwiftData local cache | Core Data direct | Use Core Data if SwiftData limitations block sync modeling or advanced migrations |
## What NOT to Use
| Avoid | Why | Use Instead |
|-------|-----|-------------|
| Image blobs in PostgreSQL | Bloats backups and hurts API/database performance | Object storage plus image metadata rows |
| Fixed location templates only | Real households have irregular nesting | User-defined storage tree |
| Styling/outfit-first data model | Pulls schema away from inventory operations | Asset, location, owner, state, history model |
| Real-time collaborative sync in v1 | High complexity without core value payoff | Normal cloud sync plus clear conflict rules |
| Local-only storage | Conflicts with selected cloud sync and household sharing requirement | Backend API plus local cache |
## Stack Patterns by Variant
- Use NestJS modular monolith, PostgreSQL, Prisma, and object storage.
- Use SwiftData as a local cache/draft store and sync through REST endpoints.
- Re-evaluate CloudKit.
- This would trade backend control for faster Apple ecosystem sync.
- Add image resizing pipeline and thumbnail variants early.
- Keep original image retention and deletion rules explicit.
## Version Compatibility
| Package/Platform | Compatible With | Notes |
|------------------|-----------------|-------|
| Xcode 26.x SDK | Current iOS/iPadOS 26 SDK family | Deployment target remains a product decision; build with current toolchain |
| SwiftData | iOS 17+ family APIs | If supporting older iOS is required, Core Data becomes the safer fallback |
| Node.js 24 LTS | Current NestJS/Prisma TypeScript stack | Pin exact Node version in `.nvmrc` or toolchain config during implementation |
| PostgreSQL 18 | Prisma PostgreSQL connector | Validate generated migrations in CI before app code depends on them |
| OpenAPI 3.1 | NestJS Swagger/OpenAPI tooling | Keep API schema generated or checked as part of backend tests |
## Sources
- [Apple SwiftUI documentation](https://developer.apple.com/documentation/swiftui) - platform UI model and adaptive app foundation.
- [Apple SwiftData documentation](https://developer.apple.com/documentation/swiftdata) - native persistence model.
- [Apple URLSession documentation](https://developer.apple.com/documentation/foundation/urlsession) - HTTP client API.
- [Apple PhotosPicker documentation](https://developer.apple.com/documentation/photosui/photospicker) - photo intake API.
- [Apple AuthenticationServices documentation](https://developer.apple.com/documentation/authenticationservices) - Sign in with Apple and auth services.
- [Node.js releases](https://nodejs.org/en/about/previous-releases) - Node 24 LTS status.
- [NestJS documentation](https://docs.nestjs.com/) - framework architecture.
- [NestJS OpenAPI documentation](https://docs.nestjs.com/openapi/introduction) - API schema generation.
- [Prisma PostgreSQL documentation](https://www.prisma.io/docs/orm/overview/databases/postgresql) - PostgreSQL connector guidance.
- [PostgreSQL current documentation](https://www.postgresql.org/docs/current/) - PostgreSQL 18 current docs line.
- [OpenAPI Specification](https://spec.openapis.org/oas/latest.html) - current API contract specification.
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

Conventions not yet established. Will populate as patterns emerge during development.
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

Architecture not yet mapped. Follow existing patterns found in the codebase.
<!-- GSD:architecture-end -->

<!-- GSD:skills-start source:skills/ -->
## Project Skills

No project skills found. Add skills to any of: `.claude/skills/`, `.agents/skills/`, `.cursor/skills/`, `.github/skills/`, or `.codex/skills/` with a `SKILL.md` index file.
<!-- GSD:skills-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->



<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
