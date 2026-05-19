import { IsInt, IsOptional, IsString, MaxLength } from 'class-validator';

export class CreateStorageNodeDto {
  @IsOptional()
  @IsString()
  parentId?: string | null;

  @IsString()
  @MaxLength(80)
  name!: string;

  @IsOptional()
  @IsInt()
  sortOrder?: number;
}

export class UpdateStorageNodeDto {
  @IsOptional()
  @IsString()
  @MaxLength(80)
  name?: string;

  @IsOptional()
  @IsInt()
  sortOrder?: number;
}

export class MoveStorageNodeDto {
  @IsOptional()
  @IsString()
  parentId?: string | null;

  @IsOptional()
  @IsInt()
  sortOrder?: number;
}
