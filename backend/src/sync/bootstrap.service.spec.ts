import { PermissionsService } from '../households/permissions.service';
import { BootstrapService } from './bootstrap.service';

describe('BootstrapService', () => {
  it('returns onboarding signal for authenticated user without household', async () => {
    const prisma = createPrismaMock(null);
    const service = new BootstrapService(prisma as never, new PermissionsService(prisma as never));

    const result = await service.getBootstrap('user-1');

    expect(result.needsHouseholdOnboarding).toBe(true);
    expect(result.household).toBeNull();
    expect(result.serverVersion).toBeNull();
  });

  it('returns tenant-scoped household snapshot and permission summary', async () => {
    const prisma = createPrismaMock('Admin');
    const service = new BootstrapService(prisma as never, new PermissionsService(prisma as never));

    const result = await service.getBootstrap('user-1');

    expect(result.needsHouseholdOnboarding).toBe(false);
    expect(result.household.id).toBe('household-1');
    expect(result.familyMembers).toHaveLength(1);
    expect(result.permissions?.canManageMembers).toBe(true);
    expect(result.serverVersion).toBe(3);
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
  };
}
