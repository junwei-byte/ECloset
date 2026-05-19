import { Body, Controller, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../auth/current-user.decorator';
import type { AuthenticatedUser } from '../auth/dto';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CreateStorageNodeDto, MoveStorageNodeDto, UpdateStorageNodeDto } from './dto';
import { StorageNodesService } from './storage-nodes.service';

@Controller('storage-nodes')
@UseGuards(JwtAuthGuard)
export class StorageNodesController {
  constructor(private readonly storageNodesService: StorageNodesService) {}

  @Get()
  list(@CurrentUser() user: AuthenticatedUser) {
    return this.storageNodesService.list(user.id);
  }

  @Post()
  create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateStorageNodeDto) {
    return this.storageNodesService.create(user.id, dto);
  }

  @Patch(':storageNodeId')
  update(
    @CurrentUser() user: AuthenticatedUser,
    @Param('storageNodeId') storageNodeId: string,
    @Body() dto: UpdateStorageNodeDto,
  ) {
    return this.storageNodesService.update(user.id, storageNodeId, dto);
  }

  @Post(':storageNodeId/commands/move')
  move(
    @CurrentUser() user: AuthenticatedUser,
    @Param('storageNodeId') storageNodeId: string,
    @Body() dto: MoveStorageNodeDto,
  ) {
    return this.storageNodesService.move(user.id, storageNodeId, dto);
  }

  @Post(':storageNodeId/archive')
  archive(@CurrentUser() user: AuthenticatedUser, @Param('storageNodeId') storageNodeId: string) {
    return this.storageNodesService.archive(user.id, storageNodeId);
  }

  @Get(':storageNodeId/garments')
  listDirectGarments(@CurrentUser() user: AuthenticatedUser, @Param('storageNodeId') storageNodeId: string) {
    return this.storageNodesService.listDirectGarments(user.id, storageNodeId);
  }
}
