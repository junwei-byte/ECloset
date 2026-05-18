import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { HouseholdsModule } from '../households/households.module';
import { PrismaModule } from '../prisma/prisma.module';
import { BootstrapController } from './bootstrap.controller';
import { BootstrapService } from './bootstrap.service';

@Module({
  imports: [AuthModule, HouseholdsModule, PrismaModule],
  controllers: [BootstrapController],
  providers: [BootstrapService],
})
export class SyncModule {}
