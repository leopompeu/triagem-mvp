import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { PatientEntity } from '../database/entities/patient.entity';
import { PatientsService } from './patients.service';

@Module({
  imports: [TypeOrmModule.forFeature([PatientEntity])],
  providers: [PatientsService],
  exports: [PatientsService],
})
export class PatientsModule {}
