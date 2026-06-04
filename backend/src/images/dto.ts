export type UploadedImageFile = {
  buffer: Buffer;
  originalname?: string;
  mimetype?: string;
  size?: number;
};

export type StoredImageObject = {
  objectKey: string;
  thumbnailSmallKey: string;
  thumbnailMediumKey: string;
  contentType: string;
  sizeBytes: number;
  width: number;
  height: number;
};

export type StoredImageRead = {
  buffer: Buffer;
  contentType: string;
};

export type StoredImageUploadUrl = {
  url: string;
  expiresAt: Date;
};

export type StoredImageReadUrl = {
  url: string;
  expiresAt: Date;
};

export type StoredImageStat = {
  contentType?: string;
  sizeBytes: number;
};

export type ImageStorageHealthStatus = 'configured' | 'reachable' | 'unavailable';

export type CreateImageUploadIntentRequest = {
  contentType: string;
  sizeBytes: number;
};

export type ImageUploadIntentResponse = {
  imageId: string;
  uploadUrl: string;
  uploadExpiresAt: string;
  method: 'PUT';
  contentType: string;
  sizeBytes: number;
};

export type ConfirmImageUploadRequest = Record<string, never>;

export type ImageReadAccessResponse = {
  imageId: string;
  url: string;
  expiresAt: string;
  contentType: string;
};

export type CleanupPendingUploadsResponse = {
  scanned: number;
  deletedMetadata: number;
  deletedObjects: number;
  failedObjects: number;
  cutoffHours: 24;
};
