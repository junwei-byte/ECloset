import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { AppleIdentityVerifier } from './apple-identity-verifier';
import type { AppleSignInDto, AuthSessionResponse, AuthenticatedUser } from './dto';
import { SessionService } from './session.service';

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly appleIdentityVerifier: AppleIdentityVerifier,
    private readonly sessionService: SessionService,
  ) {}

  async signInWithApple(dto: AppleSignInDto): Promise<AuthSessionResponse> {
    const identity = await this.appleIdentityVerifier.verify(dto.identityToken);
    const user = await this.upsertAppleUser({
      providerSubject: identity.providerSubject,
      email: identity.email ?? dto.email ?? null,
      displayName: dto.displayName ?? null,
    });
    const session = await this.sessionService.issueSession(user.id, dto.deviceLabel);
    const needsHouseholdOnboarding = await this.needsHouseholdOnboarding(user.id);

    return {
      user,
      accessToken: session.accessToken,
      accessTokenExpiresAt: session.accessTokenExpiresAt.toISOString(),
      refreshToken: session.refreshToken,
      refreshTokenExpiresAt: session.refreshTokenExpiresAt.toISOString(),
      needsHouseholdOnboarding,
    };
  }

  async refresh(refreshToken: string, deviceLabel?: string): Promise<AuthSessionResponse> {
    const rotated = await this.sessionService.rotateRefreshToken(refreshToken, deviceLabel);
    const user = await this.getUser(rotated.userId);

    return {
      user,
      accessToken: rotated.accessToken,
      accessTokenExpiresAt: rotated.accessTokenExpiresAt.toISOString(),
      refreshToken: rotated.refreshToken,
      refreshTokenExpiresAt: rotated.refreshTokenExpiresAt.toISOString(),
      needsHouseholdOnboarding: await this.needsHouseholdOnboarding(user.id),
    };
  }

  async signOut(refreshToken: string): Promise<void> {
    await this.sessionService.revokeRefreshToken(refreshToken);
  }

  async getSession(userId: string): Promise<{ user: AuthenticatedUser; needsHouseholdOnboarding: boolean }> {
    const user = await this.getUser(userId);
    return {
      user,
      needsHouseholdOnboarding: await this.needsHouseholdOnboarding(userId),
    };
  }

  private async upsertAppleUser(input: {
    providerSubject: string;
    email: string | null;
    displayName: string | null;
  }): Promise<AuthenticatedUser> {
    const existingIdentity = await prismaAny(this.prisma).userIdentity.findUnique({
      where: {
        provider_providerSubject: {
          provider: 'Apple',
          providerSubject: input.providerSubject,
        },
      },
      include: { user: true },
    });

    if (existingIdentity?.user) {
      return toAuthenticatedUser(existingIdentity.user, existingIdentity.email ?? input.email);
    }

    const user = await prismaAny(this.prisma).user.create({
      data: {
        displayName: input.displayName,
        identities: {
          create: {
            provider: 'Apple',
            providerSubject: input.providerSubject,
            email: input.email,
          },
        },
      },
      include: { identities: true },
    });

    return toAuthenticatedUser(user, input.email);
  }

  private async getUser(userId: string): Promise<AuthenticatedUser> {
    const user = await prismaAny(this.prisma).user.findUnique({
      where: { id: userId },
      include: { identities: true },
    });
    return toAuthenticatedUser(user, user?.identities?.[0]?.email ?? null);
  }

  private async needsHouseholdOnboarding(userId: string): Promise<boolean> {
    const membership = await prismaAny(this.prisma).householdMembership.findFirst({
      where: {
        userId,
        deletedAt: null,
      },
    });
    return !membership;
  }
}

function toAuthenticatedUser(user: any, email: string | null): AuthenticatedUser {
  return {
    id: user.id,
    displayName: user.displayName ?? null,
    email,
  };
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
