# music-cc-assets — CC/free audio asset rails (DOCUMENT-ONLY, dormant)

Status 2026-07-27: **no API keys configured, no live downloads performed.**
This recipe documents the request shapes and license terms so the lane can be
activated the moment a key lands. Nothing here has been network-verified.

## Rail 1: Freesound API (dormant — needs API key)

- Register app at https://freesound.org/apiv2/apply -> token.
- Text search with license filter (token as query param):

```bash
# CC0 only — safest for commercial use, no attribution needed
curl -G "https://freesound.org/apiv2/search/text/" \
  --data-urlencode 'query=whoosh' \
  --data-urlencode 'filter=license:"Creative Commons 0"' \
  --data-urlencode 'fields=id,name,license,username,previews,duration' \
  --data-urlencode "token=$FREESOUND_API_KEY"
```

- License filter values: `"Creative Commons 0"` (CC0, commercial_ok yes),
  `"Attribution"` (CC-BY, commercial_ok attribution), `"Attribution
  NonCommercial"` (commercial_ok **no**).
- `previews` gives directly downloadable mp3/ogg URLs (token auth is enough);
  original-quality `/sounds/<id>/download/` requires full OAuth2, not just the
  token.
- Always record `username` — CC-BY requires crediting the uploader.

## Rail 2: BBC Sound Effects archive (https://sound-effects.bbcrewind.co.uk)

- ~33k effects downloadable as WAV without a key.
- **RemArc licence: personal, educational, or research use ONLY — NOT
  commercial.** Any asset from here is `commercial_ok no`, full stop.
  Commercial use requires a separate paid licence via BBC (Pro Sound Effects).
- Treat like MusicGen output: internal demos/prototypes only.

## Rail 3: Wikimedia Commons audio

- API: `https://commons.wikimedia.org/w/api.php` with
  `action=query&generator=search&gsrsearch=filetype:audio <terms>&prop=imageinfo&iiprop=url|extmetadata&format=json`
  — `extmetadata.LicenseShortName` carries the license.
- Mixed licenses per file: CC0/public domain (commercial_ok yes), CC-BY /
  CC-BY-SA (commercial_ok attribution — SA also obligates share-alike on
  derivatives), and some non-free — **check per file**, never assume.
- No key needed; set a descriptive User-Agent (Wikimedia policy).

## Attribution tracking convention (mandatory)

Every downloaded asset gets a ledger row in `$AUDIO_LEDGER` at download time:

```
iso_date  file  tool  model/voice  license  commercial_ok
2026-XX-XX  $AUDIO/assets/cc/whoosh-freesound-12345.mp3  freesound-api  author=<username>;id=12345  CC-BY-4.0  attribution
```

- Put the author + source id in the model/voice column so the attribution
  string can always be reconstructed: "<name>" by <username>, freesound.org,
  CC-BY 4.0.
- commercial_ok vocabulary: `yes` (CC0/PD), `attribution` (CC-BY/CC-BY-SA —
  ship the credit), `no` (any NC, all BBC RemArc).
- Never mix a `no` asset into a deliverable marked commercial — grep the
  ledger before mixdown.
