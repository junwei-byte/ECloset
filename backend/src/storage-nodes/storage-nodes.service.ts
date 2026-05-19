import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import type { CreateStorageNodeDto, MoveStorageNodeDto, UpdateStorageNodeDto } from './dto';

const PATH_SEPARATOR = ' / ';

type StorageNodeRecord = {
  id: string;
  householdId: string;
  parentId: string | null;
  name: string;
  fullPath: string;
  pathDepth: number;
  sortOrder: number;
  createdAt: Date;
  updatedAt: Date;
  deletedAt?: Date | null;
  version: number;
};

@Injectable()
export class StorageNodesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async list(userId: string) {
    const membership = await this.permissions.requireMembership(userId);
    const nodes = await prismaAny(this.prisma).storageNode.findMany({
      where: { householdId: membership.householdId, deletedAt: null },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
    return this.withCounts(membership.householdId, nodes);
  }

  async create(userId: string, dto: CreateStorageNodeDto) {
    const membership = await this.permissions.requireMembership(userId);
    const name = normalizeStorageNodeName(dto.name);
    const parent = await this.getOptionalParent(userId, dto.parentId ?? null);
    await this.assertUniqueSiblingName(membership.householdId, parent?.id ?? null, name);

    const node = await prismaAny(this.prisma).storageNode.create({
      data: {
        householdId: membership.householdId,
        parentId: parent?.id ?? null,
        name,
        fullPath: buildFullPath(parent, name),
        pathDepth: parent ? parent.pathDepth + 1 : 0,
        sortOrder: dto.sortOrder ?? 0,
      },
    });
    await this.incrementServerVersion(membership.householdId);
    return this.toResponse(node, { directGarmentCount: 0, subtreeGarmentCount: 0 });
  }

  async update(userId: string, storageNodeId: string, dto: UpdateStorageNodeDto) {
    const node = await this.getAccessibleNode(userId, storageNodeId);
    const name = dto.name === undefined ? node.name : normalizeStorageNodeName(dto.name);
    if (name !== node.name) {
      await this.assertUniqueSiblingName(node.householdId, node.parentId, name, node.id);
    }

    const updated = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      const saved = await tx.storageNode.update({
        where: { id: node.id },
        data: {
          name,
          sortOrder: dto.sortOrder ?? node.sortOrder,
          version: { increment: 1 },
        },
      });
      const refreshed = await this.refreshSubtreePaths(tx, saved.id);
      await this.incrementServerVersion(node.householdId, tx);
      return refreshed;
    });

    return this.withCountsForNode(updated);
  }

  async move(userId: string, storageNodeId: string, dto: MoveStorageNodeDto) {
    const node = await this.getAccessibleNode(userId, storageNodeId);
    const parent = await this.getOptionalParent(userId, dto.parentId ?? null);
    if (parent && parent.householdId !== node.householdId) {
      throw new NotFoundException('Storage parent not found.');
    }
    this.assertMoveDoesNotCreateCycle(node, parent);
    await this.assertUniqueSiblingName(node.householdId, parent?.id ?? null, node.name, node.id);

    const moved = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      await tx.storageNode.update({
        where: { id: node.id },
        data: {
          parentId: parent?.id ?? null,
          sortOrder: dto.sortOrder ?? node.sortOrder,
          version: { increment: 1 },
        },
      });
      const refreshed = await this.refreshSubtreePaths(tx, node.id);
      await this.incrementServerVersion(node.householdId, tx);
      return refreshed;
    });

    return this.withCountsForNode(moved);
  }

  async archive(userId: string, storageNodeId: string) {
    const node = await this.getAccessibleNode(userId, storageNodeId);
    const blockingGarments = await this.countActiveGarmentsInSubtree(node);
    if (blockingGarments > 0) {
      throw new ConflictException('Move or archive active garments before deleting this storage location.');
    }

    const archived = await prismaAny(this.prisma).$transaction(async (tx: any) => {
      const subtree = await this.subtreeNodes(tx, node);
      const archivedAt = new Date();
      await tx.storageNode.updateMany({
        where: { id: { in: subtree.map((item) => item.id) } },
        data: { deletedAt: archivedAt, version: { increment: 1 } },
      });
      await this.incrementServerVersion(node.householdId, tx);
      return { ...node, deletedAt: archivedAt, version: node.version + 1 };
    });

    return this.toResponse(archived, { directGarmentCount: 0, subtreeGarmentCount: 0 });
  }

  async listDirectGarments(userId: string, storageNodeId: string) {
    const node = await this.getAccessibleNode(userId, storageNodeId);
    const garments = await prismaAny(this.prisma).garment.findMany({
      where: {
        householdId: node.householdId,
        storageNodeId: node.id,
        deletedAt: null,
      },
      include: {
        familyMember: true,
        storageNode: true,
      },
      orderBy: [{ createdAt: 'desc' }],
    });
    return { storageNodeId: node.id, garments: garments.map(toDirectGarmentResponse) };
  }

  private async getAccessibleNode(userId: string, storageNodeId: string): Promise<StorageNodeRecord> {
    const node = await prismaAny(this.prisma).storageNode.findUnique({ where: { id: storageNodeId } });
    return this.permissions.assertResourceAccess(userId, node);
  }

  private async getOptionalParent(userId: string, parentId: string | null): Promise<StorageNodeRecord | null> {
    if (!parentId) {
      return null;
    }
    return this.getAccessibleNode(userId, parentId);
  }

  private async assertUniqueSiblingName(
    householdId: string,
    parentId: string | null,
    name: string,
    exceptId?: string,
  ): Promise<void> {
    const duplicate = await prismaAny(this.prisma).storageNode.findFirst({
      where: {
        householdId,
        parentId,
        name,
        deletedAt: null,
        ...(exceptId ? { id: { not: exceptId } } : {}),
      },
    });
    if (duplicate) {
      throw new ConflictException('A storage location with this name already exists under the same parent.');
    }
  }

  private assertMoveDoesNotCreateCycle(node: StorageNodeRecord, parent: StorageNodeRecord | null): void {
    if (!parent) {
      return;
    }
    if (parent.id === node.id || parent.fullPath === node.fullPath || parent.fullPath.startsWith(`${node.fullPath}${PATH_SEPARATOR}`)) {
      throw new BadRequestException('Cannot move a storage location under itself or its child locations.');
    }
  }

  private async refreshSubtreePaths(tx: any, rootId: string): Promise<StorageNodeRecord> {
    const allNodes: StorageNodeRecord[] = await tx.storageNode.findMany({
      where: { deletedAt: null },
      orderBy: [{ pathDepth: 'asc' }, { createdAt: 'asc' }],
    });
    const byId = new Map(allNodes.map((node) => [node.id, node]));
    const root = byId.get(rootId);
    if (!root) {
      throw new NotFoundException('Storage location not found.');
    }

    const descendants = allNodes.filter((candidate) => isDescendantOf(candidate, root.id, byId));
    const ordered = [root, ...descendants].sort((a, b) => a.pathDepth - b.pathDepth);
    let refreshedRoot = root;

    for (const node of ordered) {
      const parent = node.parentId ? byId.get(node.parentId) ?? null : null;
      const fullPath = buildFullPath(parent, node.name);
      const pathDepth = parent ? parent.pathDepth + 1 : 0;
      if (node.fullPath !== fullPath || node.pathDepth !== pathDepth) {
        const updated = await tx.storageNode.update({
          where: { id: node.id },
          data: { fullPath, pathDepth, version: { increment: 1 } },
        });
        byId.set(node.id, updated);
        if (node.id === root.id) {
          refreshedRoot = updated;
        }
      }
    }

    return refreshedRoot;
  }

  private async countActiveGarmentsInSubtree(node: StorageNodeRecord): Promise<number> {
    const subtree = await this.subtreeNodes(this.prisma, node);
    return prismaAny(this.prisma).garment.count({
      where: {
        householdId: node.householdId,
        storageNodeId: { in: subtree.map((item) => item.id) },
        deletedAt: null,
      },
    });
  }

  private async subtreeNodes(client: any, node: StorageNodeRecord): Promise<StorageNodeRecord[]> {
    const nodes: StorageNodeRecord[] = await prismaAny(client).storageNode.findMany({
      where: {
        householdId: node.householdId,
        deletedAt: null,
      },
    });
    return nodes.filter((candidate) => candidate.id === node.id || candidate.fullPath.startsWith(`${node.fullPath}${PATH_SEPARATOR}`));
  }

  private async withCounts(householdId: string, nodes: StorageNodeRecord[]) {
    const garments = await prismaAny(this.prisma).garment.findMany({
      where: { householdId, deletedAt: null },
      select: { storageNodeId: true },
    });
    return nodes.map((node) => this.toResponse(node, countsForNode(node, nodes, garments)));
  }

  private async withCountsForNode(node: StorageNodeRecord) {
    const nodes = await prismaAny(this.prisma).storageNode.findMany({
      where: { householdId: node.householdId, deletedAt: null },
    });
    const responses = await this.withCounts(node.householdId, nodes);
    return responses.find((response) => response.id === node.id) ?? this.toResponse(node, { directGarmentCount: 0, subtreeGarmentCount: 0 });
  }

  private toResponse(
    node: StorageNodeRecord,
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

  private async incrementServerVersion(householdId: string, client: any = this.prisma): Promise<void> {
    await prismaAny(client).household.update({
      where: { id: householdId },
      data: { serverVersion: { increment: 1 } },
    });
  }
}

function normalizeStorageNodeName(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) {
    throw new BadRequestException('Storage location name is required.');
  }
  return trimmed;
}

function buildFullPath(parent: StorageNodeRecord | null, name: string): string {
  return parent ? `${parent.fullPath}${PATH_SEPARATOR}${name}` : name;
}

function isDescendantOf(
  node: StorageNodeRecord,
  ancestorId: string,
  byId: Map<string, StorageNodeRecord>,
): boolean {
  let currentParentId = node.parentId;
  while (currentParentId) {
    if (currentParentId === ancestorId) {
      return true;
    }
    currentParentId = byId.get(currentParentId)?.parentId ?? null;
  }
  return false;
}

function countsForNode(
  node: StorageNodeRecord,
  nodes: StorageNodeRecord[],
  garments: Array<{ storageNodeId: string }>,
) {
  const subtreeIds = new Set(
    nodes
      .filter((candidate) => candidate.id === node.id || candidate.fullPath.startsWith(`${node.fullPath}${PATH_SEPARATOR}`))
      .map((candidate) => candidate.id),
  );
  const directGarmentCount = garments.filter((garment) => garment.storageNodeId === node.id).length;
  const subtreeGarmentCount = garments.filter((garment) => subtreeIds.has(garment.storageNodeId)).length;
  return { directGarmentCount, subtreeGarmentCount };
}

function toDirectGarmentResponse(garment: any) {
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
    createdAt: garment.createdAt,
    updatedAt: garment.updatedAt,
    version: garment.version,
  };
}

function prismaAny(prisma: PrismaService | any): any {
  return prisma as any;
}
