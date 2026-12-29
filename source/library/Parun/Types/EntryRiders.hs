{-# LANGUAGE Safe #-}

module Parun.Types.EntryRiders where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryBlock as EntryBlock
import qualified Parun.Types.EntryController as EntryController
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryHost as EntryHost
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapState as TapState

-- | What an effect says about an object AS IT ARRIVES in a zone, beyond the
-- object's own text -- Hanweir Garrison's "that are tapped and attacking",
-- Meandering Towershell's "return it to the battlefield tapped and attacking",
-- Befriending the Moths' "return it to the battlefield transformed", and
-- Ignorant Bliss' "exile all cards from your hand face down".
--
-- Carried by the OPCODE (Create, CreateCopy, MoveToZone, Meld) and not by the
-- entering object, because neither is one of its characteristics (CR 109.3, CR
-- 111.3). Two tokens with the same text can enter differently, and one printed
-- card can be returned tapped by one effect and untapped by another.
--
-- Each rider is meaningful only in the zone its own rule scopes it to, and every
-- other destination carries the default: `tapped`, `flipped`, `attacking`,
-- `counters`, `transformed` and `under` are battlefield-only (CR 110.5d, CR
-- 508.4, CR 122.6, CR 712.11a, CR 110.2a), save that into exile `under` names
-- the exiler (Object.exiledBy), `exiledFaceDown` is exile-only (CR 406.3),
-- and `faceDown` is battlefield-only (CR 708.3).
-- A card stating one on the wrong zone states something nothing reads, which
-- Parun.CardSpec lints.
--
-- Independent riders, not one flag: tapped is a status (CR 110.5), attacking is
-- combat state (CR 508.4) and does not itself tap (CR 508.1f, 508.4c), and
-- transformed is which face the card enters showing (CR 712.11a).
--
-- `attacking` is an EntryAttack rather than an AttackTarget because the effect
-- names no seat or permanent a card could write: CR 508.4 has the controller
-- choose as it enters, CR 702.49c's specified case reads what another object was
-- attacking, and CR 702.116a's narrows that choice to the player a slot names.
-- Parun.Engine.Combat.putOntoBattlefieldAttacking applies each.
--
-- `blocking` is CR 509.4's rider: the controller chooses as the creature enters
-- (EntryBlock.Chosen), or the effect names the attacker by slot
-- (EntryBlock.Specified). Applied by
-- Parun.Engine.Combat.putOntoBattlefieldBlocking for Create, CreateCopy and
-- MoveToZone alike; Parun.CardSpec lints it on any zone but the battlefield.
--
-- `transformed` is a Bool, not a face name: CR 712.11a names no face, and the
-- layout settles it (Parun.Engine.Card.backFace). MoveToZone of a card alone: no
-- rule puts a token onto the battlefield transformed, and Parun.CardSpec lints
-- that no Create sets it.
--
-- `counters` is CR 122.6's "given counters as it enters", said by the EFFECT; a
-- permanent's own text is EntryRewrite.WithCounters. A rider and not a
-- PutCounters afterwards, because the permanent must never exist on the
-- battlefield without them: Parun.Engine.Event.Core places them before the entry
-- loop and the Moved event, and for a batch of tokens after all are minted but
-- before any entry loop (CR 614.12), so CR 614.16 applies to them.
-- Parun.ReplacementSpec's Eyes of Gitaxias group proves the Create road, its
-- Perennation group CR 614.5 over two kinds at once.
--
-- Keyed by an EntryCounter, a kind plus the entrant it is conditioned on (CR
-- 614.12): Chief Montgomery Scott's "+1/+1 counters on it if it's a creature
-- and ... charge counters on it if it's a Spacecraft". Event.placeRiderCounters
-- reads each gate once the entrant is materialized, so a creature Spacecraft
-- gets both kinds, and the entry loop asks an unmet one again (CR 616.1f).
-- Lint-fenced to MoveToZone (Parun.EffectLintSpec).
--
-- The count is the type parameter: a card writes EntryRiders Quantity and the
-- funnel takes EntryRiders Natural, each evaluated once as the effect is applied
-- (CR 608.2h) by Parun.Engine.Resolve.Common.freezeRiders.
--
-- CR 122.6a's "may specify which player puts those counters on it" is not
-- carried: a rider's counters are always put by the rule's default, the object's
-- controller.
--
-- `under` is CR 110.2a: the player instructed to put the object onto the
-- battlefield, by default the resolving controller, or the control the effect
-- states. The funnel sees only the players MoveToZone reads it into. Inert under
-- a Create, which names its creator itself (CR 111.2); Parun.EffectLintSpec
-- fences it.
-- `exiledFaceDown` is CR 406.3's, a rider so the card never sits face up in exile
-- where the Moved event would read it. Not a status (CR 110.5d); see
-- Object.exiledFaceDown.
--
-- `faceDown` is CR 708.3's, applied by Parun.Engine.Event.Move.changeZoneEntering
-- BEFORE the object enters, so the entry loop, the Moved event and every trigger
-- see CR 708.2a's characteristics. It carries the listing and the reason (CR
-- 708.2a, 708.6) because CR 701.40b's turn-face-up action reads the reason
-- (Parun.Engine.FaceDown.canTurnFaceUp).
--
-- Separate from `exiledFaceDown` (CR 110.5d): this writes Object.facing. Read by
-- MoveToZone alone; Parun.CardSpec lints it on a Create or another zone.
-- `attachedTo` is CR 303.4i's and CR 301.5e's: the entering permanent's host as
-- the EFFECT names it, where CR 303.4f would have the controller choose.
-- EntryHost.Specified is a slot the effect filled, so the engine asks only where
-- it holds several (CR 608.2d). EntryHost.Chosen is CR 303.4f's choice narrowed
-- by the effect's filter, and is read by MoveToZone and by a CreateCopy of a
-- reference card. Parun.EffectLintSpec fences both arms.
data EntryRiders count ability = MkEntryRiders
  { tapped :: TapState.TapState,
    attacking :: Maybe EntryAttack.EntryAttack,
    blocking :: Maybe EntryBlock.EntryBlock,
    transformed :: Bool,
    counters :: Map.Map EntryCounter.EntryCounter count,
    under :: EntryController.EntryController,
    exiledFaceDown :: Bool,
    attachedTo :: Maybe EntryHost.EntryHost,
    faceDown :: Maybe (FaceDownState.FaceDownState ability),
    -- | CR 110.5b: the permanent enters flipped (Homura, Human Ascendant's
    -- "return it to the battlefield flipped"). Battlefield-only, read by
    -- MoveToZone alone; Parun.EffectLintSpec fences both.
    flipped :: Bool,
    -- | CR 707.14: note the card being moved, for a later "copy of the card
    -- with the noted name" (GameState.notedCards).
    noted :: Bool,
    -- | CR 611.2e: the continuous effects the instruction says the permanent
    -- is under as it enters, applied simultaneously with entering (Bronzehide
    -- Lion's "It's an Aura enchantment"). Battlefield-only, and read so by
    -- MoveToZone alone (CR 611.2e's "nontoken permanent"). A Create reads it as
    -- CR 111.3's definitions instead, its token's colour and creature types
    -- (Riptide Replicator), written onto the token's face
    -- (Resolve.Common.bakeTokenCharacteristics). Parun.EffectLintSpec fences
    -- each.
    characteristics :: Seq.Seq (Modification.Modification ability),
    -- | CR 101.1: an instant or sorcery card enters anyway, the instruction
    -- overriding CR 400.4a (Animate Spell). Battlefield-only, read by
    -- MoveToZone alone; Parun.EffectLintSpec fences both.
    admitsInstantOrSorcery :: Bool,
    -- | CR 122.6 / 122.2: the permanent also enters with as many of each kind
    -- of counter as the slot's object had as it last existed (Tawnos's
    -- Coffin's "the noted number and kind of counters"), folded into
    -- `counters` by Parun.Engine.Resolve.Common.freezeRiders. Battlefield-only
    -- and on a MoveToZone alone, both fenced by Parun.EffectLintSpec.
    countersOf :: Maybe SlotName.SlotName,
    -- | CR 614.15: the permanent enters tapped if it matches as it would exist
    -- on the battlefield (CR 614.12), Silver Surfer, Cosmic Voyager's "If a
    -- land enters this way, it enters tapped". `tapped` is the same status with
    -- no condition. Battlefield-only and on a MoveToZone alone, both fenced by
    -- Parun.EffectLintSpec.
    tappedIf :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Eq, Ord, Show)

-- | The value every carrier elides: a card file writes a rider only where the
-- effect says otherwise.
defaultValue :: EntryRiders count ability
defaultValue =
  MkEntryRiders
    { tapped = TapState.Untapped,
      attacking = Nothing,
      blocking = Nothing,
      transformed = False,
      counters = Map.empty,
      under = EntryController.Instructed (PlayerRef.Relative PlayerRelation.You),
      exiledFaceDown = False,
      attachedTo = Nothing,
      faceDown = Nothing,
      flipped = False,
      noted = False,
      characteristics = Seq.empty,
      admitsInstantOrSorcery = False,
      countersOf = Nothing,
      tappedIf = Nothing
    }
