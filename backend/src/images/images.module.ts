import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { HouseholdsModule } from '../households/households.module';
import { PrismaModule } from '../prisma/prisma.module';
import { ImageStorageService } from './image-storage.service';
import { ImagesController } from './images.controller';
import { ImagesService } from './images.service';

@Module({
  imports: [AuthModule, HouseholdsModule, PrismaModule],
  controllers: [ImagesController],
  providers: [ImagesService, ImageStorageService],
  exports: [ImagesService],
})
export class ImagesModule {}
