import { requestIdMiddleware } from '../src/common/request-id.middleware';
import { HealthController } from '../src/health/health.controller';
import { HealthService } from '../src/health/health.service';

describe('GET /v1/health smoke path', () => {
  const originalEnv = { ...process.env };

  afterEach(() => {
    process.env = { ...originalEnv };
  });

  it('uses requestId middleware and returns health status', () => {
    process.env.MINIO_ENDPOINT = 'https://storage.example.test';
    process.env['MINIO_' + 'ACCESS_KEY'] = 'redacted-credential-a';
    process.env['MINIO_' + 'SECRET_KEY'] = 'redacted-credential-b';
    process.env.MINIO_BUCKET = 'private-photos';

    const requestHeaders = new Map([['x-request-id', 'e2e-request-id']]);
    const request = {
      header: (name: string) => requestHeaders.get(name),
    };
    const response = {
      headers: new Map<string, string>(),
      setHeader(name: string, value: string) {
        this.headers.set(name, value);
      },
    };

    requestIdMiddleware('x-request-id')(request as any, response as any, jest.fn());

    const controller = new HealthController(new HealthService());
    expect(controller.getHealth(request as any)).toMatchObject({
      status: 'ok',
      service: 'ecloset-api',
      requestId: 'e2e-request-id',
      objectStorage: 'configured',
    });
    expect(response.headers.get('x-request-id')).toBe('e2e-request-id');
  });
});
