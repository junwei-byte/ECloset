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
  width: number;
  height: number;
};

export type StoredImageRead = {
  buffer: Buffer;
  contentType: string;
};
