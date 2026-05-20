import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { GARMENT_LIFECYCLE_STATES, type GarmentLifecycleStateValue } from '../garments/dto';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import type { ListGarmentStateHistoryQueryDto, TransitionGarmentStateDto } from './dto';

const RECENT_HISTORY_LIMIT = 5;
const MAX_HISTORY_LIMIT = 100;

type GarmentRecord = {
  id: string;
  householdId: string;
  familyMemberId: string;
  storageNodeId: string;
  name: string;
  categoryKey: string;
  seasonKeys: string[];
  sizeNote: string | null;
  fitStatus: string;
  currentState: GarmentLifecycleStateValue;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date | null;
  version: number;
  familyMember?: { displayName: string };
  storageNode?: { fullPath: string };
  images?: unknown[];
};

type HistoryRecord = {
  id: string;
  householdId: string;
  garmentId: string;
  previousState: GarmentLifecycleStateValue | null;
  newState: GarmentLifecycleStateValue;
  actorUserId: string | null;
  note: string | null;
  changedAt: Date;
  actor?: {
    displayName: string | null;
    identities?: Array<{ email: string | null }>;
  } | null;
};

@Injectable()
export class StateTransitionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async transitionGarmentState(userId: string, garmentId: string, dto: TransitionGarmentStateDto) {
    const current = await this.getAccessibleGarment(userId, garmentId);
    const newState = normalizeState(dto.newState);
    if (newState === current.currentState) {
      throw new BadRequestException('Garment is already in this state.');
    }
    const note = normalizeNote(dto.note);

    const garment = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      await tx.garment.update({
        where: { id: current.id },
        data: {
          currentState: newState,
          version: { increment: 1 },
        },
      });
      await tx.garmentStateHistory.create({
        data: {
          householdId: current.householdId,
          garmentId: current.id,
          previousState: current.currentState,
          newState,
          actorUserId: userId,
          note,
        },
      });
      await this.incrementServerVersion(current.householdId, tx);
      return tx.garment.findUnique({ where: { id: current.id }, include: garmentInclude() });
    });

    const history = await this.historyPage(current.householdId, current.id, RECENT_HISTORY_LIMIT, 0);
    return {
      garment: toGarmentResponse(garment),
      recentHistory: history.items,
      total: history.total,
      hasMore: history.hasMore,
    };
  }

  async listGarmentStateHistory(userId: string, garmentId: string, query: ListGarmentStateHistoryQueryDto) {
    const garment = await this.getAccessibleGarment(userId, garmentId);
    const limit = normalizeLimit(query.limit);
    const offset = normalizeOffset(query.offset);
    const history = await this.historyPage(garment.householdId, garment.id, limit, offset);
    return {
      garmentId: garment.id,
      history: history.items,
      total: history.total,
      hasMore: history.hasMore,
    };
  }

  private async getAccessibleGarment(userId: string, garmentId: string): Promise<GarmentRecord> {
    const garment = await prismaAny(this.prisma).garment.findUnique({
      where: { id: garmentId },
      include: garmentInclude(),
    });
    return this.permissions.assertResourceAccess(userId, garment);
  }

  private async historyPage(householdId: string, garmentId: string, limit: number, offset: number) {
    const [records, total] = await Promise.all([
      prismaAny(this.prisma).garmentStateHistory.findMany({
        where: { householdId, garmentId, deletedAt: null },
        include: historyInclude(),
        orderBy: [{ changedAt: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
        take: limit,
        skip: offset,
      }),
      prismaAny(this.prisma).garmentStateHistory.count({
        where: { householdId, garmentId, deletedAt: null },
      }),
    ]);

    return {
      items: records.map(toHistoryResponse),
      total,
      hasMore: offset + records.length < total,
    };
  }

  private async incrementServerVersion(householdId: string, client: any = this.prisma): Promise<void> {
    await prismaAny(client).household.update({
      where: { id: householdId },
      data: { serverVersion: { increment: 1 } },
    });
  }
}

function normalizeState(value: GarmentLifecycleStateValue): GarmentLifecycleStateValue {
  if (!GARMENT_LIFECYCLE_STATES.includes(value)) {
    throw new BadRequestException('Unsupported garment lifecycle state.');
  }
  return value;
}

function normalizeNote(value: string | null | undefined): string | null {
  const normalized = value?.trim();
  return normalized ? normalized : null;
}

function normalizeLimit(value: string | number | undefined): number {
  if (value === undefined || value === null || value === '') {
    return 50;
  }
  const parsed = typeof value === 'number' ? value : Number.parseInt(value, 10);
  if (!Number.isFinite(parsed) || parsed < 1 || parsed > MAX_HISTORY_LIMIT) {
    throw new BadRequestException('History limit must be between 1 and 100.');
  }
  return parsed;
}

function normalizeOffset(value: string | number | undefined): number {
  if (value === undefined || value === null || value === '') {
    return 0;
  }
  const parsed = typeof value === 'number' ? value : Number.parseInt(value, 10);
  if (!Number.isFinite(parsed) || parsed < 0) {
    throw new BadRequestException('History offset must be zero or greater.');
  }
  return parsed;
}

function garmentInclude() {
  return {
    familyMember: true,
    storageNode: true,
    images: {
      where: { deletedAt: null },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    },
  };
}

function historyInclude() {
  return {
    actor: {
      include: {
        identities: {
          where: { deletedAt: null },
          orderBy: [{ createdAt: 'asc' }],
        },
      },
    },
  };
}

function toGarmentResponse(garment: GarmentRecord | null) {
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

function toHistoryResponse(record: HistoryRecord) {
  return {
    id: record.id,
    householdId: record.householdId,
    garmentId: record.garmentId,
    previousState: record.previousState,
    newState: record.newState,
    actorUserId: record.actorUserId,
    actorDisplayName: actorDisplayName(record),
    note: record.note,
    changedAt: record.changedAt,
  };
}

function actorDisplayName(record: HistoryRecord): string {
  const displayName = record.actor?.displayName?.trim();
  if (displayName) {
    return displayName;
  }
  const email = record.actor?.identities?.find((identity) => identity.email?.trim())?.email?.trim();
  return email || 'Unknown user';
}

function prismaAny(prisma: PrismaService | any): any {
  return prisma as any;
}
