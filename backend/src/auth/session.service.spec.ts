import { UnauthorizedException } from '@nestjs/common';
import { SessionService, hashRefreshToken } from './session.service';

describe('SessionService', () => {
  it('issues 1 hour access tokens and 90 day refresh tokens', async () => {
    const prisma = createPrismaMock();
    const service = new SessionService(prisma as never);

    const session = await service.issueSession('user-1', 'iPhone');

    expect(session.accessToken).toContain('.');
    expect(session.refreshToken).toHaveLength(43);
    expect(session.accessTokenExpiresAt.getTime() - Date.now()).toBeGreaterThan(59 * 60 * 1000);
    expect(session.refreshTokenExpiresAt.getTime() - Date.now()).toBeGreaterThan(89 * 24 * 60 * 60 * 1000);
    expect(prisma.refreshToken.records[0].tokenHash).toBe(hashRefreshToken(session.refreshToken));
  });

  it('rotates refresh tokens and rejects replay by revoking the token family', async () => {
    const prisma = createPrismaMock();
    const service = new SessionService(prisma as never);

    const first = await service.issueSession('user-1');
    const rotated = await service.rotateRefreshToken(first.refreshToken);

    expect(rotated.refreshToken).not.toBe(first.refreshToken);
    expect(prisma.refreshToken.records[0].rotatedAt).toBeInstanceOf(Date);

    await expect(service.rotateRefreshToken(first.refreshToken)).rejects.toBeInstanceOf(UnauthorizedException);
    expect(prisma.refreshToken.records.every((record) => record.revokedAt)).toBe(true);
  });

  it('revokes the current refresh token on sign out', async () => {
    const prisma = createPrismaMock();
    const service = new SessionService(prisma as never);

    const session = await service.issueSession('user-1');
    await service.revokeRefreshToken(session.refreshToken);

    expect(prisma.refreshToken.records[0].revokedAt).toBeInstanceOf(Date);
  });
});

function createPrismaMock() {
  const records: any[] = [];

  return {
    refreshToken: {
      records,
      create: jest.fn(async ({ data }: { data: any }) => {
        const record = {
          id: `refresh-${records.length + 1}`,
          rotatedAt: null,
          revokedAt: null,
          ...data,
        };
        records.push(record);
        return record;
      }),
      findUnique: jest.fn(async ({ where }: { where: { tokenHash: string } }) => {
        return records.find((record) => record.tokenHash === where.tokenHash) ?? null;
      }),
      update: jest.fn(async ({ where, data }: { where: { id: string }; data: any }) => {
        const record = records.find((item) => item.id === where.id);
        Object.assign(record, data);
        return record;
      }),
      updateMany: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        for (const record of records) {
          if (where.tokenHash && record.tokenHash !== where.tokenHash) continue;
          if (where.familyId && record.familyId !== where.familyId) continue;
          if (where.revokedAt === null && record.revokedAt !== null) continue;
          Object.assign(record, data);
        }
        return { count: records.length };
      }),
    },
  };
}
