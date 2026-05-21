import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { AuthModule } from './auth/auth.module';
import { HealthModule } from './health/health.module';
import { HouseholdsModule } from './households/households.module';
import { FamilyMembersModule } from './family-members/family-members.module';
import { StorageNodesModule } from './storage-nodes/storage-nodes.module';
import { GarmentsModule } from './garments/garments.module';
import { ImagesModule } from './images/images.module';
import { SearchModule } from './search/search.module';
import { ReviewModule } from './review/review.module';
import { StateTransitionsModule } from './state-transitions/state-transitions.module';
import { SyncModule } from './sync/sync.module';
import { DictionariesModule } from './dictionaries/dictionaries.module';
import { PrismaModule } from './prisma/prisma.module';
import { validateConfig } from './config/validate-config';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      validate: validateConfig,
    }),
    PrismaModule,
    HealthModule,
    AuthModule,
    HouseholdsModule,
    FamilyMembersModule,
    StorageNodesModule,
    GarmentsModule,
    ImagesModule,
    SearchModule,
    ReviewModule,
    StateTransitionsModule,
    SyncModule,
    DictionariesModule,
  ],
})
export class AppModule {}
