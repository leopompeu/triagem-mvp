import { Column, CreateDateColumn, Entity, ManyToOne, OneToMany, OneToOne, PrimaryGeneratedColumn, UpdateDateColumn } from 'typeorm';
import { PatientEntity } from './patient.entity';
import { ObservationEntity } from './observation.entity';
import { RiskResultEntity } from './risk-result.entity';

export type TriageSessionStatus = 'created' | 'capturing' | 'analyzing' | 'completed' | 'failed';

@Entity('triage_sessions')
export class TriageSessionEntity {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'varchar', default: 'created' })
  status: TriageSessionStatus;

  @ManyToOne(() => PatientEntity, (patient) => patient.sessions, { nullable: true, eager: true })
  patient?: PatientEntity;

  @Column({ nullable: true })
  socketId?: string;

  @OneToMany(() => ObservationEntity, (observation) => observation.session)
  observations: ObservationEntity[];

  @OneToOne(() => RiskResultEntity, (riskResult) => riskResult.session)
  riskResult?: RiskResultEntity;

  @CreateDateColumn()
  createdAt: Date;

  @UpdateDateColumn()
  updatedAt: Date;
}
