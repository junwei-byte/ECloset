import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import type { UploadedImageFile } from './dto';
import { ImageStorageService } from './image-storage.service';

const MAX_ACTIVE_IMAGES = 5;

@Injectable()
export class ImagesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly permissions: PermissionsService,
    private readonly imageStorage: ImageStorageService,
  ) {}

  async listGarmentImages(userId: string, garmentId: string) {
    const garment = await this.getAccessibleGarment(userId, garmentId);
    const images = await prismaAny(this.prisma).garmentImage.findMany({
      where: { householdId: garment.householdId, garmentId: garment.id, deletedAt: null, lifecycleState: 'Active' },
      orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
    });
    return { garmentId: garment.id, images };
  }

  async uploadGarmentImage(userId: string, garmentId: string, file: UploadedImageFile) {
    if (!file?.buffer?.length) {
      throw new BadRequestException('Image file is required.');
    }
    const garment = await this.getAccessibleGarment(userId, garmentId);
    const activeCount = await prismaAny(this.prisma).garmentImage.count({
      where: { householdId: garment.householdId, garmentId: garment.id, deletedAt: null, lifecycleState: 'Active' },
    });
    if (activeCount >= MAX_ACTIVE_IMAGES) {
      throw new ConflictException('A garment supports at most 5 active photos.');
    }

    const stored = await this.imageStorage.putGarmentImage(garment.id, file);
    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      const image = await tx.garmentImage.create({
        data: {
          householdId: garment.householdId,
          garmentId: garment.id,
          objectKey: stored.objectKey,
          thumbnailSmallKey: stored.thumbnailSmallKey,
          thumbnailMediumKey: stored.thumbnailMediumKey,
          contentType: stored.contentType,
          width: stored.width,
          height: stored.height,
          sortOrder: activeCount,
          isPrimary: activeCount === 0,
          lifecycleState: 'Active',
        },
      });
      await this.incrementServerVersion(garment.householdId, tx);
      return image;
    });
  }

  async archiveGarmentImage(userId: string, imageId: string) {
    const image = await this.getAccessibleImage(userId, imageId);
    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      const archived = await tx.garmentImage.update({
        where: { id: image.id },
        data: {
          lifecycleState: 'Deleted',
          deletedAt: new Date(),
          version: { increment: 1 },
        },
      });
      await this.incrementServerVersion(image.householdId, tx);
      return archived;
    });
  }

  async setPrimaryGarmentImage(userId: string, imageId: string) {
    const image = await this.getAccessibleImage(userId, imageId);
    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      await tx.garmentImage.updateMany({
        where: {
          householdId: image.householdId,
          garmentId: image.garmentId,
          deletedAt: null,
          lifecycleState: 'Active',
        },
        data: { isPrimary: false },
      });
      const primary = await tx.garmentImage.update({
        where: { id: image.id },
        data: { isPrimary: true, version: { increment: 1 } },
      });
      await this.incrementServerVersion(image.householdId, tx);
      return primary;
    });
  }

  async readGarmentImage(userId: string, imageId: string) {
    const image = await this.getAccessibleImage(userId, imageId);
    try {
      return await this.imageStorage.readGarmentImage(image.objectKey, image.contentType);
    } catch {
      throw new NotFoundException('Image content not found.');
    }
  }

  private async getAccessibleGarment(userId: string, garmentId: string) {
    const garment = await prismaAny(this.prisma).garment.findUnique({ where: { id: garmentId } });
    return this.permissions.assertResourceAccess(userId, garment);
  }

  private async getAccessibleImage(userId: string, imageId: string) {
    const image = await prismaAny(this.prisma).garmentImage.findUnique({ where: { id: imageId } });
    const accessibleImage = await this.permissions.assertResourceAccess(userId, image);
    if (accessibleImage.lifecycleState !== 'Active') {
      throw new NotFoundException('Resource not found.');
    }
    return accessibleImage;
  }

  private async incrementServerVersion(householdId: string, client: any = this.prisma): Promise<void> {
    await prismaAny(client).household.update({
      where: { id: householdId },
      data: { serverVersion: { increment: 1 } },
    });
  }
}

function prismaAny(prisma: PrismaService | any): any {
  return prisma as any;
}
