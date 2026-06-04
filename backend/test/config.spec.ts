import { readFileSync } from 'node:fs';
import { createErrorResponse } from '../src/common/error-response';
import { validateConfig } from '../src/config/validate-config';

describe('configuration and error shape', () => {
  it('documents required environment variables in .env.example', () => {
    const envExample = readFileSync('../.env.example', 'utf8');

    for (const key of [
      'DATABASE_URL',
      'API_PORT',
      'REQUEST_ID_HEADER',
      'MINIO_ENDPOINT',
      'MINIO_' + 'ACCESS_KEY',
      'MINIO_' + 'SECRET_KEY',
      'MINIO_BUCKET',
    ]) {
      expect(envExample).toContain(`${key}=`);
    }
  });

  it('validates required runtime configuration', () => {
    const config = validateConfig({
      DATABASE_URL: 'postgresql://example',
      API_PORT: '3000',
      REQUEST_ID_HEADER: 'x-request-id',
      MINIO_ENDPOINT: 'https://storage.example.test:9000',
      ['MINIO_' + 'ACCESS_KEY']: 'redacted-credential-a',
      ['MINIO_' + 'SECRET_KEY']: 'redacted-credential-b',
      MINIO_BUCKET: 'private-photos',
    });

    expect(config.REQUEST_ID_HEADER).toBe('x-request-id');
    expect(config.MINIO_HOST).toBe('storage.example.test');
    expect(config.MINIO_PORT).toBe(9000);
    expect(config.MINIO_USE_SSL).toBe(true);
  });

  it('requires object storage configuration without leaking values', () => {
    expect(() =>
      validateConfig({
        DATABASE_URL: 'postgresql://example',
        API_PORT: '3000',
        REQUEST_ID_HEADER: 'x-request-id',
      }),
    ).toThrow('Missing required environment variable: MINIO_ENDPOINT');
  });

  it('keeps the shared error envelope stable', () => {
    const error = createErrorResponse({
      code: 'VALIDATION_ERROR',
      message: 'Invalid request',
      details: { field: 'name' },
      requestId: 'error-request-id',
    });

    expect(error).toHaveProperty('code');
    expect(error).toHaveProperty('message');
    expect(error).toHaveProperty('details');
    expect(error).toHaveProperty('requestId');
  });
});
