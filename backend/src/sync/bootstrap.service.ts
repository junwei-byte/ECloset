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
        storageNodes: [],
        recentGarments: [],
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
    const storageNodeRecords = await prismaAny(this.prisma).storageNode.findMany({
      where: { householdId: membership.householdId, deletedAt: null },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
    const activeGarments = await prismaAny(this.prisma).garment.findMany({
      where: { householdId: membership.householdId, deletedAt: null },
      select: { storageNodeId: true },
    });
    const recentGarments = await prismaAny(this.prisma).garment.findMany({
      where: { householdId: membership.householdId, deletedAt: null },
      include: {
        familyMember: true,
        storageNode: true,
        images: {
          where: { deletedAt: null, lifecycleState: 'Active' },
          orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
        },
      },
      orderBy: [{ createdAt: 'desc' }],
      take: 50,
    });

    return {
      needsHouseholdOnboarding: false,
      currentUser: toUser(user),
      household,
      membership,
      familyMembers,
      storageNodes: storageNodeRecords.map((node: any) =>
        toStorageNodeResponse(node, countGarmentsForNode(node, storageNodeRecords, activeGarments)),
      ),
      recentGarments: recentGarments.map(toGarmentResponse),
      permissions: this.permissions.summarize(membership.role),
      serverTime: new Date().toISOString(),
      serverVersion: household?.serverVersion ?? household?.version ?? null,
    };
  }
}

function toUser(user: any) {
  if (!user) {
    return null;
  }
  return {
    id: user.id,
    displayName: user.displayName ?? null,
    email: user.identities?.[0]?.email ?? null,
  };
}

function toStorageNodeResponse(
  node: any,
  counts: { directGarmentCount: number; subtreeGarmentCount: number },
) {
  return {
    id: node.id,
    householdId: node.householdId,
    parentId: node.parentId,
    name: node.name,
    fullPath: node.fullPath,
    pathDepth: node.pathDepth,
    sortOrder: node.sortOrder,
    counts,
    directGarmentCount: counts.directGarmentCount,
    subtreeGarmentCount: counts.subtreeGarmentCount,
    createdAt: node.createdAt,
    updatedAt: node.updatedAt,
    version: node.version,
  };
}

function countGarmentsForNode(
  node: any,
  nodes: any[],
  garments: Array<{ storageNodeId: string }>,
) {
  const subtreeIds = new Set(
    nodes
      .filter((candidate) => candidate.id === node.id || candidate.fullPath.startsWith(`${node.fullPath} / `))
      .map((candidate) => candidate.id),
  );
  const directGarmentCount = garments.filter((garment) => garment.storageNodeId === node.id).length;
  const subtreeGarmentCount = garments.filter((garment) => subtreeIds.has(garment.storageNodeId)).length;
  return { directGarmentCount, subtreeGarmentCount };
}

function toGarmentResponse(garment: any) {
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

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
