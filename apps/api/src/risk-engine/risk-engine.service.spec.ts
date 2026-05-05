import { RiskEngineService } from './risk-engine.service';

describe('RiskEngineService', () => {
  const service = new RiskEngineService();

  it('classifies mild risk when no rule is triggered', () => {
    expect(service.evaluate({ painLevel: 1 }).riskLevel).toBe('MILD');
  });

  it('classifies less urgent at score 2', () => {
    const result = service.evaluate({ painLevel: 9 });
    expect(result.score).toBe(2);
    expect(result.riskLevel).toBe('LESS_URGENT');
  });

  it('classifies urgent at score 4', () => {
    const result = service.evaluate({ spo2LowEstimated: true });
    expect(result.score).toBe(4);
    expect(result.riskLevel).toBe('URGENT');
  });

  it('classifies very urgent at score 6', () => {
    const result = service.evaluate({ heartRate: 130, respiratoryRate: 28 });
    expect(result.score).toBe(6);
    expect(result.riskLevel).toBe('VERY_URGENT');
  });

  it('classifies emergency at score 8 or above', () => {
    const result = service.evaluate({ heartRate: 130, consciousness: 'altered' });
    expect(result.score).toBe(8);
    expect(result.riskLevel).toBe('EMERGENCY');
  });

  it('always returns a non-diagnostic disclaimer and bounded confidence', () => {
    const result = service.evaluate({ painLevel: 4, featureConfidence: [0.9, 0.8] });
    expect(result.disclaimer).toContain('não fornece diagnóstico médico');
    expect(result.confidence).toBeGreaterThanOrEqual(0.25);
    expect(result.confidence).toBeLessThanOrEqual(0.95);
  });
});
