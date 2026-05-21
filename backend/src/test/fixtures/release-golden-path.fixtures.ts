export type ReleaseGoldenPathFixture = {
  householdA: ReleaseFixtureHousehold;
  householdB: ReleaseFixtureHousehold;
  sessions: {
    primaryUserId: string;
    secondaryUserId: string;
    otherHouseholdUserId: string;
  };
  expected: {
    initialHouseholdAServerVersion: number;
  };
};

export type ReleaseFixtureHousehold = {
  id: string;
  name: string;
  adminUserId: string;
  memberUserId: string;
  adminMembershipId: string;
  memberMembershipId: string;
  childMemberId: string;
  adultMemberId: string;
  topLevelStorageNodeId: string;
  childStorageNodeId: string;
  garmentId: string;
  reviewGarmentId: string;
  activeImageId: string;
  deletedImageId: string;
  stateHistoryIds: string[];
};

type CreateModel = {
  create: (args: { data: Record<string, unknown> }) => Promise<{ id: string }>;
};

type PrismaLike = {
  user: CreateModel;
  household: CreateModel;
  householdMembership: CreateModel;
  familyMember: CreateModel;
  storageNode: CreateModel;
  garment: CreateModel;
  garmentImage: CreateModel;
  garmentStateHistory: CreateModel;
};

const FIXED = {
  householdA: '00000000-0000-7000-8000-000000000701',
  householdB: '00000000-0000-7000-8000-000000000702',
  adminA: '00000000-0000-7000-8000-000000000711',
  memberA: '00000000-0000-7000-8000-000000000712',
  adminB: '00000000-0000-7000-8000-000000000713',
  memberB: '00000000-0000-7000-8000-000000000714',
  adminMembershipA: '00000000-0000-7000-8000-000000000721',
  memberMembershipA: '00000000-0000-7000-8000-000000000722',
  adminMembershipB: '00000000-0000-7000-8000-000000000723',
  memberMembershipB: '00000000-0000-7000-8000-000000000724',
  childA: '00000000-0000-7000-8000-000000000731',
  adultA: '00000000-0000-7000-8000-000000000732',
  childB: '00000000-0000-7000-8000-000000000733',
  adultB: '00000000-0000-7000-8000-000000000734',
  storageTopA: '00000000-0000-7000-8000-000000000741',
  storageChildA: '00000000-0000-7000-8000-000000000742',
  storageTopB: '00000000-0000-7000-8000-000000000743',
  storageChildB: '00000000-0000-7000-8000-000000000744',
  garmentA: '00000000-0000-7000-8000-000000000751',
  reviewGarmentA: '00000000-0000-7000-8000-000000000752',
  garmentB: '00000000-0000-7000-8000-000000000753',
  reviewGarmentB: '00000000-0000-7000-8000-000000000754',
  activeImageA: '00000000-0000-7000-8000-000000000761',
  deletedImageA: '00000000-0000-7000-8000-000000000762',
  activeImageB: '00000000-0000-7000-8000-000000000763',
  deletedImageB: '00000000-0000-7000-8000-000000000764',
  historyInitialA: '00000000-0000-7000-8000-000000000771',
  historyWashA: '00000000-0000-7000-8000-000000000772',
  historyInitialB: '00000000-0000-7000-8000-000000000773',
} as const;

const BASE = new Date('2026-05-21T00:00:00.000Z');

export async function createReleaseGoldenPathFixture(prisma: PrismaLike): Promise<ReleaseGoldenPathFixture> {
  await createHousehold(prisma, 'A');
  await createHousehold(prisma, 'B');

  return {
    householdA: {
      id: FIXED.householdA,
      name: 'Release Household A',
      adminUserId: FIXED.adminA,
      memberUserId: FIXED.memberA,
      adminMembershipId: FIXED.adminMembershipA,
      memberMembershipId: FIXED.memberMembershipA,
      childMemberId: FIXED.childA,
      adultMemberId: FIXED.adultA,
      topLevelStorageNodeId: FIXED.storageTopA,
      childStorageNodeId: FIXED.storageChildA,
      garmentId: FIXED.garmentA,
      reviewGarmentId: FIXED.reviewGarmentA,
      activeImageId: FIXED.activeImageA,
      deletedImageId: FIXED.deletedImageA,
      stateHistoryIds: [FIXED.historyInitialA, FIXED.historyWashA],
    },
    householdB: {
      id: FIXED.householdB,
      name: 'Release Household B',
      adminUserId: FIXED.adminB,
      memberUserId: FIXED.memberB,
      adminMembershipId: FIXED.adminMembershipB,
      memberMembershipId: FIXED.memberMembershipB,
      childMemberId: FIXED.childB,
      adultMemberId: FIXED.adultB,
      topLevelStorageNodeId: FIXED.storageTopB,
      childStorageNodeId: FIXED.storageChildB,
      garmentId: FIXED.garmentB,
      reviewGarmentId: FIXED.reviewGarmentB,
      activeImageId: FIXED.activeImageB,
      deletedImageId: FIXED.deletedImageB,
      stateHistoryIds: [FIXED.historyInitialB],
    },
    sessions: {
      primaryUserId: FIXED.adminA,
      secondaryUserId: FIXED.memberA,
      otherHouseholdUserId: FIXED.adminB,
    },
    expected: {
      initialHouseholdAServerVersion: 10,
    },
  };
}

async function createHousehold(prisma: PrismaLike, suffix: 'A' | 'B') {
  const isA = suffix === 'A';
  const householdId = isA ? FIXED.householdA : FIXED.householdB;
  const adminUserId = isA ? FIXED.adminA : FIXED.adminB;
  const memberUserId = isA ? FIXED.memberA : FIXED.memberB;
  const adminMembershipId = isA ? FIXED.adminMembershipA : FIXED.adminMembershipB;
  const memberMembershipId = isA ? FIXED.memberMembershipA : FIXED.memberMembershipB;
  const childMemberId = isA ? FIXED.childA : FIXED.childB;
  const adultMemberId = isA ? FIXED.adultA : FIXED.adultB;
  const topNodeId = isA ? FIXED.storageTopA : FIXED.storageTopB;
  const childNodeId = isA ? FIXED.storageChildA : FIXED.storageChildB;
  const garmentId = isA ? FIXED.garmentA : FIXED.garmentB;
  const reviewGarmentId = isA ? FIXED.reviewGarmentA : FIXED.reviewGarmentB;
  const activeImageId = isA ? FIXED.activeImageA : FIXED.activeImageB;
  const deletedImageId = isA ? FIXED.deletedImageA : FIXED.deletedImageB;

  await prisma.user.create({
    data: {
      id: adminUserId,
      displayName: `Release Admin ${suffix}`,
    },
  });
  await prisma.user.create({
    data: {
      id: memberUserId,
      displayName: `Release Member ${suffix}`,
    },
  });
  await prisma.household.create({
    data: {
      id: householdId,
      name: `Release Household ${suffix}`,
      serverVersion: isA ? 10 : 20,
    },
  });
  await prisma.householdMembership.create({
    data: {
      id: adminMembershipId,
      householdId,
      userId: adminUserId,
      role: 'Admin',
    },
  });
  await prisma.householdMembership.create({
    data: {
      id: memberMembershipId,
      householdId,
      userId: memberUserId,
      role: 'Member',
    },
  });
  await prisma.familyMember.create({
    data: {
      id: childMemberId,
      householdId,
      displayName: `Child ${suffix}`,
      birthYear: 2020,
      birthMonth: 5,
      birthMonthKnown: true,
      avatarColor: 'mint',
      tagKeys: ['child'],
      sortOrder: 1,
    },
  });
  await prisma.familyMember.create({
    data: {
      id: adultMemberId,
      householdId,
      displayName: `Adult ${suffix}`,
      birthMonthKnown: false,
      avatarColor: 'plum',
      tagKeys: ['adult'],
      sortOrder: 2,
    },
  });
  await prisma.storageNode.create({
    data: {
      id: topNodeId,
      householdId,
      name: `Wardrobe ${suffix}`,
      fullPath: `Wardrobe ${suffix}`,
      pathDepth: 0,
      sortOrder: 1,
    },
  });
  await prisma.storageNode.create({
    data: {
      id: childNodeId,
      householdId,
      parentId: topNodeId,
      name: `Drawer ${suffix}`,
      fullPath: `Wardrobe ${suffix} / Drawer ${suffix}`,
      pathDepth: 1,
      sortOrder: 1,
    },
  });
  await prisma.garment.create({
    data: {
      id: garmentId,
      householdId,
      familyMemberId: childMemberId,
      storageNodeId: childNodeId,
      name: `Release Shirt ${suffix}`,
      categoryKey: 'tops',
      seasonKeys: ['spring', 'autumn'],
      sizeNote: '120',
      fitStatus: 'Fits',
      currentState: isA ? 'ToWash' : 'InCloset',
    },
  });
  await prisma.garment.create({
    data: {
      id: reviewGarmentId,
      householdId,
      familyMemberId: adultMemberId,
      storageNodeId: childNodeId,
      name: `Review Coat ${suffix}`,
      categoryKey: 'outerwear',
      seasonKeys: ['winter'],
      sizeNote: null,
      fitStatus: 'TooSmall',
      currentState: 'DeclutterCandidate',
    },
  });
  await prisma.garmentImage.create({
    data: {
      id: activeImageId,
      householdId,
      garmentId,
      objectKey: `release/${suffix}/active-original.jpg`,
      thumbnailSmallKey: `release/${suffix}/active-small.jpg`,
      thumbnailMediumKey: `release/${suffix}/active-medium.jpg`,
      contentType: 'image/jpeg',
      width: 800,
      height: 1000,
      sortOrder: 0,
      isPrimary: true,
      lifecycleState: 'Active',
    },
  });
  await prisma.garmentImage.create({
    data: {
      id: deletedImageId,
      householdId,
      garmentId,
      objectKey: `release/${suffix}/deleted-original.jpg`,
      thumbnailSmallKey: `release/${suffix}/deleted-small.jpg`,
      thumbnailMediumKey: `release/${suffix}/deleted-medium.jpg`,
      contentType: 'image/jpeg',
      width: 800,
      height: 1000,
      sortOrder: 1,
      isPrimary: false,
      lifecycleState: 'Deleted',
      deletedAt: new Date(BASE.getTime() + 1000),
    },
  });

  if (isA) {
    await prisma.garmentStateHistory.create({
      data: {
        id: FIXED.historyInitialA,
        householdId,
        garmentId,
        previousState: null,
        newState: 'InCloset',
        actorUserId: adminUserId,
        changedAt: new Date(BASE.getTime() + 2000),
      },
    });
    await prisma.garmentStateHistory.create({
      data: {
        id: FIXED.historyWashA,
        householdId,
        garmentId,
        previousState: 'InCloset',
        newState: 'ToWash',
        actorUserId: memberUserId,
        note: 'release fixture state history',
        changedAt: new Date(BASE.getTime() + 3000),
      },
    });
    return;
  }

  await prisma.garmentStateHistory.create({
    data: {
      id: FIXED.historyInitialB,
      householdId,
      garmentId,
      previousState: null,
      newState: 'InCloset',
      actorUserId: adminUserId,
      changedAt: new Date(BASE.getTime() + 4000),
    },
  });
}
