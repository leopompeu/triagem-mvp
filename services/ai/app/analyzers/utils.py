import base64
import hashlib
from typing import Optional

import numpy as np


def stable_unit_interval(*parts: object) -> float:
    digest = hashlib.sha256("|".join(str(part) for part in parts).encode("utf-8")).hexdigest()
    return int(digest[:8], 16) / 0xFFFFFFFF


def decode_base64_bytes(payload: str) -> bytes:
    if "," in payload:
        payload = payload.split(",", 1)[1]
    try:
        return base64.b64decode(payload, validate=False)
    except Exception:
        return payload.encode("utf-8", errors="ignore")


def clamp(value: float, lower: float, upper: float) -> float:
    return max(lower, min(upper, value))


def image_array_from_base64(payload: str) -> Optional[np.ndarray]:
    raw = decode_base64_bytes(payload)
    if not raw:
        return None

    try:
        import cv2  # type: ignore

        buffer = np.frombuffer(raw, dtype=np.uint8)
        image = cv2.imdecode(buffer, cv2.IMREAD_COLOR)
        return image
    except Exception:
        return None


def signal_energy(raw: bytes) -> float:
    if not raw:
        return 0.0
    arr = np.frombuffer(raw[:20000], dtype=np.uint8).astype(np.float32)
    if arr.size == 0:
        return 0.0
    return float(np.std(arr) / 128.0)
