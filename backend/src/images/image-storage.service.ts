import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'crypto';
import * as Minio from 'minio';
import type {
  ImageStorageHealthStatus,
  StoredImageObject,
  StoredImageRead,
  StoredImageReadUrl,
  StoredImageStat,
  StoredImageUploadUrl,
  UploadedImageFile,
} from './dto';

@Injectable()
export class ImageStorageService {
  private readonly bucket: string;
  private readonly client: Minio.Client;

  constructor(private readonly configService?: ConfigService) {
    this.bucket = this.required('MINIO_BUCKET');
    this.client = new Minio.Client({
      endPoint: this.required('MINIO_HOST'),
      port: this.optionalNumber('MINIO_PORT'),
      useSSL: this.optionalBoolean('MINIO_USE_SSL', true),
      accessKey: this.required('MINIO_ACCESS_KEY'),
      secretKey: this.required('MINIO_SECRET_KEY'),
      region: this.optional('MINIO_REGION') ?? 'us-east-1',
      pathStyle: this.optionalBoolean('MINIO_PATH_STYLE', true),
    });
  }

  async createUploadUrl(objectKey: string, expiresSeconds: number): Promise<StoredImageUploadUrl> {
    const url = await this.client.presignedPutObject(this.bucket, objectKey, expiresSeconds);
    return {
      url,
      expiresAt: expiresAt(expiresSeconds),
    };
  }

  async createReadUrl(objectKey: string, expiresSeconds: number): Promise<StoredImageReadUrl> {
    const url = await this.client.presignedGetObject(this.bucket, objectKey, expiresSeconds);
    return {
      url,
      expiresAt: expiresAt(expiresSeconds),
    };
  }

  async statObject(objectKey: string): Promise<StoredImageStat> {
    const stat = await this.client.statObject(this.bucket, objectKey);
    return {
      contentType: headerValue(stat.metaData?.['content-type'] ?? stat.metaData?.['Content-Type']),
      sizeBytes: stat.size,
    };
  }

  async deleteObject(objectKey: string): Promise<void> {
    await this.client.removeObject(this.bucket, objectKey);
  }

  async health(): Promise<ImageStorageHealthStatus> {
    try {
      return (await this.client.bucketExists(this.bucket)) ? 'reachable' : 'unavailable';
    } catch {
      return 'unavailable';
    }
  }

  async putGarmentImage(garmentId: string, file: UploadedImageFile): Promise<StoredImageObject> {
    const objectId = randomUUID();
    const baseKey = `legacy/garments/${garmentId}/${objectId}`;
    const contentType = file.mimetype ?? 'application/octet-stream';
    const objectKey = `${baseKey}/original`;

    await this.client.putObject(this.bucket, objectKey, file.buffer, file.buffer.length, {
      'Content-Type': contentType,
    });

    return {
      objectKey,
      thumbnailSmallKey: `${baseKey}/thumb-small`,
      thumbnailMediumKey: `${baseKey}/thumb-medium`,
      contentType,
      sizeBytes: file.buffer.length,
      width: 0,
      height: 0,
    };
  }

  async readGarmentImage(objectKey: string, contentType: string): Promise<StoredImageRead> {
    const stream = await this.client.getObject(this.bucket, objectKey);
    const chunks: Buffer[] = [];
    await new Promise<void>((resolve, reject) => {
      stream.on('data', (chunk: Buffer) => chunks.push(chunk));
      stream.on('error', reject);
      stream.on('end', resolve);
    });
    return {
      buffer: Buffer.concat(chunks),
      contentType,
    };
  }

  private required(key: string): string {
    const value = this.optional(key);
    if (!value) {
      throw new Error(`Missing required object storage configuration: ${key}`);
    }
    return value;
  }

  private optional(key: string): string | undefined {
    return this.configService?.get<string>(key) ?? process.env[key];
  }

  private optionalNumber(key: string): number | undefined {
    const value = this.configService?.get<number | string>(key) ?? process.env[key];
    return value === undefined || value === '' ? undefined : Number(value);
  }

  private optionalBoolean(key: string, fallback: boolean): boolean {
    const value = this.configService?.get<boolean | string>(key) ?? process.env[key];
    if (value === undefined || value === '') {
      return fallback;
    }
    if (typeof value === 'boolean') {
      return value;
    }
    return ['true', '1', 'yes'].includes(String(value).trim().toLowerCase());
  }
}

function expiresAt(expiresSeconds: number): Date {
  return new Date(Date.now() + expiresSeconds * 1000);
}

function headerValue(value: unknown): string | undefined {
  if (Array.isArray(value)) {
    return value[0] ? String(value[0]) : undefined;
  }
  return value === undefined ? undefined : String(value);
}
