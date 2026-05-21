import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { ReviewService } from './review.service';

describe('ReviewService', () => {
  it('returns member summary counts in family member creation order', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ familyMemberId: 'member-a', name: 'A pending', fitStatus: 'TooSmall' });
    prisma.__seedGarment({ familyMemberId: 'member-a', name: 'A normal', fitStatus: 'Fits' });
    prisma.__seedGarment({
      familyMemberId: 'member-c',
      name: 'C pending',
      currentState: 'ToWash',
      fitStatus: 'Fits',
    });

    await expect(service.listMembers('admin-a')).resolves.toMatchObject({
      members: [
        { id: 'member-a', displayName: 'Child A', totalGarmentCount: 2, pendingGarmentCount: 1 },
        { id: 'member-c', displayName: 'Adult A', totalGarmentCount: 1, pendingGarmentCount: 1 },
      ],
    });
  });

  it('orders and caps top reason counts by count then severity', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Too small 1', fitStatus: 'TooSmall', currentState: 'InCloset' });
    prisma.__seedGarment({ name: 'Too small 2', fitStatus: 'TooSmall', currentState: 'InCloset' });
    prisma.__seedGarment({
      name: 'Declutter',
      fitStatus: 'Fits',
      currentState: 'DeclutterCandidate',
    });
    prisma.__seedGarment({ name: 'Wash', fitStatus: 'Fits', currentState: 'ToWash' });
    prisma.__seedGarment({ name: 'Lent', fitStatus: 'Fits', currentState: 'LentOut' });

    const result = await service.listMembers('admin-a');

    expect(result.members[0].topPendingReasons).toEqual([
      { key: 'too_small', label: '偏小', severity: 2, count: 2 },
      { key: 'declutter_candidate', label: '断舍离', severity: 1, count: 1 },
      { key: 'to_wash', label: '待洗', severity: 3, count: 1 },
    ]);
  });

  it('derives multiple pending reasons for fit and lifecycle anomalies', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({
      name: 'Laundry size check',
      fitStatus: 'Unknown',
      currentState: 'ToWash',
    });

    await expect(
      service.listMemberGarments('admin-a', 'member-a', { mode: 'pending' }),
    ).resolves.toMatchObject({
      items: [
        {
          name: 'Laundry size check',
          pendingReasons: [
            { key: 'to_wash', label: '待洗', severity: 3 },
            { key: 'unknown_fit', label: '未知合身', severity: 6 },
          ],
        },
      ],
      total: 1,
    });
  });

  it('sorts pending garments by severity storage path category and name', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({
      name: 'Zulu wash',
      storageNodeId: 'storage-a',
      categoryKey: 'tops',
      fitStatus: 'Fits',
      currentState: 'ToWash',
    });
    prisma.__seedGarment({
      name: 'Alpha wash',
      storageNodeId: 'storage-a',
      categoryKey: 'tops',
      fitStatus: 'Fits',
      currentState: 'ToWash',
    });
    prisma.__seedGarment({
      name: 'Box wash',
      storageNodeId: 'storage-a-2',
      categoryKey: 'tops',
      fitStatus: 'Fits',
      currentState: 'ToWash',
    });
    prisma.__seedGarment({
      name: 'Too small',
      storageNodeId: 'storage-z',
      categoryKey: 'outerwear',
      fitStatus: 'TooSmall',
      currentState: 'InCloset',
    });
    prisma.__seedGarment({
      name: 'Declutter',
      storageNodeId: 'storage-z',
      categoryKey: 'outerwear',
      fitStatus: 'Fits',
      currentState: 'DeclutterCandidate',
    });

    const result = await service.listMemberGarments('admin-a', 'member-a', {});

    expect(result.items.map((item: any) => item.name)).toEqual([
      'Declutter',
      'Too small',
      'Box wash',
      'Alpha wash',
      'Zulu wash',
    ]);
  });

  it('filters member garments by season category fit and direct storage location', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({
      name: 'Matching drawer shirt',
      categoryKey: 'tops',
      seasonKeys: ['spring'],
      fitStatus: 'TooSmall',
      storageNodeId: 'storage-a-2',
    });
    prisma.__seedGarment({
      name: 'Descendant should not match parent',
      categoryKey: 'tops',
      seasonKeys: ['spring'],
      fitStatus: 'TooSmall',
      storageNodeId: 'storage-a-2-child',
    });
    prisma.__seedGarment({
      name: 'Wrong category',
      categoryKey: 'bottoms',
      seasonKeys: ['spring'],
      fitStatus: 'TooSmall',
      storageNodeId: 'storage-a-2',
    });
    prisma.__seedGarment({
      name: 'Wrong fit',
      categoryKey: 'tops',
      seasonKeys: ['spring'],
      fitStatus: 'Fits',
      storageNodeId: 'storage-a-2',
    });

    await expect(
      service.listMemberGarments('admin-a', 'member-a', {
        mode: 'all',
        seasonKeys: ['spring', 'winter'],
        categoryKey: 'tops',
        fitStatus: 'TooSmall',
        storageNodeId: 'storage-a-2',
      }),
    ).resolves.toMatchObject({
      items: [{ name: 'Matching drawer shirt' }],
      total: 1,
    });
  });

  it('switches between pending and all modes while preserving pending reason tags', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Normal', fitStatus: 'Fits', currentState: 'InCloset' });
    prisma.__seedGarment({ name: 'Pending', fitStatus: 'TooLarge', currentState: 'InCloset' });

    await expect(
      service.listMemberGarments('admin-a', 'member-a', { mode: 'pending' }),
    ).resolves.toMatchObject({
      items: [{ name: 'Pending', pendingReasons: [{ key: 'too_large' }] }],
      total: 1,
    });
    await expect(
      service.listMemberGarments('admin-a', 'member-a', { mode: 'all' }),
    ).resolves.toMatchObject({
      total: 2,
    });
  });

  it('returns pagination metadata for review garment lists', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Pending 1', fitStatus: 'Unknown' });
    prisma.__seedGarment({ name: 'Pending 2', fitStatus: 'Unknown' });
    prisma.__seedGarment({ name: 'Pending 3', fitStatus: 'Unknown' });

    await expect(
      service.listMemberGarments('admin-a', 'member-a', { limit: 2, offset: 1 }),
    ).resolves.toMatchObject({
      total: 3,
      limit: 2,
      offset: 1,
      hasMore: false,
    });
  });

  it('excludes archived garments and archived members', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    prisma.__seedGarment({ name: 'Active', fitStatus: 'TooSmall' });
    prisma.__seedGarment({
      name: 'Archived garment',
      fitStatus: 'TooSmall',
      deletedAt: new Date(),
    });
    prisma.__seedGarment({
      name: 'Archived member garment',
      familyMemberId: 'member-archived',
      fitStatus: 'TooSmall',
    });

    const summary = await service.listMembers('admin-a');
    expect(summary.members.map((member: any) => member.id)).toEqual(['member-a', 'member-c']);
    await expect(service.listMemberGarments('admin-a', 'member-a', {})).resolves.toMatchObject({
      items: [{ name: 'Active' }],
      total: 1,
    });
    await expect(
      service.listMemberGarments('admin-a', 'member-archived', {}),
    ).rejects.toBeInstanceOf(NotFoundException);
  });

  it('rejects cross-household member review access', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    await expect(service.listMemberGarments('admin-a', 'member-b', {})).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  return new ReviewService(prisma as never, new PermissionsService(prisma as never));
}

function createPrismaMock() {
  let garmentSeq = 0;
  const familyMembers = [
    {
      id: 'member-a',
      householdId: 'household-a',
      displayName: 'Child A',
      sortOrder: 1,
      createdAt: new Date('2026-01-01T00:00:00Z'),
      deletedAt: null,
      archivedAt: null,
    },
    {
      id: 'member-c',
      householdId: 'household-a',
      displayName: 'Adult A',
      sortOrder: 2,
      createdAt: new Date('2026-01-02T00:00:00Z'),
      deletedAt: null,
      archivedAt: null,
    },
    {
      id: 'member-archived',
      householdId: 'household-a',
      displayName: 'Archived',
      sortOrder: 3,
      createdAt: new Date('2026-01-03T00:00:00Z'),
      deletedAt: null,
      archivedAt: new Date('2026-01-04T00:00:00Z'),
    },
    {
      id: 'member-b',
      householdId: 'household-b',
      displayName: 'Child B',
      sortOrder: 1,
      createdAt: new Date('2026-01-01T00:00:00Z'),
      deletedAt: null,
      archivedAt: null,
    },
  ];
  const storageNodes = [
    { id: 'storage-a', householdId: 'household-a', fullPath: 'Wardrobe A', deletedAt: null },
    { id: 'storage-a-2', householdId: 'household-a', fullPath: 'Box A', deletedAt: null },
    {
      id: 'storage-a-2-child',
      householdId: 'household-a',
      fullPath: 'Box A / Inner Bag',
      deletedAt: null,
    },
    { id: 'storage-z', householdId: 'household-a', fullPath: 'Wardrobe Z', deletedAt: null },
    { id: 'storage-b', householdId: 'household-b', fullPath: 'Wardrobe B', deletedAt: null },
  ];
  const garments: any[] = [];

  const mock: any = {
    householdMembership: {
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        const roles: Record<string, { householdId: string; role: 'Admin' | 'Member' }> = {
          'admin-a': { householdId: 'household-a', role: 'Admin' },
          'member-a-user': { householdId: 'household-a', role: 'Member' },
          'admin-b': { householdId: 'household-b', role: 'Admin' },
        };
        const membership = roles[where.userId];
        return membership
          ? {
              id: `membership-${where.userId}`,
              householdId: membership.householdId,
              userId: where.userId,
              role: membership.role,
            }
          : null;
      }),
    },
    familyMember: {
      findMany: jest.fn(async ({ where, orderBy }: { where?: any; orderBy?: any[] } = {}) => {
        const matched = familyMembers.filter((member) => matchesWhere(member, where));
        return orderBy ? [...matched].sort(compareMembers) : matched;
      }),
      findFirst: jest.fn(
        async ({ where }: { where?: any } = {}) =>
          familyMembers.find((member) => matchesWhere(member, where)) ?? null,
      ),
    },
    garment: {
      findMany: jest.fn(async ({ where }: { where?: any } = {}) =>
        garments.filter((garment) => matchesWhere(garment, where)).map(enrichGarment),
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

function compareMembers(lhs: any, rhs: any): number {
  return (
    (lhs.sortOrder ?? 0) - (rhs.sortOrder ?? 0) ||
    (lhs.createdAt?.getTime() ?? 0) - (rhs.createdAt?.getTime() ?? 0) ||
    lhs.id.localeCompare(rhs.id)
  );
}

function matchesWhere(record: any, where: any): boolean {
  if (!where) {
    return true;
  }
  return Object.entries(where).every(([key, value]) => {
    if (value && typeof value === 'object' && 'hasSome' in value) {
      const listFilter = value as { hasSome: string[] };
      return (
        Array.isArray(record[key]) &&
        record[key].some((item: string) => listFilter.hasSome.includes(item))
      );
    }
    return record[key] === value;
  });
}
