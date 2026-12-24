{-# LANGUAGE Safe #-}

module Parun.Types.Binding where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StickerRef as StickerRef

-- | CR 601.2: the cast-time choices bound to one named slot of a spell or ability
-- on the stack. A record, not a sum: a field per binding kind, and a kind absent
-- for this slot is Nothing. The record shape is what lets two binding
-- environments be combined field-by-field (Parun.Engine.Binding.mergeBinding)
-- without a tag to case on. Each reserved name carries one kind and a target
-- slot only its recipients; three slots fill two fields: a payment of several
-- objects, whose `targets` and `objects` name the same objects
-- (Parun.Engine.Binding.setPaid), a DealDamage `damaged` slot, whose
-- `objects` are the objects it damaged and `targets` the players
-- (Parun.Engine.Resolve.Arms.Damage.dealDamage), and a cast trigger's
-- castSpellTargets, split the same way (Parun.Engine.Binding.setCastSpellTargets). So the merge is total and order-independent by
-- construction rather than by luck. Grows a field per future binding (a for-each count).
--
-- A CHOICE AN EFFECT OFFERS does not belong here: CR 608.2d has the player
-- announce it while applying the effect, so it is asked and consumed inside
-- Parun.Engine.Resolve without ever being stored. Magical Hack's two basic land
-- types are that shape.
data Binding = MkBinding
  { -- | CR 601.2c: the targets chosen for this slot; each re-validated at CR
    -- 608.2b. A SET and not one Recipient, because one instance of the word
    -- "target" can take several ("up to two target creatures") -- and a set
    -- rather than a sequence because CR 601.2c forbids the same target twice for
    -- one instance, and the game gives the chosen targets no order.
    --
    -- Nothing and never an empty set: a slot the caster declined (CR 115.6) has
    -- no binding at all, which is what keeps CR 608.2b measuring the slots
    -- FILLED.
    targets :: Maybe (Set.Set Recipient.Recipient),
    -- | CR 601.2b: the value chosen for a variable in the cost (X), or a number
    -- the resolution bound, which can be negative (CR 107.1b: a creature's
    -- power). Read by Quantity.evaluate. Nothing for a slot with no amount.
    amount :: Maybe Integer,
    -- | CR 700.2 / 601.2b: the modes chosen for a modal spell, by index. A Seq and
    -- not a Set, because CR 700.2d's "You may choose the same mode more than once"
    -- makes one index appear several times; it is kept sorted ascending by the
    -- casting path, so ordering IS printed order (CR 608.2c) and resolution reads
    -- the modes pre-sorted with a repeated mode's occurrences adjacent.
    -- Stored only under the reserved Binding.chosenModes slot. Nothing elsewhere.
    modes :: Maybe (Seq.Seq ModeIndex.ModeIndex),
    -- | CR 707.2 / 707.5: the copiable-value snapshot a permanent copies AS IT
    -- ENTERS. Stored only under Parun.Engine.Binding's reserved copy slots; the
    -- layer fold reads it as the layer-1 seed. Nothing for a non-copy object.
    copy :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | EVERY object one instruction produced or acted on, for a card that refers
    -- back to all of them at once -- CR 111.1's minted tokens under Thatcher
    -- Revolt's "those tokens", the incarnations CR 400.7 mints in a public zone
    -- under Act on Impulse's "those cards" (CR 400.7j), and the permanents a
    -- destruction destroyed under Rampage of the Clans' "each permanent
    -- destroyed this way", which are gone by the time anything reads them. Also
    -- the several objects one cost payment took (Parun.Engine.Binding.setPaid),
    -- Vitu-Ghazi Inspector's collected evidence.
    --
    -- A field of its own rather than more members of `targets` above, because such a slot is a definition, never a
    -- target (CR 115.10a), so nothing here is subject to CR 608.2b's
    -- illegal-target check. Nothing for every other slot.
    --
    -- A payment of several objects fills BOTH this and `targets`, with the same
    -- objects (setPaid), so the two cannot disagree. A DealDamage `damaged` slot
    -- fills both with disjoint recipients, its players in `targets` (dealDamage),
    -- and so does a cast trigger's `castSpellTargets` (setCastSpellTargets). No
    -- other slot carries both.
    -- mergeBinding would keep both, and Parun.Engine.Engine.placeOne's per-field
    -- join is where two different sets could meet, so that guarantee is a lint
    -- rather than a type: a card reaching it would have to declare a delayed
    -- ability's target slot under a name its own Create or MoveToZone defines,
    -- which Parun.CardSpec rejects. Parun.Engine.Resolve.Slots.slotGroup records
    -- which way it would fail anyway.
    --
    -- A Seq and not a Set: the order is the one the objects were produced in --
    -- mint order for tokens, the batch's own order for a move or a destruction -- and it is not an
    -- ObjectId ordering. Effect.Sacrifice acts in it, one member at a time. The
    -- OTHER ObjectRef readers do not depend on it -- CR 611.2c's continuous effects freeze a SET
    -- and the one-shots are CR 608.2f-simultaneous batches -- but ordering the
    -- field arbitrarily would be inventing an order the game does not have.
    objects :: Maybe (Seq.Seq ObjectId.ObjectId),
    -- | CR 123.6e's "that sticker": the sticker an Effect.PutSticker placed,
    -- under its @bound@ slot. Nothing for every other slot.
    sticker :: Maybe StickerRef.StickerRef,
    -- | CR 701.38a: a player vote's tally, every candidate keyed, zeros included
    -- (Parun.Types.VotePlayers). Nothing for every other slot.
    votes :: Maybe (Map.Map PlayerId.PlayerId Natural.Natural),
    -- | CR 601.2d: the division announced among this target slot's targets,
    -- each at least one; CR 115.7f keeps it through a change of targets. Also
    -- CR 608.2d's, among the `objects` an Effect.Divide chose, and the
    -- counters an Effect.PutCounters settled on each of its `objects` (CR
    -- 122.6). Nothing for an undivided slot.
    division :: Maybe (Map.Map Recipient.Recipient Natural.Natural),
    -- | CR 608.2f: the `amount` each member of a loop bound under this name, for
    -- a later loop of the same resolution to read member by member -- Liege of
    -- the Hollows' "then each player creates a number of ... tokens equal to
    -- the amount of mana they paid this way". Written by Parun.Engine.Resolve.Arms.Zones's forEach as the
    -- loop ends, and by its vote beside a word's tally, each voter's own
    -- ballots for it, and beside an object vote's objects, each voted-for
    -- object's tally (CR 701.38a); Nothing for every other slot.
    perMember :: Maybe (Map.Map Recipient.Recipient Integer),
    -- | CR 118.12 / 603.2: the mana a resolution-time payment spent, under
    -- Parun.Engine.Binding's reserved paidMana slot -- on the resolving object
    -- that offered it, and on a trigger of the act it marks (PayGate.marks),
    -- Balduvian Fallen's "each {B} or {R} spent this way"; and CR 106.12a's
    -- types of mana produced, a unit each, under producedMana (C.A.M.P.).
    -- Nothing elsewhere.
    mana :: Maybe Mana.Mana,
    -- | CR 122.6 / 603.2: the kinds of counter a counter trigger's event moved
    -- and how many of each, under Parun.Engine.Binding's reserved thoseKinds
    -- slot (Aragorn, Company Leader's "those kinds of counters", Captain Marvel,
    -- Apex Avenger's "the same number and kind"). Nothing elsewhere.
    kinds :: Maybe (Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural)
  }
  deriving (Eq, Ord, Show)

-- | The empty binding: no choice of any kind. The unit for merging.
empty :: Binding
empty = MkBinding {targets = Nothing, amount = Nothing, modes = Nothing, copy = Nothing, objects = Nothing, sticker = Nothing, votes = Nothing, division = Nothing, perMember = Nothing, mana = Nothing, kinds = Nothing}
