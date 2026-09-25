#!/usr/bin/env bash
# =============================================================================
#  PUSH_CANON_wsl.sh — fuse-ai  (RicciYazigi/fuse-ai)
#  TRACE_ID: ARS-20260730-FUSE-0001
#
#  Este repo YA ES PUBLICO. Cada push es la cara del proyecto ante el mundo.
#  El script corre los gates y solo sube si todos pasan.
#
#  USO (en WSL):
#     cd /mnt/c/Users/USER/Documents/fuse-ai
#     bash PUSH_CANON_wsl.sh --dry     # solo gates
#     bash PUSH_CANON_wsl.sh           # gates + commit + push (pide confirmacion)
# =============================================================================
set -euo pipefail
DRY=0; [[ "${1:-}" == "--dry" ]] && DRY=1
rojo(){ printf '\033[0;31m%s\033[0m\n' "$*"; }
verde(){ printf '\033[0;32m%s\033[0m\n' "$*"; }
azul(){ printf '\033[0;36m%s\033[0m\n' "$*"; }
paso(){ echo; azul "── $* ─────────────────────────────────────"; }
morir(){ rojo "ABORTADO: $*"; exit 1; }

paso "0. Contexto"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || morir "no es un repo git"
git remote get-url origin | grep -q "fuse-ai" || morir "el remoto no es fuse-ai"
echo "  repo: $(git rev-parse --show-toplevel)"
echo "  rama: $(git rev-parse --abbrev-ref HEAD)"

paso "1. Sacar artefactos de build del control de versiones"
# __pycache__ y egg-info estaban COMMITEADOS en el push inicial. En un repo
# publico es la primera senal de descuido que ve un revisor.
n=0
for pat in 'src/**/__pycache__/*' 'tests/__pycache__/*' 'src/*.egg-info/*'; do
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [[ $DRY -eq 0 ]] && git rm -q --cached "$f" 2>/dev/null || true
    n=$((n+1))
  done < <(git ls-files "$pat")
done
verde "  $n artefactos de build a retirar (el .gitignore nuevo impide que vuelvan)"

paso "2. Normalizar finales de linea"
[[ -f .gitattributes ]] || morir "falta .gitattributes"
git add --renormalize . >/dev/null 2>&1 || true
verde "  hecho"

paso "3. Gates"
echo "  [1/5] tests..."
python3 -m pytest -q 2>&1 | tail -1
python3 -m pytest -q >/dev/null 2>&1 || morir "gate: tests en rojo"

echo "  [2/5] reproducibilidad del sello (la promesa central de la libreria)..."
python3 - <<'PY' || morir "gate: el sello NO es reproducible"
import json, hashlib, numpy as np
from fusible import Fuse, QuantileNormalizer, calibrate_threshold
rng = np.random.default_rng(1240421)
benign = rng.normal(0.2, 0.1, 500).clip(0, 1)
stream = list(rng.normal(0.2, 0.1, 60).clip(0, 1)) + list(rng.normal(0.8, 0.1, 40).clip(0, 1))
def run():
    qn = QuantileNormalizer().fit(benign)
    h = calibrate_threshold(qn.transform(benign), "cusum", target_fpr=0.05)
    f = Fuse(statistic="cusum", normalizer=qn, threshold=h)
    for k, s in enumerate(stream):
        f.observe(raw_score=float(s), t=float(k), path="gate")
    return hashlib.sha256(json.dumps(f.recorder.summary(), sort_keys=True, default=str).encode()).hexdigest()
a, b = run(), run()
assert a == b, f"{a} != {b}"
print("     sello reproducible:", a[:16])
PY

echo "  [3/5] finales de linea..."
git grep -Il $'\r' -- . ':(exclude)*.ps1' ':(exclude)*.bat' >/dev/null 2>&1 && morir "gate: hay CRLF" || echo "     OK"

echo "  [4/5] enlaces del README apuntan dentro del repo..."
python3 - <<'PY' || morir "gate: hay enlaces rotos en el README"
import re, pathlib
bad = []
for m in re.finditer(r'\]\(([^)]+)\)', pathlib.Path("README.md").read_text(encoding="utf-8")):
    t = m.group(1)
    if t.startswith(("http", "#")):
        continue
    if not pathlib.Path(t).exists():
        bad.append(t)
assert not bad, f"enlaces rotos: {bad}"
print("     todos los enlaces relativos resuelven")
PY

echo "  [5/5] el README no promete PyPI mientras no exista..."
if grep -q "^pip install fuse-ai" README.md; then
  rojo "     El README dice 'pip install fuse-ai'."
  rojo "     Verifica que el paquete EXISTE en PyPI antes de dejar esa linea."
  morir "gate: claim de PyPI sin verificar"
fi
echo "     OK"
verde "  LOS 5 GATES EN VERDE"

[[ $DRY -eq 1 ]] && { echo; verde "--dry: verificado. Sin commit ni push."; exit 0; }

paso "4. Commit"
git add -A
if git diff --cached --quiet; then
  echo "  nada que commitear"
else
  git commit -q -F - <<'MSG'
docs+infra: posicionamiento honesto vs prior art 2026, evidencia dentro del repo y CI

CORRECCIONES DE HONESTIDAD (lo mas importante)
- El README afirmaba "Desde PyPI (paquete publicado): pip install fuse-ai".
  fuse-ai NO esta en PyPI (verificado 2026-07-30). Corregido; el nombre sigue libre.
- Los dos enlaces a la evidencia apuntaban fuera del repo y daban 404 a cualquiera
  que visitara la pagina publica. La evidencia ahora vive en docs/.
- Nueva seccion docs/RELATED_WORK.md: la tesis de acumulacion temporal de riesgo
  es CONVERGENTE con varios resultados independientes de 2026 (LAD 2604.28129,
  Stateful Guardrails / CRA 2607.19361, Caught in the Act 2606.04141, TRACES,
  NeuroFilter). No es originalmente nuestra y ahora lo decimos, con a quien citar
  en nuestro lugar.
- Plazo del EU AI Act corregido: el Digital Omnibus (jun 2026) movio las
  obligaciones de alto riesgo del Anexo III de 2026-08-02 a 2027-12-02.
- Limites conocidos explicitos: dependencia total del sensor, PR-AUC baja bajo
  desbalance, y el techo adversarial de Obfuscated Activations (ICLR 2026).

INFRAESTRUCTURA
- CI en 3.10/3.11/3.12 con un gate que verifica que DOS corridas del mismo stream
  producen el mismo SHA-256. Si el sello no es reproducible, la promesa central de
  la libreria es falsa y el CI debe caerse.
- .gitattributes (LF): un CRLF cambia el hash de un artefacto sellado sin cambiar
  su contenido. Para una libreria que emite sellos, esto es parte del contrato.
- .gitignore + retirada de __pycache__/ y *.egg-info/ del control de versiones.
- CHANGELOG.md y CITATION.cff.

Sin cambios en el codigo de fusible/. 20 tests pasando.
MSG
  verde "  commit creado"
fi

paso "5. Publicando"
echo "  main -> $(git remote get-url origin)"
read -r -p "  ¿Confirmas? [s/N] " ok
[[ "$ok" =~ ^[sSyY]$ ]] || morir "cancelado (no se subio nada)"
git push origin main
verde "  publicado"

echo
verde "════════════════════════════════════════════════════════════"
verde " LISTO. Dos cosas manuales que el script no puede hacer:"
verde "════════════════════════════════════════════════════════════"
echo " 1. En GitHub → About: anade descripcion y TOPICS"
echo "    (llm-safety, ai-agents, guardrails, runtime-governance,"
echo "     change-point-detection, cusum, eu-ai-act)."
echo "    Sin topics el repo es invisible en la busqueda de GitHub."
echo " 2. Publica en PyPI y recien entonces reactiva 'pip install fuse-ai'"
echo "    en el README. El nombre estaba libre al 2026-07-30."
