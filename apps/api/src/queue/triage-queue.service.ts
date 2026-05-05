import { InjectQueue } from '@nestjs/bullmq';
import { Injectable } from '@nestjs/common';
import { Queue } from 'bullmq';
import { TRIAGE_QUEUE } from '../common/constants';
import { AudioPayloadDto } from '../triage/dto/audio-payload.dto';
import { FramePayloadDto } from '../triage/dto/frame-payload.dto';
import { PerfusionTestDto } from '../triage/dto/perfusion-test.dto';

export type TriageJobPayload =
  | { type: 'frame'; payload: FramePayloadDto }
  | { type: 'audio'; payload: AudioPayloadDto & { transcriptionJobName?: string } }
  | { type: 'perfusion'; payload: PerfusionTestDto };

@Injectable()
export class TriageQueueService {
  constructor(@InjectQueue(TRIAGE_QUEUE) private readonly queue: Queue<TriageJobPayload>) {}

  async enqueue(payload: TriageJobPayload) {
    return this.queue.add(payload.type, payload, {
      removeOnComplete: 100,
      removeOnFail: 250,
      attempts: 2,
      backoff: { type: 'exponential', delay: 500 },
    });
  }
}
