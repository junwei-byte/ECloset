import { Body, Controller, Get, Param, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { ListGarmentStateHistoryQueryDto, TransitionGarmentStateDto } from './dto';
import { StateTransitionsService } from './state-transitions.service';

@Controller('garments/:garmentId')
@UseGuards(JwtAuthGuard)
export class StateTransitionsController {
  constructor(private readonly stateTransitionsService: StateTransitionsService) {}

  @Post('commands/state-transition')
  transitionGarmentState(
    @CurrentUser() user: AuthenticatedUser,
    @Param('garmentId') garmentId: string,
    @Body() dto: TransitionGarmentStateDto,
  ) {
    return this.stateTransitionsService.transitionGarmentState(user.id, garmentId, dto);
  }

  @Get('state-history')
  listGarmentStateHistory(
    @CurrentUser() user: AuthenticatedUser,
    @Param('garmentId') garmentId: string,
    @Query() query: ListGarmentStateHistoryQueryDto,
  ) {
    return this.stateTransitionsService.listGarmentStateHistory(user.id, garmentId, query);
  }
}
