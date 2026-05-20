import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { HouseholdsModule } from '../households/households.module';
import { PrismaModule } from '../prisma/prisma.module';
import { StateTransitionsController } from './state-transitions.controller';
import { StateTransitionsService } from './state-transitions.service';

@Module({
  imports: [AuthModule, HouseholdsModule, PrismaModule],
  controllers: [StateTransitionsController],
  providers: [StateTransitionsService],
  exports: [StateTransitionsService],
})
export class StateTransitionsModule {}
