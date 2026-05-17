import { readFileSync } from 'node:fs';
import { createErrorResponse } from '../src/common/error-response';
import { validateConfig } from '../src/config/validate-config';

describe('configuration and error shape', () => {
  it('documents required environment variables in .env.example', () => {
    const envExample = readFileSync('../.env.example', 'utf8');

    for (const key of ['DATABASE_URL', 'API_PORT', 'REQUEST_ID_HEADER']) {
      expect(envExample).toContain(`${key}=`);
    }
  });

  it('validates required runtime configuration', () => {
    const config = validateConfig({
      DATABASE_URL: 'postgresql://example',
      API_PORT: '3000',
      REQUEST_ID_HEADER: 'x-request-id',
    });

    expect(config.REQUEST_ID_HEADER).toBe('x-request-id');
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
