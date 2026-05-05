import { Module } from '@nestjs/common';
import { RekognitionService } from './rekognition.service';
import { S3StorageService } from './s3-storage.service';
import { TranscriptionService } from './transcription.service';

@Module({
  providers: [RekognitionService, S3StorageService, TranscriptionService],
  exports: [RekognitionService, S3StorageService, TranscriptionService],
})
export class AwsModule {}
