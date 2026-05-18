import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { PrismaModule } from '../prisma/prisma.module';
import { HouseholdsController } from './households.controller';
import { HouseholdsService } from './households.service';
import { PermissionsService } from './permissions.service';

@Module({
  imports: [AuthModule, PrismaModule],
  controllers: [HouseholdsController],
  providers: [HouseholdsService, PermissionsService],
  exports: [HouseholdsService, PermissionsService],
})
export class HouseholdsModule {}
