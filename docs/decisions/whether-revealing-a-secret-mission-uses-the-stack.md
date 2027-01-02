# Whether revealing a secret mission uses the stack

- **Question**: Marchesa's Surprise Party says "During your end step, if you meet
  the condition, you may reveal your choice and turn this card face down. When
  you do, collect the reward." No rule defines a secret mission. Is the reveal a
  triggered ability, an activated one or neither, and can the card pay twice?
- **Rules**: CR 116.2c, 116.2j, 117.3a, 315.5b, 603.12, 702.106c; CR of
  2026-11-06. The card has no rulings.
- **Decision**: It is a special action its controller may take whenever they have
  priority during their own end step with the condition met then. The draw is a
  reflexive triggered ability, which opponents may respond to. It pays once: the
  choice is revealed for good, so the card turned face up again (CR 116.2j)
  has none left to reveal.
- **Rejected**: A triggered ability at the beginning of the end step: the text
  says "during", so a condition met later in the step counts. An activated
  ability: the text has no colon (CR 602.1).
- **Site**: `Parun.Types.SpecialAction.Perform`, proved by the scenario
  `data/scenarios/conspiracy/marchesas-surprise-party-draws-once-in-your-end-step-for-three-spells-cast.json`.
- **Issue**: #16918.
