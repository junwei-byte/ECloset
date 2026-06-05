#!/bin/sh

set -u

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
IPHONE_DESTINATION=${ECLOSET_IPHONE_DESTINATION:-platform=iOS Simulator,name=iPhone 17,OS=26.5}
IPAD_DESTINATION=${ECLOSET_IPAD_DESTINATION:-platform=iOS Simulator,name=iPad Pro 13-inch (M5),OS=26.5}
IPHONE_DERIVED_DATA=${ECLOSET_IPHONE_DERIVED_DATA:-ios/.derivedData/release-iphone}
IPAD_DERIVED_DATA=${ECLOSET_IPAD_DERIVED_DATA:-ios/.derivedData/release-ipad}
RUN_SHELL_IOS_TESTS=${ECLOSET_RELEASE_RUN_SHELL_IOS_TESTS:-0}
COMPLETED_STEPS=""

cd "$ROOT_DIR" || exit 1

append_completed_step() {
  if [ -z "$COMPLETED_STEPS" ]; then
    COMPLETED_STEPS=$1
  else
    COMPLETED_STEPS=$COMPLETED_STEPS"
$1"
  fi
}

print_completed_steps() {
  if [ -z "$COMPLETED_STEPS" ]; then
    printf 'Completed steps: none\n'
    return
  fi

  printf 'Completed steps:\n'
  printf '%s\n' "$COMPLETED_STEPS" | while IFS= read -r step; do
    printf '  - %s\n' "$step"
  done
}

fail_step() {
  step_name=$1
  exit_code=$2

  printf '\nRelease gate FAILED\n'
  print_completed_steps
  printf 'Failing step: %s\n' "$step_name"
  printf 'Exit code: %s\n' "$exit_code"
  printf 'Suggested next action: run the failing command directly, fix the reported issue, then rerun corepack pnpm verify:release.\n'
  exit "$exit_code"
}

run_step() {
  step_name=$1
  shift

  printf '\n==> %s\n' "$step_name"
  "$@"
  exit_code=$?
  if [ "$exit_code" -ne 0 ]; then
    fail_step "$step_name" "$exit_code"
  fi
  append_completed_step "$step_name"
}

ensure_xcode_project() {
  if [ -d ios/ECloset.xcodeproj ]; then
    return
  fi

  if ! command -v xcodegen >/dev/null 2>&1; then
    printf 'Missing ios/ECloset.xcodeproj and xcodegen is not available on PATH.\n'
    printf 'Suggested next action: install XcodeGen or generate ios/ECloset.xcodeproj before rerunning this gate.\n'
    return 1
  fi

  xcodegen generate --spec ios/project.yml
}

run_client_secret_scan() {
  client_forbidden_pattern='MINIO_ACCESS'"_KEY"'|MINIO_SECRET'"_KEY"'|X-Amz'"-Signature"'|AWSAccess'"KeyId"'|access'"Key"'|secret'"Key"
  server_forbidden_pattern='X-Amz'"-Signature"'|AWSAccess'"KeyId"'|https?://[^[:space:]\"'"'"'<>]+X-Amz-'

  client_scan_files=$(find ios contracts scripts .planning/phases/11-minio-backend-photo-foundation .planning/phases/12-ios-remote-photo-integration .planning/phases/13-v1.1-release-verification-and-hardening \( \
    -path '*/DerivedData/*' -o \
    -path '*/.derivedData/*' \
  \) -prune -o -type f \( \
    -name '*.swift' -o \
    -name '*.yaml' -o \
    -name '*.yml' -o \
    -name '*.sh' -o \
    -name '*.md' -o \
    -name '*.mjs' -o \
    -name '*.spec.ts' -o \
    -name '*.e2e-spec.ts' \
  \) 2>/dev/null)

  if [ -n "$client_scan_files" ]; then
    matches=$(printf '%s\n' "$client_scan_files" | xargs grep -l -E "$client_forbidden_pattern" 2>/dev/null || true)
    if [ -n "$matches" ]; then
      printf 'Forbidden client-facing secret markers found in these files:\n'
      printf '%s\n' "$matches"
      return 1
    fi
  fi

  server_scan_files=$(find backend/src backend/test \( \
    -path '*/node_modules/*' -o \
    -path '*/dist/*' \
  \) -prune -o -type f \( \
    -name '*.ts' -o \
    -name '*.spec.ts' -o \
    -name '*.e2e-spec.ts' \
  \) 2>/dev/null)

  if [ -n "$server_scan_files" ]; then
    matches=$(printf '%s\n' "$server_scan_files" | xargs grep -l -E "$server_forbidden_pattern" 2>/dev/null || true)
    if [ -n "$matches" ]; then
      printf 'Forbidden storage URL/signature/token material found in server-facing files:\n'
      printf '%s\n' "$matches"
      return 1
    fi
  fi
}

run_remote_photo_source_checks() {
  detail_source=ios/EClosetApp/Features/Garments/GarmentDetailView.swift
  search_source=ios/EClosetApp/Features/Search/GarmentSearchResultRow.swift
  review_source=ios/EClosetApp/Features/Review/ReviewMemberDetailView.swift

  if grep -q 'apiClient\.garmentImageContent(id: image.id, accessToken: accessToken)' "$detail_source"; then
    printf 'Garment detail reintroduced the legacy protected image content call.\n'
    return 1
  fi

  if grep -q 'apiClient\.uploadGarmentImage(' "$detail_source"; then
    printf 'Garment detail reintroduced the legacy multipart upload path.\n'
    return 1
  fi

  if ! grep -q 'RemoteGarmentThumbnailView' "$search_source"; then
    printf 'Search result rows must use RemoteGarmentThumbnailView.\n'
    return 1
  fi

  if ! grep -q 'RemoteGarmentThumbnailView' "$review_source"; then
    printf 'Review rows must use RemoteGarmentThumbnailView.\n'
    return 1
  fi

  feature_matches=$(grep -R -l -E 'objectKey|thumbnailSmallKey|thumbnailMediumKey|X-Amz-Signature|AWSAccessKeyId|uploadUrl|readUrl|absoluteString' ios/EClosetApp/Features 2>/dev/null || true)
  if [ -n "$feature_matches" ]; then
    printf 'Remote photo storage internals found in UI feature files:\n'
    printf '%s\n' "$feature_matches"
    return 1
  fi
}

run_step "OpenAPI contract" corepack pnpm openapi:check
run_step "Prisma schema" corepack pnpm --filter @ecloset/backend prisma:validate
run_step "Client-facing secret scan" run_client_secret_scan
run_step "Remote photo source checks" run_remote_photo_source_checks
run_step "Backend Jest suite" corepack pnpm test
run_step "Xcode project availability" ensure_xcode_project

if [ "$RUN_SHELL_IOS_TESTS" = "1" ]; then
  run_step "iPhone XCTest (shell diagnostic)" xcodebuild \
    -project ios/ECloset.xcodeproj \
    -scheme EClosetApp \
    -destination "$IPHONE_DESTINATION" \
    -derivedDataPath "$IPHONE_DERIVED_DATA" \
    test
  run_step "iPad XCTest (shell diagnostic)" xcodebuild \
    -project ios/ECloset.xcodeproj \
    -scheme EClosetApp \
    -destination "$IPAD_DESTINATION" \
    -derivedDataPath "$IPAD_DERIVED_DATA" \
    test
else
  printf '\n==> iOS simulator authority\n'
  printf 'Shell iPhone/iPad XCTest skipped by default. Use XcodeBuildMCP for authoritative iOS verification.\n'
  printf 'Set ECLOSET_RELEASE_RUN_SHELL_IOS_TESTS=1 to run shell XCTest as diagnostic evidence.\n'
  append_completed_step "iOS simulator authority documented for XcodeBuildMCP"
fi

printf '\nRelease gate PASSED\n'
print_completed_steps
printf 'Suggested next action: run XcodeBuildMCP iPhone/iPad verification and complete Phase 13 evidence before release approval.\n'
