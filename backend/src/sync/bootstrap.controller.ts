import { Controller, Get, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { BootstrapService } from './bootstrap.service';

@Controller('sync')
@UseGuards(JwtAuthGuard)
export class BootstrapController {
  constructor(private readonly bootstrapService: BootstrapService) {}

  @Get('bootstrap')
  getBootstrap(@CurrentUser() user: AuthenticatedUser) {
    return this.bootstrapService.getBootstrap(user.id);
  }
}
