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

-- | CR 608.2f's per-object loop: the objects and players the ObjectRef names,
-- each taken in turn with the body run once for it -- Soulfire Eruption's "for
-- each of them, exile the top card of your library, then ... deals damage equal
-- to that card's mana value to that permanent or player", and Rampage of the
-- Clans' "for each permanent destroyed this way, its controller creates a 3/3
-- green Centaur creature token", whose members are the permanents a destruction
-- already removed and so are read through CR 608.2h.
--
-- Parametric in the EFFECT for Parun.Types.PreventNextDamage's reason: the
-- record holds effects and Parun.Types.Effect holds the record, so naming Effect
-- here would need an hs-boot file. Instantiated at `Effect card` where the arm
-- is declared.
data ForEach effect = MkForEach
  { -- | The set swept ONCE, before the first iteration (CR 608.2h), the same
    -- read every other ObjectRef-taking opcode makes.
    -- Nothing the body does adds to or removes from it.
    ref :: ObjectRef.ObjectRef,
    -- | Whether the body runs for every swept member or for the ones the
    -- resolving controller picks out of them, asked once before the first
    -- iteration (CR 608.2d). Proved by data/scenarios/attack-keyword-trigger's "CR
    -- 702.116a at four seats a token is minted against the chosen opponent
    -- alone".
    members :: LoopMembers.LoopMembers,
    -- | The name this iteration's member is bound under, for the body to read
    -- as an ObjectRef.InSlot or a PlayerRef.InSlot. A DEFINITION, never a
    -- target (CR 115.10a): the ref above may well have been filled by targeting
    -- and carries CR 608.2b's re-validation, but this name is the loop's, not
    -- the card's announcement.
    slot :: SlotName.SlotName,
    -- | CR 608.2c: the instructions run once per member, in written order, so a
    -- later instruction can act on what an earlier one produced FOR THAT
    -- MEMBER. One printed sentence; CR 608.2e's second sentence is a second
    -- loop (Liege of the Hollows).
    --
    -- What the body BINDS is scoped to its own member; once the loop is over
    -- those names hold the UNION across every member, so an instruction after
    -- it names the whole batch, which
    -- data/scenarios/combat-cost/cr-509-4-608-2f-whole-card-mirror-match-blocks-every-attacker-with-its-own-copy.json
    -- proves. An amount is also kept member by member (Parun.Types.Binding's
    -- perMember), back in scope wherever a later loop considers that member,
    -- proved by the scenario
    -- liege-of-the-hollows-an-amount-past-two-swamps-pays-two.
    body :: Seq.Seq effect,
    -- | CR 608.2f's THIRD sentence: True where the loop's action "can't be
    -- processed simultaneously", so each member's whole body runs before the
    -- next member's (Soulfire Eruption; draws, CR 121.2; casts, CR 608.2g).
    -- False takes the body action by action (CR 608.2e): an action's choices
    -- are made for every member, then it is processed for every member inside
    -- one Parun.Types.EventGroup, so CR 603.6a's newcomers see each other
    -- enter.
    --
    -- The False is proved by the scenarios
    -- cr-603-6a-608-2f-every-mirror-match-token-sees-every-other-one-enter
    -- (data/scenarios/combat-cost) and
    -- mutalith-vortex-beast-damages-every-losing-opponent-at-once, the True by
    -- cr-608-2f-soulfire-eruption-exiles-a-card-for-each-target-in-turn and
    -- guff-rewrites-history-casts-each-spell-as-its-own-event. Parun.CardSpec's
    -- "a ForEach is individually processed exactly where its body is not
    -- simultaneous" holds card data to both.
    individually :: Bool,
    -- | CR 118.12a's "unless [a player] pays", offered once PER MEMBER, the
    -- body running for a member only where the gate's branch selects someone --
    -- Cleansing's "for each land, destroy that land unless any player pays 1
    -- life". The gate's references read the member through `slot`; what an
    -- earlier loop bound for that member is not in scope (Unprinted, see
    -- Parun.Engine.Resolve.Effect.loopOffers).
    --
    -- Every offer for every member is made before the first body runs, in CR
    -- 101.4's APNAP order over the payers, since the offers are the choices and
    -- the body the action (CR 608.2e) -- but for an `individually` processed
    -- loop, which offers and acts member by member (Sword-Point Diplomacy).
    -- Nothing is the ungated loop. PayGate.offeredAt is not read here: a loop
    -- offers its own. Proved by data/scenarios/resolve's "CR 118.12a Cleansing
    -- makes each land its own offer" case.
    payGate :: Maybe PayGate.PayGate,
    -- | CR 118.12: the bodies run, after `body`, for the members each other
    -- outcome of `payGate`'s offer selects -- Winter's Chill's "If that player
    -- pays only {1}". Empty is every other loop.
    outcomes :: Map.Map PayBranch.PayBranch (Seq.Seq effect),
    -- | The order the members are taken in.
    order :: LoopOrder.LoopOrder
  }
  deriving (Eq, Ord, Show)
