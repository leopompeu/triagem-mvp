import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { BullModule } from '@nestjs/bullmq';
import { TypeOrmModule } from '@nestjs/typeorm';
import { HealthController } from './health.controller';
import { PatientEntity } from './database/entities/patient.entity';
import { TriageSessionEntity } from './database/entities/triage-session.entity';
import { ObservationEntity } from './database/entities/observation.entity';
import { RiskResultEntity } from './database/entities/risk-result.entity';
import { RiskEngineModule } from './risk-engine/risk-engine.module';
import { TriageModule } from './triage/triage.module';
import { AiClientModule } from './ai-client/ai-client.module';
import { AwsModule } from './aws/aws.module';
import { PatientsModule } from './patients/patients.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    TypeOrmModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        type: 'postgres',
        host: config.get<string>('DATABASE_HOST', 'localhost'),
        port: config.get<number>('DATABASE_PORT', 5432),
        username: config.get<string>('DATABASE_USER', 'triage'),
        password: config.get<string>('DATABASE_PASSWORD', 'triage'),
        database: config.get<string>('DATABASE_NAME', 'triage'),
        entities: [PatientEntity, TriageSessionEntity, ObservationEntity, RiskResultEntity],
        synchronize: config.get<string>('NODE_ENV') !== 'production',
        logging: config.get<string>('NODE_ENV') !== 'production',
      }),
    }),
    BullModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        connection: {
          host: config.get<string>('REDIS_HOST', 'localhost'),
          port: config.get<number>('REDIS_PORT', 6379),
        },
      }),
    }),
    RiskEngineModule,
    AiClientModule,
    AwsModule,
    PatientsModule,
    TriageModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}
