# fuse-ai (`fusible`)

**Capa de contención temporal, sensor-agnóstica, para sistemas agénticos.**

Convierte señales de riesgo por turno — de cualquier detector (Llama Guard, LlamaFirewall, probes latentes, un webhook propio) — en decisiones de contención en vivo, con calibración automática y un log auditable (*flight recorder*) apto para el expediente de monitoreo post-mercado (EU AI Act, Art. 72 — plazo de alto riesgo Anexo III movido a **2026-12-02 → 2027-12-02** por el Digital Omnibus; ver `docs/RELATED_WORK.md`).

Nacido del proyecto 4R2. Los estadísticos de disparo son intercambiables por diseño — $I^2t$ (térmico), CUSUM, EWMA — y la selección de estadísticos se realiza empíricamente con datos de validación (`select_best_statistic`).

**Qué es:** la capa que decide *cuándo contener*, dado un flujo de puntuaciones de riesgo.
**Qué NO es:** un detector. `fuse-ai` nunca ve prompts, respuestas ni internos del
modelo — solo un escalar por turno. Si tu sensor es malo, acumularlo no lo arregla.

**English:** `fuse-ai` turns per-turn risk scores from *any* detector into live
containment decisions, with automatic calibration and an auditable SHA-256 sealed
flight recorder. It is sensor-agnostic by contract: it only ever sees a scalar.
See [`docs/RELATED_WORK.md`](docs/RELATED_WORK.md) for honest positioning against
2026 prior art and known limits.

---

## Instalación

```bash
# Desde el repositorio (unica via disponible hoy):
git clone https://github.com/RicciYazigi/fuse-ai && cd fuse-ai
pip install -e ".[dev]"
python -m pytest -q
```

> **Nota:** `fuse-ai` **aun no esta publicado en PyPI** (verificado 2026-07-30).
> El nombre esta libre y la publicacion esta pendiente; hasta entonces,
> `pip install fuse-ai` no funciona.

---

## Quickstart

```python
from fusible import Fuse, QuantileNormalizer, calibrate_threshold, select_best_statistic

# 1. Normaliza contra una referencia benigna (resuelve sensores binarios, comprimidos o ruidosos)
qn = QuantileNormalizer().fit(scores_benignos_de_referencia)

# 2. Elige estadístico y umbral con datos de validación
mejor = select_best_statistic(benignas_norm, inseguras_norm)          # {'best': 'cusum', ...}
h = calibrate_threshold(benignas_norm, mejor["best"], target_fpr=0.05)

# 3. Contención en vivo, multi-agente
fuse = Fuse(statistic=mejor["best"], normalizer=qn, threshold=h)
for k, score in enumerate(stream):
    trip = fuse.observe(raw_score=score, t=float(k), path="agente-42")
    if trip is not None:
        contener(trip)              # trip.turn_index, trip.evidence_window: el porqué, auditable

# 4. Informe sellado (SHA-256) para el expediente de monitoreo
fuse.recorder.export("informe_monitoreo.json")
print(fuse.recorder.summary())
```

---

## Módulos Principales

- `fusible.statistics`: Implementaciones online de $I^2t$, CUSUM y EWMA (contrato estrictamente online sin mirar el futuro).
- `fusible.calibration`: `QuantileNormalizer` (mapeo a $U[0,1]$ con `robust_reference` para sensores degenerados), calibrador de umbral por FPR y selección empírica de estadístico.
- `fusible.fuse`: Administrador multi-camino (`Fuse`) con semántica V7.7 (la activación solicita contención, no bloqueo ciego).
- `fusible.recorder`: Flight recorder con exportación JSON sellada con SHA-256.

---

## Evidencia Empírica y Tesis

- **Tesis Validada:** El riesgo se acumula a lo largo de una trayectoria; la memoria temporal (CUSUM) detecta fallas agénticas donde los detectores reactivos por turno son ciegos.
- **Resultados Sellados:** En-dominio 8/8 familias ($p=0.0039$), OOD con CUSUM ($IC$ excluye cero).
- Evidencia completa: [`docs/EVIDENCE.md`](docs/EVIDENCE.md) ·
  limites del sensor: [`docs/ANEXO_DEGENERACION_LLAMAGUARD.md`](docs/ANEXO_DEGENERACION_LLAMAGUARD.md)
- **Alcance de la tesis:** estos resultados son en-dominio y OOD sobre nuestros
  propios conjuntos. **No** son una validacion independiente. Y la idea de fondo
  **no es originalmente nuestra**: varios grupos publicaron resultados
  convergentes en 2026 — ver [`docs/RELATED_WORK.md`](docs/RELATED_WORK.md), que
  tambien lista los limites conocidos y a quien citar en nuestro lugar.

---

## Licencia

Código distribuido bajo la licencia **Apache License 2.0**. consulte el archivo [LICENSE](LICENSE) y [NOTICE](NOTICE) para más detalles. Copyright (c) 2026 Ricardo Yazigi.

