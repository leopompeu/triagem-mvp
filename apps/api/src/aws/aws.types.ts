export interface StoredObjectRef {
  bucket: string;
  key: string;
  url: string;
}

export interface FaceIdentityResult {
  patientExternalFaceId: string;
  isNewPatient: boolean;
  confidence: number;
}

export interface TranscriptionJobResult {
  provider: 'aws_transcribe';
  jobName: string;
  status: string;
  mediaUri: string;
}
