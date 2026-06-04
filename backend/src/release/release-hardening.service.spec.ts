import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { readFileSync } from 'fs';
import { join } from 'path';
import { FamilyMembersService } from '../family-members/family-members.service';
import { GarmentsService } from '../garments/garments.service';
import { PermissionsService } from '../households/permissions.service';
import { ImageStorageService } from '../images/image-storage.service';
import { ImagesService } from '../images/images.service';
import { ReviewService } from '../review/review.service';
import { SearchService } from '../search/search.service';
import { StateTransitionsService } from '../state-transitions/state-transitions.service';
import { StorageNodesService } from '../storage-nodes/storage-nodes.service';
import {
  createReleaseGoldenPathFixture,
  type ReleaseGoldenPathFixture,
} from '../test/fixtures/release-golden-path.fixtures';
import { BootstrapService } from '../sync/bootstrap.service';

describe('release golden path backend hardening', () => {
  let prisma: ReturnType<typeof createReleasePrismaMock>;
  let fixture: ReleaseGoldenPathFixture;
  let permissions: PermissionsService;
  let bootstrap: BootstrapService;
  let storage: StorageNodesService;
  let garments: GarmentsService;
  let images: ImagesService;
  let familyMembers: FamilyMembersService;
  let search: SearchService;
  let review: ReviewService;
  let stateTransitions: StateTransitionsService;

  beforeEach(async () => {
    prisma = createReleasePrismaMock();
    fixture = await createReleaseGoldenPathFixture(prisma);
    permissions = new PermissionsService(prisma as never);
    bootstrap = new BootstrapService(prisma as never, permissions);
    storage = new StorageNodesService(prisma as never, permissions);
    garments = new GarmentsService(prisma as never, permissions);
    images = new ImagesService(prisma as never, permissions, createImageStorage() as unknown as ImageStorageService);
    familyMembers = new FamilyMembersService(prisma as never, permissions);
    search = new SearchService(prisma as never, permissions);
    review = new ReviewService(prisma as never, permissions);
    stateTransitions = new StateTransitionsService(prisma as never, permissions);
  });

  it('release golden path fixture exposes two sessions, image metadata, and state history', () => {
    expect(fixture.sessions).toEqual({
      primaryUserId: fixture.householdA.adminUserId,
      secondaryUserId: fixture.householdA.memberUserId,
      otherHouseholdUserId: fixture.householdB.adminUserId,
    });
    expect(prisma.__images.find((image: any) => image.id === fixture.householdA.activeImageId)).toMatchObject({
      lifecycleState: 'Active',
      deletedAt: null,
    });
    expect(prisma.__images.find((image: any) => image.id === fixture.householdA.deletedImageId)).toMatchObject({
      lifecycleState: 'Deleted',
      deletedAt: expect.any(Date),
    });
    expect(prisma.__history.filter((record: any) => record.garmentId === fixture.householdA.garmentId)).toHaveLength(2);
  });

  it('cross-household isolation matrix enforces 403 for foreign resources and 404 for missing or archived resources', async () => {
    const activeNode = await storage.create(fixture.householdA.memberUserId, { name: 'Empty Release Box' });
    const archivedNode = await storage.archive(fixture.householdA.memberUserId, activeNode.id);
    const archivedGarment = await garments.archive(fixture.householdA.memberUserId, fixture.householdA.reviewGarmentId);
    const archivedMember = prisma.__seedFamilyMember({
      householdId: fixture.householdA.id,
      displayName: 'Archived Release Member',
      archivedAt: new Date('2026-05-21T01:00:00.000Z'),
      deletedAt: new Date('2026-05-21T01:00:00.000Z'),
    });

    const matrix = [
      {
        resource: 'storage update',
        foreign: () => storage.update(fixture.householdA.adminUserId, fixture.householdB.childStorageNodeId, { name: 'Nope' }),
        missing: () => storage.update(fixture.householdA.adminUserId, 'missing-storage', { name: 'Nope' }),
        archived: () => storage.update(fixture.householdA.adminUserId, archivedNode.id, { name: 'Nope' }),
      },
      {
        resource: 'storage direct garments',
        foreign: () => storage.listDirectGarments(fixture.householdA.adminUserId, fixture.householdB.childStorageNodeId),
        missing: () => storage.listDirectGarments(fixture.householdA.adminUserId, 'missing-storage'),
        archived: () => storage.listDirectGarments(fixture.householdA.adminUserId, archivedNode.id),
      },
      {
        resource: 'garment get',
        foreign: () => garments.get(fixture.householdA.adminUserId, fixture.householdB.garmentId),
        missing: () => garments.get(fixture.householdA.adminUserId, 'missing-garment'),
        archived: () => garments.get(fixture.householdA.adminUserId, archivedGarment.id),
      },
      {
        resource: 'garment update',
        foreign: () => garments.update(fixture.householdA.adminUserId, fixture.householdB.garmentId, { name: 'Nope' }),
        missing: () => garments.update(fixture.householdA.adminUserId, 'missing-garment', { name: 'Nope' }),
        archived: () => garments.update(fixture.householdA.adminUserId, archivedGarment.id, { name: 'Nope' }),
      },
      {
        resource: 'garment archive',
        foreign: () => garments.archive(fixture.householdA.adminUserId, fixture.householdB.garmentId),
        missing: () => garments.archive(fixture.householdA.adminUserId, 'missing-garment'),
        archived: () => garments.archive(fixture.householdA.adminUserId, archivedGarment.id),
      },
      {
        resource: 'image archive',
        foreign: () => images.archiveGarmentImage(fixture.householdA.adminUserId, fixture.householdB.activeImageId),
        missing: () => images.archiveGarmentImage(fixture.householdA.adminUserId, 'missing-image'),
        archived: () => images.archiveGarmentImage(fixture.householdA.adminUserId, fixture.householdA.deletedImageId),
      },
      {
        resource: 'image primary',
        foreign: () => images.setPrimaryGarmentImage(fixture.householdA.adminUserId, fixture.householdB.activeImageId),
        missing: () => images.setPrimaryGarmentImage(fixture.householdA.adminUserId, 'missing-image'),
        archived: () => images.setPrimaryGarmentImage(fixture.householdA.adminUserId, fixture.householdA.deletedImageId),
      },
      {
        resource: 'image content',
        foreign: () => images.readGarmentImage(fixture.householdA.adminUserId, fixture.householdB.activeImageId),
        missing: () => images.readGarmentImage(fixture.householdA.adminUserId, 'missing-image'),
        archived: () => images.readGarmentImage(fixture.householdA.adminUserId, fixture.householdA.deletedImageId),
      },
      {
        resource: 'image read access',
        foreign: () => images.createReadAccess(fixture.householdA.adminUserId, fixture.householdB.activeImageId),
        missing: () => images.createReadAccess(fixture.householdA.adminUserId, 'missing-image'),
        archived: () => images.createReadAccess(fixture.householdA.adminUserId, fixture.householdA.deletedImageId),
      },
      {
        resource: 'image confirm upload',
        foreign: () => images.confirmUpload(fixture.householdA.adminUserId, fixture.householdB.activeImageId),
        missing: () => images.confirmUpload(fixture.householdA.adminUserId, 'missing-image'),
        archived: () => images.confirmUpload(fixture.householdA.adminUserId, fixture.householdA.deletedImageId),
      },
      {
        resource: 'family member update',
        foreign: () =>
          familyMembers.update(fixture.householdA.adminUserId, fixture.householdB.childMemberId, memberDto('Nope')),
        missing: () => familyMembers.update(fixture.householdA.adminUserId, 'missing-member', memberDto('Nope')),
        archived: () => familyMembers.update(fixture.householdA.adminUserId, archivedMember.id, memberDto('Nope')),
      },
      {
        resource: 'family member archive',
        foreign: () => familyMembers.archive(fixture.householdA.adminUserId, fixture.householdB.childMemberId),
        missing: () => familyMembers.archive(fixture.householdA.adminUserId, 'missing-member'),
        archived: () => familyMembers.archive(fixture.householdA.adminUserId, archivedMember.id),
      },
      {
        resource: 'state transition',
        foreign: () =>
          stateTransitions.transitionGarmentState(fixture.householdA.adminUserId, fixture.householdB.garmentId, {
            newState: 'ToWash',
          }),
        missing: () =>
          stateTransitions.transitionGarmentState(fixture.householdA.adminUserId, 'missing-garment', {
            newState: 'ToWash',
          }),
        archived: () =>
          stateTransitions.transitionGarmentState(fixture.householdA.adminUserId, archivedGarment.id, {
            newState: 'ToWash',
          }),
      },
      {
        resource: 'state history',
        foreign: () => stateTransitions.listGarmentStateHistory(fixture.householdA.adminUserId, fixture.householdB.garmentId, {}),
        missing: () => stateTransitions.listGarmentStateHistory(fixture.householdA.adminUserId, 'missing-garment', {}),
        archived: () => stateTransitions.listGarmentStateHistory(fixture.householdA.adminUserId, archivedGarment.id, {}),
      },
    ];

    for (const item of matrix) {
      await expect(item.foreign()).rejects.toBeInstanceOf(ForbiddenException);
      await expect(item.missing()).rejects.toBeInstanceOf(NotFoundException);
      await expect(item.archived()).rejects.toBeInstanceOf(NotFoundException);
    }

    await expect(images.listGarmentImages(fixture.householdA.adminUserId, fixture.householdB.garmentId)).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    await expect(images.uploadGarmentImage(fixture.householdA.adminUserId, fixture.householdB.garmentId, testFile())).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    await expect(
      images.createUploadIntent(fixture.householdA.adminUserId, fixture.householdB.garmentId, {
        contentType: 'image/jpeg',
        sizeBytes: 128,
      }),
    ).rejects.toBeInstanceOf(ForbiddenException);

    const searchResult = await search.searchGarments(fixture.householdA.adminUserId, {});
    expect(searchResult.garments.map((garment) => garment.householdId)).toEqual([fixture.householdA.id]);
    const reviewMembers = await review.listMembers(fixture.householdA.adminUserId);
    expect(reviewMembers.members.map((member) => member.id).sort()).toEqual(
      [fixture.householdA.adultMemberId, fixture.householdA.childMemberId].sort(),
    );
    const reviewGarments = await review.listMemberGarments(fixture.householdA.adminUserId, fixture.householdA.childMemberId, {
      mode: 'all',
    });
    expect(reviewGarments.items.map((garment) => garment.householdId)).toEqual([fixture.householdA.id]);
    const bootstrapSnapshot = await bootstrap.getBootstrap(fixture.householdA.adminUserId);
    expect(bootstrapSnapshot.household.id).toBe(fixture.householdA.id);
    expect(bootstrapSnapshot.storageNodes.map((node: any) => node.householdId)).toEqual([fixture.householdA.id, fixture.householdA.id]);
    expect(bootstrapSnapshot.recentGarments.map((garment: any) => garment.householdId)).toEqual([fixture.householdA.id]);
  });

  it('bootstrap sync discovery exposes session A mutations to session B with serverVersion and entity sync signals', async () => {
    const before = await bootstrap.getBootstrap(fixture.householdA.memberUserId);

    const storageBefore = { ...prisma.__nodes.find((node: any) => node.id === fixture.householdA.childStorageNodeId) };
    const memberBefore = { ...prisma.__familyMembers.find((member: any) => member.id === fixture.householdA.adultMemberId) };
    const garmentBefore = { ...prisma.__garments.find((garment: any) => garment.id === fixture.householdA.garmentId) };

    const updatedStorage = await storage.update(fixture.householdA.adminUserId, fixture.householdA.childStorageNodeId, {
      name: 'Release Drawer Updated',
    });
    const updatedMember = await familyMembers.update(
      fixture.householdA.adminUserId,
      fixture.householdA.adultMemberId,
      memberDto('Adult Release Updated'),
    );
    const updatedGarment = await garments.update(fixture.householdA.adminUserId, fixture.householdA.garmentId, {
      name: 'Release Shirt Updated',
    });
    const uploadedImage = await images.uploadGarmentImage(fixture.householdA.adminUserId, fixture.householdA.garmentId, testFile());
    const transition = await stateTransitions.transitionGarmentState(fixture.householdA.adminUserId, fixture.householdA.garmentId, {
      newState: 'InCloset',
      note: 'ready for closet',
    });

    const after = await bootstrap.getBootstrap(fixture.householdA.memberUserId);

    expect(after.serverVersion).toBeGreaterThan(before.serverVersion);
    expect(updatedStorage.version).toBeGreaterThan(storageBefore.version);
    expect(updatedStorage.updatedAt.getTime()).toBeGreaterThan(storageBefore.updatedAt.getTime());
    expect(updatedMember.updatedAt.getTime()).toBeGreaterThan(memberBefore.updatedAt.getTime());
    expect(updatedGarment.version).toBeGreaterThan(garmentBefore.version);
    expect(updatedGarment.updatedAt.getTime()).toBeGreaterThan(garmentBefore.updatedAt.getTime());
    expect(uploadedImage.version).toBe(1);
    expect(transition.garment.version).toBeGreaterThan(updatedGarment.version);

    expect(after.familyMembers).toEqual(
      expect.arrayContaining([expect.objectContaining({ id: fixture.householdA.adultMemberId, displayName: 'Adult Release Updated' })]),
    );
    expect(after.storageNodes).toEqual(
      expect.arrayContaining([expect.objectContaining({ id: fixture.householdA.childStorageNodeId, name: 'Release Drawer Updated' })]),
    );
    expect(after.recentGarments).toEqual(
      expect.arrayContaining([
        expect.objectContaining({
          id: fixture.householdA.garmentId,
          name: 'Release Shirt Updated',
          currentState: 'InCloset',
          images: expect.arrayContaining([expect.objectContaining({ id: uploadedImage.id })]),
        }),
      ]),
    );
  });

  it('last-write-wins preserves state history for storage, family member, garment, and state conflicts', async () => {
    await storage.update(fixture.householdA.adminUserId, fixture.householdA.childStorageNodeId, {
      name: 'Session A Drawer',
    });
    const finalStorage = await storage.update(fixture.householdA.memberUserId, fixture.householdA.childStorageNodeId, {
      name: 'Session B Drawer',
    });

    await familyMembers.update(fixture.householdA.adminUserId, fixture.householdA.adultMemberId, memberDto('Session A Adult'));
    const finalMember = await familyMembers.update(
      fixture.householdA.adminUserId,
      fixture.householdA.adultMemberId,
      memberDto('Session B Adult'),
    );

    await garments.update(fixture.householdA.adminUserId, fixture.householdA.garmentId, { name: 'Session A Shirt' });
    const finalGarment = await garments.update(fixture.householdA.memberUserId, fixture.householdA.garmentId, {
      name: 'Session B Shirt',
    });

    await stateTransitions.transitionGarmentState(fixture.householdA.adminUserId, fixture.householdA.garmentId, {
      newState: 'InCloset',
      note: 'session A closet',
    });
    const finalState = await stateTransitions.transitionGarmentState(fixture.householdA.memberUserId, fixture.householdA.garmentId, {
      newState: 'LentOut',
      note: 'session B lent',
    });
    const history = await stateTransitions.listGarmentStateHistory(fixture.householdA.memberUserId, fixture.householdA.garmentId, {
      limit: 10,
    });

    expect(finalStorage.name).toBe('Session B Drawer');
    expect(finalStorage.version).toBeGreaterThan(1);
    expect(finalMember).toMatchObject({ displayName: 'Session B Adult' });
    expect(finalMember.updatedAt).toBeInstanceOf(Date);
    expect(finalGarment).toMatchObject({ name: 'Session B Shirt', version: 3 });
    expect(finalState.garment).toMatchObject({ currentState: 'LentOut', version: 5 });
    expect(history.history).toEqual(
      expect.arrayContaining([
        expect.objectContaining({ newState: 'InCloset', actorUserId: fixture.householdA.adminUserId, note: 'session A closet' }),
        expect.objectContaining({ newState: 'LentOut', actorUserId: fixture.householdA.memberUserId, note: 'session B lent' }),
      ]),
    );
    expect(history.total).toBe(4);
  });

  it('keeps protected image content behind the guarded controller route', () => {
    const controllerSource = readFileSync(join(process.cwd(), 'src/images/images.controller.ts'), 'utf8');

    expect(controllerSource).toContain('@UseGuards(JwtAuthGuard)');
    expect(controllerSource).toContain("@Get('images/:imageId/content')");
    expect(controllerSource).toContain("@Post('images/:imageId/read-access')");
    expect(controllerSource).toContain("@Post('images/:imageId/confirm-upload')");
    expect(controllerSource).toContain('@CurrentUser() user: AuthenticatedUser');
    expect(controllerSource).toContain('this.imagesService.readGarmentImage(user.id, imageId)');
    expect(controllerSource).toContain('this.imagesService.createReadAccess(user.id, imageId)');
    expect(controllerSource).toContain('this.imagesService.confirmUpload(user.id, imageId)');
    expect(controllerSource).not.toContain('ServeStaticModule');
  });
});

function createImageStorage() {
  return {
    putGarmentImage: jest.fn(async (garmentId: string) => ({
      objectKey: `release-upload/${garmentId}/original.jpg`,
      thumbnailSmallKey: `release-upload/${garmentId}/small.jpg`,
      thumbnailMediumKey: `release-upload/${garmentId}/medium.jpg`,
      contentType: 'image/jpeg',
      sizeBytes: 13,
      width: 640,
      height: 800,
    })),
    readGarmentImage: jest.fn(async (_objectKey: string, contentType: string) => ({
      buffer: Buffer.from('release-image'),
      contentType,
    })),
    createUploadUrl: jest.fn(async () => ({
      url: 'https://redacted-release-upload-url.test',
      expiresAt: new Date('2026-05-21T10:10:00.000Z'),
    })),
    statObject: jest.fn(async () => ({
      contentType: 'image/jpeg',
      sizeBytes: 128,
    })),
    deleteObject: jest.fn(async () => undefined),
    createReadUrl: jest.fn(async () => ({
      url: 'https://redacted-release-read-url.test',
      expiresAt: new Date('2026-05-21T10:15:00.000Z'),
    })),
  };
}

function testFile() {
  return {
    buffer: Buffer.from('release-image'),
    mimetype: 'image/jpeg',
    originalname: 'release.jpg',
    size: 13,
  };
}

function memberDto(displayName: string) {
  return {
    displayName,
    birthMonthKnown: false,
    tagKeys: ['adult'],
  };
}

function createReleasePrismaMock() {
  let sequence = 0;
  const users: any[] = [];
  const households: any[] = [];
  const memberships: any[] = [];
  const familyMembers: any[] = [];
  const nodes: any[] = [];
  const garments: any[] = [];
  const images: any[] = [];
  const history: any[] = [];

  const mock: any = {
    __familyMembers: familyMembers,
    __garments: garments,
    __history: history,
    __images: images,
    __nodes: nodes,
    user: {
      create: jest.fn(async ({ data }: { data: any }) => push(users, userRecord(data))),
      findUnique: jest.fn(async ({ where }: { where: any }) => clone(users.find((user) => user.id === where.id) ?? null)),
    },
    household: {
      create: jest.fn(async ({ data }: { data: any }) => push(households, householdRecord(data))),
      findFirst: jest.fn(async ({ where }: { where: any }) => clone(households.find((household) => matchesWhere(household, where)) ?? null)),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => clone(updateRecord(households, where.id, data))),
    },
    householdMembership: {
      create: jest.fn(async ({ data }: { data: any }) => push(memberships, membershipRecord(data))),
      findFirst: jest.fn(async ({ where }: { where: any }) =>
        clone(memberships.find((membership) => matchesWhere(membership, where)) ?? null),
      ),
    },
    familyMember: {
      create: jest.fn(async ({ data }: { data: any }) => push(familyMembers, familyMemberRecord(data))),
      findMany: jest.fn(async ({ where }: { where?: any } = {}) =>
        clone(
          familyMembers
            .filter((member) => matchesWhere(member, where))
            .sort((lhs, rhs) => lhs.sortOrder - rhs.sortOrder || lhs.createdAt.getTime() - rhs.createdAt.getTime()),
        ),
      ),
      findFirst: jest.fn(async ({ where }: { where: any }) => clone(familyMembers.find((member) => matchesWhere(member, where)) ?? null)),
      findUnique: jest.fn(async ({ where }: { where: any }) => clone(familyMembers.find((member) => member.id === where.id) ?? null)),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => clone(updateRecord(familyMembers, where.id, data))),
    },
    storageNode: {
      create: jest.fn(async ({ data }: { data: any }) => push(nodes, storageNodeRecord(data))),
      findMany: jest.fn(async ({ where, select }: { where?: any; select?: any } = {}) => {
        const result = nodes
          .filter((node) => matchesWhere(node, where))
          .sort((lhs, rhs) => lhs.sortOrder - rhs.sortOrder || lhs.createdAt.getTime() - rhs.createdAt.getTime());
        if (select?.id) {
          return clone(result.map(({ id }) => ({ id })));
        }
        return clone(result);
      }),
      findFirst: jest.fn(async ({ where }: { where: any }) => clone(nodes.find((node) => matchesWhere(node, where)) ?? null)),
      findUnique: jest.fn(async ({ where }: { where: any }) => clone(nodes.find((node) => node.id === where.id) ?? null)),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => clone(updateRecord(nodes, where.id, data))),
      updateMany: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        let count = 0;
        for (const node of nodes.filter((item) => matchesWhere(item, where))) {
          applyData(node, data);
          count += 1;
        }
        return { count };
      }),
    },
    garment: {
      create: jest.fn(async ({ data }: { data: any }) => push(garments, garmentRecord(data))),
      findMany: jest.fn(async ({ where, select }: { where?: any; select?: any } = {}) => {
        const result = garments.filter((garment) => matchesWhere(garment, where));
        if (select?.storageNodeId) {
          return clone(result.map(({ storageNodeId }) => ({ storageNodeId })));
        }
        return clone(result.map((garment) => enrichGarment(garment)));
      }),
      findUnique: jest.fn(async ({ where, include }: { where: any; include?: any }) => {
        const garment = garments.find((item) => item.id === where.id);
        return garment ? clone(enrichGarment(garment, include)) : null;
      }),
      count: jest.fn(async ({ where }: { where?: any } = {}) => garments.filter((garment) => matchesWhere(garment, where)).length),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => clone(updateRecord(garments, where.id, data))),
    },
    garmentImage: {
      create: jest.fn(async ({ data }: { data: any }) => push(images, imageRecord(data))),
      findMany: jest.fn(async ({ where }: { where?: any } = {}) =>
        clone(
          images
            .filter((image) => matchesWhere(image, where))
            .sort((lhs, rhs) => lhs.sortOrder - rhs.sortOrder || lhs.createdAt.getTime() - rhs.createdAt.getTime()),
        ),
      ),
      findUnique: jest.fn(async ({ where }: { where: any }) => clone(images.find((image) => image.id === where.id) ?? null)),
      count: jest.fn(async ({ where }: { where?: any } = {}) => images.filter((image) => matchesWhere(image, where)).length),
      update: jest.fn(async ({ where, data }: { where: any; data: any }) => clone(updateRecord(images, where.id, data))),
      updateMany: jest.fn(async ({ where, data }: { where: any; data: any }) => {
        for (const image of images.filter((item) => matchesWhere(item, where))) {
          applyData(image, data);
        }
        return {};
      }),
    },
    garmentStateHistory: {
      create: jest.fn(async ({ data }: { data: any }) => push(history, historyRecord(data))),
      findMany: jest.fn(async ({ where, take, skip }: { where?: any; take?: number; skip?: number } = {}) =>
        clone(
          history
            .filter((record) => matchesWhere(record, where))
            .sort(compareHistory)
            .slice(skip ?? 0, (skip ?? 0) + (take ?? history.length))
            .map(enrichHistory),
        ),
      ),
      count: jest.fn(async ({ where }: { where?: any } = {}) => history.filter((record) => matchesWhere(record, where)).length),
    },
    $transaction: jest.fn(async (callback: (tx: any) => Promise<unknown>) => callback(mock)),
    __seedFamilyMember(data: any) {
      return push(familyMembers, familyMemberRecord({ id: `seed-member-${++sequence}`, ...data }));
    },
  };

  function dated(overrides: any = {}) {
    sequence += 1;
    const date = new Date(`2026-05-21T00:${String(sequence).padStart(2, '0')}:00.000Z`);
    return {
      id: `seed-${sequence}`,
      createdAt: date,
      updatedAt: date,
      deletedAt: null,
      version: 1,
      ...overrides,
    };
  }

  function userRecord(data: any) {
    return dated({ displayName: null, identities: [], ...data });
  }

  function householdRecord(data: any) {
    return dated({ serverVersion: 1, ...data });
  }

  function membershipRecord(data: any) {
    return dated({ deletedAt: null, ...data });
  }

  function familyMemberRecord(data: any) {
    return dated({
      linkedUserId: null,
      birthYear: null,
      birthMonth: null,
      birthMonthKnown: false,
      avatarColor: null,
      tagKeys: [],
      sortOrder: 0,
      archivedAt: null,
      ...data,
    });
  }

  function storageNodeRecord(data: any) {
    return dated({ parentId: null, sortOrder: 0, ...data });
  }

  function garmentRecord(data: any) {
    return dated({
      sizeNote: null,
      fitStatus: 'Unknown',
      currentState: 'InCloset',
      ...data,
    });
  }

  function imageRecord(data: any) {
    return dated({
      sortOrder: 0,
      sizeBytes: 0,
      isPrimary: false,
      lifecycleState: 'Active',
      ...data,
    });
  }

  function historyRecord(data: any) {
    return dated({
      previousState: null,
      actorUserId: null,
      note: null,
      changedAt: new Date(`2026-05-21T01:${String(sequence + 1).padStart(2, '0')}:00.000Z`),
      ...data,
    });
  }

  function enrichGarment(garment: any, include: any = undefined) {
    const includeDeletedImages = include?.images?.where === undefined;
    return {
      ...garment,
      familyMember: familyMembers.find((member) => member.id === garment.familyMemberId) ?? null,
      storageNode: nodes.find((node) => node.id === garment.storageNodeId) ?? null,
      images: images.filter(
        (image) =>
          image.garmentId === garment.id &&
          (includeDeletedImages || (image.deletedAt === null && image.lifecycleState === 'Active')),
      ),
    };
  }

  function enrichHistory(record: any) {
    return {
      ...record,
      actor: users.find((user) => user.id === record.actorUserId) ?? null,
    };
  }

  return mock;
}

function push(records: any[], record: any) {
  records.push(record);
  return clone(record);
}

function updateRecord(records: any[], id: string, data: any) {
  const record = records.find((item) => item.id === id);
  if (!record) {
    throw new Error(`Missing test record ${id}`);
  }
  applyData(record, data);
  return record;
}

function applyData(record: any, data: any) {
  for (const [key, value] of Object.entries(data)) {
    if (typeof value === 'object' && value && 'increment' in value) {
      record[key] += (value as { increment: number }).increment;
    } else {
      record[key] = value;
    }
  }
  record.updatedAt = new Date(record.updatedAt.getTime() + 60_000);
}

function matchesWhere(record: any, where: any): boolean {
  if (!where) {
    return true;
  }
  return Object.entries(where).every(([key, value]) => matchesValue(record[key], value));
}

function matchesValue(actual: any, expected: any): boolean {
  if (expected && typeof expected === 'object' && !Array.isArray(expected)) {
    if ('not' in expected) {
      return actual !== expected.not;
    }
    if ('in' in expected) {
      return expected.in.includes(actual);
    }
    if ('hasSome' in expected) {
      return Array.isArray(actual) && expected.hasSome.some((item: string) => actual.includes(item));
    }
  }
  return actual === expected;
}

function compareHistory(lhs: any, rhs: any): number {
  return (
    rhs.changedAt.getTime() - lhs.changedAt.getTime() ||
    rhs.createdAt.getTime() - lhs.createdAt.getTime() ||
    rhs.id.localeCompare(lhs.id)
  );
}

function clone<T>(value: T): T {
  if (value === null || value === undefined) {
    return value;
  }
  return Array.isArray(value) ? (value.map((item) => cloneObject(item)) as T) : cloneObject(value as any);
}

function cloneObject<T extends Record<string, unknown>>(value: T): T {
  return { ...value };
}
