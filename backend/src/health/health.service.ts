export type HealthResponse = {
  status: 'ok';
  service: 'ecloset-api';
  timestamp: string;
  requestId: string;
  database: 'not_configured' | 'reachable' | 'unavailable';
  objectStorage: 'configured' | 'reachable' | 'unavailable';
};

export class HealthService {
  getHealth(requestId: string): HealthResponse {
    return {
      status: 'ok',
      service: 'ecloset-api',
      timestamp: new Date().toISOString(),
      requestId,
      database: process.env.DATABASE_URL ? 'not_configured' : 'not_configured',
      objectStorage: hasObjectStorageConfig() ? 'configured' : 'unavailable',
    };
  }
}

function hasObjectStorageConfig(): boolean {
  return ['MINIO_ENDPOINT', 'MINIO_ACCESS_KEY', 'MINIO_SECRET_KEY', 'MINIO_BUCKET'].every((key) => Boolean(process.env[key]));
}
