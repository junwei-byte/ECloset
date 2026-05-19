import { ExecutionContext, UnauthorizedException } from '@nestjs/common';
import { JwtAuthGuard } from './jwt-auth.guard';
import { signAccessToken } from './session.service';

describe('JwtAuthGuard', () => {
  it('rejects requests without bearer token', () => {
    const guard = new JwtAuthGuard({ verifyAccessToken: jest.fn() } as never);

    expect(() => guard.canActivate(contextWithAuthorization(undefined))).toThrow(UnauthorizedException);
  });

  it('attaches authenticated user from access token', () => {
    const token = signAccessToken({ sub: 'user-1', exp: Date.now() + 60_000 });
    const guard = new JwtAuthGuard({
      verifyAccessToken: jest.fn(() => ({ id: 'user-1', displayName: null, email: null })),
    } as never);
    const context = contextWithAuthorization(`Bearer ${token}`);

    expect(guard.canActivate(context)).toBe(true);
    expect(context.request.user.id).toBe('user-1');
  });
});

function contextWithAuthorization(authorization: string | undefined): ExecutionContext & { request: any } {
  const request = {
    headers: {
      authorization,
    },
  };

  return {
    request,
    switchToHttp: () => ({
      getRequest: () => request,
    }),
  } as unknown as ExecutionContext & { request: any };
}
