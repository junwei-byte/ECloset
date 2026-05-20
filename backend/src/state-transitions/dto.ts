import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { GARMENT_LIFECYCLE_STATES, type GarmentLifecycleStateValue } from '../garments/dto';

export class TransitionGarmentStateDto {
  @IsIn(GARMENT_LIFECYCLE_STATES)
  newState!: GarmentLifecycleStateValue;

  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string | null;
}

export class ListGarmentStateHistoryQueryDto {
  @IsOptional()
  limit?: string | number;

  @IsOptional()
  offset?: string | number;
}

export type GarmentStateHistoryResponseItem = {
  id: string;
  householdId: string;
  garmentId: string;
  previousState: GarmentLifecycleStateValue | null;
  newState: GarmentLifecycleStateValue;
  actorUserId: string | null;
  actorDisplayName: string;
  note: string | null;
  changedAt: Date;
};
