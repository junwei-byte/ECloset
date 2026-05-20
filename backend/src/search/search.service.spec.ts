import { ForbiddenException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { SearchService } from './search.service';

describe('SearchService', () => {
  it('matches garment name size note and dictionary labels', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Blue Raincoat', sizeNote: '120cm', categoryKey: 'outerwear', seasonKeys: ['winter'] });
    prisma.__seedGarment({ name: 'Cotton Pants', categoryKey: 'bottoms', seasonKeys: ['spring'] });

    await expect(service.searchGarments('admin-a', { q: 'rain' })).resolves.toMatchObject({
      garments: [{ name: 'Blue Raincoat' }],
      total: 1,
    });
    await expect(service.searchGarments('admin-a', { q: '120' })).resolves.toMatchObject({
      garments: [{ name: 'Blue Raincoat' }],
      total: 1,
    });
    await expect(service.searchGarments('admin-a', { q: 'Outerwear' })).resolves.toMatchObject({
      garments: [{ name: 'Blue Raincoat' }],
      total: 1,
    });
    await expect(service.searchGarments('admin-a', { q: 'winter' })).resolves.toMatchObject({
      garments: [{ name: 'Blue Raincoat' }],
      total: 1,
    });
  });

  it('matches keyword case insensitively and partially', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Green Hoodie' });

    await expect(service.searchGarments('admin-a', { q: 'hood' })).resolves.toMatchObject({
      garments: [{ name: 'Green Hoodie' }],
      total: 1,
    });
    await expect(service.searchGarments('admin-a', { q: 'GREEN' })).resolves.toMatchObject({
      garments: [{ name: 'Green Hoodie' }],
      total: 1,
    });
  });

  it('does not match owner name or storage path as keyword', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Plain Tee', familyMemberId: 'member-a', storageNodeId: 'storage-a' });

    await expect(service.searchGarments('admin-a', { q: 'Child A' })).resolves.toEqual({ garments: [], total: 0 });
    await expect(service.searchGarments('admin-a', { q: 'Wardrobe' })).resolves.toEqual({ garments: [], total: 0 });
  });

  it('combines filters with season OR', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Spring Shirt', categoryKey: 'tops', seasonKeys: ['spring'] });
    prisma.__seedGarment({ name: 'Winter Shirt', categoryKey: 'tops', seasonKeys: ['winter'] });
    prisma.__seedGarment({ name: 'Summer Shorts', categoryKey: 'bottoms', seasonKeys: ['summer'] });

    await expect(service.searchGarments('admin-a', { categoryKey: 'tops', seasonKeys: ['spring', 'winter'] })).resolves.toMatchObject({
      garments: [{ name: 'Spring Shirt' }, { name: 'Winter Shirt' }],
      total: 2,
    });
  });

  it('filters direct storage node', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Drawer Tee', storageNodeId: 'storage-a-2' });
    prisma.__seedGarment({ name: 'Wardrobe Tee', storageNodeId: 'storage-a' });

    await expect(service.searchGarments('admin-a', { storageNodeId: 'storage-a-2' })).resolves.toMatchObject({
      garments: [{ name: 'Drawer Tee' }],
      total: 1,
    });
  });

  it('orders by storage full path', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Second', storageNodeId: 'storage-a' });
    prisma.__seedGarment({ name: 'First', storageNodeId: 'storage-a-2' });
    prisma.__seedGarment({ name: 'Third', storageNodeId: 'storage-b-visible' });

    const result = await service.searchGarments('admin-a', {});

    expect(result.garments.map((garment: any) => garment.storageFullPath)).toEqual(['Box A', 'Wardrobe A', 'Wardrobe C']);
  });

  it('returns filtered results when q is empty', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Too Small Coat', fitStatus: 'TooSmall', currentState: 'InCloset' });
    prisma.__seedGarment({ name: 'Washed Coat', fitStatus: 'Fits', currentState: 'ToWash' });

    await expect(service.searchGarments('admin-a', { fitStatus: 'TooSmall', state: 'InCloset' })).resolves.toMatchObject({
      garments: [{ name: 'Too Small Coat' }],
      total: 1,
    });
  });

  it('excludes archived garments and cross-household garments', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Active' });
    prisma.__seedGarment({ name: 'Archived', deletedAt: new Date() });
    prisma.__seedGarment({
      householdId: 'household-b',
      familyMemberId: 'member-b',
      storageNodeId: 'storage-b',
      name: 'Other Household',
    });

    await expect(service.searchGarments('admin-a', {})).resolves.toMatchObject({
      garments: [{ name: 'Active' }],
      total: 1,
    });
    await expect(service.searchGarments('admin-a', { ownerId: 'member-b' })).resolves.toEqual({ garments: [], total: 0 });
    await expect(service.searchGarments('admin-a', { storageNodeId: 'storage-b' })).resolves.toEqual({ garments: [], total: 0 });
  });

  it('returns ForbiddenException when membership belongs to another household resource path', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ householdId: 'household-b', familyMemberId: 'member-b', storageNodeId: 'storage-b' });

    await expect(service.searchGarments('admin-b', { ownerId: 'member-a' })).resolves.toEqual({ garments: [], total: 0 });
    await expect(service.searchGarments('unknown-user', {})).rejects.toThrow();
    await expect(new PermissionsService(prisma as never).assertResourceAccess('admin-a', { householdId: 'household-b' })).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  return new SearchService(prisma as never, new PermissionsService(prisma as never));
}

function createPrismaMock() {
  let garmentSeq = 0;
  const familyMembers = [
    { id: 'member-a', householdId: 'household-a', displayName: 'Child A', deletedAt: null, archivedAt: null },
    { id: 'member-b', householdId: 'household-b', displayName: 'Child B', deletedAt: null, archivedAt: null },
  ];
  const storageNodes = [
    { id: 'storage-a', householdId: 'household-a', fullPath: 'Wardrobe A', deletedAt: null },
    { id: 'storage-a-2', householdId: 'household-a', fullPath: 'Box A', deletedAt: null },
    { id: 'storage-b-visible', householdId: 'household-a', fullPath: 'Wardrobe C', deletedAt: null },
    { id: 'storage-b', householdId: 'household-b', fullPath: 'Wardrobe B', deletedAt: null },
  ];
  const garments: any[] = [];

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
      findMany: jest.fn(async ({ where, take }: { where?: any; take?: number } = {}) =>
        garments
          .filter((garment) => matchesWhere(garment, where))
          .slice(0, take ?? garments.length)
          .map(enrichGarment),
      ),
    },
    __seedGarment(data: any) {
      const garment = {
        id: `garment-${++garmentSeq}`,
        householdId: 'household-a',
        familyMemberId: 'member-a',
        storageNodeId: 'storage-a',
        name: 'Seeded Garment',
        categoryKey: 'tops',
        seasonKeys: ['spring'],
        fitStatus: 'Unknown',
        currentState: 'InCloset',
        sizeNote: null,
        createdAt: new Date(`2026-01-01T00:01:${String(garmentSeq).padStart(2, '0')}Z`),
        updatedAt: new Date(`2026-01-01T00:01:${String(garmentSeq).padStart(2, '0')}Z`),
        deletedAt: null,
        version: 1,
        ...data,
      };
      garments.push(garment);
      return { ...garment };
    },
  };

  function enrichGarment(garment: any) {
    const familyMember = familyMembers.find((member) => member.id === garment.familyMemberId);
    const storageNode = storageNodes.find((node) => node.id === garment.storageNodeId);
    return { ...garment, familyMember, storageNode, images: [] };
  }

  return mock;
}

function matchesWhere(record: any, where: any): boolean {
  if (!where) {
    return true;
  }
  return Object.entries(where).every(([key, value]) => {
    if (value && typeof value === 'object' && 'hasSome' in value) {
      const listFilter = value as { hasSome: string[] };
      return Array.isArray(record[key]) && record[key].some((item: string) => listFilter.hasSome.includes(item));
    }
    return record[key] === value;
  });
}
