import { Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { mkdir, readFile, writeFile } from 'fs/promises';
import { dirname, join, normalize, resolve } from 'path';
import type { StoredImageObject, StoredImageRead, UploadedImageFile } from './dto';

@Injectable()
export class ImageStorageService {
  private readonly storageRoot = resolve(process.env.ECLOSET_IMAGE_STORAGE_ROOT ?? join(process.cwd(), '.ecloset-image-storage'));

  async putGarmentImage(garmentId: string, file: UploadedImageFile): Promise<StoredImageObject> {
    const objectId = randomUUID();
    const baseKey = `garments/${garmentId}/${objectId}`;
    const contentType = file.mimetype ?? 'application/octet-stream';
    const objectKey = `${baseKey}/original`;

    const originalPath = this.pathForObjectKey(objectKey);
    await mkdir(dirname(originalPath), { recursive: true });
    await writeFile(originalPath, file.buffer);

    return {
      objectKey,
      thumbnailSmallKey: `${baseKey}/thumb-small`,
      thumbnailMediumKey: `${baseKey}/thumb-medium`,
      contentType,
      width: 0,
      height: 0,
    };
  }

  async readGarmentImage(objectKey: string, contentType: string): Promise<StoredImageRead> {
    return {
      buffer: await readFile(this.pathForObjectKey(objectKey)),
      contentType,
    };
  }

  private pathForObjectKey(objectKey: string): string {
    const normalizedKey = normalize(objectKey);
    if (normalizedKey.startsWith('..') || normalizedKey.includes('/../') || normalizedKey.startsWith('/')) {
      throw new Error('Invalid image object key.');
    }
    const resolvedPath = resolve(this.storageRoot, normalizedKey);
    if (!resolvedPath.startsWith(`${this.storageRoot}/`)) {
      throw new Error('Invalid image object key.');
    }
    return resolvedPath;
  }
}
