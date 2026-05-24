import { ConflictException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { mkdtemp, readFile, rm } from 'fs/promises';
import { join } from 'path';
import { tmpdir } from 'os';
import { PermissionsService } from '../households/permissions.service';
import { ImageStorageService } from './image-storage.service';
import { ImagesService } from './images.service';

describe('ImagesService', () => {
  const originalStorageRoot = process.env.ECLOSET_IMAGE_STORAGE_ROOT;

  afterEach(() => {
    if (originalStorageRoot === undefined) {
      delete process.env.ECLOSET_IMAGE_STORAGE_ROOT;
    } else {
      process.env.ECLOSET_IMAGE_STORAGE_ROOT = originalStorageRoot;
    }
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

  it('marks the first active uploaded image as primary and stores keys only', async () => {
    const prisma = createPrismaMock();
    const { service, storage } = createService(prisma);
    const file = testFile();

    const image = await service.uploadGarmentImage('admin-a', 'garment-a', file);

    expect(image).toMatchObject({
      objectKey: 'objects/garment-a/original',
      thumbnailSmallKey: 'objects/garment-a/small',
      thumbnailMediumKey: 'objects/garment-a/medium',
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
    const { service } = createService(prisma);
    const image = await service.uploadGarmentImage('admin-a', 'garment-a', testFile());

    await service.archiveGarmentImage('admin-a', image.id);

    await expect(service.listGarmentImages('admin-a', 'garment-a')).resolves.toEqual({
      garmentId: 'garment-a',
      images: [],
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

  it('persists and reads garment image bytes through local filesystem storage', async () => {
    const storageRoot = await mkdtemp(join(tmpdir(), 'ecloset-images-'));
    process.env.ECLOSET_IMAGE_STORAGE_ROOT = storageRoot;
    const storage = new ImageStorageService();

    try {
      const stored = await storage.putGarmentImage('garment-a', testFile());
      const persistedBytes = await readFile(join(storageRoot, stored.objectKey));
      const read = await storage.readGarmentImage(stored.objectKey, stored.contentType);

      expect(persistedBytes).toEqual(Buffer.from('fake-image'));
      expect(read).toEqual({ buffer: Buffer.from('fake-image'), contentType: 'image/jpeg' });
      expect(stored.objectKey).toMatch(/^garments\/garment-a\/.+\/original$/);
    } finally {
      await rm(storageRoot, { recursive: true, force: true });
    }
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  const storage = {
    putGarmentImage: jest.fn(async (garmentId: string) => ({
      objectKey: `objects/${garmentId}/original`,
      thumbnailSmallKey: `objects/${garmentId}/small`,
      thumbnailMediumKey: `objects/${garmentId}/medium`,
      contentType: 'image/jpeg',
      width: 640,
      height: 480,
    })),
    readGarmentImage: jest.fn(async (_objectKey: string, contentType: string) => ({
      buffer: Buffer.from('stored-image'),
      contentType,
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
  return Object.entries(where).every(([key, value]) => record[key] === value);
}
