{-# LANGUAGE Safe #-}

-- | CR 701.57, discover: the whole of the keyword action, built from the effect
-- DSL's own instructions and run by Parun.Engine.Resolve.Arms.Zones.discover.
module Parun.Engine.Discover where

import qualified Data.Sequence as Seq
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TopOfLibraryUntil as TopOfLibraryUntil
import qualified Parun.Types.Zone as Zone

-- | CR 701.57a for this N, in written order, is walk then afterWalk. Two pieces
-- so the arm can bind CR 701.57c's discovered card between them, while every
-- card the walk exiled is still where it arrived.
--
-- The offer and the hand move read only a card the walk stopped on, so a walk
-- that ran the library out (CR 701.57b) offers nothing and puts nothing into
-- the hand (the data\/scenarios\/investigate discover scenarios).
--
-- The player is the discovering one, whose library the walk reads and who is
-- offered the cast (the Zoyowa's Justice scenarios).
walk :: PlayerRef.PlayerRef -> Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
walk discoverer n =
  let exiling = TopOfLibraryUntil.MkTopOfLibraryUntil {TopOfLibraryUntil.player = discoverer, TopOfLibraryUntil.filter = stopsOn n, TopOfLibraryUntil.weight = Quantity.Literal 1, TopOfLibraryUntil.count = Quantity.Literal 1, TopOfLibraryUntil.cap = Nothing, TopOfLibraryUntil.deck = Nothing, TopOfLibraryUntil.end = LibraryPosition.Top}
   in Effect.MoveToZone (move (ObjectRef.TopOfLibraryUntil exiling) Zone.Exile LibraryPlacement.defaultValue (Just Binding.discoveredCards))

-- | CR 701.57a / 701.57c: what the walk stops on, a nonland card with mana
-- value N or less. Among the cards it exiled, only the discovered card passes.
stopsOn :: Integer -> Filter.Filter Keyword.Keyword
stopsOn n = Filter.And [Filter.Not (Filter.HasCardType CardType.Land), atMost n]

-- | The process after the walk: the offer, the hand move and the bottom.
afterWalk :: PlayerRef.PlayerRef -> Integer -> Seq.Seq (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))
afterWalk discoverer n =
  let discovered = ObjectRef.EachCardFromAmong EachCardFromAmong.MkEachCardFromAmong {EachCardFromAmong.slot = Binding.discoveredCards, EachCardFromAmong.filter = stopsOn n, EachCardFromAmong.first = False}
      free =
        CastOffer.MkCastOffer
          { CastOffer.transformed = False,
            CastOffer.withoutPayingManaCost = True,
            CastOffer.payingManaValue = Nothing,
            CastOffer.payingInstead = Nothing,
            CastOffer.spending = ManaSpending.AsProduced,
            CastOffer.restriction = Just (atMost n),
            CastOffer.offeredBy = Nothing,
            CastOffer.faceDown = Nothing,
            CastOffer.payableFromSpent = False,
            CastOffer.reduction = 0,
            CastOffer.additionalMana = Nothing,
            CastOffer.x = Nothing,
            CastOffer.additionalModes = 0,
            CastOffer.withoutExtraTurns = False
          }
   in Seq.fromList
        [ Effect.OfferCast
            OfferCast.MkOfferCast
              { OfferCast.ref = Just discovered,
                OfferCast.outsideTheGame = Nothing,
                OfferCast.caster = discoverer,
                OfferCast.optionality = CastObligation.Optional,
                OfferCast.verb = PermissionVerb.Cast,
                OfferCast.offer = free,
                OfferCast.repetition = CastRepetition.Once,
                OfferCast.copied = False,
                OfferCast.controlWhileResolving = False,
                OfferCast.handingChoices = False,
                OfferCast.targeting = Nothing,
                OfferCast.slot = Nothing
              },
          Effect.MoveToZone (move discovered Zone.Hand LibraryPlacement.defaultValue Nothing),
          Effect.MoveToZone (move (ObjectRef.InSlot Binding.discoveredCards) Zone.Library (LibraryPlacement.RandomOrder LibraryPosition.Bottom) Nothing)
        ]

atMost :: Integer -> Filter.Filter Keyword.Keyword
atMost n = Filter.Measures Measures.MkMeasures {Measures.measure = Measure.ManaValue, Measures.comparison = Comparison.AtMost, Measures.operand = Operand.Literal n}

move :: ObjectRef.ObjectRef -> Zone.Zone -> LibraryPlacement.LibraryPlacement -> Maybe SlotName.SlotName -> MoveToZone.MoveToZone (GrantedAbility.GrantedAbility Card.Card)
move ref zone placement bound =
  MoveToZone.MkMoveToZone
    { MoveToZone.ref = ref,
      MoveToZone.zone = zone,
      MoveToZone.riders = EntryRiders.defaultValue,
      MoveToZone.slot = bound,
      MoveToZone.origin = Nothing,
      MoveToZone.placement = placement,
      MoveToZone.duration = Nothing,
      MoveToZone.piling = Piling.Unpiled
    }
