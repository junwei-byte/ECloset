import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { GARMENT_FIT_STATUSES, GARMENT_LIFECYCLE_STATES, type GarmentFitStatusValue, type GarmentLifecycleStateValue } from '../garments/dto';

export const SEARCH_CATEGORY_KEYS = ['tops', 'bottoms', 'outerwear'] as const;
export const SEARCH_SEASON_KEYS = ['spring', 'summer', 'autumn', 'winter'] as const;

export type SearchCategoryKey = (typeof SEARCH_CATEGORY_KEYS)[number];
export type SearchSeasonKey = (typeof SEARCH_SEASON_KEYS)[number];

export class SearchGarmentsQueryDto {
  @IsOptional()
  @IsString()
  @MaxLength(120)
  q?: string;

  @IsOptional()
  @IsString()
  ownerId?: string;

  @IsOptional()
  @IsString()
  @IsIn(SEARCH_CATEGORY_KEYS)
  categoryKey?: SearchCategoryKey;

  @IsOptional()
  seasonKeys?: string | string[];

  @IsOptional()
  @IsIn(GARMENT_LIFECYCLE_STATES)
  state?: GarmentLifecycleStateValue;

  @IsOptional()
  @IsIn(GARMENT_FIT_STATUSES)
  fitStatus?: GarmentFitStatusValue;

  @IsOptional()
  @IsString()
  storageNodeId?: string;

  @IsOptional()
  limit?: string | number;
}

export type NormalizedSearchGarmentsQuery = {
  q: string | null;
  ownerId: string | null;
  categoryKey: SearchCategoryKey | null;
  seasonKeys: SearchSeasonKey[];
  state: GarmentLifecycleStateValue | null;
  fitStatus: GarmentFitStatusValue | null;
  storageNodeId: string | null;
  limit: number;
};
