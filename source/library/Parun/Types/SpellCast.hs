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

-- | CR 603.2: which casts fire the ability, by spell, turn, zone and occurrence within the turn.
data SpellCast = MkSpellCast
  { spell :: ActingPermanent.ActingPermanent,
    scope :: TurnScope.TurnScope,
    -- | CR 601.2a: the one zone the spell was cast from, off the event (CR 400.7); Nothing for any.
    zone :: Maybe Zone.Zone,
    -- | CR 601.2i: only the caster's nth cast this turn that this record admits, itself counted.
    ordinal :: Maybe Natural.Natural,
    -- | How the cast's place relates to `ordinal`; with no ordinal, only Exactly decodes.
    comparison :: Comparison.Comparison,
    -- | CR 500.1: the phase or step it must be cast in, which `ordinal` ignores; Nothing for any.
    phase :: Maybe PhaseSelector.PhaseSelector,
    -- | CR 707.10: whether a copy fires it: never, also or only. None meets `zone` or `ordinal`.
    copies :: Copies.Copies,
    -- | A state asked as the cast happens and never re-checked, unlike `intervening` (CR 603.4).
    while :: Maybe Condition.Condition,
    -- | CR 607.2h: whether the spell must have been cast under the bearer's own permission.
    --
    -- Unprinted: a bearer with two such permissions, and an ordinal or
    -- `copies` beside this field, neither of which reads it.
    -- Parun.EffectLintSpec's "CR 607.2h" lint rejects each.
    thisWay :: Bool,
    -- | CR 118.8: whether an additional cost must have been paid for it, which no copy's was.
    --
    -- Unprinted: an ordinal beside this field, which does not read it.
    -- Parun.Codec.SpellCast rejects one.
    additionalCost :: Bool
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
      thisWay = False,
      additionalCost = False
    }

-- | "Whenever ... casts a spell": a spell the Filter admits, otherwise as
-- 'self'.
matching :: Filter.Filter Keyword.Keyword -> SpellCast
matching f = self {spell = ActingPermanent.Matching f}
