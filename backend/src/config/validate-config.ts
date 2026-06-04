type RuntimeConfig = {
  DATABASE_URL: string;
  API_PORT: string;
  REQUEST_ID_HEADER: string;
  MINIO_ENDPOINT: string;
  MINIO_ACCESS_KEY: string;
  MINIO_SECRET_KEY: string;
  MINIO_BUCKET: string;
  MINIO_REGION: string;
  MINIO_USE_SSL: boolean;
  MINIO_PATH_STYLE: boolean;
  MINIO_HOST: string;
  MINIO_PORT?: number;
  INTERNAL_API_TOKEN?: string;
};

const requiredKeys = [
  'DATABASE_URL',
  'API_PORT',
  'REQUEST_ID_HEADER',
  'MINIO_ENDPOINT',
  'MINIO_ACCESS_KEY',
  'MINIO_SECRET_KEY',
  'MINIO_BUCKET',
] as const;

export function validateConfig(config: Record<string, unknown>): RuntimeConfig {
  for (const key of requiredKeys) {
    if (!config[key]) {
      throw new Error(`Missing required environment variable: ${key}`);
    }
  }

  const minioEndpoint = String(config.MINIO_ENDPOINT);
  const parsedEndpoint = parseMinioEndpoint(minioEndpoint);

  return {
    DATABASE_URL: String(config.DATABASE_URL),
    API_PORT: String(config.API_PORT),
    REQUEST_ID_HEADER: String(config.REQUEST_ID_HEADER),
    MINIO_ENDPOINT: minioEndpoint,
    MINIO_ACCESS_KEY: String(config.MINIO_ACCESS_KEY),
    MINIO_SECRET_KEY: String(config.MINIO_SECRET_KEY),
    MINIO_BUCKET: String(config.MINIO_BUCKET),
    MINIO_REGION: config.MINIO_REGION ? String(config.MINIO_REGION) : 'us-east-1',
    MINIO_USE_SSL: config.MINIO_USE_SSL === undefined ? parsedEndpoint.useSSL : parseBoolean(config.MINIO_USE_SSL),
    MINIO_PATH_STYLE: config.MINIO_PATH_STYLE === undefined ? true : parseBoolean(config.MINIO_PATH_STYLE),
    MINIO_HOST: parsedEndpoint.host,
    MINIO_PORT: parsedEndpoint.port,
    INTERNAL_API_TOKEN: config.INTERNAL_API_TOKEN ? String(config.INTERNAL_API_TOKEN) : undefined,
  };
}

function parseMinioEndpoint(endpoint: string): { host: string; port?: number; useSSL: boolean } {
  try {
    const parsed = new URL(endpoint);
    if (!parsed.hostname) {
      throw new Error();
    }
    return {
      host: parsed.hostname,
      port: parsed.port ? Number(parsed.port) : undefined,
      useSSL: parsed.protocol === 'https:',
    };
  } catch {
    throw new Error('Invalid required environment variable: MINIO_ENDPOINT');
  }
}

function parseBoolean(value: unknown): boolean {
  if (typeof value === 'boolean') {
    return value;
  }
  const normalized = String(value).trim().toLowerCase();
  if (['true', '1', 'yes'].includes(normalized)) {
    return true;
  }
  if (['false', '0', 'no'].includes(normalized)) {
    return false;
  }
  throw new Error('Invalid boolean environment variable value.');
}
