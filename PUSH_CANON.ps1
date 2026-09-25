<#
=============================================================================
  PUSH_CANON.ps1 - fuse-ai  (RicciYazigi/fuse-ai)
  TRACE_ID: ARS-20260730-FUSE-0001

  Este repo YA ES PUBLICO. Cada push es la cara del proyecto ante el mundo.

  USO:
     cd C:\Users\USER\Documents\fuse-ai
     .\PUSH_CANON.ps1 -Dry     # solo gates
     .\PUSH_CANON.ps1          # gates + commit + push (pide confirmacion)

  Si Windows bloquea el script:
     powershell -ExecutionPolicy Bypass -File .\PUSH_CANON.ps1 -Dry
=============================================================================
#>
[CmdletBinding()]
param([switch]$Dry)

# 'Continue', no 'Stop': git escribe a stderr en operaciones normales y en
# PowerShell 5.1 eso se vuelve error terminante. Los codigos de salida se
# comprueban explicitamente con Chk en cada paso.
$ErrorActionPreference = 'Continue'

function Paso($t) { Write-Host ""; Write-Host "-- $t --------------------------------------" -ForegroundColor Cyan }
function Ok($t)   { Write-Host $t -ForegroundColor Green }
function Morir($t){ Write-Host "ABORTADO: $t" -ForegroundColor Red; exit 1 }
function Chk($t)  { if ($LASTEXITCODE -ne 0) { Morir $t } }

function PyRun([string]$Code, [string]$ErrMsg) {
    $tmp = [System.IO.Path]::GetTempFileName() + '.py'
    [System.IO.File]::WriteAllText($tmp, $Code, (New-Object System.Text.UTF8Encoding $false))
    try {
        & $script:Py $tmp
        if ($LASTEXITCODE -ne 0) { Morir $ErrMsg }
    } finally { Remove-Item $tmp -ErrorAction SilentlyContinue }
}

# ------------------------------------------------------------ 0. contexto
Paso "0. Contexto"
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Morir "git no esta en el PATH" }
$script:Py = $null
foreach ($cand in @('py','python','python3')) {
    if (Get-Command $cand -ErrorAction SilentlyContinue) {
        & $cand -c "import sys" 2>$null
        if ($LASTEXITCODE -eq 0) { $script:Py = $cand; break }
    }
}
if (-not $script:Py) { Morir "no encuentro Python (probe py, python, python3)" }

git rev-parse --is-inside-work-tree *> $null; Chk "no es un repo git"
$remoto = (git remote get-url origin).Trim()
if ($remoto -notmatch 'fuse-ai') { Morir "el remoto no es fuse-ai (es '$remoto')" }
Write-Host "  repo   : $((git rev-parse --show-toplevel).Trim())"
Write-Host "  python : $script:Py"
Write-Host "  rama   : $((git rev-parse --abbrev-ref HEAD).Trim())"
# Candado de git huerfano: si una operacion anterior murio a medias, queda un
# .git/index.lock y TODO git falla. Si lleva mas de un minuto ahi, esta muerto.
$lock = Join-Path (git rev-parse --git-dir).Trim() 'index.lock'
if (Test-Path $lock) {
    $edad = (Get-Date) - (Get-Item $lock).LastWriteTime
    if ($edad.TotalSeconds -gt 60) {
        Remove-Item $lock -Force
        Write-Host "  (quitado un .git/index.lock huerfano de hace $([int]$edad.TotalMinutes) min)" -ForegroundColor Yellow
    } else {
        Morir "hay un .git/index.lock reciente: otro git esta corriendo. Espera y reintenta."
    }
}


# ------------------------------- 1. artefactos de build fuera del repo
Paso "1. Sacar artefactos de build del control de versiones"
# __pycache__ y egg-info estaban COMMITEADOS en el push inicial. En un repo
# publico es la primera senal de descuido que ve un revisor.
$n = 0
foreach ($pat in @('src/**/__pycache__/*','tests/__pycache__/*','src/*.egg-info/*')) {
    foreach ($f in (git ls-files $pat)) {
        if (-not $f) { continue }
        if (-not $Dry) { git rm -q --cached $f *> $null }
        $n++
    }
}
Ok "  $n artefactos de build a retirar (el .gitignore nuevo impide que vuelvan)"

# --------------------------------------------------- 2. finales de linea
Paso "2. Normalizar finales de linea"
if (-not (Test-Path .gitattributes)) { Morir "falta .gitattributes" }
git add --renormalize . *> $null
Ok "  hecho"

# ------------------------------------------------------------- 3. GATES
Paso "3. Gates"

Write-Host "  [1/5] tests..."
& $script:Py -m pytest -q | Select-Object -Last 1
& $script:Py -m pytest -q *> $null; Chk "gate: tests en rojo"

Write-Host "  [2/5] reproducibilidad del sello (la promesa central de la libreria)..."
PyRun @'
import json, hashlib, sys, pathlib
# El paquete puede no estar instalado (pip install -e .): usamos el src/ del repo.
sys.path.insert(0, str(pathlib.Path("src").resolve()))
import numpy as np
from fusible import Fuse, QuantileNormalizer, calibrate_threshold

rng = np.random.default_rng(1240421)
ref = rng.normal(0.2, 0.08, 600).clip(0, 1)
# calibrate_threshold espera TRAYECTORIAS (lista de listas), no un vector plano.
trays = [rng.normal(0.2, 0.08, 20).clip(0, 1).tolist() for _ in range(40)]
stream = list(rng.normal(0.2, 0.08, 60).clip(0, 1)) + list(rng.normal(0.85, 0.08, 40).clip(0, 1))

def run():
    qn = QuantileNormalizer().fit(ref)
    h = calibrate_threshold([qn.transform(t) for t in trays], "cusum", target_fpr=0.05)
    f = Fuse(statistic="cusum", normalizer=qn, threshold=h)
    for k, s in enumerate(stream):
        f.observe(raw_score=float(s), t=float(k), path="gate")
    return hashlib.sha256(
        json.dumps(f.recorder.summary(), sort_keys=True, default=str).encode()
    ).hexdigest()

a, b = run(), run()
assert a == b, f"sello NO reproducible: {a} != {b}"
print("     sello reproducible:", a[:16])
'@ "gate: el sello NO es reproducible"

Write-Host "  [3/5] finales de linea..."
PyRun @'
import subprocess, sys, pathlib
raw = subprocess.run(["git", "ls-files", "-z"], capture_output=True).stdout
malos = []
for b in raw.split(b"\0"):
    if not b:
        continue
    f = b.decode("utf-8", "surrogateescape")
    if f.endswith((".ps1", ".bat")):
        continue
    p = pathlib.Path(f)
    if not p.is_file():
        continue
    try:
        data = p.read_bytes()
    except OSError:
        continue
    # Un binario (.npz, imagen, zip) contiene 0x0D de forma legitima: no es un
    # final de linea. Se descarta por el byte NUL, heuristica estandar.
    if b"\0" in data:
        continue
    if b"\r" in data:
        malos.append(f)
if malos:
    print("CRLF detectado:", malos[:10])
    sys.exit(1)
print("     OK")
'@ "gate: hay CRLF"

Write-Host "  [4/5] enlaces del README apuntan dentro del repo..."
PyRun @'
import re, pathlib, sys
bad = []
for m in re.finditer(r"\]\(([^)]+)\)", pathlib.Path("README.md").read_text(encoding="utf-8")):
    t = m.group(1)
    if t.startswith(("http", "#")):
        continue
    if not pathlib.Path(t).exists():
        bad.append(t)
if bad:
    print("enlaces rotos en el README:", bad)
    sys.exit(1)
print("     todos los enlaces relativos resuelven")
'@ "gate: hay enlaces rotos en el README"

Write-Host "  [5/5] el README no promete PyPI mientras no exista..."
if (Select-String -Path README.md -Pattern '^pip install fuse-ai' -Quiet) {
    Write-Host "     El README dice 'pip install fuse-ai'." -ForegroundColor Red
    Write-Host "     Verifica que el paquete EXISTE en PyPI antes de dejar esa linea." -ForegroundColor Red
    Morir "gate: claim de PyPI sin verificar"
}
Write-Host "     OK"
Ok "  LOS 5 GATES EN VERDE"

if ($Dry) { Write-Host ""; Ok "-Dry: verificado. Sin commit ni push."; exit 0 }

# ------------------------------------------------------------- 4. commit
Paso "4. Commit"
git add -A
git diff --cached --quiet
if ($LASTEXITCODE -eq 0) {
    Write-Host "  nada que commitear"
} else {
    $msg = @'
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
'@
    $msgFile = [System.IO.Path]::GetTempFileName()
    [System.IO.File]::WriteAllText($msgFile, $msg, (New-Object System.Text.UTF8Encoding $false))
    git commit -q -F $msgFile; Chk "no pude crear el commit"
    Remove-Item $msgFile -ErrorAction SilentlyContinue
    Ok "  commit creado"
}

# --------------------------------------------------------------- 5. push
Paso "5. Publicando"
Write-Host "  main -> $remoto"
$ok = Read-Host "  Confirmas? [s/N]"
if ($ok -notmatch '^[sSyY]$') { Morir "cancelado (no se subio nada)" }
git push origin main; Chk "fallo el push"
Ok "  publicado"

Write-Host ""
Ok "============================================================"
Ok " LISTO. Dos cosas manuales que el script no puede hacer:"
Ok "============================================================"
Write-Host " 1. En GitHub -> About: anade descripcion y TOPICS"
Write-Host "    (llm-safety, ai-agents, guardrails, runtime-governance,"
Write-Host "     change-point-detection, cusum, eu-ai-act)."
Write-Host "    Sin topics el repo es invisible en la busqueda de GitHub."
Write-Host " 2. Publica en PyPI y recien entonces reactiva 'pip install fuse-ai'"
Write-Host "    en el README. El nombre estaba libre al 2026-07-30."
