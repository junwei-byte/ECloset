export type ErrorResponse = {
  code: string;
  message: string;
  details: Record<string, unknown> | null;
  requestId: string;
};

export function createErrorResponse(input: ErrorResponse): ErrorResponse {
  return {
    code: input.code,
    message: input.message,
    details: input.details ?? null,
    requestId: input.requestId,
  };
}
