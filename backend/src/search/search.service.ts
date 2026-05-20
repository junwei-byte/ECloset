import { BadRequestException, Injectable } from '@nestjs/common';
import { GARMENT_FIT_STATUSES, GARMENT_LIFECYCLE_STATES, type GarmentFitStatusValue, type GarmentLifecycleStateValue } from '../garments/dto';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import {
  SEARCH_CATEGORY_KEYS,
  SEARCH_SEASON_KEYS,
  type NormalizedSearchGarmentsQuery,
  type SearchCategoryKey,
  type SearchGarmentsQueryDto,
  type SearchSeasonKey,
} from './dto';

type SearchGarmentRecord = {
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

type SearchDictionary = {
  categories: Record<SearchCategoryKey, string>;
  seasons: Record<SearchSeasonKey, string>;
  states: Record<GarmentLifecycleStateValue, string>;
  fits: Record<GarmentFitStatusValue, string>;
};

const SEARCH_LABELS: SearchDictionary = {
  categories: {
    tops: 'Tops',
    bottoms: 'Bottoms',
    outerwear: 'Outerwear',
  },
  seasons: {
    spring: 'Spring',
    summer: 'Summer',
    autumn: 'Autumn',
    winter: 'Winter',
  },
  states: {
    InCloset: 'In closet',
    ToWash: 'To wash',
    LentOut: 'Lent out',
    DeclutterCandidate: 'Declutter candidate',
  },
  fits: {
    TooLarge: 'Too large',
    Fits: 'Fits',
    TooSmall: 'Too small',
    Unknown: 'Unknown',
  },
};

@Injectable()
export class SearchService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
  ) {}

  async searchGarments(userId: string, query: SearchGarmentsQueryDto) {
    const membership = await this.permissions.requireMembership(userId);
    const filters = normalizeQuery(query);

    const garments: SearchGarmentRecord[] = await prismaAny(this.prisma).garment.findMany({
      where: {
        householdId: membership.householdId,
        deletedAt: null,
        ...(filters.ownerId ? { familyMemberId: filters.ownerId } : {}),
        ...(filters.categoryKey ? { categoryKey: filters.categoryKey } : {}),
        ...(filters.state ? { currentState: filters.state } : {}),
        ...(filters.fitStatus ? { fitStatus: filters.fitStatus } : {}),
        ...(filters.storageNodeId ? { storageNodeId: filters.storageNodeId } : {}),
        ...(filters.seasonKeys.length ? { seasonKeys: { hasSome: filters.seasonKeys } } : {}),
      },
      include: {
        familyMember: true,
        storageNode: true,
        images: {
          where: { deletedAt: null },
          orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
        },
      },
      take: filters.limit,
    });

    const matched = garments
      .filter((garment) => matchesKeyword(garment, filters.q))
      .sort(compareByPhysicalPath);

    return {
      garments: matched.map(toSearchGarment),
      total: matched.length,
    };
  }
}

function normalizeQuery(query: SearchGarmentsQueryDto): NormalizedSearchGarmentsQuery {
  const q = normalizeOptionalString(query.q);
  const ownerId = normalizeOptionalString(query.ownerId);
  const categoryKey = normalizeOptionalString(query.categoryKey);
  const state = normalizeOptionalString(query.state);
  const fitStatus = normalizeOptionalString(query.fitStatus);
  const storageNodeId = normalizeOptionalString(query.storageNodeId);
  const seasonKeys = normalizeSeasonKeys(query.seasonKeys);
  const limit = normalizeLimit(query.limit);

  if (categoryKey && !SEARCH_CATEGORY_KEYS.includes(categoryKey as SearchCategoryKey)) {
    throw new BadRequestException('Unsupported garment category.');
  }
  if (state && !GARMENT_LIFECYCLE_STATES.includes(state as GarmentLifecycleStateValue)) {
    throw new BadRequestException('Unsupported garment lifecycle state.');
  }
  if (fitStatus && !GARMENT_FIT_STATUSES.includes(fitStatus as GarmentFitStatusValue)) {
    throw new BadRequestException('Unsupported fit status.');
  }

  return {
    q,
    ownerId,
    categoryKey: (categoryKey as SearchCategoryKey | null) ?? null,
    seasonKeys,
    state: (state as GarmentLifecycleStateValue | null) ?? null,
    fitStatus: (fitStatus as GarmentFitStatusValue | null) ?? null,
    storageNodeId,
    limit,
  };
}

function normalizeSeasonKeys(value: string | string[] | undefined): SearchSeasonKey[] {
  if (value === undefined) {
    return [];
  }
  const rawValues = Array.isArray(value) ? value : value.split(',');
  const keys = rawValues.map((item) => item.trim()).filter(Boolean);
  const unsupported = keys.find((key) => !SEARCH_SEASON_KEYS.includes(key as SearchSeasonKey));
  if (unsupported) {
    throw new BadRequestException('Unsupported garment season.');
  }
  return [...new Set(keys)] as SearchSeasonKey[];
}

function normalizeLimit(value: string | number | undefined): number {
  if (value === undefined || value === null || value === '') {
    return 50;
  }
  const parsed = typeof value === 'number' ? value : Number.parseInt(value, 10);
  if (!Number.isFinite(parsed) || parsed < 1 || parsed > 100) {
    throw new BadRequestException('Search limit must be between 1 and 100.');
  }
  return parsed;
}

function normalizeOptionalString(value: string | undefined): string | null {
  const normalized = value?.trim();
  return normalized ? normalized : null;
}

function matchesKeyword(garment: SearchGarmentRecord, q: string | null): boolean {
  if (!q) {
    return true;
  }
  const needle = normalizeToken(q);
  const tokens = [
    garment.name,
    garment.sizeNote ?? '',
    garment.categoryKey,
    SEARCH_LABELS.categories[garment.categoryKey as SearchCategoryKey] ?? '',
    ...garment.seasonKeys.flatMap((key) => [key, SEARCH_LABELS.seasons[key as SearchSeasonKey] ?? '']),
    garment.currentState,
    SEARCH_LABELS.states[garment.currentState],
    garment.fitStatus,
    SEARCH_LABELS.fits[garment.fitStatus],
  ];
  return tokens.some((token) => normalizeToken(token).includes(needle));
}

function normalizeToken(value: string): string {
  return value.toLocaleLowerCase();
}

function compareByPhysicalPath(lhs: SearchGarmentRecord, rhs: SearchGarmentRecord): number {
  const lhsPath = lhs.storageNode?.fullPath ?? '';
  const rhsPath = rhs.storageNode?.fullPath ?? '';
  return (
    lhsPath.localeCompare(rhsPath) ||
    lhs.name.localeCompare(rhs.name) ||
    lhs.createdAt.getTime() - rhs.createdAt.getTime() ||
    lhs.id.localeCompare(rhs.id)
  );
}

function toSearchGarment(garment: SearchGarmentRecord) {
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
