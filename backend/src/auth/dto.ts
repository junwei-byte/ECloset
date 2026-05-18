import { IsNotEmpty, IsOptional, IsString } from 'class-validator';

export class AppleSignInDto {
  @IsString()
  @IsNotEmpty()
  identityToken!: string;

  @IsOptional()
  @IsString()
  authorizationCode?: string;

  @IsOptional()
  @IsString()
  displayName?: string;

  @IsOptional()
  @IsString()
  email?: string;

  @IsOptional()
  @IsString()
  deviceLabel?: string;
}

export class RefreshSessionDto {
  @IsString()
  @IsNotEmpty()
  refreshToken!: string;

  @IsOptional()
  @IsString()
  deviceLabel?: string;
}

export class SignOutDto {
  @IsString()
  @IsNotEmpty()
  refreshToken!: string;
}

export type AuthenticatedUser = {
  id: string;
  displayName: string | null;
  email: string | null;
};

export type AuthSessionResponse = {
  user: AuthenticatedUser;
  accessToken: string;
  accessTokenExpiresAt: string;
  refreshToken: string;
  refreshTokenExpiresAt: string;
  needsHouseholdOnboarding: boolean;
};
