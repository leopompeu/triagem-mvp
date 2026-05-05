import { Module } from '@nestjs/common';
import { BullModule } from '@nestjs/bullmq';
import { TypeOrmModule } from '@nestjs/typeorm';
import { TRIAGE_QUEUE } from '../common/constants';
import { ObservationEntity } from '../database/entities/observation.entity';
import { RiskResultEntity } from '../database/entities/risk-result.entity';
import { TriageSessionEntity } from '../database/entities/triage-session.entity';
import { AiClientModule } from '../ai-client/ai-client.module';
import { AwsModule } from '../aws/aws.module';
import { PatientsModule } from '../patients/patients.module';
import { RealtimeModule } from '../realtime/realtime.module';
import { RiskEngineModule } from '../risk-engine/risk-engine.module';
import { TriageAnalysisProcessor } from '../queue/triage-analysis.processor';
import { TriageQueueService } from '../queue/triage-queue.service';
import { TriageGateway } from './triage.gateway';
import { TriageService } from './triage.service';

@Module({
  imports: [
    TypeOrmModule.forFeature([TriageSessionEntity, ObservationEntity, RiskResultEntity]),
    BullModule.registerQueue({ name: TRIAGE_QUEUE }),
    AiClientModule,
    AwsModule,
    PatientsModule,
    RealtimeModule,
    RiskEngineModule,
  ],
  providers: [TriageService, TriageGateway, TriageQueueService, TriageAnalysisProcessor],
})
export class TriageModule {}
