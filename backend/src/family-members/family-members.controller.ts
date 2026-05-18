import { Body, Controller, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { SaveFamilyMemberDto } from './dto';
import { FamilyMembersService } from './family-members.service';

@Controller('family-members')
@UseGuards(JwtAuthGuard)
export class FamilyMembersController {
  constructor(private readonly familyMembersService: FamilyMembersService) {}

  @Get()
  list(@CurrentUser() user: AuthenticatedUser) {
    return this.familyMembersService.list(user.id);
  }

  @Post()
  create(@CurrentUser() user: AuthenticatedUser, @Body() dto: SaveFamilyMemberDto) {
    return this.familyMembersService.create(user.id, dto);
  }

  @Patch(':familyMemberId')
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('familyMemberId') familyMemberId: string,
    @Body() dto: SaveFamilyMemberDto,
  ) {
    return this.familyMembersService.update(user.id, familyMemberId, dto);
  }

  @Post(':familyMemberId/archive')
  archive(@CurrentUser() user: AuthenticatedUser, @Param('familyMemberId') familyMemberId: string) {
    return this.familyMembersService.archive(user.id, familyMemberId);
  }
}
