import { IsNotEmpty, IsString, MaxLength } from 'class-validator';

export class CreateHouseholdDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(120)
  name!: string;
}

export class JoinHouseholdDto {
  @IsString()
  @IsNotEmpty()
  @MaxLength(16)
  code!: string;
}

export type PermissionSummary = {
  canManageHousehold: boolean;
  canManageInvites: boolean;
  canManageMembers: boolean;
  canManageStorage: boolean;
  canManageGarments: boolean;
  canManageGarmentState: boolean;
};
