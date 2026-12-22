{-# LANGUAGE Safe #-}

module Parun.Types.SpellCast where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Copies as Copies
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

-- | CR 603.2 over CR 601's cast: which spell fires the ability (the bearer
-- itself, Desolation Twin's "when you cast this spell", or one a Filter admits),
-- whose turns count, which zone the cast came out of, and which occurrence within the turn
-- -- Monastery Swiftspear's prowess against Kess's once-per-turn window against
-- Harness the Storm's "from your hand" against Clarion Spirit's "your second
-- spell each turn".
data SpellCast = MkSpellCast
  { spell :: ActingPermanent.ActingPermanent,
    scope :: TurnScope.TurnScope,
    -- | CR 601.2a's "moves it from where it is to the stack": which zone that
    -- was. Nothing for the overwhelming majority of cast triggers, which watch
    -- every cast whatever zone it came from.
    --
    -- NOT a conjunct of the Filter above, and for the reason the TurnScope beside
    -- it is not either: CR 400.7 mints the spell as a new object with no memory
    -- of the zone it left, so no characteristic of the candidate can answer the
    -- question. The event carries it instead (Parun.Types.SpellWasCast.zone).
    --
    -- ONE zone, not a set and not a negation: Ghostly Pilferer's "from anywhere
    -- other than their hand" negates in the Filter, off Filter.WasCastFrom.
    zone :: Maybe Zone.Zone,
    -- | Clarion Spirit's "your SECOND spell each turn": the cast fires the
    -- ability only when it is the nth one of the turn matching everything
    -- above. Nothing for every trigger that watches each matching cast alike,
    -- which is almost all of them.
    --
    -- There is no comprehensive rule for the phrase, exactly as
    -- Parun.Types.TriggerFrequency's haddock says of "for the first time each
    -- turn": it is plain card text narrowing a CR 601.2i trigger event, and
    -- this field says so rather than manufacturing a citation.
    --
    -- Counted over the casts the rest of this record ALREADY admits rather than
    -- over every cast in the log -- the printed sentence puts the ordinal
    -- inside the description ("your second spell", "your first spell during
    -- each opponent's turn"), so the set counted is the set matched, narrowed to
    -- the caster's own ("an opponent casts their second spell").
    --
    -- Which is why the number is not stamped on GameEvent.SpellCast the way CR
    -- 121.1's is stamped on GameEvent.Drew: a draw's ordinal is per player and
    -- can be counted as the event is filed, and a cast's is per CONDITION, since
    -- two abilities watching the same cast can be counting different sets. The
    -- count is taken where the Filter is, at Parun.Engine.Event.Match.castOrdinal.
    --
    -- Parun.Types.PlayerDrawsNthCard is the same question over CR 121's draw;
    -- both default to EQUALITY, so a turn with four casts fires a second-spell
    -- trigger once. The comparison below widens it.
    --
    -- INCLUSIVE of the cast being matched, which is what makes the second cast
    -- the one that answers 2: CR 601.2i has already filed the event by the time
    -- CR 603.2 checks the condition against it. The opposite reading of the same
    -- ordering is Parun.Types.CostReduction.perEach's, and it comes out the other
    -- way for the honest reason -- CR 601.2f runs BEFORE rule 601.2i files
    -- anything.
    --
    -- Zero has no printing and needs no rejection: an inclusive count starts at
    -- one, so an ordinal of zero matches no cast.
    ordinal :: Maybe Natural.Natural,
    -- | How the cast's place among the turn's matching casts relates to
    -- `ordinal`: Exactly for Clarion Spirit, AtLeast 2 for Ichneumon Druid's
    -- "other than the first instant spell that player casts each turn". The
    -- codec rejects anything but Exactly beside no ordinal.
    comparison :: Comparison.Comparison,
    -- | Zuko, Firebending Master's "whenever you cast a spell DURING COMBAT": the
    -- phase or step the game must be in as the cast happens (CR 500.1). Nothing
    -- for a cast at any time.
    --
    -- The ordinal above counts casts without regard to it. Scryfall
    -- o:"spell during combat", 2026-09-25, found Zuko alone, which prints no
    -- ordinal.
    phase :: Maybe PhaseSelector.PhaseSelector,
    -- | Whether a copy of a matching spell put onto the stack fires it, which
    -- CR 707.10 says is not cast (GameEvent.SpellCopied): never, also
    -- (Magecraft's "whenever you cast OR COPY", CR 207.2c), or only (Curse of
    -- Shaken Faith's "or copies a spell"). A copy came from no zone and is no
    -- cast of the turn, so it never satisfies `zone` or `ordinal` above.
    copies :: Copies.Copies,
    -- | Social Snub's "when you cast this spell WHILE YOU CONTROL A CREATURE"
    -- and Fire Lord Azula's "while Fire Lord Azula is attacking": a state
    -- asked as the cast happens and never re-checked, as
    -- Parun.Types.AttackerTrigger.while is, unlike
    -- TriggeredAbility.intervening (CR 603.4). Nothing for a cast trigger
    -- printing no "while".
    while :: Maybe Condition.Condition,
    -- | CR 607.2h: whether the spell must have been cast under the bearer's own
    -- permission (Parun.Types.SpellWasCast.permission) -- The Fourth Doctor's
    -- "when you do".
    --
    -- Unprinted: a bearer with two such permissions, one without a limit, and
    -- an ordinal or `copies` beside this field, neither of which reads it.
    -- Parun.EffectLintSpec's "CR 607.2h" lint rejects each.
    thisWay :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "When you cast this spell" (CR 601.2i): the bearer, any turn, from any
-- zone, every cast, never a copy (CR 707.10).
self :: SpellCast
self =
  MkSpellCast
    { spell = ActingPermanent.Self,
      scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer),
      zone = Nothing,
      ordinal = Nothing,
      comparison = Comparison.Exactly,
      phase = Nothing,
      copies = Copies.NoCopies,
      while = Nothing,
      thisWay = False
    }

-- | "Whenever ... casts a spell": a spell the Filter admits, otherwise as
-- 'self'.
matching :: Filter.Filter Keyword.Keyword -> SpellCast
matching f = self {spell = ActingPermanent.Matching f}
