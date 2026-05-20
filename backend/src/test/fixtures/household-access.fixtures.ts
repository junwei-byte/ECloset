export type HouseholdAccessFixture = {
  householdA: FixtureHousehold;
  householdB: FixtureHousehold;
};

export type FixtureHousehold = {
  id: string;
  name: string;
  adminUserId: string;
  memberUserId: string;
  adminMembershipId: string;
  memberMembershipId: string;
  knownBirthMemberId: string;
  unknownBirthMemberId: string;
  topLevelStorageNodeId: string;
  childStorageNodeId: string;
  directGarmentId: string;
  directGarmentImageId: string;
  activeInviteCode: string;
  expiredInviteCode: string;
  usedInviteCode: string;
};

type PrismaLike = {
  user: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  household: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  householdMembership: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  familyMember: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  storageNode: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  garment: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  garmentImage: {
    create: (args: unknown) => Promise<{ id: string }>;
  };
  householdInvitation: {
    create: (args: unknown) => Promise<unknown>;
  };
};

export async function createHouseholdAccessFixture(
  prisma: PrismaLike,
): Promise<HouseholdAccessFixture> {
  const householdA = await createFixtureHousehold(prisma, 'A');
  const householdB = await createFixtureHousehold(prisma, 'B');

  return { householdA, householdB };
}

async function createFixtureHousehold(
  prisma: PrismaLike,
  suffix: 'A' | 'B',
): Promise<FixtureHousehold> {
  const admin = await prisma.user.create({
    data: {
      displayName: `Admin ${suffix}`,
      identities: {
        create: {
          provider: 'Apple',
          providerSubject: `apple-admin-${suffix}`,
          email: `admin-${suffix.toLowerCase()}@example.test`,
        },
      },
    },
  });
  const member = await prisma.user.create({
    data: {
      displayName: `Member ${suffix}`,
      identities: {
        create: {
          provider: 'Apple',
          providerSubject: `apple-member-${suffix}`,
          email: `member-${suffix.toLowerCase()}@example.test`,
        },
      },
    },
  });
  const household = await prisma.household.create({
    data: {
      name: `Household ${suffix}`,
    },
  });
  const adminMembership = await prisma.householdMembership.create({
    data: {
      householdId: household.id,
      userId: admin.id,
      role: 'Admin',
    },
  });
  const memberMembership = await prisma.householdMembership.create({
    data: {
      householdId: household.id,
      userId: member.id,
      role: 'Member',
    },
  });
  const knownBirthMember = await prisma.familyMember.create({
    data: {
      householdId: household.id,
      displayName: `Known Birth ${suffix}`,
      birthYear: 2020,
      birthMonth: 5,
      birthMonthKnown: true,
      tagKeys: ['child'],
    },
  });
  const unknownBirthMember = await prisma.familyMember.create({
    data: {
      householdId: household.id,
      displayName: `Unknown Birth ${suffix}`,
      birthMonthKnown: false,
      tagKeys: ['adult'],
    },
  });
  const topLevelStorageNode = await prisma.storageNode.create({
    data: {
      householdId: household.id,
      name: `Wardrobe ${suffix}`,
      fullPath: `Wardrobe ${suffix}`,
      pathDepth: 0,
    },
  });
  const childStorageNode = await prisma.storageNode.create({
    data: {
      householdId: household.id,
      parentId: topLevelStorageNode.id,
      name: `Drawer ${suffix}`,
      fullPath: `Wardrobe ${suffix} / Drawer ${suffix}`,
      pathDepth: 1,
    },
  });
  const directGarment = await prisma.garment.create({
    data: {
      householdId: household.id,
      familyMemberId: knownBirthMember.id,
      storageNodeId: childStorageNode.id,
      name: `T-shirt ${suffix}`,
      categoryKey: 'tops',
      seasonKeys: ['spring'],
      fitStatus: 'Fits',
      currentState: 'InCloset',
    },
  });
  const directGarmentImage = await prisma.garmentImage.create({
    data: {
      householdId: household.id,
      garmentId: directGarment.id,
      objectKey: `fixtures/${suffix}/original.jpg`,
      thumbnailSmallKey: `fixtures/${suffix}/small.jpg`,
      thumbnailMediumKey: `fixtures/${suffix}/medium.jpg`,
      contentType: 'image/jpeg',
      width: 640,
      height: 480,
      sortOrder: 0,
      isPrimary: true,
      lifecycleState: 'Active',
    },
  });

  await prisma.householdInvitation.create({
    data: {
      householdId: household.id,
      token: `token-active-${suffix}`,
      code: `ACT${suffix}24`,
      inviterUserId: admin.id,
      expiresAt: inHours(24),
      status: 'Pending',
    },
  });
  await prisma.householdInvitation.create({
    data: {
      householdId: household.id,
      token: `token-expired-${suffix}`,
      code: `EXP${suffix}24`,
      inviterUserId: admin.id,
      expiresAt: inHours(-1),
      status: 'Expired',
    },
  });
  await prisma.householdInvitation.create({
    data: {
      householdId: household.id,
      token: `token-used-${suffix}`,
      code: `USD${suffix}24`,
      inviterUserId: admin.id,
      acceptedByUserId: member.id,
      acceptedAt: new Date(),
      expiresAt: inHours(24),
      status: 'Accepted',
    },
  });

  return {
    id: household.id,
    name: `Household ${suffix}`,
    adminUserId: admin.id,
    memberUserId: member.id,
    adminMembershipId: adminMembership.id,
    memberMembershipId: memberMembership.id,
    knownBirthMemberId: knownBirthMember.id,
    unknownBirthMemberId: unknownBirthMember.id,
    topLevelStorageNodeId: topLevelStorageNode.id,
    childStorageNodeId: childStorageNode.id,
    directGarmentId: directGarment.id,
    directGarmentImageId: directGarmentImage.id,
    activeInviteCode: `ACT${suffix}24`,
    expiredInviteCode: `EXP${suffix}24`,
    usedInviteCode: `USD${suffix}24`,
  };
}

function inHours(hours: number): Date {
  const date = new Date();
  date.setHours(date.getHours() + hours);
  return date;
}
