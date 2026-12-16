# To prove on real glasses

Athena passes against an emulator, with a stand-in for Gemini and with the real service. These are what that cannot show. First check the glasses themselves with [Brilliant's own tools](https://docs.brilliant.xyz), then:

1. Update the glasses to firmware 0.8.35 or newer with Brilliant's Noa app.
2. In Noa, forget the glasses, then close Noa. Glasses talk to one app at a time.
3. Connect them in Athena's Settings and note the firmware it shows. Older than 0.8.35, Athena shows a warning; it still works, but these checks assume 0.8.35.

Write "emulator" or "glasses" in each result, so it is clear which one was run.

| # | Check | Pass | Result |
|---|---|---|---|
| | A real Gemini conversation with a real voice, camera and background noise | `look` and `end_conversation` get called at the right time | |
| | Connect with two pairs in range | The chosen one, 10 of 10 | |
| | Single and double presses | 10 of 10 each | |
| | Spoken questions | 10 readable answers, no leftover text | |
| | Text size, brightness outdoors, flicker | Comfortable to read, by eye | |
| 1 | A reply from the glasses' speaker (Speak replies and Play on the glasses on) | Clear and loud enough indoors at volume 60, gain 3, budget 50, **with the lens showing text** (the firmware lowers the budget by 20 points while the display is on); no buzz; in the log, speaker `ble_rejected_bytes` is 0 and `frames_plc` under 1 %. If too quiet, the next fix conditions the sound on the phone rather than adding gain | |
| 2 | Talk over a reply on the glasses | It stops within about 1 second, 10 of 10, and never answers its own voice in 10 replies (the glasses' echo cancelling). If it interrupts itself, add a 300 ms guard | |
| 3 | Hush while the glasses speak | Silent within 200 ms | |
| 4 | The compressed (LC3) microphone | About 4,000 bytes a second on the link, no clicks after 10 minutes; reads come as whole 40-byte frames (the glasses program's carry count stays 0 in the log); mic gain 3 suits Gemini | |
| 5 | Sound paced every 10 ms with the screen on, scrolling the transcript, and with the phone locked | No rejected bytes; no "one write, then never ready" wedge. If the wedge shows up, the fix is to fall back to a fresh Bluetooth manager, as Noa does | |
| 6 | Phone locked during a conversation with replies on the glasses | Keeps talking for 5 minutes. Control Center's audio route shows the iPhone, **not the Halo**: if iOS ever routes Athena's sound to the glasses' own Bluetooth audio, the speaker cannot start (NOTICE 4 in the log) | |
| 7 | 30 seconds idle, then standby, then the button, **with the phone locked** | Standby happens with the phone locked; the press starts a conversation; the waking press is not also a single press (one start, not start and end); note the seconds to LISTENING | |
| 8 | Wake when I speak (85 dB) | A normal speaking voice wakes them 9 of 10; one hour in a room with TV or traffic: count false wakes; note whether the words that woke them reach Gemini (the microphone starts only after the wake, so expect them lost) | |
| 9 | A message sent while in standby | The phone wakes them first and the message is not lost, 10 of 10 | |
| 10 | The lens after standby | LISTENING shows within 1 second, 10 of 10; note any NOTICE 5 | |
| 11 | The microphone right after standby | Starts within the 0.25 s retry window, 10 of 10 | |
| 12 | Battery | Athena matches Noa within 2 %; charging shows within 3 seconds; drain per hour in standby; 30 minutes of mixed use with replies on the glasses, then on the iPhone (the speaker stays open for a whole conversation) | |
| 13 | On the charger | No wake by sound while charging; the button still wakes them | |
| 14 | Text position | The steppers move the text the way their labels say (which way is +, and how far one step of 5 goes); the value survives a reconnect; note each wearer's value | |
| 15 | A photo during a reply | Taken at a pause, within 2.5 seconds, 5 of 5; 8 seconds from asking to answer | |
| 16 | Glasses busy for a moment | Rapid lens updates during a photo lose no screens; the log shows retries if any (`CBATTError` 17) | |
| 17 | Heartbeats with the phone locked | One every 15 seconds reaches the app in the background | |
| 18 | A tone, then the speaker starting within 150 ms | The speaker starts; the start tone is heard from the glasses | |
| 19 | The glasses program restarting with the lens on | The lens goes dark when it starts | |
| 20 | 5 minutes with no conversation | No sound, no speaker output and no photos in the log | |
| 21 | Cushion at the start of a reply | 10 replies with no audible gap at the start; note `frames_plc` and silence blocks per reply in the log | |
| 22 | The link drops mid-reply (walk out of range for 5 seconds, come back) | The rest of the cut-off reply plays on the iPhone; the next reply plays from the glasses again, not the iPhone | |
| 23 | A sound wakes them and nobody speaks | The glasses' 5-second microphone limit and Athena's 6-second quiet end both happen; the glasses are back in standby within 10 seconds | |

Also unchecked, from reading only: whether the firmware calls the sound-wake callback while awake (Athena's does nothing, so it does not matter), and how the iPhone's sound conversion for the glasses sounds on a device.

Done means it answers a real question away from the desk.
