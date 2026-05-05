from app.models.requests import SymptomExtractionRequest
from app.models.responses import SymptomExtractionResponse


class SymptomExtractor:
    def extract(self, payload: SymptomExtractionRequest) -> SymptomExtractionResponse:
        normalized = self._normalize(payload.transcript)
        catalog = [
            ("falta de ar", ["falta de ar", "sem ar", "dificuldade para respirar", "respirar"]),
            ("dor no peito", ["dor no peito", "peito apertado", "aperto no peito"]),
            ("dor de cabeça", ["dor de cabeca", "cefaleia", "enxaqueca"]),
            ("dor abdominal", ["dor abdominal", "dor na barriga", "barriga"]),
            ("tontura", ["tontura", "vertigem"]),
            ("desmaio", ["desmaio", "desmaiei", "apaguei"]),
            ("febre", ["febre", "febril"]),
            ("náusea", ["nausea", "enjoo", "enjoado"]),
            ("vômito", ["vomito", "vomitei", "vomitando"]),
            ("sangramento", ["sangramento", "sangrando", "sangue"]),
            ("fraqueza", ["fraqueza", "fraco", "moleza"]),
            ("tosse", ["tosse", "tossindo"]),
            ("palpitação", ["palpitacao", "palpitando", "coracao acelerado"]),
            ("dor nas costas", ["dor nas costas", "costas"]),
            ("dor no braço", ["dor no braco", "braco"]),
            ("confusão", ["confusao", "confuso", "desorientado"]),
        ]

        symptoms = []
        for label, terms in catalog:
            if any(term in normalized for term in terms):
                symptoms.append(label)

        primary = symptoms[0] if symptoms else "Não identificado"
        confidence = 0.78 if symptoms else 0.35
        return SymptomExtractionResponse(symptoms=symptoms, primaryComplaint=primary, confidence=confidence)

    def _normalize(self, value: str) -> str:
        accents = str.maketrans("áàãâéêíóõôúç", "aaaaeeiooouc")
        return value.lower().translate(accents)
