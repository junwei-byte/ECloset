type RuntimeConfig = {
  DATABASE_URL: string;
  API_PORT: string;
  REQUEST_ID_HEADER: string;
  MINIO_ENDPOINT?: string;
  MINIO_ACCESS_KEY?: string;
  MINIO_SECRET_KEY?: string;
  MINIO_BUCKET?: string;
};

const requiredKeys = ['DATABASE_URL', 'API_PORT', 'REQUEST_ID_HEADER'] as const;

export function validateConfig(config: Record<string, unknown>): RuntimeConfig {
  for (const key of requiredKeys) {
    if (!config[key]) {
      throw new Error(`Missing required environment variable: ${key}`);
    }
  }

  return {
    DATABASE_URL: String(config.DATABASE_URL),
    API_PORT: String(config.API_PORT),
    REQUEST_ID_HEADER: String(config.REQUEST_ID_HEADER),
    MINIO_ENDPOINT: config.MINIO_ENDPOINT ? String(config.MINIO_ENDPOINT) : undefined,
    MINIO_ACCESS_KEY: config.MINIO_ACCESS_KEY ? String(config.MINIO_ACCESS_KEY) : undefined,
    MINIO_SECRET_KEY: config.MINIO_SECRET_KEY ? String(config.MINIO_SECRET_KEY) : undefined,
    MINIO_BUCKET: config.MINIO_BUCKET ? String(config.MINIO_BUCKET) : undefined,
  };
}
