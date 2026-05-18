import { Injectable } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class BootstrapService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async getBootstrap(userId: string) {
    const membership = await this.permissions.getActiveMembership(userId);
    const user = await prismaAny(this.prisma).user.findUnique({
      where: { id: userId },
      include: { identities: true },
    });

    if (!membership) {
      return {
        needsHouseholdOnboarding: true,
        currentUser: toUser(user),
        household: null,
        membership: null,
        familyMembers: [],
        permissions: null,
        serverTime: new Date().toISOString(),
        serverVersion: null,
      };
    }

    const household = await prismaAny(this.prisma).household.findFirst({
      where: { id: membership.householdId, deletedAt: null },
    });
    const familyMembers = await prismaAny(this.prisma).familyMember.findMany({
      where: {
        householdId: membership.householdId,
        deletedAt: null,
        archivedAt: null,
      },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });

    return {
      needsHouseholdOnboarding: false,
      currentUser: toUser(user),
      household,
      membership,
      familyMembers,
      permissions: this.permissions.summarize(membership.role),
      serverTime: new Date().toISOString(),
      serverVersion: household?.serverVersion ?? household?.version ?? null,
    };
  }
}

function toUser(user: any) {
  return {
    id: user.id,
    displayName: user.displayName ?? null,
    email: user.identities?.[0]?.email ?? null,
  };
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
