import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  await seedDictionaries();

  const household = await prisma.household.create({
    data: {
      name: 'Sample Household',
      familyMembers: {
        create: [
          { displayName: 'Adult', avatarColor: '#2F7D5C', sortOrder: 1 },
          {
            displayName: 'Child',
            avatarColor: '#B7791F',
            birthYear: 2020,
            birthMonth: 5,
            birthMonthKnown: true,
            tagKeys: ['child'],
            sortOrder: 2,
          },
        ],
      },
    },
    include: { familyMembers: true },
  });

  const bedroom = await prisma.storageNode.create({
    data: {
      householdId: household.id,
      name: 'Main Bedroom',
      fullPath: 'Main Bedroom',
      pathDepth: 0,
    },
  });

  const drawer = await prisma.storageNode.create({
    data: {
      householdId: household.id,
      parentId: bedroom.id,
      name: 'Wardrobe Drawer A',
      fullPath: 'Main Bedroom / Wardrobe Drawer A',
      pathDepth: 1,
    },
  });

  const garment = await prisma.garment.create({
    data: {
      householdId: household.id,
      familyMemberId: household.familyMembers[1].id,
      storageNodeId: drawer.id,
      name: 'Sample Jacket',
      categoryKey: 'outerwear',
      seasonKeys: ['spring', 'autumn'],
      sizeNote: '120',
      fitStatus: 'Fits',
      currentState: 'InCloset',
    },
  });

  await prisma.garmentImage.create({
    data: {
      householdId: household.id,
      garmentId: garment.id,
      objectKey: 'sample/garments/sample-jacket/original.jpg',
      thumbnailSmallKey: 'sample/garments/sample-jacket/small.jpg',
      thumbnailMediumKey: 'sample/garments/sample-jacket/medium.jpg',
      contentType: 'image/jpeg',
      width: 1200,
      height: 1600,
    },
  });

  await prisma.garmentStateHistory.create({
    data: {
      householdId: household.id,
      garmentId: garment.id,
      previousState: null,
      newState: 'InCloset',
    },
  });
}

async function seedDictionaries() {
  await prisma.dictionaryEntry.deleteMany({
    where: { scope: 'System' },
  });

  const entries = [
    ['Category', 'tops', 'Tops', 10],
    ['Category', 'bottoms', 'Bottoms', 20],
    ['Category', 'outerwear', 'Outerwear', 30],
    ['Season', 'spring', 'Spring', 10],
    ['Season', 'summer', 'Summer', 20],
    ['Season', 'autumn', 'Autumn', 30],
    ['Season', 'winter', 'Winter', 40],
    ['FitStatus', 'too_large', 'Too large', 10],
    ['FitStatus', 'fits', 'Fits', 20],
    ['FitStatus', 'too_small', 'Too small', 30],
    ['FitStatus', 'unknown', 'Unknown', 40],
    ['GarmentState', 'in_closet', 'In closet', 10],
    ['GarmentState', 'to_wash', 'To wash', 20],
    ['GarmentState', 'lent_out', 'Lent out', 30],
    ['GarmentState', 'declutter_candidate', 'Declutter candidate', 40],
  ] as const;

  await prisma.dictionaryEntry.createMany({
    data: entries.map(([type, key, label, sortOrder]) => ({
        type,
        scope: 'System',
        key,
        label,
        sortOrder,
        isSystem: true,
      })),
  });
}

main()
  .finally(async () => {
    await prisma.$disconnect();
  })
  .catch(async (error) => {
    console.error(error);
    await prisma.$disconnect();
    process.exit(1);
  });
