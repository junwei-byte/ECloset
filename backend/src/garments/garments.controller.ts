import { Body, Controller, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CreateGarmentDto, UpdateGarmentDto } from './dto';
import { GarmentsService } from './garments.service';

@Controller('garments')
@UseGuards(JwtAuthGuard)
export class GarmentsController {
  constructor(private readonly garmentsService: GarmentsService) {}

  @Get('recent')
  listRecent(@CurrentUser() user: AuthenticatedUser) {
    return this.garmentsService.listRecent(user.id);
  }

  @Get(':garmentId')
  get(@CurrentUser() user: AuthenticatedUser, @Param('garmentId') garmentId: string) {
    return this.garmentsService.get(user.id, garmentId);
  }

  @Post()
  create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateGarmentDto) {
    return this.garmentsService.create(user.id, dto);
  }

  @Patch(':garmentId')
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('garmentId') garmentId: string,
    @Body() dto: UpdateGarmentDto,
  ) {
    return this.garmentsService.update(user.id, garmentId, dto);
  }

  @Post(':garmentId/archive')
  archive(@CurrentUser() user: AuthenticatedUser, @Param('garmentId') garmentId: string) {
    return this.garmentsService.archive(user.id, garmentId);
  }
}
