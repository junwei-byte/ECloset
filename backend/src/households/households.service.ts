import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { randomBytes } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';
import type { CreateHouseholdDto, JoinHouseholdDto } from './dto';
import { PermissionsService } from './permissions.service';

@Injectable()
export class HouseholdsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async createHousehold(userId: string, dto: CreateHouseholdDto) {
    await this.assertNoActiveHousehold(userId);

    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      const household = await tx.household.create({
        data: { name: dto.name.trim() },
      });
      const membership = await tx.householdMembership.create({
        data: {
          householdId: household.id,
          userId,
          role: 'Admin',
        },
      });

      return {
        needsHouseholdOnboarding: false,
        household,
        membership,
        familyMembers: [],
        storageNodes: [],
        recentGarments: [],
        permissions: this.permissions.summarize('Admin'),
        serverTime: new Date().toISOString(),
        serverVersion: household.serverVersion ?? household.version,
      };
    });
  }

  async getCurrentHousehold(userId: string) {
    const membership = await this.permissions.requireMembership(userId);
    return prismaAny(this.prisma).household.findFirst({
      where: { id: membership.householdId, deletedAt: null },
    });
  }

  async createInvitation(userId: string) {
    const membership = await this.permissions.requireAdmin(userId);
    const code = shortCode();
    const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000);

    return prismaAny(this.prisma).householdInvitation.create({
      data: {
        householdId: membership.householdId,
        token: `invite-${code}-${randomBytes(8).toString('hex')}`,
        code,
        inviterUserId: userId,
        expiresAt,
        status: 'Pending',
      },
    });
  }

  async joinHousehold(userId: string, dto: JoinHouseholdDto) {
    await this.assertNoActiveHousehold(userId);
    const code = normalizeCode(dto.code);

    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      const invite = await tx.householdInvitation.findUnique({
        where: { code },
        include: { household: true },
      });

      if (!invite || invite.status !== 'Pending') {
        throw new NotFoundException('Invite code not found.');
      }
      if (invite.expiresAt <= new Date()) {
        await tx.householdInvitation.update({
          where: { id: invite.id },
          data: { status: 'Expired' },
        });
        throw new ConflictException('Invite code has expired.');
      }

      const membership = await tx.householdMembership.create({
        data: {
          householdId: invite.householdId,
          userId,
          role: 'Member',
        },
      });
      await tx.householdInvitation.update({
        where: { id: invite.id },
        data: {
          status: 'Accepted',
          acceptedByUserId: userId,
          acceptedAt: new Date(),
        },
      });
      const household = await tx.household.update({
        where: { id: invite.householdId },
        data: { serverVersion: { increment: 1 } },
      });

      return {
        needsHouseholdOnboarding: false,
        household,
        membership,
        familyMembers: [],
        storageNodes: [],
        recentGarments: [],
        permissions: this.permissions.summarize('Member'),
        serverTime: new Date().toISOString(),
        serverVersion: household.serverVersion ?? household.version,
      };
    });
  }

  async removeUser(adminUserId: string, targetUserId: string): Promise<void> {
    const admin = await this.permissions.requireAdmin(adminUserId);
    const target = await prismaAny(this.prisma).householdMembership.findFirst({
      where: {
        householdId: admin.householdId,
        userId: targetUserId,
        deletedAt: null,
      },
    });
    if (!target) {
      throw new NotFoundException('Membership not found.');
    }
    if (target.role === 'Admin') {
      const adminCount = await prismaAny(this.prisma).householdMembership.count({
        where: {
          householdId: admin.householdId,
          role: 'Admin',
          deletedAt: null,
        },
      });
      if (adminCount <= 1) {
        throw new ForbiddenException('Cannot remove the last Admin.');
      }
    }
    await prismaAny(this.prisma).householdMembership.update({
      where: { id: target.id },
      data: { deletedAt: new Date() },
    });
  }

  private async assertNoActiveHousehold(userId: string): Promise<void> {
    const existing = await this.permissions.getActiveMembership(userId);
    if (existing) {
      throw new ConflictException('This account already belongs to a household.');
    }
  }
}

function shortCode(): string {
  return randomBytes(4).toString('hex').toUpperCase();
}

function normalizeCode(code: string): string {
  return code.replace(/\s+/g, '').toUpperCase();
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
