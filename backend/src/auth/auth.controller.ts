import { Body, Controller, Get, HttpCode, Post, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { AuthService } from './auth.service';
import { CurrentUser } from './current-user.decorator';
import { AppleSignInDto, RefreshSessionDto, SignOutDto, type AuthenticatedUser } from './dto';
import { JwtAuthGuard } from './jwt-auth.guard';

@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('apple')
  signInWithApple(@Body() dto: AppleSignInDto) {
    return this.authService.signInWithApple(dto);
  }

  @Post('refresh')
  refresh(@Body() dto: RefreshSessionDto) {
    return this.authService.refresh(dto.refreshToken, dto.deviceLabel);
  }

  @Post('sign-out')
  @UseGuards(JwtAuthGuard)
  @HttpCode(204)
  async signOut(@Body() dto: SignOutDto): Promise<void> {
    await this.authService.signOut(dto.refreshToken);
  }

  @Get('session')
  @UseGuards(JwtAuthGuard)
  getSession(@CurrentUser() user: AuthenticatedUser, @Req() _request: Request) {
    return this.authService.getSession(user.id);
  }
}
