import { ConflictException, ForbiddenException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { FamilyMembersService } from './family-members.service';

describe('FamilyMembersService', () => {
  it('allows Admin to create known and unknown birth month profiles', async () => {
    const prisma = createPrismaMock('Admin');
    const service = new FamilyMembersService(prisma as never, new PermissionsService(prisma as never));

    const known = await service.create('user-1', {
      displayName: 'Child',
      birthMonthKnown: true,
      birthYear: 2020,
      birthMonth: 5,
    });
    const unknown = await service.create('user-1', {
      displayName: 'Adult',
      birthMonthKnown: false,
    });

    expect(known.birthMonthKnown).toBe(true);
    expect(unknown.birthMonth).toBeNull();
    expect(prisma.household.update).toHaveBeenCalledTimes(2);
  });

  it('forbids Member mutations while allowing list', async () => {
    const prisma = createPrismaMock('Member');
    const service = new FamilyMembersService(prisma as never, new PermissionsService(prisma as never));

    await expect(service.list('user-1')).resolves.toEqual([]);
    await expect(service.create('user-1', { displayName: 'Child', birthMonthKnown: false })).rejects.toBeInstanceOf(
      ForbiddenException,
    );
  });

  it('blocks archive when active garments reference the member', async () => {
    const prisma = createPrismaMock('Admin');
    prisma.garment.count.mockResolvedValueOnce(1);
    const service = new FamilyMembersService(prisma as never, new PermissionsService(prisma as never));
    const member = await service.create('user-1', {
      displayName: 'Child',
      birthMonthKnown: false,
    });

    await expect(service.archive('user-1', member.id)).rejects.toBeInstanceOf(ConflictException);
  });
});

function createPrismaMock(role: 'Admin' | 'Member') {
  const members: any[] = [];

  return {
    householdMembership: {
      findFirst: jest.fn(async () => ({
        id: 'membership-1',
        householdId: 'household-1',
        userId: 'user-1',
        role,
        deletedAt: null,
      })),
    },
    familyMember: {
      findMany: jest.fn(async () => members.filter((member) => !member.deletedAt && !member.archivedAt)),
      create: jest.fn(async ({ data }: { data: any }) => {
        const member = { id: `member-${members.length + 1}`, ...data };
        members.push(member);
        return member;
      }),
      findFirst: jest.fn(async ({ where }: { where: any }) => {
        return members.find((member) => member.id === where.id && member.householdId === where.householdId) ?? null;
      }),
      findUnique: jest.fn(async ({ where }: { where: any }) => {
        return members.find((member) => member.id === where.id) ?? null;
      }),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        const member = members.find((item) => item.id === where.id);
        Object.assign(member, data);
        return member;
      }),
    },
    household: {
      update: jest.fn(async () => ({})),
    },
    garment: {
      count: jest.fn(async () => 0),
    },
  };
}
