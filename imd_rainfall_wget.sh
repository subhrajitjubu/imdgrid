#!/bin/bash
# IMD Rainfall Downloader (wget version)
# Downloads gridded rainfall NetCDF files from IMD Pune
# Supports 1° (rainfallone.php) and 0.25° (RF25.php) datasets
#
# Usage examples:
#   ./imd_rainfall_wget.sh -y 2013
#   ./imd_rainfall_wget.sh -y 2013 2014 2015 -res 1
#   ./imd_rainfall_wget.sh -r 1901 2024 -res 0.25 -o ./imd_data

set -euo pipefail

# ── Defaults ─────────────────────────────────────────────────────────────────
RESOLUTION="0.25"
YEARS=()
OUTDIR="."
SLEEP=1

# ── Usage ─────────────────────────────────────────────────────────────────────
usage() {
  cat <<EOF
IMD Rainfall Downloader (wget)

Usage: $0 [OPTIONS]

Options:
  -y YEAR [YEAR ...]   One or more years       e.g. -y 2013 2014 2015
  -r START END         Year range inclusive    e.g. -r 1901 2024
  -res RESOLUTION      Grid resolution: 1 or 0.25 (default: 0.25)
  -o OUTDIR            Output directory (default: current dir)
  -s SECONDS           Sleep between requests (default: 1)
  -h                   Show this help

Examples:
  $0 -y 2013
  $0 -y 2013 2014 2015 -res 1
  $0 -r 1901 2024 -res 0.25 -o ./imd_data
  $0 -r 2010 2020 -y 1990 1995 -res 0.25
EOF
  exit 0
}

# ── Argument parsing ──────────────────────────────────────────────────────────
if [ $# -eq 0 ]; then usage; fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    -y)
      shift
      while [[ $# -gt 0 && "$1" =~ ^[0-9]{4}$ ]]; do
        YEARS+=("$1"); shift
      done
      ;;
    -r)
      START=$2; END=$3; shift 3
      for y in $(seq "$START" "$END"); do YEARS+=("$y"); done
      ;;
    -res)
      RESOLUTION="$2"; shift 2
      ;;
    -o)
      OUTDIR="$2"; shift 2
      ;;
    -s)
      SLEEP="$2"; shift 2
      ;;
    -h|--help)
      usage
      ;;
    *)
      echo "Unknown option: $1"; usage
      ;;
  esac
done

if [ ${#YEARS[@]} -eq 0 ]; then
  echo "Error: no years specified."; usage
fi

if [[ "$RESOLUTION" != "1" && "$RESOLUTION" != "0.25" ]]; then
  echo "Error: -res must be 1 or 0.25"; exit 1
fi

# Deduplicate and sort years
mapfile -t YEARS < <(printf '%s\n' "${YEARS[@]}" | sort -un)

mkdir -p "$OUTDIR"

# ── Common wget headers ───────────────────────────────────────────────────────
WGET_HEADERS=(
  --header="Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8"
  --header="Accept-Language: en-US,en;q=0.9"
  --header="Cache-Control: no-cache"
  --header="Connection: keep-alive"
  --header="Content-Type: application/x-www-form-urlencoded"
  --header="DNT: 1"
  --header="Pragma: no-cache"
  --header="Sec-Fetch-Dest: document"
  --header="Sec-Fetch-Mode: navigate"
  --header="Sec-Fetch-Site: same-origin"
  --header="Sec-Fetch-User: ?1"
  --header="Upgrade-Insecure-Requests: 1"
  --header="User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36"
  --header="Cookie: ext_name=ojplmecpdpgccookcobabopnaifgidhf"
)

# ── Summary header ────────────────────────────────────────────────────────────
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "IMD Rainfall Downloader (wget)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Resolution : ${RESOLUTION}°"
echo "Years      : ${YEARS[*]}"
echo "Output dir : ${OUTDIR}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ── Download function ─────────────────────────────────────────────────────────
FAILED=()

download_year() {
  local year=$1
  local url payload outfile label origin referer

  if [[ "$RESOLUTION" == "1" ]]; then
    url="https://www.imdpune.gov.in/cmpg/Griddata/rainfallone.php"
    payload="rainone=${year}"
    outfile="${OUTDIR}/rainfall_1deg_${year}.nc"
    label="[1°]"
    origin="https://www.imdpune.gov.in"
    referer="https://www.imdpune.gov.in/"
  else
    url="https://imdpune.gov.in/cmpg/Griddata/RF25.php"
    payload="RF25=${year}"
    outfile="${OUTDIR}/rainfall_025deg_${year}.nc"
    label="[0.25°]"
    origin="https://imdpune.gov.in"
    referer="https://imdpune.gov.in/"
  fi

  echo -n "${label} ${year} → $(basename "$outfile") ... "

  wget -q \
    "${WGET_HEADERS[@]}" \
    --header="Origin: ${origin}" \
    --header="Referer: ${referer}" \
    --post-data="${payload}" \
    -O "$outfile" \
    "$url" 2>/dev/null

  local size
  size=$(wc -c < "$outfile" 2>/dev/null || echo 0)

  if [[ "$size" -gt 0 ]]; then
    echo "OK (${size} bytes)"
  else
    echo "FAILED (0 bytes)"
    rm -f "$outfile"
    return 1
  fi
}

# ── Main loop ─────────────────────────────────────────────────────────────────
for year in "${YEARS[@]}"; do
  if ! download_year "$year"; then
    FAILED+=("$year")
  fi
  sleep "$SLEEP"
done

# ── Summary ───────────────────────────────────────────────────────────────────
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
SUCCEEDED=$(( ${#YEARS[@]} - ${#FAILED[@]} ))
echo "Done: ${SUCCEEDED}/${#YEARS[@]} files downloaded to ${OUTDIR}"

if [ ${#FAILED[@]} -gt 0 ]; then
  echo "Failed years: ${FAILED[*]}"
  exit 1
fi
