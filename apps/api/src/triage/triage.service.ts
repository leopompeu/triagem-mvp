import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { TRIAGE_EVENTS } from '../common/constants';
import { ObservationEntity } from '../database/entities/observation.entity';
import { RiskResultEntity } from '../database/entities/risk-result.entity';
import { TriageSessionEntity } from '../database/entities/triage-session.entity';
import { AiClientService } from '../ai-client/ai-client.service';
import { RekognitionService } from '../aws/rekognition.service';
import { S3StorageService } from '../aws/s3-storage.service';
import { TranscriptionService } from '../aws/transcription.service';
import { PatientsService } from '../patients/patients.service';
import { RealtimePublisher } from '../realtime/realtime-publisher.service';
import { RiskEngineService, RiskFeatures } from '../risk-engine/risk-engine.service';
import { TriageJobPayload, TriageQueueService } from '../queue/triage-queue.service';
import { AggregatedTriageFeatures } from './dto/aggregated-triage-features.dto';
import { AudioPayloadDto } from './dto/audio-payload.dto';
import { FramePayloadDto } from './dto/frame-payload.dto';
import { PatientInputDto } from './dto/patient-input.dto';
import { PerfusionTestDto } from './dto/perfusion-test.dto';
import { StartTriageDto } from './dto/start-triage.dto';

@Injectable()
export class TriageService {
  private readonly logger = new Logger(TriageService.name);
  private readonly features = new Map<string, AggregatedTriageFeatures>();

  constructor(
    @InjectRepository(TriageSessionEntity)
    private readonly sessions: Repository<TriageSessionEntity>,
    @InjectRepository(ObservationEntity)
    private readonly observations: Repository<ObservationEntity>,
    @InjectRepository(RiskResultEntity)
    private readonly riskResults: Repository<RiskResultEntity>,
    private readonly patients: PatientsService,
    private readonly rekognition: RekognitionService,
    private readonly s3: S3StorageService,
    private readonly transcription: TranscriptionService,
    private readonly queue: TriageQueueService,
    private readonly ai: AiClientService,
    private readonly riskEngine: RiskEngineService,
    private readonly realtime: RealtimePublisher,
  ) {}

  async start(dto: StartTriageDto, socketId: string) {
    this.logger.log({ message: 'Starting triage session', socketId, hasFaceImage: Boolean(dto.faceImageBase64) });
    const identity = await this.rekognition.identifyOrCreate(dto.faceImageBase64);
    const patient = await this.patients.findOrCreate(identity.patientExternalFaceId, dto.displayName);
    const session = await this.sessions.save(
      this.sessions.create({
        status: 'capturing',
        socketId,
        patient,
      }),
    );

    this.features.set(session.id, { featureConfidence: [identity.confidence] });
    this.realtime.registerSession(session.id, socketId);
    this.realtime.emitStatus(session.id, 'Sessão iniciada.', {
      patientId: patient.id,
      isNewPatient: identity.isNewPatient,
      identificationConfidence: identity.confidence,
    });
    this.logger.log({ message: 'Triage session started', sessionId: session.id, patientId: patient.id, socketId });

    return {
      event: TRIAGE_EVENTS.START,
      sessionId: session.id,
      patientId: patient.id,
      identification: identity,
    };
  }

  async ingestFrame(dto: FramePayloadDto) {
    this.logger.log({ message: 'Ingesting frame', sessionId: dto.sessionId, payloadLength: dto.frameBase64.length });
    await this.ensureSession(dto.sessionId);
    const ref = await this.s3.putObject(`sessions/${dto.sessionId}/frames`, dto.frameBase64, 'image/jpeg');
    this.logger.log({ message: 'Frame stored in S3', sessionId: dto.sessionId, bucket: ref.bucket, key: ref.key });
    await this.saveObservation(dto.sessionId, 'video', { ...dto, frameBase64: undefined, storage: ref }, dto.quality ?? 0.5);
    await this.queue.enqueue({ type: 'frame', payload: dto });
    this.realtime.emitStatus(dto.sessionId, 'Imagem recebida para análise.');
  }

  async ingestAudio(dto: AudioPayloadDto) {
    this.logger.log({
      message: 'Ingesting audio',
      sessionId: dto.sessionId,
      mimeType: dto.mimeType,
      payloadLength: dto.audioBase64.length,
    });
    await this.ensureSession(dto.sessionId);
    const ref = await this.s3.putObject(
      `sessions/${dto.sessionId}/audio`,
      dto.audioBase64,
      dto.mimeType ?? 'audio/webm',
    );
    this.logger.log({ message: 'Audio stored in S3', sessionId: dto.sessionId, bucket: ref.bucket, key: ref.key });
    const transcription = await this.transcription.startTranscription(ref.url, dto.mimeType ?? 'audio/webm');
    this.logger.log({ message: 'Transcription job started', sessionId: dto.sessionId, jobName: transcription.jobName });
    const aggregate = this.getFeatures(dto.sessionId);
    aggregate.audioSampleStatus = 'Amostra de áudio recebida e enviada para transcrição.';
    aggregate.audioTranscriptionJobName = transcription.jobName;
    await this.saveObservation(
      dto.sessionId,
      'audio',
      { ...dto, audioBase64: undefined, storage: ref, transcription },
      0.5,
    );
    await this.queue.enqueue({ type: 'audio', payload: { ...dto, transcriptionJobName: transcription.jobName } });
    this.realtime.emitStatus(dto.sessionId, 'Áudio recebido para análise.');
  }

  async ingestPatientInput(dto: PatientInputDto) {
    this.logger.log({ message: 'Ingesting patient input', sessionId: dto.sessionId, painLevel: dto.painLevel });
    await this.ensureSession(dto.sessionId);
    const aggregate = this.getFeatures(dto.sessionId);
    aggregate.painLevel = dto.painLevel;
    aggregate.consciousness = dto.consciousness ?? 'unknown';
    aggregate.glucoseMgDl = dto.glucoseMgDl;
    aggregate.chiefComplaint = dto.chiefComplaint;
    aggregate.evolutionTime = dto.evolutionTime;
    aggregate.relevantHistory = dto.relevantHistory;
    aggregate.painLocation = dto.painLocation;
    aggregate.painLocations = dto.painLocations ?? (dto.painLocation ? [dto.painLocation] : []);
    aggregate.featureConfidence.push(0.95);

    await this.saveObservation(dto.sessionId, 'patient_input', dto, 0.95);
    await this.publishRisk(dto.sessionId);
  }

  async ingestPerfusion(dto: PerfusionTestDto) {
    this.logger.log({ message: 'Ingesting perfusion test', sessionId: dto.sessionId, sampleCount: dto.samples.length });
    await this.ensureSession(dto.sessionId);
    await this.saveObservation(dto.sessionId, 'perfusion', { sampleCount: dto.samples.length }, 0.45);
    this.realtime.emitStatus(dto.sessionId, 'Teste de perfusão recebido para análise.');
    await this.processPerfusionAnalysis(dto);
  }

  async processAnalysisJob(job: TriageJobPayload) {
    try {
      if (job.type === 'frame') {
        const result = await this.ai.analyzeFrame(job.payload);
        const aggregate = this.getFeatures(job.payload.sessionId);
        aggregate.heartRate = result.heartRate;
        aggregate.respiratoryRate = result.respiratoryRate;
        aggregate.spo2LowEstimated = result.spo2LowEstimated;
        aggregate.skinPerfusionProxy = result.skinPerfusionProxy;
        aggregate.oxygenationProxyPercent = this.estimateOxygenationProxyPercent(result.skinPerfusionProxy, result.spo2LowEstimated);
        aggregate.featureConfidence.push(result.confidence);
        await this.saveObservation(job.payload.sessionId, 'video', result, result.confidence);
        await this.publishRisk(job.payload.sessionId);
      }

      if (job.type === 'audio') {
        const result = await this.ai.analyzeAudio(job.payload);
        const aggregate = this.getFeatures(job.payload.sessionId);
        const transcript = await this.tryResolveTranscript(job.payload.transcriptionJobName, 3, 1000);
        aggregate.vocalStress = result.vocalStress;
        aggregate.breathingDifficulty = result.breathingDifficulty;
        aggregate.audioTranscript = transcript ?? result.transcript;
        await this.applyAiExtractedSymptoms(job.payload.sessionId, aggregate.audioTranscript);
        aggregate.featureConfidence.push(result.confidence);
        await this.saveObservation(job.payload.sessionId, 'audio', result, result.confidence);
        await this.publishRisk(job.payload.sessionId);
      }

      if (job.type === 'perfusion') {
        await this.processPerfusionAnalysis(job.payload);
      }
    } catch (error) {
      const sessionId = job.payload.sessionId;
      this.logger.error({ message: 'Failed to process triage job', sessionId, error: String(error) });
      this.realtime.emitError(sessionId, 'A análise falhou. Tente repetir esta etapa.');
    }
  }

  private async publishRisk(sessionId: string) {
    const session = await this.ensureSession(sessionId);
    const features = this.getFeatures(sessionId);
    await this.resolveFinalAudioTranscript(sessionId, features, 1, 250);
    const result = this.riskEngine.evaluate(features as RiskFeatures);

    const existing = await this.riskResults.findOne({ where: { sessionId } });
    await this.riskResults.save(
      this.riskResults.create({
        id: existing?.id,
        sessionId,
        session,
        riskLevel: result.riskLevel,
        score: result.score,
        confidence: result.confidence,
        reasons: result.reasons,
        disclaimer: result.disclaimer,
        features: features as unknown as Record<string, unknown>,
      }),
    );

    await this.sessions.update(sessionId, { status: 'analyzing' });
    this.realtime.emitRiskUpdate(sessionId, { ...result, features });
  }

  private async processPerfusionAnalysis(payload: PerfusionTestDto) {
    const result = await this.ai.analyzePerfusion(payload);
    const aggregate = this.getFeatures(payload.sessionId);
    aggregate.capillaryRefillSeconds = result.capillaryRefillSeconds;
    aggregate.featureConfidence.push(result.confidence);
    await this.saveObservation(payload.sessionId, 'perfusion', result, result.confidence);
    await this.publishRisk(payload.sessionId);
  }

  private estimateOxygenationProxyPercent(skinPerfusionProxy: number, spo2LowEstimated: boolean) {
    const proxy = Math.round(92 + Math.max(0, Math.min(1, skinPerfusionProxy)) * 6);
    return spo2LowEstimated ? Math.min(proxy, 93) : proxy;
  }

  private async saveObservation(sessionId: string, source: ObservationEntity['source'], payload: object, confidence: number) {
    const session = await this.ensureSession(sessionId);
    await this.observations.save(
      this.observations.create({ session, source, payload: payload as Record<string, unknown>, confidence }),
    );
  }

  private async ensureSession(sessionId: string) {
    const session = await this.sessions.findOne({ where: { id: sessionId } });
    if (!session) throw new NotFoundException(`Sessão de triagem ${sessionId} não encontrada.`);
    return session;
  }

  private getFeatures(sessionId: string) {
    if (!this.features.has(sessionId)) {
      this.features.set(sessionId, { featureConfidence: [] });
    }
    return this.features.get(sessionId)!;
  }

  private async resolveFinalAudioTranscript(sessionId: string, features: AggregatedTriageFeatures, attempts = 1, delayMs = 250) {
    if (features.capillaryRefillSeconds === undefined || !features.audioTranscriptionJobName) {
      return;
    }

    const transcript = await this.tryResolveTranscript(features.audioTranscriptionJobName, attempts, delayMs);
    if (transcript?.trim()) {
      features.audioTranscript = transcript.trim();
      await this.applyAiExtractedSymptoms(sessionId, transcript, features);
      features.audioSampleStatus = 'Amostra de áudio transcrita pelo AWS Transcribe.';
    }
  }

  private async applyAiExtractedSymptoms(sessionId: string, transcript: string, target?: AggregatedTriageFeatures) {
    const aggregate = target ?? this.getFeatures(sessionId);
    const symptoms = await this.ai.extractSymptoms(sessionId, transcript);
    aggregate.audioSymptoms = symptoms.symptoms;
    aggregate.chiefComplaint = symptoms.primaryComplaint !== 'Não identificado' ? symptoms.primaryComplaint : aggregate.chiefComplaint;
    aggregate.featureConfidence.push(symptoms.confidence);
  }

  private async tryResolveTranscript(jobName: string | undefined, attempts: number, delayMs: number) {
    if (!jobName) return undefined;
    try {
      return await this.transcription.resolveTranscript(jobName, attempts, delayMs);
    } catch (error) {
      this.logger.warn({ message: 'Could not resolve audio transcript', jobName, error: String(error) });
      return undefined;
    }
  }
}
