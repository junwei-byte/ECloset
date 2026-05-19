import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { PermissionsService } from './permissions.service';

describe('PermissionsService', () => {
  it('returns 403 for existing cross-household resource', async () => {
    const service = new PermissionsService(createPrismaMock() as never);

    await expect(
      service.assertResourceAccess('user-a', {
        householdId: 'household-b',
        deletedAt: null,
      }),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('returns 404 for missing or archived resource', async () => {
    const service = new PermissionsService(createPrismaMock() as never);

    await expect(service.assertResourceAccess('user-a', null)).rejects.toBeInstanceOf(NotFoundException);
    await expect(
      service.assertResourceAccess('user-a', {
        householdId: 'household-a',
        deletedAt: new Date(),
      }),
    ).rejects.toBeInstanceOf(NotFoundException);
  });

  it('summarizes Admin and Member permissions', () => {
    const service = new PermissionsService(createPrismaMock() as never);

    expect(service.summarize('Admin').canManageMembers).toBe(true);
    expect(service.summarize('Member').canManageMembers).toBe(false);
    expect(service.summarize('Member').canManageGarmentState).toBe(true);
  });
});

function createPrismaMock() {
  return {
    householdMembership: {
      findFirst: jest.fn(async () => ({
        id: 'membership-a',
        householdId: 'household-a',
        userId: 'user-a',
        role: 'Member',
        deletedAt: null,
      })),
    },
  };
}
