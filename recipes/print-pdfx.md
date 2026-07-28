# print-pdfx — convert any PDF to PDF/X-3 with Ghostscript

## Purpose
Produce a PDF/X-3:2002 press file (CMYK, embedded output intent) from an
ordinary PDF (e.g. the weasyprint bleed PDF from recipes/print-weasyprint.md).

## Setup (done, verified 2026-07-27)
- `assets/icc/PDFX_def.ps` = copy of `/opt/homebrew/share/ghostscript/lib/PDFX_def.ps`,
  EDITED (the unedited sample references a nonexistent "ISO Coated sb.icc" and
  yields a non-compliant file):
  - `/ICCProfile (/Users/ns38/sensory-engine/assets/icc/ISOcoated_v2_bas.ICC) def`
    (absolute path required — gs resolves it relative to its CWD otherwise).
    Profile = basICColor build of ISO Coated v2, FOGRA39 characterization,
    Zlib-licensed, from Debian `icc-profiles-free_2.4` (installed by
    `setup.d/17-icc-fogra.sh`).
  - `/OutputConditionIdentifier (FOGRA39)`, OutputCondition = the ISO
    12647-2:2004/Amd 1 coated-paper wording, Info names the basICColor build.
    Verified in output: `mutool info` shows PDF/X-3:2002 and the embedded
    OutputIntent carries `OutputConditionIdentifier(FOGRA39)`.

## Verified command (gs 10.07.1)
```bash
source $HOME/sensory-engine/bin/env.sh
gs -dPDFX -dBATCH -dNOPAUSE -dNOOUTERSAVE \
   --permit-file-read=$HOME/sensory-engine/assets/icc/ \
   -sColorConversionStrategy=CMYK -sDEVICE=pdfwrite \
   -sOutputFile=out.pdf \
   $HOME/sensory-engine/assets/icc/PDFX_def.ps in.pdf
```
Exit 0 verified on the weasyprint bleed+marks PDF; output kept at
`$ASSETS_TEST/out-printdoc/weasyprint-bleed-marks-pdfx.pdf`.

## Version-specific flag (REQUIRED on gs 10.x)
`--permit-file-read=$HOME/sensory-engine/assets/icc/` — gs 10 runs with SAFER
by default and PDFX_def.ps reads the ICC file via PostScript `file`; without
the flag gs dies with `Error: /invalidfileaccess in --file--` (Permission
denied) at the ICC path. (`-dNOSAFER` also works but opens everything.)

## Assertions
```bash
mutool info out.pdf   # Info dict shows /GTS_PDFXVersion(PDF/X-3:2002)
strings/grep: GTS_PDFXVersion present, /GTS_PDFX OutputIntent present
mutool info shows page content as DevCMYK (ColorConversionStrategy worked)
pdftoppm -png -r 80 out.pdf pg   # then READ: page renders identically to input
```
Verified: version string `PDF/X-3:2002`, OutputIntent embedded, page image
6300x8100 8bpc DevCMYK, MediaBox 630x810pt (bleed geometry preserved),
raster visually identical to the input (crop marks + full-bleed ink intact).

## Gotchas
- gs defaults to PDF/X-3 (`systemdict /PDFX` unset → 3). `-dPDFX=1` /
  `-dPDFX=4` select X-1a / X-4 variants in the same def file.
- `-sColorConversionStrategy=CMYK` is mandatory; without it the def file
  prints a warning and the output is not valid PDF/X.
- Output is PDF-1.3 for X-3; transparency in the source gets flattened
  (our gradient page became one big CMYK image — expected).
