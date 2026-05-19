import { ArrayMinSize, IsArray, IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

export const GARMENT_FIT_STATUSES = ['TooLarge', 'Fits', 'TooSmall', 'Unknown'] as const;
export const GARMENT_LIFECYCLE_STATES = ['InCloset', 'ToWash', 'LentOut', 'DeclutterCandidate'] as const;

export type GarmentFitStatusValue = (typeof GARMENT_FIT_STATUSES)[number];
export type GarmentLifecycleStateValue = (typeof GARMENT_LIFECYCLE_STATES)[number];

export class CreateGarmentDto {
  @IsString()
  @MaxLength(120)
  name!: string;

  @IsString()
  familyMemberId!: string;

  @IsString()
  categoryKey!: string;

  @IsArray()
  @ArrayMinSize(1)
  @IsString({ each: true })
  seasonKeys!: string[];

  @IsString()
  storageNodeId!: string;

  @IsIn(GARMENT_LIFECYCLE_STATES)
  currentState!: GarmentLifecycleStateValue;

  @IsOptional()
  @IsString()
  sizeNote?: string | null;

  @IsOptional()
  @IsIn(GARMENT_FIT_STATUSES)
  fitStatus?: GarmentFitStatusValue;
}

export class UpdateGarmentDto {
  @IsOptional()
  @IsString()
  @MaxLength(120)
  name?: string;

  @IsOptional()
  @IsString()
  familyMemberId?: string;

  @IsOptional()
  @IsString()
  categoryKey?: string;

  @IsOptional()
  @IsArray()
  @ArrayMinSize(1)
  @IsString({ each: true })
  seasonKeys?: string[];

  @IsOptional()
  @IsString()
  storageNodeId?: string;

  @IsOptional()
  @IsIn(GARMENT_LIFECYCLE_STATES)
  currentState?: GarmentLifecycleStateValue;

  @IsOptional()
  @IsString()
  sizeNote?: string | null;

  @IsOptional()
  @IsIn(GARMENT_FIT_STATUSES)
  fitStatus?: GarmentFitStatusValue;
}
