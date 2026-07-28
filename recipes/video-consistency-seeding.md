# video-consistency-seeding — character/world-consistent AI video via image-gen reference stacks

**Proven 2026-07-28** on the "Keeper of the Foundry" production. The single
biggest quality unlock for multi-shot AI video: never let the video model
invent your character or world twice. Design them ONCE with image generation,
then anchor every video generation to the same reference stack.

## The pipeline (all verified)

1. **Design anchors with Nano Banana Pro** (`gemini-3-pro-image`, editing-arena
   #1 — its multi-image conditioning is the consistency workhorse):
   - CHARACTER sheet: one canonical portrait. Prompt for "memorable and
     repeatable" design language.
   - ENVIRONMENT plate: generate it *conditioned on the character image*
     (pass the character as `inline_data` + text: "using the exact same visual
     world as this reference…") — palette/architecture/lighting carry over.
   - OBJECT/PROP states: for story arcs, generate the prop's key states
     (e.g. raw→finished) the same conditioned way.
   Verify the pack with a side-by-side montage READ as pixels before spending
   video dollars.

2. **Upload anchors to fal CDN** (no sdk needed):
   ```
   POST https://rest.alpha.fal.ai/storage/upload/initiate
        -H "Authorization: Key $FAL_KEY" '{"file_name":…,"content_type":…}'
   PUT  <upload_url> --data-binary @file      # then use <file_url>
   ```

3. **Generate with `bytedance/seedance-2.0/reference-to-video`** (fal):
   - `image_urls`: up to **9 reference images**, addressed in the prompt as
     `@Image1, @Image2…` (order = array order). Total files ≤ 12 across
     modalities (also takes ≤3 videos / ≤3 audio refs).
   - Declare roles explicitly in the prompt: "@Image1 is the foundry.
     @Image2 is The Keeper…" then direct the shot.
   - `duration`: "4"–"15" (or "auto"); `resolution` up to "4k";
     `aspect_ratio` incl. "21:9"; **`generate_audio: true` costs nothing
     extra** — describe the soundscape at the end of the prompt ("AUDIO: …")
     and you get usable diegetic SFX/ambience (probe verified: non-silent,
     PANNs = music/mechanical, matched the prompt).
   - Queue+poll; download with **curl** (python urllib needs the
     SSL_CERT_FILE/certifi export — forgot once, failed once).

4. **Verify fidelity before assembly**: extract 3 frames per shot, Read them
   NEXT TO the reference — judge same-character/same-world explicitly.
   Extract each shot's last frame: chain it as an extra reference into the
   next shot when lighting continuity matters more than parallel speed.

## Measured facts (2026-07-28)
- Probe: 8s 1080p ref-to-video returned h264+aac 44.1kHz, character fidelity
  essentially perfect off ONE reference portrait (same face/hands/materials,
  same foundry geography), prompt-directed audio present.
- fal pricing metered per unit ($0.014/unit class) — video spend lands well
  under Kling pro for equivalent length; confirm per endpoint with
  `get_pricing` before submitting (doctrine).
- Seedance 2.5+ (BytePlus first, fal later) raises refs to ~50 and 30s shots —
  same recipe, bigger stack; see RAILS.md Seedance section.

## Anti-patterns
- Prompt-only "same character as before" across independent generations —
  drifts immediately; that's what references are for.
- Re-describing the character in prose while ALSO passing the reference —
  keep prose direction about ACTION/CAMERA/AUDIO, let images carry identity.
- Trusting consistency without the side-by-side Read. Nothing ships unseen.

## Veo 3.1 ingredients lane (probed 2026-07-28 — the VALUE identity lane)

**Verdict: ~95% of Seedance's identity fidelity at ~1/6 the price** ($0.10/s
Fast 720p vs Seedance's $0.68/s 1080p). Native audio included. Adopt as the
DEFAULT character-consistent lane; Seedance standard = hero shots needing the
last 5% of identity lock or video_urls motion transfer (which Veo lacks —
Gemini API extends Veo-generated videos ONLY, never arbitrary uploads).

**The docs are wrong — working request shape (veo-3.1-fast-generate-preview,
predictLongRunning):**
- `instances[0].referenceImages[] = {"image": {"bytesBase64Encoded": "<b64>",
  "mimeType": "image/png"}, "referenceType": "asset"}` — the documented
  `inlineData` shape 400s ("isn't supported by this model").
- `parameters.durationSeconds` must be a NUMBER (8) — refs force 8s (4/6 reject).
- Max 3 refs; refs CANNOT combine with `image`/`lastFrame` conditioning.
- Poll operation → download via curl immediately (~2-day retention).

**Prop-ref literalism:** Veo inserts asset refs AT REFERENCE SCALE — the
artifact ref became a head-sized globe where the prompt said "small mote."
Pass only CHARACTER/ENVIRONMENT refs; describe props in text unless you want
them literal. Ladder: Veo Fast (identity default) → Seedance mini/fast
(drafts w/ motion refs) → Seedance std via BytePlus (hero) → Wan VACE /depth
(geometry lock).
