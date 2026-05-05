import { IsOptional, IsString } from 'class-validator';

export class StartTriageDto {
  @IsOptional()
  @IsString()
  faceImageBase64?: string;

  @IsOptional()
  @IsString()
  displayName?: string;
}
