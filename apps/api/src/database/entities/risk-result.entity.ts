import { Column, CreateDateColumn, Entity, JoinColumn, OneToOne, PrimaryGeneratedColumn } from 'typeorm';
import { RiskLevel } from '../../common/types';
import { TriageSessionEntity } from './triage-session.entity';

@Entity('risk_results')
export class RiskResultEntity {
  @PrimaryGeneratedColumn('uuid')
  id: string;

  @Column({ type: 'uuid', unique: true })
  sessionId: string;

  @OneToOne(() => TriageSessionEntity, (session) => session.riskResult, { onDelete: 'CASCADE' })
  @JoinColumn({ name: 'sessionId' })
  session: TriageSessionEntity;

  @Column({ type: 'varchar' })
  riskLevel: RiskLevel;

  @Column({ type: 'int' })
  score: number;

  @Column({ type: 'float' })
  confidence: number;

  @Column({ type: 'jsonb' })
  reasons: string[];

  @Column({ type: 'text' })
  disclaimer: string;

  @Column({ type: 'jsonb' })
  features: Record<string, unknown>;

  @CreateDateColumn()
  createdAt: Date;
}
