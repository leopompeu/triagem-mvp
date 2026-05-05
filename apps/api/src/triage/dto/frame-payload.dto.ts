import { IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';

export class FramePayloadDto {
  @IsString()
  sessionId: string;

  @IsString()
  frameBase64: string;

  @IsNumber()
  timestampMs: number;

  @IsOptional()
  @IsNumber()
  @Min(0)
  @Max(1)
  quality?: number;
}
