import { Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';
import type { StoredImageObject, UploadedImageFile } from './dto';

@Injectable()
export class ImageStorageService {
  async putGarmentImage(garmentId: string, file: UploadedImageFile): Promise<StoredImageObject> {
    const objectId = randomUUID();
    const baseKey = `garments/${garmentId}/${objectId}`;
    const contentType = file.mimetype ?? 'application/octet-stream';

    return {
      objectKey: `${baseKey}/original`,
      thumbnailSmallKey: `${baseKey}/thumb-small`,
      thumbnailMediumKey: `${baseKey}/thumb-medium`,
      contentType,
      width: 0,
      height: 0,
    };
  }
}
