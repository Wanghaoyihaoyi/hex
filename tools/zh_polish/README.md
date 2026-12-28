# Local Chinese dictation polish

This opt-in macOS experiment uses Gemma 4 E2B with MLX on Apple silicon. It edits a finished Chinese dictation before Hex commits it to paste and history. The original ASR text remains available in Raw when history is enabled. The worker never receives audio, partial transcripts or meeting recordings.

## Setup

Use an existing local snapshot of `mlx-community/gemma-4-e2b-it-4bit` in the default Hugging Face cache. If needed, obtain the weights separately with `hf download mlx-community/gemma-4-e2b-it-4bit`. The model is not bundled. The optional installation below needs uv, Python 3.12 and the MLX dependencies.

Run from the checkout for a dev build. Use `$HOME/.blood-hex/polish` for a release build containing this change. Install only a worker and environment you trust. Hex will run that code as your user and pass it dictation text.

```sh
dir="$HOME/.blood-hex-dev/polish"
mkdir -p -m 700 "$dir"
uv venv --python 3.12 "$dir/venv"
uv pip install --python "$dir/venv/bin/python" mlx-lm==0.32.2
install -m 600 tools/zh_polish/worker.py "$dir/worker.py"
```

Turn on **Labs → Chinese AI polish · 中文润色**. Leave cleanup enabled. Use automatic language detection or Chinese. The worker loads at startup or on the next dictation and unloads after five idle minutes. Turn the switch off to stop using it. There is no background login item.

## Behavior and limits

- Each enabled instance has its own child process. It exchanges single lines over an inherited socket pair. The worker loads a local checkpoint with Hugging Face offline mode enabled. No HTTP server, API key or remote fallback is involved.
- The worker precomputes only the fixed chat prefix. Each dictation runs with a private copy of that cache. The four complete acknowledgements 好的。谢谢。收到。明白了。 pass through directly. During editing, Qwen Live Words displays the completed ASR text. Only the accepted result or fallback is pasted.
- The editor targets punctuation, repeated words and fillers. It rejects substitutions, new words, changes to English tokens and digits, and most deletions. Read important messages before sending. Auto language detection uses Han characters and can mistake an all-kanji phrase for Chinese.
- The normal text is used for unsupported languages, verbatim or cleanup-disabled modes, multiline dictation, more than 320 characters or 1024 UTF-8 bytes, missing dependencies, invalid responses and timeouts (four seconds, including any remaining cold start). A cancellation discards the request and the worker.
- Test the guard with `python3 -B tools/zh_polish/test_worker.py`. After installing the dev helper, run `BLOOD_HEX_TEST_ZH_POLISH=1 ./scripts/store.sh test --show-output src/live/chinese_polish_tests.blood` for an opt-in real-model check with an in-memory clipboard. All examples are synthetic.
