import { Injectable, NotFoundException } from '@nestjs/common';
import type { GarmentFitStatusValue, GarmentLifecycleStateValue } from '../garments/dto';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  type ListReviewGarmentsQueryDto,
  type ReviewPendingReason,
  type ReviewPendingReasonKey,
  type ReviewPendingReasonSummary,
  normalizeReviewGarmentsQuery,
} from './dto';

type FamilyMemberRecord = {
  id: string;
  householdId: string;
  displayName: string;
  sortOrder?: number | null;
  createdAt?: Date;
  deletedAt?: Date | null;
  archivedAt?: Date | null;
};

type ReviewGarmentRecord = {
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

const PENDING_REASON_DEFINITIONS: Record<ReviewPendingReasonKey, ReviewPendingReason> = {
  declutter_candidate: { key: 'declutter_candidate', label: '断舍离', severity: 1 },
  too_small: { key: 'too_small', label: '偏小', severity: 2 },
  to_wash: { key: 'to_wash', label: '待洗', severity: 3 },
  lent_out: { key: 'lent_out', label: '外借', severity: 4 },
  too_large: { key: 'too_large', label: '偏大', severity: 5 },
  unknown_fit: { key: 'unknown_fit', label: '未知合身', severity: 6 },
};

@Injectable()
export class ReviewService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async listMembers(userId: string) {
    const membership = await this.permissions.requireMembership(userId);
    const members: FamilyMemberRecord[] = await prismaAny(this.prisma).familyMember.findMany({
      where: {
        householdId: membership.householdId,
        deletedAt: null,
        archivedAt: null,
      },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }, { id: 'asc' }],
    });
    const garments: ReviewGarmentRecord[] = await prismaAny(this.prisma).garment.findMany({
      where: {
        householdId: membership.householdId,
        deletedAt: null,
      },
      include: reviewGarmentInclude(),
    });

    return {
      members: members.map((member) => {
        const memberGarments = garments.filter((garment) => garment.familyMemberId === member.id);
        const pendingGarments = memberGarments.filter(
          (garment) => pendingReasonsFor(garment).length > 0,
        );
        return {
          id: member.id,
          displayName: member.displayName,
          totalGarmentCount: memberGarments.length,
          pendingGarmentCount: pendingGarments.length,
          topPendingReasons: summarizePendingReasons(pendingGarments),
        };
      }),
    };
  }

  async listMemberGarments(
    userId: string,
    familyMemberId: string,
    query: ListReviewGarmentsQueryDto,
  ) {
    const membership = await this.permissions.requireMembership(userId);
    const member = await prismaAny(this.prisma).familyMember.findFirst({
      where: {
        id: familyMemberId,
        deletedAt: null,
        archivedAt: null,
      },
    });
    await this.assertActiveMemberAccess(userId, member);

    const filters = normalizeReviewGarmentsQuery(query);
    const garments: ReviewGarmentRecord[] = await prismaAny(this.prisma).garment.findMany({
      where: {
        householdId: membership.householdId,
        familyMemberId,
        deletedAt: null,
        ...(filters.categoryKey ? { categoryKey: filters.categoryKey } : {}),
        ...(filters.fitStatus ? { fitStatus: filters.fitStatus } : {}),
        ...(filters.storageNodeId ? { storageNodeId: filters.storageNodeId } : {}),
        ...(filters.seasonKeys.length ? { seasonKeys: { hasSome: filters.seasonKeys } } : {}),
      },
      include: reviewGarmentInclude(),
    });

    const sorted = garments
      .map((garment) => ({ garment, pendingReasons: pendingReasonsFor(garment) }))
      .filter((entry) => filters.mode === 'all' || entry.pendingReasons.length > 0)
      .sort(compareReviewGarments);
    const items = sorted.slice(filters.offset, filters.offset + filters.limit);

    return {
      items: items.map(({ garment, pendingReasons }) => toReviewGarment(garment, pendingReasons)),
      total: sorted.length,
      limit: filters.limit,
      offset: filters.offset,
      hasMore: filters.offset + filters.limit < sorted.length,
    };
  }

  private async assertActiveMemberAccess(
    userId: string,
    member: FamilyMemberRecord | null,
  ): Promise<FamilyMemberRecord> {
    const accessible = await this.permissions.assertResourceAccess(userId, member);
    if (accessible.archivedAt) {
      throw new NotFoundException('Family member not found.');
    }
    return accessible;
  }
}

function pendingReasonsFor(garment: ReviewGarmentRecord): ReviewPendingReason[] {
  const reasons: ReviewPendingReason[] = [];
  if (garment.currentState === 'DeclutterCandidate') {
    reasons.push(PENDING_REASON_DEFINITIONS.declutter_candidate);
  }
  if (garment.fitStatus === 'TooSmall') {
    reasons.push(PENDING_REASON_DEFINITIONS.too_small);
  }
  if (garment.currentState === 'ToWash') {
    reasons.push(PENDING_REASON_DEFINITIONS.to_wash);
  }
  if (garment.currentState === 'LentOut') {
    reasons.push(PENDING_REASON_DEFINITIONS.lent_out);
  }
  if (garment.fitStatus === 'TooLarge') {
    reasons.push(PENDING_REASON_DEFINITIONS.too_large);
  }
  if (garment.fitStatus === 'Unknown') {
    reasons.push(PENDING_REASON_DEFINITIONS.unknown_fit);
  }
  return reasons.sort((lhs, rhs) => lhs.severity - rhs.severity);
}

function summarizePendingReasons(garments: ReviewGarmentRecord[]): ReviewPendingReasonSummary[] {
  const counts = new Map<ReviewPendingReasonKey, number>();
  for (const garment of garments) {
    for (const reason of pendingReasonsFor(garment)) {
      counts.set(reason.key, (counts.get(reason.key) ?? 0) + 1);
    }
  }
  return [...counts.entries()]
    .map(([key, count]) => ({ ...PENDING_REASON_DEFINITIONS[key], count }))
    .sort(
      (lhs, rhs) =>
        rhs.count - lhs.count || lhs.severity - rhs.severity || lhs.key.localeCompare(rhs.key),
    )
    .slice(0, 3);
}

function compareReviewGarments(
  lhs: { garment: ReviewGarmentRecord; pendingReasons: ReviewPendingReason[] },
  rhs: { garment: ReviewGarmentRecord; pendingReasons: ReviewPendingReason[] },
): number {
  const lhsSeverity = maxPendingSeverity(lhs.pendingReasons);
  const rhsSeverity = maxPendingSeverity(rhs.pendingReasons);
  return (
    lhsSeverity - rhsSeverity ||
    (lhs.garment.storageNode?.fullPath ?? '').localeCompare(
      rhs.garment.storageNode?.fullPath ?? '',
    ) ||
    lhs.garment.categoryKey.localeCompare(rhs.garment.categoryKey) ||
    lhs.garment.name.localeCompare(rhs.garment.name) ||
    lhs.garment.createdAt.getTime() - rhs.garment.createdAt.getTime() ||
    lhs.garment.id.localeCompare(rhs.garment.id)
  );
}

function maxPendingSeverity(reasons: ReviewPendingReason[]): number {
  return reasons.length
    ? Math.min(...reasons.map((reason) => reason.severity))
    : Number.MAX_SAFE_INTEGER;
}

function toReviewGarment(garment: ReviewGarmentRecord, pendingReasons: ReviewPendingReason[]) {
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
    pendingReasons,
  };
}

function reviewGarmentInclude() {
  return {
    familyMember: true,
    storageNode: true,
    images: {
      where: { deletedAt: null },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    },
  };
}

function prismaAny(prisma: PrismaService | any): any {
  return prisma as any;
}
