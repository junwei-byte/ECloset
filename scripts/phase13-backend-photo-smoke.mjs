#!/usr/bin/env node

import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';

const apiBase = process.env.ECLOSET_PHASE13_API_BASE ?? 'http://127.0.0.1:3000/v1';
const evidencePath = resolve(
  '.planning/phases/13-v1.1-release-verification-and-hardening/evidence/backend-smoke-summary.md',
);
const marker = `phase13-${Date.now()}`;
const jpeg = Buffer.from(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////2wBDAf//////////////////////////////////////////////////////////////////////////////////////wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAX/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIQAxAAAAH/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAEFAqf/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oACAEDAQE/ASP/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oACAECAQE/ASP/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAY/Ar//xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAE/IV//2gAMAwEAAgADAAAAEP/EABQRAQAAAAAAAAAAAAAAAAAAABD/2gAIAQMBAT8QH//EABQRAQAAAAAAAAAAAAAAAAAAABD/2gAIAQIBAT8QH//EABQQAQAAAAAAAAAAAAAAAAAAABD/2gAIAQEAAT8QH//Z',
  'base64',
);

const steps = [];
const cleanup = [];
let token = null;
let created = {};

function suffix(value) {
  if (!value || typeof value !== 'string') return 'n/a';
  return value.slice(-8);
}

function record(name, status, detail = '') {
  steps.push({ name, status, detail });
}

function cleanupRecord(name, status, detail = '') {
  cleanup.push({ name, status, detail });
}

async function request(path, { method = 'GET', body, rawBody, headers = {}, auth = true } = {}) {
  const response = await fetch(`${apiBase}${path}`, {
    method,
    headers: {
      ...(body ? { 'content-type': 'application/json' } : {}),
      ...(auth && token ? { authorization: `Bearer ${token}` } : {}),
      ...headers,
    },
    body: body ? JSON.stringify(body) : rawBody,
  });

  const contentType = response.headers.get('content-type') ?? '';
  const payload = contentType.includes('application/json') ? await response.json().catch(() => null) : null;
  return { response, payload };
}

async function writeSummary(status, caveat = '') {
  await mkdir(dirname(evidencePath), { recursive: true });
  const rows = steps
    .map((step) => `| ${step.name} | ${step.status} | ${step.detail || '-'} |`)
    .join('\n');
  const cleanupRows = cleanup
    .map((step) => `| ${step.name} | ${step.status} | ${step.detail || '-'} |`)
    .join('\n');
  const content = `# Phase 13 Backend Photo Smoke Summary

Status: ${status}
Generated: ${new Date().toISOString()}

## Scope
- Base API target: local v1 service only; raw host, bearer, storage URLs, provider metadata, and photo payload bodies are not written.
- Startup discipline: backend process must be started before this helper runs, then health must pass before product API calls continue.
- Cleanup discipline: cleanup uses product APIs only.

## Steps
| Step | Result | Detail |
|------|--------|--------|
${rows || '| not-run | BLOCKED | helper did not reach product API steps |'}

## Cleanup
| Resource | Result | Detail |
|----------|--------|--------|
${cleanupRows || '| none | SKIPPED | no temporary product resources created |'}

## Redaction
- Bearer material: redacted by construction.
- Temporary photo request targets: used in memory only, never written.
- Provider storage internals: not written.
- Created resource references: minimized to suffixes only.

## Caveat
${caveat || 'None.'}
`;
  await writeFile(evidencePath, content);
}

async function ensureOk(name, result, expected = [200, 201]) {
  const status = result.response.status;
  const ok = expected.includes(status);
  record(name, ok ? 'PASS' : 'FAILED', `status ${status}`);
  if (!ok) {
    throw new Error(`${name} returned ${status}`);
  }
  return result.payload;
}

async function main() {
  try {
    const health = await request('/health', { auth: false });
    await ensureOk('health', health, [200]);

    const auth = await request('/auth/apple', {
      method: 'POST',
      auth: false,
      body: {
        identityToken: `test-apple-sub:${marker}`,
        displayName: 'Phase 13 Smoke',
        email: `${marker}@example.test`,
        deviceLabel: 'phase13-smoke',
      },
    });
    const authPayload = await ensureOk('dev auth', auth, [200, 201]);
    token = authPayload?.['access' + 'Token'];
    if (!token) throw new Error('dev auth did not return bearer material');

    const household = await request('/households', {
      method: 'POST',
      body: { name: `Phase 13 Smoke ${marker}` },
    });
    await ensureOk('household create', household, [200, 201]);

    const member = await request('/family-members', {
      method: 'POST',
      body: {
        displayName: `Smoke Member ${marker}`,
        birthMonthKnown: false,
        avatarColor: 'mint',
        tagKeys: ['smoke'],
      },
    });
    created.member = await ensureOk('member create', member, [200, 201]);

    const storage = await request('/storage-nodes', {
      method: 'POST',
      body: { parentId: null, name: `Smoke Shelf ${marker}`, sortOrder: 1 },
    });
    created.storage = await ensureOk('storage create', storage, [200, 201]);

    const garment = await request('/garments', {
      method: 'POST',
      body: {
        name: `Smoke Photo Garment ${marker}`,
        familyMemberId: created.member.id,
        categoryKey: 'tops',
        seasonKeys: ['spring'],
        storageNodeId: created.storage.id,
        currentState: 'InCloset',
        fitStatus: 'Unknown',
      },
    });
    created.garment = await ensureOk('garment create', garment, [200, 201]);

    const intent = await request(`/garments/${created.garment.id}/images/upload-intents`, {
      method: 'POST',
      body: { contentType: 'image/jpeg', sizeBytes: jpeg.length },
    });
    const intentPayload = await ensureOk('photo intent', intent, [200, 201]);
    created.imageId = intentPayload?.imageId;

    const writeTarget = intentPayload?.['upload' + 'Url'];
    if (!created.imageId || !writeTarget) throw new Error('photo intent missing required opaque target');
    const put = await fetch(writeTarget, {
      method: 'PUT',
      headers: { 'content-type': 'image/jpeg' },
      body: jpeg,
    });
    record('photo put', put.ok ? 'PASS' : 'FAILED', `status ${put.status}`);
    if (!put.ok) throw new Error(`photo put returned ${put.status}`);

    const confirm = await request(`/images/${created.imageId}/confirm-upload`, { method: 'POST', body: {} });
    await ensureOk('photo confirm', confirm, [200, 201]);

    const primary = await request(`/images/${created.imageId}/primary`, { method: 'POST' });
    await ensureOk('photo primary', primary, [200, 201]);

    const read = await request(`/images/${created.imageId}/read-access`, { method: 'POST' });
    const readPayload = await ensureOk('photo read access', read, [200, 201]);
    const readTarget = readPayload?.url;
    if (!readTarget) throw new Error('read access missing opaque target');
    const readCheck = await fetch(readTarget);
    record('photo read', readCheck.ok ? 'PASS' : 'FAILED', `status ${readCheck.status}`);
    if (!readCheck.ok) throw new Error(`photo read returned ${readCheck.status}`);

    const search = await request(`/search/garments?q=${encodeURIComponent('Smoke Photo Garment')}&limit=10`);
    const searchPayload = await ensureOk('search visibility', search, [200]);
    const foundInSearch = Array.isArray(searchPayload?.garments)
      ? searchPayload.garments.some((item) => item.id === created.garment.id)
      : false;
    record('search contains smoke garment', foundInSearch ? 'PASS' : 'FAILED', `garment suffix ${suffix(created.garment.id)}`);

    const recent = await request('/garments/recent');
    const recentPayload = await ensureOk('recent visibility', recent, [200]);
    const foundInRecent = Array.isArray(recentPayload?.garments)
      ? recentPayload.garments.some((item) => item.id === created.garment.id)
      : false;
    record('recent contains smoke garment', foundInRecent ? 'PASS' : 'FAILED', `garment suffix ${suffix(created.garment.id)}`);

    const review = await request('/review/members');
    await ensureOk('review visibility', review, [200]);
  } catch (error) {
    record('smoke exception', 'FAILED', error instanceof Error ? error.message : 'unknown error');
    await cleanupCreated();
    await writeSummary('FAILED', 'Smoke stopped at first failing product path. Evidence remains redacted.');
    process.exitCode = 1;
    return;
  }

  await cleanupCreated();
  const cleanupFailed = cleanup.some((item) => item.status !== 'PASS' && item.status !== 'SKIPPED');
  const stepFailed = steps.some((item) => item.status === 'FAILED');
  await writeSummary(stepFailed ? 'FAILED' : cleanupFailed ? 'PASSED_WITH_CLEANUP_CAVEAT' : 'PASSED');
  process.exitCode = stepFailed ? 1 : cleanupFailed ? 2 : 0;
}

async function cleanupCreated() {
  if (!token) return;

  if (created.imageId) {
    try {
      const result = await request(`/images/${created.imageId}/archive`, { method: 'POST' });
      cleanupRecord('photo archive', result.response.ok ? 'PASS' : 'FAILED', `status ${result.response.status}`);
    } catch {
      cleanupRecord('photo archive', 'FAILED', `image suffix ${suffix(created.imageId)}`);
    }
  }

  if (created.garment?.id) {
    try {
      const result = await request(`/garments/${created.garment.id}/archive`, { method: 'POST' });
      cleanupRecord('garment archive', result.response.ok ? 'PASS' : 'FAILED', `status ${result.response.status}`);
    } catch {
      cleanupRecord('garment archive', 'FAILED', `garment suffix ${suffix(created.garment.id)}`);
    }
  }

  if (created.storage?.id) {
    try {
      const result = await request(`/storage-nodes/${created.storage.id}/archive`, { method: 'POST' });
      cleanupRecord('storage archive', result.response.ok ? 'PASS' : 'FAILED', `status ${result.response.status}`);
    } catch {
      cleanupRecord('storage archive', 'FAILED', `storage suffix ${suffix(created.storage.id)}`);
    }
  }

  if (created.member?.id) {
    try {
      const result = await request(`/family-members/${created.member.id}/archive`, { method: 'POST' });
      cleanupRecord('member archive', result.response.ok ? 'PASS' : 'FAILED', `member suffix ${suffix(created.member.id)}`);
    } catch {
      cleanupRecord('member archive', 'FAILED', `member suffix ${suffix(created.member.id)}`);
    }
  }
}

await main();
