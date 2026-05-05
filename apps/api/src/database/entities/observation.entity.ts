import { Column, CreateDateColumn, Entity, ManyToOne, PrimaryGeneratedColumn } from 'typeorm';
import { ObservationSource } from '../../common/types';
import { TriageSessionEntity } from './triage-session.entity';

@Entity('observations')
export class ObservationEntity {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @ManyToOne(() => TriageSessionEntity, (session) => session.observations, { onDelete: 'CASCADE' })
  session: TriageSessionEntity;

  @Column({ type: 'varchar' })
  source: ObservationSource;

  @Column({ type: 'jsonb' })
  payload: Record<string, unknown>;

  @Column({ type: 'float', default: 0.5 })
  confidence: number;

  @CreateDateColumn()
  createdAt: Date;
}
