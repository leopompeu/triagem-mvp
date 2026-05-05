import { BadRequestException, Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import {
  CreateCollectionCommand,
  IndexFacesCommand,
  RekognitionClient,
  ResourceAlreadyExistsException,
  SearchFacesByImageCommand,
} from '@aws-sdk/client-rekognition';
import { decodeBase64Payload } from './base64-payload';
import { FaceIdentityResult } from './aws.types';

@Injectable()
export class RekognitionService {
  private readonly logger = new Logger(RekognitionService.name);
  private readonly client: RekognitionClient;

  constructor(private readonly config: ConfigService) {
    this.client = new RekognitionClient({ region: this.config.get<string>('AWS_REGION', 'us-east-1') });
  }

  async identifyOrCreate(faceImageBase64?: string): Promise<FaceIdentityResult> {
    if (!faceImageBase64) {
      throw new BadRequestException('A imagem do rosto é obrigatória para identificação facial.');
    }

    await this.ensureCollection();
    const collectionId = this.config.getOrThrow<string>('REKOGNITION_COLLECTION_ID');
    const bytes = decodeBase64Payload(faceImageBase64);

    const search = await this.client.send(
      new SearchFacesByImageCommand({
        CollectionId: collectionId,
        Image: { Bytes: bytes },
        FaceMatchThreshold: 85,
        MaxFaces: 1,
      }),
    );

    const match = search.FaceMatches?.[0];
    if (match?.Face?.FaceId) {
      return {
        patientExternalFaceId: match.Face.FaceId,
        isNewPatient: false,
        confidence: Number(((match.Similarity ?? 0) / 100).toFixed(2)),
      };
    }

    const indexed = await this.client.send(
      new IndexFacesCommand({
        CollectionId: collectionId,
        Image: { Bytes: bytes },
        DetectionAttributes: ['DEFAULT'],
        MaxFaces: 1,
        QualityFilter: 'AUTO',
      }),
    );

    const record = indexed.FaceRecords?.[0];
    if (!record?.Face?.FaceId) {
      throw new BadRequestException('Nenhum rosto utilizável foi detectado na imagem enviada.');
    }

    return {
      patientExternalFaceId: record.Face.FaceId,
      isNewPatient: true,
      confidence: Number(((record.Face.Confidence ?? 0) / 100).toFixed(2)),
    };
  }

  private async ensureCollection() {
    const collectionId = this.config.getOrThrow<string>('REKOGNITION_COLLECTION_ID');
    try {
      await this.client.send(new CreateCollectionCommand({ CollectionId: collectionId }));
    } catch (error) {
      if (error instanceof ResourceAlreadyExistsException) return;
      this.logger.error({ message: 'Failed to ensure Rekognition collection', collectionId, error: String(error) });
      throw error;
    }
  }
}
