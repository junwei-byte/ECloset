import { HealthService } from './health.service';

describe('HealthService', () => {
  it('returns the health response shape with requestId', () => {
    const service = new HealthService();
    const result = service.getHealth('test-request-id');

    expect(result).toMatchObject({
      status: 'ok',
      service: 'ecloset-api',
      requestId: 'test-request-id',
      database: 'not_configured',
    });
    expect(Date.parse(result.timestamp)).not.toBeNaN();
  });
});
