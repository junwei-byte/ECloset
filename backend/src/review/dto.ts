import { BadRequestException } from '@nestjs/common';
import { IsIn, IsOptional, IsString } from 'class-validator';
import { GARMENT_FIT_STATUSES, type GarmentFitStatusValue } from '../garments/dto';
import {
  SEARCH_CATEGORY_KEYS,
  SEARCH_SEASON_KEYS,
  type SearchCategoryKey,
  type SearchSeasonKey,
} from '../search/dto';

export const REVIEW_PENDING_REASON_KEYS = [
  'declutter_candidate',
  'too_small',
  'to_wash',
  'lent_out',
  'too_large',
  'unknown_fit',
] as const;

export const REVIEW_MODES = ['pending', 'all'] as const;

export type ReviewPendingReasonKey = (typeof REVIEW_PENDING_REASON_KEYS)[number];
export type ReviewMode = (typeof REVIEW_MODES)[number];

export type ReviewPendingReason = {
  key: ReviewPendingReasonKey;
  label: string;
  severity: number;
};

export type ReviewPendingReasonSummary = ReviewPendingReason & {
  count: number;
};

export class ListReviewGarmentsQueryDto {
  @IsOptional()
  @IsIn(REVIEW_MODES)
  mode?: ReviewMode;

  @IsOptional()
  seasonKeys?: string | string[];

  @IsOptional()
  @IsIn(GARMENT_FIT_STATUSES)
  fitStatus?: GarmentFitStatusValue;

  @IsOptional()
  @IsString()
  categoryKey?: SearchCategoryKey;

  @IsOptional()
  @IsString()
  storageNodeId?: string;

  @IsOptional()
  limit?: string | number;

  @IsOptional()
  offset?: string | number;
}

export type NormalizedReviewGarmentsQuery = {
  mode: ReviewMode;
  seasonKeys: SearchSeasonKey[];
  fitStatus: GarmentFitStatusValue | null;
  categoryKey: SearchCategoryKey | null;
  storageNodeId: string | null;
  limit: number;
  offset: number;
};

export function normalizeReviewGarmentsQuery(
  query: ListReviewGarmentsQueryDto,
): NormalizedReviewGarmentsQuery {
  const mode = normalizeMode(query.mode);
  const categoryKey = normalizeOptionalString(query.categoryKey);
  const storageNodeId = normalizeOptionalString(query.storageNodeId);
  const fitStatus = normalizeOptionalString(query.fitStatus);

  if (categoryKey && !SEARCH_CATEGORY_KEYS.includes(categoryKey as SearchCategoryKey)) {
    throw new BadRequestException('Unsupported garment category.');
  }
  if (fitStatus && !GARMENT_FIT_STATUSES.includes(fitStatus as GarmentFitStatusValue)) {
    throw new BadRequestException('Unsupported fit status.');
  }

  return {
    mode,
    seasonKeys: normalizeSeasonKeys(query.seasonKeys),
    fitStatus: (fitStatus as GarmentFitStatusValue | null) ?? null,
    categoryKey: (categoryKey as SearchCategoryKey | null) ?? null,
    storageNodeId,
    limit: normalizePaginationNumber(
      query.limit,
      50,
      1,
      100,
      'Review limit must be between 1 and 100.',
    ),
    offset: normalizePaginationNumber(
      query.offset,
      0,
      0,
      100_000,
      'Review offset must be zero or greater.',
    ),
  };
}

function normalizeMode(value: string | undefined): ReviewMode {
  if (value === undefined || value === null || value === '') {
    return 'pending';
  }
  if (!REVIEW_MODES.includes(value as ReviewMode)) {
    throw new BadRequestException('Unsupported review mode.');
  }
  return value as ReviewMode;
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

function normalizePaginationNumber(
  value: string | number | undefined,
  defaultValue: number,
  min: number,
  max: number,
  errorMessage: string,
): number {
  if (value === undefined || value === null || value === '') {
    return defaultValue;
  }
  const parsed = typeof value === 'number' ? value : Number.parseInt(value, 10);
  if (!Number.isFinite(parsed) || parsed < min || parsed > max) {
    throw new BadRequestException(errorMessage);
  }
  return parsed;
}

function normalizeOptionalString(value: string | undefined): string | null {
  const normalized = value?.trim();
  return normalized ? normalized : null;
}
