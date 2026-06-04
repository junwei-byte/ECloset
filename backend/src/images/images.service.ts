import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PermissionsService } from '../households/permissions.service';
import { PrismaService } from '../prisma/prisma.service';
import type {
  CleanupPendingUploadsResponse,
  CreateImageUploadIntentRequest,
  ImageReadAccessResponse,
  ImageUploadIntentResponse,
  UploadedImageFile,
} from './dto';
import { ImageStorageService } from './image-storage.service';

const MAX_ACTIVE_IMAGES = 5;
const MAX_PHOTO_SIZE_BYTES = 10 * 1024 * 1024;
const UPLOAD_EXPIRES_SECONDS = 600;
const READ_EXPIRES_SECONDS = 900;
const CLEANUP_CUTOFF_HOURS = 24;
const ALLOWED_CONTENT_TYPES = new Set(['image/jpeg', 'image/png', 'image/heic', 'image/heif']);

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
    this.assertAllowedContentType(file.mimetype ?? 'application/octet-stream');
    this.assertAllowedSize(file.size ?? file.buffer.length);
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
          sizeBytes: stored.sizeBytes,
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

  async createUploadIntent(
    userId: string,
    garmentId: string,
    request: CreateImageUploadIntentRequest,
  ): Promise<ImageUploadIntentResponse> {
    this.assertAllowedContentType(request.contentType);
    this.assertAllowedSize(request.sizeBytes);
    const garment = await this.getAccessibleGarment(userId, garmentId);
    const activeCount = await prismaAny(this.prisma).garmentImage.count({
      where: { householdId: garment.householdId, garmentId: garment.id, deletedAt: null, lifecycleState: 'Active' },
    });
    if (activeCount >= MAX_ACTIVE_IMAGES) {
      throw new ConflictException('A garment supports at most 5 active photos.');
    }

    const objectKey = this.createObjectKey(garment.householdId, garment.id);
    const image = await prismaAny(this.prisma).garmentImage.create({
      data: {
        householdId: garment.householdId,
        garmentId: garment.id,
        objectKey,
        thumbnailSmallKey: `${objectKey}.thumb-small`,
        thumbnailMediumKey: `${objectKey}.thumb-medium`,
        contentType: request.contentType,
        sizeBytes: request.sizeBytes,
        width: 0,
        height: 0,
        sortOrder: activeCount,
        isPrimary: false,
        lifecycleState: 'PendingUpload',
      },
    });
    const upload = await this.imageStorage.createUploadUrl(objectKey, UPLOAD_EXPIRES_SECONDS);
    return {
      imageId: image.id,
      uploadUrl: upload.url,
      uploadExpiresAt: upload.expiresAt.toISOString(),
      method: 'PUT',
      contentType: request.contentType,
      sizeBytes: request.sizeBytes,
    };
  }

  async confirmUpload(userId: string, imageId: string) {
    const image = await this.getAccessibleImage(userId, imageId, ['PendingUpload']);
    let stat;
    try {
      stat = await this.imageStorage.statObject(image.objectKey);
    } catch {
      throw this.photoNotFound();
    }
    this.assertAllowedContentType(stat.contentType ?? image.contentType);
    this.assertAllowedSize(stat.sizeBytes);

    const activeCount = await prismaAny(this.prisma).garmentImage.count({
      where: { householdId: image.householdId, garmentId: image.garmentId, deletedAt: null, lifecycleState: 'Active' },
    });
    return prismaAny(this.prisma).$transaction(async (tx: any) => {
      const active = await tx.garmentImage.update({
        where: { id: image.id },
        data: {
          lifecycleState: 'Active',
          sizeBytes: stat.sizeBytes,
          isPrimary: activeCount === 0,
          version: { increment: 1 },
        },
      });
      await this.incrementServerVersion(image.householdId, tx);
      return active;
    });
  }

  async archiveGarmentImage(userId: string, imageId: string) {
    const image = await this.getAccessibleImage(userId, imageId);
    try {
      await this.imageStorage.deleteObject(image.objectKey);
    } catch {
      throw this.storageDeleteFailed();
    }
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

  async createReadAccess(userId: string, imageId: string): Promise<ImageReadAccessResponse> {
    const image = await this.getAccessibleImage(userId, imageId);
    try {
      const access = await this.imageStorage.createReadUrl(image.objectKey, READ_EXPIRES_SECONDS);
      return {
        imageId: image.id,
        url: access.url,
        expiresAt: access.expiresAt.toISOString(),
        contentType: image.contentType,
      };
    } catch {
      throw new ConflictException({
        code: 'storage_unavailable',
        message: 'Photo storage is unavailable.',
        details: null,
      });
    }
  }

  async cleanupPendingUploads(now = new Date()): Promise<CleanupPendingUploadsResponse> {
    const cutoff = new Date(now.getTime() - CLEANUP_CUTOFF_HOURS * 60 * 60 * 1000);
    const candidates = await prismaAny(this.prisma).garmentImage.findMany({
      where: {
        lifecycleState: 'PendingUpload',
        deletedAt: null,
        createdAt: { lt: cutoff },
      },
    });

    let deletedObjects = 0;
    let deletedMetadata = 0;
    let failedObjects = 0;
    for (const image of candidates) {
      try {
        await this.imageStorage.deleteObject(image.objectKey);
        deletedObjects += 1;
      } catch {
        failedObjects += 1;
        continue;
      }
      await prismaAny(this.prisma).garmentImage.update({
        where: { id: image.id },
        data: {
          lifecycleState: 'Deleted',
          deletedAt: now,
          version: { increment: 1 },
        },
      });
      deletedMetadata += 1;
    }

    return {
      scanned: candidates.length,
      deletedMetadata,
      deletedObjects,
      failedObjects,
      cutoffHours: CLEANUP_CUTOFF_HOURS,
    };
  }

  private async getAccessibleGarment(userId: string, garmentId: string) {
    const garment = await prismaAny(this.prisma).garment.findUnique({ where: { id: garmentId } });
    return this.permissions.assertResourceAccess(userId, garment);
  }

  private async getAccessibleImage(userId: string, imageId: string, allowedStates = ['Active']) {
    const image = await prismaAny(this.prisma).garmentImage.findUnique({ where: { id: imageId } });
    const accessibleImage = await this.permissions.assertResourceAccess(userId, image);
    if (!allowedStates.includes(accessibleImage.lifecycleState)) {
      throw this.photoNotFound();
    }
    return accessibleImage;
  }

  private createObjectKey(householdId: string, garmentId: string): string {
    return `households/${householdId}/garments/${garmentId}/photos/${randomUUID()}/original`;
  }

  private assertAllowedContentType(contentType: string): void {
    if (!ALLOWED_CONTENT_TYPES.has(contentType)) {
      throw new BadRequestException({
        code: 'unsupported_content_type',
        message: 'Unsupported photo content type.',
        details: { allowedContentTypes: Array.from(ALLOWED_CONTENT_TYPES) },
      });
    }
  }

  private assertAllowedSize(sizeBytes: number): void {
    if (!Number.isFinite(sizeBytes) || sizeBytes <= 0 || sizeBytes > MAX_PHOTO_SIZE_BYTES) {
      throw new BadRequestException({
        code: 'photo_too_large',
        message: 'Photo exceeds the maximum supported size.',
        details: { maxSizeBytes: MAX_PHOTO_SIZE_BYTES },
      });
    }
  }

  private photoNotFound(): NotFoundException {
    return new NotFoundException({
      code: 'photo_not_found',
      message: 'Photo not found.',
      details: null,
    });
  }

  private storageDeleteFailed(): ConflictException {
    return new ConflictException({
      code: 'storage_delete_failed',
      message: 'Photo storage delete failed.',
      details: null,
    });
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
