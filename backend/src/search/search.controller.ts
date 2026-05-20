import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { SearchGarmentsQueryDto } from './dto';
import { SearchService } from './search.service';

@Controller('search')
@UseGuards(JwtAuthGuard)
export class SearchController {
  constructor(private readonly searchService: SearchService) {}

  @Get('garments')
  searchGarments(@CurrentUser() user: AuthenticatedUser, @Query() query: SearchGarmentsQueryDto) {
    return this.searchService.searchGarments(user.id, query);
  }
}
