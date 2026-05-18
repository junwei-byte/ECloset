import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module';
import { AppleIdentityVerifier } from './apple-identity-verifier';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { JwtAuthGuard } from './jwt-auth.guard';
import { SessionService } from './session.service';

@Module({
  imports: [PrismaModule],
  controllers: [AuthController],
  providers: [AppleIdentityVerifier, AuthService, SessionService, JwtAuthGuard],
  exports: [JwtAuthGuard, SessionService, AuthService],
})
export class AuthModule {}
