# ECloset

ECloset is an iOS household wardrobe inventory app. Phase 1 establishes the local full-stack foundation: a universal SwiftUI app shell, NestJS backend, OpenAPI contract, PostgreSQL/Prisma schema, MinIO object storage emulator, and local verification scripts.

## Requirements

- Node.js 24 LTS
- pnpm 10.x
- Docker Desktop or another Docker Compose runtime
- Xcode with iOS Simulator support
- XcodeGen

This phase intentionally uses local verification only. CI is out of scope for Phase 1.

## Local Setup

```sh
corepack enable
corepack prepare pnpm@10.14.0 --activate
pnpm install
```

Start local services:

```sh
docker compose up -d postgres minio
```

Run backend checks:

```sh
pnpm openapi:check
pnpm db:migrate
pnpm test
```

Run the backend locally:

```sh
pnpm dev
```

## iOS Project

Generate the Xcode project:

```sh
cd ios
xcodegen generate
```

Build for iPhone simulator:

```sh
xcodebuild -project ECloset.xcodeproj -scheme EClosetApp -destination 'platform=iOS Simulator,name=iPhone 16' build
```

Build for iPad simulator:

```sh
xcodebuild -project ECloset.xcodeproj -scheme EClosetApp -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' build
```

Run iOS tests:

```sh
xcodebuild -project ECloset.xcodeproj -scheme EClosetApp -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## Phase 1 Scope

Implemented:

- Universal iPhone/iPad SwiftUI app shell.
- `NavigationStack` compact layout and `NavigationSplitView` regular-width layout.
- `Check Connection` UI path to `GET /v1/health`.
- OpenAPI 3.1 contract under `contracts/openapi.yaml`.
- NestJS health endpoint and v1 module skeletons.
- Prisma schema foundation for household wardrobe inventory.
- Local seed data for dictionaries and sample household inventory.

Deferred to later phases:

- Real Sign in with Apple flow.
- Household creation and invitation UX.
- Garment CRUD and photo upload.
- Search and filtering behavior.
- Garment state transition workflow UI.
- Batch review workflows.
- CI.
