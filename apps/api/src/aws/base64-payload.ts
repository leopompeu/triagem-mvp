export function decodeBase64Payload(payload: string): Buffer {
  const normalized = payload.includes(',') ? payload.split(',', 2)[1] : payload;
  return Buffer.from(normalized, 'base64');
}
