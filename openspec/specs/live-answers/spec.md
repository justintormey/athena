# live-answers Specification

## Purpose
Current facts in answers: web search, and places near me.

## Requirements

### Requirement: Look it up
Athena SHALL search the web when an answer needs current facts.

#### Scenario: Weather
- **WHEN** I ask what the weather is in a city
- **THEN** the answer has today's conditions, starting within 4 seconds

#### Scenario: No search needed
- **WHEN** I ask something that does not change, such as a sum
- **THEN** it answers without searching

#### Scenario: Nothing found
- **WHEN** the search fails or finds nothing useful
- **THEN** it says so and does not guess

#### Scenario: See where it came from
- **WHEN** an answer used search
- **THEN** Google's search suggestions show with it on the phone, and tapping one opens it

### Requirement: Near me
Athena SHALL use my approximate location only during a conversation and only if I allowed it.

#### Scenario: Allowed
- **WHEN** I ask for breakfast near me and have allowed location
- **THEN** the places are in my area

#### Scenario: Not allowed
- **WHEN** I have not allowed location
- **THEN** it asks where I am, and everything else still works
