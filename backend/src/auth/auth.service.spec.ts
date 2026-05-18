import { AuthService } from './auth.service';

describe('AuthService', () => {
  it('upserts Apple identity by provider subject instead of email', async () => {
    const prisma = createPrismaMock();
    const verifier = {
      verify: jest.fn(async () => ({
        providerSubject: 'apple-subject-1',
        email: null,
      })),
    };
    const sessions = {
      issueSession: jest.fn(async () => ({
        accessToken: 'access',
        accessTokenExpiresAt: new Date(Date.now() + 60 * 60 * 1000),
        refreshToken: 'refresh',
        refreshTokenExpiresAt: new Date(Date.now() + 90 * 24 * 60 * 60 * 1000),
      })),
    };
    const service = new AuthService(prisma as never, verifier as never, sessions as never);

    const first = await service.signInWithApple({ identityToken: 'token', displayName: 'Parent' });
    const second = await service.signInWithApple({ identityToken: 'token', email: 'changed@example.test' });

    expect(first.user.id).toBe(second.user.id);
    expect(prisma.user.create).toHaveBeenCalledTimes(1);
    expect(first.needsHouseholdOnboarding).toBe(true);
  });
});

function createPrismaMock() {
  const users: any[] = [];
  const identities: any[] = [];

  return {
    userIdentity: {
      findUnique: jest.fn(async ({ where }: { where: any }) => {
        const identity = identities.find(
          (item) =>
            item.provider === where.provider_providerSubject.provider &&
            item.providerSubject === where.provider_providerSubject.providerSubject,
        );
        return identity ? { ...identity, user: users.find((user) => user.id === identity.userId) } : null;
      }),
    },
    user: {
      create: jest.fn(async ({ data }: { data: any }) => {
        const user = {
          id: `user-${users.length + 1}`,
          displayName: data.displayName ?? null,
        };
        users.push(user);
        identities.push({
          userId: user.id,
          provider: data.identities.create.provider,
          providerSubject: data.identities.create.providerSubject,
          email: data.identities.create.email ?? null,
        });
        return { ...user, identities: identities.filter((identity) => identity.userId === user.id) };
      }),
      findUnique: jest.fn(async ({ where }: { where: { id: string } }) => {
        const user = users.find((item) => item.id === where.id);
        return user ? { ...user, identities: identities.filter((identity) => identity.userId === user.id) } : null;
      }),
    },
    householdMembership: {
      findFirst: jest.fn(async () => null),
    },
  };
}
