import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  GetTranscriptionJobCommand,
  LanguageCode,
  StartTranscriptionJobCommand,
  TranscribeClient,
} from '@aws-sdk/client-transcribe';
import { randomUUID } from 'crypto';
import { TranscriptionJobResult } from './aws.types';

@Injectable()
export class TranscriptionService {
  private readonly client: TranscribeClient;

  constructor(private readonly config: ConfigService) {
    this.client = new TranscribeClient({ region: this.config.get<string>('AWS_REGION', 'us-east-1') });
  }

  async startTranscription(mediaUri: string, contentType = 'audio/webm'): Promise<TranscriptionJobResult> {
    const jobName = `triage-${Date.now()}-${randomUUID()}`;
    const mediaFormat = this.mediaFormatFromContentType(contentType);
    const languageCode = this.config.get<LanguageCode>('TRANSCRIBE_LANGUAGE_CODE', LanguageCode.PT_BR);

    await this.client.send(
      new StartTranscriptionJobCommand({
        TranscriptionJobName: jobName,
        LanguageCode: languageCode,
        MediaFormat: mediaFormat,
        Media: { MediaFileUri: mediaUri },
      }),
    );

    return {
      provider: 'aws_transcribe',
      jobName,
      status: 'STARTED',
      mediaUri,
    };
  }

  async resolveTranscript(jobName: string, attempts = 8, delayMs = 1500): Promise<string | undefined> {
    for (let attempt = 0; attempt < attempts; attempt++) {
      const response = await this.client.send(new GetTranscriptionJobCommand({ TranscriptionJobName: jobName }));
      const job = response.TranscriptionJob;

      if (job?.TranscriptionJobStatus === 'COMPLETED' && job.Transcript?.TranscriptFileUri) {
        const transcriptResponse = await fetch(job.Transcript.TranscriptFileUri);
        const payload = (await transcriptResponse.json()) as {
          results?: { transcripts?: Array<{ transcript?: string }> };
        };
        return payload.results?.transcripts?.[0]?.transcript;
      }

      if (job?.TranscriptionJobStatus === 'FAILED') {
        return undefined;
      }

      await new Promise((resolve) => setTimeout(resolve, delayMs));
    }

    return undefined;
  }

  private mediaFormatFromContentType(contentType: string): 'mp3' | 'mp4' | 'wav' | 'flac' | 'ogg' | 'amr' | 'webm' {
    if (contentType.includes('wav')) return 'wav';
    if (contentType.includes('mpeg') || contentType.includes('mp3')) return 'mp3';
    if (contentType.includes('mp4')) return 'mp4';
    if (contentType.includes('flac')) return 'flac';
    if (contentType.includes('ogg')) return 'ogg';
    if (contentType.includes('amr')) return 'amr';
    return 'webm';
  }
}
