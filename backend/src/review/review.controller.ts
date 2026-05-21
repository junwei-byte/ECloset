import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { ListReviewGarmentsQueryDto } from './dto';
import { ReviewService } from './review.service';

@Controller('review')
@UseGuards(JwtAuthGuard)
export class ReviewController {
  constructor(private readonly reviewService: ReviewService) {}

  @Get('members')
  listMembers(@CurrentUser() user: AuthenticatedUser) {
    return this.reviewService.listMembers(user.id);
  }

  @Get('members/:familyMemberId/garments')
  listMemberGarments(
    @CurrentUser() user: AuthenticatedUser,
    @Param('familyMemberId') familyMemberId: string,
    @Query() query: ListReviewGarmentsQueryDto,
  ) {
    return this.reviewService.listMemberGarments(user.id, familyMemberId, query);
  }
}
