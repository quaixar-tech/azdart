# report.sh — expert report generation

cmd_report() {
  local action="${1:-}"
  shift || true

  case "$action" in
    generate) cmd_report_generate "$@" ;;
    *)
      echo "Usage: azd report generate --case CASE_ID [--lang es|en]"
      echo ""
      echo "  generate  --case ID [--lang LANG]   Generate expert report from case data"
      echo ""
      echo "Languages: es (Spanish, default), en (English)"
      ;;
  esac
}

cmd_report_generate() {
  local case_id=""
  local lang="es"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --case) case_id="$2"; shift 2 ;;
      --lang) lang="$2"; shift 2 ;;
      *)      log_error "Unknown option: $1"; return 1 ;;
    esac
  done

  if [ -z "$case_id" ]; then
    log_error "Usage: azd report generate --case CASE_ID [--lang es|en]"
    return 1
  fi

  require_case "$case_id"

  local case_dir="$EVIDENCE_BASE/case-$case_id"
  local meta="$case_dir/.metadata.json"
  local report_file="$case_dir/reports/expert-report-${case_id}.md"

  echo ""
  echo "${BOLD}=== Generating Expert Report: $case_id ===${NC}"
  echo ""

  local template_dir="/etc/azdart/templates"
  if [ ! -d "$template_dir" ]; then
    template_dir="$(dirname "$(dirname "$AZDART_LIB_DIR")")/templates"
  fi

  local case_type case_created case_status
  case_type=$(jq -r '.type // "general"' "$meta" 2>/dev/null || echo "general")
  case_created=$(jq -r '.created // "unknown"' "$meta" 2>/dev/null || echo "unknown")
  case_status=$(jq -r '.status // "open"' "$meta" 2>/dev/null || echo "open")

  local system_sig="N/A"
  if type cmd_signature &>/dev/null; then
    system_sig=$(cmd_signature --hash-only 2>/dev/null || echo "N/A")
  fi

  local genesis_hash="N/A"
  if [ -f "$case_dir/genesis-certificate.json" ]; then
    genesis_hash=$(sha256sum "$case_dir/genesis-certificate.json" | awk '{print $1}')
  fi

  local seal_hash="N/A"
  local seal_file="$case_dir/${case_id}.azd-seal"
  if [ -f "$seal_file" ]; then
    seal_hash=$(jq -r '.master_hash // "N/A"' "$seal_file" 2>/dev/null || echo "N/A")
  fi

  local artifact_count=0
  if [ -d "$case_dir/artifacts" ]; then
    artifact_count=$(find "$case_dir/artifacts" -type f 2>/dev/null | wc -l)
  fi

  local examiner_name=""
  examiner_name=$(gpg --list-keys --with-colons 2>/dev/null | grep "^uid" | head -1 | cut -d: -f10 || echo "")

  local nixos_ver="N/A"
  if command -v nixos-version &>/dev/null; then
    nixos_ver=$(nixos-version 2>/dev/null || echo "N/A")
  fi

  local report_date
  report_date=$(date -u +%Y-%m-%dT%H:%M:%SZ)

  echo "[1/4] Collecting case data..."
  echo "[2/4] Collecting evidence inventory..."

  local evidence_list=""
  if [ -d "$case_dir/artifacts" ]; then
    evidence_list=$(find "$case_dir/artifacts" -type f 2>/dev/null | while read -r f; do
      local h
      h=$(sha256sum "$f" | awk '{print $1}')
      local s
      s=$(du -h "$f" | cut -f1)
      echo "| $(basename "$f") | $s | $h |"
    done)
  fi

  echo "[3/4] Generating report..."

  if [ "$lang" = "en" ]; then
    _generate_report_en
  else
    _generate_report_es
  fi

  echo "[4/4] Signing report..."
  gpg --detach-sign --armor "$report_file" 2>/dev/null || log_warn "GPG signing skipped"

  echo ""
  log_ok "Report generated: $report_file"
  if [ -f "${report_file}.asc" ]; then
    log_ok "Signature: ${report_file}.asc"
  fi
  log_info "Review and complete the [EXAMINER FILLS] sections before submission"
}

_generate_report_es() {
  cat > "$report_file" <<REPORT
# INFORME PERICIAL DE ANALISIS FORENSE DIGITAL

---

## 1. Datos del Caso

| Campo | Valor |
|-------|-------|
| ID del caso | $case_id |
| Tipo de analisis | $case_type |
| Fecha de creacion | $case_created |
| Fecha del informe | $report_date |
| Estado | $case_status |
| Perito | $examiner_name |

---

## 2. Entorno de Analisis

| Parametro | Valor |
|-----------|-------|
| Plataforma | Azdart v${AZDART_VERSION} |
| Sistema operativo | Azdart v${AZDART_VERSION} (NixOS $nixos_ver) |
| System Signature | \`$system_sig\` |
| Genesis Certificate | \`$genesis_hash\` |

**Verificacion del entorno:** El sistema de analisis fue verificado al inicio
del caso mediante un Genesis Certificate que compara el sistema en ejecucion
contra la version oficial publicada de Azdart. El System Signature identifica
univocamente el entorno de laboratorio.

**Reproducibilidad:** Cualquier parte puede reconstruir el entorno identico:
\`\`\`
git clone https://github.com/quaixar-tech/azdart && cd azdart
nix build .#iso
\`\`\`

---

## 3. Evidencia Recibida

| Archivo | Tamano | SHA-256 |
|---------|--------|---------|
$evidence_list

**Total de artefactos:** $artifact_count

[EXAMINER FILLS: Describir como se recibio la evidencia, de quien, y la
verificacion del hash al momento de la recepcion]

---

## 4. Metodologia

El analisis se realizo utilizando herramientas de codigo abierto ejecutadas
en un entorno Azdart reproducible. Cada herramienta es verificable, auditable,
y sus resultados son reproducibles de forma independiente.

[EXAMINER FILLS: Describir los pasos especificos del analisis]

### Herramientas utilizadas

| Herramienta | Version | Proposito | Resultado verificable |
|-------------|---------|-----------|----------------------|
| [EXAMINER FILLS] | | | hash del resultado |

---

## 5. Hallazgos

[EXAMINER FILLS: Para cada hallazgo, documentar:]

### Hallazgo N

| Campo | Detalle |
|-------|---------|
| Artefacto | [nombre del archivo/evidencia] |
| Ubicacion | [ruta, offset, sector] |
| Herramienta | [herramienta que lo detecto] |
| Hash del artefacto | [SHA-256] |
| Descripcion | [que se encontro] |
| Significado | [que implica para el caso] |

---

## 6. Cadena de Custodia del Proceso de Analisis

Azdart mantiene la cadena de custodia del **proceso de analisis** (no de la
evidencia original). Cada accion del perito fue registrada automaticamente:

- **Session Player:** Registro completo de cada comando ejecutado
- **Hash-Chained Logs:** Cada entrada enlazada criptograficamente con la anterior
- **Case Seal:** Vinculacion criptografica de todos los componentes del caso

| Componente | Hash |
|------------|------|
| Case Seal (master) | \`$seal_hash\` |
| Genesis Certificate | \`$genesis_hash\` |
| System Signature | \`$system_sig\` |

**Verificacion:** \`azd case verify-seal ${case_id}.azd-seal\`

---

## 7. Conclusiones

[EXAMINER FILLS: Conclusiones basadas exclusivamente en los hallazgos
documentados. Cada conclusion debe ser trazable a un hallazgo especifico.]

---

## 8. Declaracion del Perito

Declaro que los hallazgos presentados en este informe son resultado de un
analisis realizado con herramientas de codigo abierto verificables, en un
entorno reproducible cuyo estado fue certificado antes de procesar cualquier
evidencia. Todos los pasos del analisis fueron registrados automaticamente
y son verificables de forma independiente.

Firma digital: [GPG signature adjunta]

---

*Generado automaticamente por Azdart v${AZDART_VERSION}*
*System Signature: $system_sig*
REPORT
}

_generate_report_en() {
  cat > "$report_file" <<REPORT
# DIGITAL FORENSIC EXPERT REPORT

---

## 1. Case Information

| Field | Value |
|-------|-------|
| Case ID | $case_id |
| Analysis type | $case_type |
| Created | $case_created |
| Report date | $report_date |
| Status | $case_status |
| Examiner | $examiner_name |

---

## 2. Analysis Environment

| Parameter | Value |
|-----------|-------|
| Platform | Azdart v${AZDART_VERSION} |
| Operating system | Azdart v${AZDART_VERSION} (NixOS $nixos_ver) |
| System Signature | \`$system_sig\` |
| Genesis Certificate | \`$genesis_hash\` |

**Environment verification:** The analysis system was verified at case
creation via a Genesis Certificate that compares the running system against
the officially published Azdart release. The System Signature uniquely
identifies the laboratory environment.

**Reproducibility:** Any party can rebuild the identical environment:
\`\`\`
git clone https://github.com/quaixar-tech/azdart && cd azdart
nix build .#iso
\`\`\`

---

## 3. Evidence Received

| File | Size | SHA-256 |
|------|------|---------|
$evidence_list

**Total artifacts:** $artifact_count

[EXAMINER FILLS: Describe how evidence was received, from whom, and
hash verification at the moment of reception]

---

## 4. Methodology

Analysis was performed using open source tools executed in a reproducible
Azdart environment. Each tool is verifiable, auditable, and its results
are independently reproducible.

[EXAMINER FILLS: Describe specific analysis steps]

### Tools used

| Tool | Version | Purpose | Verifiable result |
|------|---------|---------|-------------------|
| [EXAMINER FILLS] | | | result hash |

---

## 5. Findings

[EXAMINER FILLS: For each finding, document:]

### Finding N

| Field | Detail |
|-------|--------|
| Artifact | [file name/evidence] |
| Location | [path, offset, sector] |
| Tool | [tool that detected it] |
| Artifact hash | [SHA-256] |
| Description | [what was found] |
| Significance | [what it means for the case] |

---

## 6. Analysis Process Chain of Custody

Azdart maintains the chain of custody of the **analysis process** (not the
original evidence). Every examiner action was automatically recorded:

- **Session Player:** Complete record of every command executed
- **Hash-Chained Logs:** Each entry cryptographically linked to the previous
- **Case Seal:** Cryptographic binding of all case components

| Component | Hash |
|-----------|------|
| Case Seal (master) | \`$seal_hash\` |
| Genesis Certificate | \`$genesis_hash\` |
| System Signature | \`$system_sig\` |

**Verification:** \`azd case verify-seal ${case_id}.azd-seal\`

---

## 7. Conclusions

[EXAMINER FILLS: Conclusions based exclusively on documented findings.
Each conclusion must be traceable to a specific finding.]

---

## 8. Examiner Declaration

I declare that the findings presented in this report are the result of an
analysis performed with verifiable open source tools, in a reproducible
environment whose state was certified before any evidence was processed.
All analysis steps were automatically recorded and are independently
verifiable.

Digital signature: [GPG signature attached]

---

*Auto-generated by Azdart v${AZDART_VERSION}*
*System Signature: $system_sig*
REPORT
}
