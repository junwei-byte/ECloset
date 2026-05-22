import { ConflictException, ForbiddenException } from '@nestjs/common';
import { HouseholdsService } from './households.service';
import { PermissionsService } from './permissions.service';

describe('HouseholdsService', () => {
  it('creates household with Admin membership and rejects second active household', async () => {
    const prisma = createPrismaMock();
    const permissions = new PermissionsService(prisma as never);
    const service = new HouseholdsService(prisma as never, permissions);

    const result = await service.createHousehold('user-1', { name: 'Home' });

    expect(result.membership.role).toBe('Admin');
    expect(result.needsHouseholdOnboarding).toBe(false);
    expect(result.storageNodes).toEqual([]);
    expect(result.recentGarments).toEqual([]);
    await expect(service.createHousehold('user-1', { name: 'Second' })).rejects.toBeInstanceOf(ConflictException);
  });

  it('joins household with Member membership and empty inventory bootstrap arrays', async () => {
    const prisma = createPrismaMock();
    const permissions = new PermissionsService(prisma as never);
    const service = new HouseholdsService(prisma as never, permissions);

    await service.createHousehold('admin-1', { name: 'Home' });
    const invite = await service.createInvitation('admin-1');
    const result = await service.joinHousehold('user-2', { code: invite.code });

    expect(result.membership.role).toBe('Member');
    expect(result.needsHouseholdOnboarding).toBe(false);
    expect(result.storageNodes).toEqual([]);
    expect(result.recentGarments).toEqual([]);
  });

  it('requires Admin for invite creation and protects last Admin removal', async () => {
    const prisma = createPrismaMock();
    const permissions = new PermissionsService(prisma as never);
    const service = new HouseholdsService(prisma as never, permissions);

    await service.createHousehold('admin-1', { name: 'Home' });
    const invite = await service.createInvitation('admin-1');

    expect(invite.code).toHaveLength(8);
    await expect(service.createInvitation('member-1')).rejects.toThrow();
    await expect(service.removeUser('admin-1', 'admin-1')).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('expires invite codes and prevents accepted invite reuse', async () => {
    const prisma = createPrismaMock();
    const permissions = new PermissionsService(prisma as never);
    const service = new HouseholdsService(prisma as never, permissions);

    await service.createHousehold('admin-1', { name: 'Home' });
    const expiredInvite = await service.createInvitation('admin-1');
    expiredInvite.expiresAt = new Date(Date.now() - 1_000);

    await expect(service.joinHousehold('user-2', { code: expiredInvite.code })).rejects.toBeInstanceOf(ConflictException);
    expect(expiredInvite.status).toBe('Expired');

    const validInvite = await service.createInvitation('admin-1');
    await expect(service.joinHousehold('user-2', { code: validInvite.code })).resolves.toMatchObject({
      membership: { role: 'Member' },
    });
    await expect(service.joinHousehold('user-3', { code: validInvite.code })).rejects.toThrow('Invite code not found.');
    expect(validInvite.status).toBe('Accepted');
    expect(validInvite.acceptedByUserId).toBe('user-2');
  });
});

function createPrismaMock() {
  const households: any[] = [];
  const memberships: any[] = [];
  const invites: any[] = [];

  const client: any = {
    $transaction: async (callback: (tx: typeof client) => unknown) => callback(client),
    household: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const household = {
          id: `household-${households.length + 1}`,
          serverVersion: 1,
          version: 1,
          deletedAt: null,
          ...data,
        };
        households.push(household);
        return household;
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const household = households.find((item) => item.id === where.id);
        if (data.serverVersion?.increment) household.serverVersion += data.serverVersion.increment;
        return household;
      }),
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        return households.find((item) => item.id === where.id && item.deletedAt === where.deletedAt) ?? null;
      }),
    },
    householdMembership: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const membership = {
          id: `membership-${memberships.length + 1}`,
          deletedAt: null,
          ...data,
        };
        memberships.push(membership);
        return membership;
      }),
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        return memberships.find((item) => {
          return Object.entries(where).every(([key, value]) => item[key] === value);
        }) ?? null;
      }),
      count: jest.fn(async ({ where }: { where: any }) => {
        return memberships.filter((item) => Object.entries(where).every(([key, value]) => item[key] === value)).length;
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const membership = memberships.find((item) => item.id === where.id);
        Object.assign(membership, data);
        return membership;
      }),
    },
    householdInvitation: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const invite = { id: `invite-${invites.length + 1}`, ...data };
        invites.push(invite);
        return invite;
      }),
      findUnique: jest.fn(async ({ where }: { where: any }) => invites.find((item) => item.code === where.code) ?? null),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const invite = invites.find((item) => item.id === where.id);
        Object.assign(invite, data);
        return invite;
      }),
    },
  };

  memberships.push({
    id: 'member-membership',
    householdId: 'household-member',
    userId: 'member-1',
    role: 'Member',
    deletedAt: null,
  });

  return client;
}
