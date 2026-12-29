{-# LANGUAGE Safe #-}

-- | CR 701.66, "earthbend N". A keyword action's procedure is rulebook, so it
-- lives here, written as Effects that Parun.Engine.Resolve.Arms.Counters's
-- Effect.Earthbend arm runs through the same executor. The one thing card data
-- cannot write is the delayed ability, which is filed on Parun.Engine.Keyword's
-- minted roster.
--
-- CR 701.66b's "whenever a player earthbends" is written from that arm rather
-- than from here, since the rule puts the moment at the CREATION of the delayed
-- ability.
module Parun.Engine.Earthbend where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Mint as Mint
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ArmDelayedTrigger as ArmDelayedTrigger
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Earthbend as Earthbend
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

-- | CR 701.66a's first two sentences, in written order (CR 608.2c): the
-- animation, then the counters.
--
-- THREE Modifications and so three continuous effects, where the rule prints
-- one sentence. Indistinguishable, since the three sit in layers 4, 7b and 6
-- and a timestamp orders only effects competing within one layer (CR 613).
--
-- NO Land card type is added: the object is already a land (rule 701.66a's
-- target, re-checked by CR 608.2b).
--
-- Duration.Indefinite and not UntilEndOfTurn: rule 701.66a states no duration
-- (CR 611.2a).
instructions :: Earthbend.Earthbend -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
instructions earthbend =
  let ref = Earthbend.ref earthbend
      animate modification = Effect.ModifyTarget (ModifyTarget.MkModifyTarget Duration.Indefinite modification ref Nothing)
   in [ animate (Modification.CardType ChangeMode.InAddition CardType.Creature),
        animate (Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just (Quantity.Literal 0)) (Just (Quantity.Literal 0)))),
        animate (Modification.GainKeyword Keyword.Haste),
        Effect.PutCounters
          PutCounters.MkPutCounters
            { PutCounters.kind = CounterKind.PlusOnePlusOne,
              PutCounters.alternatives = [],
              PutCounters.quantity = Earthbend.quantity earthbend,
              PutCounters.ref = ref,
              PutCounters.totalAtMost = Nothing,
              PutCounters.slot = Nothing,
              PutCounters.putter = Nothing,
              PutCounters.also = []
            }
      ]

-- | CR 701.66a's third sentence, as the opcode that creates it. Onset.Immediately
-- with no stated duration -- CR 603.7a's floor and CR 603.7b's default -- because
-- rule 701.66a gates neither end of the envelope: the ability watches from the
-- moment it is created and fires once.
arm :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
arm =
  Effect.ArmDelayedTrigger
    ArmDelayedTrigger.MkArmDelayedTrigger
      { ArmDelayedTrigger.name = returnName,
        ArmDelayedTrigger.onset = Onset.Immediately,
        ArmDelayedTrigger.duration = Nothing,
        ArmDelayedTrigger.ability = Nothing,
        ArmDelayedTrigger.boon = Nothing
      }

-- | The name rule 701.66a's delayed ability is filed under on
-- Parun.Engine.Keyword.mintedDelayedAbilities. A card may not declare one under
-- this name (Parun.CardSpec), which is what makes the fallback order in
-- Parun.Engine.Resolve.Effect immaterial.
returnName :: AbilityName.AbilityName
returnName = AbilityName.MkAbilityName (Text.pack "earthbend")

-- | CR 701.66a: "when that land dies or is put into exile, return it to the
-- battlefield tapped under your control".
--
-- The condition names Parun.Engine.Binding.earthbentLand, which the arming
-- resolution stamped onto the resolving object (CR 603.7c).
--
-- The payload acts on Binding.became and NOT on the earthbent land: the id the
-- condition matched is the battlefield permanent, which no longer exists, while
-- `became` is the card in the graveyard or in exile (CR 400.7).
--
-- EntryRiders.under is its default, the delayed ability's controller (CR
-- 603.7d), the player who earthbent.
returnAbility :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
returnAbility =
  let effect =
        Effect.MoveToZone
          MoveToZone.MkMoveToZone
            { MoveToZone.ref = ObjectRef.InSlot Binding.became,
              MoveToZone.zone = Zone.Battlefield,
              MoveToZone.riders =
                EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped},
              MoveToZone.slot = Nothing,
              MoveToZone.origin = Nothing,
              MoveToZone.placement = LibraryPlacement.defaultValue,
              MoveToZone.duration = Nothing,
              MoveToZone.piling = Piling.Unpiled
            }
      -- CR 701.66a: "when that land dies or is put into exile".
      condition =
        LeavesTrigger.defaultValue
          { LeavesTrigger.permanent = LeavingPermanent.Bound Binding.earthbentLand,
            LeavesTrigger.destinations = Set.fromList [OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.AnyPlayer, OwnedZone.MkOwnedZone Zone.Exile PlayerRelation.AnyPlayer]
          }
   in Mint.trigger (TriggerCondition.Leaves condition) (Seq.singleton effect)
