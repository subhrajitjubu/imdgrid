#!/bin/bash
# IMD Rainfall Downloader
# Downloads gridded rainfall NetCDF files from IMD Pune
# Supports 1° (1901–2024) and 0.25° (resolution option) datasets

set -euo pipefail

# ── Defaults ────────────────────────────────────────────────────────────────
RESOLUTION="0.25"   # "1" or "0.25"
YEARS=()
OUTDIR="."
SLEEP=1

# ── Usage ───────────────────────────────────────────────────────────────────
usage() {
  cat <<EOF
Usage: $0 [OPTIONS] -y YEAR [YEAR2 ...]
       $0 [OPTIONS] -r START_YEAR END_YEAR

Options:
  -y YEAR [YEAR ...]   One or more years (e.g. -y 2013 2014 2015)
  -r START END         Year range inclusive (e.g. -r 1901 2024)
  -res RESOLUTION      Grid resolution: 1 or 0.25 (default: 0.25)
  -o OUTDIR            Output directory (default: current dir)
  -s SECONDS           Sleep between requests in seconds (default: 1)
  -h                   Show this help

Examples:
  $0 -y 2013
  $0 -y 2013 2014 2015 -res 1
  $0 -r 1901 2024 -res 0.25 -o ./imd_data
EOF
  exit 1
}

# ── Argument parsing ─────────────────────────────────────────────────────────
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

mkdir -p "$OUTDIR"

# ── Common curl headers ──────────────────────────────────────────────────────
COMMON_HEADERS=(
  -H 'Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8'
  -H 'Accept-Language: en-US,en;q=0.9'
  -H 'Cache-Control: no-cache'
  -H 'Connection: keep-alive'
  -H 'Content-Type: application/x-www-form-urlencoded'
  -b 'ext_name=ojplmecpdpgccookcobabopnaifgidhf'
  -H 'DNT: 1'
  -H 'Pragma: no-cache'
  -H 'Sec-Fetch-Dest: document'
  -H 'Sec-Fetch-Mode: navigate'
  -H 'Sec-Fetch-Site: same-origin'
  -H 'Sec-Fetch-User: ?1'
  -H 'Upgrade-Insecure-Requests: 1'
  -H 'User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36'
)

# ── Download function ────────────────────────────────────────────────────────
download_year() {
  local year=$1
  local outfile

  if [[ "$RESOLUTION" == "1" ]]; then
    outfile="${OUTDIR}/rainfall_1deg_${year}.nc"
    url="https://www.imdpune.gov.in/cmpg/Griddata/rainfallone.php"
    payload="rainone=${year}"
    echo -n "[1°] ${year} → ${outfile} ... "
  else
    outfile="${OUTDIR}/rainfall_025deg_${year}.nc"
    url="https://imdpune.gov.in/cmpg/Griddata/RF25.php"
    payload="RF25=${year}"
    echo -n "[0.25°] ${year} → ${outfile} ... "
  fi

  http_code=$(curl -s -o "$outfile" -w "%{http_code}" \
    "${COMMON_HEADERS[@]}" \
    -H "Origin: $(echo $url | grep -oP 'https://[^/]+')" \
    -H "Referer: $(echo $url | grep -oP 'https://[^/]+')" \
    --data-raw "$payload" \
    "$url")

  size=$(wc -c < "$outfile")

  if [[ "$http_code" == "200" && "$size" -gt 0 ]]; then
    echo "OK (${size} bytes)"
  else
    echo "FAILED (HTTP ${http_code}, ${size} bytes)"
    rm -f "$outfile"
  fi
}

# ── Main loop ────────────────────────────────────────────────────────────────
echo "Resolution : ${RESOLUTION}°"
echo "Years      : ${YEARS[*]}"
echo "Output dir : ${OUTDIR}"
echo "────────────────────────────────"

FAILED=()
for year in "${YEARS[@]}"; do
  download_year "$year"
  sleep "$SLEEP"
done

# ── Summary ──────────────────────────────────────────────────────────────────
echo "────────────────────────────────"
echo "Done. Files in: ${OUTDIR}"

# Check for any missing files
for year in "${YEARS[@]}"; do
  if [[ "$RESOLUTION" == "1" ]]; then
    f="${OUTDIR}/rainfall_1deg_${year}.nc"
  else
    f="${OUTDIR}/rainfall_025deg_${year}.nc"
  fi
  [ ! -f "$f" ] && FAILED+=("$year")
done

if [ ${#FAILED[@]} -gt 0 ]; then
  echo "FAILED years: ${FAILED[*]}"
  exit 1
fi
