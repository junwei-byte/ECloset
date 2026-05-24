import { Controller, Get, Param, Post, Res, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import type { UploadedImageFile } from './dto';
import { ImagesService } from './images.service';

@Controller()
@UseGuards(JwtAuthGuard)
export class ImagesController {
  constructor(private readonly imagesService: ImagesService) {}

  @Get('garments/:garmentId/images')
  listGarmentImages(@CurrentUser() user: AuthenticatedUser, @Param('garmentId') garmentId: string) {
    return this.imagesService.listGarmentImages(user.id, garmentId);
  }

  @Post('garments/:garmentId/images')
  @UseInterceptors(FileInterceptor('file'))
  uploadGarmentImage(
    @CurrentUser() user: AuthenticatedUser,
    @Param('garmentId') garmentId: string,
    @UploadedFile() file: UploadedImageFile,
  ) {
    return this.imagesService.uploadGarmentImage(user.id, garmentId, file);
  }

  @Post('images/:imageId/archive')
  archiveGarmentImage(@CurrentUser() user: AuthenticatedUser, @Param('imageId') imageId: string) {
    return this.imagesService.archiveGarmentImage(user.id, imageId);
  }

  @Get('images/:imageId/content')
  async readGarmentImage(
    @CurrentUser() user: AuthenticatedUser,
    @Param('imageId') imageId: string,
    @Res() response: Response,
  ) {
    const image = await this.imagesService.readGarmentImage(user.id, imageId);
    response.type(image.contentType).send(image.buffer);
  }

  @Post('images/:imageId/primary')
  setPrimaryGarmentImage(@CurrentUser() user: AuthenticatedUser, @Param('imageId') imageId: string) {
    return this.imagesService.setPrimaryGarmentImage(user.id, imageId);
  }
}
