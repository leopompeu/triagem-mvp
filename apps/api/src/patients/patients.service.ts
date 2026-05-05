import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { PatientEntity } from '../database/entities/patient.entity';

@Injectable()
export class PatientsService {
  constructor(
    @InjectRepository(PatientEntity)
    private readonly patients: Repository<PatientEntity>,
  ) {}

  async findOrCreate(externalFaceId: string, displayName?: string): Promise<PatientEntity> {
    const existing = await this.patients.findOne({ where: { externalFaceId } });
    if (existing) return existing;

    return this.patients.save(
      this.patients.create({
        externalFaceId,
        displayName,
        metadata: {},
      }),
    );
  }
}
