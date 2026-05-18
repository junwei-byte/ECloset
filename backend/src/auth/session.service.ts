import { Injectable, UnauthorizedException } from '@nestjs/common';
import { createHmac, randomBytes, randomUUID, timingSafeEqual } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service';
import type { AuthenticatedUser } from './dto';

export type IssuedSession = {
  accessToken: string;
  accessTokenExpiresAt: Date;
  refreshToken: string;
  refreshTokenExpiresAt: Date;
};

type RefreshRecord = {
  id: string;
  userId: string;
  familyId: string;
  tokenHash: string;
  expiresAt: Date;
  rotatedAt: Date | null;
  revokedAt: Date | null;
};

@Injectable()
export class SessionService {
  static readonly accessTokenTtlMs = 60 * 60 * 1000;
  static readonly refreshTokenTtlMs = 90 * 24 * 60 * 60 * 1000;

  constructor(private readonly prisma: PrismaService) {}

  async issueSession(userId: string, deviceLabel?: string): Promise<IssuedSession> {
    const now = new Date();
    const accessTokenExpiresAt = new Date(now.getTime() + SessionService.accessTokenTtlMs);
    const refreshTokenExpiresAt = new Date(now.getTime() + SessionService.refreshTokenTtlMs);
    const refreshToken = randomToken();
    const familyId = randomUUID();

    await prismaAny(this.prisma).refreshToken.create({
      data: {
        userId,
        familyId,
        tokenHash: hashRefreshToken(refreshToken),
        deviceLabel,
        expiresAt: refreshTokenExpiresAt,
      },
    });

    return {
      accessToken: signAccessToken({ sub: userId, exp: accessTokenExpiresAt.getTime() }),
      accessTokenExpiresAt,
      refreshToken,
      refreshTokenExpiresAt,
    };
  }

  async rotateRefreshToken(refreshToken: string, deviceLabel?: string): Promise<IssuedSession & { userId: string }> {
    const tokenHash = hashRefreshToken(refreshToken);
    const record = (await prismaAny(this.prisma).refreshToken.findUnique({
      where: { tokenHash },
    })) as RefreshRecord | null;

    if (!record) {
      throw new UnauthorizedException('Refresh token is invalid.');
    }

    const now = new Date();
    if (record.revokedAt || record.expiresAt <= now) {
      throw new UnauthorizedException('Refresh token is expired or revoked.');
    }

    if (record.rotatedAt) {
      await this.revokeFamily(record.familyId);
      throw new UnauthorizedException('Refresh token replay detected.');
    }

    const nextRefreshToken = randomToken();
    const refreshTokenExpiresAt = new Date(now.getTime() + SessionService.refreshTokenTtlMs);
    const accessTokenExpiresAt = new Date(now.getTime() + SessionService.accessTokenTtlMs);

    const nextRecord = await prismaAny(this.prisma).refreshToken.create({
      data: {
        userId: record.userId,
        familyId: record.familyId,
        tokenHash: hashRefreshToken(nextRefreshToken),
        deviceLabel,
        expiresAt: refreshTokenExpiresAt,
      },
    });

    await prismaAny(this.prisma).refreshToken.update({
      where: { id: record.id },
      data: {
        rotatedAt: now,
        replacedById: nextRecord.id,
      },
    });

    return {
      userId: record.userId,
      accessToken: signAccessToken({ sub: record.userId, exp: accessTokenExpiresAt.getTime() }),
      accessTokenExpiresAt,
      refreshToken: nextRefreshToken,
      refreshTokenExpiresAt,
    };
  }

  async revokeRefreshToken(refreshToken: string): Promise<void> {
    await prismaAny(this.prisma).refreshToken.updateMany({
      where: {
        tokenHash: hashRefreshToken(refreshToken),
        revokedAt: null,
      },
      data: {
        revokedAt: new Date(),
      },
    });
  }

  async revokeFamily(familyId: string): Promise<void> {
    await prismaAny(this.prisma).refreshToken.updateMany({
      where: {
        familyId,
        revokedAt: null,
      },
      data: {
        revokedAt: new Date(),
      },
    });
  }

  verifyAccessToken(accessToken: string): AuthenticatedUser {
    const [payloadPart, signature] = accessToken.split('.');
    if (!payloadPart || !signature) {
      throw new UnauthorizedException('Access token is invalid.');
    }

    const expected = signPayload(payloadPart);
    if (!safeEqual(signature, expected)) {
      throw new UnauthorizedException('Access token signature is invalid.');
    }

    const payload = JSON.parse(Buffer.from(payloadPart, 'base64url').toString('utf8')) as {
      sub?: string;
      exp?: number;
    };

    if (!payload.sub || !payload.exp || payload.exp <= Date.now()) {
      throw new UnauthorizedException('Access token is expired.');
    }

    return {
      id: payload.sub,
      displayName: null,
      email: null,
    };
  }
}

export function signAccessToken(payload: { sub: string; exp: number }): string {
  const payloadPart = Buffer.from(JSON.stringify(payload)).toString('base64url');
  return `${payloadPart}.${signPayload(payloadPart)}`;
}

export function hashRefreshToken(refreshToken: string): string {
  return createHmac('sha256', tokenSecret()).update(refreshToken).digest('hex');
}

function randomToken(): string {
  return randomBytes(32).toString('base64url');
}

function signPayload(payloadPart: string): string {
  return createHmac('sha256', tokenSecret()).update(payloadPart).digest('base64url');
}

function tokenSecret(): string {
  return process.env.AUTH_TOKEN_SECRET ?? 'local-development-auth-secret';
}

function safeEqual(a: string, b: string): boolean {
  const left = Buffer.from(a);
  const right = Buffer.from(b);
  return left.length === right.length && timingSafeEqual(left, right);
}

function prismaAny(prisma: PrismaService): any {
  return prisma as any;
}
