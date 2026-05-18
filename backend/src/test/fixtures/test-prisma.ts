import { PrismaClient } from '@prisma/client';

export function createTestPrismaClient(): PrismaClient {
  return new PrismaClient();
}

export async function resetHouseholdAccessData(prisma: PrismaClient): Promise<void> {
  const client = prisma as PrismaClient & {
    refreshToken?: { deleteMany: () => Promise<unknown> };
  };
  await client.householdInvitation.deleteMany();
  await client.familyMember.deleteMany();
  await client.householdMembership.deleteMany();
  await client.refreshToken?.deleteMany();
  await client.userIdentity.deleteMany();
  await client.user.deleteMany();
  await client.household.deleteMany();
}
