# ECloset Release Checklist

Use this checklist before approving an ECloset v1 release candidate. Automated checks prove the stable backend and XCTest paths. Manual checks cover the real iPhone/iPad product path, PhotosPicker/camera system UI, privacy text, and release-risk judgment.

Do not record real tokens, passwords, personal emails, production bucket names, or production object keys in this document. Use `.test` accounts and `fixtures/release/` style image keys for evidence.

## Automated Release Gate

Run from the repository root:

```sh
corepack pnpm verify:release
```

The gate must complete these steps in order:

| Check | Status | Evidence/Notes | Owner |
|-------|--------|----------------|-------|
| OpenAPI contract validates | Pending | `corepack pnpm openapi:check` output | |
| Prisma schema validates | Pending | `corepack pnpm --filter @ecloset/backend prisma:validate` output | |
| Backend Jest suite passes | Pending | `corepack pnpm test` output | |
| iPhone XCTest passes | Pending | iPhone destination, test count, result bundle path | |
| iPad XCTest passes | Pending | iPad destination, test count, result bundle path | |

If the gate fails, record the failing step, exit code, and next action here:

| Failing Step | Exit Code | Root Cause | Next Action | Owner |
|--------------|-----------|------------|-------------|-------|
| | | | | |

## Manual Golden Path

Run this path on both iPhone and iPad. Use a seeded/test authenticated session; do not operate Apple Sign In or invitation flows as part of this golden path.

| Step | Expected Result | iPhone Status | iPad Status | Evidence/Notes | Owner |
|------|-----------------|---------------|-------------|----------------|-------|
| Enter an existing household | Household home shell loads without onboarding prompt | Pending | Pending | | |
| Add or verify a family member | Member appears in member pickers and review surfaces | Pending | Pending | | |
| Create a storage tree | Parent and child physical locations show a full path, such as `Main Bedroom / Wardrobe A` | Pending | Pending | | |
| Add a garment with photo | Garment saves with owner, category, seasons, fit, state, storage location, and visible photo metadata/display | Pending | Pending | | |
| Search for the garment | Search result returns the garment and shows its physical storage path | Pending | Pending | | |
| Open physical path from search | User can navigate from result to the storage location context | Pending | Pending | | |
| Update garment state | State changes to `ToWash`, `LentOut`, `InCloset`, or `DeclutterCandidate` as selected | Pending | Pending | | |
| Open `整理` | Review surface reflects pending reason, state, fit, and member grouping after the change | Pending | Pending | | |

## iPhone Checklist

| Check | Status | Evidence/Notes | Owner |
|-------|--------|----------------|-------|
| Compact navigation shows Search, 整理, Storage, Garments, Members, and System entry points | Pending | | |
| Storage tree can be browsed and a selected location shows direct garments | Pending | | |
| Garment form works in compact layout without clipped required fields | Pending | | |
| Garment detail shows image strip, owner, fit, state, and storage path | Pending | | |
| Search filters can be opened, changed, cleared, and reapplied | Pending | | |
| Review member detail can switch between pending and all modes | Pending | | |
| Network or API failure state exposes retry or recoverable error copy | Pending | | |

## iPad Checklist

| Check | Status | Evidence/Notes | Owner |
|-------|--------|----------------|-------|
| Root shell uses regular-width layout with useful side navigation | Pending | | |
| Storage view shows location tree, location detail, and direct garments in a workbench layout | Pending | | |
| Search view shows filters, results, and detail/location column without overlap | Pending | | |
| 整理 view shows member list, garment list, and detail column without requiring repeated back navigation | Pending | | |
| Garment form and detail sheets are usable at iPad size | Pending | | |
| Text does not clip in key list rows, toolbar buttons, or pending reason tags | Pending | | |

## Photos and Permissions

Automated tests cover image metadata, authorization, and model/display readiness. These rows cover real system UI.

| Check | Status | Evidence/Notes | Owner |
|-------|--------|----------------|-------|
| PhotosPicker opens from garment detail and can attach a selected library image | Pending | | |
| Camera capture opens from garment detail and can attach a captured image | Pending | | |
| Permission prompt text is understandable and product-specific | Pending | `NSPhotoLibraryUsageDescription`, `NSCameraUsageDescription` | |
| Denying photo permission leaves the user in a recoverable state | Pending | | |
| Failed image upload can be retried or removed without corrupting garment detail | Pending | | |
| Archived/deleted image metadata no longer appears in normal active image lists | Pending | | |

## Privacy and Data Handling

Current app privacy strings:

| Key | Current Text | Status | Evidence/Notes | Owner |
|-----|--------------|--------|----------------|-------|
| `NSCameraUsageDescription` | `ECloset uses the camera to attach garment photos.` | Pending | | |
| `NSPhotoLibraryUsageDescription` | `ECloset uses selected library photos to identify garments.` | Pending | | |

Additional checks:

| Check | Status | Evidence/Notes | Owner |
|-------|--------|----------------|-------|
| Test evidence uses only `.test` style users and no real household personal data | Pending | | |
| Image evidence uses fixture-style keys, not production bucket names or public URLs | Pending | | |
| Garment archive removes the garment from normal recent/search/review lists | Pending | | |
| Image archive removes image from active display while preserving safe metadata history where applicable | Pending | | |
| Storage archive is blocked when active garments remain in the subtree | Pending | | |
| Family member archive is blocked while active garments reference the member | Pending | | |

## Error States

| Scenario | Expected Behavior | Status | Evidence/Notes | Owner |
|----------|-------------------|--------|----------------|-------|
| Backend unavailable during bootstrap | App shows a recoverable error or retry path | Pending | | |
| Search request fails | Search view keeps current inputs and shows retry/error feedback | Pending | | |
| Image upload fails | Detail view keeps garment state stable and exposes retry/remove for failed photo | Pending | | |
| State transition fails | Current garment state is not visually overwritten by failed response | Pending | | |
| Cross-household or unauthorized API response | No foreign household data appears in UI | Pending | | |
| Deleted/archived resource response | UI handles 404 without stale navigation loops | Pending | | |

## Sync and Conflict Expectations

v1 uses simple cloud sync signals and last-write-wins semantics. It does not include real-time merge UI, CRDTs, or field-level conflict resolution.

| Check | Expected Behavior | Status | Evidence/Notes | Owner |
|-------|-------------------|--------|----------------|-------|
| Bootstrap returns `serverVersion` after sign-in/session restore | iOS can detect refreshed household data | Pending | | |
| Data changed by one same-household session appears after bootstrap refresh in another session | Family members, storage nodes, and recent garments refresh | Pending | | |
| Storage node last-write-wins | Final visible value is the latest successful write | Pending | | |
| Garment last-write-wins | Final visible name/location/attributes match latest successful write | Pending | | |
| Family member last-write-wins | Final visible member profile matches latest successful admin write | Pending | | |
| Garment state last-write-wins | Final current state matches latest transition | Pending | | |
| State history preservation | All state transition events remain visible; history is not overwritten by final state | Pending | | |

## Known Issues and Residual Risks

Record blockers and accepted residual risks explicitly. A release candidate is not ready if any blocker remains open.

| Item | Type: Blocker or Accepted Risk | Status | Rationale | Mitigation / Follow-Up | Owner |
|------|--------------------------------|--------|-----------|------------------------|-------|
| Real PhotosPicker/camera UI is manual, not automated | Accepted Risk | Pending | System photo UI automation is brittle; automated coverage verifies metadata/API/model behavior | Complete manual photo checks on both iPhone and iPad before release approval | |
| No GitHub Actions release gate in Phase 7 | Accepted Risk | Pending | Phase 7 scope is local-first release hardening; CI is deferred | Reuse `scripts/verify-release.sh` in a future CI phase | |
| Production object storage signed URL validation is not covered | Accepted Risk | Pending | Phase 7 verifies image metadata and access boundaries only | Add provider-specific signed URL checks when storage provider is selected | |
| | Blocker | | | | |

## Sign-Off

| Role | Name | Date | Decision | Notes |
|------|------|------|----------|-------|
| Product | | | Pending | |
| iOS | | | Pending | |
| Backend | | | Pending | |
| Release Owner | | | Pending | |
