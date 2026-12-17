# Athena

An iPhone app that puts a conversational assistant on Brilliant Labs Halo glasses. Press the button, ask out loud, read the answer on the lens and hear it from the glasses. Ask about something in front of you and it takes one photo. Ask about weather, news or places nearby and it looks them up with Google Search. It also works on the iPhone alone, without photos.

Unofficial. Not affiliated with or endorsed by Brilliant Labs or Google; product names belong to their owners.

**Status: 0.2.2, early.** It holds real conversations with Gemini, photos included, through Brilliant's emulated Halo in the simulator. On an iPhone it has had its first spoken conversations. It has not yet run on real glasses, so replies from the glasses' speaker, talking over them, and sleeping and waking are proven only in the emulator. [What is left to prove](docs/on-real-glasses.md).

## Run it

You need Xcode 16 or newer, an iPhone with iOS 17 or newer, and a Gemini API key from [Google AI Studio](https://aistudio.google.com). Nearly all the code is in [BrilliantKit](https://github.com/justintormey/BrilliantKit), which goes beside this folder:

```
git clone https://github.com/justintormey/BrilliantKit
git clone https://github.com/justintormey/athena
cd athena
```

To run on an iPhone, create `Local.xcconfig` with your own team and a bundle ID of your own. The simulator does not need it.

```
DEVELOPMENT_TEAM = YOURTEAMID
ATHENA_BUNDLE_ID = com.yourname.Athena
```

Open `Athena.xcodeproj` and run it. Paste your key in Settings and connect the glasses there.

Before first use, update the glasses with Brilliant's Noa app (firmware 0.8.35 or newer). Then, in Noa, forget the glasses and close Noa: glasses talk to one app at a time. Athena warns you when the firmware is older.

| Button | |
|---|---|
| Once | Start or end a conversation |
| Twice | Take a photo during one |
| Held 2 seconds | Turns the glasses off (Halo's own behavior) |

Replies play from the glasses' own speaker, and you can talk over one to stop it. Without glasses they play on the iPhone or your headphones; Settings can keep them on the iPhone. After 30 seconds without a conversation the glasses sleep. A press wakes them and starts a conversation, and so does talking near them, unless Wake when I speak is off. Words said before the tone may be missed. Settings also moves the text on the lens.

## Privacy

- During a conversation, your microphone's sound, any photos and the Personality text in Settings go to Google. Outside one, nothing is sent.
- When an answer needs current facts, Gemini searches Google. Past a free monthly allowance, [Google charges your key for searches](https://ai.google.dev/gemini-api/docs/pricing).
- If you allow location, Athena finds your neighborhood and city during a conversation, using Apple's place lookup. It goes to Google only when a question depends on where you are, and is forgotten when the conversation ends. iOS gives no location to a conversation started with the phone locked, so Athena asks where you are.
- On Gemini's free tier, people at Google may read what is sent. [Google's terms](https://ai.google.dev/gemini-api/terms) also have rules about age and region, which matter if you give the app to others.
- The key is kept in the iPhone's Keychain. Photos stay in memory and are dropped when the conversation ends. The last transcript stays in memory until the next conversation or until the app closes.
- The lens shows the wearer when the microphone or camera is on. People around you get no signal from Athena.
- With Wake when I speak on, sleeping glasses listen for a loud sound, on the glasses only. A sound that wakes them starts a conversation: the glasses' microphone turns on, the tone plays, and what is said goes to Google like any conversation. If nobody speaks within 6 seconds it ends and the glasses sleep again. Turn it off in Settings and only the button wakes them.

## Test and change it

`scripts/test.sh` runs the tests with a stand-in for Gemini. It needs Python 3.10 or newer.

`GEMINI_API_KEY=... scripts/live-test.sh` holds a short real conversation through a virtual Halo, using recorded speech. It uses your key and costs a little.

To use the app in the simulator with a virtual Halo, run the tests once, then:

```
cd ../BrilliantKit/Tools/halo-emulator
.venv/bin/python bridge.py 18765 &
.venv/bin/python fake_gemini.py 18770 &
```

In Xcode, under Product > Scheme > Edit Scheme > Run > Arguments, set the environment variables `HALO_PORTS` to `18765` and `GEMINI_ENDPOINT` to `ws://127.0.0.1:18770`.

`project.yml` generates the Xcode project. After changing it or adding files, run `xcodegen generate` (`brew install xcodegen`). Requirements are in [openspec/specs/conversation](openspec/specs/conversation/spec.md).

## License

[MIT](LICENSE). BrilliantKit includes BSD-licensed parts and Google's liblc3 (Apache License 2.0), so a built app you give to others must carry its [third-party notices](https://github.com/justintormey/BrilliantKit/blob/main/THIRD_PARTY_NOTICES.md), including the full Apache-2.0 text. LC3 is a Bluetooth SIG codec that others may hold patents on; liblc3's licence covers only Google's. This project accepts that risk for personal, non-commercial use and does not resolve it.
