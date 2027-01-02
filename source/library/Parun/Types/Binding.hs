{-# LANGUAGE Safe #-}

module Parun.Types.Binding where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StickerRef as StickerRef

-- | CR 601.2: the cast-time choices bound to one named slot of a spell or
-- ability on the stack; a kind absent for this slot is Nothing.
--
-- Most slots fill one field. A payment of several objects names the same ones
-- in `targets` and `objects` (Parun.Engine.Binding.setPaid); a DealDamage
-- `damaged` slot and a cast trigger's castSpellTargets split objects into
-- `objects` and players into `targets`.
--
-- A choice an effect offers does not belong here: CR 608.2d has it announced
-- while applying the effect, and nothing stores it.
data Binding = MkBinding
  { -- | CR 601.2c: the targets chosen for this slot; each re-validated at CR 608.2b.
    --
    -- Nothing and never an empty set for a slot the caster declined (CR 115.6),
    -- which keeps CR 608.2b measuring the slots FILLED. Only
    -- Parun.Engine.Binding.unfilled holds an empty one.
    targets :: Maybe (Set.Set Recipient.Recipient),
    -- | CR 601.2b: the X chosen in the cost, or a number bound, maybe negative (CR 107.1b).
    amount :: Maybe Integer,
    -- | CR 700.2 / 601.2b: the modes chosen for a modal spell, only under the chosenModes slot.
    --
    -- Kept sorted ascending by the casting path, so that resolution reads
    -- printed order (CR 608.2c). A Seq, since one mode can be chosen several
    -- times (CR 700.2d).
    modes :: Maybe (Seq.Seq ModeIndex.ModeIndex),
    -- | CR 707.2 / 707.5: the copiable values it copies AS IT ENTERS, only under the copy slots.
    copy :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | EVERY object one instruction produced or acted on, or one cost payment took, in that order.
    --
    -- Not more members of `targets`: such a slot is never a target
    -- (CR 115.10a), so CR 608.2b's illegal-target check must not reach it.
    --
    -- Only three writers fill BOTH: Parun.Engine.Binding.setPaid with the same
    -- objects, and dealDamage and setCastSpellTargets with disjoint recipients
    -- (Parun.CardSpec).
    objects :: Maybe (Seq.Seq ObjectId.ObjectId),
    -- | CR 123.6e's "that sticker": the one an Effect.PutSticker placed, under its @bound@ slot.
    sticker :: Maybe StickerRef.StickerRef,
    -- | CR 701.38a: a player vote's tally, every candidate keyed, zeros included.
    votes :: Maybe (Map.Map PlayerId.PlayerId Natural.Natural),
    -- | CR 601.2d: the division announced among this slot's targets, each at least one (CR 115.7f).
    --
    -- Also CR 608.2d's, among the `objects` an Effect.Divide chose, and the
    -- counters an Effect.PutCounters settled on each of its `objects`
    -- (CR 122.6).
    division :: Maybe (Map.Map Recipient.Recipient Natural.Natural),
    -- | CR 608.2f: the `amount` each member of a loop bound here, for a later loop to read.
    --
    -- Also each voter's own ballots for a word, and each voted-for object's
    -- tally (CR 701.38a).
    perMember :: Maybe (Map.Map Recipient.Recipient Integer),
    -- | CR 118.12 / 603.2: the mana a resolution-time payment spent, under the paidMana slot.
    --
    -- Under producedMana, CR 106.12a's types of mana produced, a unit each.
    mana :: Maybe Mana.Mana,
    -- | CR 122.6 / 603.2: the counters a counter trigger's event moved, under thoseKinds.
    --
    -- Also one of the kind an Effect.ChooseCounterKind had chosen (CR 608.2d).
    kinds :: Maybe (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural),
    -- | CR 201.4 / 608.2c: the card names an Effect.ChooseCardName chose, under its @bound@ slot.
    names :: Maybe (Set.Set CardName.CardName)
  }
  deriving (Eq, Ord, Show)

-- | The empty binding: no choice of any kind. The unit for merging.
empty :: Binding
empty = MkBinding {targets = Nothing, amount = Nothing, modes = Nothing, copy = Nothing, objects = Nothing, sticker = Nothing, votes = Nothing, division = Nothing, perMember = Nothing, mana = Nothing, kinds = Nothing, names = Nothing}
