import { Injectable, UnauthorizedException } from '@nestjs/common';

export type AppleIdentity = {
  providerSubject: string;
  email: string | null;
};

@Injectable()
export class AppleIdentityVerifier {
  async verify(identityToken: string): Promise<AppleIdentity> {
    if (!identityToken.trim()) {
      throw new UnauthorizedException('Apple identity token is required.');
    }

    const decoded = decodeUnsignedJwt(identityToken);
    const subject = decoded.sub;

    if (typeof subject === 'string' && subject.length > 0) {
      return {
        providerSubject: subject,
        email: typeof decoded.email === 'string' ? decoded.email : null,
      };
    }

    if (process.env.NODE_ENV !== 'production' && identityToken.startsWith('test-apple-sub:')) {
      return {
        providerSubject: identityToken.slice('test-apple-sub:'.length),
        email: null,
      };
    }

    throw new UnauthorizedException('Apple identity token is invalid.');
  }
}

function decodeUnsignedJwt(token: string): Record<string, unknown> {
  const [, payload] = token.split('.');
  if (!payload) {
    return {};
  }

  try {
    return JSON.parse(Buffer.from(payload, 'base64url').toString('utf8')) as Record<string, unknown>;
  } catch {
    return {};
  }
}
