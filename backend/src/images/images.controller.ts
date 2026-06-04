import {
  Body,
  Controller,
  ForbiddenException,
  Get,
  Headers,
  Param,
  Post,
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Response } from 'express';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import type { ConfirmImageUploadRequest, CreateImageUploadIntentRequest, UploadedImageFile } from './dto';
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

  @Post('garments/:garmentId/images/upload-intents')
  createUploadIntent(
    @CurrentUser() user: AuthenticatedUser,
    @Param('garmentId') garmentId: string,
    @Body() request: CreateImageUploadIntentRequest,
  ) {
    return this.imagesService.createUploadIntent(user.id, garmentId, request);
  }

  @Post('images/cleanup-pending-uploads')
  cleanupPendingUploads(@Headers('x-internal-api-token') internalToken?: string) {
    const expectedToken = process.env.INTERNAL_API_TOKEN;
    if (!expectedToken || internalToken !== expectedToken) {
      throw new ForbiddenException({
        code: 'cleanup_not_allowed',
        message: 'Cleanup endpoint is restricted.',
        details: null,
      });
    }
    return this.imagesService.cleanupPendingUploads();
  }

  @Post('images/:imageId/confirm-upload')
  confirmUpload(
    @CurrentUser() user: AuthenticatedUser,
    @Param('imageId') imageId: string,
    @Body() _request: ConfirmImageUploadRequest,
  ) {
    return this.imagesService.confirmUpload(user.id, imageId);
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

  @Post('images/:imageId/read-access')
  createReadAccess(@CurrentUser() user: AuthenticatedUser, @Param('imageId') imageId: string) {
    return this.imagesService.createReadAccess(user.id, imageId);
  }

  @Post('images/:imageId/primary')
  setPrimaryGarmentImage(@CurrentUser() user: AuthenticatedUser, @Param('imageId') imageId: string) {
    return this.imagesService.setPrimaryGarmentImage(user.id, imageId);
  }
}
