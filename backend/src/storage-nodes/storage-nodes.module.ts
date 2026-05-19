import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { HouseholdsModule } from '../households/households.module';
import { PrismaModule } from '../prisma/prisma.module';
import { StorageNodesController } from './storage-nodes.controller';
import { StorageNodesService } from './storage-nodes.service';

@Module({
  imports: [AuthModule, HouseholdsModule, PrismaModule],
  controllers: [StorageNodesController],
  providers: [StorageNodesService],
  exports: [StorageNodesService],
})
export class StorageNodesModule {}
