import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PutObjectCommand, S3Client } from '@aws-sdk/client-s3';
import { randomUUID } from 'crypto';
import { decodeBase64Payload } from './base64-payload';
import { StoredObjectRef } from './aws.types';

@Injectable()
export class S3StorageService {
  private readonly logger = new Logger(S3StorageService.name);
  private readonly client: S3Client;

  constructor(private readonly config: ConfigService) {
    this.client = new S3Client({ region: this.config.get<string>('AWS_REGION', 'us-east-1') });
  }

  async putObject(prefix: string, base64Payload: string, contentType = 'application/octet-stream'): Promise<StoredObjectRef> {
    const bucket = this.config.getOrThrow<string>('S3_BUCKET');
    const key = `${prefix}/${Date.now()}-${randomUUID()}.bin`;
    const body = decodeBase64Payload(base64Payload);
    this.logger.log({ message: 'Uploading object to S3', bucket, key, contentType, bytes: body.byteLength });

    await this.client.send(
      new PutObjectCommand({
        Bucket: bucket,
        Key: key,
        Body: body,
        ContentType: contentType,
        ServerSideEncryption: 'AES256',
      }),
    );
    this.logger.log({ message: 'S3 upload complete', bucket, key });

    return {
      bucket,
      key,
      url: `s3://${bucket}/${key}`,
    };
  }
}
