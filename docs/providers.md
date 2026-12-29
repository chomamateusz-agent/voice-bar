# Transcription providers

Verified against public docs on 2026-12-16.

Model lists below mirror `ModelCatalog`, not every model offered by a vendor. Limits are vendor upload limits, not app guarantees. Connection checks verify access to a listing endpoint; they do not prove transcription permission or available credit. Restricted keys may fail a listing check despite allowing transcription (scope behavior is **UNVERIFIED**).

## ElevenLabs

| Item | Contract |
| --- | --- |
| Endpoint | `POST https://api.elevenlabs.io/v1/speech-to-text` |
| Authentication | `xi-api-key: <key>` |
| Request / response | Multipart: `model_id`, WAV `file`, optional `language_code`; auto omits language. Reads `text`. |
| Catalog models | `scribe_v2` (current app default, previous generation); `scribe_v3` (current batch flagship); `scribe_v1` (deprecated, no removal date stated). |
| Key test | `GET https://api.elevenlabs.io/v1/models`; auth/scope requirements for this listing are **UNVERIFIED**. |
| Limits / caveats | Audio ≥100 ms, file <5 GB. Vendor logging defaults on; zero-retention option is enterprise-only. Error 422 validation arrays are documented; 401/403 body shapes and optional audio-event/diarization defaults are **UNVERIFIED**. |

Sources: [convert](https://elevenlabs.io/docs/api-reference/speech-to-text/convert), [models](https://elevenlabs.io/docs/overview/models), [list models](https://elevenlabs.io/docs/api-reference/models/list).

## OpenAI

| Item | Contract |
| --- | --- |
| Endpoint | `POST https://api.openai.com/v1/audio/transcriptions` |
| Authentication | `Authorization: Bearer <key>` |
| Request / response | Multipart: `model`, WAV `file`, `response_format=json`; optional `language`, or `languages[]` for `gpt-transcribe`; auto omits both. Reads `text`. |
| Catalog transcription models | `gpt-4o-transcribe`, `whisper-1` (deprecated, shutdown 2027-02-26); `gpt-4o-mini-transcribe` (guide groups it with retiring models; exact shutdown-table coverage **UNVERIFIED**); `gpt-transcribe` (current recommendation; Polish support not explicitly stated, **UNVERIFIED**). Catalog defaults are unchanged. |
| Catalog enhancement model | `gpt-6-luna` (Chat Completions supported; Polish cleanup quality **UNVERIFIED**). |
| Key test | `GET https://api.openai.com/v1/models`; restricted-key listing permission **UNVERIFIED**. |
| Limits / caveats | 25 MB per audio file; WAV accepted. `gpt-transcribe` uses JSON here; its complete output-format list is **UNVERIFIED**. |

Sources: [transcriptions](https://developers.openai.com/api/reference/resources/audio/subresources/transcriptions/methods/create), [speech-to-text](https://developers.openai.com/api/docs/guides/speech-to-text), [deprecations](https://developers.openai.com/api/docs/deprecations), [GPT-6 Luna](https://developers.openai.com/api/docs/models/gpt-6-luna).

## Groq

| Item | Contract |
| --- | --- |
| Endpoint | `POST https://api.groq.com/openai/v1/audio/transcriptions` |
| Authentication | `Authorization: Bearer <key>` |
| Request / response | OpenAI-compatible multipart: `model`, WAV `file`, `response_format=json`, optional `language`; auto omits language. Reads `text`. |
| Catalog transcription models | `whisper-large-v3-turbo`, `whisper-large-v3` (production; no deprecation listed). |
| Catalog enhancement models | `openai/gpt-oss-20b`, `openai/gpt-oss-120b` (production; Polish cleanup quality **UNVERIFIED**). |
| Key test | `GET https://api.groq.com/openai/v1/models` |
| Limits / caveats | 25 MB direct upload; 100 MB developer-tier files require URL upload, which this client does not implement. Minimum billing 10 s. Error JSON shape **UNVERIFIED**; shared parser accepts OpenAI-style errors. |

Sources: [speech-to-text](https://console.groq.com/docs/speech-to-text), [models](https://console.groq.com/docs/models), [deprecations](https://console.groq.com/docs/deprecations).

## Deepgram

| Item | Contract |
| --- | --- |
| Endpoint | `POST https://api.deepgram.com/v1/listen?model=<model>&smart_format=true&punctuate=true` |
| Authentication | `Authorization: Token <key>` |
| Request / response | Raw WAV body, `Content-Type: audio/wav`; query `language=pl/en`, or `detect_language=true` for auto. Reads `results.channels[0].alternatives[0].transcript`. |
| Catalog model | `nova-3` (supports Polish). |
| Key test | `GET https://api.deepgram.com/v1/projects`; member-scope key access **UNVERIFIED**. |
| Limits / caveats | 2 GB; processing beyond 10 minutes may return 504. Errors include `err_code` / `err_msg`. Whether `smart_format` alone implies punctuation is **UNVERIFIED**; both flags are sent. |

Sources: [listen](https://developers.deepgram.com/reference/speech-to-text/listen-pre-recorded), [models/languages](https://developers.deepgram.com/docs/models-languages-overview), [errors](https://developers.deepgram.com/docs/errors), [projects](https://developers.deepgram.com/reference/manage/projects/list).

## Google Gemini

| Item | Contract |
| --- | --- |
| Endpoint | `POST https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent` (legacy, still supported). |
| Authentication | `x-goog-api-key: <key>`; never a URL parameter. |
| Request / response | JSON `contents[].parts`: Polish verbatim-only instruction + `inlineData` (`mimeType=audio/wav`, base64 `data`); `generationConfig.temperature=0`. Dedicated `gemini-transcribe*` adds `audioTranscriptionConfig` (optional `languageCode`) and joins `audioTranscription.text`, falling back to part `text`. General models concatenate part `text`. Snake-case transcription responses are also accepted; unrelated `inlineData` / `inline_data` response parts are ignored. |
| Catalog transcription models | `gemini-transcribe-1` (stable dedicated STT; Polish supported); `gemini-3.8-flash` (stable, audio input **UNVERIFIED**); `gemini-4-hydrogen` (stable, audio input supported). |
| Catalog enhancement model | `gemini-3.8-flash` (stable). |
| Key test | `GET https://generativelanguage.googleapis.com/v1beta/models`; listing auth header **UNVERIFIED** on its reference page. |
| Limits / caveats | Inline audio `generateContent` request total ≤20 MB (re-checked 2026-12-29 on `aistudio.google.com/docs/audio?generate-content=true`; general `file-input-methods` table lists up to 100 MB varying by file type/model while the CLI caps inline at 20 MB with base64). Files API is not implemented; a 10-minute 16 kHz mono WAV (~19.2 MB raw, ~25.6 MB base64 JSON) exceeds 20 MB, so the client checks total serialized request size ≤20 MB before sending and leaves the take in History for retry with another provider. Dedicated model: up to 8 hours audio, subject to upload limits. REST inline audio JSON and dedicated-model configuration details are inferred / **UNVERIFIED**; supplied research describes `languageCodes`, while this client's assigned contract uses `languageCode`, requiring a live compatibility check. HTTP error shape **UNVERIFIED**; parser accepts Google-standard `error.message`. |

Sources: [audio](https://aistudio.google.com/docs/audio?generate-content=true), [transcribe](https://aistudio.google.com/docs/transcribe?generate-content=true), [Gemini Transcribe 1](https://aistudio.google.com/docs/models/gemini-transcribe-1), [models](https://aistudio.google.com/docs/models), [model API](https://aistudio.google.com/api-reference/models).
