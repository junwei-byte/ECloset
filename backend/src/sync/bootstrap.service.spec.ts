import { PermissionsService } from '../households/permissions.service';
import { BootstrapService } from './bootstrap.service';

describe('BootstrapService', () => {
  it('returns onboarding signal for authenticated user without household', async () => {
    const prisma = createPrismaMock(null);
    const service = new BootstrapService(prisma as never, new PermissionsService(prisma as never));

    const result = await service.getBootstrap('user-1');

    expect(result.needsHouseholdOnboarding).toBe(true);
    expect(result.household).toBeNull();
    expect(result.storageNodes).toEqual([]);
    expect(result.recentGarments).toEqual([]);
    expect(result.serverVersion).toBeNull();
  });

  it('returns tenant-scoped household snapshot and permission summary', async () => {
    const prisma = createPrismaMock('Admin');
    const service = new BootstrapService(prisma as never, new PermissionsService(prisma as never));

    const result = await service.getBootstrap('user-1');

    expect(result.needsHouseholdOnboarding).toBe(false);
    expect(result.household.id).toBe('household-1');
    expect(result.familyMembers).toHaveLength(1);
    expect(result.storageNodes).toEqual([
      expect.objectContaining({
        id: 'storage-1',
        householdId: 'household-1',
        directGarmentCount: 1,
        subtreeGarmentCount: 1,
      }),
    ]);
    expect(result.recentGarments).toEqual([
      expect.objectContaining({
        id: 'garment-1',
        householdId: 'household-1',
        ownerDisplayName: 'Child',
        storageFullPath: 'Wardrobe',
        images: [expect.objectContaining({ id: 'image-1', householdId: 'household-1' })],
      }),
    ]);
    expect(result.permissions?.canManageMembers).toBe(true);
    expect(result.serverVersion).toBe(3);
  });

  it('excludes storage nodes and recent garments from other households', async () => {
    const prisma = createPrismaMock('Admin');
    const service = new BootstrapService(prisma as never, new PermissionsService(prisma as never));

    const result = await service.getBootstrap('user-1');

    expect(result.storageNodes.map((node: any) => node.householdId)).toEqual(['household-1']);
    expect(result.recentGarments.map((garment: any) => garment.householdId)).toEqual(['household-1']);
  });
});

function createPrismaMock(role: 'Admin' | 'Member' | null) {
  return {
    user: {
      findUnique: jest.fn(async () => ({
        id: 'user-1',
        displayName: 'User',
        identities: [{ email: 'user@example.test' }],
      })),
    },
    householdMembership: {
      findFirst: jest.fn(async () =>
        role
          ? {
              id: 'membership-1',
              householdId: 'household-1',
              userId: 'user-1',
              role,
              deletedAt: null,
            }
          : null,
      ),
    },
    household: {
      findFirst: jest.fn(async () => ({
        id: 'household-1',
        name: 'Home',
        serverVersion: 3,
        version: 1,
      })),
    },
    familyMember: {
      findMany: jest.fn(async () => [
        {
          id: 'member-1',
          householdId: 'household-1',
          displayName: 'Child',
          birthMonthKnown: false,
        },
      ]),
    },
    storageNode: {
      findMany: jest.fn(async ({ where }: { where: any }) =>
        [
          activeStorageNode('storage-1', 'household-1', 'Wardrobe'),
          activeStorageNode('storage-2', 'household-2', 'Other Wardrobe'),
        ].filter((node) => node.householdId === where.householdId && node.deletedAt === where.deletedAt),
      ),
    },
    garment: {
      findMany: jest.fn(async ({ where, select }: { where: any; select?: any }) => {
        const garments = [
          activeGarment('garment-1', 'household-1', 'storage-1'),
          activeGarment('garment-2', 'household-2', 'storage-2'),
        ].filter((garment) => garment.householdId === where.householdId && garment.deletedAt === where.deletedAt);
        if (select?.storageNodeId) {
          return garments.map((garment) => ({ storageNodeId: garment.storageNodeId }));
        }
        return garments;
      }),
    },
  };
}

function activeStorageNode(id: string, householdId: string, fullPath: string) {
  return {
    id,
    householdId,
    parentId: null,
    name: fullPath,
    fullPath,
    pathDepth: 0,
    sortOrder: 0,
    createdAt: new Date('2026-01-01T00:00:00Z'),
    updatedAt: new Date('2026-01-01T00:00:00Z'),
    deletedAt: null,
    version: 1,
  };
}

function activeGarment(id: string, householdId: string, storageNodeId: string) {
  return {
    id,
    householdId,
    familyMemberId: householdId === 'household-1' ? 'member-1' : 'member-2',
    storageNodeId,
    name: householdId === 'household-1' ? 'T-shirt' : 'Other T-shirt',
    categoryKey: 'tops',
    seasonKeys: ['spring'],
    sizeNote: null,
    fitStatus: 'Fits',
    currentState: 'InCloset',
    familyMember: { displayName: householdId === 'household-1' ? 'Child' : 'Other Child' },
    storageNode: { fullPath: householdId === 'household-1' ? 'Wardrobe' : 'Other Wardrobe' },
    images:
      householdId === 'household-1'
        ? [
            {
              id: 'image-1',
              householdId,
              garmentId: id,
              objectKey: 'object-1',
              thumbnailSmallKey: 'small-1',
              thumbnailMediumKey: 'medium-1',
              contentType: 'image/jpeg',
              width: 1,
              height: 1,
              sortOrder: 0,
              isPrimary: true,
              lifecycleState: 'Active',
              createdAt: new Date('2026-01-01T00:00:00Z'),
              updatedAt: new Date('2026-01-01T00:00:00Z'),
              version: 1,
            },
          ]
        : [],
    createdAt: new Date('2026-01-01T00:00:00Z'),
    updatedAt: new Date('2026-01-01T00:00:00Z'),
    deletedAt: null,
    version: 1,
  };
}
