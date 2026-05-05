import { Processor, WorkerHost } from '@nestjs/bullmq';
import { Injectable } from '@nestjs/common';
import { Job } from 'bullmq';
import { TRIAGE_QUEUE } from '../common/constants';
import { TriageService } from '../triage/triage.service';
import { TriageJobPayload } from './triage-queue.service';

@Injectable()
@Processor(TRIAGE_QUEUE)
export class TriageAnalysisProcessor extends WorkerHost {
  constructor(private readonly triageService: TriageService) {
    super();
  }

  async process(job: Job<TriageJobPayload>) {
    await this.triageService.processAnalysisJob(job.data);
  }
}
