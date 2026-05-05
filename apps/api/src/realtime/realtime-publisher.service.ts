import { Injectable } from '@nestjs/common';
import { Server } from 'socket.io';
import { TRIAGE_EVENTS } from '../common/constants';

@Injectable()
export class RealtimePublisher {
  private server?: Server;
  private readonly sessionSockets = new Map<string, string>();

  bind(server: Server) {
    this.server = server;
  }

  registerSession(sessionId: string, socketId: string) {
    this.sessionSockets.set(sessionId, socketId);
  }

  emitStatus(sessionId: string, status: string, details?: Record<string, unknown>) {
    this.emit(sessionId, TRIAGE_EVENTS.STATUS, { sessionId, status, details });
  }

  emitRiskUpdate(sessionId: string, payload: Record<string, unknown>) {
    this.emit(sessionId, TRIAGE_EVENTS.RISK_UPDATE, { sessionId, ...payload });
  }

  emitError(sessionId: string | undefined, message: string) {
    if (sessionId) {
      this.emit(sessionId, TRIAGE_EVENTS.ERROR, { sessionId, message });
      return;
    }
    this.server?.emit(TRIAGE_EVENTS.ERROR, { message });
  }

  private emit(sessionId: string, event: string, payload: Record<string, unknown>) {
    const socketId = this.sessionSockets.get(sessionId);
    if (socketId) {
      this.server?.to(socketId).emit(event, payload);
      return;
    }
    this.server?.emit(event, payload);
  }
}
