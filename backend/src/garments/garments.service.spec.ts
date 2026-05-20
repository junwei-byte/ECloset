import { BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { GarmentsService } from './garments.service';

describe('GarmentsService', () => {
  it('rejects empty garment name and empty seasons', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    await expect(service.create('admin-a', validCreate({ name: '   ' }))).rejects.toBeInstanceOf(BadRequestException);
    await expect(service.create('admin-a', validCreate({ seasonKeys: [] }))).rejects.toBeInstanceOf(BadRequestException);
  });

  it('rejects owner and storage resources from another household', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    await expect(service.create('admin-a', validCreate({ familyMemberId: 'member-b' }))).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    await expect(service.create('admin-a', validCreate({ storageNodeId: 'storage-b' }))).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('allows Member role to create, edit, and archive garments', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    const created = await service.create('member-a', validCreate({ name: 'Raincoat' }));
    const updated = await service.update('member-a', created.id, { name: 'Blue Raincoat' });
    const archived = await service.archive('member-a', created.id);

    expect(updated.name).toBe('Blue Raincoat');
    expect(archived.id).toBe(created.id);
  });

  it('writes initial GarmentStateHistory with previousState null on create', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    const created = await service.create('admin-a', validCreate({ currentState: 'InCloset' }));

    expect(created.currentState).toBe('InCloset');
    expect(prisma.__history).toHaveLength(1);
    expect(prisma.__history[0]).toMatchObject({
      garmentId: created.id,
      previousState: null,
      newState: 'InCloset',
      actorUserId: 'admin-a',
    });
  });

  it('writes state history only when currentState changes', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const created = await service.create('admin-a', validCreate());

    await service.update('admin-a', created.id, { storageNodeId: 'storage-a-2' });
    expect(prisma.__history).toHaveLength(1);

    await service.update('admin-a', created.id, { currentState: 'ToWash' });
    expect(prisma.__history).toHaveLength(2);
    expect(prisma.__history[1]).toMatchObject({
      previousState: 'InCloset',
      newState: 'ToWash',
    });
  });

  it('hides archived garments from recent list', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const created = await service.create('admin-a', validCreate());

    await expect(service.listRecent('admin-a')).resolves.toMatchObject({ garments: [{ id: created.id }] });
    await service.archive('admin-a', created.id);
    await expect(service.listRecent('admin-a')).resolves.toEqual({ garments: [] });
  });

  it('returns ForbiddenException for existing cross-household garment resources', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const otherHouseholdGarment = prisma.__seedGarment({
      householdId: 'household-b',
      familyMemberId: 'member-b',
      storageNodeId: 'storage-b',
    });

    await expect(service.update('admin-a', otherHouseholdGarment.id, { name: 'Renamed' })).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('returns NotFoundException for missing or archived garment resources', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const archived = prisma.__seedGarment({ householdId: 'household-a', deletedAt: new Date() });

    await expect(service.update('admin-a', 'missing-garment', { name: 'Nope' })).rejects.toBeInstanceOf(
      NotFoundException,
    );
    await expect(service.update('admin-a', archived.id, { name: 'Nope' })).rejects.toBeInstanceOf(NotFoundException);
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  return new GarmentsService(prisma as never, new PermissionsService(prisma as never));
}

function validCreate(overrides: Record<string, unknown> = {}) {
  return {
    name: 'T-shirt',
    familyMemberId: 'member-a',
    categoryKey: 'tops',
    seasonKeys: ['spring'],
    storageNodeId: 'storage-a',
    currentState: 'InCloset',
    fitStatus: 'Unknown',
    ...overrides,
  } as any;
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
    { id: 'storage-b', householdId: 'household-b', fullPath: 'Wardrobe B', deletedAt: null },
  ];
  const garments: any[] = [];
  const history: any[] = [];

  const mock: any = {
    __history: history,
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
    familyMember: {
      findUnique: jest.fn(async ({ where }: { where: any }) => familyMembers.find((member) => member.id === where.id) ?? null),
    },
    storageNode: {
      findUnique: jest.fn(async ({ where }: { where: any }) => storageNodes.find((node) => node.id === where.id) ?? null),
    },
    garment: {
      findMany: jest.fn(async ({ where }: { where: any }) =>
        garments
          .filter((garment) => matchesWhere(garment, where))
          .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime())
          .map(enrichGarment),
      ),
      findUnique: jest.fn(async ({ where }: { where: any }) => {
        const garment = garments.find((item) => item.id === where.id);
        return garment ? enrichGarment(garment) : null;
      }),
      create: jest.fn(async ({ data }: { data: any }) => {
        const garment = {
          id: `garment-${++garmentSeq}`,
          createdAt: new Date(`2026-01-01T00:00:${String(garmentSeq).padStart(2, '0')}Z`),
          updatedAt: new Date(`2026-01-01T00:00:${String(garmentSeq).padStart(2, '0')}Z`),
          deletedAt: null,
          version: 1,
          sizeNote: null,
          ...data,
        };
        garments.push(garment);
        return { ...garment };
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const garment = garments.find((item) => item.id === where.id);
        applyData(garment, data);
        return { ...garment };
      }),
    },
    garmentStateHistory: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const record = { id: `history-${history.length + 1}`, ...data };
        history.push(record);
        return record;
      }),
    },
    household: {
      update: jest.fn(async () => ({})),
    },
    $transaction: jest.fn(async (callback: (tx: any) => Promise<unknown>) => callback(mock)),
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
