import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { requestIdMiddleware } from '../src/common/request-id.middleware';
import { HealthModule } from '../src/health/health.module';

describe('GET /v1/health', () => {
  let app: INestApplication;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [HealthModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.use(requestIdMiddleware('x-request-id'));
    app.setGlobalPrefix('v1');
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  it('returns health status and echoes requestId', async () => {
    const response = await request(app.getHttpServer())
      .get('/v1/health')
      .set('x-request-id', 'e2e-request-id')
      .expect(200);

    expect(response.body).toMatchObject({
      status: 'ok',
      service: 'ecloset-api',
      requestId: 'e2e-request-id',
    });
  });
});
