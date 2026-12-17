# Changelog

This project follows [Semantic Versioning](https://semver.org/).

## [0.2.3] - 2026-12-17

Needs BrilliantKit 0.10.0.

- BrilliantKit's Gemini product is now `BrilliantGemini`, with `GeminiSession` in place of `VoiceSession`; Athena follows the rename.
- Fix (from BrilliantKit): after a conversation, the glasses' microphone settings go back to what they were before it.
- Tests: the live Gemini test sends the glasses' microphone as LC3, as the glasses do since BrilliantKit 0.8.0. It had been sending plain PCM, which Gemini could not hear. All five live conversations pass again.

## [0.2.2] - 2026-12-16

Needs BrilliantKit 0.9.0. No change to what you see.

- BrilliantKit's Gemini conversation is now its own product, `BrilliantKitGemini`; Athena adds it and imports it where it talks to Gemini.

## [0.2.1] - 2026-12-16

Needs BrilliantKit 0.8.1. Proven in the emulator only.

- Fix: when the glasses drop or restart mid-answer, the rest of the answer plays on the iPhone, and the conversation ends normally afterwards instead of staying open.
- Fix: one "Wake when I speak" setting holds for every idle sleep, whatever sleep a quiet wake asked for.
- Fix: a press on glasses that slept because the phone was gone shows NO PHONE CONNECTED again.
- Docs: the real-glasses checklist says what to do if the speaker link wedges.

## [0.2.0] - 2026-12-16

Needs BrilliantKit 0.8.0. Proven in the emulator only; [real glasses still to check](docs/on-real-glasses.md).

- New: replies play from the glasses' own speaker. Without glasses, or with Play on the glasses off in Settings, they play on the iPhone or headphones.
- New: talk over a reply on the glasses and it stops and listens (the glasses cancel their own echo).
- New: the glasses sleep after 30 seconds without a conversation. A press wakes them and starts a conversation; so does talking near them, unless Wake when I speak is off. A sound with nobody speaking ends after 6 seconds and the glasses sleep again.
- New: Text position in Settings moves the text on the lens, and is kept.
- New: a warning, with how to update in Noa, when the glasses' firmware is older than 0.8.35.
- Changed: the glasses' microphone sound is compressed (LC3) over the link.

## [0.1.4] - 2026-12-04

Needs BrilliantKit 0.7.5.

- New: looks things up with Google Search when an answer needs current facts, such as weather, news, scores and places. Google's search suggestions show under those answers.
- New: "here" and "near me" work, using the iPhone's approximate location if you allow it. Otherwise it asks where you are.

## [0.1.3] - 2026-12-04

Needs BrilliantKit 0.7.4.

- Fix: you can talk over an answer on the iPhone, and it stops and listens.
- Fix: Hush stops the whole answer, not just the part already received.

## [0.1.2] - 2026-12-04

First version to hold conversations with the real Gemini service, through a virtual Halo. Needs BrilliantKit 0.7.3.

- Fix: answers about a photo were made up, because Gemini never saw it. Photos taken with a double press got no answer.
- Changed: uses `gemini-4-live`. The model choice is gone from Settings, because the other one cannot see photos.
- Fix: says goodbye once, and the microphone goes off sooner.
- New: `scripts/live-test.sh` runs a real conversation with your own key.

## [0.1.1] - 2026-12-04

First public version, under the MIT license. Needs BrilliantKit 0.7.2.

- Fix: a muted conversation stays muted when the glasses drop and reconnect, and muting discards sound not yet sent.
- Signing team and bundle ID come from `Local.xcconfig`, so anyone can run it on their own iPhone.

## [0.1.0] - 2026-12-04

First version for Halo. Not yet run on glasses or against the real Gemini service.

- Talk through the glasses or the iPhone; replies are spoken and shown on the lens.
- One photo when a question needs it, or on a double press.
- The microphone is on only during a conversation, which ends on a press, when you say you're done, or after 60 quiet seconds.
- Photos stay in memory and are dropped when the conversation ends. The Gemini key is in the Keychain.
- Choose a pair once by name; only that pair is used.
