import { Ack, ConnectedSocket, MessageBody, OnGatewayConnection, OnGatewayInit, SubscribeMessage, WebSocketGateway, WebSocketServer } from '@nestjs/websockets';
import { Logger } from '@nestjs/common';
import { Server, Socket } from 'socket.io';
import { TRIAGE_EVENTS } from '../common/constants';
import { RealtimePublisher } from '../realtime/realtime-publisher.service';
import { AudioPayloadDto } from './dto/audio-payload.dto';
import { FramePayloadDto } from './dto/frame-payload.dto';
import { PatientInputDto } from './dto/patient-input.dto';
import { PerfusionTestDto } from './dto/perfusion-test.dto';
import { StartTriageDto } from './dto/start-triage.dto';
import { TriageService } from './triage.service';

@WebSocketGateway({
  namespace: '/triage',
  cors: { origin: '*', credentials: true },
  transports: ['websocket', 'polling'],
})
export class TriageGateway implements OnGatewayInit, OnGatewayConnection {
  private readonly logger = new Logger(TriageGateway.name);

  @WebSocketServer()
  server: Server;

  constructor(
    private readonly triageService: TriageService,
    private readonly realtime: RealtimePublisher,
  ) {}

  afterInit(server: Server) {
    this.realtime.bind(server);
  }

  handleConnection(client: Socket) {
    this.logger.log({ message: 'Triage socket connected', socketId: client.id });
    client.emit(TRIAGE_EVENTS.STATUS, { status: 'Conectado ao gateway de triagem.', socketId: client.id });
  }

  @SubscribeMessage(TRIAGE_EVENTS.START)
  async start(@MessageBody() payload: StartTriageDto, @ConnectedSocket() client: Socket, @Ack() ack?: (response: unknown) => void) {
    try {
      const response = await this.triageService.start(payload, client.id);
      ack?.(response);
      return response;
    } catch (error) {
      return this.failAck(ack, 'triage:start', error, 'Não foi possível iniciar a triagem. Verifique a câmera e a configuração do serviço.');
    }
  }

  @SubscribeMessage(TRIAGE_EVENTS.FRAME)
  async frame(@MessageBody() payload: FramePayloadDto, @Ack() ack?: (response: unknown) => void) {
    try {
      await this.triageService.ingestFrame(payload);
      const response = { event: TRIAGE_EVENTS.FRAME, accepted: true, sessionId: payload.sessionId };
      ack?.(response);
      return response;
    } catch (error) {
      return this.failAck(ack, 'triage:frame', error, 'Não foi possível enviar a imagem. Verifique as permissões de armazenamento.');
    }
  }

  @SubscribeMessage(TRIAGE_EVENTS.AUDIO)
  async audio(@MessageBody() payload: AudioPayloadDto, @Ack() ack?: (response: unknown) => void) {
    try {
      await this.triageService.ingestAudio(payload);
      const response = { event: TRIAGE_EVENTS.AUDIO, accepted: true, sessionId: payload.sessionId };
      ack?.(response);
      return response;
    } catch (error) {
      return this.failAck(ack, 'triage:audio', error, 'Não foi possível enviar o áudio. Verifique o microfone e as permissões de armazenamento.');
    }
  }

  @SubscribeMessage(TRIAGE_EVENTS.PATIENT_INPUT)
  async patientInput(@MessageBody() payload: PatientInputDto, @Ack() ack?: (response: unknown) => void) {
    try {
      await this.triageService.ingestPatientInput(payload);
      const response = { event: TRIAGE_EVENTS.PATIENT_INPUT, accepted: true, sessionId: payload.sessionId };
      ack?.(response);
      return response;
    } catch (error) {
      return this.failAck(ack, 'triage:patient-input', error, 'Não foi possível salvar suas respostas. Tente novamente.');
    }
  }

  @SubscribeMessage(TRIAGE_EVENTS.PERFUSION_TEST)
  async perfusion(@MessageBody() payload: PerfusionTestDto, @Ack() ack?: (response: unknown) => void) {
    try {
      await this.triageService.ingestPerfusion(payload);
      const response = { event: TRIAGE_EVENTS.PERFUSION_TEST, accepted: true, sessionId: payload.sessionId };
      ack?.(response);
      return response;
    } catch (error) {
      return this.failAck(ack, 'triage:perfusion-test', error, 'Não foi possível executar o teste de perfusão. Tente novamente.');
    }
  }

  private failAck(ack: ((response: unknown) => void) | undefined, operation: string, error: unknown, message: string) {
    const detail = this.errorDetail(error);
    this.logger.error({ event: 'Triage WebSocket operation failed', operation, detail });
    const response = { accepted: false, error: message, detail };
    ack?.(response);
    return response;
  }

  private errorDetail(error: unknown) {
    const maybeError = error as {
      name?: string;
      Code?: string;
      message?: string;
      $metadata?: { httpStatusCode?: number; requestId?: string; attempts?: number };
    };

    return {
      name: maybeError?.name ?? maybeError?.Code ?? 'UnknownError',
      message: maybeError?.message ?? String(error),
      httpStatusCode: maybeError?.$metadata?.httpStatusCode,
      requestId: maybeError?.$metadata?.requestId,
      attempts: maybeError?.$metadata?.attempts,
    };
  }
}
