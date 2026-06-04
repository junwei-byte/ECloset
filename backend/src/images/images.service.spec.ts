import { BadRequestException, ConflictException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { ImageStorageService } from './image-storage.service';
import { ImagesController } from './images.controller';
import { ImagesService } from './images.service';

const mockMinioClient = {
  presignedPutObject: jest.fn(),
  presignedGetObject: jest.fn(),
  statObject: jest.fn(),
  removeObject: jest.fn(),
  bucketExists: jest.fn(),
  putObject: jest.fn(),
  getObject: jest.fn(),
};

jest.mock('minio', () => ({
  Client: jest.fn(() => mockMinioClient),
}));

describe('ImagesService', () => {
  const originalEnv = { ...process.env };

  afterEach(() => {
    process.env = { ...originalEnv };
    jest.clearAllMocks();
  });

  it('rejects upload for cross-household garment', async () => {
    const prisma = createPrismaMock();
    const { service } = createService(prisma);

    await expect(service.uploadGarmentImage('admin-a', 'garment-b', testFile())).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('rejects upload when garment already has 5 active images', async () => {
    const prisma = createPrismaMock();
    const { service } = createService(prisma);
    for (let index = 0; index < 5; index += 1) {
      prisma.__seedImage({ garmentId: 'garment-a', householdId: 'household-a' });
    }

    await expect(service.uploadGarmentImage('admin-a', 'garment-a', testFile())).rejects.toBeInstanceOf(
      ConflictException,
    );
  });

  it('rejects unsupported content types and oversized photos before creating metadata', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);

    await expect(
      service.createUploadIntent('admin-a', 'garment-a', { contentType: 'image/gif', sizeBytes: 128 }),
    ).rejects.toMatchObject({
      response: expect.objectContaining({ code: 'unsupported_content_type' }),
    });
    await expect(
      service.createUploadIntent('admin-a', 'garment-a', { contentType: 'image/jpeg', sizeBytes: 10 * 1024 * 1024 + 1 }),
    ).rejects.toMatchObject({
      response: expect.objectContaining({ code: 'photo_too_large' }),
    });
    expect(prisma.garmentImage.create).not.toHaveBeenCalled();
    expect(storage.createUploadUrl).not.toHaveBeenCalled();
  });

  it('creates pending metadata and a temporary MinIO upload URL for an authorized garment', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);

    const intent = await service.createUploadIntent('admin-a', 'garment-a', { contentType: 'image/jpeg', sizeBytes: 123_456 });

    expect(intent).toMatchObject({
      imageId: 'image-1',
      uploadUrl: 'https://redacted-upload-url.test',
      uploadExpiresAt: '2026-05-21T10:10:00.000Z',
      method: 'PUT',
      contentType: 'image/jpeg',
      sizeBytes: 123_456,
    });
    expect(prisma.garmentImage.create).toHaveBeenCalledWith({
      data: expect.objectContaining({
        householdId: 'household-a',
        garmentId: 'garment-a',
        objectKey: expect.stringMatching(/^households\/household-a\/garments\/garment-a\/photos\/.+\/original$/),
        lifecycleState: 'PendingUpload',
        sizeBytes: 123_456,
        isPrimary: false,
      }),
    });
    expect(storage.createUploadUrl).toHaveBeenCalledWith(expect.stringContaining('/garment-a/photos/'), 600);
  });

  it('rejects upload intents for cross-household garments before storage access', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);

    await expect(
      service.createUploadIntent('admin-a', 'garment-b', { contentType: 'image/jpeg', sizeBytes: 123 }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(storage.createUploadUrl).not.toHaveBeenCalled();
  });

  it('marks the first active uploaded image as primary and stores keys only', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const file = testFile();

    const image = await service.uploadGarmentImage('admin-a', 'garment-a', file);

    expect(image).toMatchObject({
      objectKey: 'objects/garment-a/original',
      thumbnailSmallKey: 'objects/garment-a/small',
      thumbnailMediumKey: 'objects/garment-a/medium',
      sizeBytes: file.size,
      isPrimary: true,
      sortOrder: 0,
    });
    expect(image.buffer).toBeUndefined();
    expect(storage.putGarmentImage).toHaveBeenCalledWith('garment-a', expect.objectContaining({ buffer: file.buffer }));
    expect(prisma.garmentImage.create).toHaveBeenCalledWith({
      data: expect.not.objectContaining({ buffer: expect.anything() }),
    });
  });

  it('archives metadata and hides the image from normal list', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const image = await service.uploadGarmentImage('admin-a', 'garment-a', testFile());

    await service.archiveGarmentImage('admin-a', image.id);

    expect(storage.deleteObject).toHaveBeenCalledWith('objects/garment-a/original');
    await expect(service.listGarmentImages('admin-a', 'garment-a')).resolves.toEqual({
      garmentId: 'garment-a',
      images: [],
    });
  });

  it('returns a stable error and keeps metadata active when MinIO delete fails', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const image = await service.uploadGarmentImage('admin-a', 'garment-a', testFile());
    storage.deleteObject.mockRejectedValueOnce(new Error('storage unavailable'));

    await expect(service.archiveGarmentImage('admin-a', image.id)).rejects.toMatchObject({
      response: expect.objectContaining({ code: 'storage_delete_failed' }),
    });
    await expect(service.listGarmentImages('admin-a', 'garment-a')).resolves.toMatchObject({
      images: [expect.objectContaining({ id: image.id, lifecycleState: 'Active' })],
    });
  });

  it('allows Member role to upload and archive household garment images', async () => {
    const prisma = createPrismaMock();
    const { service } = createService(prisma);

    const image = await service.uploadGarmentImage('member-a', 'garment-a', testFile());
    await expect(service.archiveGarmentImage('member-a', image.id)).resolves.toMatchObject({
      id: image.id,
      lifecycleState: 'Deleted',
    });
  });

  it('returns ForbiddenException for existing cross-household image metadata', async () => {
    const prisma = createPrismaMock();
    const { service } = createService(prisma);
    const otherHouseholdImage = prisma.__seedImage({
      householdId: 'household-b',
      garmentId: 'garment-b',
    });

    await expect(service.archiveGarmentImage('admin-a', otherHouseholdImage.id)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('returns NotFoundException for missing or archived image resources', async () => {
    const prisma = createPrismaMock();
    const { service } = createService(prisma);
    const archived = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      deletedAt: new Date(),
      lifecycleState: 'Deleted',
    });

    await expect(service.archiveGarmentImage('admin-a', 'missing-image')).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.archiveGarmentImage('admin-a', archived.id)).rejects.toBeInstanceOf(NotFoundException);
  });

  it('confirms a pending MinIO object and marks the first active photo as primary', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const pending = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/pending/original',
      lifecycleState: 'PendingUpload',
      sortOrder: 0,
    });

    await expect(service.confirmUpload('admin-a', pending.id)).resolves.toMatchObject({
      id: pending.id,
      lifecycleState: 'Active',
      isPrimary: true,
      version: 2,
    });
    expect(storage.statObject).toHaveBeenCalledWith('objects/pending/original');
  });

  it('rejects confirm upload for foreign, missing, active, and invalid stored objects before activation', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const foreign = prisma.__seedImage({ householdId: 'household-b', garmentId: 'garment-b', lifecycleState: 'PendingUpload' });
    const active = prisma.__seedImage({ householdId: 'household-a', garmentId: 'garment-a', lifecycleState: 'Active' });
    const badStored = prisma.__seedImage({ householdId: 'household-a', garmentId: 'garment-a', lifecycleState: 'PendingUpload' });

    await expect(service.confirmUpload('admin-a', foreign.id)).rejects.toBeInstanceOf(ForbiddenException);
    await expect(service.confirmUpload('admin-a', 'missing-image')).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.confirmUpload('admin-a', active.id)).rejects.toBeInstanceOf(NotFoundException);

    storage.statObject.mockResolvedValueOnce({ contentType: 'image/gif', sizeBytes: 256 });
    await expect(service.confirmUpload('admin-a', badStored.id)).rejects.toBeInstanceOf(BadRequestException);
  });

  it('reads active same-household image content after authorization', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const image = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/garment-a/original',
      contentType: 'image/png',
    });

    await expect(service.readGarmentImage('admin-a', image.id)).resolves.toEqual({
      buffer: Buffer.from('stored-image'),
      contentType: 'image/png',
    });
    expect(storage.readGarmentImage).toHaveBeenCalledWith('objects/garment-a/original', 'image/png');
  });

  it('rejects cross-household, missing, and archived image content reads before storage access', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const foreign = prisma.__seedImage({
      householdId: 'household-b',
      garmentId: 'garment-b',
    });
    const archived = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      deletedAt: new Date(),
      lifecycleState: 'Deleted',
    });

    await expect(service.readGarmentImage('admin-a', foreign.id)).rejects.toBeInstanceOf(ForbiddenException);
    await expect(service.readGarmentImage('admin-a', 'missing-image')).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.readGarmentImage('admin-a', archived.id)).rejects.toBeInstanceOf(NotFoundException);
    expect(storage.readGarmentImage).not.toHaveBeenCalled();
  });

  it('returns a controlled not-found error when stored image bytes are missing', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    storage.readGarmentImage.mockRejectedValueOnce(new Error('ENOENT /private/storage/objects/garment-a/original'));
    const image = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/garment-a/original',
    });

    await expect(service.readGarmentImage('admin-a', image.id)).rejects.toMatchObject({
      response: { message: 'Image content not found.' },
    });
  });

  it('creates temporary read access only for active same-household images', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const active = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/active/original',
      contentType: 'image/heic',
    });

    await expect(service.createReadAccess('admin-a', active.id)).resolves.toEqual({
      imageId: active.id,
      url: 'https://redacted-read-url.test',
      expiresAt: '2026-05-21T10:15:00.000Z',
      contentType: 'image/heic',
    });
    expect(storage.createReadUrl).toHaveBeenCalledWith('objects/active/original', 900);
  });

  it('denies read access for foreign, missing, archived, and pending image metadata before storage access', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const foreign = prisma.__seedImage({ householdId: 'household-b', garmentId: 'garment-b' });
    const archived = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      deletedAt: new Date(),
      lifecycleState: 'Deleted',
    });
    const pending = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      lifecycleState: 'PendingUpload',
    });

    await expect(service.createReadAccess('admin-a', foreign.id)).rejects.toBeInstanceOf(ForbiddenException);
    await expect(service.createReadAccess('admin-a', 'missing-image')).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.createReadAccess('admin-a', archived.id)).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.createReadAccess('admin-a', pending.id)).rejects.toBeInstanceOf(NotFoundException);
    expect(storage.createReadUrl).not.toHaveBeenCalled();
  });

  it('cleans only stale pending uploads and returns desensitized counts', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const now = new Date('2026-05-22T10:00:00.000Z');
    const stalePending = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/stale-pending/original',
      lifecycleState: 'PendingUpload',
      createdAt: new Date('2026-05-21T09:59:00.000Z'),
    });
    const recentPending = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/recent-pending/original',
      lifecycleState: 'PendingUpload',
      createdAt: new Date('2026-05-22T09:00:00.000Z'),
    });
    const active = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/active/original',
      lifecycleState: 'Active',
      createdAt: new Date('2026-05-21T09:00:00.000Z'),
    });

    const result = await service.cleanupPendingUploads(now);

    expect(result).toEqual({
      scanned: 1,
      deletedMetadata: 1,
      deletedObjects: 1,
      failedObjects: 0,
      cutoffHours: 24,
    });
    expect(JSON.stringify(result)).not.toContain('objects/');
    expect(storage.deleteObject).toHaveBeenCalledTimes(1);
    expect(storage.deleteObject).toHaveBeenCalledWith('objects/stale-pending/original');
    await expect(prisma.garmentImage.findUnique({ where: { id: stalePending.id } })).resolves.toMatchObject({
      lifecycleState: 'Deleted',
      deletedAt: now,
    });
    await expect(prisma.garmentImage.findUnique({ where: { id: recentPending.id } })).resolves.toMatchObject({
      lifecycleState: 'PendingUpload',
      deletedAt: null,
    });
    await expect(prisma.garmentImage.findUnique({ where: { id: active.id } })).resolves.toMatchObject({
      lifecycleState: 'Active',
      deletedAt: null,
    });
  });

  it('counts cleanup storage failures without deleting metadata or leaking object keys', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const now = new Date('2026-05-22T10:00:00.000Z');
    const stalePending = prisma.__seedImage({
      householdId: 'household-a',
      garmentId: 'garment-a',
      objectKey: 'objects/failing-pending/original',
      lifecycleState: 'PendingUpload',
      createdAt: new Date('2026-05-21T09:00:00.000Z'),
    });
    storage.deleteObject.mockRejectedValueOnce(new Error('minio endpoint and object key must stay hidden'));

    const result = await service.cleanupPendingUploads(now);

    expect(result).toEqual({
      scanned: 1,
      deletedMetadata: 0,
      deletedObjects: 0,
      failedObjects: 1,
      cutoffHours: 24,
    });
    expect(JSON.stringify(result)).not.toContain('failing-pending');
    await expect(prisma.garmentImage.findUnique({ where: { id: stalePending.id } })).resolves.toMatchObject({
      lifecycleState: 'PendingUpload',
      deletedAt: null,
    });
  });

  it('protects cleanup trigger with an internal token before calling the service', async () => {
    process.env.INTERNAL_API_TOKEN = 'expected-test-token';
    const cleanupPendingUploads = jest.fn(async () => ({
      scanned: 0,
      deletedMetadata: 0,
      deletedObjects: 0,
      failedObjects: 0,
      cutoffHours: 24 as const,
    }));
    const controller = new ImagesController({ cleanupPendingUploads } as unknown as ImagesService);

    expect(() => controller.cleanupPendingUploads()).toThrow(ForbiddenException);
    expect(() => controller.cleanupPendingUploads('wrong-token')).toThrow(ForbiddenException);
    await expect(controller.cleanupPendingUploads('expected-test-token')).resolves.toMatchObject({ cutoffHours: 24 });
    expect(cleanupPendingUploads).toHaveBeenCalledTimes(1);
  });

  it('creates temporary MinIO upload and read URLs without remote network in tests', async () => {
    process.env.MINIO_HOST = 'storage.example.test';
    process.env.MINIO_BUCKET = 'private-photos';
    process.env['MINIO_' + 'ACCESS_KEY'] = 'redacted-credential-a';
    process.env['MINIO_' + 'SECRET_KEY'] = 'redacted-credential-b';
    process.env.MINIO_USE_SSL = 'true';
    mockMinioClient.presignedPutObject.mockResolvedValueOnce('https://redacted-upload-url.test');
    mockMinioClient.presignedGetObject.mockResolvedValueOnce('https://redacted-read-url.test');
    mockMinioClient.bucketExists.mockResolvedValueOnce(true);
    const storage = new ImageStorageService();

    await expect(storage.createUploadUrl('objects/photo/original', 600)).resolves.toMatchObject({
      url: 'https://redacted-upload-url.test',
      expiresAt: expect.any(Date),
    });
    await expect(storage.createReadUrl('objects/photo/original', 900)).resolves.toMatchObject({
      url: 'https://redacted-read-url.test',
      expiresAt: expect.any(Date),
    });
    await expect(storage.health()).resolves.toBe('reachable');

    expect(mockMinioClient.presignedPutObject).toHaveBeenCalledWith('private-photos', 'objects/photo/original', 600);
    expect(mockMinioClient.presignedGetObject).toHaveBeenCalledWith('private-photos', 'objects/photo/original', 900);
    expect(mockMinioClient.bucketExists).toHaveBeenCalledWith('private-photos');
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  const storage = {
    putGarmentImage: jest.fn(async (garmentId: string) => ({
      objectKey: `objects/${garmentId}/original`,
      thumbnailSmallKey: `objects/${garmentId}/small`,
      thumbnailMediumKey: `objects/${garmentId}/medium`,
      contentType: 'image/jpeg',
      sizeBytes: 10,
      width: 640,
      height: 480,
    })),
    readGarmentImage: jest.fn(async (_objectKey: string, contentType: string) => ({
      buffer: Buffer.from('stored-image'),
      contentType,
    })),
    createUploadUrl: jest.fn(async () => ({
      url: 'https://redacted-upload-url.test',
      expiresAt: new Date('2026-05-21T10:10:00.000Z'),
    })),
    statObject: jest.fn(async () => ({
      contentType: 'image/jpeg',
      sizeBytes: 123_456,
    })),
    deleteObject: jest.fn(async () => undefined),
    createReadUrl: jest.fn(async () => ({
      url: 'https://redacted-read-url.test',
      expiresAt: new Date('2026-05-21T10:15:00.000Z'),
    })),
  };
  return {
    service: new ImagesService(prisma as never, new PermissionsService(prisma as never), storage as unknown as ImageStorageService),
    storage,
  };
}

function testFile() {
  return {
    buffer: Buffer.from('fake-image'),
    mimetype: 'image/jpeg',
    originalname: 'photo.jpg',
    size: 10,
  };
}

function createPrismaMock() {
  let imageSeq = 0;
  const garments = [
    { id: 'garment-a', householdId: 'household-a', deletedAt: null },
    { id: 'garment-b', householdId: 'household-b', deletedAt: null },
  ];
  const images: any[] = [];

  const mock: any = {
    householdMembership: {
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        const roles: Record<string, { householdId: string; role: 'Admin' | 'Member' }> = {
          'admin-a': { householdId: 'household-a', role: 'Admin' },
          'member-a': { householdId: 'household-a', role: 'Member' },
          'admin-b': { householdId: 'household-b', role: 'Admin' },
        };
        const membership = roles[where.userId];
        return membership
          ? { id: `membership-${where.userId}`, householdId: membership.householdId, userId: where.userId, role: membership.role }
          : null;
      }),
    },
    garment: {
      findUnique: jest.fn(async ({ where }: { where: any }) => garments.find((garment) => garment.id === where.id) ?? null),
    },
    garmentImage: {
      findMany: jest.fn(async ({ where }: { where: any }) => images.filter((image) => matchesWhere(image, where))),
      findUnique: jest.fn(async ({ where }: { where: any }) => images.find((image) => image.id === where.id) ?? null),
      count: jest.fn(async ({ where }: { where: any }) => images.filter((image) => matchesWhere(image, where)).length),
      create: jest.fn(async ({ data }: { data: any }) => {
        const image = {
          id: `image-${++imageSeq}`,
          createdAt: new Date(),
          updatedAt: new Date(),
          deletedAt: null,
          version: 1,
          ...data,
        };
        images.push(image);
        return { ...image };
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const image = images.find((item) => item.id === where.id);
        applyData(image, data);
        return { ...image };
      }),
      updateMany: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        for (const image of images.filter((item) => matchesWhere(item, where))) {
          applyData(image, data);
        }
        return {};
      }),
    },
    household: {
      update: jest.fn(async () => ({})),
    },
    $transaction: jest.fn(async (callback: (tx: any) => Promise<unknown>) => callback(mock)),
    __seedImage(data: any) {
      const image = {
        id: `image-${++imageSeq}`,
        objectKey: `object-${imageSeq}`,
        thumbnailSmallKey: `small-${imageSeq}`,
        thumbnailMediumKey: `medium-${imageSeq}`,
        contentType: 'image/jpeg',
        sizeBytes: 0,
        width: 1,
        height: 1,
        sortOrder: imageSeq,
        isPrimary: false,
        lifecycleState: 'Active',
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
        version: 1,
        ...data,
      };
      images.push(image);
      return image;
    },
  };

  return mock;
}

function applyData(record: any, data: any) {
  for (const [key, value] of Object.entries(data)) {
    if (typeof value === 'object' && value && 'increment' in value) {
      record[key] += (value as { increment: number }).increment;
    } else {
      record[key] = value;
    }
  }
  record.updatedAt = new Date();
}

function matchesWhere(record: any, where: any): boolean {
  if (!where) {
    return true;
  }
  return Object.entries(where).every(([key, value]) => matchesValue(record[key], value));
}

function matchesValue(actual: any, expected: any): boolean {
  if (expected && typeof expected === 'object' && !Array.isArray(expected)) {
    if ('lt' in expected) {
      return actual < expected.lt;
    }
  }
  return actual === expected;
}
