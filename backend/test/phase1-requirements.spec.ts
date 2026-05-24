import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const projectFile = (path: string) => readFileSync(join('..', path), 'utf8');
const openapi = () => projectFile('contracts/openapi.yaml');
const prismaSchema = () =>
  readdirSync('../backend/prisma/schema')
    .filter((file) => file.endsWith('.prisma'))
    .map((file) => projectFile(`backend/prisma/schema/${file}`))
    .join('\n');

function block(source: string, kind: 'model' | 'enum', name: string): string {
  const match = source.match(new RegExp(`${kind} ${name} \\{([\\s\\S]*?)\\n\\}`));
  if (!match) {
    throw new Error(`Missing ${kind} ${name}`);
  }
  return match[1];
}

function openapiPaths(contract: string): string[] {
  return Array.from(contract.matchAll(/^  (\/v1\/[^:]+):$/gm), (match) => match[1]);
}

describe('Phase 1 requirement source assertions', () => {
  it('documents runtime-backed v1 routes and shared error responses in OpenAPI', () => {
    const contract = openapi();
    const paths = openapiPaths(contract);

    for (const path of [
      '/v1/auth/session',
      '/v1/households',
      '/v1/family-members',
      '/v1/storage-nodes',
      '/v1/garments',
      '/v1/garments/{garmentId}/images',
      '/v1/images/{imageId}/content',
      '/v1/images/{imageId}/archive',
      '/v1/images/{imageId}/primary',
      '/v1/search/garments',
      '/v1/garments/{garmentId}/commands/state-transition',
      '/v1/sync/bootstrap',
    ]) {
      expect(paths).toContain(path);
    }

    for (const forbidden of ['/v1/images', '/v1/sync/metadata', '/v1/dictionaries']) {
      expect(paths).not.toContain(forbidden);
    }

    for (const tag of [
      'auth-session',
      'households',
      'family-members',
      'storage-nodes',
      'garments',
      'images',
      'search',
      'state-transitions',
      'sync-metadata',
    ]) {
      expect(contract).toContain(`name: ${tag}`);
    }

    expect(contract).toContain('    ErrorResponse:');
    for (const field of ['code', 'message', 'details', 'requestId']) {
      expect(contract).toMatch(new RegExp(`\\n        ${field}:`));
    }
  });

  it('keeps garment creation validation and relational integrity represented in contract and schema', () => {
    const contract = openapi();
    const schema = prismaSchema();
    const createGarment = contract.match(/    CreateGarmentRequest:\n([\s\S]*?)\n    UpdateGarmentRequest:/)?.[1] ?? '';
    const garment = block(schema, 'model', 'Garment');
    const garmentStateHistory = block(schema, 'model', 'GarmentStateHistory');

    for (const field of ['familyMemberId', 'categoryKey', 'seasonKeys', 'storageNodeId', 'currentState']) {
      expect(createGarment).toContain(field);
    }

    expect(garment).toContain('familyMember FamilyMember');
    expect(garment).toContain('storageNode  StorageNode');
    expect(garment).toContain('household    Household');
    expect(garmentStateHistory).toContain('garment   Garment');
    expect(garmentStateHistory).toContain('household Household');
  });

  it('stores physical locations as a storage tree instead of free-text garment fields', () => {
    const schema = prismaSchema();
    const storageNode = block(schema, 'model', 'StorageNode');
    const garment = block(schema, 'model', 'Garment');

    for (const field of ['parentId', 'fullPath', 'pathDepth']) {
      expect(storageNode).toContain(field);
    }

    expect(garment).toContain('storageNodeId');
    expect(garment).not.toMatch(/location(Text|Name)|freeTextLocation/);
  });

  it('stores garment images as object-storage metadata, not PostgreSQL binary blobs', () => {
    const contract = openapi();
    const schema = prismaSchema();
    const migration = projectFile('backend/prisma/migrations/20260517000000_initial/migration.sql');
    const image = block(schema, 'model', 'GarmentImage');
    const imageContract = contract.match(/    GarmentImage:\n([\s\S]*?)\n    GarmentImagesResponse:/)?.[1] ?? '';

    for (const field of ['objectKey', 'thumbnailSmallKey', 'thumbnailMediumKey', 'contentType', 'width', 'height']) {
      expect(image).toContain(field);
      expect(imageContract).toContain(field);
    }

    expect(image).not.toMatch(/\bBytes\b|\bbinary\b|\bblob\b/i);
    expect(migration).not.toMatch(/\bbytea\b|\bblob\b/i);
  });

  it('keeps syncable records versioned and soft deletable where Phase 1 requires history preservation', () => {
    const schema = prismaSchema();

    for (const model of [
      'User',
      'UserIdentity',
      'Household',
      'HouseholdMembership',
      'FamilyMember',
      'StorageNode',
      'Garment',
      'GarmentImage',
      'GarmentStateHistory',
      'DictionaryEntry',
      'SyncMetadata',
    ]) {
      const body = block(schema, 'model', model);
      expect(body).toContain('createdAt');
      expect(body).toContain('updatedAt');
      expect(body).toContain('deletedAt');
      expect(body).toContain('version');
    }

    const syncMetadata = block(schema, 'model', 'SyncMetadata');
    expect(syncMetadata).toContain('updatedAt');
    expect(syncMetadata).toContain('version');
  });

  it('keeps the iOS target universal and adaptive across iPhone and iPad shells', () => {
    const project = projectFile('ios/project.yml');
    const rootShell = projectFile('ios/EClosetApp/App/RootShellView.swift');
    const localDraftStore = projectFile('ios/EClosetApp/Data/LocalDraftStore.swift');

    expect(project).toContain('platform: iOS');
    expect(project).toContain('deploymentTarget: "17.0"');
    expect(project).toContain('SUPPORTED_PLATFORMS: "iphoneos iphonesimulator"');
    expect(project).toContain('TARGETED_DEVICE_FAMILY: "1,2"');
    expect(rootShell).toContain('NavigationStack');
    expect(rootShell).toContain('NavigationSplitView');
    expect(localDraftStore).toMatch(/SwiftData|ModelContainer/);
  });
});
