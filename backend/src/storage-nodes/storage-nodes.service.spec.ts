import { BadRequestException, ConflictException, ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { StorageNodesService } from './storage-nodes.service';

describe('StorageNodesService', () => {
  it('creates top-level and child nodes with cached paths', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    const topLevel = await service.create('admin-a', { name: 'Main Wardrobe' });
    const child = await service.create('admin-a', { parentId: topLevel.id, name: 'Drawer A' });

    expect(topLevel.fullPath).toBe('Main Wardrobe');
    expect(topLevel.pathDepth).toBe(0);
    expect(child.fullPath).toBe('Main Wardrobe / Drawer A');
    expect(child.pathDepth).toBe(1);
    expect(prisma.household.update).toHaveBeenCalledTimes(2);
  });

  it('rejects duplicate active sibling names and allows same name under different parents', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const parentA = await service.create('admin-a', { name: 'Wardrobe A' });
    const parentB = await service.create('admin-a', { name: 'Wardrobe B' });

    await service.create('admin-a', { parentId: parentA.id, name: 'Drawer' });

    await expect(service.create('admin-a', { parentId: parentA.id, name: 'Drawer' })).rejects.toBeInstanceOf(
      ConflictException,
    );
    await expect(service.create('admin-a', { parentId: parentB.id, name: 'Drawer' })).resolves.toMatchObject({
      name: 'Drawer',
      fullPath: 'Wardrobe B / Drawer',
    });
  });

  it('rejects moving a node to itself or a descendant', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const parent = await service.create('admin-a', { name: 'Wardrobe' });
    const child = await service.create('admin-a', { parentId: parent.id, name: 'Drawer' });

    await expect(service.move('admin-a', parent.id, { parentId: parent.id })).rejects.toBeInstanceOf(
      BadRequestException,
    );
    await expect(service.move('admin-a', parent.id, { parentId: child.id })).rejects.toBeInstanceOf(
      BadRequestException,
    );
  });

  it('refreshes subtree fullPath and pathDepth after a legal move', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const wardrobe = await service.create('admin-a', { name: 'Wardrobe' });
    const drawer = await service.create('admin-a', { parentId: wardrobe.id, name: 'Drawer' });
    const box = await service.create('admin-a', { name: 'Box' });

    const moved = await service.move('admin-a', wardrobe.id, { parentId: box.id });
    const nodes = await service.list('admin-a');

    expect(moved.fullPath).toBe('Box / Wardrobe');
    expect(moved.pathDepth).toBe(1);
    expect(nodes.find((node) => node.id === drawer.id)).toMatchObject({
      fullPath: 'Box / Wardrobe / Drawer',
      pathDepth: 2,
    });
  });

  it('blocks archive when active garments exist in descendants', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const parent = await service.create('admin-a', { name: 'Wardrobe' });
    const child = await service.create('admin-a', { parentId: parent.id, name: 'Drawer' });
    prisma.__seedGarment({ householdId: 'household-a', storageNodeId: child.id, name: 'Raincoat' });

    await expect(service.archive('admin-a', parent.id)).rejects.toBeInstanceOf(ConflictException);
  });

  it('archives an empty subtree', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const parent = await service.create('admin-a', { name: 'Wardrobe' });
    const child = await service.create('admin-a', { parentId: parent.id, name: 'Drawer' });

    await expect(service.archive('admin-a', parent.id)).resolves.toMatchObject({ id: parent.id });
    await expect(service.archive('admin-a', child.id)).rejects.toBeInstanceOf(NotFoundException);
  });

  it('allows Member storage mutations', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);

    await expect(service.create('member-a', { name: 'Shared Closet' })).resolves.toMatchObject({
      householdId: 'household-a',
      name: 'Shared Closet',
    });
  });

  it('returns ForbiddenException for existing cross-household storage resources', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const otherHouseholdNode = prisma.__seedNode({
      householdId: 'household-b',
      name: 'Other Wardrobe',
      fullPath: 'Other Wardrobe',
      pathDepth: 0,
    });

    await expect(service.update('admin-a', otherHouseholdNode.id, { name: 'Renamed' })).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('returns NotFoundException for missing or archived storage resources', async () => {
    const prisma = createPrismaMock();
    const service = createService(prisma);
    const archived = prisma.__seedNode({
      householdId: 'household-a',
      name: 'Old Box',
      fullPath: 'Old Box',
      pathDepth: 0,
      deletedAt: new Date(),
    });

    await expect(service.update('admin-a', 'missing-node', { name: 'Nope' })).rejects.toBeInstanceOf(
      NotFoundException,
    );
    await expect(service.update('admin-a', archived.id, { name: 'Nope' })).rejects.toBeInstanceOf(NotFoundException);
  });
});

function createService(prisma: ReturnType<typeof createPrismaMock>) {
  return new StorageNodesService(prisma as never, new PermissionsService(prisma as never));
}

function createPrismaMock() {
  let nodeSeq = 0;
  let garmentSeq = 0;
  const nodes: any[] = [];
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
    storageNode: {
      findMany: jest.fn(async ({ where, orderBy }: { where?: any; orderBy?: any } = {}) => {
        let result = nodes.filter((node) => matchesWhere(node, where));
        if (orderBy) {
          result = [...result].sort((a, b) => a.sortOrder - b.sortOrder || a.createdAt.getTime() - b.createdAt.getTime());
        }
        return result.map((node) => ({ ...node }));
      }),
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        const node = nodes.find((item) => matchesWhere(item, where));
        return node ? { ...node } : null;
      }),
      findUnique: jest.fn(async ({ where }: { where: any }) => {
        const node = nodes.find((item) => item.id === where.id);
        return node ? { ...node } : null;
      }),
      create: jest.fn(async ({ data }: { data: any }) => {
        const node = {
          id: `storage-${++nodeSeq}`,
          createdAt: new Date(`2026-01-01T00:00:${String(nodeSeq).padStart(2, '0')}Z`),
          updatedAt: new Date(`2026-01-01T00:00:${String(nodeSeq).padStart(2, '0')}Z`),
          deletedAt: null,
          version: 1,
          sortOrder: 0,
          parentId: null,
          ...data,
        };
        nodes.push(node);
        return { ...node };
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const node = nodes.find((item) => item.id === where.id);
        if (!node) {
          throw new Error(`Missing node ${where.id}`);
        }
        applyData(node, data);
        return { ...node };
      }),
      updateMany: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const ids = new Set(where.id.in);
        let count = 0;
        for (const node of nodes) {
          if (ids.has(node.id)) {
            applyData(node, data);
            count += 1;
          }
        }
        return { count };
      }),
    },
    garment: {
      findMany: jest.fn(async ({ where, select }: { where?: any; select?: any } = {}) => {
        const result = garments.filter((garment) => matchesWhere(garment, where));
        if (select?.storageNodeId) {
          return result.map((garment) => ({ storageNodeId: garment.storageNodeId }));
        }
        return result.map((garment) => ({ ...garment }));
      }),
      count: jest.fn(async ({ where }: { where?: any } = {}) => garments.filter((garment) => matchesWhere(garment, where)).length),
    },
    household: {
      update: jest.fn(async () => ({})),
    },
    $transaction: jest.fn(async (callback: (tx: any) => Promise<unknown>) => callback(mock)),
    __seedNode(data: any) {
      const node = {
        id: `storage-${++nodeSeq}`,
        parentId: null,
        sortOrder: 0,
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
        version: 1,
        ...data,
      };
      nodes.push(node);
      return { ...node };
    },
    __seedGarment(data: any) {
      const garment = {
        id: `garment-${++garmentSeq}`,
        familyMemberId: 'family-member-1',
        categoryKey: 'tops',
        seasonKeys: ['spring'],
        fitStatus: 'Fits',
        currentState: 'InCloset',
        createdAt: new Date(),
        updatedAt: new Date(),
        deletedAt: null,
        version: 1,
        ...data,
      };
      garments.push(garment);
      return { ...garment };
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
  return Object.entries(where).every(([key, value]) => {
    if (value && typeof value === 'object' && 'not' in value) {
      return record[key] !== (value as { not: unknown }).not;
    }
    if (value && typeof value === 'object' && 'in' in value) {
      return (value as { in: unknown[] }).in.includes(record[key]);
    }
    return record[key] === value;
  });
}
