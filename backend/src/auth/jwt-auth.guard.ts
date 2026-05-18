import { CanActivate, ExecutionContext, Injectable, UnauthorizedException } from '@nestjs/common';
import type { Request } from 'express';
import { SessionService } from './session.service';
import type { AuthenticatedRequest } from './current-user.decorator';

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(private readonly sessionService: SessionService) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest & Request>();
    const header = request.headers.authorization;
    const token = parseBearerToken(header);
    request.user = this.sessionService.verifyAccessToken(token);
    return true;
  }
}

function parseBearerToken(header: string | undefined): string {
  if (!header) {
    throw new UnauthorizedException('Authorization header is required.');
  }
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    throw new UnauthorizedException('Bearer access token is required.');
  }
  return token;
}
