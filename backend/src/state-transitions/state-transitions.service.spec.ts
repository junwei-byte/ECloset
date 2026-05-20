import { BadRequestException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { StateTransitionsService } from './state-transitions.service';

describe('StateTransitionsService', () => {
  it('transitions to all garment lifecycle states', async () => {
    for (const state of ['ToWash', 'LentOut', 'DeclutterCandidate', 'InCloset'] as const) {
      const prisma = createPrismaMock();
      const service = createService(prisma);
      const garment = prisma.__seedGarment({ currentState: state === 'InCloset' ? 'ToWash' : 'InCloset' });

      const result = await service.transitionGarmentState('admin-a', garment.id, { newState: state });

      expect(result.garment.currentState).toBe(state);
      expect(prisma.__history.at(-1)).toMatchObject({
        garmentId: garment.id,
        newState: state,
        actorUserId: 'admin-a',
      });
    }
  });

  it('writes state history with optional note', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const garment = prisma.__seedGarment({ currentState: 'InCloset' });

    await service.transitionGarmentState('admin-a', garment.id, { newState: 'ToWash', note: '  laundry basket  ' });

    expect(prisma.__history).toHaveLength(1);
    expect(prisma.__history[0]).toMatchObject({
      householdId: 'household-a',
      garmentId: garment.id,
      previousState: 'InCloset',
      newState: 'ToWash',
      actorUserId: 'admin-a',
      note: 'laundry basket',
    });
    expect(prisma.__history[0].changedAt).toBeInstanceOf(Date);
  });

  it('rejects same-state transitions', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const garment = prisma.__seedGarment({ currentState: 'InCloset' });

    await expect(service.transitionGarmentState('admin-a', garment.id, { newState: 'InCloset' })).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(prisma.__history).toHaveLength(0);
  });

  it('returns recent history metadata', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const garment = prisma.__seedGarment({ currentState: 'InCloset' });
    prisma.__seedHistory(garment.id, { previousState: null, newState: 'InCloset' });
    prisma.__seedHistory(garment.id, { previousState: 'InCloset', newState: 'ToWash' });
    prisma.__seedHistory(garment.id, { previousState: 'ToWash', newState: 'InCloset' });
    prisma.__seedHistory(garment.id, { previousState: 'InCloset', newState: 'LentOut' });
    prisma.__seedHistory(garment.id, { previousState: 'LentOut', newState: 'InCloset' });

    const result = await service.transitionGarmentState('admin-a', garment.id, { newState: 'DeclutterCandidate' });

    expect(result.recentHistory).toHaveLength(5);
    expect(result.total).toBe(6);
    expect(result.hasMore).toBe(true);
    expect(result.recentHistory[0]).toMatchObject({
      newState: 'DeclutterCandidate',
      actorDisplayName: 'Admin A',
    });
  });

  it('returns full history with actor display fallback', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const garment = prisma.__seedGarment({ currentState: 'InCloset' });
    prisma.__seedHistory(garment.id, { actorUserId: 'admin-a', previousState: null, newState: 'InCloset' });
    prisma.__seedHistory(garment.id, { actorUserId: 'email-user', previousState: 'InCloset', newState: 'ToWash' });
    prisma.__seedHistory(garment.id, { actorUserId: 'unknown-actor', previousState: 'ToWash', newState: 'InCloset' });

    const result = await service.listGarmentStateHistory('admin-a', garment.id, { limit: 10, offset: 0 });

    expect(result.total).toBe(3);
    expect(result.hasMore).toBe(false);
    expect(result.history.map((item: any) => item.actorDisplayName)).toEqual(['Unknown user', 'actor@example.com', 'Admin A']);
  });

  it('allows Member role to transition household garments', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const garment = prisma.__seedGarment({ currentState: 'InCloset' });

    const result = await service.transitionGarmentState('member-a', garment.id, { newState: 'ToWash' });

    expect(result.garment.currentState).toBe('ToWash');
    expect(prisma.household.update).toHaveBeenCalledWith({
      where: { id: 'household-a' },
      data: { serverVersion: { increment: 1 } },
    });
  });

  it('rejects cross-household or archived garments', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const otherHousehold = prisma.__seedGarment({ householdId: 'household-b', familyMemberId: 'member-b', storageNodeId: 'storage-b' });
    const archived = prisma.__seedGarment({ deletedAt: new Date() });

    await expect(service.transitionGarmentState('admin-a', otherHousehold.id, { newState: 'ToWash' })).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    await expect(service.transitionGarmentState('admin-a', archived.id, { newState: 'ToWash' })).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  return new StateTransitionsService(prisma as never, new PermissionsService(prisma as never));
}

function createPrismaMock() {
  let garmentSeq = 0;
  let historySeq = 0;
  const users = [
    { id: 'admin-a', displayName: 'Admin A', identities: [{ email: 'admin@example.com', deletedAt: null, createdAt: new Date('2026-01-01T00:00:00Z') }] },
    { id: 'member-a', displayName: 'Member A', identities: [{ email: 'member@example.com', deletedAt: null, createdAt: new Date('2026-01-01T00:00:00Z') }] },
    { id: 'email-user', displayName: null, identities: [{ email: 'actor@example.com', deletedAt: null, createdAt: new Date('2026-01-01T00:00:00Z') }] },
    { id: 'unknown-actor', displayName: null, identities: [] },
  ];
  const familyMembers = [
    { id: 'member-a', householdId: 'household-a', displayName: 'Child A', deletedAt: null, archivedAt: null },
    { id: 'member-b', householdId: 'household-b', displayName: 'Child B', deletedAt: null, archivedAt: null },
  ];
  const storageNodes = [
    { id: 'storage-a', householdId: 'household-a', fullPath: 'Wardrobe A', deletedAt: null },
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
    garment: {
      findUnique: jest.fn(async ({ where }: { where: any }) => {
        const garment = garments.find((item) => item.id === where.id);
        return garment ? enrichGarment(garment) : null;
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const garment = garments.find((item) => item.id === where.id);
        applyData(garment, data);
        return { ...garment };
      }),
    },
    garmentStateHistory: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const record = {
          id: `history-${++historySeq}`,
          changedAt: new Date(`2026-01-01T00:02:${String(historySeq).padStart(2, '0')}Z`),
          createdAt: new Date(`2026-01-01T00:02:${String(historySeq).padStart(2, '0')}Z`),
          deletedAt: null,
          ...data,
        };
        history.push(record);
        return record;
      }),
      findMany: jest.fn(async ({ where, take, skip }: { where: any; take: number; skip: number }) =>
        history
          .filter((item) => matchesWhere(item, where))
          .sort(compareHistory)
          .slice(skip, skip + take)
          .map(enrichHistory),
      ),
      count: jest.fn(async ({ where }: { where: any }) => history.filter((item) => matchesWhere(item, where)).length),
    },
    household: {
      update: jest.fn(async () => ({})),
    },
    $transaction: jest.fn(async (callback: (tx: any) => Promise<unknown>) => callback(mock)),
    __seedGarment(data: any = {}) {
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
    __seedHistory(garmentId: string, data: any = {}) {
      const garment = garments.find((item) => item.id === garmentId);
      const record = {
        id: `history-${++historySeq}`,
        householdId: garment?.householdId ?? 'household-a',
        garmentId,
        previousState: 'InCloset',
        newState: 'ToWash',
        actorUserId: 'admin-a',
        note: null,
        changedAt: new Date(`2026-01-01T00:02:${String(historySeq).padStart(2, '0')}Z`),
        createdAt: new Date(`2026-01-01T00:02:${String(historySeq).padStart(2, '0')}Z`),
        deletedAt: null,
        ...data,
      };
      history.push(record);
      return { ...record };
    },
  };

  function enrichGarment(garment: any) {
    const familyMember = familyMembers.find((member) => member.id === garment.familyMemberId);
    const storageNode = storageNodes.find((node) => node.id === garment.storageNodeId);
    return { ...garment, familyMember, storageNode, images: [] };
  }

  function enrichHistory(record: any) {
    const actor = users.find((user) => user.id === record.actorUserId) ?? null;
    return { ...record, actor };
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

function compareHistory(lhs: any, rhs: any): number {
  return (
    rhs.changedAt.getTime() - lhs.changedAt.getTime() ||
    rhs.createdAt.getTime() - lhs.createdAt.getTime() ||
    rhs.id.localeCompare(lhs.id)
  );
}
