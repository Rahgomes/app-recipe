# Help center from your E2E runs

**Goal:** every journey a person can do in the app has a short narrated video and a written step
by step, made from the same E2E flow that tests it, so help never drifts from the app.
**Gate:** each journey in the help center has a green E2E run behind it, and a test fails when the
written steps and the narration go out of sync.

Recording help videos by hand is slow and they go stale with the next release. An E2E flow already
walks the journey on a real emulator with seeded data: record it, cut it at the steps, add a voice
and captions, and you get a help video that is regenerated whenever the screen changes. Checked in
December 2026.

## 1. What a journey is

One journey per thing a person wants to get done ("book an appointment and send the reminder",
"receive a payment", "close the day"), not per screen. Each journey has:

| Field | What it holds |
| --- | --- |
| `id` | Stable slug, also the URL (`/help/book-appointment`) and the analytics id |
| `title` | What the person wants, in their words |
| `flow` | The E2E flow that records it (`.maestro/r02-book-appointment.yaml`) |
| `steps[]` | One per visible action: `id`, `say` (narration), `from`/`to` (seconds, filled by the timing tool), `shot` (screenshot name used as thumbnail) |
| `track` | Group in the help center ("First steps", "Money", "Clients") |

Keep the journey file in the repo next to the flow (`docs/help/journeys/<id>.json`). Admin-only
journeys stay out of the public help center.

## 2. The pipeline

| Step | Input | Output | Tool |
| --- | --- | --- | --- |
| 1. Record | E2E flow with `startRecording`/`stopRecording` and a `takeScreenshot` per step | `.mp4` + screenshots + the runner's command log | Maestro on the CI emulator, a profile with a phone-sized screen |
| 2. Time | Command log + journey file | `from`/`to` per step written back into the JSON | Small script: each step starts at the timestamp of its screenshot |
| 3. Voice | `say` per step | One audio clip per step | Any TTS (see the table below) |
| 4. Assemble | Video + clips + timings | Final `.mp4`, `.vtt` captions, cover and one thumbnail per step | ffmpeg: speed up idle parts, hold the frame while the voice finishes |
| 5. Check | Thumbnails + captions | Approve or redo | Look at every thumbnail and read the `.vtt`: no test data, no test codes |
| 6. Publish | Files + journey JSON | Help page with the video, steps that seek the video, written steps | Static site; files under `public/help/` |

Rules that came from real runs:

- **The recording profile is fixed** (one device size, one font scale, animations off). A help
  video from a tiny emulator screen looks broken on the site.
- **Seed the data the video shows**: realistic names, prices and dates, created by a per-flow seed
  script, never data typed by the test with suffixes like "client 12" or "test-A1". Test codes visible
  in a help video look like bugs to the person watching.
- **One step = one visible action.** Narration says what to tap and why, in the person's language,
  one or two short sentences. A step longer than about 12 seconds is two steps.
- **Pick the thumbnail on purpose** (`"shot": "<screenshot name>"`): the moment the result is
  visible, not the moment before the tap.
- **Dismiss tips and permission prompts in the flow** before recording starts, or they end up in
  the video.

## 3. The written step by step is tested

Video is not enough: people skim, search and use screen readers. Each journey also has a written
step by step, one sentence per step, kept in the site's code.

- A unit test checks that every journey has exactly as many written sentences as video steps, so a
  new step in the flow breaks the build until the text follows.
- Each written step is a button that seeks the video to that step (`aria-current="step"` on the
  active one) and the captions file is linked as a `<track kind="captions">`.
- The help page passes the same accessibility checks (axe) as the rest of the site, with a longer
  test timeout: video pages are heavy.

## 4. The help center itself

| Piece | Why |
| --- | --- |
| Tracks with an order ("Start here" first) | People look for a path, not a list of 30 videos |
| Search over titles and written steps | Most visits come with a question already typed |
| A concepts box per journey ("What is a recurring client?") | Answers the word the person did not know, inside the step where it appears |
| Opening from the app with the same URL plus `?from=app` | Shows a "Back to the app" button and counts app visits apart from web visits |
| `noindex` while in test, then in the sitemap | Search engines do not index unfinished help |
| A view counter per journey | Tells which help is used and which journey confuses people |

The view counter is a public endpoint, so it accepts only ids from a closed list kept in shared
code (the same list the site renders). Anything else is rejected, so nobody can create counters.

## 5. Tools to compare

| Need | Options | Notes |
| --- | --- | --- |
| Recording | Maestro (`startRecording`), Detox + `adb screenrecord`, Playwright video for web journeys | Maestro records the same flow that tests the journey: one source |
| Voice (TTS) | OpenAI TTS, ElevenLabs, Google Cloud Text-to-Speech, Azure Speech, models hosted on fal or Replicate | Pick one voice per language and keep it; check the terms allow commercial use of generated audio |
| Caption timing | Your own timings from step 2, or Whisper (local or hosted) on the final audio | Timings from the flow are exact and free |
| Assembly | ffmpeg | `setpts` to speed up idle frames, `tpad` to hold a frame, `drawtext` only if the brand wants titles |
| Hosting | The app's own site (static files), a video CDN when videos get large | A 1 minute journey at 720p is usually under 5 MB |

## 6. Cost and when to regenerate

- Regenerate a journey when its flow or any screen in it changes: the flow is the trigger. The
  impact map (`recipe/e2e-at-scale.md`, section 7) lists the videos whose screens changed, so the
  batch that touches a screen knows which videos to redo.
- Run the recording flows in small batches (about 3 per CI run) with the video profile; heavier
  batches crash emulators (see `recipe/e2e-at-scale.md`).
- TTS for a whole help center is usually a few dollars; the real cost is CI minutes. Do not record
  on every push: record when the journey changes.

## Where it fits in the recipe

| Stage | Work |
| --- | --- |
| 2 | Each journey J## gets a help id and a track |
| 9 | The vertical slice's journeys get their first help video |
| 10 | Recording flows run with the E2E suite; the step count test lives in the site's unit tests |
| 14 | Help center linked from the store listing and the About screen before the closed test |
| 15 | Views per journey read with support tickets: a journey with many views and many tickets needs a better screen, not a better video |
