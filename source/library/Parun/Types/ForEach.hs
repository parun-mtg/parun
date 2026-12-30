{-# LANGUAGE Safe #-}

module Parun.Types.ForEach where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.LoopMembers as LoopMembers
import qualified Parun.Types.LoopOrder as LoopOrder
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2f's per-object loop: the body run once for each object and player
-- the ObjectRef names, members already gone read through CR 608.2h.
data ForEach effect = MkForEach
  { -- | The set swept ONCE, before the first iteration (CR 608.2h); the body never changes it.
    ref :: ObjectRef.ObjectRef,
    -- | Whether the body runs for all swept or for those the controller picks once (CR 608.2d).
    --
    -- (data/scenarios/attack-keyword-trigger's "at four seats a token is
    -- minted")
    members :: LoopMembers.LoopMembers,
    -- | The name this iteration's member is bound under; a DEFINITION, never a target (CR 115.10a).
    slot :: SlotName.SlotName,
    -- | The instructions run once per member, in written order (CR 608.2c).
    --
    -- What the body BINDS is scoped to its own member; after the loop those
    -- names hold the UNION across every member
    -- (data/scenarios/combat-cost/cr-509-4-608-2f-whole-card-mirror-match-blocks-every-attacker-with-its-own-copy.json).
    -- An amount is also kept member by member (Parun.Types.Binding's
    -- perMember), back in scope wherever a later loop considers that member
    -- (liege-of-the-hollows-an-amount-past-two-swamps-pays-two).
    body :: Seq.Seq effect,
    -- | CR 608.2f's THIRD sentence: True runs each member's whole body before the next member's.
    --
    -- False takes the body action by action (CR 608.2e), each processed for
    -- every member inside one Parun.Types.EventGroup, so CR 603.6a's newcomers
    -- see each other enter. Parun.CardSpec's "a ForEach is individually
    -- processed exactly where its body is not simultaneous" holds card data to
    -- both.
    --
    -- (cr-603-6a-608-2f-every-mirror-match-token-sees-every-other-one-enter,
    -- mutalith-vortex-beast-damages-every-losing-opponent-at-once,
    -- cr-608-2f-soulfire-eruption-exiles-a-card-for-each-target-in-turn,
    -- guff-rewrites-history-casts-each-spell-as-its-own-event)
    individually :: Bool,
    -- | CR 118.12a's "unless [a player] pays", offered once PER MEMBER; Nothing is ungated.
    --
    -- Every offer for every member is made before the first body runs, in APNAP
    -- order (CR 101.4, CR 608.2e), but an `individually` processed loop offers
    -- and acts member by member. PayGate.offeredAt is not read here. What an
    -- earlier loop bound for that member is not in scope (Unprinted, see
    -- Parun.Engine.Resolve.Effect.loopOffers). (data/scenarios/resolve's
    -- "Cleansing makes each land its own offer")
    payGate :: Maybe PayGate.PayGate,
    -- | CR 118.12: bodies run after `body` for the members `payGate`'s other outcomes select.
    outcomes :: Map.Map PayBranch.PayBranch (Seq.Seq effect),
    -- | The order the members are taken in.
    order :: LoopOrder.LoopOrder
  }
  deriving (Eq, Ord, Show)
