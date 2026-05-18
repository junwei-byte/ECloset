import { Body, Controller, Get, Post, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CreateHouseholdDto, JoinHouseholdDto } from './dto';
import { HouseholdsService } from './households.service';

@Controller('households')
@UseGuards(JwtAuthGuard)
export class HouseholdsController {
  constructor(private readonly householdsService: HouseholdsService) {}

  @Post()
  createHousehold(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateHouseholdDto) {
    return this.householdsService.createHousehold(user.id, dto);
  }

  @Get('current')
  getCurrentHousehold(@CurrentUser() user: AuthenticatedUser) {
    return this.householdsService.getCurrentHousehold(user.id);
  }

  @Post('current/invitations')
  createInvitation(@CurrentUser() user: AuthenticatedUser) {
    return this.householdsService.createInvitation(user.id);
  }

  @Post('join')
  joinHousehold(@CurrentUser() user: AuthenticatedUser, @Body() dto: JoinHouseholdDto) {
    return this.householdsService.joinHousehold(user.id, dto);
  }
}
