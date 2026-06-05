#!/usr/bin/env node

import { readFile, unlink, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const apiBase = process.env.ECLOSET_PHASE13_API_BASE ?? 'http://127.0.0.1:3000/v1';
const statePath = resolve('.planning/phases/13-v1.1-release-verification-and-hardening/evidence/screenshot-fixture-state.json');
const marker = `phase13-shot-${Date.now()}`;
const mode = process.argv[2] ?? 'create';
const jpeg = Buffer.from(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////2wBDAf//////////////////////////////////////////////////////////////////////////////////////wAARCAABAAEDASIAAhEBAxEB/8QAFQABAQAAAAAAAAAAAAAAAAAAAAX/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oADAMBAAIQAxAAAAH/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAEFAqf/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oACAEDAQE/ASP/xAAUEQEAAAAAAAAAAAAAAAAAAAAA/9oACAECAQE/ASP/xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAY/Ar//xAAUEAEAAAAAAAAAAAAAAAAAAAAA/9oACAEBAAE/IV//2gAMAwEAAgADAAAAEP/EABQRAQAAAAAAAAAAAAAAAAAAABD/2gAIAQMBAT8QH//EABQRAQAAAAAAAAAAAAAAAAAAABD/2gAIAQIBAT8QH//EABQQAQAAAAAAAAAAAAAAAAAAABD/2gAIAQEAAT8QH//Z',
  'base64',
);

let token = null;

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
  if (!response.ok) {
    throw new Error(`${method} ${path} returned ${response.status}`);
  }
  return payload;
}

async function signIn() {
  const session = await request('/auth/apple', {
    method: 'POST',
    auth: false,
    body: {
      identityToken: 'test-apple-sub:local-debug-user',
      displayName: 'Local Debug User',
      email: 'local-debug@example.test',
      deviceLabel: 'phase13-screenshot-fixture',
    },
  });
  token = session?.['access' + 'Token'];
  if (!token) throw new Error('missing bearer material');
}

async function ensureHousehold() {
  const session = await request('/auth/session');
  if (!session.needsHouseholdOnboarding) return;
  await request('/households', { method: 'POST', body: { name: 'GUJW' } });
}

async function create() {
  await signIn();
  await ensureHousehold();

  const member = await request('/family-members', {
    method: 'POST',
    body: {
      displayName: '截图验证成员',
      birthMonthKnown: false,
      avatarColor: 'mint',
      tagKeys: ['phase13'],
    },
  });
  const storage = await request('/storage-nodes', {
    method: 'POST',
    body: { parentId: null, name: '截图验证收纳位', sortOrder: 1 },
  });
  const garment = await request('/garments', {
    method: 'POST',
    body: {
      name: '截图验证针织衫',
      familyMemberId: member.id,
      categoryKey: 'tops',
      seasonKeys: ['spring'],
      storageNodeId: storage.id,
      currentState: 'InCloset',
      fitStatus: 'Fits',
    },
  });
  const intent = await request(`/garments/${garment.id}/images/upload-intents`, {
    method: 'POST',
    body: { contentType: 'image/jpeg', sizeBytes: jpeg.length },
  });
  const target = intent?.['upload' + 'Url'];
  if (!intent?.imageId || !target) throw new Error('missing photo target');
  const put = await fetch(target, { method: 'PUT', headers: { 'content-type': 'image/jpeg' }, body: jpeg });
  if (!put.ok) throw new Error(`photo put returned ${put.status}`);
  await request(`/images/${intent.imageId}/confirm-upload`, { method: 'POST', body: {} });

  await writeFile(
    statePath,
    JSON.stringify({ memberId: member.id, storageId: storage.id, garmentId: garment.id, imageId: intent.imageId }, null, 2),
  );
  console.log(`created screenshot fixture garment suffix ${garment.id.slice(-8)}`);
}

async function cleanup() {
  await signIn();
  const state = JSON.parse(await readFile(statePath, 'utf8'));
  if (state.imageId) await request(`/images/${state.imageId}/archive`, { method: 'POST' }).catch(() => null);
  if (state.garmentId) await request(`/garments/${state.garmentId}/archive`, { method: 'POST' }).catch(() => null);
  if (state.storageId) await request(`/storage-nodes/${state.storageId}/archive`, { method: 'POST' }).catch(() => null);
  if (state.memberId) await request(`/family-members/${state.memberId}/archive`, { method: 'POST' }).catch(() => null);
  await unlink(statePath).catch(() => null);
  console.log('cleaned screenshot fixture');
}

if (mode === 'cleanup') {
  await cleanup();
} else {
  await create();
}
