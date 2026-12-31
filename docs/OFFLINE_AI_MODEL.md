# Paddy App offline Munshi AI

## Runtime and model

- Inference runtime: `llamadart ^0.38.0`, using the native llama.cpp GGUF backend.
- Model selected for the first Android integration: `Qwen/Qwen3-0.6B-GGUF`.
- Exact artifact: `Qwen3-0.6B-Q4_K_M.gguf`.
- License: Apache-2.0.
- Published artifact size: approximately 397 MB.
- SHA-256: `b0638f08417a2d3c8652760462eb5407c6e30173cf9608ad0820757a281eea0e`.
- Runtime model asset path: `mobile/assets/models/Qwen3-0.6B-Q4_K_M.gguf`.

The mobile code verifies the model checksum, copies the bundled asset to the app's private support directory, and loads it from a local filesystem path. It never downloads model weights and does not call the cloud draft endpoint. Draft output is parsed and validated locally; it only fills the existing form. The user must still review and explicitly save the transaction.

## Important packaging status

**The 397 MB GGUF model file is not yet committed or included in the install package.** The asset directory is reserved, but currently contains only a placeholder. Until the exact verified GGUF file is added at the path above, the local AI screen will fail closed with a clear missing-model message. Do not describe the current app build as fully offline-AI-ready, and do not ask the user to install it.

The reason the model is not placed in ordinary Git history is its size. The final Android packaging milestone must bundle the exact artifact as an install-time asset (not a first-run download), verify its SHA-256, and publish an installable package with enough device storage headroom. The build helper `mobile/tool/fetch_offline_model.sh` downloads the pinned artifact during packaging and verifies the checksum before Flutter includes it. This is a build-time download only; the installed app never downloads model weights. The package will be roughly 400 MB larger before compression and native runtime overhead. Consider Android App Bundle install-time asset delivery or an equivalent installer that installs the model as part of the same installation; it must not require network access after first launch.

## Model source and verification

Source repository: https://huggingface.co/Qwen/Qwen3-0.6B-GGUF

Pinned source revision: `8e42d41f70cb6c571f58c3f31bd9287b372d97cc`

Exact artifact:
https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/8e42d41f70cb6c571f58c3f31bd9287b372d97cc/Qwen3-0.6B-Q4_K_M.gguf

Before adding the artifact:
1. Download only the exact file above.
2. Verify SHA-256 against the value recorded in `mobile/lib/local_munshi_ai.dart`.
3. Run `bash mobile/tool/fetch_offline_model.sh` from the repository root; it downloads the pinned model into `mobile/assets/models/` and verifies the checksum.
4. Run Flutter package resolution, formatting, analysis, Android release build, and a real airplane-mode inference test.
5. Test Roman Urdu and Urdu purchase/sale examples against known expected fields. Never let model output directly write financial records.

## Known limitations

- The first integration uses a small 0.6B model. Its Roman Urdu / Urdu extraction quality must be measured on real paddy vocabulary before release; model selection is not a quality guarantee.
- The existing `speech_to_text` microphone path uses the device speech-recognition service. Offline speech recognition is a separate requirement and is not proven by offline text-model inference.
- Cloud AI is not called automatically. Any future cloud fallback must be a deliberate, clearly disclosed user/admin opt-in.
