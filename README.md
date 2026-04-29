# imdgrid
cmd line scripts to download imd data 
# IMD Rainfall Downloader

Scripts to download gridded daily rainfall NetCDF files from [IMD Pune](https://imdpune.gov.in/cmpg/Griddata/Rainfall.html).

Three equivalent implementations are provided — use whichever tool is available on your system:

| Script | Tool required | Platform |
|---|---|---|
| `imd_rainfall_download.sh` | `curl` | Linux / macOS / WSL |
| `imd_rainfall_wget.sh` | `wget` | Linux / macOS / WSL |
| `imd_rainfall_download.ps1` | `curl.exe` (built-in) | Windows PowerShell |

---

## Datasets

| Resolution | Endpoint | POST field | Coverage |
|---|---|---|---|
| 1° | `rainfallone.php` | `rainone=YEAR` | 1901–2024 |
| 0.25° | `RF25.php` | `RF25=YEAR` | — |

Each year is downloaded as a separate `.nc` (NetCDF) file.

---

## Usage

### Bash (curl)

```bash
chmod +x imd_rainfall_download.sh

# Single year, 0.25° (default)
./imd_rainfall_download.sh -y 2013

# Multiple specific years, 1°
./imd_rainfall_download.sh -y 2013 2014 2015 -res 1

# Year range, custom output directory
./imd_rainfall_download.sh -r 1901 2024 -res 0.25 -o ./imd_data

# Mix range and specific years (duplicates removed automatically)
./imd_rainfall_download.sh -r 2010 2020 -y 1990 1995 -res 0.25
```

### Bash (wget)

```bash
chmod +x imd_rainfall_wget.sh

# Single year
./imd_rainfall_wget.sh -y 2013

# Year range, 1°
./imd_rainfall_wget.sh -r 1901 2024 -res 1 -o ./imd_data
```

### PowerShell (Windows)

```powershell
# Allow script execution (run once)
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned

# Single year, 0.25°
.\imd_rainfall_download.ps1 -Years 2013

# Multiple years, 1°
.\imd_rainfall_download.ps1 -Years 2013,2014,2015 -Resolution 1

# Year range, custom output directory
.\imd_rainfall_download.ps1 -StartYear 1901 -EndYear 2024 -Resolution 0.25 -OutDir "D:\imd_data"

# Mix range and specific years
.\imd_rainfall_download.ps1 -StartYear 2010 -EndYear 2020 -Years 1990,1995 -Resolution 0.25
```

---

## Options

### Bash scripts (`-flag`)

| Flag | Description | Default |
|---|---|---|
| `-y YEAR [YEAR ...]` | One or more specific years | — |
| `-r START END` | Year range (inclusive) | — |
| `-res 1\|0.25` | Grid resolution | `0.25` |
| `-o DIR` | Output directory | current dir |
| `-s SECONDS` | Sleep between requests | `1` |
| `-h` | Help | — |

### PowerShell script (`-Parameter`)

| Parameter | Description | Default |
|---|---|---|
| `-Years INT[]` | One or more years e.g. `2013,2014` | — |
| `-StartYear INT` | Range start | — |
| `-EndYear INT` | Range end | — |
| `-Resolution STRING` | `1` or `0.25` | `0.25` |
| `-OutDir STRING` | Output directory | current dir |
| `-Sleep INT` | Seconds between requests | `1` |

---

## Output files

Files are named by resolution and year:

```
rainfall_1deg_2013.nc
rainfall_025deg_2013.nc
```

---

## Reading the data in Python

```python
import xarray as xr

# Single year
ds = xr.open_dataset("rainfall_025deg_2013.nc")
print(ds)

# All years as one dataset
ds = xr.open_mfdataset("rainfall_025deg_*.nc", combine="by_coords")

# Subset to monsoon season (JJAS) over India
rf = ds.sel(time=ds.time.dt.month.isin([6, 7, 8, 9]))
```

---

## Notes

- The scripts sleep 1 second between requests by default to avoid overloading the IMD server. Increase `-s` / `-Sleep` for large ranges.
- Files that return 0 bytes are automatically deleted and reported as failed at the end.
- The `Cookie` header in the original browser request (`ext_name=...`) is a Chrome extension fingerprint and is likely not required by the server. Test without it and remove if downloads still succeed.
- For the full 1901–2024 range (124 files) with 1s sleep, expect ~2–3 minutes total.
