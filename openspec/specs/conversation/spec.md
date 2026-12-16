# conversation Specification

## Purpose
One spoken conversation with Athena, through the glasses or the iPhone.

## Requirements

### Requirement: Talk naturally
Athena SHALL hold an ordinary spoken conversation with no set phrases.

#### Scenario: Start with the button
- **WHEN** Athena is connected and I press the glasses button once
- **THEN** the lens shows LISTENING and what I say is heard, even while Athena is still connecting

#### Scenario: Wander
- **WHEN** I ramble or change the subject
- **THEN** it follows along

#### Scenario: Stop
- **WHEN** I press again, say I'm done, or stay quiet for 60 seconds
- **THEN** the microphone stops and the lens clears

### Requirement: Read the answer
Athena SHALL show every reply as text on the lens.

#### Scenario: While it speaks
- **WHEN** Athena replies
- **THEN** the words appear on the lens as it speaks, with nothing cut off and no old text left behind

#### Scenario: Voice off
- **WHEN** Speak replies is off
- **THEN** I still get the full answer as text

### Requirement: Look at this
Athena SHALL look only when the conversation needs it or I ask.

#### Scenario: I ask about something I can see
- **WHEN** I ask about something in front of me
- **THEN** the lens shows PHOTO, one picture is taken, and the answer is about that picture

#### Scenario: While it is talking
- **WHEN** Athena decides it needs a picture while it is speaking on the glasses
- **THEN** it is taken at the next pause, within 2.5 seconds

#### Scenario: Double press
- **WHEN** I double-press during a conversation, even while it is speaking
- **THEN** it takes one picture straight away

#### Scenario: The photo fails
- **WHEN** a photo fails
- **THEN** it says so and does not guess

### Requirement: Private by default
Athena SHALL send sound and pictures only during a conversation.

#### Scenario: No conversation
- **WHEN** no conversation is running
- **THEN** no sound or pictures leave the iPhone, and sound from the glasses goes no further than the iPhone

#### Scenario: A conversation ends
- **WHEN** a conversation ends
- **THEN** its photos are gone from the phone

#### Scenario: Microphone or camera in use
- **WHEN** the microphone or camera is on
- **THEN** the lens says so and a short tone plays at the start, from the glasses when answers play on them

### Requirement: The right glasses
Athena SHALL connect only to the pair I chose.

#### Scenario: Both pairs are on
- **WHEN** both pairs are on and I have chosen one by name
- **THEN** Athena connects only to that one

### Requirement: Honest failures
Athena SHALL say plainly when something is not working.

#### Scenario: Something drops
- **WHEN** the link, the internet or Gemini drops
- **THEN** a plain message shows within 5 seconds and it reconnects if it can

#### Scenario: Connected
- **WHEN** Athena says Connected
- **THEN** the glasses have confirmed their program is running

### Requirement: Phone in my pocket
Athena SHALL answer the button while the phone is locked, as far as iOS allows.

#### Scenario: Locked phone
- **WHEN** Athena has been opened and the phone is then locked
- **THEN** the button still starts a conversation

### Requirement: Key kept safe
Athena SHALL keep the Gemini key only in the iPhone's Keychain.

#### Scenario: Saving a key
- **WHEN** I save a key
- **THEN** it is not in the app's settings, its logs or the repository

### Requirement: Hear the answer from the glasses
Athena SHALL speak through the glasses when I wear them.

#### Scenario: Glasses on
- **WHEN** Speak replies and Play on the glasses are on and the glasses are connected
- **THEN** I hear the answer from the glasses and not from the iPhone

#### Scenario: No glasses
- **WHEN** no glasses are connected
- **THEN** the answer plays on the iPhone or my headphones

#### Scenario: Talk over it
- **WHEN** I talk while the glasses speak
- **THEN** it stops within about a second and answers what I said

### Requirement: Glasses sleep and wake
Athena SHALL let the glasses sleep when unused and wake them when I want them.

#### Scenario: Idle
- **WHEN** no conversation has run for 30 seconds
- **THEN** the glasses go to standby

#### Scenario: Idle with the phone locked
- **WHEN** a conversation ends with the phone locked and nothing happens for 30 seconds
- **THEN** the glasses go to standby all the same

#### Scenario: Button
- **WHEN** I press the button on sleeping glasses
- **THEN** a conversation starts, as with a normal press

#### Scenario: Button with the phone locked
- **WHEN** the phone is locked and I press the button on sleeping glasses
- **THEN** a conversation starts, as it does on awake glasses

#### Scenario: My voice
- **WHEN** Wake when I speak is on and I start talking near sleeping glasses
- **THEN** LISTENING shows, the tone plays and my question is answered; words said before the tone may be lost

#### Scenario: A loud noise
- **WHEN** a sound wakes the glasses and I say nothing for 6 seconds
- **THEN** the conversation ends quietly and the glasses sleep again

### Requirement: Up-to-date glasses
Athena SHALL warn me when the glasses' firmware is older than 0.8.35.

#### Scenario: Old firmware
- **WHEN** the glasses connect with firmware older than 0.8.35
- **THEN** Athena shows the version and says to update in Noa, then forget the glasses in Noa

### Requirement: Text where I can read it
Athena SHALL keep my chosen text position.

#### Scenario: Moving the text
- **WHEN** I change Text position in Settings
- **THEN** the lens text moves, and stays there after the app or glasses restart
