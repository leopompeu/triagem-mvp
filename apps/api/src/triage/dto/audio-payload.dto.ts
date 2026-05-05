import { IsNumber, IsOptional, IsString } from 'class-validator';

export class AudioPayloadDto {
  @IsString()
  sessionId: string;

  @IsString()
  audioBase64: string;

  @IsNumber()
  timestampMs: number;

  @IsOptional()
  @IsString()
  mimeType?: string;
}
