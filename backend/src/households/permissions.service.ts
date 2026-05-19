import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import type { PermissionSummary } from './dto';

export type ActiveMembership = {
  id: string;
  householdId: string;
  userId: string;
  role: 'Admin' | 'Member';
};

@Injectable()
export class PermissionsService {
  constructor(private readonly prisma: PrismaService) {}

  async getActiveMembership(userId: string): Promise<ActiveMembership | null> {
    return prismaAny(this.prisma).householdMembership.findFirst({
      where: { userId, deletedAt: null },
    });
  }

  async requireMembership(userId: string): Promise<ActiveMembership> {
    const membership = await this.getActiveMembership(userId);
    if (!membership) {
      throw new NotFoundException('Household membership not found.');
    }
    return membership;
  }

  async requireAdmin(userId: string): Promise<ActiveMembership> {
    const membership = await this.requireMembership(userId);
    if (membership.role !== 'Admin') {
      throw new ForbiddenException('Admin role is required.');
    }
    return membership;
  }

  summarize(role: 'Admin' | 'Member'): PermissionSummary {
    const isAdmin = role === 'Admin';
    return {
      canManageHousehold: isAdmin,
      canManageInvites: isAdmin,
      canManageMembers: isAdmin,
      canManageStorage: true,
      canManageGarments: true,
      canManageGarmentState: true,
    };
  }

  async assertResourceAccess<T extends { householdId: string; deletedAt?: Date | null }>(
    userId: string,
    resource: T | null,
  ): Promise<T> {
    const membership = await this.requireMembership(userId);
    if (!resource || resource.deletedAt) {
      throw new NotFoundException('Resource not found.');
    }
    if (resource.householdId !== membership.householdId) {
      throw new ForbiddenException('Resource belongs to another household.');
    }
    return resource;
  }
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
