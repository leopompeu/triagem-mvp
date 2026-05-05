import { IsArray, IsIn, IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';
import { ConsciousnessState } from '../../common/types';

export class PatientInputDto {
  @IsString()
  sessionId: string;

  @IsNumber()
  @Min(0)
  @Max(10)
  painLevel: number;

  @IsString()
  chiefComplaint: string;

  @IsString()
  evolutionTime: string;

  @IsString()
  painLocation: string;

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  painLocations?: string[];

  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  relevantHistory?: string[];

  @IsOptional()
  @IsNumber()
  glucoseMgDl?: number;

  @IsOptional()
  @IsIn(['alert', 'drowsy', 'altered', 'unknown'])
  consciousness?: ConsciousnessState;
}
