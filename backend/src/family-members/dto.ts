import { IsArray, IsBoolean, IsInt, IsOptional, IsString, Max, Min } from 'class-validator';

export class SaveFamilyMemberDto {
  @IsString()
  displayName!: string;

  @IsBoolean()
  birthMonthKnown!: boolean;

  @IsOptional()
  @IsInt()
  birthYear?: number;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(12)
  birthMonth?: number;

  @IsOptional()
  @IsString()
  avatarColor?: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  tagKeys?: string[];
}
