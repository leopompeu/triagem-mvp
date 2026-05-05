import { IsArray, IsNumber, IsString, Max, Min, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';

class PerfusionSampleDto {
  @IsNumber()
  timestampMs: number;

  @IsNumber()
  @Min(0)
  @Max(255)
  red: number;

  @IsNumber()
  @Min(0)
  @Max(255)
  green: number;

  @IsNumber()
  @Min(0)
  @Max(255)
  blue: number;
}

export class PerfusionTestDto {
  @IsString()
  sessionId: string;

  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => PerfusionSampleDto)
  samples: PerfusionSampleDto[];
}
