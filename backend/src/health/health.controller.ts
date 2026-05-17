import { Controller, Get, Req } from '@nestjs/common';
import type { Request } from 'express';
import { getRequestId } from '../common/request-id.middleware';
import { HealthService } from './health.service';

@Controller('health')
export class HealthController {
  constructor(private readonly healthService: HealthService) {}

  @Get()
  getHealth(@Req() request: Request) {
    return this.healthService.getHealth(getRequestId(request));
  }
}
