import type { NextFunction, Request, Response } from 'express';
import { randomUUID } from 'node:crypto';

export const REQUEST_ID_PROPERTY = 'requestId';

export function requestIdMiddleware(headerName = 'x-request-id') {
  return (request: Request, response: Response, next: NextFunction) => {
    const incoming = request.header(headerName);
    const requestId = incoming && incoming.trim().length > 0 ? incoming : randomUUID();

    Reflect.set(request, REQUEST_ID_PROPERTY, requestId);
    response.setHeader(headerName, requestId);
    next();
  };
}

export function getRequestId(request: Request): string {
  return String(Reflect.get(request, REQUEST_ID_PROPERTY) ?? '');
}
