import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  GARMENT_FIT_STATUSES,
  GARMENT_LIFECYCLE_STATES,
  type CreateGarmentDto,
  type GarmentFitStatusValue,
  type GarmentLifecycleStateValue,
  type UpdateGarmentDto,
} from './dto';

const CATEGORY_KEYS = new Set(['tops', 'bottoms', 'outerwear']);
const SEASON_KEYS = new Set(['spring', 'summer', 'autumn', 'winter']);

type GarmentRecord = {
  id: string;
  householdId: string;
  familyMemberId: string;
  storageNodeId: string;
  name: string;
  categoryKey: string;
  seasonKeys: string[];
  sizeNote: string | null;
  fitStatus: GarmentFitStatusValue;
  currentState: GarmentLifecycleStateValue;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date | null;
  version: number;
  familyMember?: { displayName: string };
  storageNode?: { fullPath: string };
  images?: unknown[];
};

@Injectable()
export class GarmentsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async listRecent(userId: string) {
    const membership = await this.permissions.requireMembership(userId);
    const garments = await prismaAny(this.prisma).garment.findMany({
      where: { householdId: membership.householdId, deletedAt: null },
      include: garmentInclude(),
      orderBy: [{ createdAt: 'desc' }],
      take: 50,
    });
    return { garments: garments.map(toGarmentDetail) };
  }

  async get(userId: string, garmentId: string) {
    const garment = await this.getAccessibleGarment(userId, garmentId);
    return toGarmentDetail(garment);
  }

  async create(userId: string, dto: CreateGarmentDto) {
    const membership = await this.permissions.requireMembership(userId);
    const input = normalizeCreateInput(dto);
    await this.assertActiveFamilyMember(userId, input.familyMemberId);
    await this.assertActiveStorageNode(userId, input.storageNodeId);

    const garment = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      const created = await tx.garment.create({
        data: {
          householdId: membership.householdId,
          familyMemberId: input.familyMemberId,
          storageNodeId: input.storageNodeId,
          name: input.name,
          categoryKey: input.categoryKey,
          seasonKeys: input.seasonKeys,
          sizeNote: input.sizeNote,
          fitStatus: input.fitStatus,
          currentState: input.currentState,
        },
      });
      await tx.garmentStateHistory.create({
        data: {
          householdId: membership.householdId,
          garmentId: created.id,
          previousState: null,
          newState: input.currentState,
          actorUserId: userId,
        },
      });
      await this.incrementServerVersion(membership.householdId, tx);
      return tx.garment.findUnique({ where: { id: created.id }, include: garmentInclude() });
    });

    return toGarmentDetail(garment);
  }

  async update(userId: string, garmentId: string, dto: UpdateGarmentDto) {
    const existing = await this.getAccessibleGarment(userId, garmentId);
    const input = normalizeUpdateInput(existing, dto);
    await this.assertActiveFamilyMember(userId, input.familyMemberId);
    await this.assertActiveStorageNode(userId, input.storageNodeId);
    const stateChanged = input.currentState !== existing.currentState;

    const garment = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      await tx.garment.update({
        where: { id: existing.id },
        data: {
          familyMemberId: input.familyMemberId,
          storageNodeId: input.storageNodeId,
          name: input.name,
          categoryKey: input.categoryKey,
          seasonKeys: input.seasonKeys,
          sizeNote: input.sizeNote,
          fitStatus: input.fitStatus,
          currentState: input.currentState,
          version: { increment: 1 },
        },
      });
      if (stateChanged) {
        await tx.garmentStateHistory.create({
          data: {
            householdId: existing.householdId,
            garmentId: existing.id,
            previousState: existing.currentState,
            newState: input.currentState,
            actorUserId: userId,
          },
        });
      }
      await this.incrementServerVersion(existing.householdId, tx);
      return tx.garment.findUnique({ where: { id: existing.id }, include: garmentInclude() });
    });

    return toGarmentDetail(garment);
  }

  async archive(userId: string, garmentId: string) {
    const existing = await this.getAccessibleGarment(userId, garmentId);
    const archived = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      await tx.garment.update({
        where: { id: existing.id },
        data: { deletedAt: new Date(), version: { increment: 1 } },
      });
      await this.incrementServerVersion(existing.householdId, tx);
      return tx.garment.findUnique({ where: { id: existing.id }, include: garmentInclude({ includeDeleted: true }) });
    });
    return toGarmentDetail(archived);
  }

  private async getAccessibleGarment(userId: string, garmentId: string): Promise<GarmentRecord> {
    const garment = await prismaAny(this.prisma).garment.findUnique({
      where: { id: garmentId },
      include: garmentInclude({ includeDeleted: true }),
    });
    return this.permissions.assertResourceAccess(userId, garment);
  }

  private async assertActiveFamilyMember(userId: string, familyMemberId: string) {
    const member = await prismaAny(this.prisma).familyMember.findUnique({ where: { id: familyMemberId } });
    const accessible = await this.permissions.assertResourceAccess(userId, member);
    if (accessible.archivedAt) {
      throw new NotFoundException('Family member not found.');
    }
    return accessible;
  }

  private async assertActiveStorageNode(userId: string, storageNodeId: string) {
    const storageNode = await prismaAny(this.prisma).storageNode.findUnique({ where: { id: storageNodeId } });
    return this.permissions.assertResourceAccess(userId, storageNode);
  }

  private async incrementServerVersion(householdId: string, client: any = this.prisma): Promise<void> {
    await prismaAny(client).household.update({
      where: { id: householdId },
      data: { serverVersion: { increment: 1 } },
    });
  }
}

function normalizeCreateInput(dto: CreateGarmentDto): Required<CreateGarmentDto> {
  return normalizeInput({
    name: dto.name,
    familyMemberId: dto.familyMemberId,
    storageNodeId: dto.storageNodeId,
    categoryKey: dto.categoryKey,
    seasonKeys: dto.seasonKeys,
    sizeNote: dto.sizeNote ?? null,
    fitStatus: dto.fitStatus ?? 'Unknown',
    currentState: dto.currentState,
  });
}

function normalizeUpdateInput(existing: GarmentRecord, dto: UpdateGarmentDto): Required<CreateGarmentDto> {
  return normalizeInput({
    name: dto.name ?? existing.name,
    familyMemberId: dto.familyMemberId ?? existing.familyMemberId,
    storageNodeId: dto.storageNodeId ?? existing.storageNodeId,
    categoryKey: dto.categoryKey ?? existing.categoryKey,
    seasonKeys: dto.seasonKeys ?? existing.seasonKeys,
    sizeNote: dto.sizeNote === undefined ? existing.sizeNote : dto.sizeNote,
    fitStatus: dto.fitStatus ?? existing.fitStatus,
    currentState: dto.currentState ?? existing.currentState,
  });
}

function normalizeInput(input: Required<CreateGarmentDto>): Required<CreateGarmentDto> {
  const name = input.name.trim();
  if (!name) {
    throw new BadRequestException('Garment name is required.');
  }
  if (!input.seasonKeys.length) {
    throw new BadRequestException('At least one season is required.');
  }
  if (!CATEGORY_KEYS.has(input.categoryKey)) {
    throw new BadRequestException('Unsupported garment category.');
  }
  if (input.seasonKeys.some((key) => !SEASON_KEYS.has(key))) {
    throw new BadRequestException('Unsupported garment season.');
  }
  if (!GARMENT_FIT_STATUSES.includes(input.fitStatus)) {
    throw new BadRequestException('Unsupported fit status.');
  }
  if (!GARMENT_LIFECYCLE_STATES.includes(input.currentState)) {
    throw new BadRequestException('Unsupported garment lifecycle state.');
  }
  return {
    ...input,
    name,
    sizeNote: input.sizeNote?.trim() || null,
  };
}

function garmentInclude(options: { includeDeleted?: boolean } = {}) {
  return {
    familyMember: true,
    storageNode: true,
    images: {
      where: options.includeDeleted ? undefined : { deletedAt: null },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    },
  };
}

function toGarmentDetail(garment: GarmentRecord | null) {
  if (!garment) {
    throw new NotFoundException('Garment not found.');
  }
  return {
    id: garment.id,
    householdId: garment.householdId,
    familyMemberId: garment.familyMemberId,
    storageNodeId: garment.storageNodeId,
    name: garment.name,
    categoryKey: garment.categoryKey,
    seasonKeys: garment.seasonKeys,
    sizeNote: garment.sizeNote,
    fitStatus: garment.fitStatus,
    currentState: garment.currentState,
    ownerDisplayName: garment.familyMember?.displayName ?? '',
    storageFullPath: garment.storageNode?.fullPath ?? '',
    images: garment.images ?? [],
    createdAt: garment.createdAt,
    updatedAt: garment.updatedAt,
    version: garment.version,
  };
}

function prismaAny(prisma: PrismaService | any): any {
  return prisma as any;
}
