# Whether a cast trigger refers to the targets its condition names

- **Question**: Forum Necroscribe triggers "whenever you cast an instant or
  sorcery spell that targets a creature", and its effect never mentions that
  creature again. While the ability waits on the stack and the creature has
  left, is the creature an "object referred to by an object on the stack" that
  a player choosing a source of damage may pick?
- **Rules**: CR 603.3, 609.7a (CR of 2026-11-06); no ruling answers it.
- **Decision**: Yes. The ability on the stack has the whole text, its trigger
  condition included, so words there refer as words in the effect do. "With a
  single target" (Spinerock Tyrant) and "targets only a single creature"
  (Leyline of Resonance) refer to that target likewise. Guttersnipe, which
  mentions no target, refers to none. The text refers only to the targets it
  describes, as the ability triggers: Graduation Day's "a creature" is not the
  artifact the same spell targets, and neither is one of Storm, Windrider's
  "those creatures"; nor is a target outside Orvar, the All-Form's "other
  permanents you control". Heroic's "a spell that targets this
  creature" refers to its own creature alone. An intervening "if" is that text
  too: Ashnod the Uncaring's "if one or more permanents were sacrificed to
  activate it" refers to those permanents.
- **Rejected**: Only what the effect mentions: Stab Wound's "enchanted
  creature's controller", in its condition alone, already refers to the
  enchanted creature, and one rule should answer both.
- **Site**: `Parun.Engine.Referent.spellTargetsReferredTo`, whose comment cites
  this entry. Proved by the scenarios
  `cr-609-7a-a-cast-trigger-refers-to-the-spells-targets-only-if-its-text-does`
  and its `--control` files, and
  `cr-609-7a-a-cast-trigger-refers-to-only-the-targets-its-condition-describes`,
  `cr-609-7a-a-cast-trigger-refers-to-only-the-targets-its-effect-describes`
  and their siblings; for Ashnod,
  `cr-609-7a-ashnod-s-trigger-refers-to-the-land-sacrificed-to-activate-the-ability`.
- **Issue**: #15671, #15687, #15797, #15994.
