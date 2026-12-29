{-# LANGUAGE Safe #-}

-- | CR 701.72, "assimilate". A keyword action's procedure is rulebook, so it
-- lives here, written as Effects that Parun.Engine.Resolve.Arms.Counters's
-- Effect.Assimilate arm runs through the same executor.
--
-- Two instruction lists over two reserved slots, for rules 701.72a and 701.72b:
-- which applies depends on each object's ZONE as the action is performed, which
-- the arm answers before any instruction runs.
module Parun.Engine.Assimilate where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryCounter as EntryCounter
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Zone as Zone

-- | CR 701.72a / 701.72b's "Borg artifact creature", which keeps every prior
-- type but the creature types, and replaces those (CR 205.1b;
-- Parun.Types.Modification's CardType says why InAddition twice).
--
-- The card types come first, though all three sit in layer 4 under one
-- timestamp: CR 205.3d refuses a creature type to an object that is not a
-- creature.
borgArtifactCreature :: [Modification.Modification ability]
borgArtifactCreature =
  [ Modification.CardType ChangeMode.InAddition CardType.Artifact,
    Modification.CardType ChangeMode.InAddition CardType.Creature,
    Modification.CreatureSubtype ChangeMode.Replace Subtype.Borg
  ]

-- | CR 701.72a over the permanents bound to Binding.assimilatedPermanents, in
-- written order (CR 608.2c): gain control, put the counter, then the type
-- change. So a counter replacement keyed to "a creature you control" reads the
-- permanent as already theirs.
--
-- Duration.Indefinite because rule 701.72a states no duration (CR 611.2a).
permanentInstructions :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
permanentInstructions =
  let ref = ObjectRef.InSlot Binding.assimilatedPermanents
      becomes modification = Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.Indefinite modification ref Nothing)
   in Effect.GainControl (GainControl.MkGainControl Duration.Indefinite ref Nothing (PlayerRef.Relative PlayerRelation.You))
        : Effect.PutCounters
          PutCounters.MkPutCounters
            { PutCounters.kind = CounterKind.PlusOnePlusOne,
              PutCounters.alternatives = [],
              PutCounters.quantity = Quantity.Literal 1,
              PutCounters.ref = ref,
              PutCounters.totalAtMost = Nothing,
              PutCounters.slot = Nothing,
              PutCounters.putter = Nothing,
              PutCounters.also = []
            }
        : fmap becomes borgArtifactCreature

-- | CR 701.72b over the cards bound to Binding.assimilatedCards: one move, CR
-- 608.2f's single event, whose riders carry the counter (CR 122.6) and the type
-- change (CR 611.2e), so no permanent ever exists without either. The move
-- links each arrival to the source, which is CR 701.72c's "assimilated with"
-- for this half of the rule.
cardInstruction :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
cardInstruction =
  Effect.MoveToZone
    MoveToZone.MkMoveToZone
      { MoveToZone.ref = ObjectRef.InSlot Binding.assimilatedCards,
        MoveToZone.zone = Zone.Battlefield,
        MoveToZone.riders =
          EntryRiders.defaultValue
            { EntryRiders.counters = Map.singleton (EntryCounter.unconditional CounterKind.PlusOnePlusOne) (Quantity.Literal 1),
              EntryRiders.characteristics = Seq.fromList borgArtifactCreature
            },
        MoveToZone.slot = Nothing,
        MoveToZone.origin = Nothing,
        MoveToZone.placement = LibraryPlacement.defaultValue,
        MoveToZone.duration = Nothing,
        MoveToZone.piling = Piling.Unpiled
      }
