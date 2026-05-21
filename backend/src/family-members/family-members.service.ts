import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import type { SaveFamilyMemberDto } from './dto';

@Injectable()
export class FamilyMembersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async list(userId: string) {
    const membership = await this.permissions.requireMembership(userId);
    return prismaAny(this.prisma).familyMember.findMany({
      where: {
        householdId: membership.householdId,
        deletedAt: null,
        archivedAt: null,
      },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
  }

  async create(userId: string, dto: SaveFamilyMemberDto) {
    const membership = await this.permissions.requireAdmin(userId);
    const data = normalizeMemberInput(dto);
    const member = await prismaAny(this.prisma).familyMember.create({
      data: {
        householdId: membership.householdId,
        ...data,
      },
    });
    await this.incrementServerVersion(membership.householdId);
    return member;
  }

  async update(userId: string, familyMemberId: string, dto: SaveFamilyMemberDto) {
    const membership = await this.permissions.requireAdmin(userId);
    await this.ensureMemberInHousehold(familyMemberId, membership.householdId);
    const member = await prismaAny(this.prisma).familyMember.update({
      where: { id: familyMemberId },
      data: normalizeMemberInput(dto),
    });
    await this.incrementServerVersion(membership.householdId);
    return member;
  }

  async archive(userId: string, familyMemberId: string) {
    const membership = await this.permissions.requireAdmin(userId);
    await this.ensureMemberInHousehold(familyMemberId, membership.householdId);
    const activeGarmentCount = await prismaAny(this.prisma).garment.count({
      where: {
        householdId: membership.householdId,
        familyMemberId,
        deletedAt: null,
      },
    });
    if (activeGarmentCount > 0) {
      throw new ConflictException('Archive or transfer active garments before archiving this family member.');
    }
    const member = await prismaAny(this.prisma).familyMember.update({
      where: { id: familyMemberId },
      data: { archivedAt: new Date(), deletedAt: new Date() },
    });
    await this.incrementServerVersion(membership.householdId);
    return member;
  }

  async assertMutable(userId: string): Promise<void> {
    const membership = await this.permissions.requireMembership(userId);
    if (membership.role !== 'Admin') {
      throw new ForbiddenException('Only an Admin can edit family member profiles.');
    }
  }

  private async ensureMemberInHousehold(familyMemberId: string, householdId: string) {
    const member = await prismaAny(this.prisma).familyMember.findUnique({
      where: { id: familyMemberId },
    });
    if (!member || member.deletedAt) {
      throw new NotFoundException('Family member not found.');
    }
    if (member.householdId !== householdId) {
      throw new ForbiddenException('Family member belongs to another household.');
    }
    if (member.archivedAt) {
      throw new NotFoundException('Family member not found.');
    }
    return member;
  }

  private async incrementServerVersion(householdId: string): Promise<void> {
    await prismaAny(this.prisma).household.update({
      where: { id: householdId },
      data: { serverVersion: { increment: 1 } },
    });
  }
}

function normalizeMemberInput(dto: SaveFamilyMemberDto) {
  const displayName = dto.displayName.trim();
  if (!displayName) {
    throw new BadRequestException('Display name is required.');
  }
  if (dto.birthMonthKnown && (!dto.birthYear || !dto.birthMonth)) {
    throw new BadRequestException('Known birth month requires year and month.');
  }

  return {
    displayName,
    birthYear: dto.birthMonthKnown ? dto.birthYear : null,
    birthMonth: dto.birthMonthKnown ? dto.birthMonth : null,
    birthMonthKnown: dto.birthMonthKnown,
    avatarColor: dto.avatarColor ?? null,
    tagKeys: dto.tagKeys ?? [],
  };
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
