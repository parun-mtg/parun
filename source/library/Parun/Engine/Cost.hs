{-# LANGUAGE Safe #-}

-- CR 118: what a cost IS, and everything the closed half needs to do with one --
-- the candidates (costsFor), the total (total, CR 601.2f), whether it can be
-- paid (canPay, CR 118.3) and paying it (pay). Parun.Engine.Mana keeps pools,
-- production and spending; this module keeps the cost.
--
-- `pay` serves two contexts: CR 601.2g/h's payment as a spell is cast or an
-- ability activated, and CR 118.12's payment when one RESOLVES. `total`'s CR
-- 601.2f adjustments reach only the first.
--
-- The casing home for Parun.Types.CostComponent; every other module reads the
-- classifications derived here instead -- requiresSicknessCheck (CR 302.6),
-- statesHiddenQuality (CR 118.8c). The three classifications that are NOT here
-- are CR 605.1a's library clause (Parun.Engine.ManaAbility.costMovesLibraryCard),
-- CR 113.6m's cost half (Parun.Engine.AbilityZone.costZones) and CR 606.2's
-- loyalty ability (Parun.Engine.Loyalty), this module being unreachable from
-- each (Cost -> Mana -> Projection -> ManaAbility, AbilityZone; Cost -> Quantity
-- -> Count -> Loyalty).
module Parun.Engine.Cost where

import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Const as Const
import qualified Data.Functor.Identity as Identity
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Monoid as Monoid
import qualified Data.Ord as Ord
import qualified Data.Semigroup as Semigroup
import Data.Sequence (ViewL ((:<)), (<|))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Traversable as Traversable
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.ActivationProhibition as ActivationProhibition
import qualified Parun.Engine.ActivationRestriction as ActivationRestriction
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Blight as Blight
import qualified Parun.Engine.BoundSlots as BoundSlots
import qualified Parun.Engine.Card as Card
import qualified Parun.Engine.Children as Children
import qualified Parun.Engine.Claim as Claim
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.CostAmount as CostAmount.Engine
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Decide as Decide
import qualified Parun.Engine.Detain as Detain
import qualified Parun.Engine.Event.Action as Event
import qualified Parun.Engine.Event.Caused as Event
import qualified Parun.Engine.Event.Choice as Event
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Event.Counters as Event
import qualified Parun.Engine.Event.Create as Event.Create
import qualified Parun.Engine.Event.Damage as Event
import qualified Parun.Engine.Event.Deal as Event
import qualified Parun.Engine.Event.Delayed as Event
import qualified Parun.Engine.Event.Entry as Entry
import qualified Parun.Engine.Event.Leave as Leave
import qualified Parun.Engine.Event.Life as Event
import qualified Parun.Engine.Event.Limit as Event
import qualified Parun.Engine.Event.Propose as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Event.Reveal as Event
import qualified Parun.Engine.Event.Status as Event
import qualified Parun.Engine.Event.Trigger as Trigger
import qualified Parun.Engine.Exile as Exile
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Forage as Forage
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable as Interchangeable
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Loyalty as Loyalty
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.ManaAbility as ManaAbility
import qualified Parun.Engine.ManaRider as ManaRider
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal.Engine
import qualified Parun.Engine.ObjectRestriction as ObjectRestriction
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Players as Players
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Rewrite
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.QuantitySlot as QuantitySlot
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Resolve.Slots as Slots
import qualified Parun.Engine.Reversal as Reversal
import qualified Parun.Engine.RulePermission as RulePermission
import qualified Parun.Engine.Snapshot as Snapshot
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Engine.Summoning as Summoning
import qualified Parun.Engine.Target as Target
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.UntapRestriction as UntapRestriction
import qualified Parun.Engine.WordSwap as WordSwap
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.ActivationProhibition as ActivationProhibition.Type
import qualified Parun.Types.Activations as Activations
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AlternativeCost as AlternativeCost
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.BeamMeUp as BeamMeUp
import qualified Parun.Types.Behold as Behold
import qualified Parun.Types.Binding as Binding.Type
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardTally as CardTally
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.CarryOver as CarryOver
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.CastingPermission as CastingPermission
import qualified Parun.Types.CastingRestriction as CastingRestriction
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.CausedAct as CausedAct
import qualified Parun.Types.ChangeWord as ChangeWord
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.ChosenCounters as ChosenCounters
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Claim as Claim.Type
import qualified Parun.Types.ClaimAxis as ClaimAxis
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ComputedLife as ComputedLife
import qualified Parun.Types.Condition as Condition.Type
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAddition as CostAddition
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostRole as CostRole
import qualified Parun.Types.CostScale as CostScale
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterClaim as CounterClaim
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.DamageEvent as DamageEvent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.DiscardCause as DiscardCause
import qualified Parun.Types.DrawKind as DrawKind
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.EnclosingEvent as EnclosingEvent
import qualified Parun.Types.ExileCardsTotalling as ExileCardsTotalling
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExileMaterials as ExileMaterials
import qualified Parun.Types.ExilePermanents as ExilePermanents
import qualified Parun.Types.ExilePlayPermission as ExilePlayPermission
import qualified Parun.Types.ExileTopFromGraveyard as ExileTopFromGraveyard
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownState as FaceDownState
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlashPermission as FlashPermission
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Gift as Gift
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordCost as KeywordCost
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.KeywordCostPart as KeywordCostPart
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifePerCounter as LifePerCounter
import qualified Parun.Types.LimitedAct as LimitedAct
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaAbilityPerformer as ManaAbilityPerformer
import qualified Parun.Types.ManaAbilityResolved as ManaAbilityResolved
import qualified Parun.Types.ManaActivation as ManaActivation
import qualified Parun.Types.ManaAdded as ManaAdded
import qualified Parun.Types.ManaAddedCause as ManaAddedCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaOption as ManaOption
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaSegment as ManaSegment
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ManaValuePayment as ManaValuePayment
import qualified Parun.Types.ManaWindow as ManaWindow
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.MergeComponent as MergeComponent
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveCardsFromHand as MoveCardsFromHand
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveTopOfLibrary as MoveTopOfLibrary
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OpponentPurpose as OpponentPurpose
import qualified Parun.Types.OptionalCost as OptionalCost
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Payment as Payment
import qualified Parun.Types.PaymentMoment as PaymentMoment
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PendingTrigger as PendingTrigger
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerSlot as PlayerSlot
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.ProposedEvent as ProposedEvent
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity.Type
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementCandidate as ReplacementCandidate
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.ReturnPermanents as ReturnPermanents
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SecretChoice as SecretChoice
import qualified Parun.Types.Selection as Selection
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendTrigger as SpendTrigger
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TallyShare as TallyShare
import qualified Parun.Types.TapCause as TapCause
import qualified Parun.Types.TapForTotalPower as TapForTotalPower
import qualified Parun.Types.TapKeyword as TapKeyword
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TappedForMana as TappedForMana
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.Threshold as Threshold
import qualified Parun.Types.TotalPowerAct as TotalPowerAct
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnWindow as TurnWindow
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Undoing as Undoing
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.XConfinement as XConfinement
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZonePermission as ZonePermission

-- CR 118.6: the cost of an object with no mana cost. Also the ChooseCost
-- fallback's answer when no candidate was offered.
unpayable :: Cost.Cost Keyword.Type.Keyword
unpayable = Cost.MkCost {Cost.mana = Nothing, Cost.components = []}

-- CR 118.9's alternative cost: the printed cost with the mana part replaced by
-- the amount the effect stated, and never Nothing, CR 118.6's unpayable cost. The
-- additional costs ride along (CR 118.9d), and the face is the one being CAST (CR
-- 709.3a / 712.8a).
--
-- The face's CHOICE costs do not ride here, one of them being more than one
-- cost: every caller passes the result through `choiceVariants`.
insteadOfManaCost :: ManaCost.ManaCost -> Face.Face card -> Cost.Cost Keyword.Type.Keyword
insteadOfManaCost mana face =
  fixedXUnlessPaid face $
    Cost.MkCost
      { Cost.mana = Just mana,
        Cost.components = CastingCosts.additionalCosts (Face.castingCosts face)
      }

-- CR 107.3b: `cost`, laid in place of the face's mana cost, with the X its kept
-- additional costs carry fixed at 0 where the face's mana cost has an {X} and
-- `cost`'s mana has none: Bond of Agony cast free pays 0 life. A face without
-- {X} keeps its X (Hatred cast free still names one), and so does a face
-- whose text defines it (CR 107.3c). The scenarios bond-of-agony-cast-free-*
-- prove it, and paidInstead's Bolas's Citadel scenario the defined X.
fixedXUnlessPaid :: Face.Face card -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
fixedXUnlessPaid face cost = if choosesX face && not (manaHasVariable cost) then CostAmount.Engine.substituteAnnounced Binding.variableX 0 cost else cost

-- CR 107.3b: the optional additional cost `extra` as a cast paying `paying`
-- owes it, its X fixed at 0 where the face's mana cost has an {X} and `paying`
-- has none anywhere: the replicate Djinn Illuminatus gives a Blaze cast free
-- costs {R}. An X the paid cost names outside its mana (Conflagrate's flashback
-- discard) is announced and shared (CR 107.3a). The scenarios
-- a-blaze-cast-free-under-djinn-illuminatus-replicates-for-red-alone and
-- conflagrate-flashed-back-under-djinn-illuminatus-replicates-at-the-announced-x
-- prove both, and
-- spell-burst-free-at-x-0-with-no-legal-target-is-not-offered-its-djinn-illuminatus-replicate
-- that the offer is priced so.
additionalAtX :: Maybe (Face.Face card) -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
additionalAtX face paying extra = if maybe False choosesX face && not (hasVariable paying) then substituteX 0 extra else extra

-- CR 107.3a / 107.3c: does the face's mana cost have an {X} its text leaves the
-- caster to choose?
choosesX :: Face.Face card -> Bool
choosesX face = Maybe.isNothing (Face.definedX face) && manaHasVariable (Cost.MkCost (Face.manaCost face) [])

-- CR 118.9: the alternative cost a CR 601.3 permission or a CR 608.2g offer
-- states, settled against the face being cast.
--
-- A mana value paid as mana is that much generic mana (CR 107.4b); a waterbend
-- {X} is that mana plus CR 701.67b's licence scoped to it, the shape a printed
-- waterbend cost takes (CostComponent.WaterbendInstead); a life payment is CR
-- 119.4's and an energy one CR 107.14's, each beside an empty mana cost. Each
-- amount is read off the FACE and not the card, so a split card's half is priced at its
-- own mana value (CR 202.3d, 709.3b), and X in that face's own cost counts 0
-- (CR 202.3e) and is fixed at 0 (CR 107.3b, fixedXUnlessPaid's), as the rulings
-- of Hama, the Bloodbender (2025-10-02) and Nashi, Moon Sage's Scion
-- (2022-02-18) force: "the only legal choice for X is 0". An X the face's text
-- defines counts (CR 107.3c), so each payment carries it once per {X} as the
-- cast binds it: the scenarios
-- spoils-of-war-from-bolas-s-citadel-pays-life-equal-to-its-defined-mana-value
-- and spoils-of-war-exiled-by-hama-waterbends-its-defined-mana-value prove it.
permissionCost :: PermissionCost.PermissionCost -> Face.Face card -> Cost.Cost Keyword.Type.Keyword
permissionCost alternative face = paidInstead alternative face Cost.MkCost {Cost.mana = Nothing, Cost.components = CastingCosts.additionalCosts (Face.castingCosts face)}

-- permissionCost laid over `cost`, the printed cost a candidate already priced:
-- its mana replaced, its components kept (CR 118.9d), so a choice cost
-- `choiceVariants` expanded survives (Parun.Types.CastFromZone.alternativeCost).
paidInstead :: PermissionCost.PermissionCost -> Face.Face card -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
paidInstead alternative face cost =
  let manaValue = Integer.toNaturalSaturating (maybe 0 Quantity.manaCostValue (Face.manaCost face))
      defined :: Int
      defined = if Maybe.isJust (Face.definedX face) then maybe 0 (Integer.toIntSaturating . Quantity.variablesOf) (Face.manaCost face) else 0
      generic = ManaCost.MkManaCost ((Monad.guard (manaValue > 0) *> [ManaSymbol.Generic manaValue]) <> replicate defined ManaSymbol.Variable)
      -- The mana value as a payment outside the mana part, ahead of the kept
      -- components.
      paidAs component =
        Cost.MkCost
          { Cost.mana = Just (ManaCost.MkManaCost []),
            Cost.components =
              (Monad.guard (manaValue > 0) *> [component (CostAmount.Fixed manaValue)])
                <> replicate defined (component (CostAmount.Announced Binding.variableX))
                <> Cost.components cost
          }
   in fixedXUnlessPaid face $ case alternative of
        PermissionCost.InsteadOfManaCost mana -> cost {Cost.mana = Just mana}
        PermissionCost.PayManaValue ManaValuePayment.GenericMana -> cost {Cost.mana = Just generic}
        PermissionCost.PayManaValue ManaValuePayment.Waterbend ->
          Cost.MkCost
            { Cost.mana = Just generic,
              Cost.components = CostComponent.WaterbendInstead (CostAmount.Fixed manaValue : replicate defined (CostAmount.Announced Binding.variableX)) : Cost.components cost
            }
        PermissionCost.PayManaValue ManaValuePayment.Life -> paidAs CostComponent.PayLife
        PermissionCost.PayManaValue ManaValuePayment.Energy -> paidAs CostComponent.PayEnergy

-- CR 118.9's "without paying its mana cost", which is insteadOfManaCost of an
-- EMPTY ManaCost -- {0} (CR 118.5a).
withoutPayingManaCost :: Face.Face card -> Cost.Cost Keyword.Type.Keyword
withoutPayingManaCost = insteadOfManaCost (ManaCost.MkManaCost [])

-- A candidate no keyword ability offered: the printed cost, a printed
-- alternative, or a cost an effect applied (CR 118.9).
untagged :: Cost.Cost Keyword.Type.Keyword -> CandidateCost.CandidateCost
untagged = CandidateCost.plain Nothing

-- The first offered candidate, or `unpayable` when none was offered.
firstOffered :: [CandidateCost.CandidateCost] -> CandidateCost.CandidateCost
firstOffered candidates = case candidates of
  c : _ -> c
  [] -> CandidateCost.unpayable

-- CR 702.37a and CR 702.168a: what a face-down cast pays. Both rules fix it at
-- {3}, so one value serves both. An alternative cost (CR 118.9) stated by the
-- rule rather than by a card, which is why it is minted here and not read off
-- Keyword.Morph or Keyword.Disguise -- those constructors carry CR 702.37e's and
-- CR 702.168d's special-action costs, a different amount on every printing. No
-- additional costs ride along: CR 702.37c and CR 702.168b measure the cast
-- against the face-down characteristics, which neither rule's listing prints one
-- in.
faceDownCost :: Cost.Cost Keyword.Type.Keyword
faceDownCost =
  Cost.MkCost
    { Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 3]),
      Cost.components = []
    }

-- CR 702.143d's "that effect may give the card a foretell cost", as every
-- printing states it: the mana cost of the face being cast, reduced by the amount
-- the effect stated (Ethereal Valkyrie's {2}), beside that payload. Nothing when
-- no effect gave this foretold card a cost.
--
-- Settled HERE, at CR 601.2b where the candidate costs are named, rather than
-- when the effect resolved. Two rules push it here and neither is about
-- convenience:
--
--   * CR 712.8b chooses which face of a modal double-faced card is being cast,
--     and rule 702.143d's cost is that face's mana cost reduced -- the Valkyrie's
--     own ruling says the foretell cost is based on the mana cost of the face
--     cast from exile. A cost settled when the card was exiled could only be one
--     face's.
--   * It is still a COST and never a CR 601.2f reduction, which is what settling
--     it before that rule buys: rule 601.2f applies the board's increases before
--     its reductions, so a {W}{U} card given "mana cost reduced by {2}" under a
--     {3} tax costs {3}{W}{U} here, where a reduction carried into rule 601.2f
--     would have taken the {2} off the tax and left {1}{W}{U}.
--
-- Nothing for a face with no mana cost -- a land (CR 202.1b) -- which leaves the
-- card foretold with no foretell cost of its own and so with no cast to price
-- here. That is rule 702.143d's "for any foretell cost it has" read at zero.
--
-- No additional costs ride along: the caller wraps this in `withAdditional`, CR
-- 118.9d, exactly as it wraps a printed foretell cost.
grantedForetellCost :: Face.Face card -> Object.Object -> Maybe (KeywordCost.KeywordCost Keyword.Type.Keyword, Cost.Cost Keyword.Type.Keyword)
grantedForetellCost face obj = do
  payload <- KeywordCost.ManaCostReducedBy <$> Object.foretellCostReduction obj
  cost <- Keyword.keywordCostFor (Face.manaCost face) payload
  pure (payload, cost)

-- The candidate costs for CASTING this object (CR 601.2b) -- from hand, the
-- printed one first, then each alternative, and last any standing CR 118.9
-- grant. Empty for anything that is not a card; a LAND yields one candidate whose
-- mana part is Nothing (CR 202.1), which CR 118.6 makes unpayable.
--
-- The candidates depend on the ZONE, CR 702.34a's permission and its cost being
-- one sentence; on WHICH FACE is being cast (CR 709.3a), which is why the name
-- arrives as an argument; and on the object's FACING, a face-down proposal
-- paying rule 702.37a's {3} and nothing else (CR 708.2a). The facing is asked
-- ahead of the zone case, that ability functioning in any zone the card could be
-- played from. Defined in terms of candidateCostsFor below so the two cannot
-- drift.
costsFor :: PlayerId.PlayerId -> CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> [Cost.Cost Keyword.Type.Keyword]
costsFor pid name oid gs = fmap CandidateCost.cost (candidateCostsFor pid name oid gs)

-- costsFor's list with WHICH ability offered each candidate recorded -- the fact
-- CR 702.34a's "if the flashback cost was paid", CR 702.133a's jump-start clause
-- and CR 702.103b's rewrite of a spell cast bestowed are conditioned on. The
-- GRAVEYARD arm tags the first two, and `bestowed` below tags from every zone
-- the printed cost is offered in, which is the zone half of rule 702.103a; CR
-- 702.127a's aftermath asks about the ZONE instead and needs no tag of its own.
candidateCostsFor :: PlayerId.PlayerId -> CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> [CandidateCost.CandidateCost]
candidateCostsFor pid name oid gs = candidateCostsGiven False (Projection.project oid gs) (asSpellProjected pid oid gs) pid name oid gs

-- Every casting permission a card has where it lies (CR 113.6, 613.1f): the ones
-- its projection carries -- printed (Panglacial Wurm) or granted
-- (Modification.GainCastingPermission) -- plus the ones rule 702 gives it for
-- its projected keywords. Both are read off the OBJECT, so the CR 709.3a half
-- the caller stamped is the one projected. Parun.CastSpec's "CR 601.3 a granted
-- permission lets a creature card be cast while searching" proves the grant
-- reaches a library.
--
-- The face's own type line is what answers rule 702.34a's "if the resulting
-- spell is an instant or sorcery spell", and it is the PROPOSED face's because
-- the caller has already narrowed to one. CR 601.3e's Melek example is that same
-- reading one zone over: under "you may cast instant and sorcery spells from the
-- top of your library", an adventurer card offers its instant Adventure half and
-- not its creature half.
--
-- Here rather than in Parun.Engine.Cast, whose gates read it, because
-- candidateCostsGiven's graveyard arm prices a permission that names its cost.
--
-- `projected` is the card's projection on `gs`, which candidateCostsGiven
-- shares with its other readers (#9709). `pid` is the player who would cast
-- it, whom a permission's condition is asked of (PlayerEffect.permissionHolds).
permissionsOf :: PlayerId.PlayerId -> PC.ProjectedCharacteristics -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> [CastingPermission.CastingPermission]
permissionsOf pid projected oid face gs =
  filter (PlayerEffect.permissionHolds pid oid gs) (PC.castingPermissions projected)
    <> Keyword.castingPermissionsOf (TypeLine.types (Face.typeLine face)) (Map.keysSet (PC.keywords projected))

-- CR 601.3 / 113.6f: does this permission the card carries for itself open
-- `zone` to its owner, whichever cost it admits? candidateCostsGiven prices
-- the cast, and offers nothing where the permission admits nothing.
permitsFromZone :: Zone.Zone -> CastingPermission.CastingPermission -> Bool
permitsFromZone zone permission = case permission of
  CastingPermission.CastFrom own -> ZonePermission.from own == zone
  CastingPermission.PlayFromGraveyard -> zone == Zone.Graveyard
  CastingPermission.CastFromLibraryWhileSearching -> False
  CastingPermission.CastAsThoughItHadFlash {} -> False

-- CR 601.3 / 109.5: does a permission the card carries for itself (Khan,
-- Vengeful Heart's "you may cast this card from exile") open `zone` to `pid`,
-- its owner?
ownPermissionOpens :: Zone.Zone -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Bool
ownPermissionOpens zone pid oid face gs =
  fmap Object.owner (Game.lookupObject oid gs) == Just pid && Foldable.any (permitsFromZone zone) (permissionsOf pid (Projection.project oid gs) oid face gs)

-- CR 118.8 / 118.9 / 614.1d: a graveyard permission the card carries for itself
-- that prices or adds to a cast made under it -- an additional cost (Demonic
-- Embrace), an alternative cost (Squee, Dubious Monarch), entry counters
-- (Hundred-Battle Veteran) or an exile rider (Glimpse the Cosmos) -- and so is
-- a way of its own
-- (Parun.Engine.Cast.ownGraveyardWays).
addsToItsCast :: CastingPermission.CastingPermission -> Bool
addsToItsCast permission = case permission of
  CastingPermission.CastFrom own -> not (Foldable.null (ZonePermission.additionalCosts own)) || Maybe.isJust (ZonePermission.entersWith own) || Maybe.isJust (ZonePermission.alternativeCost own) || Maybe.isJust (ZonePermission.exiledInstead own)
  CastingPermission.PlayFromGraveyard -> False
  CastingPermission.CastFromLibraryWhileSearching -> False
  CastingPermission.CastAsThoughItHadFlash {} -> False

-- CR 712.8d / 613.1f: the keywords a double-faced card's FRONT face has where
-- the card lies -- its projection with the object stamped as that face, face up
-- -- rather than the ones it prints, so a disturb or more than meets the eye an
-- effect grants counts and one a layer-6 removal takes away does not. A card
-- exiled face down is read turned up, since CR 406.3a turns it up before it is
-- played: Parun.CastPermissionSpec's "CR 406.3a / 702.162a a Ratchet exiled face
-- down with Urianger is offered and cast converted". Read by
-- the converted-face offer and price alike (Parun.Engine.Cast.castableFacesFor,
-- candidateCostsGiven below), so the two cannot disagree. Parun.TransformSpec's
-- "CR 702.146a a disturb granted to a card in a graveyard casts it transformed"
-- proves the grant.
frontFaceKeywords :: ObjectId.ObjectId -> Card.Type.Card -> GameState.GameState -> Set.Set Keyword.Type.Keyword
frontFaceKeywords oid card gs =
  let front o = o {Object.face = Just (Face.name (Card.frontFace card)), Object.facing = Facing.FaceUp, Object.exiledFaceDown = False}
   in Map.keysSet (Projection.keywordsOf oid gs {GameState.objects = Map.adjust front oid (GameState.objects gs)})

-- | CR 601.2h: the face's own "Spend only ... to cast this spell" rides every
-- candidate, the printed cost and each alternative alike, beside any spend rule
-- an alternative brings (Myr Superion). A face whose spend rules a layer-6 wipe
-- took (Projection.wipedFace) brings none.
withSpendRules :: Face.Face card -> CandidateCost.CandidateCost -> CandidateCost.CandidateCost
withSpendRules face candidate =
  candidate
    { CandidateCost.spendOnly =
        CandidateCost.spendOnly candidate
          <> do
            CastingRestriction.SpendOnly specified <- Face.castingRestrictions face
            pure specified
    }

-- CR 118.8 / 601.2b: one candidate per way of paying this face's CHOICE costs --
-- Caustic Exhale's "behold a Dragon or pay {1}". Folded into every candidate
-- rather than into the printed cost alone, `withAdditional`'s reason one field
-- over: CR 118.9d sends an additional cost through an alternative one unchanged.
--
-- The PRODUCT over the face's choices, which is CR 118.8a's "any number of
-- additional costs" read at more than one: two choices on one face are four
-- candidates, each of them a whole total for CR 601.2f to lock in.
--
-- Announced and not paid: the branch is settled at CR 601.2b, by
-- Prompt.ChooseCost beside every other candidate, which is what keeps the choice
-- the CASTER's and leaves an option the board cannot pay out of the offer (CR
-- 118.3) instead of stranding the cast at CR 601.2h.
--
-- The chosen branch is not TAGGED: CandidateCost.keyword names the keyword
-- ability that offered a cost (CR 702.34a), and a choice printed inside an
-- additional cost is not one.
--
-- The branch is recorded by its index (CandidateCost.printedChoices), which CR
-- 607.2i's "whether that cost was paid" reads where two options bind the same
-- slot (Lethal Throwdown). CR 701.4b's "if a [quality] was beheld" reads the
-- slot the option's own payment bound instead (Binding.beheldObject).
choiceVariants :: Face.Face card -> CandidateCost.CandidateCost -> [CandidateCost.CandidateCost]
choiceVariants face candidate =
  fmap (\(chosen, cost) -> candidate {CandidateCost.cost = cost, CandidateCost.printedChoices = chosen}) (indexedChoices (CastingCosts.additionalCostChoices (Face.castingCosts face)) (CandidateCost.cost candidate))

-- | One cost per way of paying these choices beside `cost`, the product over
-- them in printed order. A spell's (`choiceVariants`) and an activated
-- ability's (Parun.Engine.Activatable.costsFor, CR 602.2b) are the same
-- expansion.
withChoices :: [CostChoice.CostChoice] -> Cost.Cost Keyword.Type.Keyword -> [Cost.Cost Keyword.Type.Keyword]
withChoices choices = fmap snd . indexedChoices choices

-- | `withChoices` with the index of the option each choice took, in printed
-- order.
indexedChoices :: [CostChoice.CostChoice] -> Cost.Cost Keyword.Type.Keyword -> [([Natural.Type.Natural], Cost.Cost Keyword.Type.Keyword)]
indexedChoices choices cost =
  let variants costs choice = do
        (chosen, sofar) <- costs
        (index, option) <- zip [0 ..] (NonEmpty.toList (CostChoice.unwrap choice))
        pure (chosen <> [index], plus sofar option)
   in Foldable.foldl' variants [([], cost)] choices

-- | CR 702.48a: offering, an optional ADDITIONAL cost, so a candidate is offered
-- as it stands and once more per sacrificeable [quality] permanent, which
-- carries the widened window. CR 118.9d applies it to an alternative cost too,
-- so an effect's applied cost (Parun.Engine.Resolve.Arms.Zones's OfferCast) goes
-- through this as the board's candidates do. The victim is named outright for
-- `emerged`'s reason (CR 702.48b), and its mana cost is read off the
-- projection, so a Clone reduces by what it copied; CR 702.48c sends that
-- through CR 118.7. The offering keyword is read off `onStack`, the spell's
-- keywords (`spellKeywords`'), rule 702.48a's ability functioning while the
-- spell is on the stack.
withOffering :: Set.Set Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> [CandidateCost.CandidateCost]
withOffering onStack pid oid gs candidate =
  candidate
    : do
      quality <- Keyword.offeringQualities onStack
      vid <- Replacement.sacrificeCandidates (Just pid) Map.empty pid (Just oid) quality gs
      pure
        ( CandidateCost.widened
            Nothing
            candidate
              { CandidateCost.cost = (CandidateCost.cost candidate) {Cost.components = Cost.components (CandidateCost.cost candidate) <> [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.Type.IsObject vid) Set.empty)]},
                CandidateCost.reductions = CandidateCost.reductions candidate <> [AppliedReduction.MkAppliedReduction (Maybe.fromMaybe (ManaCost.MkManaCost []) (Filter.manaCost (Projection.viewOfObject vid gs))) 0 Nothing]
              }
        )

-- | CR 702.119c: the permanent an emerge candidate sacrifices for its emerge
-- cost, Nothing for any other candidate. The FIRST component naming its
-- permanent outright is `emerged`'s: `withOffering` appends its own after it.
emergeVictim :: CandidateCost.CandidateCost -> Maybe ObjectId.ObjectId
emergeVictim candidate = case CandidateCost.keyword candidate of
  Just (Keyword.Type.Emerge _) ->
    let named component = case component of
          CostComponent.Sacrifice sacrifice | Filter.Type.IsObject vid <- Sacrifice.whichPermanents sacrifice -> Just vid
          _ -> Nothing
     in Maybe.listToMaybe (Maybe.mapMaybe named (Cost.components (CandidateCost.cost candidate)))
  _ -> Nothing

-- | CR 118.8a / 601.2b: each optional additional cost an effect offers
-- (Parun.Engine.PlayerEffect.spellOptionalAdditions) doubles the candidates:
-- one announced without it, one with its components added at their scale
-- (`plusComponents`) and its reduction brought along, so CR 601.2f takes the
-- reduction only from a cast that pays (Defiler of Dreams), as is its entry
-- payoff (Chorus of the Conclave). Two offers are four
-- candidates, CR 118.8a's "any number of additional costs". CR 118.9d applies
-- it to an alternative cost too, so an effect's applied cost goes through this
-- as `withOffering` does.
--
-- Asked of the board the candidate's announcement makes. A prototype
-- candidate's `gs` is already that board (prototypedBoards), so Defiler of
-- Dreams offers its life to a prototyped Hulking Metamorph (the scenario
-- defiler-of-dreams-offers-2-life-to-a-prototyped-hulking-metamorph proves it).
-- CR 702.103b makes the bestow candidate an Aura enchantment spell, never also
-- a creature spell (Boon Satyr's ruling), so Chorus of the Conclave offers a
-- bestowed Boon Satyr nothing (the scenario
-- chorus-of-the-conclave-offers-nothing-to-a-bestowed-boon-satyr proves it).
-- Mutate keeps it a creature spell (CR 702.140a), and a face-down or half cast
-- is stamped before pricing (Parun.Engine.Cast.asProposed).
withOptionalAdditions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> [CandidateCost.CandidateCost]
withOptionalAdditions pid oid gs candidate =
  let board = case CandidateCost.keyword candidate of
        Just (Keyword.Type.Bestow _) -> Game.stampBestowed oid gs
        _ -> gs
      paying sofar (addition, reduction) =
        sofar
          { CandidateCost.cost = plusComponents (CostAdjustments.MkCostAdjustments [] [] (fmap (\component -> (CostAddition.scale addition, component)) (CostAddition.components addition)) [] KeywordCostChange.none) (CandidateCost.cost sofar),
            CandidateCost.reductions = CandidateCost.reductions sofar <> [reduction],
            CandidateCost.entersWith = CandidateCost.entersWith sofar <> Maybe.maybeToList (CostAddition.entersWith addition)
          }
      variants candidates offer = Foldable.concatMap (\sofar -> [sofar, paying sofar offer]) candidates
   in Foldable.foldl' variants [candidate] (PlayerEffect.spellOptionalAdditions pid oid board)

-- | The optional-cost declarations castability is asked under, for a target as
-- for the total (Cast.payableDeclaring): none, or one of the spell's optional
-- additional costs (CR 118.8b) declared once.
--
-- Unprinted: a reduction read off two optional costs declared together, or one
-- declared more than once, would need those combinations here too.
--
-- `onStack` is the spell's keywords (asSpellProjected) on the board asked.
gateDeclarations :: Set.Set Keyword.Type.Keyword -> [Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural)]
gateDeclarations onStack =
  Map.empty : fmap (\keyword -> Map.singleton keyword (Map.singleton (KeywordInstance.Own 1) 1)) (Keyword.optionalCosts onStack)

-- | CR 601.2b's record, written onto the spell's own stack incarnation -- CR
-- 702.33d's "that spell has been kicked" among it. Read back by Quantity.TimesPaid
-- through the CR 613 projection, which is how the card's own CR 702.33e ability
-- and CR 702.157a's trigger see it.
--
-- A write of a field no layer computes, and one direction only: rule 702.33d gives
-- no way to unkick a spell, and CR 400.7 ends the designation with the incarnation
-- (Object.newIncarnation), so nothing has to clear it.
--
-- Filed under Keyword.paymentKey, so a later CR 612 text change of the keyword's
-- word does not lose the payment.
stampPaidCosts :: Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
stampPaidCosts paid sid gs =
  gs
    { GameState.objects =
        Map.adjust (\o -> o {Object.paidCosts = Map.mapKeysWith Map.union Keyword.paymentKey paid}) sid (GameState.objects gs)
    }

-- | CR 601.3d: does a flash permission's condition hold on `gs` with the card
-- not yet cast, its {X} 0 (CR 107.3g: off the stack) and its targets `aiming`?
-- withFlashPermission's haddock names the proofs.
flashConditionHolds :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> Condition.Type.Condition -> Bool
flashConditionHolds aiming pid oid face gs =
  let atZero o = o {Object.bindings = Map.union (Object.bindings o) (Binding.fromChoices Map.empty (Just 0) Seq.empty)}
      board = Game.withoutBeingCast gs
   in ActivationRestriction.onlyIfHolds aiming pid oid (if manaHasVariable (Cost.MkCost (Face.manaCost face) []) then board {GameState.objects = Map.adjust atZero oid (GameState.objects board)} else board)

-- | CR 601.3c / 601.3d: the card's own permissions to be cast as though it had
-- flash whose condition holds as the cast begins, with the caster as CR
-- 109.5's "you". A free one widens the candidate's window in place; one naming
-- an additional cost, mana or a behold, offers the candidate once more with that cost added (CR
-- 601.2f) and the window carried, so it is paid only by a cast that uses the
-- permission. One naming an alternative cost does so with that cost paid
-- rather than the printed one (CR 118.9, overPrinted), and only for the printed
-- candidate: the scenarios qasali-ambusher-* prove it. Offered at sorcery
-- timing too, since CR 702.8a's window is any
-- time its caster could cast an instant, which CR 117.1a's "any time they have
-- priority" includes; the scenario
-- harbinger-of-the-tides-cast-in-a-main-phase-may-pay-two-more proves it. The
-- scenarios harbinger-of-the-tides-* and swift-reckoning-* prove both shapes.
--
-- The condition is asked of the board after CR 601.2a's move
-- (Game.withoutBeingCast), so a card cast from a graveyard does not count
-- itself there (Swift Reckoning's ruling); the scenarios
-- swift-reckoning-from-a-graveyard-* prove it. The candidate carries the
-- condition (CandidateCost.windowIf), and Parun.Engine.Cast.flashRefusedAt
-- re-asks it once X is announced: Silver Scrutiny's "if X is 3 or less" holds
-- of the card's X of 0 (CR 107.3g) and not always of the spell's; the
-- scenarios silver-scrutiny-* prove it. So too CR 601.3c's "if it's cast using
-- teamwork" (Quantum Reduction), which holds as the cast begins where some
-- optional cost's declaration (gateDeclarations) would make it; the scenarios
-- quantum-reduction-* prove it.
--
-- One naming a target slot (CR 601.2c, Flash Photography's "if it targets a
-- permanent you control") is offered whatever the targets could be:
-- Parun.Engine.Cast.aimedWindow holds the gate to an aiming meeting it, and
-- the cast to the targets announced (CR 601.2e). The scenarios
-- flash-photography-* and timely-ward-* prove it.
--
-- One naming a delayed ability (CR 603.7g) is offered as a candidate of its own
-- too, tagged with the name: Spider Climb's ruling (2022-12-08) has a cast
-- another permission allowed create none, and which permission a cast used is
-- the caster's to say
-- (docs/decisions/who-says-which-permission-a-cast-of-spider-climb-used.md).
-- Parun.Engine.Cast.windowedCandidates keeps it only where CR 307.5a's test
-- holds.
withFlashPermission :: PC.ProjectedCharacteristics -> Set.Set Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face Card.Type.Card -> GameState.GameState -> CandidateCost.CandidateCost -> [CandidateCost.CandidateCost]
withFlashPermission projected onStack pid oid face gs =
  let holds condition = namesTargetSlot oid gs condition || Foldable.any (\paid -> flashConditionHolds Map.empty pid oid face (stampPaidCosts paid oid gs) condition) (gateDeclarations onStack)
      permitted = do
        CastingPermission.CastAsThoughItHadFlash permission <- permissionsOf pid projected oid face gs
        Monad.guard (Foldable.all holds (FlashPermission.condition permission))
        -- The route a cast takes, whatever condition opened it.
        pure (permission {FlashPermission.condition = Nothing}, FlashPermission.condition permission)
      -- An absent mana part adds {0}, not CR 118.6's unpayable Nothing.
      addition route cost = plus cost Cost.MkCost {Cost.mana = Just (Maybe.fromMaybe (ManaCost.MkManaCost []) (FlashPermission.additionalMana route)), Cost.components = FlashPermission.additionalCosts route}
   in \candidate ->
        Foldable.foldl'
          (flip CandidateCost.widened)
          candidate
          (fmap snd (filter (\(route, _) -> route == FlashPermission.plain) permitted))
          : do
            (route, condition) <- permitted
            Monad.guard (route /= FlashPermission.plain)
            priced <- maybe (pure (CandidateCost.cost candidate)) (\paid -> Maybe.maybeToList (overPrinted paid face candidate)) (FlashPermission.alternativeCost route)
            pure
              ( CandidateCost.widened
                  condition
                  candidate
                    { CandidateCost.cost = addition route priced,
                      CandidateCost.arms = FlashPermission.outsideSorceryTiming route
                    }
              )

-- CR 118.9 / 118.9a / 118.9d: `candidate`'s cost with `alternative` paid
-- rather than its printed share, every additional cost kept, where the
-- candidate is the printed cost (no keyword's, its mana the face's own followed
-- by any additional mana `plus` appended) or a prototyped cast's own (CR
-- 719.3b). Nothing where it is already an
-- alternative cost, a keyword's or an effect's grant (Warped Space's {0}),
-- since only one applies to a spell (CR 118.9a).
overPrinted :: PermissionCost.PermissionCost -> Face.Face card -> CandidateCost.CandidateCost -> Maybe (Cost.Cost Keyword.Type.Keyword)
overPrinted alternative printedFace candidate = do
  let cost = CandidateCost.cost candidate
      face = maybe id prototypedFace (CandidateCost.prototyped candidate) printedFace
  Monad.guard (CandidateCost.keyword candidate == fmap Keyword.Type.Prototype (CandidateCost.prototyped candidate) && Maybe.isNothing (CandidateCost.granted candidate))
  added <- case (Face.manaCost face, Cost.mana cost) of
    (Nothing, Nothing) -> Just []
    (Just (ManaCost.MkManaCost printed), Just (ManaCost.MkManaCost symbols)) -> List.stripPrefix printed symbols
    _ -> Nothing
  pure (plus (paidInstead alternative face cost) (Cost.MkCost (Just (ManaCost.MkManaCost added)) []))

-- CR 702.170d: may this player cast this PLOTTED card? Four conjuncts, and the
-- rule states each of them:
--
--   * the card is plotted, which is the Object.plotted stamp Parun.Engine.Plot
--     wrote;
--   * this player is its OWNER -- "a plotted card's OWNER may cast it from
--     exile" -- where CR 716.3d's permission names a player instead, which is why
--     the two are separate disjuncts of Cast.exileOpen rather than one test;
--   * the turn is a LATER one than the stamp, "during any turn after the turn in
--     which it became plotted". A strict comparison on TurnRegisters.turnNumber,
--     which counts every turn the game takes -- extra turns (CR 500.7) included
--     -- so the clause needs no other bookkeeping.
--   * the window, "during their main phase while the stack is empty", which is
--     Turn.sorcerySpeedWindow word for word -- the phase, the active player and the
--     empty stack, asked of the same player the ownership conjunct names.
--     Priority is implicit, the engine offering actions only to its holder.
--
-- That window is a conjunct HERE and not in Cast.timingOk, which is where a
-- window normally lives: timingOk is a disjunction, so it can only widen one and
-- never narrow one. It has to narrow, because CR 702.170c's route plots whatever
-- the exiling clause admits and Kellan Joins Up's is "a nonland card with mana
-- value 3 or less", which reaches an INSTANT -- and CR 117.1a hands an instant
-- every priority its controller has. Every card the pool PRINTS plot on is a
-- creature (Djinn of Fool's Fall, Aloe Alchemist), for which CR 117.1a would have
-- covered the clause anyway. data/scenarios/special-action's "CR 702.170d a
-- plotted instant is castable only in its owner's main phase with the stack
-- empty" is what proves the narrowing, one board per conjunct.
--
-- permitsCastForetold below is the control: CR 702.143a fixes no window, so it
-- takes none.
permitsCastPlotted :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastPlotted pid oid gs = Maybe.fromMaybe False $ do
  obj <- Game.lookupObject oid gs
  turn <- Object.plotted obj
  pure (Object.owner obj == pid && TurnRegisters.turnNumber (GameState.turn gs) > turn && Turn.sorcerySpeedWindow pid gs)

-- CR 702.143a: may this player cast this FORETOLD card? permitsCastPlotted's
-- stamp, owner and later-turn conjuncts one rule over, and the rule states each
-- of them:
--
--   * the card is foretold, which is the Object.foretold stamp
--     Parun.Engine.Foretell wrote;
--   * this player is its OWNER. Rule 702.143a says "THAT PLAYER may cast that
--     card", meaning the one who took the special action -- who is the owner,
--     because CR 400.1 makes a hand a per-player zone and the action exiles the
--     card from the actor's own hand. The two words are the same player here and
--     the owner is the one that survives CR 400.7's new incarnation. Rule
--     702.143d's route into the same stamp (Effect.MakeForetold) names the owner
--     only for looking and leaves "it may be cast" passive; the conjunct reads the
--     caster as that owner.
--   * the turn is a LATER one, "after the current turn has ended". A strict
--     comparison on TurnRegisters.turnNumber, plotted's clause exactly.
--
-- The rule fixes no window beyond that, unlike CR 702.170d's main phase: a
-- foretold card is cast whenever its own card type could be, so nothing here
-- narrows Cast.timingOk.
--
-- CR 601.3f does not reach this permission, which names ONE card rather than
-- rule 601.3f's qualities; Cast.faceDownGateOk is where that rule is asked. It would
-- pass here regardless: rule 702.143a grants the permission to the card's owner,
-- which is exactly what Parun.Engine.Exile.mayLookAt reads off the same stamp.
permitsCastForetold :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
permitsCastForetold pid oid gs = Maybe.fromMaybe False $ do
  obj <- Game.lookupObject oid gs
  turn <- Object.foretold obj
  pure (Object.owner obj == pid && TurnRegisters.turnNumber (GameState.turn gs) > turn)

-- | candidateCostsFor, told whether CR 601.3's permission comes from the EFFECT
-- rather than from the board.
--
-- One arm reads that rule, and so one arm needs telling: a card in a GRAVEYARD
-- is offered the printed cost and its alternatives only where some permission
-- lets this player cast it from there, since without one there is no cast to
-- price. CR 608.2g's offer is such a permission -- the effect naming the object
-- IS it, which is why Parun.Engine.Cast.castableWhenOffered asks no zone -- and
-- it is not written anywhere on the board for
-- Parun.Engine.PlayerEffect.mayCastFrom to find. Without this the offer priced
-- the card at nothing at all and no cast was made, which is what kept anything
-- from being cast out of a graveyard on that road (#2795).
--
-- A permission states no cost, so what it adds is exactly what a board-written
-- permission adds: the printed cost first, then each alternative (CR 118.9a),
-- untagged. The costs a graveyard keyword's own permission states (flashback's,
-- escape's) are not among them.
--
-- `projected` is the card's Projection.project on `gs` and `spell` its
-- asSpellProjected there, which a caller with other readers of the same
-- board shares with them (#10803).
--
-- CR 719.3: a prototype card's list is followed by the same list for a
-- prototyped cast, LAST, so `firstOffered` still reads the printed cost.
-- Prototyping is no alternative cost, so every alternative one may be applied
-- to it (Blitz Automaton's and Phyrexian Fleshgorger's rulings of 2022-10-14),
-- each asked on the prototyped board and priced off the inset frame's mana cost
-- (CR 719.3a). The scenarios
-- kentaro-the-smiling-cat-pays-3-for-a-prototyped-blitz-automaton and
-- as-foretold-casts-a-prototyped-blitz-automaton-for-0-at-3-time-counters prove
-- it of a standing grant.
--
-- So is a cost an effect grants "equal to its mana cost": the grant applies to
-- the card as the prototyped cast has it (CR 601.3e, 719.3a) and its cost is
-- re-read off that mana cost (CR 702.1b's Fire//Ice), CR 719.4 notwithstanding.
-- The scenarios
-- underworld-breach-escapes-a-prototyped-blitz-automaton-for-its-prototype-cost
-- and
-- dream-devourer-foretells-blitz-automaton-and-it-is-cast-prototyped-for-one-red
-- prove it.
candidateCostsGiven :: Bool -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> [CandidateCost.CandidateCost]
candidateCostsGiven permitted projected spell pid name oid gs =
  candidateCostsOn id permitted projected spell pid name oid gs
    <> do
      (prototype, board) <- prototypedBoards projected oid gs
      fmap (asPrototyped prototype) (candidateCostsOn (prototypedFace prototype) permitted (Projection.project oid board) (asSpellProjected pid oid board) pid name oid board)

-- | CR 601.3e / 719.3a: the inset frame a card may be cast prototyped with, and
-- the board that cast is judged on (PlayerEffect.prototypedReading); empty for a
-- card without prototype. `projected` is its Projection.project on `gs`.
prototypedBoards :: PC.ProjectedCharacteristics -> ObjectId.ObjectId -> GameState.GameState -> [(Prototype.Prototype, GameState.GameState)]
prototypedBoards projected oid gs = zip (Keyword.prototypes (Map.keysSet (PC.keywords projected))) (PlayerEffect.prototypedReading projected oid gs)

-- | CR 719.3b: the face with its inset frame's mana cost.
prototypedFace :: Prototype.Prototype -> Face.Face card -> Face.Face card
prototypedFace prototype face = face {Face.manaCost = Just (Prototype.cost prototype)}

-- | CR 719.3: the candidate cast prototyped, tagged Prototype (CR 702.160a)
-- where no other keyword ability offered its cost.
asPrototyped :: Prototype.Prototype -> CandidateCost.CandidateCost -> CandidateCost.CandidateCost
asPrototyped prototype candidate =
  candidate
    { CandidateCost.keyword = Just (Maybe.fromMaybe (Keyword.Type.Prototype prototype) (CandidateCost.keyword candidate)),
      CandidateCost.prototyped = Just prototype
    }

-- candidateCostsGiven for one way of casting the card, normal or prototyped:
-- `framed` gives its face that way's mana cost, and `gs` is that way's board.
candidateCostsOn :: (Face.Face Card.Type.Card -> Face.Face Card.Type.Card) -> Bool -> PC.ProjectedCharacteristics -> PC.ProjectedCharacteristics -> PlayerId.PlayerId -> CardName.CardName -> ObjectId.ObjectId -> GameState.GameState -> [CandidateCost.CandidateCost]
candidateCostsOn framed permitted projected spell pid name oid gs =
  let -- CR 613.1: the keywords the card HAS where it lies (CR 113.6f), read
      -- once for every keyword-offered cost below rather than once per keyword
      -- -- each read projects the card, and that gathers the whole board (#435).
      -- Its casting permissions are read off the same projection (#9709).
      keywords = Map.keysSet (PC.keywords projected)
      -- CR 113.6d / 601.2a: what the SPELL has once it is on the stack, which
      -- is where an ability offering an alternative cost functions -- so a
      -- grant to "spells you cast" (Hunting Velociraptor) reaches it. Read by
      -- the arms whose keyword's own rule says it functions on the stack;
      -- bestow and the graveyard's keep `keywords`, their rules
      -- naming the zone the card is cast from, and evoke and sneak are read off
      -- both. Parun.CastSpec's "CR
      -- 113.6d a Hunting Velociraptor's granted prowl buys a Ridgetop Raptor
      -- for {2}{R}" proves it.
      --
      -- With the ones only some announced X gives it (keywordXs), CR 601.2e
      -- judging the X named:
      -- docs/decisions/whether-an-alternative-cost-only-the-announced-x-gives-a-spell-is-offered.md.
      onStack = Set.unions (Map.keysSet (PC.keywords spell) : fmap (\x -> Map.keysSet (spellKeywords pid oid (withSpellX x oid gs))) (keywordXs pid oid gs))
      -- `keywords` as the spell will have them: a printed one takes the text
      -- changes that reach the spell (CR 612.1), so one ability is not read as
      -- two, its hand text beside its stack text; a granted one takes none (CR
      -- 612.3). The scenario
      -- cr-612-1-an-endurance-under-swirl-the-mists-is-evoked-for-a-blue-card-alone
      -- proves it.
      keywordsAsSpell = case fmap (\swap -> (ChangeWord.from swap, ChangeWord.to swap)) (PC.wordChanges spell) of
        [] -> keywords
        swaps ->
          let printed = Map.keysSet (PC.keywords (Projection.copiableCharacteristics oid gs))
              changes = Rewrite.composeWordChanges swaps
           in Set.map (\keyword -> if Set.member keyword printed then WordSwap.rewriteKeyword changes keyword else keyword) keywords
      openHeld = Expiry.openPermissions pid oid gs
      -- CR 609.4a: the graveyard keywords each open "your graveyard", the
      -- caster's own or one Shaman's Trance makes count as theirs; another
      -- permission's cast of somebody else's card is not offered their cost.
      -- data/scenarios/cast-permission/shamans-trance-casts-an-opponent-s-flashback-card-for-its-flashback-cost.json
      -- and
      -- data/scenarios/cast-permission/the-great-work-casts-an-opponent-s-flashback-card-but-not-for-its-flashback-cost.json
      -- prove both.
      --
      -- Not in a cast an effect offers (`permitted`), made under that offer
      -- alone (CR 608.2g): each of these keywords is a permission of its own, its
      -- cost paid only by a cast made under it. The scenarios
      -- gale-does-not-offer-deep-analysis-for-its-flashback-cost and
      -- conduit-of-worlds-does-not-offer-kroxa-for-its-escape-cost prove it.
      yours = not permitted && PlayerEffect.inGraveyardAsYours pid oid gs
      -- CR 601.3: does some permission where the card lies let it be cast as
      -- `face` for whatever it could be cast for, naming no cost of its own? A
      -- card outside a graveyard and exile is always so, its zone's permission
      -- stating none.
      --
      -- In a graveyard: an effect's (Yawgmoth's Will), CR 702.187c's costless
      -- mayhem, one in Object.playPermissions stating no cost (Jace, Telepath
      -- Unbound's -3), CastingPermission.PlayFromGraveyard (Kethis, the Hidden
      -- Hand's granted ability) and a bare graveyard CastFrom (Skaab Ruinator).
      -- The mayhem is a regression fence: its one printing is a land, which is
      -- played rather than cast (MTGJSON 2026-08-23, text "Mayhem (You may
      -- play": Oscorp Industries alone).
      --
      -- CR 118.8 / 614.1d: a permission stating an additional cost or entry
      -- counters is one too (Demonic Embrace, Hundred-Battle Veteran), and
      -- Parun.Engine.Cast.castWays adds what it states. One stating an
      -- alternative cost (Squee, Dubious Monarch) admits the printed cost alone,
      -- which that cost replaces (CR 118.9a, Parun.Engine.Cast.underAlternative).
      opensAnyCost face = case Game.zoneOf oid gs of
        Just Zone.Graveyard ->
          permitted
            || PlayerEffect.couldCastFrom (castChoice pid oid gs) pid Zone.Graveyard oid gs
            || PlayerEffect.mayPlayByMayhem pid oid gs
            || heldStatesNoCost
            || PlayerEffect.mayPlayFromOwnGraveyard Map.empty PermissionVerb.Cast pid oid gs
            || Foldable.any (\permission -> addsToItsCast permission && namesNoFamily permission) (permissionsOf pid projected oid face gs)
        Just Zone.Exile
          | permitsCastPlotted pid oid gs -> ownPermissionOpens Zone.Exile pid oid face gs || opensExile
          | permitsCastForetold pid oid gs -> opensExile
          | otherwise -> Foldable.null openHeld || heldStatesNoCost
        _ -> True
      opensExile = PlayerEffect.mayCastFrom (castChoice pid oid gs) pid Zone.Exile oid gs
      heldStatesNoCost = case openHeld of
        [] -> False
        permission : _ -> Maybe.isNothing (ExilePlayPermission.alternativeCost permission)
      namesNoFamily permission = case permission of
        CastingPermission.CastFrom own -> ZonePermission.from own == Zone.Graveyard && Maybe.isNothing (ZonePermission.using own)
        _ -> False
      -- CR 702.81a, 702.127a and 702.133a: retrace, aftermath and jump-start let
      -- the card be cast from a graveyard for any cost it could be cast for,
      -- `candidates`, an effect's or a keyword's alternative included (CR 118.9,
      -- 118.9d; Radical Idea's ruling of 2018-10-05), retrace and jump-start
      -- adding one discard however many such abilities the card has. Tagged with
      -- the keyword (CandidateCost.permittedBy), and named as what offered the
      -- cost where nothing else did. The scenarios
      -- fires-of-invention-jump-starts-radical-idea-for-a-discard-alone,
      -- fires-of-invention-casts-an-aftermath-half-free,
      -- six-lets-mulldrifter-be-evoked-from-the-graveyard-by-discarding-a-land and
      -- a-jump-started-teleportal-is-overloaded-and-exiled prove it, and
      -- harness-the-storm-does-not-offer-flame-jab-for-its-retrace-cost and
      -- gale-offers-ribbons-for-its-mana-cost-without-asking-about-aftermath
      -- that a cast an effect offers is under none of them (`yours`' reason).
      usingGraveyardKeyword candidates =
        let discarding quality = [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) quality CardSelection.ByChoice Nothing Set.empty)]
            permitting keyword components candidate =
              let cost = CandidateCost.cost candidate
               in candidate
                    { CandidateCost.keyword = Just (Maybe.fromMaybe keyword (CandidateCost.keyword candidate)),
                      CandidateCost.cost = cost {Cost.components = Cost.components cost <> components},
                      CandidateCost.permittedBy = Just keyword
                    }
            offered applies keyword components = if applies then fmap (permitting keyword components) candidates else []
         in if not permitted && Game.zoneOf oid gs == Just Zone.Graveyard
              then
                offered (yours && Keyword.hasRetrace keywords) Keyword.Type.Retrace (discarding (Filter.Type.HasCardType CardType.Land))
                  <> offered (Keyword.hasAftermath keywords) Keyword.Type.Aftermath []
                  <> offered (yours && Keyword.hasJumpStart keywords) Keyword.Type.JumpStart (discarding (Filter.Type.And []))
              else []
      -- The card-backed body the two printing-carrying arms above share. CR 601.2
      -- is why they share it rather than the copy getting a price of its own: a
      -- cast copy goes through that rule's steps like any other spell, so every
      -- alternative cost, every additional cost and every zone clause below reads
      -- the same for both.
      costsOfPrinting obj printingId = case Game.cardOfPrinting printingId gs of
        -- Unreachable: a PrintingId is minted only by Game.intern, which inserts.
        Nothing -> []
        Just card ->
          let -- CR 707.2: the costs are copiable values, so a card carrying a
              -- copy stamp, a stored copy row (`obj` is Game.lookupLayerOne's) or
              -- a conjured duplicate's values is priced off those
              -- (Game.castingFaceOf).
              -- As the spell states them on the stack (Projection.faceAsCast).
              face = framed (Projection.faceAsCast spell (Game.castingFaceNamed obj card name))
              printed = Cost.MkCost {Cost.mana = Face.manaCost face, Cost.components = CastingCosts.additionalCosts (Face.castingCosts face)}
              -- CR 118.9d: an alternative replaces only the MANA cost; every
              -- additional cost still applies. CR 702.34a's last sentence sends
              -- flashback through the same rules, so its cost is wrapped the same.
              withAdditional alternative =
                alternative {Cost.components = Cost.components alternative <> CastingCosts.additionalCosts (Face.castingCosts face)}
              -- CR 611.3a: an alternative cost whose "as long as" clause does
              -- not hold is not offered at all.
              --
              -- CR 109.5's "you" is the CASTER, who a card in a hand or a graveyard
              -- has no controller to supply (CR 108.4). The two coincided while
              -- Cast.zoneCandidates handed out only the caster's own pile; a
              -- permission naming somebody else's hand separates them (see #2169), and
              -- the CR 601.3 permission and the CR 118.9 grant below read the caster
              -- for the same reason.
              available alternative = case AlternativeCost.condition alternative of
                Nothing -> True
                Just cond ->
                  Condition.holds
                    (Projection.fullView gs)
                    (Projection.sourceContext gs (Just pid) oid)
                    gs
                    oid
                    cond
              -- CR 113.6d: a printed alternative cost is an ability that
              -- functions on the stack, so `Projection.faceAsCast` has dropped it where a
              -- layer-6 wipe reaches the spell. A GRANTED one (Mine Security's
              -- perpetual "You may pay {0} rather than pay this spell's mana
              -- cost") is read off `spell` too, CR 113.6d's standing; the
              -- projection has already applied any wipe to it. The scenario
              -- cr-118-9-the-kavu-mine-security-conjured-is-cast-for-0 proves it.
              --
              -- A printed one is tagged with its index (CR 601.2b), so the cast
              -- records which printed cost was paid; a granted one is not. Either
              -- carries its spend rule (CR 601.2h).
              alternatives =
                fmap (\(index, alternative) -> ((untagged (withAdditional (AlternativeCost.cost alternative))) {CandidateCost.printedAlternative = index, CandidateCost.spendOnly = Maybe.maybeToList (AlternativeCost.spendOnly alternative)})) (filter (\(_, alternative) -> available alternative) (zip (fmap Just [0 ..]) (CastingCosts.alternativeCosts (Face.castingCosts face)) <> fmap ((,) Nothing) (PC.grantedAlternativeCosts spell)))
              -- CR 702.103a: bestow, offered from EVERY zone the printed cost is
              -- -- "a static ability that functions in any zone from which you
              -- could play the card it's on" -- so it joins `ordinary` below
              -- rather than one arm of the case, and after the printed cost, so
              -- `firstOffered` still reads that.
              --
              -- CR 118.9d wraps it in `withAdditional`, flashback's reason: an
              -- alternative replaces only the mana cost.
              --
              -- The keywords are read off the PROJECTION for the graveyard arm's CR
              -- 613.1 reason -- an ability granted where the card lies states rule
              -- 702.103a's cost as much as a printed one -- which is the read the
              -- hand arm below does not take for its own printed alternatives.
              bestowed =
                fmap
                  (\cost -> CandidateCost.plain (Just (Keyword.Type.Bestow cost)) (withAdditional cost))
                  (Keyword.bestowCosts keywords)
              -- CR 702.140a: mutate, offered from EVERY zone for bestow's reason
              -- -- rule 702.140a's static ability "functions while the spell with
              -- mutate is on the stack", which CR 113.6e reaches from wherever the
              -- cast begins -- so it joins the zone's own list rather than
              -- replacing it, and LAST, so `firstOffered` still reads the printed
              -- cost.
              --
              -- CR 118.9d wraps it in `withAdditional` for flashback's reason, and
              -- rule 702.140a says the same in its own words: "casting a spell
              -- using its mutate ability follows the rules for paying alternative
              -- costs".
              --
              -- The keywords are `onStack`'s, rule 702.140a's static ability
              -- functioning on the stack.
              mutated =
                fmap
                  (\cost -> CandidateCost.plain (Just (Keyword.Type.Mutate cost)) (withAdditional cost))
                  (Keyword.mutateCosts onStack)
              -- CR 702.74a, 702.109a, 702.113a, 702.148a and 702.152a: evoke,
              -- dash, blitz, cleave and awaken, offered from EVERY zone for
              -- bestow's reason -- "a static ability that functions in any zone
              -- from which the card with evoke can be cast" -- wrapped in
              -- `withAdditional` for flashback's, and tagged with the keyword
              -- itself. All but evoke and sneak are read off `onStack`, each
              -- of their rules saying it functions while the spell is on the
              -- stack.
              --
              -- Evoke is read off BOTH: rule 702.74a's ability functions in
              -- the zone the card is cast from, which the scenario
              -- cr-702-74a-an-evoke-aquatic-subtlety-perpetually-grants-in-a-hand-is-offered
              -- proves, and Ashling, the Limitless grants it to spells, which
              -- the scenario
              -- ashling-the-limitless-evokes-air-elemental-and-copies-it
              -- proves. One Set, so a printed evoke is one candidate.
              --
              -- So is sneak: rule 702.190a's ability functions on
              -- the stack, and Ninja Teen grants it to "creature cards in your
              -- graveyard", a grant that ends as the card leaves that zone and
              -- that the card's ruling of 2026-01-27 says is castable by. One Set, so a
              -- printed sneak both reads find is one candidate. The scenario
              -- ninja-teen-drains-pumps-and-sneaks-creatures-out-of-the-graveyard
              -- proves it.
              isEvoke keyword = case keyword of
                Keyword.Type.Evoke _ -> True
                _ -> False
              isSneak keyword = Keyword.sneakWindowed (Just keyword)
              evoked =
                fmap
                  (\(keyword, cost) -> CandidateCost.plain (Just keyword) (withAdditional cost))
                  (Keyword.plainAlternativeCosts (Set.filter isEvoke (keywordsAsSpell <> onStack)) <> Keyword.plainAlternativeCosts (Set.filter isSneak keywordsAsSpell <> Set.filter (not . isEvoke) onStack))
              -- CR 702.119a and CR 702.119b: emerge, evoked's offer with rule
              -- 702.119a's two clauses attached -- the sacrifice in the candidate's
              -- components, the generic reduction in `CandidateCost.reductions`.
              -- Offered from every zone for bestow's reason, rule 702.119a's
              -- abilities functioning "while the spell with emerge is on the
              -- stack", which CR 113.6e reaches from wherever the cast begins; read
              -- off `onStack` for that reason and wrapped in
              -- `withAdditional` for flashback's, rule 702.119a sending the cast
              -- through CR 601.2f-h in its own words.
              --
              -- THE POOL IS RULE 702.119b's [quality] WHERE THE PAYLOAD CARRIES
              -- ONE and rule 702.119a's creatures where it does not. Rule
              -- 702.119b is the only difference between the two spellings: its
              -- victim is a [quality] PERMANENT rather than a creature, and its
              -- reduction is word for word rule 702.119a's "an amount of generic
              -- mana equal to the sacrificed permanent's mana value", so the same
              -- offer serves both. Proved by Parun.CastSpec's "CR 702.119b the
              -- emerge cost sacrifices a permanent of the stated quality, not a
              -- creature".
              --
              -- ONE CANDIDATE PER SACRIFICEABLE VICTIM, each naming that one
              -- permanent outright (Filter.IsObject): CR 702.119c chooses the
              -- permanent "as you choose to pay a spell's emerge cost (see rule
              -- 601.2b)" and sacrifices THAT permanent at CR 601.2h, so picking
              -- the candidate is rule 702.119c's choice and the component it
              -- carries admits nothing else. CR 601.2f's amount rides the same
              -- pick, which is why it has to be made here: the reduction is the
              -- chosen permanent's mana value and the total locks before CR 601.2h.
              --
              -- What the identity buys over the mana value the amount needs: a
              -- victim eaten between the two steps -- spent to a mana ability at
              -- CR 601.2g -- leaves CR 601.2h with nothing to sacrifice and the
              -- cast reverses (CR 734.1), where a candidate naming a mana value
              -- would let a second permanent of that value pay instead
              -- (Parun.CastSpec's "CR 702.119c an Ashnod's Altar that eats the
              -- chosen creature reverses the cast").
              --
              -- Two permanents of one mana value are therefore two candidates
              -- rather than one, and Prompt.ChooseCost tells them apart -- they
              -- differ in the object their sacrifice component names.
              --
              -- The pool is Replacement.sacrificeCandidates, so CR 701.21a's
              -- restrictions are asked once, here, rather than left to surprise
              -- CR 601.2h. Rule 701.21a is also why the criterion states no
              -- control clause -- "a player can't sacrifice ... something that's a
              -- permanent they don't control", which that pool is already the
              -- caster's, so a HeldBy Controller atom would only repeat it.
              emerged =
                let victims criterion =
                      Maybe.mapMaybe
                        (\vid -> fmap ((,) vid) (Filter.manaValue (Projection.viewOfObject vid gs)))
                        (Replacement.sacrificeCandidates (Just pid) Map.empty pid (Just oid) criterion gs)
                    offer emerge (vid, n) =
                      CandidateCost.MkCandidateCost
                        (Just (Keyword.Type.Emerge emerge))
                        (withAdditional (Emerge.cost emerge) {Cost.components = Cost.components (Emerge.cost emerge) <> [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.Type.IsObject vid) Set.empty)]})
                        [AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic (Integer.toNaturalSaturating n)]) 0 Nothing]
                        False
                        Nothing
                        Nothing
                        Nothing
                        Nothing
                        []
                        []
                        Nothing
                        []
                        Nothing
                        Nothing
                        []
                 in Foldable.concatMap
                      (\emerge -> fmap (offer emerge) (victims (Maybe.fromMaybe (Filter.Type.HasCardType CardType.Creature) (Emerge.quality emerge))))
                      (Keyword.emergeCosts onStack)
              -- CR 702.117a and CR 702.137a: surge and spectacle, evoked's offer
              -- with a GATE -- read off `onStack`, wrapped by
              -- `withAdditional` and tagged with the keyword for that list's
              -- reasons, and offered from every zone because rule 702.117a's
              -- ability functions "while the spell with surge is on the stack"
              -- and rule 702.137a's "on the stack", which CR 113.6e reaches from
              -- wherever the cast begins.
              --
              -- A clause that does not hold is no offer at all rather than an
              -- offer withheld, which is the shape `available` gives a printed
              -- alternative cost's condition and the mayhem arm below gives rule
              -- 702.187b's. Both clauses are read HERE, live at CR 601.2b, rather
              -- than off anything captured earlier.
              --
              -- The player each clause asks about is the CASTER, rule 702.117a's
              -- and rule 702.137a's "you".
              surged =
                if Game.yourTeamCastASpellThisTurn pid gs
                  then fmap (\cost -> CandidateCost.plain (Just (Keyword.Type.Surge cost)) (withAdditional cost)) (Keyword.surgeCosts onStack)
                  else []
              spectacled =
                if Game.opponentLostLifeThisTurn pid gs
                  then fmap (\cost -> CandidateCost.plain (Just (Keyword.Type.Spectacle cost)) (withAdditional cost)) (Keyword.spectacleCosts onStack)
                  else []
              -- CR 702.76a and CR 702.173a: prowl and freerunning, surged's shape
              -- with a clause of their own -- a player dealt combat damage this
              -- turn by something that was then yours. Offered from every zone
              -- for that pair's reason: both rules' static abilities function on
              -- the stack, which CR 113.6e reaches from wherever the cast begins.
              --
              -- Rule 702.76a's clause names THIS SPELL's creature types, so the
              -- gate is passed the subtypes `spell` projects on the stack rather
              -- than the printed face's -- CR 613.1, and a CR 612.2 text change
              -- or a CR 205.1b type-changing effect on the spell moves what
              -- prowl asks about. Filtered to creature types because rule 702.76a says
              -- creature types; a Kindred card's other subtypes are not offered
              -- to the comparison.
              prowled =
                if Game.prowlDamageThisTurn pid (Set.filter Subtype.isCreatureType (PC.subtypes spell)) gs
                  then fmap (\cost -> CandidateCost.plain (Just (Keyword.Type.Prowl cost)) (withAdditional cost)) (Keyword.prowlCosts onStack)
                  else []
              freerun =
                if Game.freerunningDamageThisTurn pid gs
                  then fmap (\cost -> CandidateCost.plain (Just (Keyword.Type.Freerunning cost)) (withAdditional cost)) (Keyword.freerunningCosts onStack)
                  else []
              -- CR 702.185a: warp, evoked's offer with ONE ZONE. Rule 702.185a's
              -- first static ability says "you may cast this card FROM YOUR
              -- HAND", where evoke's, dash's and blitz's name none, so this is
              -- joined at the hand arm below rather than into `ordinary`, and at
              -- the graveyard arm only under a permission naming it. That
              -- is what keeps a warped card in exile priced at its printed cost:
              -- rule 702.185a's second ability grants that cast a PERMISSION and
              -- states no cost of its own.
              --
              -- Read off `onStack`, rule 702.185a's abilities functioning on the
              -- stack, wrapped by `withAdditional` for evoked's reason, and
              -- tagged with the keyword itself, which is
              -- what Keyword.resolutionDelayedAbility reads back off
              -- Object.castUsing to arm rule 702.185a's exile.
              --
              -- Read off `keywords` too, sneak's two reads: a grant to cards in
              -- a hand (Tannuk, Steadfast Second) ends as the card leaves it,
              -- and CR 400.7g carries it onto the spell
              -- (docs/decisions/whether-a-warp-granted-to-a-card-in-a-hand-carries-onto-the-spell.md).
              -- The scenario
              -- tannuk-steadfast-second-warps-a-red-creature-card-that-is-exiled-at-the-next-end-step
              -- proves it.
              warped =
                fmap
                  (\cost -> CandidateCost.plain (Just (Keyword.Type.Warp cost)) (withAdditional cost))
                  (Keyword.warpCosts (keywords <> onStack))
              -- CR 712.8d: the face this card may be cast TRANSFORMED or CONVERTED
              -- as, which is what Parun.Engine.Card.convertedFaceGiven answers and
              -- what Parun.Engine.Cast.castableFacesFor offers. Asked through that
              -- function, of the same front-face keywords, rather than against
              -- Card.backFace so the pricing below cannot come to disagree with the
              -- offer about which half either rule reaches.
              front = frontFaceKeywords oid card gs
              isConvertedFace = fmap Face.name (Card.convertedFaceGiven front card) == Just (Face.name face)
              -- CR 702.162a: more than meets the eye, read from EVERY zone for
              -- bestow's reason -- "a static ability that functions in any zone from
              -- which the spell may be cast".
              --
              -- Offered only for the BACK face, which is what rule 702.162a buys:
              -- "you may cast this card CONVERTED by paying [cost]", and CR 712.8a
              -- says a card cast converted is put on the stack with its back face
              -- up. Parun.Engine.Card.castableFaces is what puts that face on the
              -- table (CR 712.8d); this prices it.
              --
              -- The keywords are the FRONT face's, which is CR 712.8d's own scope:
              -- the ability is "an ability of a double-faced card's front face". So
              -- they are `front`, the projection with the object stamped as that
              -- face, rather than the projection of the half being proposed, which
              -- carries the BACK face's keywords.
              converted =
                if isConvertedFace
                  then
                    fmap
                      (\cost -> CandidateCost.plain (Just (Keyword.Type.MoreThanMeetsTheEye cost)) (withAdditional cost))
                      (Keyword.moreThanMeetsTheEyeCosts front)
                  else []
              -- CR 702.146a: disturb, `converted`'s offer with rule 702.146a's ZONE
              -- attached -- "you may cast this card transformed FROM YOUR GRAVEYARD
              -- by paying [cost] rather than its mana cost". Read off `front` and
              -- scoped to the back face for that list's CR 712.8d reasons, and
              -- wrapped in `withAdditional` for flashback's.
              --
              -- The graveyard half is asked at `orConverted` below rather than here,
              -- beside the zone it names; the CR 601.3 permission that matches it is
              -- Parun.Engine.Cast.permitsDisturb's.
              disturbed =
                fmap
                  (\cost -> CandidateCost.plain (Just (Keyword.Type.Disturb cost)) (withAdditional cost))
                  (Keyword.disturbCosts front)
              -- The converted face's candidates REPLACE the zone's own list rather
              -- than joining it: the back face is a candidate at all only because
              -- rule 702.162a's or rule 702.146a's ability put it there, so that
              -- ability's cost is the only route to casting it. CR 712.8 makes
              -- the FRONT face the default and CR 712.8a names the transformed cast
              -- as the way to a back face; no rule offers a nonmodal back face for
              -- its own printed cost. Reached only for that face, so each zone arm
              -- below is otherwise exactly as it was.
              --
              -- CR 118.9a: rule 702.162a's cost is an alternative one, so it is
              -- offered only where a permission names no cost of its own
              -- (opensAnyCost), or with retrace's discard added (CR 118.9d,
              -- usingGraveyardKeyword). The scenarios
              -- underworld-breach-does-not-cast-ratchet-converted,
              -- green-goblin-does-not-cast-ratchet-or-starscream-converted,
              -- a-plotted-ratchet-is-not-cast-converted,
              -- a-foretold-ratchet-is-not-cast-converted,
              -- an-airbent-ratchet-is-not-cast-converted,
              -- golos-free-cast-of-an-exiled-ratchet-is-not-converted and
              -- retrace-casts-ratchet-converted-by-discarding-a-land prove it.
              --
              -- Rule 702.146a's cost is offered in the caster's GRAVEYARD (`yours`)
              -- and nowhere else: the scenario
              -- havengul-lich-casts-an-opponent-s-baithook-angler-but-not-disturbed
              -- proves whose. The zone is the clause rule 702.162a does not state; a
              -- disturb card's back face proposed from a hand is therefore offered
              -- nothing and is
              -- not castable, where its front face is priced by the `_` arm below
              -- like any other card in a hand.
              --
              -- Dropping the printed cost is unobservable in this pool either way:
              -- no nonmodal back face prints a mana cost, so the candidate this drops
              -- would have been CR 118.6's unpayable one. Written because the
              -- alternative is a cast the rules do not permit; a printing whose back
              -- face had a mana cost would be the card that told the two apart.
              orConverted zoneCandidates =
                if isConvertedFace
                  then
                    usingGraveyardKeyword converted
                      <> (if opensAnyCost face then converted else [])
                      <> (if Game.zoneOf oid gs == Just Zone.Graveyard && yours then disturbed else [])
                  else zoneCandidates
              -- CR 118.9a / 601.2b: the keyword alternatives ride BESIDE the printed
              -- cost, wherever the permission that lets the card be cast admits
              -- paying its printed cost or an alternative -- the hand, the `_` arm,
              -- and a graveyard some permission opens. Not where the permission
              -- itself fixes the cost: a plotted card (CR 702.170d), a foretold one
              -- (CR 702.143a), a permission's own free cast (Extract Power),
              -- flashback's or escape's own cost, or rule 702.162a's converted
              -- cast. Parun.CastSpec's "CR
              -- 702.170d a Mulldrifter Aven Interrupter plotted is offered no evoke
              -- cost" proves it.
              --
              -- CR 118.9's other half, "applied to it from another effect", rides
              -- there too, LAST so that `firstOffered` still reads the printed
              -- cost: a STANDING grant (Omniscience) or a one-shot one (World War
              -- Hulk) no per-card list can hold. Untagged, `untagged`'s reason.
              -- CR 107.3b's "the only legal choice for X is 0" is
              -- fixedXUnlessPaid's, which permissionCost applies.
              --
              -- A grant stating a payment (Dream Halls' discard) lays it beside
              -- the face's additional costs, CR 118.9d; its filter reads the
              -- spell, discardCandidates' Source. One lending flash (CR 601.3c,
              -- Primal Prayers) opens the window to this candidate alone.
              freeCast =
                do
                  offer@(price, _, _, asThoughFlash) <- PlayerEffect.ratherThanManaCost (castChoice pid oid gs) pid oid gs
                  let free = permissionCost price face
                  pure ((untagged (free {Cost.components = grantedComponents (Just offer) <> Cost.components free})) {CandidateCost.granted = Just offer, CandidateCost.instantSpeed = asThoughFlash})
              ordinary = untagged printed : alternatives <> bestowed <> mutated <> evoked <> emerged <> surged <> spectacled <> prowled <> freerun <> freeCast
           in -- CR 118.8 / 601.2b: every candidate below owes this face's choice
              -- costs, whichever of them the caster announces, so the expansion
              -- wraps the whole list rather than any one arm of it. The zone is
              -- Game.zoneOf's, so a CR 707.13 copy outside the game (CR 400.11)
              -- takes the `_` arm. A regression fence: none of Garth One-Eye's
              -- six cards prints a cost the graveyard arm offers.
              fmap (withSpendRules face) . Foldable.concatMap (withOptionalAdditions pid oid gs) . Foldable.concatMap (withOffering onStack pid oid gs) . Foldable.concatMap (withFlashPermission projected onStack pid oid face gs) . Foldable.concatMap (choiceVariants face) . orConverted $ case Game.zoneOf oid gs of
                -- Three shapes, differing in what they do to the printed cost, plus
                -- an effect's permission. Flashback (CR 702.34a) REPLACES the mana
                -- cost, so it is wrapped by `withAdditional`, and escape (CR
                -- 702.138a), mayhem (CR 702.187b) and beam me up (CR 702.196a)
                -- are that same shape in their own rules' words; aftermath (CR
                -- 702.127a), jump-start (CR 702.133a) and retrace (CR 702.81a)
                -- replace nothing (usingGraveyardKeyword); and CR 601.3 /
                -- Yawgmoth's Will is an EFFECT stating no cost, offering the
                -- hand's list BESIDE the rest rather than instead of them. Rule
                -- 702.34a's "if the resulting spell is an instant or sorcery
                -- spell" gates the permission and the cost that sentence states
                -- alike (Keyword.permissionsFor, `stated`), as rule
                -- 702.196a's does its own, so another
                -- permission's cast is not offered that cost; rule 702.138a and rule
                -- 702.81a state no such clause to gate, and rule 702.187b's own
                -- clause is asked here rather than there, at the mayhem offer below.
                Just Zone.Graveyard ->
                  let -- `keywords` is what the card HAS in the graveyard, not
                      -- what it prints: an ability granted there (CR 113.6f)
                      -- states rule 702.34a's cost as much as a printed one. Read
                      -- off the OBJECT, so the caller's CR 709.3a half is measured.
                      --
                      -- The flashback keyword AS IT WAS READ: rule 702.34a's ability
                      -- and its cost are one sentence, so the cost is what
                      -- distinguishes one instance from another.
                      flashback cost = CandidateCost.plain (Just (Keyword.Type.Flashback cost)) (withAdditional cost)
                      -- CR 702.138a's cost, read as flashback's is and wrapped by
                      -- `withAdditional` for the same reason -- rule 702.138a replaces
                      -- the mana cost and CR 601.2f-h still adds the card's additional
                      -- costs on top. Its "exile N other cards from your graveyard"
                      -- rides in the Cost's own components, which is why no arm here
                      -- spells it; the "other" needs no exclusion, exileCandidates'
                      -- CR 601.2a note below.
                      escape cost = CandidateCost.plain (Just (Keyword.Type.Escape cost)) (withAdditional cost)
                      -- CR 702.196a: flashback's candidate with the payload's
                      -- components plus returning one creature you control to its
                      -- owner's hand, paid as Meloku the Clouded Mirror's return is.
                      -- `Not (CantPayKeywordCost BeamMeUp)` is CR 702.196b, and
                      -- this is its ONLY minter, crew's posture (Keyword.crew):
                      -- Meloku's printed return is no beam me up cost. The
                      -- instance's own unreturnable (Scotty, Miracle Worker) is
                      -- rule 702.196b scoped to this ability, already baked.
                      beamedUp beamMeUp =
                        let cost = BeamMeUp.cost beamMeUp
                            yourCreature =
                              Filter.Type.And
                                ( [ Filter.Type.HasCardType CardType.Creature,
                                    Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You),
                                    Filter.Type.Not (Filter.Type.CantPayKeywordCost KeywordCostPart.BeamMeUp)
                                  ]
                                    <> foldMap (pure . Filter.Type.Not) (BeamMeUp.unreturnable beamMeUp)
                                )
                         in CandidateCost.plain
                              (Just (Keyword.Type.BeamMeUp beamMeUp))
                              (withAdditional cost {Cost.components = Cost.components cost <> [CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents (CostAmount.Fixed 1) yourCreature)]})
                      -- CR 702.187b's cost, read as flashback's is and wrapped by
                      -- `withAdditional` for the same reason, rule 702.187b sending
                      -- the cast through CR 601.2f-h in its own words. Offered only
                      -- while its own "as long as you discarded this card this turn"
                      -- holds -- the shape `available` gives a printed alternative
                      -- cost's condition above: a clause that does not hold is not an
                      -- offer withheld, it is no offer at all. The discarder asked
                      -- about is the CASTER, rule 702.187b's "you". A madness card
                      -- declined into the graveyard was discarded too (CR 702.35c).
                      -- The scenarios
                      -- shamans-trance-does-not-cast-a-card-its-owner-discarded-for-its-mayhem-cost
                      -- and a-declined-madness-swarm-is-cast-for-its-mayhem-cost
                      -- prove them.
                      mayhem cost = CandidateCost.plain (Just (Keyword.Type.Mayhem (Just cost))) (withAdditional cost)
                      -- CR 702.180a's FIRST and SECOND static abilities, `emerged`
                      -- above one characteristic over: the tap rides in the
                      -- candidate's components and the generic reduction in
                      -- CandidateCost.reductions. Read off the projection and
                      -- wrapped in `withAdditional` for flashback's reason, rule
                      -- 702.180a's last sentence sending the cast through CR
                      -- 601.2f-h in its own words.
                      --
                      -- ONE CANDIDATE PER TAPPABLE CREATURE, `emerged`'s offer
                      -- above one keyword over and for its reasons: CR 702.180b
                      -- chooses the creature "as you choose to pay a spell's
                      -- harmonize cost (see rule 601.2b)" and taps THAT creature
                      -- as the cost is paid, so the criterion names it outright
                      -- (Filter.IsObject) and CR 601.2f's amount -- its power --
                      -- rides the same pick. A creature tapped for mana at CR
                      -- 601.2g therefore reverses the cast (CR 734.1) rather than
                      -- letting a second creature of that power pay
                      -- (Parun.CastSpec's "CR 702.180b tapping the chosen creature
                      -- for mana reverses the cast").
                      --
                      -- The identity does not replace the description: the
                      -- criterion keeps `untappedYours`, so the payment re-asks
                      -- rule 702.180a's "untapped creature you control" of the
                      -- named creature at CR 601.2h.
                      --
                      -- PLUS the zero-creature candidate, first, which is rule
                      -- 702.180a's "UP TO one untapped creature you control": the
                      -- cost unreduced, tapping nothing. `emerged` has no analogue,
                      -- rule 702.119a's sacrifice not being optional.
                      --
                      -- A creature with power 0 or less still gets a candidate of
                      -- its own, reducing by nothing: rule 702.180a's reduction is
                      -- "an amount of generic mana", and CR 107.1b uses
                      -- zero where a calculation yields a negative number, so the
                      -- amount saturates there while the criterion still pins that
                      -- creature. Unobservable in this
                      -- pool -- such a candidate costs what the zero-creature one
                      -- costs and differs only in the tap -- and a card that cared
                      -- whether a creature was tapped would be what told them
                      -- apart.
                      --
                      -- The pool is `tapCandidates`, the same one the payment draws
                      -- on, so the creatures offered are exactly the creatures
                      -- payable; its perspective is the payer, which is what lets
                      -- rule 702.180a's "you control" be an atom here.
                      harmonized =
                        let untappedYours = [Filter.Type.HasCardType CardType.Creature, Filter.Type.Not Filter.Type.IsTapped, Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
                            criterion vid = Filter.Type.And (untappedYours <> [Filter.Type.IsObject vid])
                            tappable =
                              Maybe.mapMaybe
                                (\vid -> fmap ((,) vid) (Filter.power (Projection.viewOfObject vid gs)))
                                (tapCandidates Map.empty pid oid (Filter.Type.And untappedYours) gs)
                            tappingOne cost (vid, n) =
                              CandidateCost.MkCandidateCost
                                (Just (Keyword.Type.Harmonize cost))
                                (withAdditional cost {Cost.components = Cost.components cost <> [CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed 1) (criterion vid) Nothing TapState.Tapped)]})
                                [AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic (Integer.toNaturalSaturating n)]) 0 Nothing]
                                False
                                Nothing
                                Nothing
                                Nothing
                                Nothing
                                []
                                []
                                Nothing
                                []
                                Nothing
                                Nothing
                                []
                            tappingNone cost = CandidateCost.plain (Just (Keyword.Type.Harmonize cost)) (withAdditional cost)
                         in Foldable.concatMap
                              (\cost -> tappingNone cost : fmap (tappingOne cost) tappable)
                              (Keyword.harmonizeCosts keywords)
                      stated keyword = not . Foldable.null . Keyword.permissionsFor (TypeLine.types (Face.typeLine face)) . keyword
                      -- CR 601.3: a permission naming the cost it admits --
                      -- Tenacious Underdog's "cast this card from your graveyard
                      -- using its blitz ability" -- opens only the candidates a
                      -- keyword of that family offers, never the printed cost.
                      -- Parun.CastSpec's "Blitz from a graveyard" group proves
                      -- both halves.
                      usingFamilies = do
                        CastingPermission.CastFrom own <- permissionsOf pid projected oid face gs
                        Monad.guard (ZonePermission.from own == Zone.Graveyard)
                        Maybe.maybeToList (ZonePermission.using own)
                      usingPermitted candidate = Foldable.any (\family -> (CandidateCost.keyword candidate >>= Keyword.familyOf) == Just family) usingFamilies
                      -- CR 118.9b: the price the first open held permission states.
                      heldCost = case openHeld of
                        permission : _ | Just alternative <- ExilePlayPermission.alternativeCost permission -> [untagged (permissionCost alternative face)]
                        _ -> []
                      ifYours candidates = if yours then candidates else []
                   in ifYours (fmap flashback (filter (stated Keyword.Type.Flashback) (Keyword.flashbackCosts keywords)))
                        <> ifYours (fmap beamedUp (filter (stated Keyword.Type.BeamMeUp) (Keyword.beamMeUpCosts keywords)))
                        <> ifYours (fmap escape (Keyword.escapeCosts keywords))
                        <> (if yours && Game.discardedThisTurn (Just pid) oid gs then fmap mayhem (Keyword.mayhemCosts keywords) else [])
                        <> ifYours harmonized
                        <> usingGraveyardKeyword ordinary
                        -- UNTAGGED: opensAnyCost's permission states no cost, so neither
                        -- rule 702.34a's clause nor rule 702.133a's is satisfied by
                        -- paying it.
                        <> (if opensAnyCost face then ordinary else filter usingPermitted ordinary)
                        -- CR 118.9b: one stating an alternative cost (Sins of
                        -- the Past's "without paying its mana cost") offers that
                        -- cost instead, the exile arm's reason below; the first
                        -- open one, as there.
                        <> heldCost
                        -- CR 601.3: rule 702.185a's cost names the hand, so only a
                        -- permission naming warp (Timeline Culler's "using its warp
                        -- ability") offers it here, and only out of "your
                        -- graveyard": the scenario
                        -- tinybones-the-pickpocket-offers-an-opponent-s-timeline-culler-no-warp-cost
                        -- proves it.
                        <> ifYours (filter usingPermitted warped)
                -- CR 702.170d: a PLOTTED card is cast "without paying its mana
                -- cost", CR 118.9's alternative cost, and only while rule
                -- 702.170d permits the cast: one made under another permission
                -- (Khan, Vengeful Heart's own, the turn it was plotted) pays what
                -- that one prices. The scenario
                -- khan-vengeful-heart-plotted-by-aven-interrupter-is-cast-the-same-turn-for-its-mana-cost-and-the
                -- proves it. CR 716.3d's permission states no cost and falls
                -- through to the `_` arm; Effect.GrantPlayFromExile's states one
                -- only when it carries an alternative cost, which is the arm two
                -- below.
                --
                -- CR 601.3: where the card's own permission or a player's
                -- grant opens it too, its owner casts under either, so the
                -- printed cost and its alternatives follow the free one. The
                -- scenarios
                -- khan-vengeful-heart-plotted-by-aven-interrupter-is-cast-on-a-later-turn-for-its-mana-cost
                -- and its for-free twin prove the first,
                -- yawgmoths-testament-lets-a-plotted-card-be-cast-on-a-later-turn-for-its-mana-cost
                -- the second.
                --
                -- Unprinted: a CR 716.3d permission on a plotted card. Rule
                -- 716.3d writes it only as an Adventure exiles itself resolving,
                -- and CR 616.1 leaves Lilah, Undefeated Slickshot's card plotted
                -- or on an adventure, never both.
                Just Zone.Exile
                  | permitsCastPlotted pid oid gs ->
                      untagged (withoutPayingManaCost face) : (if opensAnyCost face then ordinary else [])
                -- CR 702.143a: a FORETOLD card is cast for its foretell cost, CR
                -- 118.9's alternative cost, wrapped by withAdditional as flashback's
                -- is. INSTEAD of the printed cost, the plotted arm's reason, and
                -- only while CR 702.143a permits the cast, for its reason too. A
                -- regression fence: every route into the stamp exiles the card
                -- face down, which Cast.faceDownGateOk closes to the card's own
                -- permission.
                --
                -- "ANY foretell cost it has" is plural, and CR 702.143d is why: an
                -- effect may give a foretold card a cost of its own (Ethereal
                -- Valkyrie), which grantedForetellCost settles from the reduction
                -- that effect stated, beside whatever the card's own foretell
                -- keyword prints, each of which is its own cost (Synthetic
                -- Twice-Foretold Omen). All are offered, the granted one first. A
                -- card foretold with NEITHER is offered nothing and is not
                -- castable, which is that clause read at zero.
                --
                -- Each is tagged with its foretell keyword, so Cast.castWays opens
                -- CR 702.143a's own permission to a foretell cost alone (CR
                -- 118.9a; Singing Towers of Darillium's ruling of 2023-10-13).
                --
                -- CR 601.3: where a player's grant opens it too, the printed cost
                -- and its alternatives are cast under that grant alone. The
                -- scenarios
                -- singing-towers-of-darillium-grants-foretell-and-its-chaos-casts-one-foretold-card-free
                -- and
                -- singing-towers-of-darillium-chaos-leaves-a-foretold-card-no-evoke-cost-from-exile
                -- prove it.
                --
                -- The granted cost is settled against THIS face, which is the whole
                -- reason the object carries the reduction rather than a cost: CR
                -- 712.8b lets a modal double-faced card be cast as either face, and
                -- the two faces print different mana costs (Birgi, God of
                -- Storytelling // Harnfel, Horn of Bounty). `face` is the face this
                -- call was asked about.
                Just Zone.Exile
                  | permitsCastForetold pid oid gs ->
                      ( do
                          (payload, cost) <-
                            Maybe.maybeToList (grantedForetellCost face obj) <> do
                              stated <- Keyword.foretellCosts (Face.keywordSet face)
                              Just settled <- [Keyword.keywordCostFor (Face.manaCost face) stated]
                              pure (stated, settled)
                          pure (CandidateCost.plain (Just (Keyword.Type.Foretell payload)) (withAdditional cost))
                      )
                        <> (if opensAnyCost face then ordinary else [])
                -- CR 118.9b: a CR 601.3 permission that states an alternative
                -- cost -- "without paying its mana cost" (Extract Power), rule
                -- 701.65a's {2}, or a waterbend (Hama, the Bloodbender) --
                -- REPLACES the printed cost for the plotted arm's reason: that
                -- permission is the only thing making this cast legal, so the
                -- cost it states is the only route to it. CR 118.5
                -- still makes the caster announce and pay it.
                --
                -- Scoped to the permission's OWN holder, whom
                -- Parun.Types.ExilePlayPermission baked in, and to its window
                -- (Expiry.permissionOpen): a player casting the same card under
                -- some other permission is priced by the `_` arm below. The
                -- first open one, the one a cast is made under once
                -- Parun.Engine.Cast.underHeld has narrowed the card to it; the
                -- gate asks each permission on a board of its own.
                Just Zone.Exile
                  | permission : _ <- openHeld,
                    Just alternative <- ExilePlayPermission.alternativeCost permission ->
                      [untagged (permissionCost alternative face)]
                -- CR 702.185a: warp names "your hand", `warped`'s note. The
                -- scenario sen-triplets-offers-no-warp-cast-out-of-an-opponent-s-hand
                -- proves whose.
                Just Zone.Hand | Game.pileHolderOf oid gs == Just pid -> ordinary <> warped
                _ -> ordinary
   in case Game.lookupLayerOne oid gs of
        Nothing -> []
        -- CR 702.37c / 702.168b: a face-down cast pays {3} "from any zone from
        -- which you could normally cast it", an alternative cost, so not where
        -- the permission prices the cast itself (CR 118.9a): airbend's {2}, a
        -- free cast, a plotted or a foretold card's, escape's. Six's retrace adds its
        -- discard to the {3} (CR 118.9d). The scenarios
        -- an-airbent-bubble-smuggler-is-cast-for-two-and-not-face-down-for-three,
        -- a-plotted-bubble-smuggler-is-not-cast-face-down-for-three,
        -- a-foretold-bubble-smuggler-is-not-cast-face-down-for-three,
        -- underworld-breach-does-not-cast-a-bubble-smuggler-face-down and
        -- retrace-casts-a-bubble-smuggler-face-down-by-discarding-a-land prove it.
        Just obj
          | Facing.FaceDown state <- Object.facing obj ->
              usingGraveyardKeyword [untagged faceDownCost]
                <> (if opensAnyCost (Card.faceDownFace (FaceDownState.listed state)) then [untagged faceDownCost] else [])
        Just obj -> case Object.source obj of
          Source.OfCard printingId -> costsOfPrinting obj printingId
          -- CR 701.42a puts a melded permanent onto the battlefield rather than onto
          -- the stack, so it is never announced and there is no cost to offer for it.
          Source.OfMeld _ -> []
          -- CR 731.2 merges an object into a permanent on the battlefield, so a merged
          -- permanent is never announced either.
          Source.OfMerge _ -> []
          Source.OfToken _ -> []
          Source.OfAbility _ -> []
          Source.OfTrigger _ -> []
          Source.OfEmblem _ -> []
          -- CR 707.10: "a copy of a spell isn't cast", so it is never announced and
          -- there is no cost to offer for it.
          Source.OfSpellCopy _ -> []
          -- A copy of a card is CAST -- CR 723.3c's "the prepared permanent's
          -- controller may cast the copy", CR 707.12's "cast a copy of an object" --
          -- so CR 601.2 announces it like any other spell and it is priced exactly as
          -- the card-backed arm above prices a card, off whichever printing its source
          -- names.
          Source.OfCardCopy printingId -> costsOfPrinting obj printingId
          Source.OfInherentTrigger _ -> []

-- CR 601.2f: the mana or alternative cost, plus additional costs and increases,
-- minus reductions. `cost` arrives with X already substituted (CR 601.2b precedes
-- 601.2f), and the mana part alone is adjusted: an added component is
-- `plusComponents`'.
--
-- CR 601.2f's LOCK-IN is the CALLER's, not this function's: each caller totals
-- once per announcement and hands the VALUE to `pay`, which never re-reads the
-- state. Parun.CostSpec's Altar's Reap group proves it -- the creature paying the
-- additional cost is the cost reducer, so a re-read after CR 601.2h's sacrifice
-- costs a mana more.
total :: PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword
total pid oid cost gs = totalWith (spellAdjustments (asSpellProjected pid oid gs) cost Map.empty pid oid gs) cost

-- CR 601.2f's increases and reductions for a SPELL being cast: the ones CARDS
-- generate (Parun.Engine.PlayerEffect, plus the spell's own text and its
-- permission's increase through selfReductions below) plus CR 903.8's
-- commander tax. The tax joins the
-- INCREASES rather than the printed mana cost, rule 903.8 wording it "an
-- additional {2} for each previous time", so a reduction still applies
-- afterwards; a tax the spell's own sentence has paid in life joins the
-- components, which no reduction reaches.
--
-- `aiming` is CR 601.2c's announcement, slot by slot, which the spell's own
-- sentence may read (selfReductions), and so may another object's per-target
-- change (PlayerEffect.perTargetCount); empty for a caller standing before CR
-- 601.2c, where neither applies.
--
-- `cost` is the cost being totalled, its hybrid symbols as printed and its X
-- bound on the spell once announced:
-- the records it will bind (announcedRecords) are what the spell's own sentence
-- may also read (selfReductions), and its generic mana past the cast-for
-- keyword's own cost is what a change to that cost leaves alone
-- (PlayerEffect.keywordCostChange). The scenarios
-- catalyst-stone-takes-nothing-off-a-kicker and henzie-s-discount-reaches-*
-- prove the latter.
--
-- `spell` is asSpellProjected's answer on `gs`, which a caller reading the spell
-- several times on one board projects once (#9713).
--
-- What changes the cost is judged with the spell on the stack (CR 601.2a,
-- Game.asSpell), so a gate one step ahead of the move answers as the total
-- does: the scenarios cr-601-2f-under-locket-of-yesterdays-*,
-- cr-601-2f-molderhulk-cast-from-the-graveyard-*, cr-601-2f-risen-executioner-*
-- and cr-112-2-defense-grid-* prove it. The commander tax and the permission's
-- own increase are read off `gs`, both turning on the zone the card leaves.
spellAdjustments :: PC.ProjectedCharacteristics -> Cost.Cost Keyword.Type.Keyword -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
spellAdjustments spell cost aiming pid oid gs =
  let onStack = Game.asSpell pid oid gs
      adjustments = PlayerEffect.spellCostAdjustments (Set.unions (Map.elems aiming)) pid oid onStack
      self = selfReductions spell (announcedRecords cost) aiming pid oid gs
      -- CR 107.3a: the X announced is the X of the keyword's cost.
      castUsing = Object.castUsing =<< Game.lookupObject oid gs
      announcedX = Maybe.fromMaybe 0 (Binding.amountOf Binding.variableX . Object.bindings =<< Game.lookupObject oid gs)
      genericIn = maybe 0 (CostAdjustments.Engine.genericIn . Mana.substituteX announcedX) . Cost.mana
      beside = Natural.minusSaturating (genericIn cost) (maybe 0 genericIn (Keyword.alternativeCostOf =<< castUsing))
      withSelf =
        adjustments
          { CostAdjustments.reductions =
              -- Floored at zero and never confined to coloured mana: Thrasta's
              -- and Ertai's Scorn's sentences state neither restriction, so CR
              -- 601.2f's own {0} and CR 118.7b-d's spill both stand.
              CostAdjustments.reductions adjustments
                <> do
                  (CostDirection.Less, amount, _) <- self
                  pure (AppliedReduction.MkAppliedReduction amount 0 Nothing),
            -- Dragon's Prey's "costs {2} more".
            CostAdjustments.increases =
              CostAdjustments.increases adjustments
                <> do
                  (CostDirection.More, amount, _) <- self
                  pure amount,
            -- Phyrexian Purge's "3 life more", already repeated per each.
            CostAdjustments.components =
              CostAdjustments.components adjustments
                <> do
                  (CostDirection.More, _, components) <- self
                  fmap ((,) CostScale.Once) components,
            CostAdjustments.keywordCost = PlayerEffect.keywordCostChange (PlayerEffect.applying pid) castUsing beside pid oid onStack
          }
   in case commanderTax spell pid oid gs of
        Nothing -> withSelf
        Just owed ->
          withSelf
            { CostAdjustments.increases = Foldable.toList (Cost.mana owed) <> CostAdjustments.increases withSelf,
              CostAdjustments.components = CostAdjustments.components withSelf <> fmap ((,) CostScale.Once) (Cost.components owed)
            }

-- | CR 903.8: the commander tax `pid` owes to cast `oid` from the command zone,
-- Nothing where there is none: {2} for each previous cast, or what the spell's
-- own sentence has them pay in its place (CostDirection.InsteadOfTax, Liesa,
-- Shroud of Dusk), a fixed life payment summed as one (CR 119.4).
--
-- `spell` is asSpellProjected's answer on `gs`, as spellAdjustments takes it.
--
-- Unprinted: two such sentences on one spell, of which the first is read.
commanderTax :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe (Cost.Cost Keyword.Type.Keyword)
commanderTax spell pid oid gs =
  let casts = Commander.taxedCasts pid oid gs
      restated = do
        (CostDirection.InsteadOfTax, amount, components) <- selfReductions spell Set.empty Map.empty pid oid gs
        pure Cost.MkCost {Cost.mana = Just amount, Cost.components = components}
      owed = case restated of
        [] -> Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic (2 * casts)]), Cost.components = []}
        each : _ -> repeated casts each
   in Monad.guard (casts > 0) *> Just owed

-- | CR 903.8's tax added to ONE candidate cost, for Parun.Engine.Cast.castSpell,
-- which must price it before CR 601.2a's move takes the card out of the command
-- zone. A candidate with no mana part (CR 118.6a) stays unpayable.
plusCommanderTax :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
plusCommanderTax spell pid oid gs cost = maybe cost (plus cost) (commanderTax spell pid oid gs)

-- CR 601.2c / 601.2f: the increase a CR 601.3 permission states, as a sentence
-- selfReductions reads -- Lightstall Inquisitor's "each spell cast this way
-- costs {1} more", or one the announced targets can waive, Mavinda, Students'
-- Advocate's "If that spell doesn't target a creature you control, it costs {8}
-- more to cast this way". Read off the pre-move card by selfSentences and
-- stamped on the spell by Parun.Engine.Cast (Object.castCostChanges), since CR
-- 400.7's spell on the stack has no permission.
permissionCostChanges :: ExilePlayPermission.ExilePlayPermission -> [CostReduction.CostReduction]
permissionCostChanges permission = do
  Monad.guard (ExilePlayPermission.increase permission > 0)
  [ CostReduction.MkCostReduction
      { CostReduction.amount = ManaCost.MkManaCost [ManaSymbol.Generic (ExilePlayPermission.increase permission)],
        CostReduction.components = [],
        CostReduction.perEach = Quantity.Type.Literal 1,
        CostReduction.condition = Nothing,
        CostReduction.whichTargets = ExilePlayPermission.increaseUnless permission,
        CostReduction.noneTargeted = True,
        CostReduction.direction = CostDirection.More
      }
    ]

-- CR 400.7h: the keywords the CR 601.3 permission an exiled `oid` carries gives
-- `pid`'s spell of it -- Durnan of the Yawning Portal's "that spell has
-- undaunted". Asked of the pre-move card, CR 400.7's spell on the stack having
-- no permission; Parun.Engine.Cast.castGrantsOf stamps them on the spell.
--
-- Unprinted: the keywords on a graveyard card, kept out of card data by
-- Parun.EffectLintSpec's "no play permission outside exile carries keywords,
-- or a land play's or per-type budget".
permissionKeywords :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Keyword.Type.Keyword]
permissionKeywords pid oid gs = foldMap ExilePlayPermission.keywords (castPermission [Zone.Exile] pid oid gs)

-- The open CR 601.3 permission `pid`'s cast of `oid` lying in one of `zones` is
-- priced under, the first of them; Nothing for a card anywhere else.
castPermission :: [Zone.Zone] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe ExilePlayPermission.ExilePlayPermission
castPermission zones pid oid gs = case Game.lookupObject oid gs of
  Just obj
    | Foldable.elem (Object.zone obj) zones,
      permission : _ <- Expiry.openPermissions pid oid gs ->
        Just permission
  _ -> Nothing

-- CR 601.2f / 113.6d: the reductions a spell's OWN text applies to its
-- own cost -- the sentence Thrasta, Tempest's Roar prints out, and the one CR
-- 702.41a's affinity and CR 702.125a's undaunted state as a keyword
-- (Keyword.selfCostReductionsOf) -- each Quantity evaluated and its amount
-- REPEATED that many times rather than multiplied, so a typed amount falls out
-- with no arithmetic. A NEGATIVE or UNDETERMINABLE Quantity contributes nothing.
-- Each comes back with its direction, a "costs more" sentence being the same
-- shape (Dragon's Prey), and its non-mana components repeated alike (Phyrexian
-- Purge's 3 life per target, summed into one payment).
--
-- CR 601.2c's announced `aiming` answers a sentence's whichTargets: ANY object
-- target matching, against its own view with the spell as the source and `pid`
-- as the perspective. Parun.CostSpec's "a cost that reads the spell's targets"
-- group proves it. Its slots frame the count too, so Fireball's "for each
-- target beyond the first" is a BoundCount of its own slot less one --
-- data/scenarios/divided-evenly proves it.
--
-- CR 601.2b announced the optional additional costs before this step and CR
-- 601.2h pays them after it, so a sentence asking whether one was chosen (Bite
-- Down on Crime's "if evidence was collected") reads `announced`, the records
-- the cost being totalled will bind (announcedRecords), as present: Cast's
-- `settledFor` stand-in, one step later. The scenario
-- bite-down-on-crime-costs-two-less-when-evidence-was-collected proves it.
--
-- The PRINTED reductions come straight off the object rather than through a
-- projection: it is the half Cast.asProposed already stamped (CR 709.3b), with
-- its copy stamp's costs laid over it (Game.castingFaceOf, CR 707.2), as the
-- spell words them (CR 612.1, Projection.faceAsCast). They are
-- abilities (CR 113.6d), so a layer-6 wipe in force on the spell takes them
-- (CR 613.1f) -- Parun.CostSpec's "CR 601.2f a Thrasta that perpetually lost all
-- abilities is not reduced" proves it. The GRANTED ones (CR 613.1f) are read
-- off the projection, which is where layer 6 records them -- Parun.CostSpec's
-- Richlau, Headmaster group proves it. The KEYWORDS are the projection's too,
-- printed and granted alike (CR 702.41a, CR 702.125a), so a spell given
-- affinity is reduced by it -- Parun.CostSpec's Mycosynth Golem group proves
-- it.
--
-- `spell` is asSpellProjected's answer on `gs`, as spellAdjustments takes it.
selfReductions :: PC.ProjectedCharacteristics -> Set.Set SlotName.SlotName -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [(CostDirection.CostDirection, ManaCost.ManaCost, [CostComponent.CostComponent Keyword.Type.Keyword])]
selfReductions spell announced aiming pid oid gs =
  let -- CR 601.2a: the counts and conditions are read with the spell on the
      -- stack; its sentences off `gs`, where the permission it is cast under is.
      onStack = Game.asSpell pid oid gs
      -- CR 109.5: the perspective is the would-be controller, `pid` -- not
      -- Projection.controllerOf, which answers Nothing for a card in a hand.
      -- The source is the spell itself, the reduction being printed on it.
      framed = Projection.framedBySlots onStack aiming (Projection.sourceContext onStack (Just pid) oid)
      -- Presence alone, all Quantity.WasBound asks, so the amount is a stand-in.
      -- CR 106.7 as the total is determined (Obsidian Charmaw).
      context = framed {Filter.boundAmounts = Map.union (Filter.boundAmounts framed) (Map.fromSet (const 0) announced), Filter.couldProduce = Production.couldProduce onStack}
      targets = Set.fromList (Maybe.mapMaybe Recipient.objectOf (Set.toList (Set.unions (Map.elems aiming))))
      -- CR 601.2f: a conditional reduction is asked here, as the total is
      -- determined, against the same perspective as its count.
      applies reduction =
        Foldable.all (Condition.holds (Projection.fullView onStack) context onStack oid) (CostReduction.condition reduction)
          && Foldable.all (\wanted -> CostReduction.noneTargeted reduction /= Foldable.any (\target -> Filter.matches context (Projection.viewOfObject target onStack) wanted) (Set.toList targets)) (CostReduction.whichTargets reduction)
      scaled reduction =
        let copies = Quantity.evaluate (Projection.fullView onStack) context onStack oid (CostReduction.perEach reduction)
            -- Saturating rather than partial: an Int cannot hold every Integer.
            -- A negative saturates to 0, the floor the header states.
            times n = Foldable.concat . replicate (max 0 (Integer.toIntSaturating n))
            -- CR 119.4: the repeated life one payment, as
            -- docs/decisions/each-age-counters-payment-of-a-cumulative-upkeep-is-its-own-event.md
            -- sums a fixed one.
            added n = Cost.components (lifeSummed Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = times n (CostReduction.components reduction)})
         in fmap (\n -> (CostReduction.direction reduction, ManaCost.MkManaCost (times n (ManaCost.unwrap (CostReduction.amount reduction))), added n)) copies
   in Maybe.mapMaybe scaled (filter applies (selfSentences spell pid oid gs))

-- The sentences selfReductions reads, printed, granted and keyword alike. The
-- granted and keyword ones are read off `spell`, asSpellProjected's answer on
-- `gs`, so the keywords are `spellKeywords`' reading.
selfSentences :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [CostReduction.CostReduction]
selfSentences spell pid oid gs =
  let own = case (Game.lookupLayerOne oid gs, Game.cardOf oid gs, Game.faceOf oid gs) of
        (Just obj, Just card, Just printedFace) ->
          let printed = CastingCosts.costReductions (Face.castingCosts (Projection.faceAsCast spell (Game.castingFaceOf obj card printedFace)))
           in printed <> PC.grantedCostReductions spell <> Keyword.selfCostReductionsOf (PC.keywords spell)
        _ -> []
      -- The permission's own, off the card before the move or the spell after
      -- it, whatever face the spell has: a face-down one is cast under it too.
      permitted = foldMap Object.castCostChanges (Game.lookupObject oid gs) <> foldMap permissionCostChanges (castPermission [Zone.Exile, Zone.Graveyard] pid oid gs)
   in own <> permitted

-- CR 601.2a / 613.1f: the keywords of the spell `pid` is casting, printed and
-- granted alike, with how many instances of each -- the one reader for what the
-- spell has once it is on the stack: its cost reductions (affinity, undaunted),
-- its additional costs (kicker, casualty, buyback, entwine, escalate), its mana
-- substitutes (convoke, delve, improvise) and assist. Parun.CostSpec's Mycosynth
-- Golem and Chief Engineer groups and Parun.KeywordTriggerSpec's "CR 702.153a a
-- granted casualty copies Lightning Bolt" prove a grant reaching it.
--
-- What the CARD has where it lies, before the move -- the keywords that permit
-- the cast from that zone (Cast.projectedKeywords) -- is a different question,
-- asked of the proposal board. candidateCostsGiven asks both, each alternative
-- cost of the one its keyword's rule names.
spellKeywords :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Map.Map Keyword.Type.Keyword Natural.Type.Natural
spellKeywords pid oid gs = PC.keywords (asSpellProjected pid oid gs)

-- | CR 601.2b: `gs` with X announced as `x` on the spell or proposed card `oid`.
withSpellX :: Natural.Type.Natural -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
withSpellX x oid gs =
  let bound o = o {Object.bindings = Map.union (Binding.fromChoices Map.empty (Just x) Seq.empty) (Object.bindings o)}
   in gs {GameState.objects = Map.adjust bound oid (GameState.objects gs)}

-- | CR 202.3e / 601.2b: the values of X to ask the spell's keywords at, enough to
-- see every verdict of an effect granting one by mana value (Henzie "Toolbox"
-- Torre), as PlayerEffect.proposedViews samples a permission's; empty where no
-- X, or no such effect, can change them. CR 107.3c's defined X is asked at its
-- own values alone.
--
-- Unprinted: a grant comparing the spell's mana value with anything but a
-- literal, which these values do not sample to.
keywordXs :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Natural.Type.Natural]
keywordXs pid oid gs = manaValueXs (Projection.offBattlefieldAbilityFilters (Game.asSpell pid oid gs)) pid oid gs

-- | CR 202.3e / 601.2f / 106.6: keywordXs' question of the effects changing a
-- spell's cost by its mana value (The Scarlet Witch) and of the pooled mana
-- restricted by it (Ashling, Rimebound), which can make a greater X payable
-- where a lesser is not. `effects` is `pid`'s PlayerEffect.applying on `gs`.
--
-- Unprinted: a source whose mana, not yet added, is restricted by mana value
-- and refuses some spell with {X}. Parun.FilterPositionLintSpec's "CR 106.6 no
-- source restricts its mana by mana value but to admit {X} as well" keeps it
-- out of card data.
priceXs :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Natural.Type.Natural]
priceXs effects pid oid gs = manaValueXs (PlayerEffect.spellCostCriteria effects <> Mana.pooledCastCriteria gs) pid oid gs

-- Enough values of X to see every verdict `filters` give of the spell by its
-- mana value; empty where no X can change one.
manaValueXs :: [Filter.Type.Filter Keyword.Type.Keyword] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [Natural.Type.Natural]
manaValueXs filters pid oid gs =
  let variables = PlayerEffect.variablesIn oid gs
      criterion = Filter.Type.And filters
   in if variables <= 0 || Foldable.null (Filter.manaValueThresholds criterion)
        then []
        else case castChoice pid oid gs of
          VariableChoice.Defined xs -> Set.toAscList xs
          _ -> Maybe.mapMaybe Integer.toNatural (PlayerEffect.reachableXs criterion variables (Maybe.fromMaybe 0 (Filter.manaValue (Projection.viewOfObject oid gs))))

-- | CR 601.2e / 702.152b: does the spell with X announced as `x` have the
-- keyword ability offering `candidate`, the instance of it where one is named?
-- True for a candidate no keyword offers, and for one the spell has at no X
-- (keywordXs), its keyword being read where the card lies.
offeredAt :: Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Bool
offeredAt x pid oid gs candidate = case CandidateCost.keyword candidate of
  Nothing -> True
  Just keyword ->
    let hasAt n =
          let board = withSpellX n oid gs
           in Map.member keyword (spellKeywords pid oid board)
                && Foldable.all (\instanced -> Foldable.elem instanced (Projection.keywordInstances keyword oid (Game.asSpell pid oid board))) (CandidateCost.instanced candidate)
        xs = keywordXs pid oid gs
     in Foldable.null xs || hasAt x || not (Foldable.any hasAt xs)

-- The spell's projection off Game.asSpell's board.
asSpellProjected :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> PC.ProjectedCharacteristics
asSpellProjected pid oid gs = Projection.project oid (Game.asSpell pid oid gs)

-- Whether the spell's CR 601.2f adjustments read CR 601.2c's targets -- one of
-- its own cost sentences, by a match (Bury in Books), a count naming a slot
-- (Fireball) or a condition naming a target slot (Lullmage's Domination's
-- "whose controller has eight or more cards in their graveyard"), or another object's
-- per-target change
-- (PlayerEffect.spellCostReadsTargets) -- so a gate measuring the cost before
-- them has to search the aimings (Parun.Engine.Cast.payableCostAt).
--
-- The count is a REGRESSION FENCE: Fireball's only raises its cost, and its
-- slot may take no target, so the empty aiming is its cheapest and measuring
-- with nothing bound would answer alike.
--
-- `spell` is asSpellProjected's answer on `gs`, as spellAdjustments takes it.
readsTargets :: PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
readsTargets spell pid oid gs =
  let readsSlots sentence =
        Maybe.isJust (CostReduction.whichTargets sentence)
          || not (Set.null (QuantitySlot.slots (CostReduction.perEach sentence)))
          || conditionReadsTarget oid gs sentence
   in Foldable.any readsSlots (selfSentences spell pid oid gs)
        || PlayerEffect.spellCostReadsTargets pid oid gs

-- Whether a cost sentence's CR 601.2f condition names one of the spell's CR
-- 601.2c target slots: Lullmage's Domination's count of the players who control
-- its target. Another slot, Bite Down on Crime's optional-cost record, cannot
-- vary by aiming.
conditionReadsTarget :: ObjectId.ObjectId -> GameState.GameState -> CostReduction.CostReduction -> Bool
conditionReadsTarget oid gs = Foldable.any (namesTargetSlot oid gs) . CostReduction.condition

-- | Whether a condition on the spell or proposed card `oid` names one of its CR
-- 601.2c target slots, an Aura's enchant slot (CR 303.4a) among them.
namesTargetSlot :: ObjectId.ObjectId -> GameState.GameState -> Condition.Type.Condition -> Bool
namesTargetSlot oid gs condition =
  let targets = foldMap (Map.keysSet . Card.allTargetSlots) (faceCast oid gs)
   in not (Map.null (Map.restrictKeys (Slots.conditionSlots condition) targets))

-- The spell's own CR 601.2f cost sentences (selfSentences), as aimingSignature
-- takes them on the cast road.
spellSentences :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [CostReduction.CostReduction]
spellSentences pid oid gs = selfSentences (asSpellProjected pid oid gs) pid oid gs

-- CR 601.2f's adjustments for an ACTIVATION cost, which CR 602.2b routes
-- through rule 601.2b-i like a spell's. No commander tax: CR 903.8 taxes
-- CASTING a commander, and an activation is not a cast.
--
-- Reached by a MANA ability's cost too, through manaActivationAdjustments: CR
-- 605.3b gives one no stack window, so it gathers these for itself rather than
-- through Parun.Engine.Activate.
--
-- The AbilityFacts are the ability's own (Parun.Engine.Game.abilityFacts),
-- threaded from the caller that has the ability in hand; see
-- activationCostAdjustments for what they narrow.
--
-- The ObjectIds beside them are CR 601.2c's ANNOUNCED TARGETS, threaded the same
-- way and read by the same gather -- empty for every caller standing before CR
-- 601.2c, which is where a reducer naming a target (Dwarven Mauler) simply does
-- not apply.
activationAdjustments :: Set.Set ObjectId.ObjectId -> AbilityFacts.AbilityFacts -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
activationAdjustments = PlayerEffect.activationCostAdjustments

-- Every way CR 118.7e's choice could resolve the reductions that apply --
-- `announceReductions` below with the prompt replaced by the list of halves,
-- sharing `Production.hybridHalvesOf` so the two cannot offer different ones. The GATE's
-- shape: nobody has been asked yet, so the honest question is whether SOME
-- resolution pays (CR 601.2f). One entry where no reduction holds a hybrid
-- symbol, at most 2^(hybrid symbols) otherwise.
adjustmentResolutions :: CostAdjustments.CostAdjustments -> [CostAdjustments.CostAdjustments]
adjustmentResolutions adjustments =
  let resolveOne symbol = case Production.hybridHalvesOf symbol of
        Nothing -> [symbol]
        Just [] -> [symbol]
        Just halves -> halves
      resolveAll reduction =
        fmap
          (\xs -> reduction {AppliedReduction.amount = ManaCost.MkManaCost xs})
          (traverse resolveOne (ManaCost.unwrap (AppliedReduction.amount reduction)))
   in fmap
        (\reductions -> adjustments {CostAdjustments.reductions = reductions})
        (traverse resolveAll (CostAdjustments.reductions adjustments))

-- CR 601.2f's "if multiple cost reductions apply, the player may apply them in any
-- order", enumerated: each order the payer could pick paired with the total it
-- reaches, DEDUPLICATED by that total and CHEAPEST FIRST (CR 202.3's mana value is
-- the key, through Quantity.symbolValue).
--
-- The total is CR 601.2h's CONFINED one (`confineX`, given the confinement and
-- the X): two orders a floor brings to one total can still leave different
-- amounts on a confined X -- Trinisphere, Aang, Master of Elements and Head of
-- the Class on Consume Spirit leave {2}{B} or {3} -- and that difference is the
-- payer's to choose. With no confinement it is applyAdjustments' total.
--
-- Deduplicated because that total is all an order changes -- applyAdjustments
-- answers a cost and `confineX` splits it -- so two orders reaching one total are
-- one outcome, and offering both would be a prompt with nothing to ask.
--
-- ONE entry, with no permutation enumerated at all, wherever every reduction states
-- the SAME RESTRICTIONS -- the same floor and the same answer to CR 101.1's
-- coloured-mana confinement. With one floor F a step is `\g -> if g >= F then
-- max (g - a) F else g`, and two of those commute -- max (max (g - b) F - a) F =
-- max (g - a - b) F, symmetric in a and b -- so the fold is order-free, and a
-- uniform confinement leaves each reducing symbol taking one mana by the same
-- rule wherever it sits in the order.
--
-- MIXED confinements genuinely do not commute, which is why the prune reads both
-- fields: against {1}{W}, Edgewalker's confined {W} applied first takes the white
-- symbol and leaves {1}, whereupon an unconfined {W} finds no white and CR 118.7b
-- spills it onto the {1}, for {0} -- run the other way the unconfined one takes
-- the white symbol and Edgewalker's half strands with nothing to do and nothing
-- to spill onto, for {1}. CR 601.2f makes that difference the payer's to choose,
-- so pruning it away would be the engine choosing.
--
-- The search branches over DISTINCT remaining reductions, so two copies of one
-- reducer cost nothing, and the uniform-restriction prune ends every tail; what is
-- left to enumerate is the interleaving of reductions that genuinely differ.
--
-- An order reaches one total per way `confineX` spends the X (Emblazoned
-- Golem's colors), each an entry; none where no way does (`splitX`).
reductionOrders :: Maybe XConfinement.XConfinement -> Natural.Type.Natural -> CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> [(CostAdjustments.CostAdjustments, ManaCost.ManaCost)]
reductionOrders confinement x adjustments manaCost =
  let restrictionsOf r = (AppliedReduction.atLeast r, AppliedReduction.reducesOnly r)
      uniform rs = case fmap restrictionsOf rs of
        [] -> True
        restrictions : rest -> Foldable.all (== restrictions) rest
      orders rs =
        if uniform rs
          then [rs]
          else Foldable.concatMap (\r -> fmap (r :) (orders (List.delete r rs))) (ListUtils.nubOrd rs)
      withTotal order =
        let reordered = adjustments {CostAdjustments.reductions = order}
         in fmap ((,) reordered) (confineX confinement x reordered manaCost (CostAdjustments.Engine.applyAdjustments reordered manaCost))
      manaValue (_, ManaCost.MkManaCost symbols) = Foldable.sum (fmap Quantity.symbolValue symbols)
   in ListUtils.nubOrdOn snd (List.sortOn manaValue (Foldable.concatMap withTotal (orders (CostAdjustments.reductions adjustments))))

-- The same totalling over adjustments the CALLER already has, which is what CR
-- 118.7e's prompt needs: `announceReductions`' answers have to reach
-- applyAdjustments rather than being read out of the game state a second time.
totalWith :: CostAdjustments.CostAdjustments -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
totalWith adjustments cost = cost {Cost.mana = fmap (CostAdjustments.Engine.applyAdjustments adjustments) (Cost.mana cost)}

-- CR 601.2f's "plus all additional costs", the half that is not mana: the
-- components an effect ADDS to a cost, appended to the printed ones (Brutal
-- Suppression's "Sacrifice a land" onto a Rebel's activation cost, CR 602.2b).
--
-- SEPARATE from `totalWith` above, which is what keeps the components from being
-- added twice: the gate measures a cost before CR 601.2b's completion while
-- `totalWith` runs on the announced cost afterwards, and both need the
-- components, so this is applied at the earlier moment. APPENDED, so a printed
-- component is paid before an added one absent a payer's reordering (CR 601.2h);
-- LOYALTY components are merged instead by `combineLoyalty` here, CR 606.5
-- making them one cost, and this is the single funnel the gate and `pay` share.
--
-- The SCALE is cashed here, the only place CR 601.2f's addition meets the cost
-- it is added to. Drought counts CR 107.4a's coloured mana symbol through
-- ManaSymbolText.symbolColors, so CR 107.4e's and CR 107.4f's count too, on THIS
-- cost before any reduction -- CR 601.2f's order, argued rather than tested.
--
-- Applied AFTER `substituteX`, so an ADDED component may not carry CR 601.2b's
-- X: a CostAmount.Announced arriving this way would never be substituted and
-- `canPayComponent` would refuse the whole cost. A bound on the open half rather
-- than an elision.
plusComponents :: CostAdjustments.CostAdjustments -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
plusComponents adjustments cost =
  let symbols = foldMap ManaCost.unwrap (Cost.mana cost)
      repeats scale = case scale of
        CostScale.Once -> 1
        CostScale.PerColoredSymbol color -> ManaSymbolText.symbolsOfColor color symbols
      expand (scale, component) = replicate (repeats scale) component
      added = Foldable.concatMap expand (CostAdjustments.components adjustments)
   in cost {Cost.components = combineLoyalty (Cost.components cost <> added)}

-- CR 601.2f's totalling of the MANA part alone, curried over one mana cost --
-- what `announce` and `canPaySomeCompletion` need of candidates that never
-- become a Cost of their own. MANY answers, because CR 118.7e leaves a choice
-- inside the reduction and CR 601.2f leaves the ORDER of the reductions outside
-- it, and this runs before either has been made: every total some pair of choices
-- reaches, and a caller asks `any` of them. Takes the ADJUSTMENTS rather than
-- gathering them, so the two moments CR 601.2f reaches share one totalling.
totalManas :: CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> [ManaCost.ManaCost]
totalManas adjustments = fmap (fmap snd) (resolvedTotals Nothing 0 adjustments)

-- `totalManas` with each total paired with the adjustments that reached it: CR
-- 118.7e's halves resolved and CR 601.2f's order applied, which is what
-- `splitX` measures a total's reduction from -- each total CONFINED by the
-- confinement and X given (`reductionOrders`).
resolvedTotals :: Maybe XConfinement.XConfinement -> Natural.Type.Natural -> CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> [(CostAdjustments.CostAdjustments, ManaCost.ManaCost)]
resolvedTotals confinement x adjustments =
  let resolutions = adjustmentResolutions adjustments
   in \manaCost -> Foldable.concatMap (\resolved -> reductionOrders confinement x resolved manaCost) resolutions

-- CR 601.2h: Consume Spirit's "Spend only black mana on X", or by CR 602.2b
-- Crypt Rats', laid onto a cost
-- `totalled` from `untotalled` (X substituted, CR 601.2f not yet applied): as much
-- of its generic mana as X still accounts for becomes one ManaSymbol.ConfinedX
-- per mana -- black for Consume Spirit, black or red for Soul Burn's "black
-- and/or red".
-- Only a TOTALLED cost is changed, so nothing upstream -- the mana value, a
-- reduction, an added component -- reads the symbols.
--
-- One total per way to spend the X (`splitX`): Emblazoned Golem's X of 2 is
-- white and blue, white and black and the rest, so a gate asks `any` and the
-- payer picks one (`announceTotal`).
--
-- `adjustments` are the ones that reached `totalled`, hybrid halves resolved
-- (`resolvedTotals`): an unresolved {2/B} reduces nothing here.
--
-- A reduction comes off the X first, since Drain Life's ruling lets it reduce
-- the X part and every payment the other split allows this one allows too, so
-- the payer is never asked (CR 601.2f). An increase is
-- unconfined mana, per Atalya, Samite Master's ruling. data/scenarios/cost's
-- "Jet Medallion's reduction comes off Consume Spirit's X" proves the split, and
-- cr-602-2b-crypt-rats-taxed-by-suppression-field-spends-only-black-on-x-alone
-- the increase.
--
-- A spend-as-though clause does not reach the confinement: it asks what the
-- mana spent on X actually is, which CR 609.4b's clause leaves unchanged
-- (Mana.demandActual).
-- docs/decisions/whether-spend-as-though-reaches-a-spend-only-on-x-restriction.md;
-- data/scenarios/cost's "Chromatic Orrery does not let green mana pay Consume
-- Spirit's black-only X" proves it.
confineX :: Maybe XConfinement.XConfinement -> Natural.Type.Natural -> CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> ManaCost.ManaCost -> [ManaCost.ManaCost]
confineX confinement x adjustments untotalled totalled = case confinement of
  Nothing -> [totalled]
  Just each ->
    let -- Any number of X's mana (`endlessX`) is confined as X's is.
        endlessly symbol = case symbol of
          ManaSymbol.Endless ManaSymbol.Variable -> ManaSymbol.Endless . ManaSymbol.ConfinedX $ case each of
            XConfinement.EachAs one -> confinedTypes one
            XConfinement.OneOfEachColor -> Set.empty
          _ -> symbol
     in fmap (\(rest, onX) -> ManaCost.MkManaCost (fmap endlessly (ManaCost.unwrap rest) <> ManaCost.unwrap onX)) (splitX confinement x adjustments untotalled totalled)

-- The types of mana a confinement's symbol lets X's mana be.
confinedTypes :: ManaSymbol.ManaSymbol -> Set.Set ManaType.ManaType
confinedTypes = foldMap (\(demand, _, _) -> foldMap Mana.demandTypes demand) . Mana.waysOf

-- confineX's two halves, once per way to spend the X: the rest of the total, and
-- the part X still accounts for -- one ManaSymbol.ConfinedX per mana, naming the
-- types the confinement lets it actually be, or that much generic mana where
-- nothing confines X. What Mana.xShares splits the spent mana by.
--
-- XConfinement.OneOfEachColor spends the X as one mana per color, of distinct
-- colors: a way per set of that many of CR 105.1's five colors. Past five, the
-- one way takes every color and makes the rest ManaSymbol.ConfinedX of no type,
-- which no mana pays and convoke, improvise or delve still may
-- (docs/decisions/whether-convoke-pays-a-spend-only-on-x-restriction.md);
-- the scenario emblazoned-golem-with-granted-convoke-convokes-an-x-of-six
-- proves it.
splitX :: Maybe XConfinement.XConfinement -> Natural.Type.Natural -> CostAdjustments.CostAdjustments -> ManaCost.ManaCost -> ManaCost.ManaCost -> [(ManaCost.ManaCost, ManaCost.ManaCost)]
splitX confinement x adjustments untotalled totalled =
  let generic = CostAdjustments.Engine.genericIn
      -- Both without the floors: Trinisphere's "additional mana" is paid with
      -- any mana, so it is no part of X.
      unfloored = adjustments {CostAdjustments.floors = []}
      increased = CostAdjustments.Engine.applyAdjustments unfloored {CostAdjustments.reductions = [], CostAdjustments.keywordCost = (CostAdjustments.keywordCost unfloored) {KeywordCostChange.less = 0}} untotalled
      reduced = Natural.minusSaturating (generic increased) (generic (CostAdjustments.Engine.applyAdjustments unfloored untotalled))
      onX = min (generic totalled) (Natural.minusSaturating x reduced)
      ways = case confinement of
        Nothing -> [[ManaSymbol.Generic onX]]
        Just (XConfinement.EachAs symbol) -> [List.genericReplicate onX (ManaSymbol.ConfinedX (confinedTypes symbol))]
        Just XConfinement.OneOfEachColor ->
          let colors = fmap ManaType.Colored [minBound .. maxBound]
              -- Past one mana of each color, X is paid only without mana.
              beyond = Natural.minusSaturating onX (Natural.length colors)
           in fmap (\chosen -> fmap (ManaSymbol.ConfinedX . Set.singleton) chosen <> List.genericReplicate beyond (ManaSymbol.ConfinedX Set.empty)) (filter ((== onX - beyond) . List.genericLength) (List.subsequences colors))
   in fmap ((,) (withoutMana (ManaSymbol.Generic 0) onX totalled) . ManaCost.MkManaCost) ways

-- The `splitX` split a total chosen by `announceTotal` came from: the only one,
-- or the one `confineX` joined into it.
chosenSplit :: Maybe ManaCost.ManaCost -> [(ManaCost.ManaCost, ManaCost.ManaCost)] -> Maybe (ManaCost.ManaCost, ManaCost.ManaCost)
chosenSplit chosen splits = case splits of
  [only] -> Just only
  _ -> Foldable.find (\(rest, onX) -> chosen == Just (ManaCost.MkManaCost (ManaCost.unwrap rest <> ManaCost.unwrap onX))) splits

-- A `splitX` split narrowed to the part of the total that mana paid: `paid`,
-- what CR 702.51a's substitutes and life for a symbol left of it. A
-- substitute for one of the confined X's symbols takes that symbol. Where
-- nothing confines X its mana is generic beside the rest's, and which of the
-- two a substitute paid is unsaid, so every split comes back. No test observes
-- that last part: Soul Burn is the one spell reading its share.
paidSplits :: ManaCost.ManaCost -> (ManaCost.ManaCost, ManaCost.ManaCost) -> [(ManaCost.ManaCost, ManaCost.ManaCost)]
paidSplits paid (rest, onX) =
  let generic = CostAdjustments.Engine.genericIn
      (confined, others) = List.partition isConfinedX (ManaCost.unwrap paid)
      substituted = Natural.minusSaturating (generic rest + generic onX) (generic paid)
      unconfined n = (withoutMana (ManaSymbol.Generic 0) n paid, ManaCost.MkManaCost [ManaSymbol.Generic n])
   in if Foldable.any isConfinedX (ManaCost.unwrap onX)
        then [(ManaCost.MkManaCost others, ManaCost.MkManaCost confined)]
        else fmap unconfined [Natural.minusSaturating (generic onX) substituted .. min (generic onX) (generic paid)]

-- CR 601.2h: one generic mana of a confined X (`splitX`).
isConfinedX :: ManaSymbol.ManaSymbol -> Bool
isConfinedX symbol = case symbol of
  ManaSymbol.ConfinedX _ -> True
  _ -> False

-- CR 601.2h / 602.2b: record that each of these permanents was tapped to pay a
-- cost of `source`, once for each keyword the cost belongs to, each as it
-- stands once the payment is made (CR 608.2i).
recordTapsToPay :: ObjectId.ObjectId -> [Maybe KeywordFamily.KeywordFamily] -> Set.Set ObjectId.ObjectId -> Game.Type.Game ()
recordTapsToPay source keywords permanents = do
  gs <- State.get
  let gathered = Projection.gather gs
      paidTaps = do
        keyword <- keywords
        permanent <- Set.toAscList permanents
        pure (GameEvent.TappedToPay TappedToPay.MkTappedToPay {TappedToPay.permanent = permanent, TappedToPay.source = source, TappedToPay.keyword = keyword, TappedToPay.snapshot = Projection.objectSnapshotFrom gathered permanent gs})
  Monad.unless (Foldable.null paidTaps) (Event.simultaneously (Foldable.traverse_ (State.modify' . Event.recordEvent) paidTaps))

-- CR 107.3 / 601.2h: Object.manaSpentOnX for `oid`, once its payment has
-- settled -- the share of what it records as spent that paid the `onX` half of
-- a total split by `splitX`. Nothing to write for a cost with no X.
--
-- Read off `payment` and never the board, which the cost's other parts have
-- changed since. data/scenarios/soul-burn proves it for CR 609.4b's clauses
-- ("sacrificing Chromatic Orrery"), life for a symbol ("sacrificing K'rrik"),
-- substitutes ("improvised off its generic", "off its X") and the cast's own
-- permission ("Soul Burn cast through Kotose").
--
-- An assisting player's mana is on the record and not in `payment`, and paid
-- generic mana (CR 702.132a), so that much is put back. Where X is confined
-- `payAssist` has stored what of theirs paid it, and only the caster's own is
-- left to split: the scenario
-- soul-burn/bob-s-black-mana-paid-through-assist-is-black-spent-on-x proves it.
--
-- No rule assigns mana to symbols, so where the payment leaves several shares
-- the split is the payer's, asked here and stored once (Illusionary Mask's
-- ruling: "you must keep track of the amount and types of mana you spent on
-- {X}"). Asked only when `readsIt`, the object's text reading that mana
-- (Resolve.Slots.hasRead): otherwise no share is distinguishable from another,
-- and the first is stored. data/scenarios/soul-burn's "Soul Burn under an
-- opponent's Tainted Remedy" proves the answer is the payer's.
recordXShares :: Maybe ManaPayment.ManaPayment -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool -> Maybe (ManaCost.ManaCost, ManaCost.ManaCost) -> Game.Type.Game ()
recordXShares payment pid oid readsIt split = Foldable.for_ ((,) <$> payment <*> split) $ \(paid, halves) -> do
  recorded <- State.gets (maybe (Mana.Type.MkMana []) Object.manaSpent . Game.lookupObject oid)
  helped <- State.gets (Maybe.fromMaybe (Mana.Type.MkMana []) . (Object.manaSpentOnX Monad.<=< Game.lookupObject oid))
  let assisted = Natural.minusSaturating (Natural.length (Mana.Type.unwrap recorded)) (Natural.length (ManaPayment.units paid))
      (byMana, spent)
        | Foldable.any isConfinedX (ManaCost.unwrap (snd halves)) = (ManaPayment.cost paid, Mana.Type.MkMana (ManaPayment.units paid))
        | otherwise = (ManaCost.MkManaCost (ManaCost.unwrap (ManaPayment.cost paid) <> [ManaSymbol.Generic assisted]), recorded)
      withHelped (Mana.Type.MkMana own) = Mana.Type.MkMana (Mana.Type.unwrap helped <> own)
      shares = fmap withHelped (ListUtils.nubOrd (Foldable.concatMap (\(rest, onX) -> Mana.xShares (ManaPayment.clauses paid) (ManaPayment.spending paid) rest onX spent) (paidSplits byMana halves)))
  chosen <-
    if readsIt
      then Game.chooseAmong (\decider who -> Prompt.ChooseManaSpentOnX decider who oid) pid shares
      else pure (Maybe.listToMaybe shares)
  State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.manaSpentOnX = chosen}) oid (GameState.objects g)})

-- CR 702.51b / 702.66b / 702.126b: the ways a keyword on this object lets part of
-- an already TOTALLED mana cost be paid by spending something else -- tapping a
-- permanent, or exiling a card from a graveyard -- rather than with mana. One
-- entry per distinct set of symbols the substitutes could cover, each a residual
-- mana cost paired with the substitutes spent and how many of each; the FIRST
-- entry substitutes nothing, which is rule 702.51a's "you may" said of every
-- symbol at once.
--
-- A COSTCOMPONENT and not a cost reduction, which is CR 702.51b read twice: the
-- substitution is no part of CR 601.2f's total, so a convoked or delved spell's
-- mana value is unchanged, and the tap or the exile is a payment the payer makes
-- rather than arithmetic. Carrying it as a component is also what puts it on the
-- ClaimAxis beside every other claim on those objects (`claimOf`), so one
-- creature cannot both convoke and be tapped for mana and one card cannot be
-- delved away twice, and what makes `payComponent`'s existing arms ask WHICH
-- objects (`substituteComponent`).
--
-- ONE component per symbol KIND and per substitute, not one per object spent:
-- rule 702.51a's eligibility is a function of the symbol, so the green symbols'
-- taps and the generic ones' are two pools Hall's condition has to weigh against
-- each other (Parun.Engine.Claim.satisfiable) -- a creature that is green serves
-- either, and a creature that is not serves only the generic one.
--
-- The count offered is CAPPED by how many objects the substitute's criterion
-- admits. Not a correctness condition -- `jointlyPayable` is what refuses an
-- unsatisfiable set -- but an enumeration bound: a {8} cost beside two creatures
-- offers three entries rather than nine.
--
-- The keywords are `spell`'s, asSpellProjected's answer on `gs` (`spellKeywords`'
-- reading), so a granted convoke (Chief Engineer) substitutes as a printed one
-- does. `supposed` is the board each offer's objects are counted on.
--
-- The OFFERS come in two provenances and this function holds only the keywords'.
-- CR 701.67a's waterbend is the other, and it rides the COST (CostComponent.Waterbend)
-- rather than the object, which is what lets rule 701.67b scope it to one
-- component of the total: `statedOffers` caps it at the waterbend cost's own
-- generic amount where a keyword's offer is capped only by the symbol.
manaSubstitutions :: PC.ProjectedCharacteristics -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Supposition -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]
manaSubstitutions spell components slots pid oid supposed =
  let keywords = Map.keysSet (PC.keywords spell)
   in substitutionsOffering (\symbol -> fmap (\substitute -> (substitute, Nothing)) (Keyword.manaSubstitutesFor symbol keywords) <> statedOffers components symbol) components slots pid oid supposed

-- The COST's half of the offer alone (CR 701.67a's waterbend, CR 602.1e's
-- CostComponent.TapInsteadOfMana), which is what every payment but a
-- cast gets -- an activation, and CR 118.12's resolution-time payment of a ward
-- or an unless cost: CR 702.51a, CR 702.66a and CR 702.126a all function while
-- a SPELL is on the stack, so no keyword of the source's reaches those costs,
-- where a component of the cost being paid states its offer itself.
--
-- The answer for a cost stating neither is exactly one entry substituting
-- nothing -- `offers` is empty, so the product is the empty vector -- which is
-- the answer every such payment had before rule 701.67a arrived.
statedSubstitutions :: [CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]
statedSubstitutions components slots pid oid gs = substitutionsOffering (statedOffers components) components slots pid oid (asItStands gs)

-- CR 701.67a as an offer, and CR 701.67b as the CEILING on it: "for each generic
-- mana in that cost", where `that cost` is the waterbend cost and not the total
-- cost it is part of. Nothing where the cost states no waterbend.
--
-- SUMMED over the components, since two waterbend costs on one total cost would
-- each license their own generic. Arithmetic rather than proven behaviour: no
-- card in Scryfall `oracle:waterbend`, 2026-09-19, states two, and Waterbender
-- Ascension would refute it by stating a second.
--
-- CR 602.1e's offer beside it (CostComponent.TapInsteadOfMana), the opposite on
-- both counts: "each mana in this ability's activation cost" is every symbol
-- of the TOTAL cost, so it has no ceiling but the symbol's own count, and its
-- criterion is the card's. data/scenarios' "CR 602.1e Heirloom Epic taxed by
-- Suppression Field is paid by tapping six creatures" proves the missing
-- ceiling.
statedOffers :: [CostComponent.CostComponent Keyword.Type.Keyword] -> ManaSymbol.ManaSymbol -> [(Keyword.Substitute, Maybe Natural.Type.Natural)]
statedOffers components symbol =
  let allowance =
        Foldable.sum
          ( do
              CostComponent.Waterbend (CostAmount.Fixed n) <- components
              pure n
          )
          + Foldable.sum
            ( do
                CostComponent.WaterbendInstead amounts <- components
                CostAmount.Fixed n <- amounts
                pure n
            )
      waterbent = case symbol of
        ManaSymbol.Generic _ | allowance > 0 -> [(Keyword.TapUntapped waterbendCriterion, Just allowance)]
        ManaSymbol.ConfinedX _ | allowance > 0 -> [(Keyword.TapUntapped waterbendCriterion, Just allowance)]
        _ -> []
   in waterbent <> do
        CostComponent.TapInsteadOfMana criterion <- components
        pure (Keyword.TapUntapped criterion, Nothing)

-- Rule 701.67a's "an untapped artifact or creature you control", MINTED here for
-- Parun.Engine.Keyword.manaSubstitutesFor's reason: the rule's own words are what
-- say what is eligible, so CR 612.2 has no word of a card's to swap in it and
-- Parun.CardSpec's filter traversals never see it.
waterbendCriterion :: Filter.Type.Filter Keyword.Type.Keyword
waterbendCriterion =
  Filter.Type.And
    [ Filter.Type.Or [Filter.Type.HasCardType CardType.Artifact, Filter.Type.HasCardType CardType.Creature],
      Filter.Type.Not Filter.Type.IsTapped,
      Filter.Type.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)
    ]

-- The body both offers share: one entry per set of symbols the substitutes could
-- cover. Each offer carries its own CEILING beside the symbol's own count -- rule
-- 701.67b's, or Nothing where the rule stating the substitute bounds it by the
-- symbol alone.
substitutionsOffering :: (ManaSymbol.ManaSymbol -> [(Keyword.Substitute, Maybe Natural.Type.Natural)]) -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Supposition -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]
substitutionsOffering offersFor components slots pid oid supposed manaCost =
  let -- The cost's symbols as one entry per KIND, a Generic counting for its own
      -- amount (CR 107.4b) where every other symbol is one mana.
      sizeOf symbol = case symbol of
        ManaSymbol.Generic n -> (ManaSymbol.Generic 1, n)
        other -> (other, 1)
      kinds = Map.toAscList (Map.fromListWith (+) (fmap sizeOf (ManaCost.unwrap manaCost)))
      offered (symbol, n) =
        fmap (\(substitute, ceiling_) -> (symbol, n, substitute, Foldable.minimum (n : reachOf substitute : Maybe.maybeToList ceiling_))) (offersFor symbol)
      -- The objects there are to spend: of those the board holds, or of those
      -- the cost's own parts leave there (`selfFed`), such as the creature a
      -- Fling given delve sacrifices.
      reachOf substitute =
        let spent = substituteComponent substitute 1
            boards = supposed : fmap fst (selfFed slots pid oid (spent : components) supposed)
         in Foldable.maximum (0 : fmap (\board -> Natural.length (substituteCandidates slots pid oid substitute (snd (board spent)))) boards)
      -- No substitute comes in any number (ManaSymbol.Endless). A fence: no cost
      -- offering one for every symbol (Heirloom Epic) has an {X}.
      ending symbol = case symbol of
        ManaSymbol.Endless _ -> False
        _ -> True
      offers = Foldable.concatMap offered (filter (ending . fst) kinds)
      -- The cartesian product over how many of each offer is substituted for,
      -- ascending, which is what puts the substitute-nothing entry first.
      vectors = filter withinCost (traverse (\(symbol, n, substitute, cap) -> fmap (\k -> (symbol, n, substitute, k)) [0 .. cap]) offers)
      -- One symbol kind can carry TWO offers -- convoke and delve both substitute
      -- for generic mana -- and rule 702.51a's "for each generic mana" bounds the
      -- two together rather than apiece (Hogaak, Arisen Necropolis). A spell's
      -- waterbend cost beside one of those keywords is the other pair, bounded
      -- here the same way.
      withinCost vector =
        Foldable.all
          ( \(symbol, n, _, _) ->
              Foldable.sum
                (fmap (\(_, _, _, k) -> k) (filter (\(s, _, _, _) -> s == symbol) vector))
                <= n
          )
          vector
      entry vector =
        ( Foldable.foldl' (\acc (symbol, _, _, k) -> withoutMana symbol k acc) manaCost vector,
          fmap (\(_, _, substitute, k) -> (substitute, k)) (filter (\(_, _, _, k) -> k > 0) vector)
        )
   in fmap entry vectors

-- The objects a Keyword.Substitute may be paid with, per its arm: CR 702.51a's
-- and CR 702.126a's out of the battlefield, CR 702.66a's out of the payer's own
-- graveyard. Read for its SIZE by `substitutionsOffering` above, which is how
-- many of a symbol kind the offer can reach.
substituteCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Keyword.Substitute -> GameState.GameState -> [ObjectId.ObjectId]
substituteCandidates slots pid oid substitute gs = case substitute of
  Keyword.TapUntapped criterion -> tapCandidates slots pid oid criterion gs
  Keyword.TapToConvoke criterion -> tapCandidates slots pid oid criterion gs
  Keyword.ExileFromGraveyard criterion -> exileCandidates slots pid oid yourGraveyard criterion gs

-- The component that SPENDS this many of a Keyword.Substitute's objects. Carrying
-- the substitution as a component is what puts it on the same ClaimAxis as every
-- other claim on those objects (`claimOf`) and what makes `payComponent`'s
-- existing arm ask WHICH ones -- Prompt.ChooseTaps for the one, and
-- Prompt.ChooseExilesFromGraveyard for the other.
substituteComponent :: Keyword.Substitute -> Natural.Type.Natural -> CostComponent.CostComponent Keyword.Type.Keyword
substituteComponent substitute n = case substitute of
  Keyword.TapUntapped criterion -> CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed n) criterion Nothing TapState.Tapped)
  Keyword.TapToConvoke criterion -> CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed n) criterion Nothing TapState.Tapped)
  Keyword.ExileFromGraveyard criterion -> CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed n)) criterion CostDestination.Exile yourGraveyard Nothing)

-- The components an offer's substitutes are paid as, `substituteComponent` over
-- each.
substituteComponents :: [(Keyword.Substitute, Natural.Type.Natural)] -> [CostComponent.CostComponent Keyword.Type.Keyword]
substituteComponents = fmap (uncurry substituteComponent)

-- CR 702.66a: is this substitute spent by exiling it?
exiles :: Keyword.Substitute -> Bool
exiles substitute = case substitute of
  Keyword.ExileFromGraveyard _ -> True
  Keyword.TapToConvoke _ -> False
  Keyword.TapUntapped _ -> False

-- CR 702.51c: does spending this substitute convoke the spell?
convokes :: Keyword.Substitute -> Bool
convokes substitute = case substitute of
  Keyword.TapToConvoke _ -> True
  Keyword.TapUntapped _ -> False
  Keyword.ExileFromGraveyard _ -> False

-- A SUBSTITUTION's mana halves folded into a TOTALLING, which is the shape
-- Mana.announce's `total` parameter takes. The offer arrives as a parameter
-- because the two carriers state different ones -- `manaSubstitutions` for a
-- cast and `statedSubstitutions` for everything else. That offer decides whether to ask
-- which half of a hybrid symbol is announced, and it asks only where two halves
-- are payable -- so a totalling blind to CR 702.51b would find NO half payable on
-- a Merrow Skyswimmer ({3}{W/U}{W/U}, convoke) cast off nothing but creatures,
-- and rule 601.2b's choice would be made by the fallback instead of by the payer.
--
-- The CLAIMS are dropped, unlike the gate's, and the direction is deliberate:
-- this decides what to ASK. A route offered whose taps cannot all be satisfied
-- fails a payment CR 601.2h would have failed anyway, where a route withheld is a
-- choice taken away from the payer.
--
-- PROVEN, not a fence: Parun.CostSpec's "CR 601.2b the payer announces a convoked
-- spell's hybrid halves, both blue" reddens on a bare `total_`, Merrow Skyswimmer
-- being the transcribable printing that states convoke beside a hybrid symbol.
substitutedManas :: (ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> ManaCost.ManaCost -> [ManaCost.ManaCost]
substitutedManas substitute total_ manaCost = Foldable.concatMap (fmap fst . substitute) (total_ manaCost)

-- This much of ONE kind of mana taken out of a cost: a generic amount comes off
-- the generic symbols in printed order, and any other kind drops that many
-- occurrences of itself. A TOTALLED cost is canonical -- `applyAdjustments`
-- leaves the generic component as one leading symbol -- so the generic walk sees
-- at most one, and it is written for the general case anyway because `plus`
-- concatenates two mana parts without canonicalising.
withoutMana :: ManaSymbol.ManaSymbol -> Natural.Type.Natural -> ManaCost.ManaCost -> ManaCost.ManaCost
withoutMana kind n (ManaCost.MkManaCost symbols) =
  let generic left rest = case rest of
        [] -> []
        ManaSymbol.Generic m : more
          | left == 0 -> rest
          | m > left -> ManaSymbol.Generic (m - left) : more
          | otherwise -> generic (left - m) more
        other : more -> other : generic left more
      typed left rest = case rest of
        [] -> []
        symbol : more
          | left > 0 && symbol == kind -> typed (left - 1) more
          | otherwise -> symbol : typed left more
   in ManaCost.MkManaCost
        ( case kind of
            ManaSymbol.Generic _ -> generic n symbols
            _ -> typed n symbols
        )

-- CR 118.3 asked of the non-mana half alone: every component payable on its own,
-- and all of them payable TOGETHER out of the objects they draw on. The two
-- questions the mana-side gates pair with `Mana.canPayCommittingGiven`, shared so
-- that a gate and an offer cannot ask different ones of a set of components one
-- of them assembled.
componentsPayable :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> Bool
componentsPayable slots pid oid components gs = componentsPayableGiven (Snapshot.onDemand gs) slots pid oid components gs

-- The same question read off a snapshot of `gs` the caller already took.
componentsPayableGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> Bool
componentsPayableGiven board slots pid oid components gs =
  Maybe.isJust (payableUnder [] board slots pid oid components gs (const (board, gs)))

-- CR 601.2f's ADDITIONAL-COSTS clause alone, bolted onto one candidate -- the
-- shape CR 702.42a's entwine needs. Applied to whichever candidate the caster
-- announced, per CR 118.9d. The mana parts CONCATENATE and the components are
-- appended in order; CR 118.6a leaves the whole thing unpayable if either side
-- is Nothing, which the applicative on Maybe gives free.
plus :: Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
plus base extra =
  let combine (ManaCost.MkManaCost xs) (ManaCost.MkManaCost ys) = ManaCost.MkManaCost (xs <> ys)
   in Cost.MkCost
        { Cost.mana = combine <$> Cost.mana base <*> Cost.mana extra,
          Cost.components = Cost.components base <> Cost.components extra
        }

-- CR 601.2f / 118.6: each CostComponent.PayManaCostOf folded into the mana
-- part, as the total cost is determined: the named object's mana cost through
-- the projection (CR 707.2), any {X} in it 0 (CR 107.3h). An object with no
-- mana cost (CR 202.1b), or no host to name, leaves the cost unpayable.
-- Every other amount read off the board is fixed first (`withPlayerCounts`).
--
-- One cost per card the cost's MoveCardsFromGraveyard component could move,
-- where a PayManaCostOf names that card (Back from the Brink): CR 601.2f totals
-- the cost before CR 601.2h pays it, so the card is named as the cost is
-- announced, its component narrowed to it, as `withOffering` names its victim.
-- The callers offer only the payable ones, so a card whose mana cost the payer
-- cannot meet is never offered; with no candidate, the one cost answered is
-- unpayable. The scenarios named for Back from the Brink are the proof.
--
-- Unprinted: a cost naming the moved card without exactly one component moving
-- exactly one card, answered unpayable here; Parun.AbilitySlotLintSpec's
-- movedManaCostOffends keeps it out of card data.
withManaCostsOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> [Cost.Cost Keyword.Type.Keyword]
withManaCostsOf pid srcId gs printed =
  let cost = withPlayerCounts pid gs printed
      named = do
        CostComponent.PayManaCostOf source <- Cost.components cost
        pure source
      kept = filter (\component -> case component of CostComponent.PayManaCostOf _ -> False; _ -> True) (Cost.components cost)
      moving = do
        (i, CostComponent.MoveCardsFromGraveyard exile) <- zip [0 :: Int ..] kept
        pure (i, exile)
      narrowed i exile cid = do
        (j, component) <- zip [0 ..] kept
        pure $
          if j == i
            then CostComponent.MoveCardsFromGraveyard exile {MoveCardsFromGraveyard.whichCards = Filter.Type.And [Filter.Type.IsObject cid, MoveCardsFromGraveyard.whichCards exile]}
            else component
      choices
        | Foldable.notElem ManaCostSource.OfMovedCard named = [(kept, Nothing)]
        | otherwise = case moving of
            [(i, exile)]
              | MoveCardsFromGraveyard.count exile == ObjectCount.Exactly (CostAmount.Fixed 1),
                candidates@(_ : _) <- exileCandidates Map.empty pid srcId (MoveCardsFromGraveyard.players exile) (MoveCardsFromGraveyard.whichCards exile) gs ->
                  fmap (\cid -> (narrowed i exile cid, Just cid)) candidates
            _ -> [(kept, Nothing)]
      objectOf moved source = case source of
        ManaCostSource.OfObject Hop.Itself -> Just srcId
        ManaCostSource.OfObject Hop.Host -> Game.hostOf srcId gs
        ManaCostSource.OfMovedCard -> moved
        ManaCostSource.Amount _ -> Nothing
        ManaCostSource.PerCounterOnThis _ -> Nothing
      manaOf moved source = case source of
        ManaCostSource.Amount amount -> amountMana amount
        -- CR 601.2f: the count is read now, as the total cost is determined.
        ManaCostSource.PerCounterOnThis kind -> amountMana (CostAmount.Fixed (Projection.counterCount kind srcId gs))
        _ -> fmap (Mana.substituteX 0) (objectOf moved source >>= \oid -> Filter.manaCost (Projection.viewOfObject oid gs))
   in do
        (components, moved) <- choices
        pure (Foldable.foldl' (\summed source -> plus summed Cost.MkCost {Cost.mana = manaOf moved source, Cost.components = []}) cost {Cost.components = components} named)

-- CR 601.2f / 102.3: each amount counting players fixed to how many there are
-- as the total cost is determined; one who has left the game isn't counted (CR
-- 800.4a). The scenarios named for Araumi of the Dead Tide are the proof.
--
-- Unprinted: such an amount anywhere but in an activation cost of an ability
-- that isn't a mana ability, unpayable here as it is never fixed;
-- Parun.AbilitySlotLintSpec's playerCountOffends keeps it out of card data.
withPlayerCounts :: PlayerId.PlayerId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
withPlayerCounts pid gs cost =
  let fixed amount = case amount of
        CostAmount.PlayerCount relation -> maybe amount (CostAmount.Fixed . Natural.length) (Players.related (Just pid) gs relation)
        CostAmount.Fixed _ -> amount
        CostAmount.Announced _ -> amount
   in cost {Cost.components = fmap (Identity.runIdentity . CostAmount.Engine.traverseAmount (Identity.Identity . fixed)) (Cost.components cost)}

-- CR 101.4's "Then the actions happen simultaneously" for one player's several
-- CR 118.12 payments: `plus` over them, with every fixed life payment summed
-- into ONE PayLife, so the life is paid as one event rather than one per offer
-- -- Killing Wave's ruling, "each player pays life and sacrifices creatures at
-- the same time". Equal sacrifices and equal discards are likewise ONE
-- component of the summed count, picked off one board and made as one event:
-- Rottenmouth Viper's ruling (2024-07-26), "cards or permanents they've chosen
-- previously during this process can't be chosen again".
together :: NonEmpty.NonEmpty (Cost.Cost Keyword.Type.Keyword) -> Cost.Cost Keyword.Type.Keyword
together = picksSummed . lifeSummed . Foldable.foldr1 plus

-- `together`'s sacrifices and discards: each fixed, chosen count of the same
-- objects summed into the first. One whose picks must differ or share
-- something, or are random, is a choice of its own.
picksSummed :: Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
picksSummed cost =
  let summed a b = case (a, b) of
        (CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed m)) f x), CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed n)) g y))
          | f == g && Set.null x && Set.null y -> Just (CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed (m + n))) f x))
        (CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed m)) f CardSelection.ByChoice Nothing x), CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed n)) g CardSelection.ByChoice Nothing y))
          | f == g && Set.null x && Set.null y -> Just (CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed (m + n))) f CardSelection.ByChoice Nothing x))
        _ -> Nothing
      into components new = case components of
        [] -> [new]
        old : rest -> maybe (old : into rest new) (: rest) (summed old new)
   in cost {Cost.components = Foldable.foldl' into [] (Cost.components cost)}

-- CR 119.4: every fixed life payment of one cost summed into ONE PayLife, so
-- the life is paid as one event and the total, not each part, is what CR 119.4
-- measures. `together`'s and `repeated`'s.
lifeSummed :: Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
lifeSummed cost =
  let life =
        Foldable.sum
          ( do
              CostComponent.PayLife (CostAmount.Fixed n) <- Cost.components cost
              pure n
          )
      others = filter (\component -> case component of CostComponent.PayLife (CostAmount.Fixed _) -> False; _ -> True) (Cost.components cost)
   in cost
        { Cost.components =
            others <> (Monad.guard (life > 0) *> [CostComponent.PayLife (CostAmount.Fixed life)])
        }

-- CR 810.9b: the fixed life a cost pays, alone, with {0} for its mana -- what a
-- teammate's agreed payment takes from the shared total another member's
-- payment is measured against.
lifePart :: Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
lifePart cost =
  Cost.MkCost
    { Cost.mana = Just (ManaCost.MkManaCost []),
      Cost.components = do
        component@(CostComponent.PayLife (CostAmount.Fixed _)) <- Cost.components (lifeSummed cost)
        pure component
    }

-- CR 121.2b: the cards a cost has players other than its payer draw, alone,
-- with {0} for its mana -- what an earlier opponent's agreed payment takes from
-- what the same player may still draw this turn, which a later one's is measured
-- against (docs/decisions/whether-one-opponents-draw-for-you-uses-up-another-opponents.md).
drawPart :: Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
drawPart cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = filter drawsForAnother (Cost.components cost)}

-- Is having players other than the payer draw all there is to this cost? Its
-- payer then chooses nothing more once they agree to it.
onlyDraws :: Cost.Cost Keyword.Type.Keyword -> Bool
onlyDraws cost =
  Cost.mana cost == Just (ManaCost.MkManaCost [])
    && not (Foldable.null (Cost.components cost))
    && Foldable.all drawsForAnother (Cost.components cost)

drawsForAnother :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
drawsForAnother component = case component of
  CostComponent.PlayersAct cost -> case PlayersActCost.action cost of
    PlayerCostAction.DrawCards _ -> True
    PlayerCostAction.GainLife _ -> False
    PlayerCostAction.CreateToken _ -> False
  _ -> False

-- CR 702.24a's "[cost] for each age counter on it": N whole copies of this cost,
-- as ONE cost. `plus` folded over itself, so the mana parts concatenate and the
-- components are appended in order -- which is also rule 702.24a's "each choice
-- is made separately for each age counter", since a replicated component is
-- chosen for again when the payment reaches it.
--
-- THE FOLD'S UNIT IS TAKEN FROM `cost`, which is the whole of #2875: a cost with
-- no mana part is CR 118.6's UNPAYABLE one, and this function must not be the
-- thing that makes it payable. A constant `Just (MkManaCost [])` unit answered
-- {0} at n == 0 whatever it was handed, and Cost.canPay admits {0}; `plus`
-- already carried Nothing through for every n >= 1, so only the empty fold ever
-- lost it.
--
-- CR 118.6a is the direction and not a ruling on the zero case, which no
-- printing states: that rule keeps an unpayable cost unpayable when an effect
-- increases it or adds to it, and its one exception is an ALTERNATIVE cost,
-- which a multiplier is not. Nothing else in rule 118 turns an unpayable cost
-- payable, so unpayable in, unpayable out, at every count.
--
-- N of zero over a PAYABLE cost is {0} with no components, which CR 118.5 makes
-- real and payable and is what "for each" of nothing means. Rule 702.24a reaches
-- neither zero case -- the age counter is put on before the offer -- but
-- Parun.Types.PayGate.perEach is stated over every count.
--
-- Fixed life is `lifeSummed`: Phyrexian Fleshgorger's ward, PayLife 1 per point
-- of power, pays its life once. Every other copy is paid as its own event
-- (docs/decisions/each-age-counters-payment-of-a-cumulative-upkeep-is-its-own-event.md).
repeated :: Natural.Type.Natural -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
repeated n cost = lifeSummed $ Foldable.foldr plus (Cost.MkCost (fmap (const (ManaCost.MkManaCost [])) (Cost.mana cost)) []) (List.genericReplicate n cost)

-- CR 601.2b: substitute the chosen value of X everywhere in this cost -- the mana
-- part's ManaSymbol.Variable, and every component's X
-- (CostAmount.Engine.substituteAnnounced).
-- BOTH halves, CR 107.3a giving one announced value to the whole cost, so
-- Hatred's X is the same X whichever half it sits in (CR 107.3i).
substituteX :: Natural.Type.Natural -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
substituteX x cost = (CostAmount.Engine.substituteAnnounced Binding.variableX x cost) {Cost.mana = fmap (Mana.substituteX x) (Cost.mana cost)}

-- CostAmount.Engine.substituteAnnounced for every count in the map, and each
-- announced amount of mana the counts fix folded into the mana part as generic
-- mana (CR 601.2f, Chorus of the Conclave), where CR 601.2f's increases and
-- reductions reach it as they reach the rest of the total.
substituteCounts :: Map.Map SlotName.SlotName Natural.Type.Natural -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
substituteCounts counts cost =
  let substituted = Map.foldrWithKey CostAmount.Engine.substituteAnnounced cost counts
      fixed = do
        CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Fixed n)) <- Cost.components substituted
        pure n
      kept = filter (\component -> case component of CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Fixed _)) -> False; _ -> True) (Cost.components substituted)
   in Foldable.foldl' (\summed n -> plus summed (Cost.MkCost (amountMana (CostAmount.Fixed n)) [])) substituted {Cost.components = kept} fixed

-- CR 601.2b: does this cost pay an amount of mana announced under the slot
-- (Chorus of the Conclave)?
paysManaAmount :: SlotName.SlotName -> Cost.Cost Keyword.Type.Keyword -> Bool
paysManaAmount slot = Foldable.elem (CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Announced slot))) . Cost.components

-- CR 601.2f: the generic mana an amount of mana of any type is, once fixed;
-- Nothing, CR 118.6's unpayable cost, while it is still to be announced.
amountMana :: CostAmount.CostAmount -> Maybe ManaCost.ManaCost
amountMana amount = case amount of
  CostAmount.Fixed n -> Just (ManaCost.MkManaCost (Monad.guard (n > 0) *> [ManaSymbol.Generic n]))
  CostAmount.Announced _ -> Nothing
  CostAmount.PlayerCount _ -> Nothing

-- CR 601.2b: the variables OTHER than X this cost's components leave to be
-- announced, in the order the components name them -- March of Wretched
-- Sorrow's count of cards exiled. X is `hasVariable`'s, asked by its own prompt.
announcedCounts :: Cost.Cost Keyword.Type.Keyword -> [SlotName.SlotName]
announcedCounts cost =
  ListUtils.nubOrd
    ( do
        component <- Cost.components cost
        CostAmount.Announced slot <- Const.getConst (CostAmount.Engine.traverseAmount (Const.Const . pure) component)
        Monad.guard (slot /= Binding.variableX)
        pure slot
    )

-- Does this cost contain an X (CR 107.3)? What decides whether the caster is
-- asked for a value at CR 601.2b. BOTH HALVES: CR 601.2b names the mana cost as
-- an EXAMPLE and CR 107.3a lists the additional cost beside it, so Hatred, whose
-- only X is in "pay X life", is asked exactly as Blaze is.
hasVariable :: Cost.Cost Keyword.Type.Keyword -> Bool
hasVariable cost = manaHasVariable cost || Foldable.any CostAmount.Engine.componentHasVariable (Cost.components cost)

-- CR 107.3b, asked of ONE of CR 601.2b's candidates: whether announcing this
-- cost leaves X the caster's to name or fixes it at 0. The same predicate
-- Cast.castProposed asks before raising Prompt.ChooseX, so a gate that reads
-- this and the announcement itself cannot disagree about which cost has an X.
variableChoice :: Cost.Cost Keyword.Type.Keyword -> VariableChoice.VariableChoice
variableChoice cost = if hasVariable cost then VariableChoice.Announced else VariableChoice.FixedAtZero

-- Does the MANA half of this cost carry CR 107.3's {X}? Nothing is CR 118.6's
-- unpayable cost, which declares nothing.
manaHasVariable :: Cost.Cost Keyword.Type.Keyword -> Bool
manaHasVariable cost = case Cost.mana cost of
  Nothing -> False
  Just (ManaCost.MkManaCost symbols) -> Foldable.elem ManaSymbol.Variable symbols

-- CR 107.3 / 601.2b: the narrowing a payment of this cost carries, with the
-- cost's {X} kept for CR 106.6's restriction on a cost's symbols (Rosheen
-- Meanderer). A cost with no {X} left -- one totalled already, or one never
-- printing it -- leaves the narrowing as it was.
announcing :: Cost.Cost Keyword.Type.Keyword -> ManaNarrowing.ManaNarrowing -> ManaNarrowing.ManaNarrowing
announcing cost narrowing = case Cost.mana cost of
  Just manaCost | manaHasVariable cost -> narrowing {ManaNarrowing.announcedCost = manaCost}
  _ -> narrowing

-- `announcing` asked of a payment's subject, for the arms carrying a
-- narrowing: Aeon Chronicler's suspend cost and Bane of the Living's morph
-- cost (`payAction`), and Power Sink's "pays {X}"
-- (Parun.Engine.Resolve.Common.gateSubject), keep their {X} as a cast's and an
-- activation's do.
announcingFor :: Cost.Cost Keyword.Type.Keyword -> PaymentSubject.PaymentSubject -> PaymentSubject.PaymentSubject
announcingFor cost subject = case subject of
  PaymentSubject.ForNeither stamp narrowing -> PaymentSubject.ForNeither stamp (announcing cost narrowing)
  PaymentSubject.Casting oid narrowing -> PaymentSubject.Casting oid (announcing cost narrowing)
  PaymentSubject.Activating oid kind named stamp narrowing -> PaymentSubject.Activating oid kind named stamp (announcing cost narrowing)
  PaymentSubject.Unlocking _ -> subject
  PaymentSubject.TurningFaceUp oid procedure narrowing -> PaymentSubject.TurningFaceUp oid procedure (announcing cost narrowing)
  PaymentSubject.Foretelling _ -> subject
  PaymentSubject.SettingAside oid narrowing -> PaymentSubject.SettingAside oid (announcing cost narrowing)

-- The object a CR 116.2 special action acts on once its cost is paid, which has
-- to be there still: the card it exiles from a hand, the permanent it turns face
-- up or unlocks. A cast's or an activation's own cost says what it needs
-- (`stayingOf`).
actedOn :: PaymentSubject.PaymentSubject -> Maybe ObjectId.ObjectId
actedOn subject = case subject of
  PaymentSubject.ForNeither _ _ -> Nothing
  PaymentSubject.Casting _ _ -> Nothing
  PaymentSubject.Activating {} -> Nothing
  PaymentSubject.Unlocking oid -> Just oid
  PaymentSubject.TurningFaceUp oid _ _ -> Just oid
  PaymentSubject.Foretelling oid -> Just oid
  PaymentSubject.SettingAside oid _ -> Just oid

-- CR 734.1: `actedOn`'s object claimed for the action, so that neither a mana
-- ability nor a part of the cost is counted on to take it (CR 605.3a).
actionClaimsOf :: PaymentSubject.PaymentSubject -> GameState.GameState -> [Claim.Type.Claim]
actionClaimsOf subject gs = do
  oid <- Maybe.maybeToList (actedOn subject)
  zone <- Maybe.maybeToList (Game.zoneOf oid gs)
  pure Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Removal zone, Claim.Type.pool = Set.singleton oid, Claim.Type.count = 1, Claim.Type.selection = Nothing}

-- Does this component still carry ANY unannounced amount, X or another
-- variable, or an unfixed count of players? Such a component names nothing to
-- pay yet (`payableAnnounced`).
componentUnannounced :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
componentUnannounced =
  let isAnnounced amount = case amount of
        CostAmount.Announced _ -> True
        CostAmount.PlayerCount _ -> True
        CostAmount.Fixed _ -> False
   in Monoid.getAny . Const.getConst . CostAmount.Engine.traverseAmount (Const.Const . Monoid.Any . isAnnounced)

-- CR 601.2h: the greatest value of X this player could actually pay for -- what
-- Prompt.ChooseX carries, Nothing where every value is payable -- found by
-- ASCENDING SEARCH from `from` over the caller's own payability-at-X predicate,
-- stopping at CR 101.1's card-stated ceiling if the face prints one. Advisory,
-- and nothing here clamps the ANSWER. The
-- predicate must be the SAME one the caller's own gate asked at X=0, so what a
-- gate measures and what a bound reports cannot drift apart.
--
-- SOUND only because payability is MONOTONE in X past `from` -- a property of the
-- PREDICATE, discharged at the call site. `substituteX` is what makes the demand
-- grow; the scenario cr-601-2b-hatred-is-asked-for-x-bounded-by-4-life
-- stops running at all if the life half ever stops charging.
--
-- UNBOUNDED where mana without an end (Mana.sourceEndless) pays the X, which
-- `endlessX` asks in one question: a cost payable with any number of X's mana
-- beside it is payable at every X, and one payable at every X has such mana,
-- everything else a player has being finite. Otherwise TERMINATING on either of
-- two grounds, and a cost needs one of them:
-- `mCeiling`, or a demand that GROWS without bound (`demandGrowsWithX` below).
-- Neither is redundant -- Toxic Deluge's "pay X life" states no ceiling and is
-- stopped by CR 119.4's life total, while Soul Immolation's "blight X" is
-- payable at every X (rule 701.68b names no number) and is stopped only by its
-- own sentence. Parun.CardSpec's "CR 101.1 every printing whose X the board
-- cannot refuse states a maximum for it" is what keeps a card with neither out
-- of the pool.
--
-- Answers 0 for a cost with no X, a totality guard.
greatestPayableX :: Natural.Type.Natural -> Maybe Natural.Type.Natural -> (Cost.Cost Keyword.Type.Keyword -> Natural.Type.Natural -> Bool) -> Cost.Cost Keyword.Type.Keyword -> Maybe Natural.Type.Natural
greatestPayableX from mCeiling payableAt cost =
  let climb x
        | Just c <- mCeiling, x >= c = x
        | payableAt cost (x + 1) = climb (x + 1)
        | otherwise = x
      unbounded = Maybe.isNothing mCeiling && Foldable.any (\asked -> payableAt asked from) (endlessX cost)
   in if not (hasVariable cost)
        then Just 0
        else if unbounded then Nothing else Just (climb from)

-- This cost with any number of its X's mana beside it (ManaSymbol.Endless), or
-- Nothing where the X is no mana, or a component runs out as X grows.
endlessX :: Cost.Cost Keyword.Type.Keyword -> Maybe (Cost.Cost Keyword.Type.Keyword)
endlessX cost =
  if manaHasVariable cost && not (Foldable.any (componentDemandGrowsWith Binding.variableX) (Cost.components cost))
    then Just (withManaBeside [ManaSymbol.Endless ManaSymbol.Variable] cost)
    else Nothing

-- This cost with these symbols beside its mana part's own.
withManaBeside :: [ManaSymbol.ManaSymbol] -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
withManaBeside symbols cost = cost {Cost.mana = fmap (ManaCost.MkManaCost . (<> symbols) . ManaCost.unwrap) (Cost.mana cost)}

-- Does a large enough X eventually make this cost UNPAYABLE? What decides
-- whether `greatestPayableX`'s ascending search needs CR 101.1's ceiling to
-- stop. NOT the same question as `hasVariable`: a cost can carry an X whose
-- demand never grows.
-- The mana half's two questions have ONE answer, which is CR 107.4b: {X} is a
-- generic symbol, so an announced X is that much more mana to find and a board
-- produces finitely much, or without end (`endlessX`). `manaHasVariable`
-- therefore answers both, and the COMPONENTS are where the two questions come apart.
demandGrowsWithX :: Cost.Cost Keyword.Type.Keyword -> Bool
demandGrowsWithX cost = manaHasVariable cost || Foldable.any (componentDemandGrowsWith Binding.variableX) (Cost.components cost)

-- CostAmount.Engine.componentHasVariable's question sharpened, and exhaustive
-- for its reason: a new X-carrying component owes an answer here as well as
-- there. Asked of the
-- variable named, X or a count announced beside it.
componentDemandGrowsWith :: SlotName.SlotName -> CostComponent.CostComponent Keyword.Type.Keyword -> Bool
componentDemandGrowsWith slot component =
  let announced = CostAmount.Announced slot
      -- A criterion requiring a measure to reach the variable, which past every
      -- object's measure no choice meets.
      criterionBounds = Foldable.any ((\x -> Foldable.elem x [Comparison.Exactly, Comparison.AtLeast, Comparison.GreaterThan]) . Measures.comparison) (CostAmount.Engine.criterionReads slot component)
   in case component of
        -- CR 119.4: payable only out of a life total at least that large, so a big
        -- enough X refuses.
        CostComponent.PayLife amount -> amount == announced
        -- CR 118.3 measures the announced amount against the energy counters the
        -- player has, so a big enough X refuses -- PayLife's arm above and for its
        -- reason. Parun.CardSpec's CR 101.1 sweep reads this answer now that it covers
        -- activation costs: Sphinx of the Revelation's carries this component and
        -- states no ceiling, so False here would make that printing an offender.
        CostComponent.PayEnergy amount -> amount == announced
        -- FALSE, and that is CR 701.68b rather than an omission: the rule refuses a
        -- blight only where no creature the player controls can take the counters,
        -- and names no number of counters that is too many. So a Soul Immolation
        -- announcement is refused by CR 101.1's sentence alone.
        CostComponent.Blight _ -> False
        CostComponent.PayComputedLife _ -> False
        CostComponent.TapThis -> False
        CostComponent.UntapThis -> False
        CostComponent.ExertThis -> False
        CostComponent.SacrificeThis -> False
        CostComponent.ReturnThis -> False
        -- CR 701.21a: one permanent per sacrifice, so an X past the matching
        -- permanents the payer controls refuses. So does one past every measure a
        -- criterion requires to reach it (Sidisi, Regent of the Mire's "with mana
        -- value X"), there being finitely many permanents.
        CostComponent.Sacrifice sacrifice ->
          Sacrifice.count sacrifice == ObjectCount.Exactly announced || criterionBounds
        CostComponent.TapForTotalPower {} -> False
        -- One permanent per tap, Sacrifice's reason.
        CostComponent.TapPermanents tap -> TapPermanents.count tap == announced
        -- One permanent per return, Sacrifice's reason.
        CostComponent.ReturnPermanents ret -> ReturnPermanents.count ret == announced
        CostComponent.ExilePermanents {} -> False
        CostComponent.Unattach _ -> False
        -- One card per discard out of a finite hand, Sacrifice's reason, criterion
        -- included (Kozilek, the Great Distortion's "a card with mana value X").
        CostComponent.DiscardCards discard -> DiscardCards.count discard == ObjectCount.Exactly announced || criterionBounds
        CostComponent.DiscardThis _ -> False
        CostComponent.RevealThis -> False
        CostComponent.PutCardFromHandOntoBattlefield _ -> False
        CostComponent.AddLoyaltyToThis _ -> False
        -- CR 606.6 measures the announced X against the loyalty counters present, so
        -- a big enough X refuses.
        CostComponent.RemoveLoyaltyFromThis amount -> amount == announced
        CostComponent.RemoveCountersFromThis _ -> False
        -- CR 118.3 measures the announced count against the counters the criterion
        -- admits between them, so a big enough X refuses.
        CostComponent.RemoveCounters remove -> CountersFromPermanents.count remove == ObjectCount.Exactly announced
        CostComponent.PutCountersOnThis _ -> False
        CostComponent.PutCountersOnPayer _ -> False
        CostComponent.Forage _ -> False
        CostComponent.RollDie _ -> False
        CostComponent.FlipCoin -> False
        CostComponent.ChooseOpponent _ -> False
        CostComponent.PlayersAct _ -> False
        CostComponent.AddMana _ -> False
        CostComponent.GainControl _ -> False
        CostComponent.ChooseQuality _ -> False
        -- False even when announced: the licence itself demands nothing, and the
        -- mana the announcement grows is the cost's own mana part, which
        -- `manaHasVariable` answers for.
        CostComponent.Waterbend _ -> False
        CostComponent.WaterbendInstead _ -> False
        CostComponent.TapInsteadOfMana _ -> False
        CostComponent.VariableAtLeast _ -> False
        CostComponent.OneInstruction _ -> False
        CostComponent.PayManaCostOf _ -> False
        CostComponent.MoveThisFrom _ -> False
        -- One card per exile out of a finite graveyard, Sacrifice's reason.
        CostComponent.MoveCardsFromGraveyard exile -> MoveCardsFromGraveyard.count exile == ObjectCount.Exactly announced
        CostComponent.ExileMaterials {} -> False
        CostComponent.ExileTopFromGraveyard _ -> False
        CostComponent.PutExiledIntoGraveyard _ -> False
        CostComponent.CollectEvidence {} -> False
        CostComponent.CollectEvidenceOfTargets -> False
        -- A finite pool's total refuses a big enough X, unless the total is a
        -- ceiling.
        CostComponent.ExileCardsTotalling exile -> ExileCardsTotalling.threshold exile == announced && Foldable.elem (ExileCardsTotalling.comparison exile) [Comparison.AtLeast, Comparison.Exactly, Comparison.GreaterThan]
        -- One card per exile out of a finite hand, Sacrifice's reason, criterion
        -- included (Sickening Shoal's "a black card with mana value X").
        CostComponent.MoveCardsFromHand exile -> MoveCardsFromHand.count exile == announced || criterionBounds
        -- One distinct card per reveal out of a finite hand, the arm above's reason.
        CostComponent.RevealCardsFromHand reveal -> CardsFromHand.count reveal == ObjectCount.Exactly announced
        CostComponent.Behold _ -> False
        CostComponent.BeholdAndExile _ -> False
        CostComponent.MoveTopOfLibrary _ -> False
        CostComponent.RevealTopOfLibrary _ -> False
        CostComponent.DrawCard -> False
        CostComponent.RevealSecretChoice -> False

-- CR 101.1: the ceiling this face's own words put on CR 601.2b's announced X --
-- Soul Immolation's "X can't be greater than the greatest toughness among
-- creatures you control". Nothing where the face states none, which is every
-- other printing in `data/cards/`. Less a layer-6 wipe reaching the spell
-- (CR 113.6e, Projection.wipedFace).
--
-- The LEAST of them where the face states more than one, which CR 101.2 settles
-- rather than this function: each sentence is a "can't" and beats the permission
-- on its own, so a value both must satisfy is bounded by the smaller. The face
-- that carries two is CR 709.4c's combined view of a split card whose halves
-- each print one, priced as CR 702.102b's fused split spell.
--
-- Evaluated ONCE, here, against the board as it stands at the announcement, and
-- never re-read: CR 601.2b names the value and no later rule revisits it, so a
-- creature that leaves in response does not shrink an X already announced.
--
-- `oid` is the spell on the stack (CR 601.2a has already moved it), which is
-- both the source the Quantity is evaluated against and CR 109.5's perspective
-- through `pid` -- selfReductions' pairing, one announcement step later.
--
-- A Quantity that does not evaluate, or evaluates NEGATIVE, floors at 0: CR
-- 101.2 makes the printed "can't" beat the permission, so an unreadable ceiling
-- refuses rather than permits.
maximumX :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face card -> GameState.GameState -> Maybe Natural.Type.Natural
maximumX pid oid face gs = ceilingOf Nothing pid oid (Face.maximumX (Projection.wipedFace (asSpellProjected pid oid gs) face)) gs

-- The same reduction over ceilings a caller has already gathered, shared with
-- Parun.Engine.Activate: CR 602.2b routes an activation through rule 601.2b, so an
-- ability's own ceilings (Parun.Types.ActivatedAbility.maximumX) are read exactly
-- as a face's are, off the ability's source and its activator, as the ability
-- named `reader` reads them (Filter.reader, CR 607.5).
ceilingOf :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Quantity.Type.Quantity] -> GameState.GameState -> Maybe Natural.Type.Natural
ceilingOf reader pid oid quantities gs = case fmap (xValue reader pid oid gs) quantities of
  [] -> Nothing
  ceilings -> Just (Foldable.minimum ceilings)

-- | CR 101.1: the floor this cost's own words put on the X announced for it
-- (CostComponent.VariableAtLeast); 0 where it states none.
variableFloor :: Cost.Cost keyword -> Natural.Type.Natural
variableFloor cost =
  Foldable.maximum
    ( 0 : do
        CostComponent.VariableAtLeast n <- Cost.components cost
        pure n
    )

-- | CR 107.3c: the X an activated ability's own text defines
-- (ActivatedAbility.definedX), read off its source as it reads, ceilingOf's
-- way; Nothing for an X its activator announces. `player` is the player the
-- ability chose before X (ActivatedAbility.chosenPlayer, Bargaining Table's
-- ruling), read under its slot; `chosen` is the card CR 601.2b's choice named
-- (definingCandidates), read as Binding.definingCard; `aimed` the targets X
-- reads (definingSlots), each under its slot.
definedX :: Maybe (SlotName.SlotName, PlayerId.PlayerId) -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> Maybe Natural.Type.Natural
definedX player chosen aimed pid oid ability gs = fmap (\defined -> definedXOf (ActivatedAbility.name ability) player chosen aimed pid oid (DefinedX.quantity defined) gs) (ActivatedAbility.definedX ability)

-- | CR 601.2b / 107.3c: the target slots among `slots` whose recipients the X
-- this ability's own text defines reads (Reflecting Mirror's "twice the mana
-- value of that spell"): a choice made later in the announcement, so made as X
-- would be announced.
definingSlots :: ActivatedAbility.ActivatedAbility card ability -> Map.Map SlotName.SlotName slot -> Set.Set SlotName.SlotName
definingSlots ability slots = maybe Set.empty (\defined -> Set.intersection (Quantity.objectSlots (DefinedX.quantity defined)) (Map.keysSet slots)) (ActivatedAbility.definedX ability)

-- | CR 107.3c: the X a spell's own text defines (Face.definedX), read off the
-- spell `oid` its caster `pid` is casting, `player` the one chosen before X
-- (Face.chosenPlayer) under its slot; Nothing for an X the caster announces.
spellDefinedX :: Maybe (SlotName.SlotName, PlayerId.PlayerId) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face card -> GameState.GameState -> Maybe Natural.Type.Natural
spellDefinedX player pid oid face gs = fmap (\quantity -> definedXOf Nothing player Nothing Map.empty pid oid quantity gs) (Face.definedX face)

-- | CR 601.2b: the players a face's caster may choose before X
-- (Face.chosenPlayer), each under its slot; Nothing alone for a face that
-- chooses none.
spellPlayers :: PlayerId.PlayerId -> Face.Face card -> GameState.GameState -> [Maybe (SlotName.SlotName, PlayerId.PlayerId)]
spellPlayers pid face gs = case Face.chosenPlayer face of
  Nothing -> [Nothing]
  Just each -> fmap (Just . (,) (PlayerSlot.slot each)) (Players.offer pid gs (PlayerSlot.players each))

-- | CR 107.3c: the values a face's text can define X as, one per player its
-- caster may choose before X (spellPlayers).
definedXs :: PlayerId.PlayerId -> ObjectId.ObjectId -> Face.Face card -> GameState.GameState -> Set.Set Natural.Type.Natural
definedXs pid oid face gs = Set.fromList (Maybe.mapMaybe (\player -> spellDefinedX player pid oid face gs) (spellPlayers pid face gs))

-- | CR 107.3: whose X a cast of `oid` leaves before a candidate cost is
-- chosen -- CR 107.3c's defined values (definedXs) for the half `gs` stamps,
-- otherwise the caster's to announce. Parun.Engine.Cast.candidateChoice
-- narrows it to one candidate's.
castChoice :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> VariableChoice.VariableChoice
castChoice pid oid gs = case Game.faceOf oid gs of
  Just face | Maybe.isJust (Face.definedX face) -> VariableChoice.Defined (definedXs pid oid face gs)
  _ -> VariableChoice.Announced

-- | CR 107.3c: the value `quantity` defines, read as the ability named `reader`
-- reads it (Nothing for a spell), the chosen player under its slot, the
-- chosen card as Binding.definingCard and the `aimed` targets under theirs.
definedXOf :: Maybe AbilityName.AbilityName -> Maybe (SlotName.SlotName, PlayerId.PlayerId) -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Quantity.Type.Quantity -> GameState.GameState -> Natural.Type.Natural
definedXOf reader player chosen aimed pid oid quantity gs =
  let named =
        Map.unions
          [ maybe Map.empty (Map.singleton Binding.definingCard . Set.singleton . Recipient.ToObject) chosen,
            maybe Map.empty (\(slot, who) -> Map.singleton slot (Set.singleton (Recipient.ToPlayer who))) player,
            aimed
          ]
   in xValueIn (Projection.framedBySlots gs named (xContext reader pid oid gs)) oid gs quantity

-- | CR 601.2b / 607.3: the cards the choice defining this ability's X is among
-- (DefinedX.choice), the pile as the ability reads it, or Nothing for an X no
-- choice defines.
definingCandidates :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> Maybe [ObjectId.ObjectId]
definingCandidates pid oid ability gs = abilityPile pid oid ability gs <$> (DefinedX.choice =<< ActivatedAbility.definedX ability)

-- | CR 601.2d / 602.2b: the permanents this ability's cost may unattach, where a
-- target slot divides a number read off the one it does (dividesByUnattached),
-- or Nothing where none does. The division is announced before the cost is paid
-- (CR 601.2h), so which one is chosen ahead of the targets, as CR 601.2b makes
-- a later choice that defines X.
unattachChoices :: Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> Maybe [ObjectId.ObjectId]
unattachChoices board pid oid ability gs
  | dividesByUnattached ability = Just $ do
      CostComponent.Unattach criterion <- Cost.components (ActivatedAbility.cost ability)
      unattachCandidatesGiven board Map.empty pid oid criterion gs
  | otherwise = Nothing

-- | CR 601.2d: does a target slot of this ability divide a number read off the
-- permanent its cost unattaches (Binding.unattachedPermanent)?
dividesByUnattached :: ActivatedAbility.ActivatedAbility card ability -> Bool
dividesByUnattached = Foldable.any (Foldable.any (Set.member Binding.unattachedPermanent . QuantitySlot.allSlots) . TargetSlot.divided) . Modal.Engine.allTargetSlots . ActivatedAbility.modal

-- | CR 601.2h: this cost, unattaching `chosen` (unattachChoices) and no other.
unattaching :: ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
unattaching chosen cost =
  let named component = case component of
        CostComponent.Unattach criterion -> CostComponent.Unattach (Filter.Type.And [criterion, Filter.Type.IsObject chosen])
        _ -> component
   in cost {Cost.components = fmap named (Cost.components cost)}

-- | CR 107.3c: is the X this ability's own text defines undefined, so the
-- ability can't be activated? So where its defining choice (definingCandidates)
-- or the pile its value is read off (Quantity.aimedPile) holds no card
-- (Prototype Portal's ruling of 2011-01-01).
-- data/scenarios/soul-foundry-is-not-offered-with-no-exiled-card.json proves
-- the read pile.
undefinedX :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> Bool
undefinedX pid oid ability gs = case ActivatedAbility.definedX ability of
  Nothing -> False
  Just defined -> Foldable.any (Foldable.null . abilityPile pid oid ability gs) (Maybe.maybeToList (DefinedX.choice defined) <> Maybe.maybeToList (Quantity.aimedPile (DefinedX.quantity defined)))

-- A linked pile of `oid`'s (CR 607.2a) as this ability, activated by `pid`,
-- reads it.
abilityPile :: PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility card ability -> GameState.GameState -> ExiledPile.ExiledPile -> [ObjectId.ObjectId]
abilityPile pid oid ability gs pile =
  let reader = ActivatedAbility.name ability
   in Game.linkedPile (Just pid) reader (Game.acquisitionFor reader oid gs) pile oid gs

-- One quantity bounding or defining an X, off `oid` as the ability named
-- `reader` reads it. Unreadable or negative is 0.
xValue :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Quantity.Type.Quantity -> Natural.Type.Natural
xValue reader pid oid gs = xValueIn (xContext reader pid oid gs) oid gs

-- xValue's context: `oid` as the ability named `reader` reads it.
xContext :: Maybe AbilityName.AbilityName -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Filter.Context
xContext reader pid oid gs = Projection.sourceContextFor reader gs (Just pid) oid

xValueIn :: Filter.Context -> ObjectId.ObjectId -> GameState.GameState -> Quantity.Type.Quantity -> Natural.Type.Natural
xValueIn context oid gs quantity =
  Integer.toNaturalSaturating (Maybe.fromMaybe 0 (Quantity.evaluate (Projection.fullView gs) context gs oid quantity))

-- CR 118.13: a mana symbol payable in multiple ways has its payment chosen by
-- the payer -- CR 107.4f's Phyrexian symbol and both of CR 107.4e's hybrids.
-- WHEN is the caller's, this function being the seam all of rule 118.13's
-- moments share: rule 118.13a's as the spell or ability is proposed (CR 601.2b),
-- one step before CR 601.2f's total, rule 118.13b's immediately before a cost
-- paid during a resolution is paid (Parun.Engine.Resolve.Effect.payGatePaidBy), and rule
-- 118.13c's immediately before a special action's cost is
-- (`payAction`, every special action's). `announceToll` below
-- is the same choice at a moment rule 118.13 states none for.
--
-- The life the announcement committed becomes a CostComponent.PayLife, making
-- the returned cost CR 601.2b's "nonhybrid equivalent cost" in full (CR 107.4f,
-- CR 119.4). The Natural returned beside it is how many of CR 107.4f's symbols
-- took that route -- CR 400.7d's cost record, which rule 702.150a's compleated
-- reads off the permanent (Parun.Types.Object.phyrexianLifePaid). Only
-- Parun.Engine.Cast stores it: rule 702.150a asks about "the player who CAST it",
-- so an activation's and a resolution-time payment's answers are discarded by
-- their callers. `lifeOwedBy`'s sum also goes IN, as the life this cost owes OUTSIDE
-- its mana part -- without it a route the player cannot afford gets offered. A
-- PayComputedLife is fixed to its number first (`fixComputedLife`).
--
-- `total` is CR 601.2f's totalling, the CALLER's to supply, and it must be the
-- SAME cost the caller's own gate measured: against the printed cost a reduction
-- could hide a route and this function elide the prompt. It answers a LIST
-- because CR 118.7e's choice of half is not made until CR 601.2f. `spending` is
-- CR 118.14's permission, here for the same reason, and comes back with its
-- mana cost announced as the cost was (Mana.announce), for the payment.
announce :: PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, ManaSpending.ManaSpending, Natural.Type.Natural)
announce subject spending pid oid total_ printed = do
  gs <- State.get
  let cost = fixComputedLife pid oid gs printed
  case Cost.mana cost of
    -- CR 118.6: an object with no mana cost has no mana symbols to announce.
    Nothing -> pure (cost, spending, 0)
    Just manaCost -> do
      -- The claims are read here rather than inside Mana.announce, which cannot
      -- reach claimOf -- this module imports that one, not the other way about.
      -- Off the first board that pays the components, the gate's reading
      -- (`canPaySomeCompletionGiven`): Crackleburr's hybrid mana may tap what
      -- its cost then untaps.
      let board = Snapshot.onDemand gs
          sources = midPaymentSources pid gs
          supposed = const (board, gs) : (if requiresNoMana manaCost then [] else afterMana Map.empty oid sources board pid gs)
          acting = actionClaimsOf subject gs
          paying state = fmap ((,) (counterClaimsUnder state Map.empty pid oid (Cost.components cost))) (payableUnder acting board Map.empty pid oid (Cost.components cost) gs state)
          (counters, claims) = Maybe.fromMaybe (counterClaimsOf Map.empty pid oid (Cost.components cost) gs, acting <> paymentClaimsOf Map.empty pid oid (Cost.components cost) gs) (Maybe.listToMaybe (Maybe.mapMaybe paying supposed))
      (announced, announcedSpending, life, paidWithLife) <- Mana.announce subject (midPayment (manaActivationsGiven (PlayerEffect.applying pid gs))) spending pid oid total_ (lifeOwedBy pid oid gs (Cost.components cost)) (energyOwedBy (Cost.components cost)) counters claims (payableLater subject spending pid [(oid, Cost.components cost)] manaCost total_ sources gs) manaCost
      pure
        ( cost
            { Cost.mana = Just announced,
              Cost.components =
                Cost.components cost <> (if life > 0 then [CostComponent.PayLife (CostAmount.Fixed life)] else [])
            },
          announcedSpending,
          paidWithLife
        )

-- CR 118.7e: the payer chooses one half of each hybrid symbol in a reduction, as
-- the reduction is applied, and the answers come back as the adjustments
-- `totalWith` then applies. A SECOND SEAM rather than part of `announce` above,
-- which is CR 601.2b's announcement of the COST's symbols. The answer is the
-- nonhybrid symbol the chosen half resolves to, so what reaches applyAdjustments
-- holds no hybrid symbol -- which is why its Hybrid arms still take nothing.
--
-- NOT FILTERED BY PAYABILITY, unlike `announce`: CR 118.7e attaches no condition
-- to the choice, so a player may take the half that reduces nothing and strand a
-- payment the gate allowed on the strength of the other; CR 601.2h refuses it
-- and CR 734.1 reverses the cast.
--
-- The INCREASES and the FLOOR ride through untouched: CR 118.7e's halves are a
-- reduction's, and a floor is a limit rather than an amount of mana.
--
-- CR 601.2f's OTHER choice rides here too, after the halves and for the same
-- reason -- "if multiple cost reductions apply, the player may apply them in any
-- order" is the payer's, and applying them in an order parun picked would be the
-- engine making it. Asked as the TOTAL each order reaches (`reductionOrders`),
-- which is the whole of what an order does, and asked only where two totals differ:
-- two things separate them, a floored reduction beside an unfloored one
-- (Heartstone and Blossoming Tortoise on an animated Mishra's Foundry) and a
-- reduction confined to coloured mana beside one that is not (Edgewalker beside
-- a typed reducer that prints no such sentence). Each total is CR 601.2h's
-- confined one under the `confinement` and `x` given, Nothing and 0 where no
-- "spend only" clause confines an X, so a floor bringing two orders to one total
-- still asks where they leave different amounts on X. The cheapest is offered
-- first, so it is also the default a short transcript replays.
--
-- NOT FILTERED BY PAYABILITY, `chooseOne` above verbatim: the costlier order is a
-- legal choice CR 601.2f grants outright, and CR 734.1 reverses a payment it
-- strands (CR 601.2h).
--
-- Takes the ADJUSTMENTS the caller gathered, which is what makes the announced
-- reduction the one that will be applied, and the ANNOUNCED COST, which must be
-- the one `totalWith` is about to be handed: the order is chosen against the cost
-- it will be applied to, and a different cost could rank the orders differently.
announceReductions :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> CostAdjustments.CostAdjustments -> Game.Type.Game CostAdjustments.CostAdjustments
announceReductions pid oid gs cost adjustments = fst <$> announceTotal Nothing 0 pid oid gs cost adjustments

-- `announceReductions` with the mana total chosen beside the adjustments
-- reaching it, Nothing for a cost with no mana part. Where a confinement spends
-- the X more than one way (Emblazoned Golem's colors), the same prompt asks which
-- way, unfiltered by payability like the orders: no way a payment could take is
-- withheld, and CR 601.2h refuses one the payer cannot pay.
announceTotal :: Maybe XConfinement.XConfinement -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> CostAdjustments.CostAdjustments -> Game.Type.Game (CostAdjustments.CostAdjustments, Maybe ManaCost.ManaCost)
announceTotal confinement x pid oid gs cost adjustments =
  let chooseOne symbol = case Production.hybridHalvesOf symbol of
        -- Not a hybrid symbol, so CR 118.7e has nothing to ask about it.
        Nothing -> pure symbol
        -- Unreachable: Production.hybridHalvesOf answers Just only where it has halves
        -- to offer. Left rather than made partial, and the symbol survives.
        -- Through Game.chooseAmong. The degenerate `Hybrid t t` offers one
        -- half, so the answer cannot be observed and nothing is asked.
        Just halves -> Maybe.fromMaybe symbol <$> Game.chooseAmong (\decider who -> Prompt.ChooseHybridHalf decider who oid symbol) pid halves
      chooseAll reduction =
        fmap
          (\xs -> reduction {AppliedReduction.amount = ManaCost.MkManaCost xs})
          (traverse chooseOne (ManaCost.unwrap (AppliedReduction.amount reduction)))
   in do
        halved <-
          fmap
            (\reductions -> adjustments {CostAdjustments.reductions = reductions})
            (traverse chooseAll (CostAdjustments.reductions adjustments))
        case Cost.mana cost of
          -- CR 118.6: an object with no mana cost has no generic component for a
          -- reduction to come off, so no order changes anything.
          Nothing -> pure (halved, Nothing)
          Just manaCost -> case reductionOrders confinement x halved manaCost of
            -- Unreachable: no way to spend the X is an unpayable cost, which
            -- castSpell's gate refuses at the announced X before this is asked;
            -- see #417. Left rather than made partial, and the total is unconfined.
            [] -> pure (halved, Just (CostAdjustments.Engine.applyAdjustments halved manaCost))
            -- One total, so every order CR 601.2f allows pays the same mana and
            -- the prompt would have one outcome. Elided, and the reductions keep
            -- the order they were gathered in.
            [only] -> pure (Just <$> only)
            first : others -> do
              answer <-
                Game.choose
                  (Prompt.ChooseReducedCost (Decide.deciderFor pid gs) pid oid (fmap snd (first :| others)))
              -- FILTERED, NOT TRUSTED, `chooseOne`'s posture again: an answer that
              -- is not one of the offered totals falls back to the cheapest.
              pure (Just <$> Maybe.fromMaybe first (Foldable.find ((==) answer . snd) (first : others)))

-- CR 302.6: does paying this cost put the object's ability behind the
-- summoning-sickness gate? The CLASSIFICATION Parun.Engine.Activate reads.
--
-- BOTH symbols, CR 302.6 naming CR 107.5's tap symbol and CR 107.6's untap one.
-- TapForTotalPower and TapPermanents are deliberately NOT here: those tap OTHER
-- permanents by written instruction, so a Vehicle that arrived this turn may be
-- crewed and a summoning-sick creature tapped for Springleaf Drum.
requiresSicknessCheck :: Cost.Cost Keyword.Type.Keyword -> Bool
requiresSicknessCheck cost =
  Foldable.any (\c -> Foldable.elem c (Cost.components cost)) [CostComponent.TapThis, CostComponent.UntapThis]

-- CR 302.6 asked of one activation COST, so an ability charging anything else is
-- not gated at all. The ONE reading, asked on both paths an activated ability
-- takes: Parun.Engine.Activate for one that uses the stack, manaActivations below
-- for one that does not (CR 605.3b).
--
-- Reads PROJECTED creature-ness, so a plain land is never sick-gated and an
-- animated one is. Keyed to the creature's CONTROLLER, not to `pid`, the player
-- activating: CR 302.6 asks about the controller's control since their most
-- recent turn began, which differs where an effect lets another player tap it
-- for mana (Piracy, `pid` standing in only where it has no controller).
--
-- A RuleWaiver.ActivationSickness permission (Thousand-Year Elixir) lifts the
-- gate without granting haste, so it stays out of Summoning.settledOrHastyGiven,
-- whose attack and enlist readers must not relax. Its "you may activate" is the
-- controller's alone, so `pid` must be the creature's controller.
--
-- `grants` is the board's Projection.controlGrants, which an enumeration takes
-- once rather than once per ability (#1448).
sicknessOkGiven :: [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
sicknessOkGiven grants pcs pid oid cost gs =
  let controller = Maybe.fromMaybe pid (Projection.controllerOfGiven grants oid gs)
   in not (requiresSicknessCheck cost)
        || not (Set.member CardType.Creature (Projection.cardTypesGiven pcs oid gs))
        || Summoning.settledOrHastyGiven pcs controller oid gs
        || (pid == controller && Map.member (oid, RuleWaiver.ActivationSickness) (RulePermission.waivers [oid] gs))

-- CR 606.5: multiple costs to add or remove loyalty counters are combined into a
-- single one. Carth the Lion's added [+1] on Jace Beleren's printed [-10] is one
-- cost of -9, which 9 loyalty pays -- where the pair asked separately is
-- refused, canPayComponent's CR 606.6 arm measuring each against the counters
-- present before any of the cost is paid.
--
-- ONE component whenever the cost had any, even at a net of zero, so that CR
-- 606.3/606.4's battlefield-and-control floor is still asked and
-- `Loyalty.isLoyaltyCost` stays true of the totalled cost. It takes the FIRST
-- loyalty component's position, so the printed order survives and CR 601.2h's
-- prompt sees the list it saw before.
--
-- Only NUMBERED components combine: `plusComponents` runs after `substituteX`,
-- so an unannounced [-X] never reaches here, and one that did is left alone for
-- canPayComponent to refuse rather than silently summed as 0.
combineLoyalty :: [CostComponent.CostComponent Keyword.Type.Keyword] -> [CostComponent.CostComponent Keyword.Type.Keyword]
combineLoyalty components =
  let numbered = Maybe.isJust . Loyalty.loyaltyAmountOf
   in case break numbered components of
        (_, []) -> components
        (before, _ : after) ->
          let net = Foldable.sum (Maybe.mapMaybe Loyalty.loyaltyAmountOf components)
              combined =
                if net < 0
                  then CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed (Integer.toNaturalSaturating (negate net)))
                  else CostComponent.AddLoyaltyToThis (Integer.toNaturalSaturating net)
           in before <> (combined : filter (not . numbered) after)

-- CR 609.1 / 101.2: the act a component makes its payer perform, or lets them,
-- that an effect can say a spell or ability can't cause
-- (Parun.Types.CausedAct), Nothing for every other. Read by
-- withoutForbiddenPayments.
--
-- EXHAUSTIVE with no wildcard, statesHiddenQuality's posture.
causedActOf :: CostComponent.CostComponent keyword -> Maybe CausedAct.CausedAct
causedActOf component = case component of
  CostComponent.SacrificeThis -> Just CausedAct.Sacrifice
  CostComponent.Sacrifice {} -> Just CausedAct.Sacrifice
  CostComponent.DiscardCards {} -> Just CausedAct.Discard
  CostComponent.DiscardThis _ -> Just CausedAct.Discard
  CostComponent.RevealThis -> Nothing
  -- CR 701.61a's forage may sacrifice a Food; its three exiled cards are a
  -- graveyard's.
  CostComponent.Forage _ -> Just CausedAct.Sacrifice
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  CostComponent.ReturnThis -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.TapForTotalPower payload -> case TapForTotalPower.act payload of
    TotalPowerAct.Tap -> Nothing
    TotalPowerAct.Sacrifice -> Just CausedAct.Sacrifice
  CostComponent.TapPermanents {} -> Nothing
  CostComponent.ReturnPermanents {} -> Nothing
  CostComponent.ExilePermanents {} -> Just CausedAct.Exile
  CostComponent.Unattach _ -> Nothing
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  CostComponent.PayEnergy _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  CostComponent.RemoveCountersFromThis {} -> Nothing
  CostComponent.RemoveCounters {} -> Nothing
  CostComponent.PutCountersOnThis {} -> Nothing
  CostComponent.PutCountersOnPayer {} -> Nothing
  CostComponent.Blight _ -> Nothing
  CostComponent.RollDie _ -> Nothing
  CostComponent.FlipCoin -> Nothing
  CostComponent.MoveThisFrom move -> if MoveThisFrom.destination move == CostDestination.Exile then Just CausedAct.Exile else Nothing
  CostComponent.MoveCardsFromGraveyard {} -> Nothing
  -- CR 702.167a: only an activation pays it, which causes nothing.
  CostComponent.ExileMaterials {} -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.CollectEvidence {} -> Nothing
  CostComponent.CollectEvidenceOfTargets -> Nothing
  CostComponent.ExileCardsTotalling {} -> Nothing
  CostComponent.MoveCardsFromHand {} -> Nothing
  CostComponent.RevealCardsFromHand {} -> Nothing
  CostComponent.Behold {} -> Nothing
  CostComponent.BeholdAndExile _ -> Just CausedAct.Exile
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.ChooseOpponent _ -> Nothing
  CostComponent.PlayersAct _ -> Nothing
  CostComponent.AddMana _ -> Nothing
  CostComponent.GainControl _ -> Nothing
  CostComponent.ChooseQuality _ -> Nothing
  CostComponent.Waterbend _ -> Nothing
  CostComponent.WaterbendInstead _ -> Nothing
  CostComponent.TapInsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing

-- CR 118.8c: does this cost include "actions involving cards with a stated
-- quality in a hidden zone"? What Resolve.offerCast reads to decide whether a
-- cast an effect INSTRUCTS "if able" is excused. Two conjuncts, BOTH required:
-- the zone must be hidden (CR 400.2 makes only library and hand so), and the
-- cards must be described by a STATED QUALITY rather than a bare quantity --
-- Filter.statesAQuality, written for CR 701.23b/701.23d's identical phrase. NOT
-- zoneOfComponent, which answers CR 113.6m's different question.
--
-- EXHAUSTIVE with no wildcard, Loyalty.loyaltyAmountOf's posture.
statesHiddenQuality :: Cost.Cost Keyword.Type.Keyword -> Bool
statesHiddenQuality cost = Foldable.any componentStatesHiddenQuality (Cost.components cost)

componentStatesHiddenQuality :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
componentStatesHiddenQuality component = case component of
  -- One of the six True-capable arms: CR 701.9a discards from the HAND, CR
  -- 400.2's hidden zone, and the criterion is the rule's stated quality --
  -- Magmatic Insight's "discard a land card" states one, Cathartic Reunion's
  -- "discard two cards" does not. A shared name states one too (Sphinx of the
  -- Chimes), as different names do (Ormos, Archive Keeper), a FENCE: each is an
  -- activated ability's cost, which CR 118.8c never asks about.
  CostComponent.DiscardCards d -> Filter.statesAQuality (DiscardCards.whichCards d) || Maybe.isJust (DiscardCards.sharing d) || not (Set.null (DiscardCards.differentIn d))
  -- The second: CR 406.2's exile reads the same hidden hand, so the criterion
  -- decides -- Jhoira of the Ghitu's "a nonland card" states a quality,
  -- Cadaverous Bloom's "a card" does not.
  CostComponent.MoveCardsFromHand exile -> Filter.statesAQuality (MoveCardsFromHand.whichCards exile)
  -- The third: CR 701.20a reveals out of the same hidden hand, and the criterion
  -- decides -- Living Destiny's "a creature card" states a quality. CR 701.20b
  -- leaving the card in the hand does not matter here: rule 118.8c asks what the
  -- cost's cards are described BY, not where they end up. A shared colour states
  -- one too, DiscardCards' shared name; a FENCE, Illuminated Folio's cost being
  -- an activated ability's, which CR 118.8c never asks about.
  CostComponent.RevealCardsFromHand reveal -> Filter.statesAQuality (CardsFromHand.whichCards reveal) || Maybe.isJust (CardsFromHand.sharing reveal)
  -- The fourth: CR 118.12's hand-to-battlefield cost reads the same hidden zone,
  -- and every printing of it names a quality -- Hakbal of the Surging Soul's "a
  -- land card". The DESTINATION is not what rule 118.8c asks about; the zone the
  -- cards are described IN is, and that is the hand.
  CostComponent.PutCardFromHandOntoBattlefield criterion -> Filter.statesAQuality criterion
  -- The fifth, and with the sixth below the only ones whose action reaches a
  -- PUBLIC zone as well: CR 701.4a's hand half is RevealCardsFromHand's action
  -- exactly, and rule 118.8c asks whether the cost INCLUDES such an action rather
  -- than whether it forces one, so the battlefield half it offers instead does
  -- not take this arm out. The card half's zone decides the first conjunct:
  -- Close Encounter's exile is public (CR 400.2), so its cost has no hidden
  -- half. the scenario
  -- data/scenarios/investigate/cr-118-8c-a-behold-offering-exile-and-the-battlefield-is-not-excused.json proves it.
  CostComponent.Behold behold -> Game.isHiddenZone (Behold.cardZone behold) && Filter.statesAQuality (Behold.whichObjects behold)
  -- The sixth, Behold's arm above: the exile after the behold changes nothing
  -- about which cards the cost is described by.
  CostComponent.BeholdAndExile criterion -> Filter.statesAQuality criterion
  -- The hidden zone WITHOUT a quality: CR 702.29a names the object the cost is
  -- on, so no card is described and the player has none to fail to find.
  CostComponent.DiscardThis _ -> False
  -- The same, CR 701.20a naming the object the cost is on.
  CostComponent.RevealThis -> False
  -- Cards, but in a PUBLIC zone (CR 400.2), so the first conjunct fails however
  -- specific the filter is: the battlefield, then the graveyard, then exile.
  CostComponent.Sacrifice {} -> False
  CostComponent.TapForTotalPower {} -> False
  CostComponent.TapPermanents {} -> False
  CostComponent.ReturnPermanents {} -> False
  CostComponent.ExilePermanents {} -> False
  CostComponent.Unattach _ -> False
  CostComponent.MoveThisFrom _ -> False
  CostComponent.MoveCardsFromGraveyard {} -> False
  CostComponent.ExileMaterials {} -> False
  CostComponent.ExileTopFromGraveyard _ -> False
  CostComponent.PutExiledIntoGraveyard _ -> False
  CostComponent.CollectEvidence {} -> False
  CostComponent.CollectEvidenceOfTargets -> False
  CostComponent.ExileCardsTotalling _ -> False
  -- No cards at all, so there is no "action involving cards" to classify.
  CostComponent.TapThis -> False
  CostComponent.UntapThis -> False
  CostComponent.ExertThis -> False
  CostComponent.SacrificeThis -> False
  -- CR 118.8c: the hand is a hidden zone, but this names the object the cost is
  -- ON rather than describing a card, so nothing is stated for a player to fail
  -- to find -- DiscardThis' answer above and for its reason.
  CostComponent.ReturnThis -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.PayEnergy _ -> False
  CostComponent.AddLoyaltyToThis _ -> False
  CostComponent.RemoveLoyaltyFromThis _ -> False
  CostComponent.RemoveCountersFromThis _ -> False
  CostComponent.RemoveCounters {} -> False
  CostComponent.PutCountersOnThis _ -> False
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> False
  -- Cards, but in PUBLIC zones (CR 400.2) on both halves of rule 701.61a, so the
  -- first conjunct fails -- the Sacrifice and MoveCardsFromGraveyard arms above,
  -- for their reason. Rule 701.61a states no quality either way.
  CostComponent.Forage _ -> False
  CostComponent.RollDie _ -> False
  CostComponent.FlipCoin -> False
  CostComponent.ChooseOpponent _ -> False
  CostComponent.PlayersAct _ -> False
  CostComponent.AddMana _ -> False
  CostComponent.GainControl _ -> False
  CostComponent.ChooseQuality _ -> False
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False
  -- The other hidden zone (CR 400.2), and the FIRST conjunct is satisfied where
  -- no other arm's is -- but the second is not: this component takes the cards
  -- off the top, so "mill a card" describes no quality for a player to fail to find.
  -- The whole of CR 118.8c's phrase is "cards with a stated quality in a hidden
  -- zone", and this component can never state one, having no Filter at all.
  CostComponent.MoveTopOfLibrary _ -> False
  CostComponent.RevealTopOfLibrary _ -> False
  CostComponent.DrawCard -> False
  CostComponent.RevealSecretChoice -> False

-- CR 701.9a's discards of a DiscardCards cost, as ONE event group, binding
-- Binding.discardedCard off what ARRIVED in a public zone (CR 400.7j),
-- DiscardThis's posture: Necromancer's Stockpile's "the discarded card".
discardsBound :: CardSelection.CardSelection -> Settle.Settle -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Game.Type.Game Payment.Payment
discardsBound selection settle pid cards = do
  arrived <- Event.simultaneously $ do
    discarded <- fmap Foldable.fold (traverse (Event.discardReturning settle DiscardCause.Ordinary Nothing pid) cards)
    Event.discardedBy selection pid discarded
    pure discarded
  State.gets (\after -> bindFindable Binding.discardedCard after arrived)

-- What a sacrifice or a discard may take, as `candidates` reads it off the one
-- board the event this payment is part of began on, less what that event has
-- already moved (CR 101.4: Parun.Engine.Resolve.Effect.payRehearsed); off the
-- live board where no event is open. The scenario
-- torment-of-hailfire-later-opponent-chooses-before-an-earlier-one-acts proves
-- it: another payer's sacrifice adds nothing to what this one offers. For a
-- discard it is a regression fence: no test has a payment fill another hand.
offeredFrom :: (GameState.GameState -> [ObjectId.ObjectId]) -> Game.Type.Game [ObjectId.ObjectId]
offeredFrom candidates = State.gets $ \live -> case Snapshots.enclosingEvent (GameState.snapshots live) of
  Nothing -> candidates live
  Just enclosing -> filter (\x -> Maybe.isJust (Game.lookupObject x live)) (candidates (EnclosingEvent.board enclosing))

-- The board CR 118.3 is asked of a component on as it is paid: `offeredFrom`'s
-- for the two that read it, the live one for any other. The scenario
-- cr-101-4-an-artifact-only-an-earlier-payer-s-march-animates-still-pays-braids-arisen-nightmare
-- proves it for a sacrifice; for a discard it is a regression fence.
judgedOn :: CostComponent.CostComponent keyword -> GameState.GameState -> GameState.GameState
judgedOn component live =
  let event = maybe live EnclosingEvent.board (Snapshots.enclosingEvent (GameState.snapshots live))
   in case component of
        CostComponent.Sacrifice _ -> event
        CostComponent.DiscardCards _ -> event
        _ -> live

-- The cards this player may discard to pay a cost on `oid`: their hand, in its
-- own order, narrowed by the criterion and minus `oid` itself -- see
-- canPayComponent's DiscardCards arm for why that exclusion is CR 601.2a.
--
-- And minus the card being CAST, which is the same rule reaching an object this
-- cost is not on: a mana source paying for a spell may not spend the spell
-- (Game.beingCast).
--
-- `slots` is what the announcement bound (announcedSlots), which every pool
-- below takes for the same reason: CR 601.2c chooses the targets before CR
-- 601.2h pays, so a criterion may name one -- "a creature other than the
-- target" -- and Filter.IsBound reads this map. Synthetic Spiteful Rite is the
-- cast that proves it and Synthetic Spiteful Altar the activation
-- (Parun.CostSpec's "Synthetic Spiteful Rite" group).
--
-- Matched through the card's own CR 613 projection: rule 613.1 names no zone, so
-- a card in a hand is folded exactly as a permanent is, and Putrid Raptor's
-- "discard a Zombie card" morph cost is payable with a creature card printed as
-- something else under Maskwood Nexus (Parun.CostSpec's Putrid Raptor pair).
discardCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
discardCandidates slots pid oid criterion gs =
  let context = Projection.framedBy oid gs (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
      viewOf = Projection.viewsOf gs
      matches candidate = Filter.matches context (viewOf candidate) criterion
   in filter (\candidate -> candidate /= oid && not (Game.beingCast gs candidate) && matches candidate) (Game.cardsIn Zone.Hand pid gs)

-- The cards this player may put onto the battlefield to pay a CR 118.12
-- PutCardFromHandOntoBattlefield component on `oid`: discardCandidates' pool,
-- narrowed by the same criterion through the same CR 613 projection and read out
-- of the same hidden zone (CR 402.3 keeps a hand its owner's).
--
-- `oid` is excluded for discardCandidates' reason, CR 601.2a: a card being cast
-- is on the stack and is not in the hand this reads. That exclusion is inert for
-- every printing of this cost -- all of them pay it at RESOLUTION (CR 118.12),
-- where the object the cost is on is a trigger or a spell already on the stack
-- and so not in a hand at all -- and it is kept anyway so the two hand-reading
-- pools cannot disagree about what a hand holds.
putOntoBattlefieldCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
putOntoBattlefieldCandidates = discardCandidates

-- The cards this player may move to pay a MoveCardsFromHand component on
-- `oid`: the same pool again, read out of the same hidden zone (CR 402.3) and
-- narrowed by the same criterion through the same CR 613 projection. The
-- DESTINATION is what separates this component from the two above, and neither
-- CR 406.2 nor CR 400.3 says anything about which cards may go there, so nothing
-- separates the pools.
--
-- `oid` is excluded, discardCandidates' CR 601.2a exclusion: a card being cast is
-- on the stack and not in the hand this reads.
moveFromHandCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
moveFromHandCandidates = discardCandidates

-- The cards this player may reveal to pay a RevealCardsFromHand component on
-- `oid`: the same pool once more, out of the same hidden zone (CR 402.3) and
-- narrowed by the same criterion through the same CR 613 projection. CR 701.20a
-- says nothing about which cards may be shown, so nothing separates the pools.
--
-- `oid` is excluded, discardCandidates' CR 601.2a exclusion: Living Destiny is on
-- the stack by the time its own additional cost is paid, and a spell cannot
-- reveal itself out of a hand it has left.
revealFromHandCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
revealFromHandCandidates = discardCandidates

-- The objects this player may behold to pay a Behold component on `oid`: CR
-- 701.4a's two pools as one list, `revealFromHandCandidates`' hand ahead of the
-- battlefield permanents this player CONTROLS that the criterion admits. The
-- hand is Behold.cardZone's default; Close Encounter's names exile instead.
--
-- NARROWED to what the payer controls, unlike `criterionPool` and
-- `returnCandidates`: rule 701.4a says "a [quality] permanent you control", so
-- the restriction is the RULE's and not the card's -- Caustic Exhale's criterion
-- states "a Dragon" and nothing else, and narrowing anywhere but here would put
-- the rule's words on every card that prints one.
--
-- Matched through the same CR 613 projection on both sides, `discardCandidates`'
-- reading, and against a context built the same way on both, so the hand half and
-- the battlefield half cannot read the criterion differently.
--
-- `supposed` is a subtype read as the one `oid` chose (Filter.HasChosenSubtype)
-- in place of whatever it has recorded, for `beholdableTypes` to ask about a
-- choice not yet made; Nothing reads the record.
beholdCandidates :: Maybe Subtype.Type.Subtype -> Zone.Zone -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
beholdCandidates supposed cardZone slots pid oid criterion gs =
  let framed = Projection.framedBy oid gs (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
      context = maybe framed (\subtype -> framed {Filter.sourceChosenSubtype = Just (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype pid subtype))}) supposed
      viewOf = Projection.viewsOf gs
      matches candidate = Filter.matches context (viewOf candidate) criterion
   in filter matches (beholdPool cardZone pid oid gs)

-- CR 701.4a's two pools before any criterion: the cards this player owns in
-- `cardZone` (`revealFromHandCandidates`' hand, for a behold), less `oid` and
-- any card being cast (CR 601.2a), ahead of the permanents this player controls.
beholdPool :: Zone.Zone -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [ObjectId.ObjectId]
beholdPool cardZone pid oid gs =
  filter (\candidate -> candidate /= oid && not (Game.beingCast gs candidate)) (Game.cardsIn cardZone pid gs)
    <> List.sort (Projection.controls pid gs)

-- CR 118.3: the subtypes of `family` this player may choose for a
-- Behold whose Behold.chosenType asks for one: those under which the pool holds
-- at least `n` objects the criterion admits. Choosing any other leaves the cost
-- unpayable and the cast illegal (CR 601.2h), so it is no option.
--
-- Asked only of the subtypes an object in the pool has: under any other,
-- Filter.HasChosenSubtype admits nothing.
beholdableTypes :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Behold.Behold Keyword.Type.Keyword -> SubtypeFamily.SubtypeFamily -> GameState.GameState -> [Subtype.Type.Subtype]
beholdableTypes slots pid oid behold family gs =
  let viewOf = Projection.viewsOf gs
      worn = Set.filter (Subtype.inFamily family) (foldMap (Filter.subtypes . viewOf) (beholdPool (Behold.cardZone behold) pid oid gs))
      enough subtype = Natural.length (beholdCandidates (Just subtype) (Behold.cardZone behold) slots pid oid (Behold.whichObjects behold) gs) >= Behold.count behold
   in filter enough (Set.toAscList worn)

-- CR 701.4a `n` times over `beholdCandidates`' one pool: the objects this player
-- beholds to pay a Behold or BeholdAndExile component on `oid`, or Nothing where
-- the pool holds fewer than `n`. The pool is read HERE so an earlier component of
-- the same cost that emptied it leaves the component Unpaid.
--
-- DISTINCT: each pick is withheld from the asks after it, so no object is beheld
-- twice -- the scenario cr-701-4a-three-elementals-are-three-objects is the
-- proof. One Prompt.ChooseBehold per object, through Game.chooseAmong, and
-- only while the pool left holds more than the objects still owed; at exactly
-- that many every one is beheld and there is nothing to choose.
--
-- Each is revealed where it is in the hand, conditioned on the ZONE rather than
-- on which half the answer came from, so the two halves cannot disagree.
beholdObjects :: Maybe ObjectId.ObjectId -> Zone.Zone -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> Filter.Type.Filter Keyword.Type.Keyword -> Game.Type.Game (Maybe [ObjectId.ObjectId])
beholdObjects paidFor cardZone slots pid oid n criterion = do
  gs <- State.get
  beheld <- pickDistinct (\decider who -> Prompt.ChooseBehold decider who oid) pid (beholdCandidates Nothing cardZone slots pid oid criterion gs) n
  Foldable.for_ (Maybe.fromMaybe [] beheld) $ \chosen ->
    Monad.when (fmap Object.zone (Game.lookupObject chosen gs) == Just Zone.Hand) (revealPaying paidFor pid chosen)
  pure beheld

-- `n` distinct objects of `pool` for `pid` to pay with, in the order chosen,
-- each asked through `question` over what the earlier picks left; Nothing where
-- the pool holds fewer. A pick is elided only once as many are left as are owed,
-- every remaining answer then taking them all.
pickDistinct :: (Decider.Decider -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Prompt.Prompt ObjectId.ObjectId) -> PlayerId.PlayerId -> [ObjectId.ObjectId] -> Natural.Type.Natural -> Game.Type.Game (Maybe [ObjectId.ObjectId])
pickDistinct question pid pool =
  let go chosen owed
        | owed == 0 = pure (Just (reverse chosen))
        | otherwise = do
            let left = filter (\x -> Foldable.notElem x chosen) pool
            picked <- case compare (Natural.length left) owed of
              LT -> pure Nothing
              EQ -> pure (Maybe.listToMaybe left)
              GT -> Game.chooseAmong question pid left
            maybe (pure Nothing) (\one -> go (one : chosen) (owed - 1)) picked
   in go []

-- CR 701.20a: reveal a card as part of a cost, kept revealed from the
-- announcement until `paidFor`, the spell or ability object paid for, leaves the
-- stack. Nothing where no stack object exists -- a combat toll, a mana ability
-- (CR 605.3b), a CR 116 special action (`payAction`) or CR 118.12's payment at
-- resolution -- and then the reveal is the log entry alone.
revealPaying :: Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
revealPaying paidFor pid card = do
  Event.reveal RevealCause.Ordinary pid card
  case paidFor of
    Just sid -> Event.stampReveal (RevealWindow.WhileOnStack sid) card
    Nothing -> pure ()

-- A Killer Among Us's ruling: what `pid` secretly chose for `oid`,
-- through its last known information (CR 608.2h) for a source the same cost
-- sacrificed; Nothing where another player chose or no secret choice was made.
secretChoiceOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe SecretChoice.SecretChoice
secretChoiceOf pid oid gs = do
  secret <- Event.secretChoiceOf (Game.acquisitionOf oid gs) oid gs
  Monad.guard (SecretChoice.player secret == pid)
  pure secret

-- The cards this player may move to pay a MoveCardsFromGraveyard component:
-- the graveyards the scope names against this player (CR 109.5), each in its own
-- order, narrowed by the criterion. Per-owner by CR 400.3 with CR 108.4, a card
-- in a graveyard having no controller, so a stolen Lamplight Phoenix's "exile
-- it" reaches its owner's graveyard only through a scope naming that player
-- (data/scenarios/'s "stolen Lamplight Phoenix" file proves it). Every other
-- graveyard cost reads `yourGraveyard`.
--
-- Matched through the card's own CR 613 projection, discardCandidates' reading;
-- CR 208.2a's characteristic-defining power rides along at layer 7a
-- (Parun.CostSpec's Everbark Shaman and Frail Exhumation cases). Every member of
-- this pool has a face: CR 111.7 with CR 704.5d makes a token in a graveyard
-- cease to exist, and an ability exists only on the stack (CR 113.7a).
--
-- No `oid` exclusion, unlike discardCandidates above: CR 602.2a leaves an ability
-- activated FROM a graveyard with its source still there, a legal candidate for
-- its own cost unless its criterion's "other" (`Not IsSource`, read against the
-- context's source) excludes it -- Despoiler of Souls' scenario proves that.
-- What this reader itself excludes is the card being CAST (Game.beingCast),
-- which is the exclusion the callers asking BEFORE CR 601.2a's move need and the
-- only one CR 601.2a states -- Loathsome Chimera is not among the cards its own
-- escape cost can exile.
exileCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerScope.PlayerScope -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
exileCandidates slots pid oid scope criterion gs = exileCandidatesGiven (Snapshot.onDemand gs) slots pid oid scope criterion gs

-- The same pool read off a snapshot of `gs` the caller already took.
exileCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> PlayerScope.PlayerScope -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
exileCandidatesGiven board slots pid oid scope criterion gs =
  let context = Projection.framedBy oid gs (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
      offered candidate = not (Game.beingCast gs candidate) && Filter.matches context (Snapshot.views board candidate) criterion
      owners = Maybe.fromMaybe [] (PlayerEffect.playersInScope (Just oid) (Just pid) (Just pid) gs scope)
   in Foldable.concatMap (\owner -> filter offered (Game.cardsIn Zone.Graveyard owner gs)) owners

-- CR 109.5: "your graveyard", the payer's own.
yourGraveyard :: PlayerScope.PlayerScope
yourGraveyard = PlayerScope.Related PlayerRelation.You

-- The objects this player may exile to pay an ExileMaterials component on `oid`:
-- CR 702.167a's "from among permanents you control and\/or cards in your
-- graveyard" as one list, `beholdCandidates`' union with the graveyard where that
-- one reads the hand, and `exileCandidates`' graveyard half verbatim.
--
-- ONE criterion read over both halves, through the same CR 613 projection and a
-- context built the same way on both, which is CR 702.167b's exception to rule
-- 109.2: "creature" admits a creature on the battlefield and a creature card in
-- the graveyard, and the two halves cannot read the criterion differently.
--
-- `oid` IS EXCLUDED from the battlefield half, unlike `exileCandidates`' graveyard
-- pool: rule 702.167a exiles this permanent as part of the same cost, so it is
-- never among its own [materials] -- a payment that took it as a material would
-- leave the MoveThisFrom component nothing to exile.
materialCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
materialCandidates slots pid oid criterion gs =
  materialsAmong (List.sort (Projection.controls pid gs)) slots pid oid criterion gs
    <> exileCandidates slots pid oid yourGraveyard criterion gs

-- Those of these objects meeting an ExileMaterials criterion, `oid` never one.
materialsAmong :: [ObjectId.ObjectId] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
materialsAmong objects slots pid oid criterion gs =
  let context = Projection.framedBy oid gs (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
      viewOf = Projection.viewsOf gs
   in filter (\candidate -> candidate /= oid && Filter.matches context (viewOf candidate) criterion) objects

-- CR 702.167a's [materials] as a list, "a Dinosaur, a Merfolk, a Pirate, and a
-- Vampire": whether these objects meet every criterion, each by a different
-- one. A maximum bipartite matching (Claim.countable), so a changeling answers
-- for one criterion and not four. Each criterion is read over the pools as
-- `materialCandidates` reads the shared one.
materialsMatch :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [Filter.Type.Filter Keyword.Type.Keyword] -> Set.Set ObjectId.ObjectId -> GameState.GameState -> Bool
materialsMatch slots pid oid criteria objects gs =
  Claim.countable (fmap (\criterion -> (Set.intersection objects (Set.fromList (materialCandidates slots pid oid criterion gs)), 1)) criteria)

-- The cards an ExileTopFromGraveyard component takes: the TOP `count` matching
-- cards of this player's graveyard, or Nothing where it holds fewer.
--
-- The LAST of exileCandidates' answer is the top: CR 404.1 puts an arrival on
-- top and Game.insertIntoZone appends, the opposite end from a library. No
-- prompt, and that is CR 404.2 rather than an elision: a graveyard's order is not
-- the player's to change, so "the top three black cards" names exactly three.
-- Unmatched cards between them are skipped, which is the Oracle text: "the top
-- three black cards" are the three topmost black ones. The scenarios under
-- data/scenarios/cost named for Spinning Darkness are the proof.
topExileCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExileTopFromGraveyard.ExileTopFromGraveyard Keyword.Type.Keyword -> GameState.GameState -> Maybe [ObjectId.ObjectId]
topExileCandidates slots pid oid (ExileTopFromGraveyard.MkExileTopFromGraveyard n criterion) gs =
  let top = List.genericTake n (reverse (exileCandidates slots pid oid yourGraveyard criterion gs))
   in if Natural.length top == n then Just top else Nothing

-- The cards a PutExiledIntoGraveyard component may take: every card in exile
-- the criterion admits whose owner is in the payer's range of influence (CR
-- 801.5a, 108.4a), ascending. A face-down card has no characteristics (CR
-- 406.3a), so only a public fact admits one -- its owner, or its link to the
-- source (CR 607.2a).
exiledCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
exiledCandidatesGiven board slots pid oid criterion gs =
  let context = Projection.framedBy oid gs (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
      inRange candidate = Projection.objectInRangeGiven (Snapshot.grants board) pid candidate gs
   in filter (\candidate -> inRange candidate && Filter.matches context (Snapshot.views board candidate) criterion) (Game.cardsInExile gs)

-- CR 406.4's offer to the payer of a PutExiledIntoGraveyard component: each
-- candidate they may look at as itself, and each face-down pile holding a
-- candidate they may not as the whole pile, the draw being over every card in it
-- (Target.pileMembers).
exiledOffer :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [Set.Set ObjectId.ObjectId]
exiledOffer slots pid oid criterion gs =
  ListUtils.nubOrd (fmap (\candidate -> Target.pileOption (Just pid) candidate gs) (exiledCandidatesGiven (Snapshot.onDemand gs) slots pid oid criterion gs))

-- CR 601.2h's random half, asked of a PutExiledIntoGraveyard component: does
-- the payer's offer hold a pile they would draw out of at random (CR 406.4)?
drawsFromPile :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> Bool
drawsFromPile slots pid oid criterion gs =
  Foldable.any (\candidate -> not (Exile.mayChoose (Just pid) candidate gs)) (exiledCandidatesGiven (Snapshot.onDemand gs) slots pid oid criterion gs)

-- CR 701.59a's collect evidence N as the threshold exile it is: the WHOLE
-- graveyard by mana value -- "any number of cards from your graveyard" names no
-- quality, so the trivial predicate is the criterion rather than a stand-in for
-- one. Game.beingCast's exclusion rides along from `exileCandidates`, and is CR
-- 601.2a for the offer paths that ask before the card moves.
evidenceExile :: Natural.Type.Natural -> ExileCardsTotalling.ExileCardsTotalling Keyword.Type.Keyword
evidenceExile n =
  ExileCardsTotalling.MkExileCardsTotalling
    { ExileCardsTotalling.threshold = CostAmount.Fixed n,
      ExileCardsTotalling.comparison = Comparison.AtLeast,
      ExileCardsTotalling.fewest = 0,
      ExileCardsTotalling.tally = CardTally.ManaValue,
      ExileCardsTotalling.whichCards = Filter.Type.And [],
      ExileCardsTotalling.zone = Zone.Graveyard
    }

-- The objects a threshold exile on `oid` may take: the payer's graveyard
-- (`exileCandidates`), or the permanents its criterion admits, Food Chain's
-- pool (`returnCandidates`), each matched as `exileCandidates` matches.
--
-- Unprinted: any other zone, which Parun.Codec.ExileCardsTotalling refuses;
-- it offers nothing here.
totallingCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExileCardsTotalling.ExileCardsTotalling Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
totallingCandidates slots pid oid exile gs = totallingCandidatesGiven (Snapshot.onDemand gs) slots pid oid exile gs

-- The same pool read off a snapshot of `gs` the caller already took.
totallingCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExileCardsTotalling.ExileCardsTotalling Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
totallingCandidatesGiven board slots pid oid exile gs =
  let criterion = ExileCardsTotalling.whichCards exile
   in case ExileCardsTotalling.zone exile of
        Zone.Graveyard -> exileCandidatesGiven board slots pid oid yourGraveyard criterion gs
        Zone.Battlefield -> returnCandidatesGiven board slots pid oid criterion gs
        _ -> []

-- CR 601.2b: the values of X at which a threshold exile comparing against an
-- announced X other than as a floor can change its answer -- every total some
-- subset of its pool reaches, and the one after it -- since payability is then
-- not monotone in X (Fabrication Foundry's exact total). Activatable.gateXs
-- asks at each.
totallingXs :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> [Natural.Type.Natural]
totallingXs pid oid gs cost =
  Set.toAscList
    ( Set.fromList
        ( do
            CostComponent.ExileCardsTotalling exile <- Cost.components cost
            Monad.guard (totalReadsX exile)
            let shares = fmap (\candidate -> tallyShare (ExileCardsTotalling.tally exile) candidate gs) (totallingCandidates Map.empty pid oid exile gs)
            reached <- Set.toList (Set.map Filter.gatheredTotal (Foldable.foldl' (\seen share -> Set.union seen (Set.map (\gathered -> Filter.gather gathered share) seen)) (Set.singleton Filter.nothingGathered) shares))
            Just x <- [Integer.toNatural reached, Integer.toNatural (reached + 1)]
            pure x
        )
    )

-- Does a component's total compare against the announced X other than as a
-- floor, so that payability is not monotone in X (`totallingXs`)?
totalReadsX :: ExileCardsTotalling.ExileCardsTotalling keyword -> Bool
totalReadsX exile =
  ExileCardsTotalling.threshold exile == CostAmount.Announced Binding.variableX && Foldable.notElem (ExileCardsTotalling.comparison exile) [Comparison.AtLeast, Comparison.GreaterThan]

-- Does any component's total (`totalReadsX`)?
costTotalReadsX :: Cost.Cost Keyword.Type.Keyword -> Bool
costTotalReadsX cost =
  Foldable.or
    ( do
        CostComponent.ExileCardsTotalling exile <- Cost.components cost
        pure (totalReadsX exile)
    )

-- CR 118.3: whether some choice out of the pool meets the payload at this
-- threshold (Filter.someSubsetMeets).
totallingPayable :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExileCardsTotalling.ExileCardsTotalling Keyword.Type.Keyword -> Natural.Type.Natural -> GameState.GameState -> Bool
totallingPayable board slots pid oid exile n gs =
  Filter.someSubsetMeets
    (ExileCardsTotalling.comparison exile)
    (toInteger n)
    (ExileCardsTotalling.fewest exile)
    (fmap (tallyShareGiven (ExileCardsTotalling.tally exile) (Snapshot.views board)) (totallingCandidatesGiven board slots pid oid exile gs))

-- CR 202.3's mana value of one card, read off its CR 613 projection.
evidenceValue :: (ObjectId.ObjectId -> Filter.View) -> ObjectId.ObjectId -> Integer
evidenceValue viewOf candidate = Filter.shareTotal [tallyShareGiven CardTally.ManaValue viewOf candidate]

-- One card's share of a tally, read off its CR 613 projection -- `tapPower`'s
-- posture one zone over, and through the same projection `exileCandidates` matches the
-- criterion against, so the pool and the total describe each card the same way.
-- 0 where there is no mana cost to read, CR 202.3a's own answer for mana value.
tallyShare :: CardTally.CardTally -> ObjectId.ObjectId -> GameState.GameState -> TallyShare.TallyShare
tallyShare tally candidate gs = tallyShareGiven tally (Projection.viewsOf gs) candidate

-- The same share read through views the caller already took. CR 202.1 / 107.4:
-- a symbol counts toward a colour once if it is that colour, hybrid and
-- Phyrexian included (ManaSymbolText.symbolsOfColor).
tallyShareGiven :: CardTally.CardTally -> (ObjectId.ObjectId -> Filter.View) -> ObjectId.ObjectId -> TallyShare.TallyShare
tallyShareGiven tally viewOf candidate =
  let view = viewOf candidate
   in case tally of
        CardTally.ManaValue -> TallyShare.Amount (Maybe.fromMaybe 0 (Filter.manaValue view))
        CardTally.ManaSymbolsOf color -> TallyShare.Amount (toInteger (ManaSymbolText.symbolsOfColor color (foldMap ManaCost.unwrap (Filter.manaCost view))))
        CardTally.CardTypes -> TallyShare.Holds (Filter.cardTypes view)

-- CR 601.2h's payment of a threshold exile: the payer chooses WHICH objects and
-- HOW MANY, so this is a prompt, and it is NEVER elided -- TapForTotalPower's
-- posture, whether the answer is forced being a question about subsets.
--
-- Reject-not-repair, Sacrifice's posture: Nothing where the answer strays outside
-- the pool, misses the total or holds too few, or where the threshold is still
-- unannounced. The total is taken over the answer as given, and the
-- candidates are read HERE so an earlier component of the same cost that emptied
-- the pool refuses this one. The exile goes through Event.changeZonesTogether,
-- MoveCardsFromGraveyard's route. Answers the objects chosen and the exile
-- incarnations that arrived.
exileTotalling :: ManaAbilityPerformer.ManaAbilityPerformer -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExileCardsTotalling.ExileCardsTotalling Keyword.Type.Keyword -> Game.Type.Game (Maybe (Set.Set ObjectId.ObjectId, [ObjectId.ObjectId]))
exileTotalling perform slots pid oid exile@(ExileCardsTotalling.MkExileCardsTotalling amount comparison fewest tally _ _) = case amount of
  CostAmount.Announced _ -> pure Nothing
  CostAmount.PlayerCount _ -> pure Nothing
  CostAmount.Fixed n -> do
    gs <- State.get
    let candidates = totallingCandidates slots pid oid exile gs
        decider = Decide.deciderFor pid gs
        shareOf c = tallyShare tally c gs
    chosen <- Game.choose (Prompt.ChooseExilesTotalling decider pid oid tally (fmap (\c -> (c, shareOf c)) candidates) comparison n fewest)
    if Set.isSubsetOf chosen (Set.fromList candidates) && Filter.compares comparison (Filter.shareTotal (fmap shareOf (Set.toAscList chosen))) (toInteger n) && Natural.length chosen >= fewest
      then do
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\c -> (c, Zone.Exile)) (Set.toAscList chosen))
        pure (Just (chosen, foldMap Foldable.toList arrived))
      else pure Nothing

-- CR 607.2a / 607.2q: link the cards `component` put into exile to `oid`, the
-- object whose spell or ability it paid for, when an ability printed on `oid`
-- states it. A spell's (`paidFor` is `oid` only on the casting road) links as
-- printed when the component is one its own card states (printedCastCost), and
-- Event.carryOver hands the link to the permanent the spell becomes; an
-- activated ability's links under that ability's name and the acquisition it
-- froze going on the stack (Game.readingAcquisition's reason); one another
-- object lent is named for its lender (Projection.namedForGranter), so it
-- links to its own pair (CR 607.5). A keyword's substitute links on its own road
-- (linkSubstitutedExiles). Kylox's Voltstrider's scenario proves the activated
-- road, Skyway Robber's and Fear of Abduction's the spell's, and
-- data/scenarios/cost's cr-607-2a and cr-607-2q files what neither links.
--
-- Unprinted: a mana ability's cost, which has no stack object to name its
-- ability, links nothing to a reader of its pile; Parun.AbilitySlotLintSpec's
-- "CR 607.2a no card writes a mana ability whose cost exiles cards beside a
-- reader of their pile" keeps the pairing out of card data.
linkPaidExiles :: PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> [ObjectId.ObjectId] -> Game.Type.Game ()
linkPaidExiles pid paidFor oid component arrived = do
  gs <- State.get
  let link = case paidFor of
        Just paying
          | paying == oid -> if printedCastCost oid component gs then Just (printedLink pid oid) else Nothing
          | Just (Source.OfAbility activated) <- fmap Object.source (Game.lookupObject paying gs) ->
              Just (exileLink pid oid (ActivatedAbility.name (ActivatedAbilitySource.ability activated)) (ActivatedAbilitySource.acquisition activated))
        _ -> Nothing
  Foldable.for_ link (\l -> linkExiles oid l arrived)

-- CR 607.2q: link the cards a keyword's substitutes exiled while casting the
-- spell `oid` to it, as printed, when every substitute that exiles is one a
-- keyword printed on the face cast states (Soulflayer's delve) and not one
-- another object grants (Teval, Arbiter of Virtue's). Told by the keyword that
-- produced the exile, never by the component's shape, which a printed exile cost
-- shares (Skyway Robber's escape); data/scenarios/cast's "the escaped Skyway
-- Robber offers nothing Teval's delve exiled" proves it.
linkSubstitutedExiles :: PlayerId.PlayerId -> Maybe ObjectId.ObjectId -> ObjectId.ObjectId -> [Keyword.Substitute] -> [ObjectId.ObjectId] -> Game.Type.Game ()
linkSubstitutedExiles pid paidFor oid substitutes arrived = do
  gs <- State.get
  let exiling = do
        s@(Keyword.ExileFromGraveyard _) <- substitutes
        pure s
      printed = foldMap (Keyword.manaSubstitutesFor (ManaSymbol.Generic 0) . Map.keysSet . Face.keywords) (faceCast oid gs)
  Monad.when (paidFor == Just oid && not (Foldable.null exiling) && Foldable.all (\x -> Foldable.elem x printed) exiling) (linkExiles oid (printedLink pid oid) arrived)

-- The link an ability printed on the spell `oid` that `pid` pays for makes (CR
-- 607.2q).
printedLink :: PlayerId.PlayerId -> ObjectId.ObjectId -> ExileLink.ExileLink
printedLink pid oid = exileLink pid oid Nothing Acquisition.Own

-- The link `oid` keeps to a card a cost `pid` paid exiled under `ability` (CR
-- 607.2a), `pid` controlling what it paid for (CR 113.8).
exileLink :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> Acquisition.Acquisition -> ExileLink.ExileLink
exileLink pid oid ability acquisition = ExileLink.MkExileLink {ExileLink.source = oid, ExileLink.ability = ability, ExileLink.acquisition = acquisition, ExileLink.chosen = False, ExileLink.controller = Just pid, ExileLink.tokens = Set.empty, ExileLink.copies = Set.empty}

-- File `link` for each of `arrived` still in exile. A new link ends a
-- DurationEvent.SourceExiledCard duration, as Resolve.Common.recordExiledWith's
-- does.
linkExiles :: ObjectId.ObjectId -> ExileLink.ExileLink -> [ObjectId.ObjectId] -> Game.Type.Game ()
linkExiles oid link arrived = do
  gs <- State.get
  let exiled = filter (\x -> Set.member x (GameState.exile gs)) arrived
  Monad.unless (Foldable.null exiled) (State.put (Expiry.sweep (Expiry.ExiledWith oid (ExileLink.controller link)) gs {GameState.exiledWith = Foldable.foldr (\x -> Map.insert x link) (GameState.exiledWith gs) exiled}))

-- CR 607.2q: whether a cost component paid for the spell `oid` is one an ability
-- printed on its card states -- an additional cost, a choice, an alternative
-- cost or a keyword's cost on the face cast (faceCast) -- and not one another
-- object's ability offered (Conspiracy Unraveler's, an evoke Aquatic Subtlety
-- grants). A keyword's substitute is never one: linkSubstitutedExiles decides
-- it. Compared with every amount blanked, since CR 601.2b's announced counts and
-- X are substituted into the component paid; Gorex, the Tombshell's scenario
-- proves it. The printed ones take the spell's text changes (CR 612.1), as the
-- component paid did: a regression fence, no card printing such a cost with a
-- colour or land type word reading what it exiled.
printedCastCost :: ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Bool
printedCastCost oid component gs =
  let keywordCosts = Const.getConst . Children.keywordChildren Children.keywordLeaves {Children.keywordCost = \c -> Const.Const [c]}
      printed face =
        CastingCosts.additionalCosts (Face.castingCosts face)
          <> foldMap (foldMap Cost.components . CostChoice.unwrap) (CastingCosts.additionalCostChoices (Face.castingCosts face))
          <> foldMap (Cost.components . OptionalCost.cost) (CastingCosts.optionalCosts (Face.castingCosts face))
          <> foldMap (Cost.components . AlternativeCost.cost) (CastingCosts.alternativeCosts (Face.castingCosts face))
          <> foldMap (foldMap Cost.components . keywordCosts) (Map.keys (Face.keywords face))
      changes = Projection.textChangesAffecting oid gs
   in Foldable.any (Foldable.elem (withoutAmounts component) . fmap (withoutAmounts . WordSwap.rewriteComponent changes) . printed) (faceCast oid gs)

-- A component with every amount blanked.
withoutAmounts :: CostComponent.CostComponent Keyword.Type.Keyword -> CostComponent.CostComponent Keyword.Type.Keyword
withoutAmounts = Identity.runIdentity . CostAmount.Engine.traverseAmount (const (Identity.Identity (CostAmount.Fixed 0)))

-- The face the spell `oid` was cast as, with its copiable values
-- (Game.castingFaceOf), a stored copy row's among them (Game.lookupLayerOne).
faceCast :: ObjectId.ObjectId -> GameState.GameState -> Maybe (Face.Face Card.Type.Card)
faceCast oid gs = do
  obj <- Game.lookupLayerOne oid gs
  card <- Game.cardOf oid gs
  Game.castingFaceOf obj card <$> Game.faceOf oid gs

-- The permanents this player may tap to pay a TapForTotalPower or TapPermanents
-- component on `oid`: every battlefield object matching the criterion, ascending.
--
-- NOT Replacement.sacrificeCandidates, and the difference is the CONTEXT: that
-- one pre-narrows to `Projection.controls pid` and applies CR 101.2's sacrifice
-- restrictions, where this one carries CR 702.122d's and 702.196b's prohibitions and the source's
-- colours (CR 702.78a). Both read the PAYER as "you" and the permanent
-- whose ability is being paid for as the source -- without it a Vehicle that has
-- already become a creature could crew itself.
--
-- CR 101.2 / 118.3: less every permanent an effect says can't become tapped
-- (Event.tapPermitted), so the gate and the payment both pass it over.
tapCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
tapCandidates slots pid oid criterion gs = tapCandidatesGiven (Snapshot.onDemand gs) slots pid oid criterion gs

-- The same pool read off a snapshot of `gs` the caller already took.
tapCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
tapCandidatesGiven board slots pid oid criterion gs =
  filter (\candidate -> Event.tapPermitted TapCause.OtherTap candidate gs) (criterionPoolGiven board slots pid oid criterion gs)

-- The permanents a TapForTotalPower payment on `oid` may choose: `tapCandidates`
-- for a tap, and for a sacrifice Sacrifice's pool, the matching permanents the
-- payer controls less any CR 101.2 says can't be sacrificed (CR 701.21a).
totalPowerCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> TapForTotalPower.TapForTotalPower Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
totalPowerCandidates slots pid oid payload gs = totalPowerCandidatesGiven (Snapshot.onDemand gs) slots pid oid payload gs

-- The same pool read off a snapshot of `gs` the caller already took.
totalPowerCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> TapForTotalPower.TapForTotalPower Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
totalPowerCandidatesGiven board slots pid oid payload gs =
  let criterion = TapForTotalPower.whichPermanents payload
   in case TapForTotalPower.act payload of
        TotalPowerAct.Tap -> tapCandidatesGiven board slots pid oid criterion gs
        TotalPowerAct.Sacrifice -> Replacement.sacrificeCandidatesGiven board (Just pid) slots pid (Just oid) criterion gs

-- What a TapForTotalPower payment spends of each permanent it chooses: its
-- untapped-ness, or the permanent itself, Sacrifice's axis.
totalPowerAxis :: TotalPowerAct.TotalPowerAct -> ClaimAxis.ClaimAxis
totalPowerAxis act = case act of
  TotalPowerAct.Tap -> ClaimAxis.Tapping
  TotalPowerAct.Sacrifice -> ClaimAxis.Removal Zone.Battlefield

-- Every battlefield object a cost's criterion admits, ascending: the pool
-- `tapCandidatesGiven` narrows, and the one a return reads whole.
criterionPool :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
criterionPool slots pid oid criterion gs = criterionPoolGiven (Snapshot.onDemand gs) slots pid oid criterion gs

-- CR 613.1b / 101.2: `criterionPoolGiven` less what the payer can't gain
-- control of (Guardian Beast), the GainControl cost's pool, so the CR 118.3
-- gate, the claim and the choice ask one question.
controllablePoolGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
controllablePoolGiven board slots pid oid criterion gs =
  let pool = criterionPoolGiven board slots pid oid criterion gs
      barred = ObjectRestriction.uncontrollable pid pool gs
   in filter (\x -> Set.notMember x barred) pool

-- The same pool read off a snapshot of `gs` the caller already took.
criterionPoolGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
criterionPoolGiven board slots pid oid criterion gs = criterionAmongGiven board slots pid oid criterion gs (Set.toList (GameState.battlefield gs))

-- The objects among `pool` a cost's criterion admits, ascending: the
-- battlefield's for `criterionPoolGiven`, the stack's spells for
-- `exilePermanentsCandidatesGiven`.
criterionAmongGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId] -> [ObjectId.ObjectId]
criterionAmongGiven board slots pid oid criterion gs pool =
  let -- CR 702.122d's and 702.196b's prohibitions ride the CONTEXT rather
      -- than narrowing the pool here, and that is what confines each rule to its
      -- keyword's cost: the atom that reads them is written into rule
      -- 702.122a's criterion by Parun.Engine.Keyword's `crew` and into rule
      -- 702.196a's by candidateCostsGiven's `beamedUp`, and by nothing else, so
      -- a TapForTotalPower printed outside a crew ability
      -- (data/cards/synthetic-crewed-battery.json) or a return outside beam me
      -- up (Meloku the Clouded Mirror) never asks and the set is never forced.
      -- Every source-derived field through Projection.framedBy: CR 607.2d's
      -- entry choices for a criterion naming "the chosen type"
      -- (matchesPermanent's reading), and CR 105.2's colours of the spell being
      -- cast for rule 702.78a's criterion.
      context =
        Projection.framedBy
          oid
          gs
          (Projection.contextWithSlots gs (Just pid) (Just oid) slots)
            { Filter.cantPayKeywordCost = Snapshot.cantPayKeywordCost board
            }
      -- CR 801.5a: the payer chooses only among objects in their range of
      -- influence.
      inRange candidate = Projection.objectInRangeGiven (Snapshot.grants board) pid candidate gs
      matches candidate =
        inRange candidate && Filter.matches context (Snapshot.views board candidate) criterion
   in List.sort (filter matches pool)

-- The permanents a TapPermanents component on `oid` may turn: `tapCandidates`'
-- pool for a tap, and for an untap only the tapped ones (CR 701.26b) no effect
-- says can't become untapped (CR 614.17b), UntapThis' two conjuncts read over
-- another permanent.
turnCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> TapPermanents.TapPermanents Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
turnCandidatesGiven board slots pid oid tap gs =
  let criterion = TapPermanents.whichPermanents tap
      untappable candidate =
        fmap Object.tapped (Game.lookupObject candidate gs) == Just TapState.Tapped
          && not (UntapRestriction.cantBecomeUntapped candidate gs)
   in case TapPermanents.becoming tap of
        TapState.Tapped -> tapCandidatesGiven board slots pid oid criterion gs
        TapState.Untapped -> filter untappable (criterionPoolGiven board slots pid oid criterion gs)

-- The axis a TapPermanents component's turning spends.
turnAxis :: TapState.TapState -> ClaimAxis.ClaimAxis
turnAxis becoming = case becoming of
  TapState.Tapped -> ClaimAxis.Tapping
  TapState.Untapped -> ClaimAxis.Untapping

-- The permanents this player may return to hand to pay a ReturnPermanents
-- component on `oid`: `criterionPool` exactly, which is what an alias
-- rather than a second walk says -- both ask which battlefield objects the
-- criterion admits, from the payer's perspective and against `oid` as the
-- source. The NAMES are what differ, so each cost's arm reads the pool under
-- the action it takes.
--
-- NOT narrowed to what the payer controls, `criterionPool`'s reading, and
-- deliberately unlike Replacement.sacrificeCandidates' pool even though
-- `claimOf` puts both on ClaimAxis.Removal Zone.Battlefield: that one narrows
-- because CR 701.21a forbids sacrificing a permanent you don't control, and no
-- rule says the same of returning one -- CR 118.1 asks only that the payer carry
-- out the instruction. Narrowing here would enforce a restriction the CR does
-- not state, so the criterion carries it where a card wants it (Meloku the
-- Clouded Mirror's prints `HeldBy Controller You`, and Drake Familiar's does
-- not, whose ruling takes an opponent's enchantment).
returnCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
returnCandidates = criterionPool

-- The same pool read off a snapshot of `gs` the caller already took.
returnCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
returnCandidatesGiven = criterionPoolGiven

-- The objects an ExilePermanents component on `oid` may exile: Food Chain's
-- permanents (`returnCandidatesGiven`), or the spells its criterion admits on
-- every stack (Game.allStacks), Nivmagus Elemental's pool. A copy of a spell
-- is one (CR 112.1a), and CR 704.5e removes it once exiled; Nivmagus
-- Elemental's copy scenario proves it.
--
-- Unprinted: any other zone, which Parun.Codec.ExilePermanents refuses; it
-- offers nothing here.
exilePermanentsCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> ExilePermanents.ExilePermanents Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
exilePermanentsCandidatesGiven board slots pid oid exile gs =
  let criterion = ExilePermanents.whichPermanents exile
   in case ExilePermanents.zone exile of
        Zone.Battlefield -> returnCandidatesGiven board slots pid oid criterion gs
        Zone.Stack -> criterionAmongGiven board slots pid oid criterion gs (filter (\candidate -> Game.isSpell candidate gs) (Game.allStacks gs))
        _ -> []

-- The permanents a plain counter cost (BlightCost.plain) on `oid` may put its
-- counters on: `criterionPoolGiven` narrowed to the ones that can take that
-- kind, CR 118.3 with CR 101.2 and Suncleanser's ruling, as Blight.payable
-- narrows a blight's. Chosen, not targeted (Sheltering Ancient's ruling), so
-- hexproof and protection do not enter into it.
plainCounterPool :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> ChosenCounters.ChosenCounters Keyword.Type.Keyword -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
plainCounterPool board slots oid chosen pid gs =
  filter (\candidate -> not (CounterRestriction.prohibited CounterAct.Put candidate (ChosenCounters.kind chosen) gs)) (criterionPoolGiven board slots pid oid (ChosenCounters.whichPermanent chosen) gs)

-- The players who may act toward a PlayersAct component, or Nothing where it
-- can't be paid: the players the cost names within the payer's range (CR
-- 801.5a, 801.10), a target slot's among them, and CR 119.7's "a cost that
-- involves having that player gain life can't be paid". CR 121.2b: nor can one
-- having a player draw more cards than an effect lets them; one with too few
-- cards in their library may (CR 121.3a). One the payer chooses (AnyMember) may
-- be any able to; each of them (EachMember) must all be able to, so one who
-- can't makes the whole cost unpayable.
--
-- Implementation-defined: no rule makes a cost of creating a token
-- unpayable, so every offered player may create one; CR 111.5 refuses the
-- token, not the payment.
costActors :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> PlayersActCost.PlayersActCost -> GameState.GameState -> Maybe [PlayerId.PlayerId]
costActors slots pid cost gs =
  let reads' = Players.resolution (\x -> Projection.controllerOf x gs) (\x -> Game.ownerWithLastKnown x gs) (\x -> Just (Projection.viewOfObject x gs)) (\x -> Game.acquisitionOf x gs) slots (Just pid) pid gs
      offered = Maybe.fromMaybe [] (Players.named reads' gs (PlayersActCost.players cost))
      able = case PlayersActCost.action cost of
        PlayerCostAction.GainLife _ -> filter (\player -> not (PlayerEffect.prohibitsGainingLife player gs)) offered
        PlayerCostAction.CreateToken _ -> offered
        PlayerCostAction.DrawCards n -> filter (\player -> not (PlayerEffect.prohibitsMore LimitedAct.Draw n player gs)) offered
      payable = case PlayersActCost.quantifier cost of
        GroupQuantifier.EachMember -> Foldable.length able == Foldable.length offered
        _ -> True
   in if payable && not (Foldable.null able) then Just able else Nothing

-- The permanents this player may unattach to pay an Unattach component on
-- `oid`: `criterionPool` narrowed to the ones attached to something, since CR
-- 701.3d's unattach of an Equipment equipping nothing does nothing and so cannot
-- pay the cost (CR 118.3). Not narrowed to what the payer controls,
-- `returnCandidates`' reading and for its reason.
unattachCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
unattachCandidates slots pid oid criterion gs = unattachCandidatesGiven (Snapshot.onDemand gs) slots pid oid criterion gs

-- The same pool read off a snapshot of `gs` the caller already took.
unattachCandidatesGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
unattachCandidatesGiven board slots pid oid criterion gs =
  filter (\candidate -> Maybe.isJust (Game.lookupObject candidate gs >>= Object.attachedTo)) (criterionPoolGiven board slots pid oid criterion gs)

-- CR 613.1b / 611.2c: one stored layer-2 effect from `source` giving
-- `recipient` the frozen `targets` until `expiry`. CR 302.6 is the caller's, once
-- the action is over (Summoning.checkControlContinuity).
-- Resolve.Common.installControl's write and the GainControl cost's.
storeControl :: ObjectId.ObjectId -> PlayerId.PlayerId -> Expiry.Type.Expiry -> [ObjectId.ObjectId] -> GameState.GameState -> GameState.GameState
storeControl source recipient expiry targets gs =
  let (ts, gs1) = Game.freshTimestamp gs
      eff =
        ContinuousEffect.MkContinuousEffect
          { ContinuousEffect.source = source,
            ContinuousEffect.timestamp = ts,
            ContinuousEffect.expiry = expiry,
            ContinuousEffect.modification = Modification.SetController recipient,
            ContinuousEffect.textBoxes = Nothing,
            ContinuousEffect.affected = Affected.TheseObjects (Set.fromList targets)
          }
   in gs1
        { GameState.stored = (GameState.stored gs1) {StoredEffects.continuousEffects = eff : StoredEffects.continuousEffects (GameState.stored gs1)}
        }

-- The permanents this player may take `n` counters of the kinds `which` reaches
-- off to pay a RemoveCounters component spread FromOne on `oid`:
-- `removalPool` narrowed to the ones CR 118.3 leaves payable, since a
-- permanent carrying fewer than `n` counters cannot have `n` removed. The narrowing is HERE rather than at the
-- prompt so that the gate and the payment ask one question, canPayComponent's
-- posture for every other choosing component.
--
-- NOT narrowed to what the payer controls, `returnCandidates`' reading and for
-- its reason: CR 118.1 asks only that the payer carry out the instruction, so a
-- card that wants the restriction prints it (Zameck Guildmage's criterion carries
-- `HeldBy Controller You`).
counterRemovalCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Natural.Type.Natural -> WhichCounters.WhichCounters Keyword.Type.Keyword -> Maybe PermanentPartner.PermanentPartner -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
counterRemovalCandidates slots pid oid n which partner criterion gs =
  filter (\candidate -> Foldable.sum (removableCounters which candidate gs) >= n) (removalPool slots pid oid partner criterion gs)

-- `counterRemovalCandidates` for a removal spread FROM AMONG the permanents
-- (CounterSpread.FromAmong): every admitted permanent carrying at least one
-- counter `which` reaches, with how many it carries, since CR 118.3 now asks of
-- the total rather than of any one permanent.
spreadRemovalCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> WhichCounters.WhichCounters Keyword.Type.Keyword -> Maybe PermanentPartner.PermanentPartner -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> Map.Map ObjectId.ObjectId Natural.Type.Natural
spreadRemovalCandidates slots pid oid which partner criterion gs =
  fmap Foldable.sum (mixedRemovalCandidates slots pid oid which partner criterion gs)

-- `spreadRemovalCandidates` kept BY KIND, for a cost naming none (CR 122.1:
-- counters of different names are not interchangeable, so which kind comes off
-- is the payer's choice as well as which permanent).
mixedRemovalCandidates :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> WhichCounters.WhichCounters Keyword.Type.Keyword -> Maybe PermanentPartner.PermanentPartner -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> Map.Map ObjectId.ObjectId (Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural)
mixedRemovalCandidates slots pid oid which partner criterion gs =
  Map.filter (not . Map.null) (Map.fromList (fmap (\candidate -> (candidate, removableCounters which candidate gs)) (removalPool slots pid oid partner criterion gs)))

-- The objects a RemoveCounters component's criterion admits: `criterionPool`
-- over the permanents and the cost's partner (CountersFromPermanents.partner).
removalPool :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe PermanentPartner.PermanentPartner -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> [ObjectId.ObjectId]
removalPool slots pid oid partner criterion gs =
  criterionAmongGiven (Snapshot.onDemand gs) slots pid oid criterion gs (Game.permanentsAnd partner gs)

-- The counters of the kinds `which` reaches that can be removed from one object
-- (CR 101.2, 118.3), by kind.
removableCounters :: WhichCounters.WhichCounters Keyword.Type.Keyword -> ObjectId.ObjectId -> GameState.GameState -> Map.Map (CounterKind.CounterKind Keyword.Type.Keyword) Natural.Type.Natural
removableCounters which candidate gs =
  let removable = CounterRestriction.removable gs candidate
   in case which of
        WhichCounters.OfKind kind -> Map.restrictKeys removable (Set.singleton kind)
        WhichCounters.OfAnyKind -> removable

-- The division of `owed` counters that takes them off the candidates in
-- ascending order, emptying each before the next. It is the ONLY division where
-- there is one candidate or the candidates carry exactly `owed` between them,
-- which is where payComponent elides the prompt, and Parun.Engine.Replay's
-- default answer otherwise.
fillInOrder :: (Ord key) => Natural.Type.Natural -> Map.Map key Natural.Type.Natural -> Map.Map key Natural.Type.Natural
fillInOrder owed offered =
  let go left candidates = case candidates of
        [] -> []
        (candidate, carried) : rest
          | left == 0 -> []
          | otherwise -> (candidate, min left carried) : go (left - min left carried) rest
   in Map.fromList (go owed (Map.toAscList offered))

-- Is this division of `owed` counters one the offer allows? Every permanent it
-- names offered and carrying at least what it gives, and the whole adding up to
-- `owed` exactly -- CR 601.2h's "partial payments are not allowed".
dividesRemoval :: Natural.Type.Natural -> Map.Map ObjectId.ObjectId Natural.Type.Natural -> Map.Map ObjectId.ObjectId Natural.Type.Natural -> Bool
dividesRemoval owed offered division = Foldable.sum division == owed && withinOffer offered division

-- `dividesRemoval` for a count the payer chooses (CounterSpread.FromAmongAtLeast):
-- the whole reaching `least` rather than equalling it.
dividesRemovalAtLeast :: Natural.Type.Natural -> Map.Map ObjectId.ObjectId Natural.Type.Natural -> Map.Map ObjectId.ObjectId Natural.Type.Natural -> Bool
dividesRemovalAtLeast least offered division = Foldable.sum division >= least && withinOffer offered division

-- Every permanent a division names is offered and carries at least what the
-- division takes off it.
withinOffer :: (Ord key) => Map.Map key Natural.Type.Natural -> Map.Map key Natural.Type.Natural -> Bool
withinOffer offered = Foldable.and . Map.mapWithKey (\candidate taken -> taken <= Map.findWithDefault 0 candidate offered)

-- A division by permanent (or player) AND kind, flattened to one key per pair so that
-- `fillInOrder` and `withinOffer` read it as they read a one-kind division.
flattenMixed :: (Ord holder, Ord kind) => Map.Map holder (Map.Map kind Natural.Type.Natural) -> Map.Map (holder, kind) Natural.Type.Natural
flattenMixed division =
  Map.fromList
    ( do
        (candidate, kinds) <- Map.toList division
        (kind, taken) <- Map.toList kinds
        Monad.guard (taken > 0)
        pure ((candidate, kind), taken)
    )

-- `flattenMixed`'s inverse.
unflattenMixed :: (Ord holder, Ord kind) => Map.Map (holder, kind) Natural.Type.Natural -> Map.Map holder (Map.Map kind Natural.Type.Natural)
unflattenMixed flat =
  Map.fromListWith
    Map.union
    ( do
        ((candidate, kind), taken) <- Map.toList flat
        Monad.guard (taken > 0)
        pure (candidate, Map.singleton kind taken)
    )

-- The division of a mixed removal the rules leave no choice in, where there is
-- one: every counter offered where they number exactly `owed`, or `owed` of the
-- one kind on the one permanent offered (under a spread FromOne, the one
-- permanent alone); under a ceiling (FromAmongAtMost), nothing where nothing is
-- offered or the ceiling is zero. Parun.Engine.Replay's default answer is
-- `fillMixedInOrder`.
onlyMixedDivision :: (Ord holder, Ord kind) => CounterSpread.CounterSpread -> Natural.Type.Natural -> Map.Map holder (Map.Map kind Natural.Type.Natural) -> Maybe (Map.Map holder (Map.Map kind Natural.Type.Natural))
onlyMixedDivision spread owed offered =
  let flat = flattenMixed offered
      exact
        | Foldable.sum flat == owed = Just offered
        | Map.size flat <= 1 = Just (fillMixedInOrder spread owed offered)
        | otherwise = Nothing
   in case spread of
        CounterSpread.FromAmongAtLeast
          | Foldable.sum flat == owed -> Just offered
          | otherwise -> Nothing
        CounterSpread.FromAmongAtMost
          | owed == 0 || Map.null flat -> Just Map.empty
          | otherwise -> Nothing
        CounterSpread.FromAmong -> exact
        CounterSpread.FromOne -> exact

-- `fillInOrder` for a division by permanent and kind; under a spread FromOne,
-- off the first permanent offered alone, and under a ceiling, nothing, the
-- answer Prompt.ChooseCounterRemovalUpTo defaults to.
fillMixedInOrder :: (Ord holder, Ord kind) => CounterSpread.CounterSpread -> Natural.Type.Natural -> Map.Map holder (Map.Map kind Natural.Type.Natural) -> Map.Map holder (Map.Map kind Natural.Type.Natural)
fillMixedInOrder spread owed offered =
  let from = case spread of
        CounterSpread.FromOne -> Map.take 1 offered
        CounterSpread.FromAmong -> offered
        CounterSpread.FromAmongAtLeast -> offered
        CounterSpread.FromAmongAtMost -> Map.empty
   in unflattenMixed (fillInOrder owed (flattenMixed from))

-- Is this division by permanent and kind one the offer allows? Every pair it
-- names offered and carrying what it takes, the whole `owed` exactly (at least
-- `owed` under FromAmongAtLeast, at most under FromAmongAtMost), and under
-- FromOne off a single permanent.
dividesMixedRemoval :: (Ord holder, Ord kind) => CounterSpread.CounterSpread -> Natural.Type.Natural -> Map.Map holder (Map.Map kind Natural.Type.Natural) -> Map.Map holder (Map.Map kind Natural.Type.Natural) -> Bool
dividesMixedRemoval spread owed offered division =
  let flat = flattenMixed division
   in withinOffer (flattenMixed offered) flat && case spread of
        CounterSpread.FromOne -> Foldable.sum flat == owed && Set.size (Set.map fst (Map.keysSet flat)) <= 1
        CounterSpread.FromAmong -> Foldable.sum flat == owed
        CounterSpread.FromAmongAtLeast -> Foldable.sum flat >= owed
        CounterSpread.FromAmongAtMost -> Foldable.sum flat <= owed

-- The power a candidate contributes to CR 702.122a's total. Zero for a permanent
-- with no power at all, which after CR 208.3 is every noncreature one.
--
-- Raised by the candidate's Modification.TapsCounting offsets and multipliers
-- for the keyword whose cost this is, where `oid`, the permanent the cost is
-- on, matches the grant's filter (Deathless Pilot, Sulu, Heroic Helmsman),
-- through Parun.Engine.Keyword.tapsCounted, and by none for a cost printed
-- outside a keyword. The scenario
-- `deathless-pilot-crews-a-crew-4-vehicle-alone-where-a-bear-of-its-power-cannot`
-- proves it.
--
-- Replaced by its toughness where a TapsCounting substitution names that
-- keyword (Interface Ace), proved by the scenario
-- `interface-ace-crews-and-saddles-using-its-toughness-untapping-once`. The
-- offsets then go unread
-- (docs/decisions/whether-a-crew-power-offset-raises-a-toughness-crewer.md).
tapPower :: Maybe TapKeyword.TapKeyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Integer
tapPower keyword = tapPowerGiven keyword Map.empty

-- The same power read off a board the caller already projected.
tapPowerGiven :: Maybe TapKeyword.TapKeyword -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> ObjectId.ObjectId -> ObjectId.ObjectId -> GameState.GameState -> Integer
tapPowerGiven keyword pcs pid oid candidate gs =
  let pc = Projection.projectGiven pcs candidate gs
      paying = Filter.matches (Projection.contextWithSlots gs (Just pid) (Just candidate) Map.empty) (Projection.viewsOf gs oid)
      counts = foldMap (\k -> Keyword.tapCountsOn paying k (PC.tapCounts pc)) keyword
   in Maybe.fromMaybe 0 (Keyword.tapsCounted counts (PC.power pc) (PC.toughness pc))

-- A cost candidate's values of a trait, off its projection -- so a changeling
-- holds every creature type (CR 702.73a) and a land type none.
--
-- Bind the partial application outside a loop, as Projection.viewsOf's.
sharedValuesOf :: Trait.Trait -> GameState.GameState -> ObjectId.ObjectId -> Set.Set DifferingValue.DifferingValue
sharedValuesOf trait gs =
  let viewOf = Projection.viewsOf gs
   in Filter.traitValues trait . viewOf

-- Do these objects hold one value of the trait in common (CR 205.3m, 201.2a)?
-- False for none at all, since no value is held; True where no trait is asked.
sharesOne :: Maybe Trait.Trait -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
sharesOne sharing chosen gs = case sharing of
  Nothing -> True
  Just trait -> case fmap (sharedValuesOf trait gs) chosen of
    [] -> False
    first : rest -> not (Set.null (Foldable.foldl' Set.intersection first rest))

-- The most of these candidates a cost may take together: every one where no
-- trait is asked, else the largest group holding one value in common,
-- Parun.Engine.Count's MostSharing over cost candidates.
sharingCount :: Maybe Trait.Trait -> [ObjectId.ObjectId] -> GameState.GameState -> Natural.Type.Natural
sharingCount sharing candidates gs = case sharing of
  Nothing -> Natural.length candidates
  Just trait ->
    let valuesOf = sharedValuesOf trait gs
     in Foldable.foldl'
          max
          0
          ( Map.fromListWith
              (+)
              ( do
                  candidate <- candidates
                  value <- Set.toList (valuesOf candidate)
                  pure (value, 1)
              )
          )

-- Do no two of these objects share a value on any of these axes (CR 201.2b)?
-- False where one holds none to compare, a nameless object among them; True
-- where no axis is asked.
allApart :: Set.Set DifferentIn.DifferentIn -> [ObjectId.ObjectId] -> GameState.GameState -> Bool
allApart axes chosen gs = maybe False Target.keptApart (traverse (Target.objectDiffering axes gs) chosen)

-- The most of these candidates a cost may take with no two sharing a value on
-- any of these axes: every one where no axis is asked.
apartCount :: Set.Set DifferentIn.DifferentIn -> [ObjectId.ObjectId] -> GameState.GameState -> Natural.Type.Natural
apartCount axes candidates gs
  | Set.null axes = Natural.length candidates
  | otherwise = Target.mostApart (Maybe.mapMaybe (Target.objectDiffering axes gs) candidates)

-- The candidates a selection of `n` sharing one value can include: every one
-- where no trait is asked, else those holding a value at least `n` of them
-- hold -- Jötun Grunt's cards in the graveyards holding two.
sharingAtLeast :: Maybe Trait.Trait -> Natural.Type.Natural -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
sharingAtLeast sharing n candidates gs = case sharing of
  Nothing -> candidates
  Just trait ->
    let valuesOf = sharedValuesOf trait gs
        tally = Map.fromListWith (+) (fmap (\value -> (value, 1 :: Natural.Type.Natural)) (foldMap (Set.toList . valuesOf) candidates))
     in filter (Foldable.any (\value -> Map.findWithDefault 0 value tally >= n) . valuesOf) candidates

-- CR 701.26a: tap one permanent, through Parun.Engine.Event's funnel so that
-- paying a tap cost is a becomes-tapped event like any other route. Shared by
-- every component that taps -- see payComponent's TapThis arm -- which is what
-- gave all of them the event for one call. The payer is the tapper.
tapObject :: PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game ()
tapObject = Event.tap TapCause.OtherTap

-- CR 602.2b: what paying for an activation of this non-mana ability is, asked
-- by every step below that prices or pays it.
activatingSubject :: ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> ManaNarrowing.ManaNarrowing -> PaymentSubject.PaymentSubject
activatingSubject srcId ability =
  PaymentSubject.Activating srcId AbilityKind.NonManaAbility (ActivatedAbility.name ability) (ActivatedAbility.keyword ability)

-- CR 601.2b through CR 602.2b: `announce` for a non-mana ability's activation
-- cost, CR 601.2f's `gathered` components on it and `x` the X announced, which
-- the ability's "spend only" clause may confine (`confineX`). Shared by the road
-- through the stack (Parun.Engine.Activate) and the one that skips it
-- (Parun.Engine.Resolve.Effect.activateWhileRolling), as payNonManaActivation is.
announceNonManaActivation :: ManaNarrowing.ManaNarrowing -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> CostAdjustments.CostAdjustments -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword)
announceNonManaActivation paying x pid srcId ability gathered gs cost = do
  let totalled = plusComponents gathered cost
  (announced, _, _) <- announce (activatingSubject srcId ability paying) ManaSpending.AsProduced pid srcId (substitutedManas (statedSubstitutions (Cost.components totalled) Map.empty pid srcId gs) (fmap (fmap snd) (resolvedTotals (ManaNarrowing.onX paying) x gathered))) totalled
  pure announced

-- CR 601.2g/h through CR 602.2b: `paySubstituting` for a non-mana ability's
-- activation. `before` is the state an unpaid cost reverses to (CR 734.1),
-- `onStack` the ability object where there is one, `stated` the cost before CR
-- 601.2f and `charged` the cost after it.
payNonManaActivation :: (GameState.GameState -> Bool) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> Maybe ObjectId.ObjectId -> ManaNarrowing.ManaNarrowing -> PlayerId.PlayerId -> ObjectId.ObjectId -> ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Payment.Payment, Maybe ManaPayment.ManaPayment)
payNonManaActivation refused perform before onStack paying pid srcId ability stated charged = do
  (payment, _, manaPayment) <- paySubstituting refused perform before [] PaymentMoment.OutsideResolution (activatingSubject srcId ability paying) onStack ManaSpending.AsProduced pid srcId (announceSubstitutions statedSubstitutions pid srcId) (substitutesOffered statedSubstitutions pid srcId charged) Set.empty (addedPast stated) charged
  pure (payment, manaPayment)

-- What this component SPENDS out of a pool of objects: which resource it draws
-- on (Parun.Types.ClaimAxis), which objects are in that pool, and how many it
-- claims. Nothing for a component that spends no object.
--
-- TAPPING IS NOT A REMOVAL, a rules fact rather than a scope cut: a tapped
-- permanent is still on the battlefield (CR 110.5, CR 701.26a), so keying its
-- claim as a Removal from Zone.Battlefield would merge it with Sacrifice's pool
-- and REFUSE costs the rules allow. What it spends is UNTAPPED-ness, CR 118.3's
-- own example of scarcity, hence ClaimAxis.Tapping.
--
-- The ZONE alone keys a Removal soundly even though a hand and a graveyard are
-- per-player (CR 400.3, CR 108.4): every such claim below is on `pid`'s own copy,
-- or, for MoveCardsFromGraveyard's other graveyards (Jötun Grunt), on objects no
-- other pool holds.
-- A `*This` arm whose component `canPayComponent` refuses answers an EMPTY pool
-- rather than Nothing.
--
-- Every pool is read against `slots`, canPayComponent's reading and for its
-- reason: CR 601.2c's bindings where the caller has them, and the empty map
-- where no announcement is behind the payment at all.
--
-- EXHAUSTIVE with no wildcard, this module's posture, and -Werror makes it.
claimOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Maybe Claim.Type.Claim
claimOf slots pid oid component gs = claimOfGiven (Snapshot.onDemand gs) slots pid oid component gs

-- The same claim read off a snapshot of `gs` the caller already took.
claimOfGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Maybe Claim.Type.Claim
claimOfGiven board slots pid oid component gs =
  let claim a p n = Just (Claim.Type.MkClaim {Claim.Type.axis = a, Claim.Type.pool = p, Claim.Type.count = n, Claim.Type.selection = Nothing})
      -- One selection of `n` candidates kept together by `selection`, out of
      -- the candidates holding values; the values read once each.
      grouped a selection n valuesOf candidates =
        let values = Map.fromList (Maybe.mapMaybe (\candidate -> fmap ((,) candidate) (valuesOf candidate)) candidates)
         in Just (Claim.Type.MkClaim {Claim.Type.axis = a, Claim.Type.pool = Map.keysSet values, Claim.Type.count = 1, Claim.Type.selection = Just (selection n values)})
      -- One selection of `candidates` whose amounts reach `needed`.
      reaching a needed amountOf candidates =
        Just
          ( Claim.Type.MkClaim
              { Claim.Type.axis = a,
                Claim.Type.pool = Set.fromList candidates,
                Claim.Type.count = 1,
                Claim.Type.selection = Just (Selection.Reaching (Threshold.MkThreshold {Threshold.total = needed, Threshold.amounts = Map.fromList (fmap (\candidate -> (candidate, amountOf candidate)) candidates)}))
              }
          )
      -- A `*This` arm's pool: the object itself where `canPayComponent` pays the
      -- component, so the two agree by construction.
      itself = if canPayComponentGiven board slots pid oid component gs then Set.singleton oid else Set.empty
   in case component of
        -- CR 701.21a: the permanents this player controls that match the criterion.
        -- Where they must have different names (CR 201.2b), one selection of
        -- `n` kept apart, so a mana source sacrificed for the mana cannot also
        -- be the group's third name (CR 118.3).
        CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed n)) criterion axes) ->
          let candidates = Replacement.sacrificeCandidatesGiven board (Just pid) slots pid (Just oid) criterion gs
           in if Set.null axes
                then claim (ClaimAxis.Removal Zone.Battlefield) (Set.fromList candidates) n
                else grouped (ClaimAxis.Removal Zone.Battlefield) Selection.KeptApart n (Target.objectDiffering axes gs) candidates
        -- Nothing until CR 601.2b fixes the count.
        CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly _) _ _) -> Nothing
        -- Nothing, the whole-hand discard's reason below: every matching
        -- permanent, none included, so it spends nothing another component
        -- could run short of. A FENCE: Soulblast states no other component
        -- drawing on the battlefield.
        CostComponent.Sacrifice (Sacrifice.MkSacrifice ObjectCount.Every _ _) -> Nothing
        CostComponent.SacrificeThis -> claim (ClaimAxis.Removal Zone.Battlefield) itself 1
        -- The same battlefield pool SacrificeThis draws on -- a permanent returned to
        -- hand is as gone from the battlefield as one sacrificed.
        --
        -- On the Removal axis, so Ovinomancer's {T} beside it claims another:
        -- ovinomancer-returns-itself-to-destroy-a-creature-whose-controller-gets-a-sheep
        -- proves it.
        CostComponent.ReturnThis -> claim (ClaimAxis.Removal Zone.Battlefield) itself 1
        -- One selection of `n` holding a value in common where the cards must share
        -- one (CR 201.2a), TapPermanents' grouping below. Redundant with
        -- canPayComponent's arm while no cost states a second hand component beside
        -- it, Sphinx of the Chimes's scenarios staying green with this one relaxed.
        --
        -- Where they must have different names (CR 201.2b), one selection of `n`
        -- kept apart, Sacrifice's grouping above, so a card exiled from the hand
        -- for the mana cannot also be the third name: the scenario
        -- ormos-archive-keeper-cannot-discard-the-card-that-pays-its-mana.
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed n)) criterion _ sharing axes) ->
          let candidates = discardCandidates slots pid oid criterion gs
           in case sharing of
                Just trait -> grouped (ClaimAxis.Removal Zone.Hand) Selection.SharingOne n (Just . sharedValuesOf trait gs) candidates
                Nothing | not (Set.null axes) -> grouped (ClaimAxis.Removal Zone.Hand) Selection.KeptApart n (Target.objectDiffering axes gs) candidates
                Nothing -> claim (ClaimAxis.Removal Zone.Hand) (Set.fromList candidates) n
        -- Nothing until CR 601.2b fixes the count, Sacrifice's posture.
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly _) _ _ _ _) -> Nothing
        -- Nothing: a whole-hand discard is paid by whatever the hand
        -- holds, an empty one included, so it spends nothing another component
        -- could run short of. A FENCE: Slate of Ancestry states no other
        -- component drawing on the hand.
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every _ _ _ _) -> Nothing
        CostComponent.DiscardThis _ -> claim (ClaimAxis.Removal Zone.Hand) itself 1
        -- Nothing, RevealCardsFromHand's reason below: CR 701.20b leaves the card
        -- in the hand, so nothing leaves any pool.
        CostComponent.RevealThis -> Nothing
        -- The same hand pool the two arms above claim, and on the same axis: what the
        -- payment spends is a card leaving the hand, and the battlefield end adds a
        -- permanent rather than competing for one. A FENCE and not proven behaviour --
        -- every printing of this cost is a CR 118.12 offer, which `repeatsOf` never
        -- measures, so no board separates this from any other axis.
        CostComponent.PutCardFromHandOntoBattlefield criterion ->
          claim (ClaimAxis.Removal Zone.Hand) (Set.fromList (putOntoBattlefieldCandidates slots pid oid criterion gs)) 1
        -- The same hand pool and the same axis: CR 406.2's exile, or a move to a library, spends a card leaving
        -- the hand exactly as a discard does. LOAD-BEARING and not a fence -- Cadaverous
        -- Bloom's cost has no mana part, so `repeatsOf` reads this claim to decide how
        -- many times the ability can be activated, which is the hand's size.
        --
        -- The pool excludes the card being CAST as well as the object the cost is on
        -- (Game.beingCast), so a spell being offered is not fuel for the source that would
        -- pay for it: CR 601.2a has it on the stack by the time CR 601.2h pays.
        CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand (CostAmount.Fixed n) criterion _) ->
          claim (ClaimAxis.Removal Zone.Hand) (Set.fromList (moveFromHandCandidates slots pid oid criterion gs)) n
        -- Nothing until CR 601.2b fixes the count, Sacrifice's arm.
        CostComponent.MoveCardsFromHand _ -> Nothing
        -- One selection of `n` sharing an owner where they come from a single
        -- graveyard (CR 400.3), DiscardCards' grouping: two of Jötun Grunt's
        -- repetitions cannot both draw on a graveyard holding three cards.
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed n)) criterion _ scope sharing) ->
          let candidates = exileCandidatesGiven board slots pid oid scope criterion gs
           in case sharing of
                Just trait -> grouped (ClaimAxis.Removal Zone.Graveyard) Selection.SharingOne n (Just . sharedValuesOf trait gs) candidates
                Nothing -> claim (ClaimAxis.Removal Zone.Graveyard) (Set.fromList candidates) n
        -- Nothing until CR 601.2b fixes the count, Sacrifice's arm.
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly _) _ _ _ _) -> Nothing
        -- Nothing: a whole-graveyard exile is paid by whatever the graveyards
        -- hold, an empty one included (Grip of Amnesia's 2004-10-04 ruling),
        -- DiscardCards' whole-hand reason above. A FENCE: Grip of Amnesia states
        -- no other component drawing on the graveyard.
        CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard ObjectCount.Every _ _ _ _) -> Nothing
        -- The same pool and the same axis, as ONE selection reaching the
        -- threshold rather than the component's number of cards: the number is a
        -- THRESHOLD on the cards' total tally, so which cards a payment exiles is
        -- not settled until the payer picks them. TapForTotalPower's arm below and
        -- for its reason. A threshold of 0 is paid by the empty set and claims
        -- nothing.
        --
        -- Any other comparison or a fewest claims what every answer must hold,
        -- a NECESSARY condition: Fabrication Foundry's exact X reaches X, and
        -- "one or more" takes one. canPayComponent asks the exact question.
        CostComponent.ExileCardsTotalling exile@(ExileCardsTotalling.MkExileCardsTotalling (CostAmount.Fixed n) comparison fewest tally _ zone) ->
          let pool = totallingCandidatesGiven board slots pid oid exile gs
              shareOf = tallyShareGiven tally (Snapshot.views board)
              amountOf candidate = Filter.shareTotal [shareOf candidate]
              typesOf candidate = case shareOf candidate of
                TallyShare.Amount _ -> Nothing
                TallyShare.Holds types -> Just types
              needed = case comparison of
                Comparison.AtLeast -> toInteger n
                Comparison.Exactly -> toInteger n
                Comparison.GreaterThan -> toInteger n + 1
                Comparison.AtMost -> 0
                Comparison.LessThan -> 0
           in if needed > 0
                then case tally of
                  CardTally.ManaValue -> reaching (ClaimAxis.Removal zone) needed amountOf pool
                  CardTally.ManaSymbolsOf _ -> reaching (ClaimAxis.Removal zone) needed amountOf pool
                  -- CR 205.2a: card types together, not an amount each.
                  CardTally.CardTypes -> grouped (ClaimAxis.Removal zone) Selection.Covering (Integer.toNaturalSaturating needed) typesOf pool
                else
                  if fewest > 0
                    then claim (ClaimAxis.Removal zone) (Set.fromList pool) fewest
                    else Nothing
        -- Nothing until CR 601.2b fixes the threshold, Sacrifice's arm.
        CostComponent.ExileCardsTotalling _ -> Nothing
        -- The arm above over CR 701.59a's whole graveyard by mana value.
        CostComponent.CollectEvidence _ (CostAmount.Fixed n) -> claimOfGiven board slots pid oid (CostComponent.ExileCardsTotalling (evidenceExile n)) gs
        -- Nothing until CR 107.3f fixes the amount, Sacrifice's arm.
        CostComponent.CollectEvidence {} -> Nothing
        -- The Fixed arm above at the amount these slots fix (fixComputed).
        CostComponent.CollectEvidenceOfTargets -> claimOfGiven board slots pid oid (fixComputed slots gs component) gs
        -- A pool of exactly the cards CR 404.2's order picked, or none.
        CostComponent.ExileTopFromGraveyard exile ->
          claim (ClaimAxis.Removal Zone.Graveyard) (Set.fromList (Maybe.fromMaybe [] (topExileCandidates slots pid oid exile gs))) (ExileTopFromGraveyard.count exile)
        -- Every exiled card the criterion admits, a face-down one included: CR
        -- 406.4 reaches it through its pile, so it is a card the payment can spend.
        CostComponent.PutExiledIntoGraveyard criterion ->
          claim (ClaimAxis.Removal Zone.Exile) (Set.fromList (exiledCandidatesGiven board slots pid oid criterion gs)) 1
        CostComponent.MoveThisFrom move -> claim (ClaimAxis.Removal (MoveThisFrom.zone move)) itself 1
        -- CR 701.17a and CR 406.2 spend cards out of the paying player's own
        -- library, so the pool is that library and the count is how many the move
        -- takes -- the ZONE keying a Removal soundly for the header's reason. What it
        -- buys is two moves of one cost needing two cards rather than one, which
        -- Hall's condition then asks; a FENCE, no card in `data/cards/` moving the
        -- top of its library twice in one cost.
        CostComponent.MoveTopOfLibrary move ->
          claim (ClaimAxis.Removal Zone.Library) (Set.fromList (Game.cardsIn Zone.Library pid gs)) (MoveTopOfLibrary.count move)
        -- CR 701.20b removes nothing: the cards stay where they were.
        CostComponent.RevealTopOfLibrary _ -> Nothing
        CostComponent.DrawCard -> Nothing
        CostComponent.RevealSecretChoice -> Nothing
        -- CR 107.5: {T} spends exactly the untapped-ness the TapPermanents arm below
        -- claims, so it is the same axis, on a pool of one.
        CostComponent.TapThis -> claim ClaimAxis.Tapping itself 1
        -- Nothing: CR 107.6's {Q} spends TAPPED-ness, a third axis, and names the
        -- object the cost is on, so two such claims come from one cost carrying {Q}
        -- twice or from two mana abilities of one permanent that a board takes
        -- together (Mana.sourceOptions). data/cards/ prints neither.
        CostComponent.UntapThis -> Nothing
        -- Nothing: CR 701.43b lets an exerted permanent be exerted again, so the
        -- exert spends nothing another claim could run short of.
        CostComponent.ExertThis -> Nothing
        -- ONE selection of candidates whose powers reach the threshold, and
        -- deliberately not the Natural as a count: that number is a THRESHOLD on an
        -- aggregate rather than a count of objects, so which permanents a payment
        -- taps is not settled until the payer picks them, and only some of them add
        -- up (Parun.Engine.Claim.assignable); a threshold of 0 is paid by the empty
        -- set, taps nothing and claims nothing. Synthetic Muster
        -- Dynamo beside a Heritage Druid is the board a count of objects got wrong
        -- (scenario mana/cr-601-2g-the-dynamo-beside-a-heritage-druid-is-one-activation).
        -- Dividing the pool is still the wrong direction for `repeatsOf`, which is
        -- why `uncountedCeiling` counts this component's repeats itself.
        --
        -- The pool is tapCandidates', TapPermanents' below: tapped candidates included,
        -- the same permissive reading and for its reason. CR 702.122a's own criterion
        -- excludes them (Parun.Engine.Keyword's crew), so a crew cost's pool is the
        -- untapped creatures exactly. A sacrifice's pool and axis are Sacrifice's
        -- above (`totalPowerCandidatesGiven`, `totalPowerAxis`).
        CostComponent.TapForTotalPower payload@(TapForTotalPower.MkTapForTotalPower threshold _ keyword act)
          | threshold > 0 -> reaching (totalPowerAxis act) (toInteger threshold) (\candidate -> tapPowerGiven keyword (Snapshot.projected board) pid oid candidate gs) (totalPowerCandidatesGiven board slots pid oid payload gs)
          | otherwise -> Nothing
        -- CR 601.2f's "tapping permanents", on the TAPPING axis rather than a zone's,
        -- for the header's reason. ManaSpec's "a creature tapped for mana can still be
        -- sacrificed" is the case that proves the axes stay apart.
        --
        -- The pool is every candidate the criterion admits, tapped ones included --
        -- the PERMISSIVE reading where a criterion omits "untapped". `repeatsOf`
        -- divides this pool, so such a criterion UNDERSTATES how often the cost can
        -- be paid rather than overstating it: an already-tapped candidate spends no
        -- untapped-ness and so is payable again, where dividing counts it once.
        -- Every criterion in the tree writes "untapped" anyway, printed
        -- (Heritage Druid, Springleaf Drum) and minted alike
        -- (Parun.Engine.Keyword's conspire and station), so the division is exact
        -- for all of them.
        --
        -- Where the component asks for a shared value (CR 205.3m), one
        -- selection of `n` holding one, so a mana creature tapped for the mana
        -- cannot also be one of the group (CR 118.3).
        --
        -- An untap spends TAPPED-ness instead, on ClaimAxis.Untapping, out of a
        -- pool `turnCandidatesGiven` confines to tapped permanents.
        CostComponent.TapPermanents tap@(TapPermanents.MkTapPermanents (CostAmount.Fixed n) _ sharing becoming) ->
          let candidates = turnCandidatesGiven board slots pid oid tap gs
           in case sharing of
                Just trait -> grouped (turnAxis becoming) Selection.SharingOne n (Just . sharedValuesOf trait gs) candidates
                Nothing -> claim (turnAxis becoming) (Set.fromList candidates) n
        -- Nothing until CR 601.2b fixes the count, Sacrifice's arm.
        CostComponent.TapPermanents _ -> Nothing
        -- The battlefield pool SacrificeThis and ReturnThis draw on, on their axis
        -- and not the tapping one: a permanent returned to hand is as gone from the
        -- battlefield as one sacrificed, so a cost that returns and a cost that
        -- sacrifices compete for the same objects.
        --
        -- Proven against the mana half, which taps: keying it ClaimAxis.Tapping
        -- reddens the scenario
        -- cr-601-2b-infernal-harvest-pays-with-three-untapped-swamps-then-returns-them-all,
        -- offering X up to 1 where the Swamps that pay {1}{B} are still there to
        -- return (CR 601.2g precedes 601.2h).
        CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents (CostAmount.Fixed n) criterion) ->
          claim (ClaimAxis.Removal Zone.Battlefield) (Set.fromList (returnCandidatesGiven board slots pid oid criterion gs)) n
        -- Nothing until CR 601.2b fixes the count, Sacrifice's arm.
        CostComponent.ReturnPermanents _ -> Nothing
        -- CR 406.2's exile out of the same pool, ReturnPermanents' reading, or
        -- out of the stack's spells on that zone's axis. A FENCE for the
        -- stack: Nivmagus Elemental's cost states one object-claiming component.
        CostComponent.ExilePermanents exile@(ExilePermanents.MkExilePermanents n _ zone) ->
          claim (ClaimAxis.Removal zone) (Set.fromList (exilePermanentsCandidatesGiven board slots pid oid exile gs)) n
        -- Its own axis: CR 701.3d leaves the permanent on the battlefield, so a
        -- removal paid after it still finds it, but a second unattach does not.
        -- One a mana ability takes first is gone (Mana.keepings), which the
        -- scenario
        -- captain-america-first-avenger-is-not-offered-when-its-mana-takes-his-only-equipment
        -- proves.
        -- A FENCE: Toralf's Hammer's cost states one object-claiming component.
        CostComponent.Unattach criterion ->
          claim ClaimAxis.Unattaching (Set.fromList (unattachCandidatesGiven board slots pid oid criterion gs)) 1
        CostComponent.PayLife _ -> Nothing
        CostComponent.PayComputedLife _ -> Nothing
        CostComponent.PayEnergy _ -> Nothing
        CostComponent.AddLoyaltyToThis _ -> Nothing
        CostComponent.RemoveLoyaltyFromThis _ -> Nothing
        -- Nothing: CR 122.1's counter is a marker rather than an object, so no object
        -- leaves any pool -- the two arms either side of this one, for their reason. A
        -- FENCE: `repeatsOf` counts them through `counterClaimsOf`.
        CostComponent.RemoveCountersFromThis _ -> Nothing
        -- Nothing, the arm above's rule 122.1 reason, though this one DOES pick
        -- an object out of a pool: what it spends is the counters on that
        -- object, which are markers rather than objects, so no pool shrinks --
        -- the Blight arm below's shape.
        CostComponent.RemoveCounters {} -> Nothing
        CostComponent.PutCountersOnThis _ -> Nothing
        CostComponent.PutCountersOnPayer _ -> Nothing
        -- Nothing, though this one DOES pick an object out of a pool: CR 701.68a takes
        -- nothing out of a zone. Two blights in one cost may choose the same creature,
        -- which is right -- no rule caps the counters a creature can bear.
        CostComponent.Blight _ -> Nothing
        -- Nothing, though this one DOES take objects out of a pool: CR 701.61a's two
        -- halves spend out of DIFFERENT pools on different axes -- three cards off a
        -- graveyard, or one Food off the battlefield -- and a Claim names one axis, so
        -- no single claim describes the component. A FENCE, no card in `data/cards/`
        -- printing two forages in one cost.
        CostComponent.Forage _ -> Nothing
        CostComponent.RollDie _ -> Nothing
        CostComponent.FlipCoin -> Nothing
        -- CR 702.174a's choice spends nothing, FlipCoin's answer just above.
        CostComponent.ChooseOpponent _ -> Nothing
        CostComponent.PlayersAct _ -> Nothing
        CostComponent.AddMana _ -> Nothing
        -- Its own axis: CR 613.1b moves nothing, but one permanent pays one
        -- gain (Herald of Leshrac's ruling), so a cost repeated per age
        -- counter needs that many distinct permanents.
        CostComponent.GainControl criterion ->
          claim ClaimAxis.Controlling (Set.fromList (controllablePoolGiven board slots pid oid criterion gs)) 1
        -- CR 205.3's choice spends nothing either.
        CostComponent.ChooseQuality _ -> Nothing
        -- No claim: rule 701.67a's taps are a component of their own once the
        -- payer takes the offer (`manaSubstitutions`), and that one claims them.
        CostComponent.Waterbend _ -> Nothing
        CostComponent.WaterbendInstead _ -> Nothing
        CostComponent.TapInsteadOfMana _ -> Nothing
        CostComponent.VariableAtLeast _ -> Nothing
        CostComponent.OneInstruction _ -> Nothing
        CostComponent.PayManaCostOf _ -> Nothing
        -- Nothing, Blight's arm above and for its reason one rule over: CR 701.20b
        -- leaves the revealed card in the hand, so nothing leaves any pool. CR
        -- 701.20c is what makes the shared-choice half right here too -- a card
        -- already revealed may be revealed again.
        CostComponent.RevealCardsFromHand _ -> Nothing
        -- Nothing, RevealCardsFromHand's arm just above and for a reason that covers
        -- both of CR 701.4a's halves: neither revealing a card nor choosing a permanent
        -- takes anything out of any pool.
        CostComponent.Behold _ -> Nothing
        -- Nothing, ExileMaterials' arm below and for its reason: CR 701.4a's pool
        -- spans the hand and the battlefield, two DIFFERENT axes, and a Claim names
        -- one. A FENCE: Champion of the Weird's cost states no second component
        -- that draws on either zone.
        CostComponent.BeholdAndExile _ -> Nothing
        -- Nothing, Forage's arm above and for its reason: CR 702.167a's pool spans the
        -- battlefield and the payer's graveyard, two DIFFERENT axes, and a Claim names
        -- one. A FENCE, no cost in `data/cards/` printing this component beside a
        -- second one that draws on either zone.
        CostComponent.ExileMaterials {} -> Nothing

-- CR 118.3's "fully", asked of a cost's components TOGETHER rather than one at a
-- time: CR 601.2h pays them in any order, so the question is whether SOME
-- assignment of distinct objects pays every one in full. Jarad, Golgari Lich
-- Lord's "Sacrifice a Swamp and a Forest" beside one Bayou tells the two readings
-- apart. Parun.Engine.Claim.satisfiable carries the per-axis grouping and Hall's
-- condition; this module's part is which components claim, and on which axis.
--
-- The draws are weighed together too: CR 121.2b's limit applies to individual
-- draws, and CR 601.2h allows no partial payment, so a player who may draw one
-- more card this turn can't pay Psychic Vortex's upkeep for two age counters.
-- So are the draws the cost has another player make, Decoy Gambit's among them
-- an earlier opponent's (`drawPart`).
--
-- Each component's claim is read off the board `supposed` has it paid on, and
-- `beside` are claims of no component (`selfFed`).
jointlyPayable :: [Claim.Type.Claim] -> Supposition -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> Bool
jointlyPayable beside supposed slots pid oid components gs =
  let drawnFor component = case component of
        CostComponent.DrawCard -> Map.singleton pid 1
        CostComponent.PlayersAct cost
          | PlayerCostAction.DrawCards n <- PlayersActCost.action cost ->
              Map.fromList (fmap (\player -> (player, n)) (Foldable.fold (costActors slots pid cost gs)))
        _ -> Map.empty
      draws = Map.filter (> 0) (Map.unionsWith (+) (fmap drawnFor components))
   in Claim.satisfiable (beside <> claimsUnder supposed slots pid oid components)
        && Foldable.all (\(player, n) -> not (PlayerEffect.prohibitsMore LimitedAct.Draw n player gs)) (Map.toList draws)

-- CR 601.2g-h: the board each component of a cost is judged on, the mana
-- abilities activated for the cost resolving before any of it is paid.
type Supposition = CostComponent.CostComponent Keyword.Type.Keyword -> (Snapshot.Snapshot, GameState.GameState)

-- Every component judged on the board at hand.
asItStands :: GameState.GameState -> Supposition
asItStands gs = const (Snapshot.onDemand gs, gs)

-- The boards the mana abilities among `sources` could leave this player to pay
-- the rest of a cost on: every card one could put into their graveyard there,
-- for a component reading it; as many permanents tapped as they could tap of
-- those it takes, for one untapping some (Halo Fountain's 2022-04-29 ruling);
-- every counter they put, for one removing some (`withCounters`); both of those,
-- for one taking permanents by either (`metBy`); and, for the rest, the board at
-- hand, then the one without what keeps a permanent from being sacrificed. `board` is `gs`'s own, and `slots` and `payee`, the object
-- the cost is of, are the cost's.
--
-- Each takes every activation at once, so it over-admits where they compete
-- (one Phyrexian Tower beside two creatures), and CR 734.1 reverses the
-- payment that then falls short.
afterMana :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> Mana.Sources -> Snapshot.Snapshot -> PlayerId.PlayerId -> GameState.GameState -> [Supposition]
afterMana slots payee sources board pid gs =
  let seen state = (Snapshot.onDemand state, state)
      without gone state = state {GameState.battlefield = Set.difference (GameState.battlefield state) gone}
      -- CR 101.2: what a mana ability could take whose leaving lets another
      -- permanent be sacrificed (Assault Suit).
      restricted state = ObjectRestriction.unsacrificeable (Set.toList (GameState.battlefield state)) state
      held = Snapshot.unsacrificeable board
      holds oid = not (Set.isSubsetOf (Set.delete oid held) (restricted (without (Set.singleton oid) gs)))
      holding = if Set.null held then Set.empty else Set.filter holds (Set.intersection (GameState.battlefield gs) (Mana.takeable sources))
      over base =
        let filled = seen (Foldable.foldl' (movedToGraveyard pid) (snd base) (arriving sources pid gs))
            marked = seen (withCounters sources pid gs (snd base))
            tapping turned = seen (tappedOn (snd base) turned)
            changed = seen (tappedOn (snd marked) (Set.unions (fmap fst tappings)))
            tappings = Map.fromDistinctAscList (zip [0 :: Int ..] (Mana.tappings sources))
            untapped = Set.filter (\candidate -> fmap Object.tapped (Game.lookupObject candidate (snd base)) == Just TapState.Untapped)
            -- Of the untapped permanents the component would take tapped, as many
            -- as the mana abilities could tap between them, each tapping as many
            -- as it does and no more.
            turnedFor component =
              let (on, state) = tapping (Set.unions (fmap fst tappings))
                  wanted = if component == CostComponent.UntapThis then Set.singleton payee else foldMap Claim.Type.pool (claimOfGiven on slots pid payee component state)
                  tappedBy candidate = Map.keysSet (Map.filter (Set.member candidate . fst) tappings)
                  joining kept candidate = if Claim.fillable (\index -> maybe 0 snd (Map.lookup index tappings)) (fmap (\each -> (tappedBy each, 1)) (candidate : kept)) then candidate : kept else kept
               in tapping (Foldable.foldl' joining [] (Set.toList (untapped wanted)))
         in \component ->
              if costReadsGraveyard component
                then filled
                else if costRemovesCounters component then marked else if costUntaps component then turnedFor component else metBy slots pid payee component base changed
   in over (board, gs) : (if Set.null holding then [] else [over (seen (without holding gs))])

-- This board with these permanents tapped.
tappedOn :: (Foldable.Foldable t) => GameState.GameState -> t ObjectId.ObjectId -> GameState.GameState
tappedOn state turned = state {GameState.objects = Foldable.foldr (Map.adjust (\object -> object {Object.tapped = TapState.Tapped})) (GameState.objects state) turned}

-- The board a part taking permanents by whether they are tapped, or by their
-- counters, is judged on: `after`, where an earlier step of the payment has
-- changed those, if more permanents meet it there, else `before`.
--
-- Unprinted: a part taking more than one permanent so, of which `after` may
-- hold more tapped than were; and one taking a permanent by a power or a
-- toughness that a counter or a tap would change.
metBy :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> (Snapshot.Snapshot, GameState.GameState) -> (Snapshot.Snapshot, GameState.GameState) -> (Snapshot.Snapshot, GameState.GameState)
metBy slots pid oid component before after =
  let pool (on, state) = foldMap Claim.Type.pool (claimOfGiven on slots pid oid component state)
   in if takesByStatus component && not (Set.isSubsetOf (pool after) (pool before)) then after else before

-- Does this part take permanents by whether they are tapped or what counters
-- they have? One that only taps its own does not.
takesByStatus :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
takesByStatus component = not (leavesTaps component) && Foldable.any Filter.readsStatus (criteriaOf component)

-- `state` with the counters the mana abilities among `sources`, measured on
-- `gs`, would put on their own permanents, as a cost (Wall of Roots) or as they
-- resolve (Twitching Doll; CR 605.3b), through the replacements and prohibitions
-- in force, in whichever order puts the most (CR 616.1).
--
-- Unprinted: a mana ability putting a counter on anything but its source, or one
-- that can do it twice in a payment, whose counters are put here together.
withCounters :: Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> GameState.GameState
withCounters sources pid gs state =
  let (pcs, _) = Projection.projectBoard gs
      placements = do
        source <- ListUtils.nubOrd (Mana.sourceIds sources)
        route <- ListUtils.nubOrdOn (\option -> (ManaOption.cost option, ManaOption.ability option)) (Production.manaOptionsOf (Just pid) source gs)
        let context = Projection.sourceContext gs (Just pid) source
            happens clause = Foldable.all (Condition.holds (Projection.viewWithLastKnownAnywhere gs) context gs source) (Clause.condition clause)
            amountOf quantity = maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) context gs source quantity)
            asCost component = case component of
              CostComponent.PutCountersOnThis (CountersOnThis.MkCountersOnThis kind (CostAmount.Fixed n) Nothing) -> [(CounterCause.ByPayment pid, kind, n)]
              _ -> []
            asEffect effect = case effect of
              Effect.PutCounters placed -> fmap (\part -> (CounterCause.ByEffect pid, PutCountersPart.kind part, amountOf (PutCountersPart.quantity part))) (filter ((== ObjectRef.InSlot Binding.triggerSource) . PutCountersPart.ref) (Foldable.toList (PutCounters.parts placed)))
              _ -> []
            puts = Foldable.concatMap asCost (Cost.components (ManaOption.cost route)) <> Foldable.concatMap (Foldable.concatMap asEffect . Clause.effects) (filter happens (fmap fst (ManaOption.steps route)))
            times = Activations.times (Mana.sourceCapacity sources Mana.ForSupply pcs pid source (ManaOption.cost route) (ManaOption.restrictions route) (ManaOption.ability route) gs)
        (cause, kind, n) <- puts
        Monad.guard (times * n > 0)
        pure (cause, source, kind, times * n)
      put board (cause, holder, kind, n) =
        case List.sortOn (Ord.Down . fst) (Game.everyOrder (Event.putCounters cause holder kind n) board) of
          (_, after) : _ -> after
          [] -> board
   in Foldable.foldl' put state placements

-- Does this part remove counters, which a mana ability may first put
-- (`withCounters`)?
costRemovesCounters :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
costRemovesCounters component = case component of
  CostComponent.RemoveCounters _ -> True
  CostComponent.RemoveCountersFromThis _ -> True
  _ -> False

-- Could a mana ability activated for the payment give this part more to take?
costFedByMana :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
costFedByMana component = costReadsGraveyard component || costRemovesCounters component || takesByStatus component

-- The mana sources of a payment made on this board (CR 605.3a).
midPaymentSources :: PlayerId.PlayerId -> GameState.GameState -> Mana.Sources
midPaymentSources pid gs =
  let (pcs, off) = Projection.projectBoard gs
   in Mana.supplySourcesGiven (midPayment (manaActivationsGiven (PlayerEffect.applying pid gs))) (Projection.controlGrants gs) pcs off pid gs

-- CR 118.3: whether this player can pay any cost of mana alone on both boards or
-- on neither, for a caller asking what one more tapped creature takes away. A
-- sound test and not an exact one: every source is plain (Mana.plainSupplies)
-- and makes the same.
sameMana :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> Bool
sameMana pid before after =
  let plainOf gs =
        let sources = midPaymentSources pid gs
            plain = Mana.sourcePlain sources
         in if Foldable.all (\oid -> Map.member oid plain) (Mana.sourceIds sources) then Just plain else Nothing
      made = plainOf before
   in Maybe.isJust made && made == plainOf after

-- The claims (`paymentClaimsOf`) of components that can all be paid together on
-- the boards `reached` has them paid on, those the cost's own taps leave among
-- them (`ownTaps`), beside these others, or Nothing. `board` is `gs`'s own.
payableUnder :: [Claim.Type.Claim] -> Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> Supposition -> Maybe [Claim.Type.Claim]
payableUnder beside board slots pid oid components gs reached =
  let supposed = ownTaps slots pid oid components reached
      under (judged, unfed) =
        let paid component = let (on, state) = judged component in canPayComponentGiven on slots pid oid component state
         in if Foldable.all paid components && jointlyPayable (beside <> unfed) judged slots pid oid components gs
              then Just (claimsUnder judged slots pid oid components <> beside <> unfed <> stayingUnder judged board slots pid oid components gs)
              else Nothing
   in Foldable.asum (fmap under ((supposed, []) : selfFed slots pid oid components supposed))

-- CR 601.2h: the boards `supposed` has a cost paid on, once the permanents its
-- own parts may tap, a convoked spell's creatures (CR 702.51a) among them, are
-- tapped, for a part taking a tapped one.
ownTaps :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Supposition -> Supposition
ownTaps slots pid oid components supposed =
  let turned = foldMap Claim.Type.pool (filter ((== ClaimAxis.Tapping) . Claim.Type.axis) (claimsUnder supposed slots pid oid components))
   in if Foldable.any takesByStatus components
        then \component -> let (on, state) = supposed component; after = tappedOn state turned in metBy slots pid oid component (on, state) (Snapshot.onDemand after, after)
        else supposed

-- CR 601.2h: the boards the cost's own parts leave its readers of a graveyard,
-- of the payer's hand, and of a graveyard fed out of that hand, for a payer who
-- moves cards there first (`fedInto`).
selfFed :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Supposition -> [(Supposition, [Claim.Type.Claim])]
selfFed slots pid oid components supposed =
  let into zone = Maybe.maybeToList . fedInto zone slots pid oid components
      returned = into Zone.Hand supposed
   in into Zone.Graveyard supposed <> returned <> do
        (held, unfed) <- returned
        fmap (fmap (unfed <>)) (into Zone.Graveyard held)

-- CR 601.2h: the board the cost's own parts leave its readers of this zone, for a
-- payer who sacrifices or discards first and then exiles those cards
-- (Underworld Breach's ruling of 2020-01-24), or who returns a permanent and
-- then discards or reveals it. Every card a part could put there is on it, and
-- claims take back all but as many as those parts do put there, which a reveal,
-- taking nothing, is not held to: one of two cards over-admits (CR 734.1).
-- Nothing where the cost's parts feed no reader. The board of a hand's readers
-- is a graveyard's readers' too, a card returned being there to discard, but not
-- that of a part taking the card out of the graveyard into the hand.
--
-- A part paid in the second pass (a mill, a random discard) comes too late. Not
-- another player's card, or one a replacement sends elsewhere (madness, Rest in
-- Peace; CR 614.6); a token is no card for a reader to take (Game.cardsIn).
--
-- A merged permanent arrives as each of its cards (CR 731.3), so a part taking n
-- objects leaves as many cards as the n largest do. That over-admits where the
-- reader's quality is met only by cards of different objects.
--
-- Parts whose pools overlap are weighed as one, so two asking different
-- qualities over-admit where only one of them could move the card needed, and
-- CR 734.1 reverses that payment. The two -by-exiling-the-* escape scenarios in
-- data/scenarios/cost and their controls prove the rest, and
-- cr-601-2h-familiars-ruse-discards-the-creature-it-returns-to-dream-halls and
-- its control the hand.
fedInto :: Zone.Zone -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Supposition -> Maybe (Supposition, [Claim.Type.Claim])
fedInto zone slots pid oid components supposed = do
  let reads_ component = costReads component == Just zone
      seesMoved component = reads_ component || (zone == Zone.Hand && costReadsGraveyard component && ManaAbility.costFills component /= Just Zone.Hand)
  (_, reached) <- fmap supposed (Foldable.find reads_ components)
  let affecting = Projection.replacementsAffecting reached
      -- What a part may move, and how many of it that is.
      moves component =
        let (on, state) = supposed component
            whole pool = Just (Set.fromList pool, Natural.length pool)
         in case component of
              CostComponent.DiscardCards discard | DiscardCards.count discard == ObjectCount.Every -> whole (discardCandidates slots pid oid (DiscardCards.whichCards discard) state)
              CostComponent.Sacrifice sacrifice | Sacrifice.count sacrifice == ObjectCount.Every -> whole (Replacement.sacrificeCandidates (Just pid) slots pid (Just oid) (Sacrifice.whichPermanents sacrifice) state)
              _ -> fmap (\claim -> (Claim.Type.pool claim, Claim.objectsOf claim)) (claimOfGiven on slots pid oid component state)
      arrives card = case Game.lookupObject card reached of
        Just object
          | Object.owner object == pid && Object.zone object /= zone ->
              let cause = if Object.zone object == Zone.Hand then Just DiscardCause.Ordinary else Nothing
                  move = ProposedEvent.WouldChangeZone (ZoneChange.MkZoneChange card card (Object.zone object) zone) cause LibraryPosition.defaultValue False
               in not (Foldable.any (diverts . ReplacementCandidate.effect) (Replacement.applicable affecting Nothing reached move))
        _ -> False
      diverts effect = case effect of
        ReplacementEffect.ZoneChangeR row -> ZoneChangeR.destination row /= zone && not (ZoneChangeR.optional row)
        _ -> False
      feeds = do
        component <- filter (\part -> ManaAbility.costFills part == Just zone && not (paidInSecondPass slots pid oid reached part)) components
        (pool, count) <- Maybe.maybeToList (moves component)
        let cards = Set.filter arrives pool
        Monad.guard (not (Set.null cards))
        pure (cards, count)
      merge (cards, count) groups =
        let (touching, apart) = List.partition (not . Set.disjoint cards . fst) groups
         in (Set.unions (cards : fmap fst touching), count + Foldable.sum (fmap snd touching)) : apart
      grouped = Foldable.foldr merge [] feeds
      -- The board every one of them moved leaves, and the cards each became.
      (moved, became) =
        Foldable.foldl'
          (\(state, cards) object -> let after = movedTo zone pid state object in (after, Map.insert object (arrivedCards zone pid state after) cards))
          (reached, Map.empty)
          (Set.unions (fmap fst grouped))
      unfed (objects, count) =
        let each = Map.elems (Map.restrictKeys became objects)
            most = Foldable.sum (List.genericTake count (List.sortOn Ord.Down (fmap Natural.length each)))
            cards = Set.unions each
         in Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Removal zone, Claim.Type.pool = cards, Claim.Type.count = Natural.minusSaturating (Natural.length cards) most, Claim.Type.selection = Nothing}
  Monad.guard (not (Foldable.null grouped))
  pure (\component -> if seesMoved component then (Snapshot.onDemand moved, moved) else supposed component, fmap unfed grouped)

-- CR 119.3 / 605.3b: what this effect of a mana ability of `oid`'s does to the
-- life of `pid`, who activated it, replacements and prevention included; Nothing
-- for an effect that moves no life total itself.
lifeMoved :: PlayerId.PlayerId -> ObjectId.ObjectId -> Effect.Effect Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card) -> Maybe (Game.Type.Game ())
lifeMoved pid oid effect =
  let amountOf quantity gs = maybe 0 Integer.toNaturalSaturating (Quantity.evaluate (Projection.fullView gs) (Projection.sourceContext gs (Just pid) oid) gs oid quantity)
      reaches ref gs = Foldable.elem pid (Mana.recipientsOf pid Map.empty gs ref)
      moving ref quantity act = do
        gs <- State.get
        let n = amountOf quantity gs
        Monad.when (n > 0 && reaches ref gs) (act n)
   in case effect of
        Effect.GainLife (PlayerQuantity.MkPlayerQuantity ref quantity) ->
          Just (moving ref quantity (Event.resolveLifeGain Settle.none pid Monad.>=> Event.gainLifeTotal pid))
        Effect.LoseLife loss ->
          Just (moving (LifeLoss.player loss) (LifeLoss.quantity loss) (Event.resolveLifeLoss Settle.none (LifeLoss.cause loss) pid Monad.>=> Event.loseLifeTotal (LifeLoss.cause loss) pid))
        Effect.DealDamage damage ->
          Just $ do
            gs <- State.get
            let you part = DamagePart.ref part == ObjectRef.InSlot Binding.you
                n = Foldable.sum (fmap (\part -> amountOf (DamagePart.quantity part) gs) (filter you (Foldable.toList (DealDamage.parts damage))))
            Monad.when (n > 0) $ do
              (dealt, _) <- Event.resolveDamageBatch [Event.damageEvent gs DamageKind.Noncombat Nothing oid (Recipient.ToPlayer pid) n]
              let suffered = Foldable.sum (fmap DamageEvent.amount (filter (\event -> DamageEvent.target event == Recipient.ToPlayer pid && not (DamageEvent.dealtByInfect event)) dealt))
              Event.resolveLifeLoss Settle.none LifeLossCause.ByDamage pid suffered >>= Event.loseLifeTotal LifeLossCause.ByDamage pid
        _ -> Nothing

-- `lifeMoved` over these clauses, each where its "if" holds as it is reached
-- (CR 608.2c).
livesMoved :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Clause.Clause Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)] -> Game.Type.Game ()
livesMoved pid oid clauses =
  Foldable.for_ clauses $ \clause -> case Maybe.mapMaybe (lifeMoved pid oid) (Foldable.toList (Clause.effects clause)) of
    [] -> pure ()
    acts -> do
      gs <- State.get
      Monad.when (Foldable.all (Condition.holds (Projection.viewWithLastKnownAnywhere gs) (Projection.sourceContext gs (Just pid) oid) gs oid) (Clause.condition clause)) (Foldable.sequence_ acts)

-- CR 119.3: the life this mana ability's own effects would take from `pid`,
-- activating it now: Ancient Tomb's 2, or none under Personal Sanctuary. None
-- where the settling asks a player something, so the payment decides it.
harmOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> GameState.GameState -> Natural.Type.Natural
harmOf pid oid ability gs =
  let clauses = Foldable.concatMap (Foldable.concatMap (Foldable.toList . Mode.clauses) . Modal.modes . ActivatedAbility.modal) ability
      moves = Foldable.any (\effect -> Maybe.isJust (lifeMoved pid oid effect) && not (ManaAbility.gainsLife effect)) (Foldable.concatMap (Foldable.toList . Clause.effects) clauses)
      life = maybe 0 Player.life . Map.lookup pid . GameState.players
   in case if moves then Mana.foreseen (livesMoved pid oid clauses) gs else Nothing of
        Just ((), after) -> Integer.toNaturalSaturating (life gs - life after)
        Nothing -> 0

-- Which of these permanents carry an effect that could keep a mana source from
-- adding all it otherwise would, for as long as they stay (CR 604.2): one
-- prohibiting activations (CR 602.5) or making them cost more (CR 601.2f),
-- setting a land's type (CR 305.7), removing abilities (CR 613.1f) or replacing
-- the mana made (CR 106.12b).
shackles :: Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
shackles sources pid gs =
  let holdsBack static = Foldable.any (\modification -> Projection.setsLandSubtype modification || Projection.removesAbilities modification) (StaticAbility.modifications static)
      stating oid = Foldable.any holdsBack (Projection.staticAbilitiesOf oid gs <> fmap snd (Projection.grantedStaticAbilitiesOf oid gs))
      standing = Set.intersection (Mana.takeable sources) (GameState.battlefield gs)
      raises change = case change of
        CostChange.Increase _ -> True
        CostChange.Add _ -> True
        CostChange.AtLeast _ -> True
        CostChange.Reduce _ -> False
      -- One adding a part that can't be paid leaves its ability no source.
      ownRows = filter (Foldable.any (\oid -> Set.member oid standing) . RowSource.object . fst) (PlayerEffect.applying pid gs)
      taxing = if Foldable.null ownRows then Set.empty else foldMap (Set.fromList . Maybe.mapMaybe RowSource.object . (\oid -> PlayerEffect.manaActivationChangers raises ownRows pid oid gs)) (GameState.battlefield gs)
      ruling = Set.unions [Set.fromList (fmap (\(source, _, _) -> source) (ActivationProhibition.gathered gs)), Replacement.manaReplacers gs, taxing]
   in if Set.null standing then Set.empty else Set.filter (\oid -> Set.member oid ruling || stating oid) standing

-- CR 601.2g / 605.3b: the boards activating some mana abilities before the rest
-- could leave, nearest first, their mana in the pool, where that could make a
-- cost payable that is not as the board stands:
--
--   * one gaining life, where life is paid (The Great Henge), or where it makes
--     another's mana more (Accomplished Alchemist);
--   * one sacrificing or discarding something, where another then adds more or
--     may be activated at all (Deathbloom Ritualist, Lys Alana Dignitary), or
--     where its mana pays for one counting the battlefield (`feeds`), which the
--     payment walk keeps ahead of every sacrifice it could count
--     (Mana.sourceSpoiled): Three Tree City beside Ashnod's Altar, measured
--     again on the board that leaves;
--   * one sacrificing what holds a source back (`shackles`), where that frees
--     the source or another such permanent is left to take (Cursed Totem beside
--     Llanowar Elves) or lets the cards sacrificed after it reach a graveyard
--     the cost draws on (`diverters`), and a tap for a type or an amount of
--     mana that would end with it (Gaea's Cradle beside Collector Ouphe);
--   * one paid for with mana (`eating`): ahead of such a sacrifice where that
--     could take it or what it counts (Selvala, Heart of the Wilds), and a
--     tapped permanent's own untap ahead of its next tap (Pili-Pala); and
--   * a tap for mana, where that pays for one of those, or where the card
--     lending it could be sacrificed before what it taps untaps itself
--     (Mana.turnsOf): Pili-Pala beside Citanul Hierophants and Ashnod's Altar.
--
-- `owesLife` is whether the payment could spend life, `drawsGraveyard` whether
-- cards in the payer's graveyard could pay part of it, `named` the types of mana
-- it tells apart, `most` how much of it the cost asks for, past which another
-- activation adds nothing, `reaches` whether all a board's sources could add
-- comes to the cost (`couldReach`), without which feeding one buys nothing,
-- `claimed` what its other parts take, and `paidFor`
-- the objects it is paid for, which no activation here takes. `sweep` is
-- the payer's sources on a board and `swept` its answer for `gs`; each board
-- comes with its own.
--
-- None that lifts what forbids paying life toward `subject`:
-- docs/decisions/whether-a-mana-ability-that-would-remove-karns-sylex-reopens-the-life-route.md.
-- A FENCE: no board was found where losing Karn's Sylex also helps another ability.
--
-- None exiling something for its mana, or returning it: scanning data/cards/ on
-- 2026-12-23 for a mana ability one of those makes add more found none.
madeFirst :: PaymentSubject.PaymentSubject -> (GameState.GameState -> Mana.Sources) -> ((GameState.GameState, Mana.Sources) -> Bool) -> Bool -> Bool -> Set.Set ManaType.ManaType -> Natural.Type.Natural -> [Claim.Type.Claim] -> [ObjectId.ObjectId] -> Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> [(GameState.GameState, Mana.Sources)]
madeFirst subject sweep reaches owesLife drawsGraveyard named most claimed paidFor swept pid gs =
  let reading = Mana.sourceReading swept
      gainers = if owesLife || not (Set.null reading) then Mana.sourceGaining swept else Set.empty
      divertersOf (board, from) = if drawsGraveyard then diverters from pid board else Set.empty
      shacklesOf (board, from) = Set.union (shackles from pid board) (divertersOf (board, from))
      shackled = shacklesOf (gs, swept)
      lifeOf = maybe 0 Player.life . Map.lookup pid . GameState.players
      lifeBarred = PlayerEffect.prohibitsPayingLife subject pid gs
      -- Losing what holds a source back makes any of them more, or cost less,
      -- not only one reading the board.
      measuring measure from =
        let every = Map.fromList (zip (Mana.sourceIds from) (Mana.sourceRoutes from))
         in fmap measure (if Set.null shackled then Map.restrictKeys every reading else every)
      outputs = measuring Mana.outputOf
      prices from = if Set.null shackled then Map.empty else measuring Mana.priceOf from
      improves before after =
        Foldable.or (Map.mapWithKey (\source output -> Mana.exceeds output (Map.findWithDefault Map.empty source (outputs before))) (outputs after))
          || Foldable.or (Map.intersectionWith Mana.undercuts (prices after) (prices before))
      floating board = Production.unitsOf (Game.poolOf pid board)
      -- The mana made here: what floated already may be wanted elsewhere.
      added board = Natural.minusSaturating (Natural.length (floating board)) (Natural.length (floating gs))
      -- What the rest of a payment could tell of a board: two alike in it differ
      -- only in which of several objects is left, none of them a mana source or
      -- one holding a source or a sacrificed card back.
      told (board, from) =
        ( (Natural.length (GameState.battlefield board), Natural.length (shacklesOf (board, from))),
          Mana.sourceIds from,
          (outputs from, prices from),
          fmap Set.size (Mana.sourceSpoiled from),
          Mana.sourceTurning from,
          List.sort (fmap (\unit -> unit {ManaUnit.manaType = Maybe.fromMaybe ManaType.Colorless (kindOf (ManaUnit.manaType unit))}) (floating board)),
          lifeOf board,
          fmap (Natural.length . Set.filter (standsOn board) . Claim.Type.pool) claimed
        )
      -- Is this object still where, and as tapped as, it was?
      standsOn board candidate =
        let placed on = fmap (\object -> (Object.zone object, Object.tapped object)) (Game.lookupObject candidate on)
         in Maybe.isJust (placed board) && placed board == placed gs
      kindOf manaType = if Set.member manaType named then Just manaType else Nothing
      -- Whether an activation of this source untaps it, on the board it is
      -- tapped on.
      waking board source activations = Activations.untaps activations && Foldable.elem source (GameState.battlefield board)
      -- The sources worth activating with mana here, and the most each eats
      -- past what Mana.sourceEndless pays: the ones untapping themselves and the
      -- ones that could take what holds a source back, whatever they eat, and,
      -- where a sacrifice makes another add
      -- more (`ahead`), the ones it could take or make add less.
      eatersOf ahead (board, from) =
        let shackling = shacklesOf (board, from)
            takesShackle own = Foldable.any (\claim -> Mana.removes claim && not (Set.disjoint (Claim.Type.pool claim) shackling)) (Activations.claims own)
         in Map.fromListWith max $ do
              (source, supplies) <- zip (Mana.sourceIds from) (Mana.sourceSupplies from)
              (activations, _, _, own) <- supplies
              Monad.guard (waking board source activations || takesShackle own || Mana.eatsMana activations && ahead && (Map.member source (Mana.sourceSpoiled from) || Set.member source (Mana.takeable from)))
              pure (source, Foldable.maximum (0 : fmap Mana.demandSize (Mana.eatenWays (Activations.charges activations))))
      -- Each board one activation on from this one, and whether a sacrifice or
      -- discard there made some other ability add more.
      stepsFrom ahead (board, from) =
        let (pcs, _) = Projection.projectBoard board
            standing = outputs from
            shackling = shacklesOf (board, from)
            -- The sources making a type or an amount here that one could no
            -- longer make once what holds another back has left, one such
            -- permanent or all of them (Tolarian Academy beside two Cursed
            -- Totems). Only a source reading the board loses an amount.
            counting = Foldable.any (\source -> Set.member source reading) (Mana.sourceIds from)
            telling = Foldable.any (Foldable.any (not . Set.disjoint named) . Map.keys) standing
            wantedOf :: Map.Map (Set.Set ManaType.ManaType) Natural.Type.Natural -> Map.Map (Set.Set ManaType.ManaType) Natural.Type.Natural
            wantedOf = Map.mapKeysWith max (Set.intersection named)
            matched after types n = Foldable.or (Map.mapWithKey (\others m -> Set.isSubsetOf types others && m >= n) after)
            diverting = divertersOf (board, from)
            fading = Set.fromList $ do
              let each = fmap Set.singleton (ListUtils.nubOrdOn (\oid -> Map.lookup oid pcs) (Set.toList shackling))
              gone <- if added board >= most || not (counting || telling) then [] else each <> (if counting && Set.size shackling > 1 then [shackling] else [])
              let freeing = sweep (Foldable.foldl' (\state oid -> Entry.endLapsed (Leave.leaveTheGame state state oid)) board gone)
                  freed = outputs freeing
              Monad.guard (improves from freeing || not (Set.disjoint gone diverting))
              (source, output) <- Map.toList standing
              Monad.guard (Set.notMember source gone && not (Foldable.and (Map.mapWithKey (matched (wantedOf (Map.findWithDefault Map.empty source freed))) (wantedOf output))))
              pure source
            supplied = zip (Mana.sourceIds from) (Mana.sourceSupplies from)
            eaters = eatersOf ahead (board, from)
            hungry source = Set.member source fading || added board < Foldable.foldl' max 0 eaters || Set.member source (Mana.sourceTurning from) && not (Set.null (Set.delete source (Mana.takeable from)))
            -- The mana the abilities a sacrifice would spoil could still want.
            -- One nothing could spoil is fed by the payment walk itself.
            wanting = Foldable.sum (Map.restrictKeys (eatersOf True (board, from)) (Map.keysSet (Map.filter (not . Set.null) (Mana.sourceSpoiled from))))
            feeds = added board < wanting && reaches (board, from)
            -- A source's claim on itself alone tells it from no other.
            drawing =
              claimed <> do
                (source, supplies) <- supplied
                (_, _, _, own) <- supplies
                filter ((/= Set.singleton source) . Claim.Type.pool) (Activations.claims own)
            routesOf = Map.fromListWith (<>) (fmap (fmap (fmap (\(_, yield, manaCost, own) -> (yield, manaCost, own {Activations.claims = fmap (\claim -> claim {Claim.Type.pool = Set.empty}) (Activations.claims own)})))) supplied)
            -- Two objects nothing here tells apart are one.
            likeness candidate = (Map.lookup candidate pcs, Game.isToken candidate board, fmap Object.counters (Game.lookupObject candidate board), fmap (Set.member candidate . Claim.Type.pool) drawing, Map.lookup candidate routesOf, fmap (Set.member candidate) (Mana.sourceSpoiled from), Foldable.elem candidate paidFor)
            candidatesOf source component = ListUtils.nubOrdOn likeness (filter (\candidate -> Foldable.notElem candidate paidFor) (Foldable.concatMap (Set.toList . Claim.Type.pool) (claimOf Map.empty pid source component board)))
         in do
              source <- ListUtils.nubOrdOn likeness (Mana.sourceIds from)
              Monad.guard (Foldable.notElem source paidFor && Projection.controllerOf source board == Just pid)
              let options = ListUtils.nubOrdOn (\option -> (ManaOption.cost option, ManaOption.ability option, fmap (fmap (kindOf . ManaUnit.manaType) . Production.unitsOf) (ManaOption.yield option))) (Production.manaOptionsOf (Just pid) source board)
              route <- ListUtils.nubOrdOn (\option -> (ManaOption.cost option, ManaOption.ability option)) options
              let components = Cost.components (ManaOption.cost route)
                  variants = filter (\option -> ManaOption.cost option == ManaOption.cost route && ManaOption.ability option == ManaOption.ability route) options
                  gaining = Set.member source gainers && Foldable.any (Foldable.any ManaAbility.gainsLife . Clause.effects . fst) (ManaOption.steps route)
                  filling = Foldable.any ManaAbility.costFillsGraveyard components
                  spending_ = not (Set.null reading) && filling
                  freeing = not (Set.null shackling) && filling
                  printed = foldMap ManaCost.unwrap (Cost.mana (ManaOption.cost route))
                  eating = not (Foldable.null printed)
                  -- The objects one activation could sacrifice or discard, and its X.
                  spends component = case component of
                    CostComponent.TapThis -> Just [([], Nothing)]
                    CostComponent.UntapThis -> Just [([], Nothing)]
                    CostComponent.SacrificeThis -> Just [([source], Nothing)]
                    CostComponent.Sacrifice sacrifice
                      | not (Set.null (Sacrifice.differentIn sacrifice)) -> Nothing
                      | otherwise -> case Sacrifice.count sacrifice of
                          ObjectCount.Exactly (CostAmount.Fixed 1) -> Just (fmap (\candidate -> ([candidate], Nothing)) (candidatesOf source component))
                          ObjectCount.Exactly (CostAmount.Announced _) ->
                            let one = CostComponent.Sacrifice sacrifice {Sacrifice.count = ObjectCount.Exactly (CostAmount.Fixed 1)}
                                pool = filter (\candidate -> Foldable.notElem candidate paidFor) (Foldable.concatMap (Set.toList . Claim.Type.pool) (claimOf Map.empty pid source one board))
                             in Just (fmap (\taken -> (taken, Just (Natural.length taken))) (drop 1 (List.inits pool)))
                          _ -> Nothing
                    CostComponent.DiscardCards discard
                      | DiscardCards.count discard == ObjectCount.Exactly (CostAmount.Fixed 1) -> Just (fmap (\candidate -> ([candidate], Nothing)) (candidatesOf source component))
                    _ -> Nothing
                  leave candidate = case Game.zoneOf candidate board of
                    Just Zone.Hand -> Monad.void (Event.discardReturning Settle.none DiscardCause.Ordinary Nothing pid candidate)
                    _ -> Event.sacrifice Settle.none pid candidate
              Monad.guard (Maybe.isJust (Cost.mana (ManaOption.cost route)) && Maybe.isNothing (ManaOption.chooser route) && Foldable.notElem ManaSymbol.Variable printed)
              Monad.guard (if eating then Map.member source eaters else gaining || spending_ || freeing || hungry source && components == [CostComponent.TapThis])
              let measured = Mana.sourceCapacity from Mana.ForSupply pcs pid source (ManaOption.cost route) (ManaOption.restrictions route) (ManaOption.ability route) board
              Monad.guard (Activations.times measured > 0)
              ways <- Maybe.maybeToList (traverse spends components)
              way <- sequenceA ways
              let releasing = Foldable.any (\oid -> Set.member oid shackling) (Foldable.concatMap fst way)
              Monad.guard (eating || gaining || spending_ || releasing || components == [CostComponent.TapThis])
              Monad.guard (not eating || Activations.untaps measured || releasing || ahead)
              charged <- if eating then Mana.paidFromPool source (Binding.acquiredSource =<< ActivatedAbility.name =<< ManaOption.ability route) from (Activations.charges measured) pid board else [board]
              let taken = Foldable.concatMap fst way
                  announcedX = Foldable.asum (fmap snd way)
                  slots =
                    Map.union
                      (maybe Map.empty (Map.singleton Binding.variableX . Binding.toAmount) announcedX)
                      (if Foldable.any ((== Just (Binding.sacrificedPermanent, ClaimAxis.Removal Zone.Battlefield)) . Mana.pricedChoice) components then Binding.paidObjects Binding.sacrificedPermanent (Set.fromList (fmap Recipient.ToObject taken)) else Map.empty)
                  paying = do
                    Monad.when (Foldable.elem CostComponent.TapThis components) (Event.tap TapCause.OtherTap pid source)
                    Monad.when (Foldable.elem CostComponent.UntapThis components) (Event.untap source)
                    Foldable.for_ taken leave
                  made paid option = do
                    (offered, priced) <- Production.manaRepricingsGiven Production.Activating (Just pid) slots (Just paid) Map.empty source board
                    Monad.guard (offered == option)
                    let units = Foldable.concatMap (\(ref, mana) -> if Foldable.elem pid (Mana.recipientsOf pid Map.empty paid ref) then Production.unitsOf mana else []) (Map.toList (ManaOption.yield priced))
                        watch = Mana.sourceWatch from
                    -- CR 605.4a: with what the mana triggers it fires add.
                    bonus <- Mana.triggeredYields watch (Set.intersection (Mana.watchHolders watch) (Set.fromList taken)) pid Map.empty source priced (Mana.Type.MkMana units) board
                    let resolving = do
                          State.modify' (Mana.addMana pid (units <> Production.unitsOf bonus))
                          ambient <- State.gets (Scratch.ambientAmounts . GameState.scratch)
                          let setAmbient amounts = State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.ambientAmounts = amounts}})
                          setAmbient (Map.union (Map.mapMaybe Binding.Type.amount slots) ambient)
                          livesMoved pid source (fmap fst (ManaOption.steps priced))
                          setAmbient ambient
                          Foldable.for_ (ManaOption.ability option) (State.modify' . ActivationRestriction.recordActivation source)
                    ((), after) <- Maybe.maybeToList (Mana.foreseen resolving paid)
                    Monad.guard (not lifeBarred || PlayerEffect.prohibitsPayingLife subject pid after)
                    pure (after, sweep after)
              ((), paid) <- Maybe.maybeToList (Mana.foreseen paying charged)
              let results = Foldable.concatMap (made paid) variants
              -- Which type it makes changes nothing asked here.
              (after, next) <- take 1 results
              let improved = (spending_ || releasing) && improves from next
                  gained = lifeOf after > lifeOf board
                  worthwhile
                    | eating = True
                    | components == [CostComponent.TapThis] && hungry source = True
                    | otherwise = owesLife && gained || improves from next || spending_ && feeds || releasing && (not (Set.null (shacklesOf (after, next))) || Foldable.any (\oid -> Set.member oid diverting) taken)
              Monad.guard worthwhile
              fmap ((,) improved) results
      onward ahead n seen level =
        let fresh = filter (\each -> Set.notMember (told each) seen) (ListUtils.nubOrdOn told level)
         in if n == 0 || Foldable.null fresh then [] else fresh <> onward ahead (n - 1) (Set.union seen (Set.fromList (fmap told fresh))) (Foldable.concatMap (fmap snd . stepsFrom ahead) fresh)
      start = (gs, swept)
      ahead_ = not (Map.null (eatersOf True start)) && Foldable.any fst plainly
      plainly = stepsFrom False start
      -- What pays for an activation here is made by others.
      spare = Foldable.sum (fmap (+ 1) (eatersOf ahead_ start))
   in if Set.null reading && Set.null gainers && Map.null (eatersOf False start) && Set.null (Mana.sourceTurning swept) && Set.null shackled
        then []
        else onward ahead_ (most + spare + Natural.length shackled) Set.empty (fmap snd (if ahead_ then stepsFrom True start else plainly))

-- `madeFirst` for a payment made mid-announcement: whether one of these totals
-- of a cost, paid beside these components with this much life committed, is
-- payable on one of those boards. A total asking for no mana opens no window to
-- activate in (CR 601.2g).
payableLater :: PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> [(ObjectId.ObjectId, [CostComponent.CostComponent Keyword.Type.Keyword])] -> ManaCost.ManaCost -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> Mana.Sources -> GameState.GameState -> ManaSpending.ManaSpending -> Natural.Type.Natural -> ManaCost.ManaCost -> Bool
payableLater subject spending pid charges manaCost total_ swept gs =
  let completed = fmap (\(symbols, life) -> (total_ (ManaCost.MkManaCost symbols), life)) (Mana.completions (ManaCost.unwrap manaCost))
      totals = Foldable.concatMap fst completed
      owed board = Foldable.sum (fmap (\(oid, components) -> lifeOwedBy pid oid board components) charges)
      owesLife = owed gs > 0 || Foldable.any ((> 0) . snd) completed || Mana.sourcePayingLife swept
      claims board = actionClaimsOf subject board <> Foldable.concatMap (\(oid, components) -> paymentClaimsOf Map.empty pid oid components board) charges
      boards =
        filter
          (\(board, _) -> Foldable.all (\(oid, components) -> componentsPayable Map.empty pid oid components board) charges)
          (madeFirst subject (midPaymentSources pid) (couldReach subject spending False totals pid) owesLife (Foldable.any (Foldable.any costReadsGraveyard . snd) charges) (Mana.typesNamed spending totals swept) (mostAsked totals) (claims gs) (fmap fst charges) swept pid gs)
      energy = Foldable.sum (fmap (energyOwedBy . snd) charges)
      counters board = Foldable.concatMap (\(oid, components) -> counterClaimsOf Map.empty pid oid components board) charges
   in \under life totalled ->
        not (requiresNoMana totalled)
          && Foldable.any (\(board, from) -> Mana.canPayCommittingGiven subject under (Mana.costClausesFor under (Mana.sourceClauses from) pid subject board) from (fst (Projection.projectBoard board)) pid (owed board + life) energy (counters board) (claims board) totalled board) boards

-- Whether everything these sources and the pool could add, spending nothing,
-- comes to one of these totals (Mana.ceilingAdmits), or something but mana
-- could pay part of them (`helped`). Each group is asked by itself, but for
-- boards where no sacrifice to come could raise what another makes (`steady`).
couldReach :: PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> Bool -> [ManaCost.ManaCost] -> PlayerId.PlayerId -> (GameState.GameState, Mana.Sources) -> Bool
couldReach subject spending helped totals pid (board, from) =
  let clauses = Mana.costClausesFor spending (Mana.sourceClauses from) pid subject board
      admits jointly = Foldable.any (\each -> Mana.ceilingAdmits jointly spending clauses from pid each board) totals
   in helped || admits False && (admits True || not (steady from board))

-- Whether activating mana abilities here only ever lowers what the others could
-- make: a SUFFICIENT condition, naming what is known to raise nothing rather
-- than what could. Every mana ability taps, sacrifices or both for a printed
-- amount or for devotion, which counts permanents' symbols (CR 700.5) and so
-- falls as they leave; and nothing else is there whose going, or a card's
-- arriving in a graveyard, could change one: no static ability (CR 604.2),
-- Anger's from a graveyard included, no replacement (CR 614.1), no stored
-- effect, no triggered mana ability (CR 605.1b), and nothing away until a
-- permanent leaves (CR 610.3).
steady :: Mana.Sources -> GameState.GameState -> Bool
steady from gs =
  let (pcs, off) = Projection.projectBoard gs
      stored = GameState.stored gs
      unstored =
        Foldable.null (StoredEffects.continuousEffects stored)
          && Foldable.null (StoredEffects.copyEffects stored)
          && Foldable.null (StoredEffects.replacements stored)
          && Foldable.null (StoredEffects.playerEffects stored)
          && Foldable.null (StoredEffects.objectProhibitions stored)
          && Foldable.null (StoredEffects.ruleWaivers stored)
          && Foldable.null (StoredEffects.ignoredAbilities stored)
          && Foldable.null (StoredEffects.pendingReplacementEffects stored)
      statics pc = PC.staticAbilities pc <> fmap snd (PC.grantedStaticAbilities pc) <> PC.storedStaticAbilities pc
      playerStatics pc = PC.playerAbilities pc <> fmap snd (PC.grantedPlayerAbilities pc)
      inert pc =
        Foldable.null (statics pc)
          && Foldable.null (playerStatics pc)
          && Foldable.null (PC.replacementEffects pc)
          && Maybe.isNothing (PC.characteristicPT pc)
          && (PC.ruleAbilities pc <> PC.grantedRuleAbilities pc <> PC.storedRuleAbilities pc) == mempty
      -- A card in a hand, a graveyard or exile, whose abilities function there
      -- only where they say so (CR 113.6b).
      asleep pc =
        Foldable.all (Set.null . StaticAbility.functionsFrom) (statics pc)
          && Foldable.all (Set.null . PlayerStaticAbility.functionsFrom) (playerStatics pc)
          && Foldable.all (Set.null . PrintedReplacement.functionsFrom) (PC.replacementEffects pc)
      away = Set.unions (GameState.exile gs : fmap (Set.fromList . Foldable.toList) (Map.elems (GameState.graveyard gs) <> Map.elems (GameState.hand gs)))
      plain component = case component of
        CostComponent.TapThis -> True
        CostComponent.SacrificeThis -> True
        CostComponent.Sacrifice sacrifice -> case Sacrifice.count sacrifice of
          ObjectCount.Exactly (CostAmount.Fixed _) -> Set.null (Sacrifice.differentIn sacrifice)
          _ -> False
        _ -> False
      falling addition =
        ( case ManaAddition.count addition of
            Quantity.Type.Literal _ -> True
            Quantity.Type.Devotion _ -> True
            _ -> False
        )
          && ( case ManaAddition.production addition of
                 ManaProduction.OfType _ -> True
                 ManaProduction.OneOf _ -> True
                 ManaProduction.AnyColor _ -> True
                 _ -> False
             )
      unconditional clause =
        Maybe.isNothing (Clause.condition clause)
          && Maybe.isNothing (Clause.ifTaken clause)
          && Maybe.isNothing (Clause.orElse clause)
          && Maybe.isNothing (Clause.payGate clause)
          && Foldable.all (Foldable.any falling . ManaAbility.manaProduced) (Clause.effects clause)
      settled ability =
        not (ManaAbility.isManaAbility ability)
          || Maybe.isNothing (ActivatedAbility.condition ability)
            && Foldable.null (ActivatedAbility.restrictions ability)
            && Foldable.null (ActivatedAbility.costChoices ability)
            && Foldable.all plain (Cost.components (ActivatedAbility.cost ability))
            && Foldable.all unconditional (Modal.shared (ActivatedAbility.modal ability))
            && Foldable.all (Foldable.all unconditional . Mode.clauses) (Modal.modes (ActivatedAbility.modal ability))
   in unstored
        && Map.null (GameState.movedUntil gs)
        && Map.null (GameState.phasedOut gs)
        && Set.null (Mana.watchHolders (Mana.sourceWatch from))
        && Set.isSubsetOf (Set.union (Mana.takeable from) (Set.fromList (Mana.sourceIds from))) (GameState.battlefield gs)
        && Foldable.all (\pc -> inert pc && Foldable.all settled (PC.activatedAbilities pc)) pcs
        && Foldable.all inert (Map.restrictKeys off (GameState.command gs))
        && Foldable.all asleep (Map.restrictKeys off away)

-- Does this offer hold an entry past the one substituting nothing?
offersSubstitutes :: [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])] -> Bool
offersSubstitutes = not . Foldable.null . drop 1

-- The most mana any of these costs asks for.
mostAsked :: [ManaCost.ManaCost] -> Natural.Type.Natural
mostAsked = Foldable.foldl' max 0 . fmap (Foldable.foldl' max 0 . fmap Mana.demandSize . Mana.resolutions ManaSpending.AsProduced)

-- The cards of `pid`'s a mana ability of theirs could put into their graveyard
-- while a cost is paid (CR 601.2g), each from the battlefield or a hand: by its
-- cost (ManaAbility.costFillsGraveyard) or by sacrificing its own source as it
-- resolves (Gemstone Mine, CR 605.3b). A token is no card (CR 111.7).
--
-- Unprinted: any other effect of a mana ability, or a triggered one, that puts
-- a card into a graveyard (Scryfall `o:/: add [^\n]*\. ?(you )?(mill|discard|sacrifice|put)/`
-- and `o:/tapped for mana[^\n]*(mill|discard|sacrifice)/`, 2026-12-18); a card
-- adding mana and then discarding would refute it.
--
-- `arriving` asks each as this board stands; `movable` leaves out whether the
-- move would end in the graveyard.
movable :: Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
movable sources pid gs =
  let options source = Production.manaOptionsOf (Just pid) source gs
      -- One object of a component, whatever number the payer announces.
      single component = case component of
        CostComponent.Sacrifice sacrifice -> CostComponent.Sacrifice sacrifice {Sacrifice.count = ObjectCount.Exactly (CostAmount.Fixed 1), Sacrifice.differentIn = Set.empty}
        _ -> component
      spent source option = foldMap (\component -> foldMap Claim.Type.pool (claimOf Map.empty pid source (single component) gs)) (filter ManaAbility.costFillsGraveyard (Cost.components (ManaOption.cost option)))
      filled source = foldMap (\option -> Set.union (spent source option) (if sacrificesItself source option then Set.singleton source else Set.empty)) (options source)
      -- A token on top of a merged permanent leaves the cards under it (CR 731.3).
      represented candidate = case foldMap (Foldable.toList . Game.componentsOf . Object.source) (Game.lookupObject candidate gs) of
        [] -> not (Game.isToken candidate gs)
        components -> Foldable.any (\component -> case component of MergeComponent.OfToken _ -> False; _ -> True) components
      joins candidate = represented candidate && Foldable.elem (Game.zoneOf candidate gs) [Just Zone.Battlefield, Just Zone.Hand] && fmap Object.owner (Game.lookupObject candidate gs) == Just pid
      -- Whether this route's resolution sacrifices its source, each clause's
      -- "if" asked with the cost's counters off it (Peat Bog's last one).
      sacrificesItself source option =
        let uncounted object component = case component of
              CostComponent.RemoveCountersFromThis (CountersOnThis.MkCountersOnThis kind (CostAmount.Fixed n) _) -> object {Object.counters = Map.adjust (\held -> Natural.minusSaturating held n) kind (Object.counters object)}
              _ -> object
            resolving = gs {GameState.objects = Map.adjust (\object -> Foldable.foldl' uncounted object (Cost.components (ManaOption.cost option))) source (GameState.objects gs)}
            happens clause = Foldable.all (Condition.holds (Projection.fullView resolving) (Projection.sourceContext resolving (Just pid) source) resolving source) (Clause.condition clause)
            sacrifices effect = case effect of
              Effect.Sacrifice sacrifice -> SacrificeEffect.ref sacrifice == ObjectRef.InSlot Binding.triggerSource
              _ -> False
         in Foldable.any (\(clause, _) -> Foldable.any sacrifices (Clause.effects clause) && happens clause) (ManaOption.steps option)
   in Set.filter joins (foldMap filled (Mana.sourceIds sources))

arriving :: Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
arriving sources pid gs = Set.filter (landsInGraveyard pid gs) (movable sources pid gs)

-- CR 614.6: whether sacrificing or discarding this, now, would end in `pid`'s
-- graveyard: not under Rest in Peace, nor for a permanent exiled if it would
-- leave.
landsInGraveyard :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Bool
landsInGraveyard pid gs candidate =
  let move = case Game.zoneOf candidate gs of
        Just Zone.Battlefield -> Event.sacrifice Settle.none pid candidate
        _ -> Monad.void (Event.discardReturning Settle.none DiscardCause.Ordinary Nothing pid candidate)
      held board = Natural.length (Game.cardsIn Zone.Graveyard pid board)
   in case Mana.foreseen move gs of
        Just ((), after) -> held after > held gs || Game.zoneOf candidate after == Game.zoneOf candidate gs
        Nothing -> True

-- CR 614.6: the permanents a mana ability could take whose replacement could
-- keep cards sacrificed or discarded for mana out of `pid`'s graveyard, for as
-- long as they stay: Samurai of the Pale Curtain. None where every other card
-- such an ability could take arrives there now.
diverters :: Mana.Sources -> PlayerId.PlayerId -> GameState.GameState -> Set.Set ObjectId.ObjectId
diverters sources pid gs =
  let replaces effect = case effect of
        ReplacementEffect.ZoneChangeR {} -> True
        _ -> False
      standing = Set.intersection (Mana.takeable sources) (GameState.battlefield gs)
      holding = if Set.null standing then Set.empty else Set.intersection standing (Replacement.replacersWhere replaces gs)
   in if Set.null holding || Foldable.all (landsInGraveyard pid gs) (Set.difference (movable sources pid gs) holding) then Set.empty else holding

-- `gs` with this card of `pid`'s in their graveyard, the plain move: nothing
-- replaces it and nothing sees it. A merged or melded permanent arrives as each
-- of its components (CR 713.8, 731.3), the first under its own id.
movedToGraveyard :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
movedToGraveyard = movedTo Zone.Graveyard

-- `movedToGraveyard` for this zone of `pid`'s, their graveyard or hand.
movedTo :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> GameState.GameState
movedTo zone pid gs card =
  let left = Game.removeFromZones card gs
      placed state oid object =
        let moved = Game.insertIntoZone zone LibraryPosition.defaultValue pid oid state
         in moved {GameState.objects = Map.insert oid object {Object.zone = zone} (GameState.objects moved)}
   in case Game.lookupObject card gs of
        Nothing -> gs
        Just object -> case Foldable.toList (Game.componentsOf (Object.source object)) of
          [] -> placed left card (Object.newIncarnation object)
          first : rest ->
            let apart component = Game.representComponent component (Object.newIncarnation object)
                arrive state component = let (oid, minted) = Game.freshObjectId state in placed minted oid (apart component)
             in Foldable.foldl' arrive (placed left card (apart first)) rest

-- The cards `movedTo` over these objects adds to the zone, on the board it
-- leaves.
arrivedCards :: Zone.Zone -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState -> Set.Set ObjectId.ObjectId
arrivedCards zone pid before after = Set.difference (Set.fromList (Game.cardsIn zone pid after)) (Set.fromList (Game.cardsIn zone pid before))

-- CR 601.2h: does a greater value of this variable feed the cost's own readers
-- of a graveyard or a hand (`selfFed`)? Plumb the Forbidden escaping by the
-- creatures it sacrifices, Infernal Harvest discarding a Swamp it returned: a
-- value can then be payable where a lesser one is not.
growthFeeds :: SlotName.SlotName -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Bool
growthFeeds slot = not . Set.null . zonesFed slot

-- The zones a greater value of this variable feeds readers of.
zonesFed :: SlotName.SlotName -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Set.Set Zone.Zone
zonesFed slot components =
  let feeding component = ManaAbility.costFills component /= costReads component && componentDemandGrowsWith slot component
   in Set.intersection (Set.fromList (Maybe.mapMaybe costReads components)) (Set.fromList (Maybe.mapMaybe ManaAbility.costFills (filter feeding components)))

-- The components a climb over this variable stops at, payability being monotone
-- in it over them: all, or all but the readers it feeds, which each value's own
-- gate then judges.
climbedOver :: SlotName.SlotName -> [CostComponent.CostComponent Keyword.Type.Keyword] -> [CostComponent.CostComponent Keyword.Type.Keyword]
climbedOver slot components =
  let fed = zonesFed slot components
   in filter (Foldable.all (\zone -> Set.notMember zone fed) . costReads) components

-- CR 107.6 / 701.26b: does this component untap a permanent?
costUntaps :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
costUntaps component = case component of
  CostComponent.UntapThis -> True
  CostComponent.TapPermanents turned -> TapPermanents.becoming turned == TapState.Untapped
  _ -> False

-- Does this part only tap or untap permanents?
turnsOnly :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
turnsOnly component = case component of
  CostComponent.TapThis -> True
  CostComponent.UntapThis -> True
  CostComponent.TapPermanents _ -> True
  _ -> False

-- CR 601.2h: does paying this part leave every untapped permanent it does not
-- itself tap there to be tapped for the rest of the cost?
leavesTaps :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
leavesTaps component = case component of
  CostComponent.TapForTotalPower payload -> TapForTotalPower.act payload == TotalPowerAct.Tap
  _ -> turnsOnly component || not (orderSensitive component)

-- Everything these components will spend out of a pool of objects, on whichever
-- axis each spends it (Parun.Types.ClaimAxis) -- what `jointlyPayable` asks
-- Hall's condition of, and what the MANA side is handed to ask it of these
-- claims and its sources' together.
claimsOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
claimsOf slots pid oid components gs = claimsOfGiven (Snapshot.onDemand gs) slots pid oid components gs

-- The same claims read off a snapshot of `gs` the caller already took.
claimsOfGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
claimsOfGiven board slots pid oid components gs = claimsUnder (const (board, gs)) slots pid oid components

-- The same claims, each read off the board `supposed` has it paid on.
claimsUnder :: Supposition -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> [Claim.Type.Claim]
claimsUnder supposed slots pid oid = Maybe.mapMaybe (\component -> let (on, state) = supposed component in claimOfGiven on slots pid oid component state)

-- `claimsOf`, and what the cost needs still there once its mana is made (CR
-- 601.2h, `stayingOf`): what a payment is handed to the MANA side with.
paymentClaimsOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
paymentClaimsOf slots pid oid components gs = paymentClaimsOfGiven (Snapshot.onDemand gs) slots pid oid components gs

paymentClaimsOfGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
paymentClaimsOfGiven board slots pid oid components gs = claimsOfGiven board slots pid oid components gs <> stayingOf board slots pid oid components gs

-- What these components need where it is and spend nothing of
-- (ClaimAxis.Staying): the source of one that cannot be paid without it, and the
-- cards or permanents one reveals, beholds, puts counters on or exiles from
-- wherever they are.
--
-- A card a mana ability sacrifices or discards is there for a craft or a forage,
-- in the graveyard they also draw on, and a token is not (CR 111.7). None is
-- milled for mana (CR 605.1a).
stayingOf :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
stayingOf board slots pid oid components gs = stayingUnder (const (board, gs)) board slots pid oid components gs

-- The same claims, what a part reveals or beholds read off the board `supposed`
-- has it paid on, where the cost may have returned the card first (`fedInto`).
stayingUnder :: Supposition -> Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [Claim.Type.Claim]
stayingUnder supposed board slots pid oid components gs =
  let staying candidates n = Claim.Type.MkClaim {Claim.Type.axis = ClaimAxis.Staying, Claim.Type.pool = Set.fromList candidates, Claim.Type.count = n, Claim.Type.selection = Nothing}
      candidatesOf component = case component of
        CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand (ObjectCount.Exactly (CostAmount.Fixed n)) criterion _) -> Just (staying (revealFromHandCandidates slots pid oid criterion (on component)) n)
        CostComponent.Behold behold ->
          let candidatesAt chosen = beholdCandidates chosen (Behold.cardZone behold) slots pid oid (Behold.whichObjects behold) (on component)
              typed family = Map.fromListWith (<>) (Foldable.concatMap (\subtype -> fmap (\candidate -> (candidate, Set.singleton (DifferingValue.MkSubtype subtype))) (candidatesAt (Just subtype))) (beholdableTypes slots pid oid behold family (on component)))
           in Just $ case Behold.chosenType behold of
                Nothing -> staying (candidatesAt Nothing) (Behold.count behold)
                -- The type is chosen as the cost is paid, so any one the
                -- objects left still share serves.
                Just family -> (staying (Map.keys (typed family)) 1) {Claim.Type.selection = Just (Selection.SharingOne (Behold.count behold) (typed family))}
        CostComponent.BeholdAndExile criterion -> Just (staying (beholdCandidates Nothing Zone.Hand slots pid oid criterion (on component)) 1)
        CostComponent.Blight blight -> Just (staying (maybe (Blight.payable pid gs) (\chosen -> plainCounterPool board slots oid chosen pid gs) (BlightCost.plain blight)) 1)
        CostComponent.ExileMaterials materials ->
          let criterion = ExileMaterials.whichObjects materials
              others = filter (\candidate -> Set.notMember candidate arrivals) (materialCandidates slots pid oid criterion gs)
              cards = filter (\candidate -> candidate /= oid && Set.member candidate (arrivedCards Zone.Graveyard pid gs filled)) (exileCandidates slots pid oid yourGraveyard criterion filled)
           in Just $ case ExileMaterials.sharing materials of
                Nothing -> staying others (Natural.minusSaturating (ExileMaterials.count materials) (Natural.length cards))
                -- One group holding a value in common, Behold's above. A card
                -- the mana puts in the graveyard joins it under an id of its
                -- own, no source having to stay for it.
                Just trait ->
                  let valuesIn = sharedValuesOf trait gs
                      valuesAfter = sharedValuesOf trait filled
                      arrived = snd (Traversable.mapAccumL (\state card -> let (minted, next) = Game.freshObjectId state in (next, (minted, valuesAfter card))) filled cards)
                      held = fmap (\candidate -> (candidate, valuesIn candidate)) others
                      values = Map.fromList (held <> arrived)
                   in (staying (Map.keys values) 1) {Claim.Type.selection = Just (Selection.SharingOne (ExileMaterials.count materials) values)}
        CostComponent.Forage foods
          | Natural.length (Forage.exileCandidates pid filled) >= 3 -> Nothing
          | otherwise -> Just (staying (filter (admitsFood pid oid foods gs) (Forage.foodCandidates pid gs)) 1)
        _ -> Nothing
      on component = snd (supposed component)
      arrivals = arriving (midPaymentSources pid gs) pid gs
      filled = Foldable.foldl' (movedToGraveyard pid) gs arrivals
   in (if rootedIn components then (staying [oid] 1 :) else id) (Maybe.mapMaybe candidatesOf components)

-- CR 118.3: a player can't pay a cost without the resources to pay it fully. The
-- mana part AND every component, measured against the CURRENT state, before any
-- part is paid -- CR 601.2g gives the mana window BEFORE CR 601.2h's payment, so
-- a Mountain tapped for mana is still there to be sacrificed afterwards.
--
-- LIFE is measured across the two halves rather than within each, a mana symbol
-- being payable with life by CR 107.4f or K'rrik, Son of Yawgmoth: measured
-- separately, {G/P} plus "pay 2 life" reads as payable at 3. OBJECTS go the same
-- way, through `jointlyPayable`. Within one cost that is CR 118.3; a Phyrexian
-- Tower's cost beside Village Rites' is CR 118.10. Both are handed ACROSS the halves,
-- since a Phyrexian Tower tapped for {B} has already eaten the creature Village
-- Rites' additional cost then wants.
--
-- SLOTLESS, and exactly so rather than as a shortcut: every caller is a special
-- action or CR 118.12's resolution-time payment, and no announcement stands
-- behind either, so there is no binding a criterion could read (Parun.CardSpec's
-- SlotlessCostFramed). The gates that DO sit in front of an announcement take
-- their slots as an argument (canPaySomeCompletion below).
--
-- The SUBJECT is the caller's, `pay`'s reason: this gate and the payment behind
-- it have to ask CR 106.6 the same question, or an action Overgrown Zealot's
-- mana can pay for is never offered. A special action acting on an object of
-- its payer's passes it, and the cost is payable only without taking it
-- (`actionClaimsOf`); the rest are ForNeither.
canPay :: PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPay = canPayReading Map.empty

-- `canPay` for a combat toll, whose parts CR 508.1j and CR 509.1f pay in any
-- order: payable as `canPay` measures it, or with its mills paid FIRST -- the
-- rest measured against the board those mills leave, so a toll's own mill
-- feeds its graveyard exile (`payTagged` pays in that order). CR 601.2h's
-- second pass puts a spell's mill last, which is why `canPay` itself does not
-- ask this. The combat-cost scenario
-- cr-508-1j-milling-first-feeds-the-exile-a-tithe-of-ashes-attacks is the
-- proof.
--
-- The milled board is the plain move, read off the library as `Event.millFrom`
-- takes it: a replacement redirecting the mill (CR 614.1a) is the payment's
-- refusal rather than the gate's, which a stretch the mill leaves survives
-- (`payTagged`). Every mill goes first or none does, and the milled cards land
-- in library order where CR 404.3 lets the owner arrange them; both are
-- FENCES, no toll in `data/cards/` printing two mills or a part reading the
-- graveyard's top.
canPayToll :: PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPayToll pid oid cost gs =
  let millOf component = case component of
        CostComponent.MoveTopOfLibrary move
          | MoveTopOfLibrary.destination move == Zone.Graveyard -> Just (MoveTopOfLibrary.count move)
        _ -> Nothing
      (mills, rest) = List.partition (Maybe.isJust . millOf) (Cost.components cost)
      milled = List.genericTake (Foldable.sum (Maybe.mapMaybe millOf mills)) (Game.cardsIn Zone.Library pid gs)
      millsFirst =
        not (Foldable.null mills)
          && Foldable.all (\component -> canPayComponent Map.empty pid oid component gs) mills
          && canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid oid cost {Cost.components = rest} (Foldable.foldl' (movedToGraveyard pid) gs milled)
   in canPay (PaymentSubject.ForNeither Nothing ManaNarrowing.none) pid oid cost gs || millsFirst

-- `canPay` with a slot map its components' criteria read, which is CR 118.12's
-- resolution-time payment: the resolving object's slots, so Calim, Djinn
-- Emperor's "two OTHER cards named Calim" can exclude the card its own discard
-- cost moved (Binding.discardedCard). `payReading` is the payment it measures,
-- which takes out what `subject` can't pay as this does.
canPayReading :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPayReading slots subject pid oid stated gs =
  let swept = midPaymentSources pid gs
      -- CR 601.2f: a computed payment is what the board at hand makes it.
      fixed = fixComputedLife pid oid gs stated
      components = Cost.components stated
      totals = Maybe.maybeToList (Cost.mana stated)
      owesLife = lifeOwedBy pid oid gs components > 0 || Foldable.any (Mana.spendsLife ManaSpending.AsProduced) totals || Mana.sourcePayingLife swept
   in canPayFrom False swept slots subject pid oid stated gs
        || not (Foldable.all requiresNoMana totals)
          && Foldable.any
            (\(board, from) -> canPayFrom True from slots subject pid oid fixed board)
            (madeFirst subject (midPaymentSources pid) (couldReach subject ManaSpending.AsProduced (Foldable.any (offersSubstitutes . statedSubstitutions components slots pid oid gs) totals) totals pid) owesLife (Foldable.any costReadsGraveyard components) (Mana.typesNamed ManaSpending.AsProduced totals swept) (mostAsked totals) (claimsOf slots pid oid components gs) [oid] swept pid gs)

-- `canPayReading` on this board alone, `sources` its midPaymentSources; `opened`
-- where the board is one an open mana window left (`madeFirst`), so a cost
-- asking for no mana, which opens none, is not asked of it.
canPayFrom :: Bool -> Mana.Sources -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPayFrom opened sources slots subject pid oid stated gs = case withoutForbiddenPayments slots subject pid oid gs stated of
  Nothing -> False
  Just Cost.MkCost {Cost.mana = Nothing} -> False
  Just cost@Cost.MkCost {Cost.mana = Just manaCost} ->
    -- CR 701.67a's taps, weighed against the cost's own components as
    -- canPaySomeCompletionGiven weighs them: `any` entry of the offer, each
    -- entry's residual mana beside the union of the components, on the board at
    -- hand and then on those the mana abilities could leave (`afterMana`).
    --
    -- No printed CR 118.14 clause reaches a caller of this one -- what reaches
    -- here is a special action's cost and CR 118.12's resolution-time payment --
    -- so the mana is spent as it is. Which CR 106.6-restricted mana is a supply
    -- is the subject's question.
    --
    -- The energy committed is a fence: no special action or CR 118.12 cost in
    -- data/cards/ pays energy.
    let (pcs, off) = Projection.projectBoard gs
        grants = Projection.controlGrants gs
        board = Snapshot.given pcs off grants gs
        costClauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) pid subject gs
        later = if requiresNoMana manaCost then [] else afterMana slots oid sources board pid gs
        payableWith (residual, extra) =
          let components = afterDraws board slots pid oid (not (requiresNoMana manaCost)) (Cost.components cost <> substituteComponents extra) gs
              under = payableUnder (actionClaimsOf subject gs) board slots pid oid components gs
              payable supposed claims = Mana.canPayCommittingGiven subject ManaSpending.AsProduced costClauses sources pcs pid (lifeOwedBy pid oid gs components) (energyOwedBy components) (counterClaimsUnder supposed slots pid oid components) claims residual gs
              -- A graveyard the mana abilities fill gives the cost cards theirs
              -- would otherwise take from it, and the counters they put
              -- likewise.
              afterwards = Foldable.any (\supposed -> Foldable.any (payable supposed) (under supposed)) later
              standing = const (board, gs)
           in not (opened && requiresNoMana residual) && case under standing of
                Just claims -> payable standing claims || (Foldable.any costFedByMana components && afterwards)
                Nothing -> afterwards
     in Foldable.any payableWith (statedSubstitutions (Cost.components cost) slots pid oid gs manaCost)

-- CR 601.2g-h: a cost's components less the discards that the mana abilities
-- activated before the payment may draw the cards for (CR 605.1b), where the
-- components can't be paid as the board stands: a hand too short for one is no
-- bar while Mana.mayDrawMidPayment holds, and CR 734.1 reverses the payment if
-- it stays short. Only a discard stating no quality, a shared name being one
-- and different names another: the drawn card is face down (CR 121.8). The
-- scenario ormos-archive-keeper-cannot-discard-a-card-drawn-for-its-mana.
afterDraws :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Bool -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [CostComponent.CostComponent Keyword.Type.Keyword]
afterDraws board slots pid oid paysMana components gs =
  let discardsAnyCards component = case component of
        CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly _) criterion _ sharing axes) -> not (Filter.statesAQuality criterion) && Maybe.isNothing sharing && Set.null axes
        _ -> False
   in if paysMana && Foldable.any discardsAnyCards components && Mana.mayDrawMidPayment gs && not (componentsPayableGiven board slots pid oid components gs)
        then filter (not . discardsAnyCards) components
        else components

-- How many times may this player activate this mana ability, right now, and what
-- does one activation spend? CR 605.3b keeps a mana ability off the stack, so
-- nothing here comes from Activatable.activatable and every restriction that window
-- applies has to be applied here instead.
--
-- Two of them are read off the ability's OWN activation cost (CR 602.2b):
-- CR 118.3's payability and CR 302.6's settle. NEITHER is a fact about the
-- permanent alone -- CR 107.5 bars a tapped permanent from paying {T} and says
-- nothing about a cost without one, and CR 302.6 gates only a cost holding {T}
-- or {Q} -- so both are asked per ROUTE rather than of the source.
--
-- `canPay` above, with the mana half asked through Mana.supplyCapacity rather
-- than through this function: asking back through the plain capacity would not
-- terminate -- Transmogrant Altar's "{B}, {T}, Sacrifice a creature" would ask
-- whether its own {B} is payable by a walk that asks the same of the Altar --
-- and Mana.ForSupply cuts that question, the mana being carried as a DEMAND one
-- level up instead.
--
-- CR 118.3 wants the Mana.ForOffer read, the same sentence Mana.manaSourcesGiven
-- applies to a Phyrexian Tower with no creature to give: an activation whose mana
-- part nothing on the board pays is not an offer, and offering it costs a player
-- a priority action that changes nothing. `payManaExcept`'s in-payment window is
-- judged against this same list, so the gate and that window agree about which
-- routes a mana ability's own payment may take (CR 605.3a).
--
-- The CLAIMS and the LIFE ride along with the count, which alone is a fact about
-- this source in isolation: two sources whose costs both sacrifice a creature
-- each answer 1 beside one creature. Both are ONE activation's, unscaled.
--
-- CR 601.2f's TOTAL and not the printed route, which CR 602.2b makes an
-- activation cost's rule as much as a spell's: Heartstone's "activated abilities
-- of creatures cost {1} less" reaches Coal Golem's "{3}, Sacrifice this
-- creature: Add {R}{R}{R}", and a gate reading {3} refuses an activation the
-- rules charge {2} for. `manaActivationAdjustments` is the gather, and
-- Cost.tapForManaWith charges the same total off the same one.
manaActivations :: Mana.Capacity
manaActivations = regathering (\measure pcs pid oid cost restrictions ability gs -> manaActivationsGiven (PlayerEffect.applying pid gs) measure pcs pid oid cost restrictions ability gs)

-- This capacity, which answers Mana.ForSupplyOn out of what that board holds.
regathering :: Mana.Capacity -> Mana.Capacity
regathering capacity measure = case measure of
  Mana.ForSupplyOn pid board ->
    let (pcs, off) = Projection.projectBoard board
     in manaActivationsFor (Projection.controlGrants board) (ActivationProhibition.gathered board) (PlayerEffect.applying pid board) pcs off pid board Mana.ForSupply
  Mana.ForOffer -> capacity measure
  Mana.ForSupply -> capacity measure

-- The same capacity given the player effects the CALLER has already gathered.
-- `manaActivationAdjustments` is a walk of everything in play asking each what
-- player abilities it prints, and it does not depend on which route is being
-- measured -- so a caller that asks per ROUTE of per PERMANENT took an identical
-- one every time, which is one more per-permanent O(N) walk inside
-- Action.legalActions' own loop; see #1073, which an allocation guard caught.
-- Not implemented: nothing asserts it stays hoisted (gap #578).
--
-- PARTIALLY APPLIED, which is the whole of the hoist: one closure carrying one
-- thunk, so every route the sweep under it measures shares the one walk.
--
-- IT MUST BE `PlayerEffect.applying pid gs`'s OWN ANSWER for the pid and the
-- board this is then called with, exactly as `pcs` must be that board's
-- projection; the wrapper above is what a caller with no list of its own uses.
--
-- Each row carries the SOURCE that printed it, which the gather under this needs
-- and no reader here reads: see Parun.Engine.PlayerEffect.matchesObjectFrom.
manaActivationsGiven :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> Mana.Capacity
manaActivationsGiven effects = regathering $ \measure pcs pid oid cost restrictions ability gs ->
  manaActivationsFor (Projection.controlGrants gs) (ActivationProhibition.gathered gs) effects pcs (Projection.projectOffBoard gs) pid gs measure pcs pid oid cost restrictions ability gs

-- The same capacity given the board walks a mana-source sweep would otherwise
-- take per route: `grants` MUST be `Projection.controlGrants gs`'s answer and
-- `rows` `ActivationProhibition.gathered gs`'s, for the board this is called
-- with, as `effects`, `pcs` and `off` (Mana.candidatesGiven's) must be. Partially applied for the same reason, so a sweep
-- over every permanent shares one walk of each (#6432).
--
-- `pid`'s board as one closure: `grants`, `rows` and `effects` as above, and
-- the supply sweep under this very capacity, which CR 118.3's read of a route's
-- own mana part pays from. Taken once, so an offer sweep over N mana-eating
-- sources (Rakdos Signet) asks N payments of one sweep and not one sweep each
-- (#9296). The knot holds because the sweep asks ForSupply alone
-- (Mana.supplyCapacity), which never reads it.
manaActivationsFor :: [Projection.ControlGrant] -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.Type.ActivationProhibition)] -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Mana.Capacity
manaActivationsFor grants rows effects pcs off pid gs =
  let capacity = regathering (manaActivationsOn grants rows effects (Mana.supplySourcesGiven capacity grants pcs off pid gs))
   in capacity

-- The same capacity given that sweep, `sources`, which MUST be
-- manaActivationsFor's for the pid and the board this is called with.
manaActivationsOn :: [Projection.ControlGrant] -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.Type.ActivationProhibition)] -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> Mana.Sources -> Mana.Capacity
manaActivationsOn grants rows effects sources measure pcs pid oid printedCost restrictions ability gs =
  let -- A supply is charged no reduction reaching only the nth activation of a
      -- turn (Tezzeret, Betrayer of Flesh): each route asked alone would take
      -- it, and one activation can. `chargedNext` is what that one is charged.
      (nth, always) = List.partition (PlayerEffect.reducesNthActivation . snd) effects
      counted = case measure of
        Mana.ForOffer -> effects
        Mana.ForSupply -> always
        Mana.ForSupplyOn _ _ -> always
      adjustments = manaActivationAdjustmentsGiven counted pid ability oid gs
      riderGrants = PlayerEffect.keywordRiderGrantsGiven effects (ActivatedAbility.keyword =<< ability) oid gs
      -- The COMPONENT half of CR 601.2f, applied here so every conjunct below
      -- measures the components an effect added as well as the printed ones. The
      -- MANA half is `charged`, every total it could come to, because CR 118.7e
      -- and CR 601.2f leave two choices inside it that nobody has made yet.
      --
      -- CR 107.3a: an X in a COMPONENT is announced only as the ability is
      -- activated (tapForManaWith's Prompt.ChooseX), so the gate asks whether
      -- SOME activation is payable, measuring it at X = 0, which no larger X
      -- charges less than. Springjack Pasture's "Sacrifice X Goats" is offered
      -- beside no Goat
      -- (data/scenarios/mana/cr-107-3a-405-6c-springjack-pasture-*).
      --
      -- CR 101.2 / 602.2b: and without what an effect forbids paying toward a
      -- mana ability (Yasharn, Implacable Earth's life and sacrifices, its
      -- ruling's Lithoform Blight), CR 118.6's unpayable Nothing where none
      -- of it is payable, so both readers refuse the route alike.
      adjusted = plusComponents adjustments (CostAmount.Engine.substituteAnnounced Binding.variableX 0 printedCost)
      cost = Maybe.fromMaybe adjusted {Cost.mana = Nothing} (withoutForbiddenPayments Map.empty (PaymentSubject.Activating oid AbilityKind.ManaAbility (ActivatedAbility.name =<< ability) Nothing ManaNarrowing.none) pid oid gs adjusted)
      -- CR 118.3 asked of the route's OWN mana part, which is the one conjunct
      -- the two readers differ on. Mana.ForSupply models that mana as a DEMAND
      -- instead (Mana.payableResolutionsGiven), so asking it here would both
      -- double-charge the route and recurse forever -- an Altar asking whether
      -- its own {B} is payable by a walk that asks the same of the Altar. CR
      -- 118.6's Nothing is still unpayable under both.
      charged = chargedUnder adjustments
      chargedUnder adjusting = foldMap (ListUtils.nubOrd . totalManas adjusting . Mana.substituteX 0) (Cost.mana cost)
      chargedNext = case measure of
        Mana.ForOffer -> []
        Mana.ForSupply
          | Foldable.null nth || reduced == charged -> []
          | otherwise -> reduced
        Mana.ForSupplyOn _ _ -> []
      reduced = chargedUnder (manaActivationAdjustmentsGiven effects pid ability oid gs)
      payable = case measure of
        Mana.ForOffer -> Foldable.any (\(counters, claims) -> manaPartPayable sources pcs charged pid oid (ActivatedAbility.name =<< ability) (manaAbilityNarrowing ability) cost counters claims gs) (ways (Cost.mana cost))
        Mana.ForSupply -> supplied
        Mana.ForSupplyOn _ _ -> supplied
      supplied = Maybe.isJust (Cost.mana cost) && Maybe.isJust (under (const (board, gs)))
      board = Snapshot.onDemand gs
      under = payableUnder [] board Map.empty pid oid (Cost.components cost) gs
      -- The claims of the components on each board they can be paid on: this one,
      -- else those the mana paying the route could leave (`afterMana`), as
      -- Pili-Pala tapped for the {2} of its own "{2}, {Q}" is there to untap.
      -- Mana.ForSupply asks the board at hand alone, a tap and an untap in turn
      -- being Mana.turnsOf's.
      claiming supposed = fmap ((,) (counterClaimsUnder supposed Map.empty pid oid (Cost.components cost))) (under supposed)
      ways mana = case (claiming (const (board, gs)), mana) of
        (Just claims, _) -> [claims]
        (Nothing, Just manaCost) | not (requiresNoMana manaCost) -> Maybe.mapMaybe claiming (afterMana Map.empty oid sources board pid gs)
        _ -> []
      leftOf = maybe id min (ActivationRestriction.activationsLeft oid ability restrictions riderGrants gs)
   in if payable
        && sicknessOkGiven grants pcs pid oid cost gs
        -- CR 701.35a's "its activated abilities can't be activated", which reaches a
        -- mana ability too. Here rather than in Mana.manaSourcesGiven, because this
        -- is what BOTH of CR 605.3a's windows consult -- sickness's position above.
        && not (Detain.detained oid gs)
        -- CR 101.2 over CR 605.3a's permission: an effect aimed at this
        -- permanent saying its activated abilities can't be activated -- printed
        -- (Arrest) or stored by a resolution (Deadlock Trap). Here for detain's
        -- reason -- this is what BOTH of CR 605.3a's windows consult -- and
        -- asked as ManaAbility, which is the only kind
        -- reaching this function. A row naming NonManaAbility is therefore no
        -- answer here, which is exactly what Realmbreaker's Grasp's "unless
        -- they're mana abilities" says.
        && not (ActivationProhibition.prohibitedGiven pcs grants rows (Game.abilityFacts AbilityKind.ManaAbility ability) oid gs)
        -- CR 602.5's player-axis prohibition (Sen Triplets), read here for
        -- detain's reason: the sentence carves no mana ability out where CR
        -- 702.61b does, so both of CR 605.3a's windows owe it. The facts are
        -- what a row's criteria compare (Kang the Conqueror's power-up); no
        -- mana ability in data/cards/ is under power-up, so on this road that
        -- is a regression fence rather than a proof. Asked as ManaAbility, so a
        -- row naming NonManaAbility (Yuriko, Blade of the Mighty) is no answer
        -- here.
        && not (PlayerEffect.prohibitsActivatingGiven (Game.abilityFacts AbilityKind.ManaAbility ability) oid gs effects)
        -- CR 602.5's printed "activate only ..." rider, which CR 605.1's own sentence
        -- keeps on a mana ability -- a timing restriction does not stop an ability
        -- being one. Here for sickness's and detain's reason, and it is the reason
        -- this argument is threaded from the ABILITY all the way down (CR 605.3a):
        -- Parun.Engine.Activate refuses a mana ability one conjunct before it reads
        -- the rider, so a rider read only there is a rider nothing reads.
        --
        -- CR 109.4a and CR 113.8 make `pid` the rider's "you": a mana ability's
        -- controller is the player activating it, which Mana Cache's "during
        -- their turn" reads (data/scenarios/mana/cr-605-3a-bob-pays-for-his-spell-from-alice-s-cache-and-not-from-her-workhorse.json). CR 602.1b's
        -- other instruction, who may activate at all, is Mana.routeAccess.
        --
        -- Relaxed by the grants reaching it as Parun.Engine.Activatable's is:
        -- Elvish Refueler's over Loot, the Pathfinder's exhaust mana ability,
        -- which data/scenarios' elvish-refueler cases prove.
        && ActivationRestriction.riderOk pid oid ability restrictions riderGrants gs
        then
          Activations.MkActivations
            { -- CR 602.5b: no more than a counted rider leaves (Ronin, Shadow
              -- Stalker's once each turn, whatever its life cost allows).
              Activations.times = leftOf (repeatsOf pid oid cost gs),
              Activations.claims = claimsOf Map.empty pid oid (Cost.components cost) gs,
              Activations.life = lifeOwedBy pid oid gs (Cost.components cost),
              Activations.harms = harmOf pid oid ability gs,
              Activations.energy = energyOwedBy (Cost.components cost),
              Activations.takes = counterClaimsOf Map.empty pid oid (Cost.components cost) gs,
              Activations.charges = charged,
              Activations.chargesNext = chargedNext,
              Activations.counters = 0,
              Activations.carried = 0,
              Activations.rooted = rootedIn (Cost.components cost),
              Activations.untaps = Foldable.elem CostComponent.UntapThis (Cost.components cost),
              Activations.turned = leftOf (repeatsOf pid oid cost {Cost.components = filter (not . turnsOnly) (Cost.components cost)} gs),
              Activations.needs = Set.empty
            }
        else Mana.noActivations

-- CR 601.2f's adjustments for a MANA ability's activation cost, gathered where
-- CR 605.3b leaves no stack window for Parun.Engine.Activate to gather them in.
--
-- NO TARGETS either, and CR 605.1a is why there can be none: a mana ability
-- "doesn't target", so the set a reducer would be asked about is empty by the
-- rule rather than by this caller's position.
--
-- The rule-702 stamp IS threaded, off the route's own ability
-- (Production.manaRoutesOfGiven), because CR 702.177a's exhaust is printed on the
-- ability rather than minting one and a mana ability can carry it -- Loot, the
-- Pathfinder's "Exhaust -- {G}, {T}: Add three mana of any one color" is the
-- pool's, and Boom Scholar's "exhaust abilities of other permanents you control"
-- is what would name it. A family-minted ability could not reach here (CR
-- 605.1a: one adds mana, targets nothing and is no loyalty ability, which
-- cycling's card movement rules out), so this argument was exact while exhaust
-- did not exist.
--
-- LoyaltyKind.NonLoyaltyAbility is exact rather than elided for the same reason
-- and off the same rule: CR 605.1a's third criterion is "it's not a loyalty
-- ability", so nothing reaching this function can be one, and Carth the Lion's
-- addition spares every activation gathered here -- including a planeswalker's
-- granted mana ability (A Realm Reborn).
--
-- AbilityKind.ManaAbility is the THIRD criterion, and the Nothing above could
-- never have stood in for it: no rule-702 provenance is equally true of every
-- ordinary activated ability arriving through Parun.Engine.Activate, while
-- everything reaching this function is a mana ability by CR 605.1a -- which is
-- what makes Suppression Field's "unless they're mana abilities" and Zirda, the
-- Dawnwaker's "that aren't mana abilities" spare every activation gathered here,
-- the increase side and the reduction side of one rider.
manaActivationAdjustments :: Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
manaActivationAdjustments ability pid oid gs = manaActivationAdjustmentsGiven (PlayerEffect.applying pid gs) pid ability oid gs

-- The same gather off a hoisted effect list; see manaActivationsGiven.
manaActivationAdjustmentsGiven :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ObjectId.ObjectId -> GameState.GameState -> CostAdjustments.CostAdjustments
manaActivationAdjustmentsGiven effects pid ability = PlayerEffect.activationCostAdjustmentsGiven effects pid Set.empty (Game.abilityFacts AbilityKind.ManaAbility ability)

-- CR 107.3 / 602.2b: a mana ability's payment, with its printed {X} kept
-- (`announcing`) for Rosheen Meanderer's mana: Wizard's Rockets' "{X}, {T},
-- Sacrifice this artifact". The ability's own cost and not the route's, which
-- a caller may have substituted already (Cost.tapForManaWith's `payableAt`).
manaAbilityNarrowing :: Maybe (ActivatedAbility.ActivatedAbility Card.Type.Card (GrantedAbility.GrantedAbility Card.Type.Card)) -> ManaNarrowing.ManaNarrowing
manaAbilityNarrowing = maybe ManaNarrowing.none (\ability -> announcing (ActivatedAbility.cost ability) ManaNarrowing.none)

-- CR 118.3 asked of a mana ability's own MANA part, and the one read
-- manaActivations makes that could ask itself. Nothing is CR 118.6's unpayable
-- cost -- an object with no mana cost -- and is `canPay`'s own first arm; an
-- EMPTY total is payable with no walk at all, which is most of `data/cards/`
-- and is what keeps a whole-board walk off the tap-for-mana path.
--
-- The life and the claims are the components', because CR 118.3's "fully"
-- reaches across the two halves of one cost -- the same handoff `canPay` makes.
-- The narrowing keeps the ability's printed {X} (`manaAbilityNarrowing`), which
-- the cost here no longer has.
--
-- ANY total CR 601.2f could reach (`charged`, manaActivationsOn's), canPaySomeCompletionGiven's posture: the
-- reduction's hybrid halves (CR 118.7e) and the order of several reductions are
-- the payer's, unmade at this moment, so a cost this refuses has to be one NO
-- resolution could have paid.
manaPartPayable :: Mana.Sources -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [ManaCost.ManaCost] -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> ManaNarrowing.ManaNarrowing -> Cost.Cost Keyword.Type.Keyword -> [CounterClaim.CounterClaim Keyword.Type.Keyword] -> [Claim.Type.Claim] -> GameState.GameState -> Bool
manaPartPayable sources pcs charged pid oid named narrowing cost counters claims gs =
  let subject = PaymentSubject.Activating oid AbilityKind.ManaAbility named Nothing narrowing
      costClauses = Mana.costClausesFor ManaSpending.AsProduced (Mana.sourceClauses sources) pid subject gs
   in Foldable.any (Foldable.null . ManaCost.unwrap) charged
        || Foldable.any
          ( \totalled ->
              Mana.canPayCommittingGiven
                subject
                ManaSpending.AsProduced
                costClauses
                sources
                pcs
                pid
                (lifeOwedBy pid oid gs (Cost.components cost))
                (energyOwedBy (Cost.components cost))
                counters
                claims
                totalled
                gs
          )
          charged

-- How many times IN A ROW a cost already known to be payable once could be paid
-- -- what makes Ashnod's Altar beside two creatures two mana activations, and
-- Treasonous Ogre ("Pay 3 life: Add {R}") at 20 life six.
--
-- The SMALLEST ceiling the cost's resources impose (CR 118.3's "fully"). Four
-- are counted, each totalled over the WHOLE cost: OBJECTS, through
-- Parun.Engine.Claim.repeats, so two components drawing on one pool do not each
-- get it -- untapped-ness is one such pool (ClaimAxis.Tapping), which is what
-- makes Heritage Druid beside nine untapped Elves three activations and nine
-- mana; LIFE, through CR 119.4, so the ceiling is the life total divided by
-- `lifeOwedBy`; ENERGY, through CR 107.14, the same division by `energyOwedBy`
-- -- Synthetic Dynamo Conduit at three energy is three activations; and the
-- COUNTERS, CR 122.1's marker, through Claim.counterRepeats -- Workhorse's four
-- +1\/+1 counters are four activations and four mana.
--
-- Each totalled and then DIVIDED for one reason: two components spending the same
-- resource would each get the whole of it if they were asked separately, which
-- would OVERSTATE, and this function's whole direction is the other way.
--
-- Anything else is `uncountedCeiling`'s, one component at a time: a THRESHOLD
-- on an aggregate there counts the disjoint selections reaching it, and most
-- of the rest cap the answer at 1. A cost imposing no ceiling at all -- a CR
-- 701.68a blight alone, which a player controlling a creature can pay any
-- number of times -- answers 1 too, an understatement and the safe direction
-- below. A cost of mana ALONE (Orochi Leafcaller's {G}) is limited by nothing
-- here and answers Mana.unlimitedRepeats: a mana part is a demand the supply walk
-- charges once per activation, and Mana.repeatsWithin holds the count to what
-- that walk could use, save where Mana.converts takes the route off the walk.
-- One costing {0} is limited by nothing at all (Mana.endless). An announced {X}
-- in it answers 1, each activation announcing its own. The offer paths (Mana.manaSourcesGiven, tapForMana) read
-- only whether the count exceeds 0.
--
-- Understating is the safe direction, and why the uncounted components cap
-- rather than divide: a supply too large offers a cast that then cannot be paid,
-- and an offer that changes nothing is offered again forever.
--
-- Both ceilings are this source asked ALONE against the untouched board; where
-- something else IS spending they are loose, and Parun.Engine.Mana's joint
-- question across sources tightens them.
repeatsOf :: PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Natural.Type.Natural
repeatsOf pid oid cost gs =
  let components = Cost.components cost
      claims = claimsOf Map.empty pid oid components gs
      objectCeiling = if Foldable.null claims then [] else [Claim.repeats claims]
      lifeCeiling = case lifeOwedBy pid oid gs components of
        0 -> []
        owed -> [div (lifeTotalOf pid gs) owed]
      energyCeiling = case energyOwedBy components of
        0 -> []
        owed -> [div (Game.energyOf pid gs) owed]
      removals = counterClaimsOf Map.empty pid oid components gs
      counterCeiling = if Foldable.null removals then [] else [Claim.counterRepeats removals]
      ceilings = objectCeiling <> lifeCeiling <> energyCeiling <> counterCeiling <> Maybe.mapMaybe (uncountedCeiling pid oid claims gs) components
   in case Cost.mana cost of
        Nothing -> 1
        Just (ManaCost.MkManaCost symbols)
          | Foldable.elem ManaSymbol.Variable symbols -> 1
          | otherwise -> case ceilings of
              []
                | not (Foldable.null components) -> 1
                | otherwise -> Mana.unlimitedRepeats
              limits -> Foldable.minimum limits

-- The ceiling ONE component imposes that `repeatsOf`'s four totals do not
-- already carry, or Nothing where one of them does or where it spends nothing
-- that runs out. 1 for every resource this module cannot count, and for two it
-- need not. EXACT for CR 107.5's {T}, CR 107.6's {Q} and CR 606.4's loyalty (CR
-- 606.3 allows one loyalty ability per turn whatever the counters allow).
--
-- `claims` are the whole cost's, which a threshold arm reads to learn whether
-- it is the only component drawing on its pool.
--
-- EXHAUSTIVE with no wildcard, this module's posture, and -Werror makes it.
uncountedCeiling :: PlayerId.PlayerId -> ObjectId.ObjectId -> [Claim.Type.Claim] -> GameState.GameState -> CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Natural.Type.Natural
uncountedCeiling pid oid claims gs component =
  let -- `thresholdRepeats` where this is the ONLY claim on its axis, and 1 where
      -- another component of the cost draws on it too: the selections would then
      -- have to leave that component its share, which this count cannot see.
      alone axis threshold amounts =
        if Natural.length (filter ((== axis) . Claim.Type.axis) claims) == 1
          then thresholdRepeats (toInteger threshold) amounts
          else 1
   in case component of
        -- Zero, not the 1 the uncounted components take: an unannounced X cannot be
        -- paid even once (`canPayComponent`). Unreachable, since `manaActivations`
        -- asks canPayComponent of every component before reaching `repeatsOf`.
        _ | componentUnannounced component -> Just 0
        -- 1 for a group kept apart, whose repeats `objectCeiling` overstates
        -- (Claim.repeats): an UNDERSTATEMENT and the header's safe direction.
        CostComponent.Sacrifice sacrifice | not (Set.null (Sacrifice.differentIn sacrifice)) -> Just 1
        -- Counted by `objectCeiling`.
        CostComponent.Sacrifice {} -> Nothing
        CostComponent.SacrificeThis -> Nothing
        CostComponent.ReturnThis -> Nothing
        CostComponent.ReturnPermanents {} -> Nothing
        CostComponent.ExilePermanents {} -> Nothing
        CostComponent.Unattach _ -> Nothing
        -- 1 where the cards must share a value or differ in one, Sacrifice's
        -- different names above.
        CostComponent.DiscardCards discard | Maybe.isJust (DiscardCards.sharing discard) || not (Set.null (DiscardCards.differentIn discard)) -> Just 1
        CostComponent.DiscardCards {} -> Nothing
        CostComponent.DiscardThis _ -> Nothing
        CostComponent.RevealThis -> Nothing
        CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
        CostComponent.MoveCardsFromHand {} -> Nothing
        -- 1 where the cards must share a value, DiscardCards' arm above.
        CostComponent.MoveCardsFromGraveyard move | Maybe.isJust (MoveCardsFromGraveyard.sharing move) -> Just 1
        CostComponent.MoveCardsFromGraveyard {} -> Nothing
        -- 1, and counted by none of the four totals: `claimOf` states no claim for
        -- this component either, Forage's answer below and for its reason. An
        -- UNDERSTATEMENT and the header's safe direction.
        CostComponent.ExileMaterials {} -> Just 1
        CostComponent.ExileTopFromGraveyard _ -> Nothing
        CostComponent.PutExiledIntoGraveyard _ -> Nothing
        CostComponent.MoveThisFrom _ -> Nothing
        -- Counted by `objectCeiling` too, the library being this claim's pool.
        CostComponent.MoveTopOfLibrary _ -> Nothing
        CostComponent.RevealTopOfLibrary _ -> Nothing
        CostComponent.DrawCard -> Nothing
        CostComponent.RevealSecretChoice -> Nothing
        -- Counted by `lifeCeiling`, CR 119.4.
        CostComponent.PayLife _ -> Nothing
        CostComponent.PayComputedLife _ -> Nothing
        CostComponent.TapThis -> Just 1
        CostComponent.UntapThis -> Just 1
        -- 1, an UNDERSTATEMENT and the header's safe direction: CR 701.43b lets one
        -- permanent pay any number of exerts.
        CostComponent.ExertThis -> Just 1
        -- A THRESHOLD on an aggregate, so NOT `objectCeiling`'s division: four 1/1s
        -- pay a total power of 3 once, not four times. `thresholdRepeats` over the
        -- candidates' powers, `canPayComponent`'s pool and reading -- six 1/1s are two
        -- activations of Synthetic Muster Dynamo (Parun.ManaSpec). A threshold of 0
        -- taps nothing and imposes nothing.
        CostComponent.TapForTotalPower payload@(TapForTotalPower.MkTapForTotalPower threshold _ keyword act)
          | threshold > 0 ->
              Just
                ( alone
                    (totalPowerAxis act)
                    threshold
                    (fmap (max 0 . (\candidate -> tapPower keyword pid oid candidate gs)) (totalPowerCandidates Map.empty pid oid payload gs))
                )
          | otherwise -> Nothing
        -- TapForTotalPower's arm above one zone over: CR 701.59a's number is a
        -- threshold on total mana value, so three one-drops collect evidence 3 once,
        -- not three times. A FENCE: Cryptex, the one printed mana ability collecting
        -- evidence, also charges {T}.
        CostComponent.ExileCardsTotalling exile@(ExileCardsTotalling.MkExileCardsTotalling (CostAmount.Fixed threshold) Comparison.AtLeast 0 tally _ zone)
          -- 1 for card types, the header's understatement: one card's are no
          -- amount `alone` can divide the pool by.
          | threshold > 0 && tally == CardTally.CardTypes -> Just 1
          | threshold > 0 ->
              Just
                ( alone
                    (ClaimAxis.Removal zone)
                    threshold
                    (fmap (\candidate -> Filter.shareTotal [tallyShare tally candidate gs]) (totallingCandidates Map.empty pid oid exile gs))
                )
          | otherwise -> Nothing
        -- 1, the header's understatement: an exact total or a fewest is not a
        -- floor `alone` can divide the pool by. Unannounced, the guard's answer.
        CostComponent.ExileCardsTotalling _ -> Just 1
        CostComponent.CollectEvidence _ (CostAmount.Fixed n) -> uncountedCeiling pid oid claims gs (CostComponent.ExileCardsTotalling (evidenceExile n))
        -- The guard's answer above, which this arm never reaches.
        CostComponent.CollectEvidence {} -> Just 0
        -- The Fixed arm above at the amount no targets fix: CR 605.3b's mana ability has no
        -- CR 601.2c step (fixComputed).
        CostComponent.CollectEvidenceOfTargets -> uncountedCeiling pid oid claims gs (fixComputed Map.empty gs component)
        -- Counted by `objectCeiling`, on `turnAxis`: the count is exact, so the
        -- pool of candidates divided by it is how many times in a row the
        -- component can be paid. Heritage Druid's nine Elves are three activations
        -- (Parun.ManaSpec). 1 where they must share a creature type, Sacrifice's
        -- different names above and for its reason.
        CostComponent.TapPermanents tap | Maybe.isJust (TapPermanents.sharing tap) -> Just 1
        CostComponent.TapPermanents {} -> Nothing
        -- Counted by `energyCeiling`, CR 107.14.
        CostComponent.PayEnergy _ -> Nothing
        CostComponent.AddLoyaltyToThis _ -> Just 1
        CostComponent.RemoveLoyaltyFromThis _ -> Just 1
        -- Counted by `counterCeiling`, CR 122.1.
        CostComponent.RemoveCountersFromThis _ -> Nothing
        -- Counted by `counterCeiling` too, but for one removing every counter,
        -- which `counterClaimOf` states no claim for: 1, the header's
        -- understatement.
        CostComponent.RemoveCounters removal
          | CountersFromPermanents.count removal == ObjectCount.Every -> Just 1
          | otherwise -> Nothing
        -- Nothing: this component PUTS counters on, so it spends nothing that runs
        -- out, and repeating it is bounded by whatever else the cost spends. Blight's
        -- arm below and for its reason; a FENCE, no mana ability in `data/cards/`
        -- pairing it with a counted resource.
        CostComponent.PutCountersOnThis _ -> Nothing
        CostComponent.PutCountersOnPayer _ -> Nothing
        -- Nothing, the arm above's answer: CR 701.20c lets a revealed card be
        -- revealed again, so CR 701.20b spends nothing. A FENCE, the arm above's.
        CostComponent.RevealCardsFromHand _ -> Nothing
        -- Nothing, the arm above's answer: neither of CR 701.4a's halves spends
        -- anything. A FENCE, the arm above's.
        CostComponent.Behold _ -> Nothing
        -- 1, ExileMaterials' answer above and for its reason: `claimOf` states no
        -- claim for this component. An understatement, the header's safe direction.
        CostComponent.BeholdAndExile _ -> Just 1
        -- Nothing: CR 701.68a puts counters on a creature and takes nothing out of
        -- any pool, and CR 704.3 checks no state-based action inside CR 601.2g's
        -- mana window, so the creature blighted stays to be blighted again. The rest
        -- of the cost is the bound -- Synthetic Withering Font's life (Parun.ManaSpec).
        CostComponent.Blight _ -> Nothing
        -- 1, and counted by none of the four totals: `claimOf` states no claim for
        -- this component, so `objectCeiling` has no pool to divide. An UNDERSTATEMENT
        -- -- a graveyard of nine pays three forages -- and the header's safe direction.
        CostComponent.Forage _ -> Just 1
        -- CR 706.1's roll, FlipCoin's answer just below and for its reason.
        CostComponent.RollDie _ -> Nothing
        -- Nothing, Blight's answer above: nothing in rule 705 bounds how many coins a
        -- player may flip, so the rest of the cost is the bound. A FENCE,
        -- PutCountersOnThis' above.
        CostComponent.FlipCoin -> Nothing
        -- 1: `claimOf` states no claim, so there is no pool to divide, and rule
        -- 702.174a's cost is offered once per gift ability
        -- (Parun.Engine.Keyword.optionalCost).
        CostComponent.ChooseOpponent _ -> Just 1
        CostComponent.PlayersAct _ -> Nothing
        CostComponent.AddMana _ -> Nothing
        CostComponent.GainControl _ -> Nothing
        -- 1: `claimOf` states no claim, and each card printing it prints the cost once.
        CostComponent.ChooseQuality _ -> Just 1
        -- 1, and counted by none of the four totals: rule 701.67a's licence spends
        -- nothing, so `objectCeiling` has no pool to divide. An
        -- UNDERSTATEMENT and the header's safe direction.
        CostComponent.Waterbend _ -> Just 1
        CostComponent.WaterbendInstead _ -> Just 1
        CostComponent.TapInsteadOfMana _ -> Just 1
        -- Nothing: a limit on the announcement spends nothing that runs out.
        CostComponent.VariableAtLeast _ -> Nothing
        CostComponent.OneInstruction _ -> Nothing
        CostComponent.PayManaCostOf _ -> Nothing

-- How many DISJOINT selections of these amounts each reach `threshold`, every
-- one holding the fewest amounts any selection can (Claim.fewestReaching) --
-- the repeats of a threshold cost. An UNDERSTATEMENT where uneven amounts would
-- allow more selections of mixed sizes -- {3, 1, 1, 1} reach 3 twice, and this
-- counts once -- which is the header's safe direction.
--
-- EXACT otherwise, by search rather than greedily. Some best answer puts the
-- largest amount in a selection, since it can replace any member of one, so
-- the search takes it and tries every minimal completion.
thresholdRepeats :: Integer -> [Integer] -> Natural.Type.Natural
thresholdRepeats threshold amounts =
  let size = Claim.fewestReaching threshold amounts
      grouped =
        Map.toDescList
          ( Map.fromListWith
              (+)
              (fmap (\amount -> (amount, 1 :: Natural.Type.Natural)) (filter (\amount -> amount > 0) amounts))
          )
   in if threshold <= 0 then 0 else selectionsOf threshold size grouped

-- `thresholdRepeats`' search over amounts grouped by value, largest first.
selectionsOf :: Integer -> Natural.Type.Natural -> [(Integer, Natural.Type.Natural)] -> Natural.Type.Natural
selectionsOf threshold size groups =
  let -- The best of these, stopping at the first to reach the bound.
      upTo bound = Foldable.foldl' (\best try -> if best >= bound then best else max best try) 0
      without chosen = Maybe.mapMaybe (\(amount, n) -> let taken = Maybe.fromMaybe 0 (lookup amount chosen) in if n > taken then Just (amount, n - taken) else Nothing)
   in case groups of
        [] -> 0
        (largest, count) : rest ->
          let remaining = if count > 1 then (largest, count - 1) : rest else rest
              bound = min (div (Foldable.sum (fmap (\(amount, n) -> amount * toInteger n) groups)) threshold) (toInteger (div (Foldable.sum (fmap snd groups)) (max 1 size)))
              tries = fmap (\chosen -> 1 + selectionsOf threshold size (without chosen remaining)) (reachingCompletions (size - 1) (threshold - largest) remaining)
           in if bound <= 0 then 0 else upTo (Integer.toNaturalSaturating bound) tries

-- Every way to take at most `budget` more of these grouped amounts so that
-- together they reach `need`, each MINIMAL -- the last amount taken is the one
-- that reaches it -- as a count per value.
reachingCompletions :: Natural.Type.Natural -> Integer -> [(Integer, Natural.Type.Natural)] -> [[(Integer, Natural.Type.Natural)]]
reachingCompletions budget need groups
  | need <= 0 = [[]]
  | otherwise = case groups of
      [] -> []
      (amount, count) : rest
        | toInteger budget * amount < need -> []
        | otherwise ->
            let enough = Integer.toNaturalSaturating (div (need + amount - 1) amount)
                finishing = Monad.guard (enough <= min count budget) *> [[(amount, enough)]]
                partial =
                  do
                    taken <- [0 .. Foldable.minimum [count, budget, enough - 1]]
                    more <- reachingCompletions (budget - taken) (need - toInteger taken * amount) rest
                    pure
                      ( ( do
                            Monad.guard (taken > 0)
                            [(amount, taken)]
                        )
                          <> more
                      )
             in finishing <> partial

-- This player's life total as an amount that could be PAID (CR 119.4), floored
-- at zero: a player at or below 0 life can pay nothing but CR 119.4b's zero.
lifeTotalOf :: PlayerId.PlayerId -> GameState.GameState -> Natural.Type.Natural
lifeTotalOf pid gs = case Map.lookup pid (GameState.players gs) of
  Nothing -> 0
  Just player -> Integer.toNaturalSaturating (Player.life player)

-- CR 118.3 asked one step later than `canPay` asks it: is SOME nonhybrid
-- equivalent of this cost (CR 601.2b) payable, measured at CR 601.2f's total?
-- The castability / activatability gate's question, and the same predicate
-- Mana.announce's `stillPayable` asks of the routes it offers.
--
-- The COMPLETION has to come first: CR 118.7a's reductions come off the generic
-- mana component, and a symbol still spelled {2/R} has none for them to bite, so
-- totalling the printed cost loses the reduction CR 601.2b's {2}{2}{2}
-- announcement would have exposed -- Flame Javelin's ruling read backwards.
--
-- LIFE is threaded, not dropped: `completions` returns the life each route
-- commits (CR 107.4f's 2), having already removed the symbol that commits it, so
-- nothing double-counts and CR 118.3 makes it one demand with the components'.
-- `total` answers MANY totals, one per CR 118.7e resolution, and this asks `any`
-- of them: a cost this gate refuses has to be one NO half could have paid (#595).
--
-- `substitute` is CR 702.51b's, CR 702.66b's, CR 702.126b's and CR 701.67a's
-- offer, applied AFTER `total_` because the three keyword rules place it after
-- the total cost is determined and CR 701.67a's taps stand in for mana the same
-- way: it answers one residual cost per set of symbols a
-- substitute could pay for, each with the components that spends
-- (`manaSubstitutions`), and this asks `any` of those too. A CAST passes
-- `manaSubstitutions` and an ACTIVATION `statedSubstitutions`, which is
-- the cost's own half alone; `canPayReading` asks the latter's the same way.
canPaySomeCompletion :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> (Supposition -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPaySomeCompletion slots subject spending pid oid total_ substitute cost gs =
  let (pcs, offBoard) = Projection.projectBoard gs
      grants = Projection.controlGrants gs
      sources = supplyManaSourcesGiven (manaActivationsFor grants (ActivationProhibition.gathered gs) (PlayerEffect.applying pid gs) pcs offBoard pid gs) grants pcs offBoard pid gs
   in canPaySomeCompletionGiven slots subject spending (Mana.costClausesFor spending (Mana.sourceClauses sources) pid subject gs) sources (Snapshot.given pcs offBoard grants gs) pid oid total_ substitute cost gs

-- CR 116.2c / 119.4: the life `pid` may pay for mana right now, off the same list
-- at priority (Action.legalActions) and in a payment (`payManaWindowThen`).
--
-- `effects` is `pid`'s PlayerEffect.applying list on `gs`.
lifeForManaOffers :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [(Natural.Type.Natural, ManaType.ManaType)]
lifeForManaOffers effects pid gs = filter (Event.lifePayable pid gs . fst) (fmap (\(_, life, mana) -> (life, mana)) (PlayerEffect.lifeForMana effects))

-- CR 116.2c: Channel's special action. No mana ability (CR 605.1a), so nothing
-- it adds fires a triggered mana ability (CR 605.5a), and an ordinary trigger
-- watching the mana reaches the stack through CR 117.5's scan. Answers the
-- entry CR 734.1 keeps for it where a window took it (ManaActivation.reversible).
payLifeForMana :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> Natural.Type.Natural -> ManaType.ManaType -> Game.Type.Game ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
payLifeForMana perform pid life manaType = do
  start <- State.get
  case ( do
           (oid, price, mana) <- PlayerEffect.lifeForMana (PlayerEffect.applying pid start)
           Monad.guard (price == life)
           Monad.guard (mana == manaType)
           pure oid
       ) of
    [] -> pure noActivations
    source : _ -> do
      _ <- Event.payLife (ManaAbilityPerformer.settle perform) pid life
      let unit = Mana.lifeForManaUnit manaType
          added = ManaAdded.MkManaAdded {ManaAdded.player = pid, ManaAdded.source = source, ManaAdded.mana = Set.singleton manaType, ManaAdded.cause = ManaAddedCause.SpecialAction}
      State.modify' (Event.recordEvent (GameEvent.ManaAdded added) . Mana.addMana pid [unit])
      end <- State.get
      pure
        ( [ManaActivation.MkManaActivation {ManaActivation.sources = source :| [], ManaActivation.spent = [], ManaActivation.added = [unit], ManaActivation.reversible = False}],
          [ManaSegment.MkManaSegment {ManaSegment.activation = 0, ManaSegment.opened = start, ManaSegment.closed = end}]
        )

-- CR 601.2a: does the move that puts a cast on the stack leave `pid`'s supply
-- sweep on `gs` as it is? A cast's gate takes that sweep on a board one step
-- ahead of the move (Game.beingCast), and the move reaches the sweep only
-- through a rider read after it (ActivationRestriction.readsCastMove), a
-- cost drawing on the card being cast (drawsOnCards), a yield priced on
-- cards revealed from the hand (Mana.pricedEffectSlot) or reading the cards in a
-- zone (Production.yieldsByCards), or what a land could produce, where some
-- permanent's turns on the cards in a hand, a library or a graveyard
-- (Production.producesByCards). True where no route of
-- any of Mana.candidatesGiven's carries any, the components effects add
-- included. The projection is taken as given: Projection.projectsByCards says
-- whether the move changes it. `effects` is `pid`'s PlayerEffect.applying list on `gs`, and
-- `grants`, `pcs` and `off` Mana.candidatesGiven's on it.
castMoveQuiet :: [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Bool
castMoveQuiet effects grants pcs off pid gs =
  let Mana.MkCandidates own others offBoard routesBoard = Mana.candidatesGiven grants pcs off pid gs
      quiet oid (cost, restrictions, ability, steps) =
        let adjustments = manaActivationAdjustmentsGiven effects pid ability oid gs
         in not
              ( Foldable.any ActivationRestriction.readsCastMove restrictions
                  || Foldable.any drawsOnCards (Cost.components (plusComponents adjustments cost))
                  || Maybe.isJust (Mana.pricedEffectSlot (Foldable.concatMap (Foldable.toList . Clause.effects . fst) steps))
                  || Foldable.any (uncurry Production.yieldsByCards) steps
                  || (Foldable.any (Foldable.any (asksOthers . ManaAddition.production) . snd) steps && byCards)
              )
      asksOthers production = case production of
        ManaProduction.CouldProduce _ -> True
        _ -> False
      byCards = Foldable.any (\oid -> Production.producesByCards (Production.sourceProjection routesBoard oid gs) oid gs) (GameState.battlefield gs)
   in Foldable.all (\oid -> Foldable.all (quiet oid) (Production.manaRoutesOfGiven (Just pid) (Production.sourceProjection routesBoard oid gs) oid gs)) (own <> others <> offBoard)

-- CR 601.2a: does this component choose among, or name, cards off the
-- battlefield -- in a hand, a graveyard, a library or exile -- or the card the
-- cost is on, any of which may be the card being cast, which its pool leaves
-- out (Game.beingCast)? False only for a component reading permanents,
-- players or nothing.
drawsOnCards :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
drawsOnCards component = case component of
  CostComponent.TapThis -> False
  CostComponent.UntapThis -> False
  CostComponent.ExertThis -> False
  CostComponent.SacrificeThis -> False
  CostComponent.ReturnThis -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.Sacrifice _ -> False
  CostComponent.TapForTotalPower _ -> False
  CostComponent.TapPermanents _ -> False
  CostComponent.ReturnPermanents _ -> False
  CostComponent.ExilePermanents _ -> False
  CostComponent.Unattach _ -> False
  CostComponent.DiscardCards _ -> True
  CostComponent.DiscardThis _ -> True
  CostComponent.RevealThis -> True
  CostComponent.PutCardFromHandOntoBattlefield _ -> True
  CostComponent.PayEnergy _ -> False
  CostComponent.AddLoyaltyToThis _ -> False
  CostComponent.RemoveLoyaltyFromThis _ -> False
  CostComponent.RemoveCountersFromThis _ -> False
  CostComponent.RemoveCounters _ -> False
  CostComponent.PutCountersOnThis _ -> False
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> False
  CostComponent.Forage _ -> True
  CostComponent.RollDie _ -> False
  CostComponent.FlipCoin -> False
  CostComponent.MoveThisFrom _ -> True
  CostComponent.MoveCardsFromGraveyard _ -> True
  CostComponent.ExileMaterials _ -> True
  CostComponent.ExileTopFromGraveyard _ -> True
  CostComponent.PutExiledIntoGraveyard _ -> True
  CostComponent.CollectEvidence {} -> True
  CostComponent.CollectEvidenceOfTargets -> True
  CostComponent.ExileCardsTotalling _ -> True
  CostComponent.MoveCardsFromHand _ -> True
  CostComponent.RevealCardsFromHand _ -> True
  CostComponent.Behold _ -> True
  CostComponent.BeholdAndExile _ -> True
  CostComponent.MoveTopOfLibrary _ -> True
  CostComponent.RevealTopOfLibrary _ -> True
  CostComponent.DrawCard -> True
  CostComponent.RevealSecretChoice -> False
  CostComponent.ChooseOpponent _ -> False
  CostComponent.PlayersAct _ -> False
  CostComponent.AddMana _ -> False
  CostComponent.GainControl _ -> False
  CostComponent.ChooseQuality _ -> False
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False

-- The mana sources CR 605.3a OFFERS: every object whose mana ability this
-- player could activate right now, whatever that activation itself costs. ONE function pairing
-- `manaActivations` with the sweep taken under it, so a hoisted list cannot be
-- built under a capacity the reader does not read.
--
-- Action.legalActions' ActivateManaAbility offers are this list and nothing
-- else. It is NOT the list a payability GATE is judged against; that one is
-- supplyManaSourcesGiven below, and NEITHER contains the other -- see there.
--
-- `capacity` as for supplyManaSourcesGiven below.
activationManaSourcesGiven :: Mana.Capacity -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [(RowSource.RowSource, PlayerEffect.Type.PlayerEffect)] -> PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
activationManaSourcesGiven = Mana.manaSourcesGiven Set.empty

-- The mana sources a payability GATE is judged against -- the same sweep under
-- Mana.supplyCapacity, which is the invariant Mana.payableResolutionsGiven
-- states and its type cannot. NEITHER list contains the other, and the two
-- wrappers are why:
--
--   * Mana.supplyCapacity is the same capacity asked Mana.ForSupply, which drops
--     the CR 118.3 read of the route's own mana part and so only ADDS sources --
--     Transmogrant Altar beside no Swamp is a supply source that is no offer.
--     Nothing is overstated by it: such a permanent's option carries the mana
--     part as a DEMAND the board must then serve, and taking it zero times is
--     always among its options.
--
--   * `stackedManaActivations` only REMOVES them, and it is the whole of what
--     both gates below are: every caller is gating an action CR 601.2a or CR
--     602.2a puts on the stack BEFORE its cost is paid, which closes CR 307.5's
--     window. Grinning Ignus in that window is an offer that is no supply.
--
-- `capacity` is the board's CR 605.3a capacity, `manaActivationsGiven` or the
-- hoisted `manaActivationsOn`, which this narrows.
supplyManaSourcesGiven :: Mana.Capacity -> [Projection.ControlGrant] -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> PlayerId.PlayerId -> GameState.GameState -> Mana.Sources
supplyManaSourcesGiven capacity = Mana.supplySourcesGiven (stackedManaActivations capacity)

-- `manaActivationsGiven` narrowed to the routes a payment made AFTER its object
-- reached the stack may take -- which is every cast (CR 601.2a) and every
-- activation (CR 602.2a), both rules putting the object on the stack a step
-- before CR 601.2f-h totals and pays the cost.
--
-- CR 307.5's empty-stack conjunct is the only window that move closes, and
-- ActivationRestriction.needsEmptyStack is what reports it. Asked of the RIDER
-- and not of the board: this runs one step ahead of the move, so the live
-- TurnRegisters.stack is the wrong stack to read -- an empty one here says nothing
-- about the payment, and reading it counted Grinning Ignus's "{R}, Return this
-- creature to its owner's hand: Add {C}{C}{R}. Activate only as a sorcery" as a
-- supply for a cast whose own proposal had already closed its window, so the cast
-- was offered and then rewound under CR 601.2 (#2005).
--
-- NOT A LOSS OF THE PLAY: CR 605.3a's priority window is untouched
-- (activationManaSourcesGiven above), so the mana is floated first with the stack
-- still empty and then spent out of the pool, which is what the rules leave the
-- player and what the Ignus is printed to do.
--
-- The IN-PAYMENT window needs no arm of its own: Cost.payMana and payManaExcept
-- run with the object already on the stack, so ActivationRestriction.restrictionsOk
-- reads the real stack there and refuses the same routes. The gate and the
-- payment agree because this function states exactly the move between them.
stackedManaActivations :: Mana.Capacity -> Mana.Capacity
stackedManaActivations capacity =
  let stackedAt measure =
        let measured = capacity measure
         in \pcs pid oid cost restrictions ability gs ->
              if Foldable.any ActivationRestriction.needsEmptyStack restrictions
                then Mana.noActivations
                else measured pcs pid oid cost restrictions ability gs
   in midPayment stackedAt

-- CR 602.5e inside CR 605.3a's payment windows: a route whose rider keeps it to
-- the priority window (ActivationRestriction.refusedMidPayment) is no route
-- while something is being paid for. Rhystic Cave's "Activate only as an
-- instant", which its ruling reads as forbidding exactly this, is what keeps
-- its "unless any player pays {1}" from leaving a payment short: the mana a
-- paid gate withholds was never counted as supply and never offered mid-payment.
midPayment :: Mana.Capacity -> Mana.Capacity
midPayment capacity measure =
  let measured = capacity measure
   in \pcs pid oid cost restrictions ability gs ->
        if Foldable.any ActivationRestriction.refusedMidPayment restrictions
          then Mana.noActivations
          else measured pcs pid oid cost restrictions ability gs

-- The same question given a board the CALLER has already walked; handing the
-- board in changes no answer. Build `sources` with supplyManaSourcesGiven
-- above, under `stackedManaActivations`, which both callers owe: each gates an
-- action CR 601.2a or CR 602.2a puts on the stack before its cost is paid.
-- The components are asked through canPayComponentGiven over `board`, so
-- their candidate pools read its projection and prohibition sets too, after
-- withoutForbiddenPayments has taken out what `subject` can't pay.
-- `costClauses` is Mana.costClausesFor's answer for `subject` on `gs`.
canPaySomeCompletionGiven :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> Mana.Sources -> Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> (Supposition -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPaySomeCompletionGiven slots subject spending costClauses sources board pid oid total_ substitute stated gs =
  let -- The total and what each part of it reads are settled before the mana
      -- abilities are activated (CR 601.2f).
      fixed = fixComputedLife pid oid gs stated
      completed = fmap (\(symbols, life) -> (total_ (ManaCost.MkManaCost symbols), life)) (foldMap (Mana.completions . ManaCost.unwrap) (Cost.mana stated))
      totals = Foldable.concatMap fst completed
      owesLife = lifeOwedBy pid oid gs (Cost.components stated) > 0 || Foldable.any ((> 0) . snd) completed || Mana.sourcePayingLife sources
      -- Swept with the spell on the stack, as Parun.Engine.Cast.castSources is.
      sweeping state = let onStack = Game.asSpell pid oid state; (pcs, off) = Projection.projectBoard onStack in Mana.supplySourcesGiven (stackedManaActivations (manaActivationsGiven (PlayerEffect.applying pid onStack))) (Projection.controlGrants onStack) pcs off pid onStack
      -- Delve reads the graveyard a sacrifice for mana would first fill, with a
      -- card and no token (CR 111.7). What exiles the card now may be sacrificed
      -- before it (`diverters`).
      helped = Foldable.or $ do
        board_ <- [gs, Foldable.foldl' (movedToGraveyard pid) gs (take 1 (Set.toList (movable sources pid gs)))]
        fmap (offersSubstitutes . substitute (asItStands board_)) totals
      laterOn (state, from) =
        canPaySomeCompletionOn True slots subject spending (Mana.costClausesFor spending (Mana.sourceClauses from) pid subject state) from (Snapshot.onDemand state) pid oid total_ substitute fixed state
   in canPaySomeCompletionOn False slots subject spending costClauses sources board pid oid total_ substitute stated gs
        || not (Foldable.all requiresNoMana totals)
          && Foldable.any laterOn (madeFirst subject sweeping (couldReach subject spending helped totals pid) owesLife (helped || Foldable.any costReadsGraveyard (Cost.components stated)) (Mana.typesNamed spending totals sources) (mostAsked totals) (claimsOfGiven board slots pid oid (Cost.components stated) gs) [oid] sources pid gs)

-- `canPaySomeCompletionGiven` on this board alone; `opened` as `canPayFrom`'s.
canPaySomeCompletionOn :: Bool -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> [SpendManaAsThough.SpendManaAsThough] -> Mana.Sources -> Snapshot.Snapshot -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ManaCost.ManaCost -> [ManaCost.ManaCost]) -> (Supposition -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
canPaySomeCompletionOn opened slots subject spending costClauses sources board pid oid total_ substitute stated gs = case withoutForbiddenPayments slots subject pid oid gs stated of
  Nothing -> False
  Just Cost.MkCost {Cost.mana = Nothing} -> False
  Just permitted@Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost symbols)} ->
    let cost = permitted {Cost.components = afterDraws board slots pid oid paysMana (Cost.components permitted) gs}
        -- CR 601.2g asks of the TOTAL cost, so Thalia, Guardian of Thraben's
        -- {1} opens the window over an alternative cost printing no mana.
        paysMana = Foldable.any (\(completed, _) -> not (Foldable.all (Foldable.null . ManaCost.unwrap) (total_ (ManaCost.MkManaCost completed)))) (Mana.completions symbols)
        outside = lifeOwedBy pid oid gs (Cost.components cost)
        outsideEnergy = energyOwedBy (Cost.components cost)
        outsideCounters supposed = counterClaimsUnder supposed slots pid oid (Cost.components cost)
        -- CR 702.51b's and CR 702.66b's substitutes come with components of
        -- their own (`manaSubstitutions`), and CR 118.3 weighs those against the
        -- cost's own
        -- rather than beside them: a creature tapped for convoke is one the
        -- printed cost cannot also tap. So the claims and the component gates are
        -- asked of the UNION, once per entry -- and the no-substitute entry every
        -- other caller offers is answered out of the hoisted `own`, which is the
        -- whole of what this costs a cast with neither keyword.
        claimsWith supposed own extra = if Foldable.null extra then own else payableUnder [] board slots pid oid (Cost.components cost <> substituteComponents extra) gs supposed
        completions = Mana.completionsUnder spending symbols
        payable supposed own entries =
          Foldable.any
            ( \(completed, life, announcedSpending) ->
                Foldable.any
                  ( Foldable.any
                      ( \(residual, extra) ->
                          Foldable.any
                            (\claims -> Mana.canPayCommittingGiven subject announcedSpending costClauses sources (Snapshot.projected board) pid (outside + life) outsideEnergy (outsideCounters supposed) claims residual gs)
                            (claimsWith supposed own extra)
                      )
                      . filter (\(residual, _) -> not (opened && requiresNoMana residual))
                      . entries
                  )
                  (total_ (ManaCost.MkManaCost completed))
            )
            completions
        ownUnder = payableUnder [] board slots pid oid (Cost.components cost) gs
        standing = const (board, gs)
        ownStanding = ownUnder standing
        -- CR 601.2g-h: a cost the board at hand can't pay is asked of the boards
        -- the mana abilities could leave (`afterMana`), but only where one of
        -- them lets a component be paid or a substitute reach further: Ashnod's
        -- Altar may sacrifice the card Spinning Darkness or a delve then exiles.
        -- One may also put the last counter a part removes (`withCounters`).
        -- A cost part or a mana ability drawing on the graveyard can have the
        -- card the other would then leave (Polukranos beside Titans' Nest).
        -- data/scenarios/cost's cr-601-2g files are the proof.
        entriesUnder supposed mana =
          let entries = substitute supposed mana
           in if Maybe.isNothing ownStanding || Foldable.any costFedByMana (Cost.components cost) || Natural.length entries > Natural.length (substitute standing mana) then entries else []
     in payable standing ownStanding (substitute standing)
          || (paysMana && Foldable.any (\supposed -> payable supposed (ownUnder supposed) (entriesUnder supposed)) (afterMana slots oid sources board pid gs))

-- CR 601.2g's other half: the zone whose cards this component draws on, a
-- graveyard or the payer's hand, so more of them there never make it harder to
-- pay. Craft's materials and a forage draw on a graveyard beside the
-- battlefield. `fedInto` reads it.
--
-- EXHAUSTIVE with no wildcard, ManaAbility.costFills' posture.
costReads :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Zone.Zone
costReads component = case component of
  CostComponent.Forage _ -> Just Zone.Graveyard
  CostComponent.MoveCardsFromGraveyard _ -> Just Zone.Graveyard
  CostComponent.ExileMaterials {} -> Just Zone.Graveyard
  CostComponent.ExileTopFromGraveyard _ -> Just Zone.Graveyard
  CostComponent.CollectEvidence {} -> Just Zone.Graveyard
  CostComponent.ExileCardsTotalling exile -> Monad.guard (ExileCardsTotalling.zone exile == Zone.Graveyard) *> Just Zone.Graveyard
  CostComponent.CollectEvidenceOfTargets -> Just Zone.Graveyard
  CostComponent.DiscardCards {} -> Just Zone.Hand
  CostComponent.MoveCardsFromHand _ -> Just Zone.Hand
  CostComponent.PutCardFromHandOntoBattlefield _ -> Just Zone.Hand
  -- Goldmeadow Stalwart reveals the card its sneak cost returned. A card beheld
  -- may be on the battlefield instead (CR 701.4a), but not where only the card
  -- has the quality, as with a face-down permanent (CR 708.2).
  --
  -- Unprinted: a cost listing one of these ahead of the part returning the card,
  -- which `payKeeping` would then pay first.
  CostComponent.RevealCardsFromHand _ -> Just Zone.Hand
  CostComponent.Behold _ -> Just Zone.Hand
  CostComponent.BeholdAndExile _ -> Just Zone.Hand
  -- These choose a card out of neither.
  CostComponent.SacrificeThis -> Nothing
  CostComponent.Sacrifice {} -> Nothing
  CostComponent.DiscardThis _ -> Nothing
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.MoveThisFrom _ -> Nothing
  CostComponent.ReturnThis -> Nothing
  CostComponent.ReturnPermanents {} -> Nothing
  CostComponent.ExilePermanents {} -> Nothing
  CostComponent.Unattach _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.RevealThis -> Nothing
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  CostComponent.TapForTotalPower {} -> Nothing
  CostComponent.TapPermanents {} -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.PayEnergy _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  CostComponent.RemoveCountersFromThis _ -> Nothing
  CostComponent.RemoveCounters {} -> Nothing
  CostComponent.PutCountersOnThis _ -> Nothing
  CostComponent.PutCountersOnPayer _ -> Nothing
  CostComponent.Blight _ -> Nothing
  CostComponent.RollDie _ -> Nothing
  CostComponent.FlipCoin -> Nothing
  CostComponent.ChooseOpponent _ -> Nothing
  CostComponent.PlayersAct _ -> Nothing
  CostComponent.AddMana _ -> Nothing
  CostComponent.GainControl _ -> Nothing
  CostComponent.ChooseQuality _ -> Nothing
  CostComponent.Waterbend _ -> Nothing
  CostComponent.WaterbendInstead _ -> Nothing
  CostComponent.TapInsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing

-- `costReads` asked of a graveyard, which `afterMana` fills.
costReadsGraveyard :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
costReadsGraveyard component = costReads component == Just Zone.Graveyard

-- The life a PayComputedLife asks of this payer, or Nothing where it is
-- undefined.
--
-- CR 107.1a / 107.1b: half the payer's life total, rounded as printed, and 0
-- from a total at or below 0 -- Lurking Evil's ruling, "if you have zero or
-- negative life, half your life is zero".
--
-- CR 903.4 / 702.124c: the colours in the payer's commanders' combined colour
-- identity, undefined without a commander (CR 903.4f). An empty identity is 0
-- (War Room's ruling, 2020-11-10).
--
-- CR 402.1: the cards in the payer's hand, 0 from an empty one, which CR 119.4b
-- lets any player pay.
--
-- CR 122.1: the counters of one kind on `oid`, the permanent the cost is on,
-- times the life each asks; 0 with none on it, which CR 119.4b lets any player
-- pay (Tornado's first activation).
computedLifeOf :: ComputedLife.ComputedLife Keyword.Type.Keyword -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Maybe Natural.Type.Natural
computedLifeOf computed pid oid gs = case computed of
  ComputedLife.HalfLife rounding ->
    Just (maybe 0 (Integer.toNaturalSaturating . (\life -> Quantity.divide rounding life 2) . Player.life) (Map.lookup pid (GameState.players gs)))
  ComputedLife.CommanderColorCount ->
    fmap Natural.length (Commander.commanderColorIdentity pid gs)
  ComputedLife.CardsInHand ->
    Just (Natural.length (Game.cardsIn Zone.Hand pid gs))
  ComputedLife.PerCounterOnThis (LifePerCounter.MkLifePerCounter life kind) ->
    Just (life * Projection.counterCount kind oid gs)

-- CR 101.2 / 601.2h / 602.2b / 118.12: the cost as `pid` may pay it toward
-- `subject` under the effects saying they can't make some payment toward it
-- (Karn's Sylex, Yasharn, Implacable Earth) or that the resolving spell or
-- ability can't cause it (Tamiyo, Collector of Tales; The Master,
-- Multiplied), read on `gs`. Nothing where it can't be
-- paid at all: it owes life that can't be paid (CR 119.4b), acts on its own
-- source, which can't be so acted on, or on every matching object
-- where one can't be. Otherwise each other sacrifice's, discard's or exile's
-- candidates, a forage's
-- Food among them (CR 701.61a), lose the objects that can't be paid with,
-- so a land still pays Yasharn's
-- "sacrifice a creature" (its "nonland permanents"). Yasharn's 2020-09-25
-- ruling: a cost needing what can't be paid makes the cast or activation
-- illegal. data/scenarios/yasharn-implacable-earth and
-- data/scenarios/cant-pay-life prove it.
withoutForbiddenPayments :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Maybe (Cost.Cost Keyword.Type.Keyword)
withoutForbiddenPayments slots subject pid oid gs cost =
  let components = Cost.components cost
      -- CR 609.1: only a CR 118.12 payment is caused (payComponent), and
      -- Scratch.causing names its cause.
      caused act = case subject of
        PaymentSubject.ForNeither _ _ -> Scratch.causing (GameState.scratch gs) >>= \causing -> PlayerEffect.forbiddenCausing act pid causing gs
        _ -> Nothing
      forbiddenBy act =
        Maybe.catMaybes
          [ caused act,
            if act == CausedAct.Sacrifice then PlayerEffect.forbiddenSacrifices subject pid gs else Nothing
          ]
      acts = Set.fromList (Maybe.mapMaybe causedActOf components)
      forbidden = Map.filter (not . Foldable.null) (Map.fromSet forbiddenBy acts)
      forbids act candidate = Foldable.any (Foldable.any (\reaches -> reaches candidate)) (Map.lookup act forbidden)
      among act = case act of
        CausedAct.Discard -> Game.cardsIn Zone.Hand pid gs
        CausedAct.Sacrifice -> Set.toList (GameState.battlefield gs)
        CausedAct.Exile -> Set.toList (GameState.battlefield gs)
        CausedAct.Destroy -> Set.toList (GameState.battlefield gs)
        CausedAct.Designate _ -> Set.toList (GameState.battlefield gs)
      without act criterion
        | Map.member act forbidden = Filter.Type.And [criterion, Filter.Type.Not (Filter.Type.Or (fmap Filter.Type.IsObject (filter (forbids act) (among act))))]
        | otherwise = criterion
      -- `Every` matching object is refused where one of them is forbidden.
      counted act candidates count narrowing = case count of
        ObjectCount.Every
          | Foldable.any (forbids act) candidates -> Nothing
          | otherwise -> Just id
        ObjectCount.Exactly _ -> Just narrowing
      narrowed component = case component of
        CostComponent.SacrificeThis
          | forbids CausedAct.Sacrifice oid -> Nothing
        CostComponent.DiscardThis _
          | forbids CausedAct.Discard oid -> Nothing
        CostComponent.MoveThisFrom move
          | MoveThisFrom.destination move == CostDestination.Exile && forbids CausedAct.Exile oid -> Nothing
        -- CR 701.61a's Food is a sacrifice too, so only the Foods left
        -- stay candidates; three graveyard cards still pay it.
        CostComponent.Forage foods -> Just (CostComponent.Forage (without CausedAct.Sacrifice foods))
        CostComponent.Sacrifice sacrifice ->
          let criterion = Sacrifice.whichPermanents sacrifice
           in (\f -> CostComponent.Sacrifice (f sacrifice))
                <$> counted CausedAct.Sacrifice (Replacement.sacrificeCandidates (Just pid) slots pid (Just oid) criterion gs) (Sacrifice.count sacrifice) (\x -> x {Sacrifice.whichPermanents = without CausedAct.Sacrifice criterion})
        CostComponent.DiscardCards discard ->
          let criterion = DiscardCards.whichCards discard
           in (\f -> CostComponent.DiscardCards (f discard))
                <$> counted CausedAct.Discard (discardCandidates slots pid oid criterion gs) (DiscardCards.count discard) (\x -> x {DiscardCards.whichCards = without CausedAct.Discard criterion})
        CostComponent.TapForTotalPower payload
          | TapForTotalPower.act payload == TotalPowerAct.Sacrifice -> Just (CostComponent.TapForTotalPower payload {TapForTotalPower.whichPermanents = without CausedAct.Sacrifice (TapForTotalPower.whichPermanents payload)})
        -- A FENCE, as is MoveThisFrom's and BeholdAndExile's: no trigger in
        -- data/cards/ has you pay one of the three.
        CostComponent.ExilePermanents exile -> Just (CostComponent.ExilePermanents exile {ExilePermanents.whichPermanents = without CausedAct.Exile (ExilePermanents.whichPermanents exile)})
        CostComponent.BeholdAndExile criterion -> Just (CostComponent.BeholdAndExile (without CausedAct.Exile criterion))
        _ -> Just component
   in if lifeOwedBy pid oid gs components > 0 && PlayerEffect.prohibitsPayingLife subject pid gs
        then Nothing
        else
          if Map.null forbidden
            then Just cost
            else (\allowed -> cost {Cost.components = allowed}) <$> traverse narrowed components

-- Does a forage cost's Filter admit this Food, read from `oid`'s frame as
-- every other cost criterion is? Not one that can't be sacrificed (CR 101.2,
-- 118.3): Assault Suit's 2014-11-07 ruling. The cr-701-61a scenarios under
-- data/scenarios/forage named for it prove both halves.
admitsFood :: PlayerId.PlayerId -> ObjectId.ObjectId -> Filter.Type.Filter Keyword.Type.Keyword -> GameState.GameState -> ObjectId.ObjectId -> Bool
admitsFood pid oid foods gs candidate = Filter.matches (Projection.sourceContext gs (Just pid) oid) (Projection.viewOfObject candidate gs) foods && not (ObjectRestriction.cantBeSacrificed candidate gs)

-- CR 601.2f: a computed life cost is fixed to a number once, against the board
-- as the total cost is determined, so a CR 601.2g mana ability that pays life
-- cannot move it. Applied by `announce`, the seam a cast, an activation and a
-- CR 118.12 payment each pass before paying; Parun.CostSpec's Murderous
-- Betrayal case is the proof. An undefined amount stays unfixed, which
-- `canPayComponent` refuses (CR 903.4f).
fixComputedLife :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
fixComputedLife pid oid gs cost =
  let fixed component = case component of
        CostComponent.PayComputedLife computed | Just n <- computedLifeOf computed pid oid gs -> CostComponent.PayLife (CostAmount.Fixed n)
        _ -> component
   in cost {Cost.components = fmap fixed (Cost.components cost)}

-- CR 601.2f: a component whose amount the targets compute, fixed to the amount
-- `slots` give it -- CR 601.2c's targets, or the aiming a gate measures. Urgent
-- Necropsy's "the total mana value of the permanents this spell targets": each
-- DISTINCT object once, so an artifact creature named by two of its slots counts
-- once, and only those still on the battlefield, which is what a permanent is
-- (CR 110.1). A player target has no mana value and is not in `slots`.
fixComputed :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> CostComponent.CostComponent Keyword.Type.Keyword -> CostComponent.CostComponent Keyword.Type.Keyword
fixComputed slots gs component
  | targetComputed component =
      let permanents = Set.filter (\candidate -> Game.zoneOf candidate gs == Just Zone.Battlefield) (Set.unions (Map.elems (Binding.objectsOfSlots slots)))
       in CostComponent.CollectEvidence CostRole.Additional (CostAmount.Fixed (Integer.toNaturalSaturating (Foldable.sum (fmap (evidenceValue (Projection.viewsOf gs)) (Set.toList permanents)))))
  | otherwise = component

-- fixComputed over a whole cost. Urgent Necropsy's ruling locks its X in once
-- the targets are chosen and before any of the cost is paid, which is where
-- Parun.Engine.Cast.castProposed and Parun.Engine.Activate.activateAbility call
-- this.
fixComputedIn :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Cost.Cost Keyword.Type.Keyword
fixComputedIn slots gs cost = cost {Cost.components = fmap (fixComputed slots gs) (Cost.components cost)}

-- Is this component's amount computed from the targets? EXHAUSTIVE with no
-- wildcard: a new such component owes an answer here, or neither readsBoundSlot
-- nor fixComputed sees it.
targetComputed :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
targetComputed component = case component of
  CostComponent.CollectEvidenceOfTargets -> True
  CostComponent.CollectEvidence {} -> False
  CostComponent.ExileCardsTotalling _ -> False
  CostComponent.TapThis -> False
  CostComponent.UntapThis -> False
  CostComponent.ExertThis -> False
  CostComponent.SacrificeThis -> False
  CostComponent.ReturnThis -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.Sacrifice _ -> False
  CostComponent.TapForTotalPower _ -> False
  CostComponent.TapPermanents _ -> False
  CostComponent.ReturnPermanents _ -> False
  CostComponent.ExilePermanents _ -> False
  CostComponent.Unattach _ -> False
  CostComponent.DiscardCards _ -> False
  CostComponent.DiscardThis _ -> False
  CostComponent.RevealThis -> False
  CostComponent.PutCardFromHandOntoBattlefield _ -> False
  CostComponent.PayEnergy _ -> False
  CostComponent.AddLoyaltyToThis _ -> False
  CostComponent.RemoveLoyaltyFromThis _ -> False
  CostComponent.RemoveCountersFromThis _ -> False
  CostComponent.RemoveCounters _ -> False
  CostComponent.PutCountersOnThis _ -> False
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> False
  CostComponent.Forage _ -> False
  CostComponent.RollDie _ -> False
  CostComponent.FlipCoin -> False
  CostComponent.MoveThisFrom _ -> False
  CostComponent.MoveCardsFromGraveyard _ -> False
  CostComponent.ExileMaterials _ -> False
  CostComponent.ExileTopFromGraveyard _ -> False
  CostComponent.PutExiledIntoGraveyard _ -> False
  CostComponent.MoveCardsFromHand {} -> False
  CostComponent.RevealCardsFromHand _ -> False
  CostComponent.Behold _ -> False
  CostComponent.BeholdAndExile _ -> False
  CostComponent.MoveTopOfLibrary _ -> False
  CostComponent.RevealTopOfLibrary _ -> False
  CostComponent.DrawCard -> False
  CostComponent.RevealSecretChoice -> False
  CostComponent.ChooseOpponent _ -> False
  CostComponent.PlayersAct _ -> False
  CostComponent.AddMana _ -> False
  CostComponent.GainControl _ -> False
  CostComponent.ChooseQuality _ -> False
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False

-- | CR 601.2b: the reserved slot a payment of this component binds for a later
-- "if" to read through Quantity.WasBound, known from the announcement alone --
-- what CR 700.2's mode count asks of a cost not yet paid (Pyrrhic Strike's "if
-- this spell's additional cost was paid, choose both instead";
-- Parun.Engine.Cast's `settledFor`), and what CR 601.2f's total asks of one
-- (Bite Down on Crime's "if evidence was collected"; selfReductions).
-- Blight's arm is the one a printing's mode count reaches and CollectEvidence's
-- the one a printing's reduction does; the others are the same fact about
-- `payComponent`'s arms, and Parun.CardSpec's slot lint reads them all.
-- EXHAUSTIVE with no wildcard, so a new recording component answers here.
announcedRecord :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe SlotName.SlotName
announcedRecord component = case component of
  CostComponent.CollectEvidenceOfTargets -> Just Binding.collectedEvidence
  CostComponent.CollectEvidence CostRole.Additional _ -> Just Binding.collectedEvidence
  CostComponent.CollectEvidence CostRole.Alternative _ -> Nothing
  CostComponent.ExileCardsTotalling _ -> Nothing
  CostComponent.TapThis -> Nothing
  CostComponent.UntapThis -> Nothing
  CostComponent.ExertThis -> Nothing
  CostComponent.SacrificeThis -> Nothing
  CostComponent.ReturnThis -> Nothing
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.Sacrifice _ -> Nothing
  CostComponent.TapForTotalPower _ -> Nothing
  CostComponent.TapPermanents _ -> Nothing
  CostComponent.ReturnPermanents _ -> Nothing
  CostComponent.ExilePermanents _ -> Nothing
  CostComponent.Unattach _ -> Nothing
  CostComponent.DiscardCards _ -> Nothing
  CostComponent.DiscardThis _ -> Nothing
  CostComponent.RevealThis -> Nothing
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  CostComponent.PayEnergy _ -> Nothing
  CostComponent.AddLoyaltyToThis _ -> Nothing
  CostComponent.RemoveLoyaltyFromThis _ -> Nothing
  CostComponent.RemoveCountersFromThis _ -> Nothing
  CostComponent.RemoveCounters _ -> Nothing
  CostComponent.PutCountersOnThis _ -> Nothing
  CostComponent.PutCountersOnPayer _ -> Nothing
  CostComponent.Blight blight
    | Maybe.isNothing (BlightCost.plain blight) -> Just Binding.blightCost
    | otherwise -> Nothing
  CostComponent.Forage _ -> Nothing
  CostComponent.RollDie _ -> Nothing
  CostComponent.FlipCoin -> Nothing
  CostComponent.MoveThisFrom _ -> Nothing
  CostComponent.MoveCardsFromGraveyard _ -> Nothing
  CostComponent.ExileMaterials _ -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.MoveCardsFromHand {} -> Nothing
  CostComponent.RevealCardsFromHand _ -> Nothing
  CostComponent.Behold _ -> Just Binding.beheldObject
  CostComponent.BeholdAndExile _ -> Nothing
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Nothing
  CostComponent.ChooseOpponent _ -> Nothing
  CostComponent.PlayersAct _ -> Nothing
  CostComponent.AddMana _ -> Nothing
  CostComponent.GainControl _ -> Nothing
  CostComponent.ChooseQuality _ -> Nothing
  CostComponent.Waterbend _ -> Just Binding.waterbendCost
  CostComponent.WaterbendInstead _ -> Nothing
  CostComponent.TapInsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing

-- | `announcedRecord` over a whole cost.
announcedRecords :: Cost.Cost Keyword.Type.Keyword -> Set.Set SlotName.SlotName
announcedRecords = Set.fromList . Maybe.mapMaybe announcedRecord . Cost.components

-- CR 119.4's payments a cost owes OUTSIDE its mana part, added up -- what CR
-- 118.3 makes the mana part's own life share a total with. Total, so a new
-- life-spending component cannot be added without answering here. The payer and
-- the board are PayComputedLife's, whose amount is measured against them.
lifeOwedBy :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Natural.Type.Natural
lifeOwedBy pid oid gs = Foldable.sum . fmap (lifeOwedByComponent pid oid gs)

lifeOwedByComponent :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostComponent.CostComponent Keyword.Type.Keyword -> Natural.Type.Natural
lifeOwedByComponent pid oid gs component = case component of
  CostComponent.PayLife (CostAmount.Fixed n) -> n
  -- 0, an unannounced X naming no amount to owe. Not a claim that this component
  -- is free: `canPayComponent` refuses it outright.
  CostComponent.PayLife _ -> 0
  -- CR 118.3: shares a total with the life a mana ability spends. Parun.CostSpec's
  -- "CR 118.3 Murderous Betrayal's half and Mana Confluence's life are weighed
  -- together" is the proof.
  -- 0 where undefined, which `canPayComponent` refuses outright.
  CostComponent.PayComputedLife computed -> Maybe.fromMaybe 0 (computedLifeOf computed pid oid gs)
  CostComponent.TapThis -> 0
  CostComponent.UntapThis -> 0
  CostComponent.ExertThis -> 0
  CostComponent.SacrificeThis -> 0
  CostComponent.ReturnThis -> 0
  CostComponent.Sacrifice {} -> 0
  CostComponent.TapForTotalPower {} -> 0
  CostComponent.TapPermanents {} -> 0
  CostComponent.ReturnPermanents {} -> 0
  CostComponent.ExilePermanents {} -> 0
  CostComponent.Unattach _ -> 0
  CostComponent.DiscardCards {} -> 0
  CostComponent.DiscardThis _ -> 0
  CostComponent.RevealThis -> 0
  CostComponent.PutCardFromHandOntoBattlefield _ -> 0
  CostComponent.PayEnergy _ -> 0
  CostComponent.AddLoyaltyToThis _ -> 0
  CostComponent.RemoveLoyaltyFromThis _ -> 0
  CostComponent.RemoveCountersFromThis _ -> 0
  CostComponent.RemoveCounters {} -> 0
  CostComponent.PutCountersOnThis _ -> 0
  CostComponent.PutCountersOnPayer _ -> 0
  CostComponent.Blight _ -> 0
  CostComponent.Forage _ -> 0
  CostComponent.RollDie _ -> 0
  CostComponent.FlipCoin -> 0
  CostComponent.ChooseOpponent _ -> 0
  CostComponent.PlayersAct _ -> 0
  CostComponent.AddMana _ -> 0
  CostComponent.GainControl _ -> 0
  CostComponent.ChooseQuality _ -> 0
  CostComponent.Waterbend _ -> 0
  CostComponent.WaterbendInstead _ -> 0
  CostComponent.TapInsteadOfMana _ -> 0
  CostComponent.VariableAtLeast _ -> 0
  CostComponent.OneInstruction _ -> 0
  CostComponent.PayManaCostOf _ -> 0
  CostComponent.MoveThisFrom _ -> 0
  CostComponent.MoveCardsFromGraveyard {} -> 0
  CostComponent.ExileMaterials {} -> 0
  CostComponent.ExileTopFromGraveyard _ -> 0
  CostComponent.PutExiledIntoGraveyard _ -> 0
  CostComponent.CollectEvidence {} -> 0
  CostComponent.CollectEvidenceOfTargets -> 0
  CostComponent.ExileCardsTotalling _ -> 0
  CostComponent.MoveCardsFromHand {} -> 0
  CostComponent.RevealCardsFromHand _ -> 0
  CostComponent.Behold _ -> 0
  CostComponent.BeholdAndExile _ -> 0
  CostComponent.MoveTopOfLibrary _ -> 0
  CostComponent.RevealTopOfLibrary _ -> 0
  CostComponent.DrawCard -> 0
  CostComponent.RevealSecretChoice -> 0

-- CR 107.14's payments a cost owes outside its mana part, added up --
-- `lifeOwedBy`'s energy sibling, and what `repeatsOf`'s energyCeiling divides
-- by. Total for lifeOwedBy's reason.
energyOwedBy :: [CostComponent.CostComponent Keyword.Type.Keyword] -> Natural.Type.Natural
energyOwedBy = Foldable.sum . fmap energyOwedByComponent

energyOwedByComponent :: CostComponent.CostComponent Keyword.Type.Keyword -> Natural.Type.Natural
energyOwedByComponent component = case component of
  CostComponent.PayEnergy (CostAmount.Fixed n) -> n
  -- 0, an unannounced PayLife's answer in lifeOwedByComponent and for its
  -- reason.
  CostComponent.PayEnergy _ -> 0
  CostComponent.PayLife _ -> 0
  CostComponent.PayComputedLife _ -> 0
  CostComponent.TapThis -> 0
  CostComponent.UntapThis -> 0
  CostComponent.ExertThis -> 0
  CostComponent.SacrificeThis -> 0
  CostComponent.ReturnThis -> 0
  CostComponent.Sacrifice {} -> 0
  CostComponent.TapForTotalPower {} -> 0
  CostComponent.TapPermanents {} -> 0
  CostComponent.ReturnPermanents {} -> 0
  CostComponent.ExilePermanents {} -> 0
  CostComponent.Unattach _ -> 0
  CostComponent.DiscardCards {} -> 0
  CostComponent.DiscardThis _ -> 0
  CostComponent.RevealThis -> 0
  CostComponent.PutCardFromHandOntoBattlefield _ -> 0
  CostComponent.AddLoyaltyToThis _ -> 0
  CostComponent.RemoveLoyaltyFromThis _ -> 0
  CostComponent.RemoveCountersFromThis _ -> 0
  CostComponent.RemoveCounters {} -> 0
  CostComponent.PutCountersOnThis _ -> 0
  CostComponent.PutCountersOnPayer _ -> 0
  CostComponent.Blight _ -> 0
  CostComponent.Forage _ -> 0
  CostComponent.RollDie _ -> 0
  CostComponent.FlipCoin -> 0
  CostComponent.ChooseOpponent _ -> 0
  CostComponent.PlayersAct _ -> 0
  CostComponent.AddMana _ -> 0
  CostComponent.GainControl _ -> 0
  CostComponent.ChooseQuality _ -> 0
  CostComponent.Waterbend _ -> 0
  CostComponent.WaterbendInstead _ -> 0
  CostComponent.TapInsteadOfMana _ -> 0
  CostComponent.VariableAtLeast _ -> 0
  CostComponent.OneInstruction _ -> 0
  CostComponent.PayManaCostOf _ -> 0
  CostComponent.MoveThisFrom _ -> 0
  CostComponent.MoveCardsFromGraveyard {} -> 0
  CostComponent.ExileMaterials {} -> 0
  CostComponent.ExileTopFromGraveyard _ -> 0
  CostComponent.PutExiledIntoGraveyard _ -> 0
  CostComponent.CollectEvidence {} -> 0
  CostComponent.CollectEvidenceOfTargets -> 0
  CostComponent.ExileCardsTotalling _ -> 0
  CostComponent.MoveCardsFromHand {} -> 0
  CostComponent.RevealCardsFromHand _ -> 0
  CostComponent.Behold _ -> 0
  CostComponent.BeholdAndExile _ -> 0
  CostComponent.MoveTopOfLibrary _ -> 0
  CostComponent.RevealTopOfLibrary _ -> 0
  CostComponent.DrawCard -> 0
  CostComponent.RevealSecretChoice -> 0

-- The counters a cost removes (CR 118.3, 122.1) -- `claimsOf`'s counter sibling,
-- what the mana paying the cost cannot also spend and what `repeatsOf`'s
-- counterCeiling divides by. Total for lifeOwedBy's reason: a new component
-- removing counters cannot be added without answering here.
--
-- Only the REMOVING component counts. CostComponent.PutCountersOnThis
-- moves the resource the other way, so folding it in would net two components
-- that CR 122.1 never nets -- and CR 601.2h leaves the payment's ORDER to the
-- payer, so a cost holding both has no fixed number of counters to divide.
counterClaimsOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> GameState.GameState -> [CounterClaim.CounterClaim Keyword.Type.Keyword]
counterClaimsOf slots pid oid components gs = counterClaimsUnder (asItStands gs) slots pid oid components

-- `counterClaimsOf`, each component's read off the board `supposed` has it paid
-- on.
counterClaimsUnder :: Supposition -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> [CounterClaim.CounterClaim Keyword.Type.Keyword]
counterClaimsUnder supposed slots pid oid = filter ((> 0) . CounterClaim.count) . Maybe.mapMaybe (\component -> counterClaimOf slots pid oid component (snd (supposed component)))

counterClaimOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Maybe (CounterClaim.CounterClaim Keyword.Type.Keyword)
counterClaimOf slots pid oid component gs =
  let carriedBy which holder = flattenMixed (Map.singleton holder (removableCounters which holder gs))
   in case component of
        CostComponent.RemoveCountersFromThis removal -> case (CountersOnThis.count removal, counterHolder slots oid removal) of
          (CostAmount.Fixed n, Just holder) -> Just (CounterClaim.MkCounterClaim (carriedBy (WhichCounters.OfKind (CountersOnThis.kind removal)) holder) n)
          -- An amount not yet announced, which is no number of counters.
          _ -> Nothing
        CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed n)) which criterion _ partner) ->
          Just
            ( CounterClaim.MkCounterClaim
                ( case (criterion, partner) of
                    -- Morselhoarder, Petalmane Baku: no pool to walk the board for.
                    (Filter.Type.IsSource, Nothing) -> carriedBy which oid
                    _ -> flattenMixed (mixedRemovalCandidates slots pid oid which partner criterion gs)
                )
                n
            )
        -- Not yet announced, the arm above's; or every counter, payable whatever is
        -- left of them (`canPayComponent`).
        CostComponent.RemoveCounters {} -> Nothing
        CostComponent.PutCountersOnThis _ -> Nothing
        CostComponent.PutCountersOnPayer _ -> Nothing
        CostComponent.PayLife _ -> Nothing
        CostComponent.PayComputedLife _ -> Nothing
        CostComponent.TapThis -> Nothing
        CostComponent.UntapThis -> Nothing
        CostComponent.ExertThis -> Nothing
        CostComponent.SacrificeThis -> Nothing
        CostComponent.ReturnThis -> Nothing
        CostComponent.Sacrifice {} -> Nothing
        CostComponent.TapForTotalPower {} -> Nothing
        CostComponent.TapPermanents {} -> Nothing
        CostComponent.ReturnPermanents {} -> Nothing
        CostComponent.ExilePermanents {} -> Nothing
        CostComponent.Unattach _ -> Nothing
        CostComponent.DiscardCards {} -> Nothing
        CostComponent.DiscardThis _ -> Nothing
        CostComponent.RevealThis -> Nothing
        CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
        CostComponent.PayEnergy _ -> Nothing
        CostComponent.AddLoyaltyToThis _ -> Nothing
        CostComponent.RemoveLoyaltyFromThis _ -> Nothing
        CostComponent.Blight _ -> Nothing
        CostComponent.Forage _ -> Nothing
        CostComponent.RollDie _ -> Nothing
        CostComponent.FlipCoin -> Nothing
        CostComponent.ChooseOpponent _ -> Nothing
        CostComponent.PlayersAct _ -> Nothing
        CostComponent.AddMana _ -> Nothing
        CostComponent.GainControl _ -> Nothing
        CostComponent.ChooseQuality _ -> Nothing
        CostComponent.Waterbend _ -> Nothing
        CostComponent.WaterbendInstead _ -> Nothing
        CostComponent.TapInsteadOfMana _ -> Nothing
        CostComponent.VariableAtLeast _ -> Nothing
        CostComponent.OneInstruction _ -> Nothing
        CostComponent.PayManaCostOf _ -> Nothing
        CostComponent.MoveThisFrom _ -> Nothing
        CostComponent.MoveCardsFromGraveyard {} -> Nothing
        CostComponent.ExileMaterials {} -> Nothing
        CostComponent.ExileTopFromGraveyard _ -> Nothing
        CostComponent.PutExiledIntoGraveyard _ -> Nothing
        CostComponent.CollectEvidence {} -> Nothing
        CostComponent.CollectEvidenceOfTargets -> Nothing
        CostComponent.ExileCardsTotalling _ -> Nothing
        CostComponent.MoveCardsFromHand {} -> Nothing
        CostComponent.RevealCardsFromHand _ -> Nothing
        CostComponent.Behold _ -> Nothing
        CostComponent.BeholdAndExile _ -> Nothing
        CostComponent.MoveTopOfLibrary _ -> Nothing
        CostComponent.RevealTopOfLibrary _ -> Nothing
        CostComponent.DrawCard -> Nothing
        CostComponent.RevealSecretChoice -> Nothing

-- CR 118.3 for ONE component. `slots` is what CR 601.2c has bound, or would bind
-- under the announcement the caller is measuring; every criterion below is read
-- against it, so a gate and CR 601.2h's payment answer one question.
canPayComponent :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Bool
canPayComponent slots pid oid component gs = canPayComponentGiven (Snapshot.onDemand gs) slots pid oid component gs

-- The same gate read off a snapshot of `gs` the caller already took.
canPayComponentGiven :: Snapshot.Snapshot -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> GameState.GameState -> Bool
canPayComponentGiven board slots pid oid component gs = case component of
  -- CR 107.5: a permanent that's already tapped can't be tapped again to pay the
  -- cost; CR 101.2: nor one an effect says can't become tapped.
  CostComponent.TapThis -> case Game.lookupObject oid gs of
    Nothing -> False
    Just obj ->
      Set.member oid (GameState.battlefield gs)
        && Object.tapped obj == TapState.Untapped
        && Event.tapPermitted TapCause.OtherTap oid gs
  -- CR 107.6: the mirror of TapThis above, and CR 614.17b: not while an effect
  -- says it can't become untapped (Blossombind's ruling).
  CostComponent.UntapThis -> case Game.lookupObject oid gs of
    Nothing -> False
    Just obj ->
      Set.member oid (GameState.battlefield gs)
        && Object.tapped obj == TapState.Tapped
        && not (UntapRestriction.cantBecomeUntapped oid gs)
  -- CR 701.43c: only a permanent; CR 701.43b asks nothing else of it.
  CostComponent.ExertThis -> Set.member oid (GameState.battlefield gs)
  -- CR 701.21a: only a permanent, and only one this player controls -- and CR
  -- 101.2, only one no effect says can't be sacrificed. Read here and not left to
  -- the funnel, a cost announced as payable and then unpayable spending an
  -- activation for nothing (CR 118.3).
  CostComponent.SacrificeThis ->
    Set.member oid (GameState.battlefield gs)
      && Projection.controllerOf oid gs == Just pid
      && not (ObjectRestriction.cantBeSacrificed oid gs)
  -- CR 118.1 as a cost: only a permanent, and only one this player controls, no
  -- rule's doing (`returnCandidates`) but because no printing lets another player
  -- pay it -- SacrificeThis' two conjuncts above, read here rather than left to
  -- the funnel for that arm's reason.
  --
  -- WITHOUT CR 101.2's prohibition, deliberately: an effect saying a permanent
  -- can't be sacrificed says nothing about returning it to its owner's hand, and
  -- reading that guard here would refuse a cost the rules allow.
  -- data/scenarios/mana's
  -- cr-118-1-grinning-ignus-that-can-t-be-sacrificed-still-returns-for-its-cost
  -- proves it.
  CostComponent.ReturnThis ->
    Set.member oid (GameState.battlefield gs)
      && Projection.controllerOf oid gs == Just pid
  -- CR 119.4: payable only if the life total is at least the amount. This
  -- component ALONE, which is not CR 118.3's question -- canPay hands
  -- `lifeOwedBy`'s sum to the mana side, and this can only be the weaker check.
  CostComponent.PayLife amount -> payableAnnounced amount (\n -> Event.canPayLife pid n gs)
  -- CR 119.4 over the amount `computedLifeOf` measures; CR 903.4f makes an
  -- undefined one unpayable.
  CostComponent.PayComputedLife computed -> maybe False (\n -> Event.canPayLife pid n gs) (computedLifeOf computed pid oid gs)
  -- CR 701.21a: this player must control at least `n` matching permanents. This
  -- component ALONE, PayLife's caveat -- two Sacrifice components of one cost can
  -- each find the same permanent here, and `jointlyPayable` asks them together.
  --
  -- Every matching permanent, Soulblast's "sacrifice all creatures you
  -- control", is paid by however many there are, none included: the
  -- whole-hand discard's reading below.
  --
  -- CR 201.2b where the permanents must have different names (Transmutation
  -- Font): payable iff `n` candidates keep apart, Target.mostApart's largest
  -- such group. With no axis to keep apart that is every candidate.
  CostComponent.Sacrifice (Sacrifice.MkSacrifice count criterion axes) -> case count of
    ObjectCount.Exactly amount -> payableAnnounced amount $ \n ->
      apartCount axes (Replacement.sacrificeCandidatesGiven board (Just pid) slots pid (Just oid) criterion gs) gs >= n
    ObjectCount.Every -> True
  -- CR 702.122a: payable iff SOME subset of the candidates reaches the
  -- threshold, decided without enumerating one -- the greatest total any subset
  -- can reach is the sum of the candidates' POSITIVE powers, since adding one of
  -- power 0 or less cannot raise it and the player is never obliged to. Exact
  -- rather than a bound, and `>=` because CR 702.122a says "or greater". A
  -- threshold of 0 is payable by the empty set, with no special case.
  CostComponent.TapForTotalPower payload@(TapForTotalPower.MkTapForTotalPower n _ keyword _) ->
    Foldable.sum (fmap (max 0 . (\candidate -> tapPowerGiven keyword (Snapshot.projected board) pid oid candidate gs)) (totalPowerCandidatesGiven board slots pid oid payload gs)) >= toInteger n
  -- Sacrifice's arm read over tapping: the count is HOW MANY, so the question is
  -- a size and not a sum. "Untapped" is not asked here and is not missing -- CR
  -- 107.5's exclusion is not this component's, so a card that wants it prints it
  -- (Springleaf Drum's criterion carries `Not IsTapped`). This component ALONE,
  -- Sacrifice's caveat; ManaSpec's "one creature cannot pay for both Drums" is
  -- the test that `jointlyPayable` asks them together.
  --
  -- CR 205.3m where the permanents must share a creature type: payable iff n
  -- candidates hold ONE type in common, the largest such group.
  CostComponent.TapPermanents tap@(TapPermanents.MkTapPermanents amount _ sharing _) -> payableAnnounced amount $ \n ->
    sharingCount sharing (turnCandidatesGiven board slots pid oid tap gs) gs >= n
  -- CR 118.3: this player must have at least `n` permanents the criterion
  -- admits to return. TapPermanents' arm above over a different action, and
  -- WITHOUT CR 101.2's sacrifice prohibition for the reason ReturnThis' arm
  -- gives. `claimOf` must agree.
  --
  -- REDUNDANT with that claim on every board this pool can build, which is why
  -- Parun.CostSpec asks this function directly: relaxing this arm alone leaves
  -- the gate green, `jointlyPayable`'s empty pool refusing the same activation.
  CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents amount criterion) -> payableAnnounced amount $ \n ->
    Natural.length (returnCandidatesGiven board slots pid oid criterion gs) >= n
  -- CR 118.3 for the exile, the arm above's reading over the same pool.
  CostComponent.ExilePermanents exile@(ExilePermanents.MkExilePermanents n _ _) ->
    Natural.length (exilePermanentsCandidatesGiven board slots pid oid exile gs) >= n
  -- CR 118.3: payable only if a permanent the criterion admits is attached to
  -- something.
  CostComponent.Unattach criterion -> not (Foldable.null (unattachCandidatesGiven board slots pid oid criterion gs))
  -- CR 118.3: payable only if the hand holds at least that many cards the
  -- criterion admits -- Magmatic Insight is uncastable out of a landless hand
  -- however many cards it holds.
  --
  -- `oid` is excluded, and that is CR 601.2a rather than a convenience: the card
  -- moves to the stack at step (a), so it cannot be discarded to pay its own
  -- additional cost. Load-bearing for the OFFER, which Cast.castable measures
  -- while the card is still in hand -- without it a hand of "Cathartic Reunion
  -- plus one other card" would offer the Reunion on the strength of itself.
  --
  -- CR 201.2a where the cards must share a name: TapPermanents' largest group
  -- above, so Sphinx of the Chimes is not offered out of a hand of two names.
  -- CR 201.2b where they must have different ones: Sacrifice's largest group
  -- kept apart, so Ormos, Archive Keeper is not offered out of a hand of two.
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly amount) criterion _ sharing axes) -> payableAnnounced amount $ \n ->
    let candidates = discardCandidates slots pid oid criterion gs
     in sharingCount sharing candidates gs >= n && apartCount axes candidates gs >= n
  -- "Discard your hand" discards every card there is, so an empty hand pays it
  -- (CR 118.3 asks for no resource it lacks). data/scenarios/cost's "Slate of
  -- Ancestry's discard-your-hand cost is paid with an empty hand" proves it.
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every _ _ _ _) -> True
  -- CR 118.3: payable only if the hand holds a card the criterion admits. This
  -- is what keeps Hakbal of the Surging Soul's landless controller from being
  -- offered a cost they cannot pay -- CR 118.12's offer is gated on
  -- affordability by Resolve.payGatePaidBy, so an empty pool takes the "doesn't"
  -- branch with no prompt at all.
  CostComponent.PutCardFromHandOntoBattlefield criterion ->
    not (Foldable.null (putOntoBattlefieldCandidates slots pid oid criterion gs))
  -- CR 118.3: payable only if the hand holds a card the criterion admits, the
  -- arm above's reading. `claimOf` must agree.
  --
  -- REDUNDANT with that claim on every board Cadaverous Bloom can build, the
  -- ReturnPermanents arm's note above: relaxing this arm to True leaves
  -- Parun.CostSpec's Cadaverous Bloom cases green, the empty claim pool refusing
  -- the same activation. A FENCE, not proven behaviour.
  CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand amount criterion _) ->
    payableAnnounced amount (\n -> Natural.length (moveFromHandCandidates slots pid oid criterion gs) >= n)
  -- CR 118.3: payable only if the hand holds that many cards the criterion
  -- admits, the arm above's reading. What it decides is the OFFER: `payComponent`
  -- below answers Unpaid on too small a pool anyway, so a caster with no creature card is refused
  -- either way -- Parun.CostSpec's "CR 118.3 the cast is not offered at all" is the
  -- assertion this arm alone reddens, and the two beneath it hold without it.
  --
  -- Where the cards must share a trait (CR 105.2), DiscardCards' largest group
  -- above, so Illuminated Folio is not offered out of a hand of no shared colour:
  -- the scenario illuminated-folio-is-not-offered-without-two-cards-sharing-a-color.
  CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand (ObjectCount.Exactly amount) criterion sharing) ->
    payableAnnounced amount (\n -> sharingCount sharing (revealFromHandCandidates slots pid oid criterion gs) gs >= n)
  -- "Reveal your hand" reveals every card there is, so an empty hand pays it,
  -- the whole-hand discard's reading above; Sasaya, Orochi Ascendant's ruling
  -- (2005-06-01) asks no land to activate it.
  CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand ObjectCount.Every _ _) -> True
  -- CR 118.3: payable only if the payer's hand and battlefield together hold at
  -- least `n` objects the criterion admits, RevealCardsFromHand's arm above over
  -- CR 701.4a's two zones at once. What it decides is the OFFER;
  -- `payComponent` answers Unpaid on too small a pool either way. Parun.CostSpec's
  -- "CR 118.3 two Elementals cannot behold three" is the proof.
  --
  -- Where the payer first chooses a type (Behold.chosenType), payable while
  -- some type leaves that many: `beholdableTypes`.
  CostComponent.Behold behold -> case Behold.chosenType behold of
    Nothing -> Natural.length (beholdCandidates Nothing (Behold.cardZone behold) slots pid oid (Behold.whichObjects behold) gs) >= Behold.count behold
    Just family -> not (Foldable.null (beholdableTypes slots pid oid behold family gs))
  -- The arm above at a count of one: CR 118.3 asks the same pool, the exile
  -- spending what it beheld.
  CostComponent.BeholdAndExile criterion ->
    not (Foldable.null (beholdCandidates Nothing Zone.Hand slots pid oid criterion gs))
  -- CR 702.29a: payable only while the card is in the paying player's hand.
  -- Asked of the zone and the owner rather than of control, CR 108.4 giving a
  -- card in a hand no controller and CR 400.3 putting it in its OWNER's.
  CostComponent.DiscardThis _ -> case Game.lookupObject oid gs of
    Nothing -> False
    Just obj -> Object.zone obj == Zone.Hand && Object.owner obj == pid
  -- CR 701.20a: the same gate, the card revealed being in the payer's hand, or
  -- in the command zone for commander ninjutsu (CR 702.49d).
  CostComponent.RevealThis -> case Game.lookupObject oid gs of
    Nothing -> False
    Just obj -> Foldable.elem (Object.zone obj) [Zone.Hand, Zone.Command] && Object.owner obj == pid
  -- CR 118.3: payable only while the card is in the paying player's own
  -- graveyard or hand, the zone the component names -- DiscardThis' shape. This
  -- is CR 113.6m's whole enforcement for the COST, so the zone gate Activate
  -- applies to the OFFER is not the only thing between a Loxodon Surveyor on the
  -- battlefield and a free draw.
  --
  -- Off the battlefield it is ReturnThis' two conjuncts above instead, CONTROL
  -- and not ownership (CR 108.3, 602.2): a Timestream Navigator its controller
  -- does not own still pays, into its owner's library (CR 400.3). WITHOUT CR
  -- 101.2's prohibition, for ReturnThis' reason. Parun.CostSpec's "CR 406.2 a
  -- MoveThisFrom off the battlefield needs a permanent this player controls" and
  -- data/scenarios/timestream-navigator/ prove it.
  CostComponent.MoveThisFrom move -> case MoveThisFrom.zone move of
    Zone.Battlefield ->
      Set.member oid (GameState.battlefield gs)
        && Projection.controllerOf oid gs == Just pid
    zone -> case Game.lookupObject oid gs of
      Nothing -> False
      Just obj -> Object.zone obj == zone && Object.owner obj == pid
  -- CR 118.3: payable only if the graveyards the scope names hold at least that
  -- many matching cards. Headless Skaab with an empty graveyard is never OFFERED
  -- rather than merely unpaid, which is what puts the additional cost INSIDE the
  -- total cost as CR 601.2f says. This component ALONE, Sacrifice's caveat.
  -- Where the cards share an owner, one graveyard must hold that many (CR 400.3):
  -- redundant with claimOf's grouping for a one-component cost, Night Soil's
  -- and Jötun Grunt's scenarios staying green with either one relaxed.
  --
  -- Every matching card is paid by however many there are, none included
  -- (Grip of Amnesia's ruling), the whole-hand discard's reading.
  CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard count criterion _ scope sharing) -> case count of
    ObjectCount.Exactly amount -> payableAnnounced amount (\n -> sharingCount sharing (exileCandidatesGiven board slots pid oid scope criterion gs) gs >= n)
    ObjectCount.Every -> True
  -- CR 118.3: the arm above over CR 702.167a's two pools at once, so that a craft
  -- ability is not OFFERED where the battlefield and the graveyard together hold
  -- too few materials. ">=" answers both readings of the count: an exact one is
  -- payable at exactly that many and a minimum at that many or more, so rule
  -- 702.167a's "one or more" moves the CEILING and never the floor.
  --
  -- `oneEach` asks that some choice also meet every one of its criteria by a
  -- different object: a matching over the whole pool saturating them
  -- (`materialsMatch`), and an exact count no smaller than the criteria.
  --
  -- `sharing` asks for that many holding one value in common (`sharingCount`).
  -- Redundant with stayingOf's grouping, Eye of Ojer Taq's scenarios staying
  -- green with this one relaxed.
  CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials n orMore criterion oneEach sharing) ->
    let candidates = materialCandidates slots pid oid criterion gs
     in sharingCount sharing candidates gs >= n
          && (orMore || n >= Natural.length oneEach)
          && materialsMatch slots pid oid oneEach (Set.fromList candidates) gs
  -- CR 118.3, and CR 701.59b for collect evidence: a player who cannot meet the
  -- total can't pay at all. The arm above read as a TOTAL rather than a size,
  -- TapForTotalPower's question one zone over: whether SOME subset of the pool
  -- meets the comparison and the fewest (Filter.someSubsetMeets), which for
  -- Baron Helmut Zemo's "or more" is every matching card together, and for
  -- Fabrication Foundry's exact X a search. Unpayable while unannounced.
  CostComponent.ExileCardsTotalling exile ->
    payableAnnounced (ExileCardsTotalling.threshold exile) (\n -> totallingPayable board slots pid oid exile n gs)
  CostComponent.CollectEvidence _ amount -> payableAnnounced amount (\n -> canPayComponentGiven board slots pid oid (CostComponent.ExileCardsTotalling (evidenceExile n)) gs)
  -- The arm above at the amount these slots fix (fixComputed).
  CostComponent.CollectEvidenceOfTargets -> canPayComponentGiven board slots pid oid (fixComputed slots gs component) gs
  -- CR 118.3 again: payable only if the graveyard holds enough matching cards,
  -- since the top ones are then determined.
  CostComponent.ExileTopFromGraveyard exile ->
    Maybe.isJust (topExileCandidates slots pid oid exile gs)
  -- CR 118.3: payable only if exile holds a card the criterion admits.
  CostComponent.PutExiledIntoGraveyard criterion ->
    not (Foldable.null (exiledCandidatesGiven board slots pid oid criterion gs))
  -- CR 107.14 / CR 118.3: payable only if the player has at least that many
  -- energy counters.
  CostComponent.PayEnergy amount -> payableAnnounced amount (Game.energyOf pid gs >=)
  -- CR 606.4: always payable, CR 606.6 gating only the removing half -- but the
  -- permanent must still be one this player controls (CR 606.3) on the
  -- battlefield, rule 606.4 putting the counters on "that permanent". CR
  -- 614.17b with CR 101.2: a prohibition on loyalty counters going on it makes
  -- a nonzero one unpayable, PutCountersOnThis below's gate; CR 107.7's [0]
  -- puts none and stays payable, and so does a loyalty that is toughness
  -- (Event.loyaltyAsToughness), no counter moving.
  CostComponent.AddLoyaltyToThis n ->
    Set.member oid (GameState.battlefield gs)
      && Projection.controllerOf oid gs == Just pid
      && (n == 0 || Event.loyaltyAsToughness oid CounterKind.Loyalty gs || not (CounterRestriction.prohibited CounterAct.Put oid CounterKind.Loyalty gs))
  -- CR 606.6: a negative loyalty cost can't be activated unless the permanent
  -- has at least that many loyalty counters -- its loyalty,
  -- Projection.loyaltyOn. "At least that many" is >=, so a -1 at exactly 1
  -- loyalty IS activatable and CR 704.5i then buries the planeswalker. Rule
  -- 606.6's "taking into account any additional costs" is
  -- already answered, `plusComponents` having combined the symbols (CR 606.5).
  CostComponent.RemoveLoyaltyFromThis amount -> payableAnnounced amount $ \n ->
    Set.member oid (GameState.battlefield gs)
      && Projection.controllerOf oid gs == Just pid
      && Projection.loyaltyOn oid gs >= n
  -- CR 118.3: payable only while the permanent still carries at least that many
  -- counters of the kind -- "a player can't pay a cost without having the necessary
  -- resources to pay it fully". CR 606.6 is the loyalty-only analogue and is NOT
  -- the rule here. ">=" for that arm's reason: a removal of exactly what is there
  -- is payable and leaves none.
  --
  -- Deliberately NOT gated on control, unlike the loyalty arms above and like
  -- PutCountersOnThis below: CR 122 qualifies a counter by the object it
  -- sits on and by nothing else, and CR 602.1a already fixes the payer as the
  -- player activating the ability. Mana Cache pairs this component with an
  -- Activator.AnyPlayer clause, and the scenario
  -- data/scenarios/mana/cr-605-3a-bob-pays-for-his-spell-from-alice-s-cache-and-not-from-her-workhorse.json
  -- proves an opponent's activation spends its counter.
  CostComponent.RemoveCountersFromThis removal -> payableAnnounced (CountersOnThis.count removal) $ \n -> case counterHolder slots oid removal of
    Nothing -> False
    Just holder ->
      Set.member holder (GameState.battlefield gs)
        && Foldable.sum (removableCounters (WhichCounters.OfKind (CountersOnThis.kind removal)) holder gs) >= n
  -- CR 118.3 again, asked of the payer's BOARD rather than of `oid`: payable
  -- only while some permanent the criterion admits carries at least that many
  -- +1\/+1 counters. What it decides is the OFFER -- an activated ability whose
  -- cost includes one is never offered where no such permanent exists (CR
  -- 601.2h's "unpayable costs can't be paid", reaching an activation through CR
  -- 602.2b).
  --
  -- The count and the criterion are read TOGETHER, in
  -- `counterRemovalCandidates`: a board of creatures each carrying one counter
  -- cannot pay a cost that removes two, and asking the two questions separately
  -- would offer it.
  --
  -- Spread FROM AMONG several permanents, the count is read against the
  -- counters the admitted permanents carry BETWEEN them: two creatures with one
  -- counter each pay Novijen Sages' two.
  --
  -- This component ALONE, Sacrifice's caveat: the counters it shares with
  -- another component, or with the mana abilities paying the cost, are
  -- Mana.canPayCommitting's (`counterClaimsOf`).
  --
  -- EVERY counter is payable whatever the board: all of none is still all, so
  -- CR 118.3 finds nothing missing (Sacrifice's Every, above).
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents ObjectCount.Every _ _ _ _) -> True
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly amount) which criterion spread partner) -> payableAnnounced amount $ \n -> case spread of
    CounterSpread.FromOne -> not (Foldable.null (counterRemovalCandidates slots pid oid n which partner criterion gs))
    CounterSpread.FromAmong -> Foldable.sum (spreadRemovalCandidates slots pid oid which partner criterion gs) >= n
    CounterSpread.FromAmongAtLeast -> Foldable.sum (spreadRemovalCandidates slots pid oid which partner criterion gs) >= n
    -- Refused by Parun.Codec.CountersFromPermanents: no cost removes up to a
    -- count.
    CounterSpread.FromAmongAtMost -> False
  -- CR 701.63a puts the counters on "that permanent" (`counterHolder`), and
  -- Yisan, the Wanderer Bard on itself, so what can make this unpayable is the
  -- permanent no longer being there, or CR 118.3 with CR 101.2: an effect saying
  -- counters of that kind can't be put on it (Suncleanser's ruling). Deliberately
  -- NOT gated on control, unlike the loyalty arms above: CR 122.6 asks nothing of
  -- who controls the permanent, and who pays is the card's `payer`.
  CostComponent.PutCountersOnThis placement -> payableAnnounced (CountersOnThis.count placement) $ \_ -> case counterHolder slots oid placement of
    Nothing -> False
    Just holder ->
      Set.member holder (GameState.battlefield gs)
        && not (CounterRestriction.prohibited CounterAct.Put holder (CountersOnThis.kind placement) gs)
  -- PutCountersOnThis' gate on CR 122.1's other holder: CR 118.3 with CR 101.2
  -- makes it unpayable while an effect says the payer can't get counters of
  -- that kind (Melira, Sylvok Outcast; Solemnity's ruling of 2017-07-14).
  -- Nothing else can refuse it, no player lacking room for a counter.
  CostComponent.PutCountersOnPayer placement ->
    not (PlayerEffect.prohibitsCounters pid (CountersOnPayer.kind placement) gs)
  -- CR 701.68b: a player unable to put the counters on a creature they control
  -- can't choose to blight. Nothing about `oid` and nothing about N -- rule
  -- 701.68a's candidate is qualified by CONTROL, the whole difference from
  -- PutCountersOnThis above; the two share only the CR 118.3 counter gate,
  -- here inside Blight.payable.
  -- A plain counter cost is CR 118.3 over its own candidates (`plainCounterPool`):
  -- Sheltering Ancient's ruling makes it unpayable where no opponent controls a
  -- creature.
  CostComponent.Blight blight -> payableAnnounced (BlightCost.amount blight) $ \_ -> case BlightCost.plain blight of
    Nothing -> Blight.canBlight pid gs
    Just chosen -> not (Foldable.null (plainCounterPool board slots oid chosen pid gs))
  -- CR 119.7: a cost that has a player gain life can't be paid toward one who
  -- can't gain life, and CR 121.2b likewise of a draw (`costActors`).
  CostComponent.PlayersAct cost -> Maybe.isJust (costActors slots pid cost gs)
  -- Nothing to run short of: the payment adds mana rather than spending it.
  CostComponent.AddMana _ -> True
  -- CR 118.3: payable only while the criterion admits a permanent; a cost
  -- repeated per age counter asks `jointlyPayable` for that many distinct
  -- ones (Herald of Leshrac's ruling).
  CostComponent.GainControl criterion -> not (Foldable.null (controllablePoolGiven board slots pid oid criterion gs))
  -- CR 118.3: a player who can neither exile three cards from their graveyard
  -- nor sacrifice a Food can't choose either half, which is how a forage COST is
  -- unpayable rather than a no-op -- CR 601.2h's "unpayable costs can't be paid",
  -- reaching an activation through CR 602.2b, so the ability is never offered.
  -- Nothing about `oid`: rule 701.61a's candidates are qualified by the FORAGER's
  -- own graveyard and control, the Blight arm above's shape.
  CostComponent.Forage foods -> Forage.canForage (admitsFood pid oid foods gs) pid gs
  -- CR 706.1's roll, FlipCoin's answer just below and for its reason.
  CostComponent.RollDie _ -> True
  -- Always payable: CR 705.1's coin is not one of CR 118.3's resources, so there
  -- is no board on which a player lacks it. The OUTCOME does not enter into it --
  -- a flip the payer goes on to lose pays the cost exactly as a won one does.
  CostComponent.FlipCoin -> True
  -- CR 102.2 / CR 104.2a: rule 702.174a's cost names an opponent, so a payer
  -- with none left, or none in range (CR 801.5a), cannot pay it -- the payment
  -- arm's own offer. Nothing about `oid`: the choice is about the table, not
  -- about the object the cost is on.
  CostComponent.ChooseOpponent _ -> not (Foldable.null (Players.offer pid gs PlayerRelation.Opponent))
  -- Always payable: every printed choice offers an option (a family's closed
  -- list, CR 205.3m, 205.3j, 305.6, is never empty; a number's range holds its
  -- least), and choosing spends nothing.
  CostComponent.ChooseQuality _ -> True
  -- Always payable once announced: rule 701.67a's licence spends nothing of
  -- its own, and the mana it scopes is the cost's own mana part, which the mana
  -- half gates.
  CostComponent.Waterbend amount -> payableAnnounced amount (const True)
  CostComponent.WaterbendInstead _ -> True
  CostComponent.TapInsteadOfMana _ -> True
  CostComponent.VariableAtLeast _ -> True
  CostComponent.OneInstruction _ -> True
  -- CR 118.6: withManaCostsOf folds it into the mana part before any gate; one
  -- left unfolded names no mana cost, so it is unpayable. An amount still to be
  -- announced spends nothing yet: substituteCounts folds it once announced, and
  -- the mana half gates it there.
  CostComponent.PayManaCostOf (ManaCostSource.Amount (CostAmount.Announced _)) -> True
  CostComponent.PayManaCostOf _ -> False
  -- CR 701.17b's last sentence, stated of costs in as many words: "the player
  -- can't pay a cost that includes milling a number of cards greater than the
  -- number of cards in their library". Not the general "as many as possible" of
  -- rule 701.17b's third sentence, which is about an INSTRUCTION to mill. CR
  -- 118.3 says the same of an exile: ten cards are the resources ten exiles
  -- need.
  --
  -- This component ALONE, Sacrifice's caveat: two moves in one cost can each
  -- see the same cards here, and `jointlyPayable` asks them together.
  CostComponent.MoveTopOfLibrary move -> Natural.length (Game.cardsIn Zone.Library pid gs) >= MoveTopOfLibrary.count move
  -- CR 118.3: there must be that many cards to show.
  CostComponent.RevealTopOfLibrary n -> Natural.length (Game.cardsIn Zone.Library pid gs) >= n
  -- CR 121.3: a draw from an empty library is still a draw the payer may choose,
  -- unless an effect says they can't draw (CR 121.2b's limit, counted across the
  -- whole cost by `jointlyPayable`).
  CostComponent.DrawCard -> not (PlayerEffect.prohibitsDrawing pid gs)
  -- The card's ruling: only the player who secretly chose can reveal the
  -- choice, so a new controller can't pay, nor anyone where none was made.
  CostComponent.RevealSecretChoice -> Maybe.isJust (secretChoiceOf pid oid gs)

-- CR 601.2b: a component BEFORE X is announced names no amount to measure, so
-- it is unpayable -- CR 601.2 reverses a casting a player cannot comply with
-- rather than choosing a value for them. Unreachable from every cast and
-- activation path, each of which substitutes before it measures or pays; a
-- fence, with Parun.CostSpec's "an unannounced X is unpayable" cases as the
-- test.
payableAnnounced :: CostAmount.CostAmount -> (Natural.Type.Natural -> Bool) -> Bool
payableAnnounced amount payable = case amount of
  CostAmount.Fixed n -> payable n
  CostAmount.Announced _ -> False
  CostAmount.PlayerCount _ -> False

-- The permanent a counter cost puts its counters on or takes them off: the one
-- the cost is on, or the one object its slot names (CR 701.63a's "that
-- permanent", Warden of the Grove's creature that entered). Nothing where the
-- slot names none or several, which leaves the cost unpayable (CR 118.3).
counterHolder :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ObjectId.ObjectId -> CountersOnThis.CountersOnThis keyword -> Maybe ObjectId.ObjectId
counterHolder slots oid counters = case CountersOnThis.holder counters of
  Nothing -> Just oid
  Just slot -> case fmap Set.toList (Map.lookup slot slots) of
    Just [Recipient.ToObject holder] -> Just holder
    _ -> Nothing

-- `payableAnnounced`'s payment half: Unpaid rather than a guessed 0, which CR
-- 734.1 turns into the reversal of the whole casting (CR 601.2h refusing it).
paidAnnounced :: CostAmount.CostAmount -> (Natural.Type.Natural -> Game.Type.Game Payment.Payment) -> Game.Type.Game Payment.Payment
paidAnnounced amount pay' = case amount of
  CostAmount.Fixed n -> pay' n
  CostAmount.Announced _ -> pure Payment.Unpaid
  CostAmount.PlayerCount _ -> pure Payment.Unpaid

-- `paidAnnounced` over an ObjectCount: Every pays for `every`, the number of
-- matching objects there are.
paidCount :: ObjectCount.ObjectCount -> Natural.Type.Natural -> (Natural.Type.Natural -> Game.Type.Game Payment.Payment) -> Game.Type.Game Payment.Payment
paidCount count every pay' = case count of
  ObjectCount.Exactly amount -> paidAnnounced amount pay'
  ObjectCount.Every -> pay' every

-- CR 601.2c / 602.2b: what the announcement had bound by the time CR 601.2h pays
-- -- the targets, and CR 601.2b's X -- read off the stack object `pay` is handed
-- as `announced`, the one holder both Parun.Engine.Cast and Parun.Engine.Activate
-- stamp before paying. Nothing for a payment with no announcement behind it.
--
-- Parun.Engine.Binding.slotObjects rather than the raw bindings, so a batch slot
-- is visible whole -- the same map every resolution-time Context carries.
announcedSlots :: Maybe ObjectId.ObjectId -> GameState.GameState -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient)
announcedSlots announced gs = case announced >>= \a -> Game.lookupObject a gs of
  Nothing -> Map.empty
  Just obj -> Binding.recipientsBySlot (Binding.targetsOf (Object.bindings obj)) (Object.bindings obj)

-- Does this cost's payability DEPEND on what CR 601.2c binds? A criterion that
-- names no slot answers the same against every slot map, so a gate measuring
-- such a cost may read the empty one and be exact; one that names a slot may
-- not, and its gate owes the lookahead over the announcements still open
-- (Parun.Engine.Cast.payableCostAt, Parun.Engine.Activatable.aimingSomewhere).
--
-- The classification is a Filter's, never a component's identity: every
-- criterion a component carries goes through BoundSlots.boundSlots.
--
-- So does an amount the targets compute (targetComputed), priced per aiming. A
-- REGRESSION FENCE: Urgent Necropsy's slots all take "up to one", so the empty
-- aiming is always its cheapest and measuring with nothing bound answers alike.
readsBoundSlot :: Cost.Cost Keyword.Type.Keyword -> Bool
readsBoundSlot = Foldable.any (\component -> targetComputed component || not (Set.null (Set.unions (fmap BoundSlots.boundSlots (criteriaOf component))))) . Cost.components

-- CR 601.2c's targets as a payability gate can tell them apart: two targets with
-- one signature are interchangeable to every reader of the aiming, so
-- Parun.Engine.Target.aimingsBy may try one of them in place of each. Without
-- this the lookahead is exponential in a plural slot's legal set (Clever
-- Concealment under Hinata, Dawn-Crowned).
--
-- The readers, each answered here: a cost change's per-target questions
-- (PlayerEffect.targetQuestions), the spell's own whichTargets sentences
-- (selfReductions; no signature beside a condition naming a target slot), every claim
-- the cost's components make with nothing bound -- membership, and what the
-- object adds towards a threshold; no signature beside a claim reading values
-- (Claim.readsValues) -- and, beside a
-- targetComputed component, whether a permanent is there and its mana value
-- (fixComputed).
--
-- And what a target is to the MANA half, which CR 601.2g pays before 601.2h and
-- whose sources' own costs claim objects jointly with the components
-- (Mana.canPayCommittingGiven): a target's membership in every claim a mana
-- source makes on an axis the components also claim, and, for a target that is
-- itself such a source, its routes with itself written as "self". Blood Pet and
-- Grizzly Bears are alike to Synthetic Spiteful Rite's sacrifice but not to the
-- {B} it needs -- Parun.CostSpec's "CR 601.2g a target the components cannot
-- tell apart may still be the mana source". Two Treasures stay alike. Only the
-- components' axes, because a target leaves no other claim's pool.
--
-- Claims read with nothing bound are what a target LEAVES when its criterion
-- says "isn't a target". A criterion reading a slot any other way could tell
-- interchangeable-looking targets apart, so the answer is Nothing and the caller
-- falls back to every subset. No cost in data/cards/ reads a slot otherwise
-- (grep of IsBound under additional and activation costs, 2026-10-08).
--
-- `sentences` are the spell's own (spellSentences) on the cast road and none on
-- the activation road, where `oid` is the source and its spell's sentences
-- never apply.
aimingSignature :: [CostReduction.CostReduction] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Maybe (Recipient.Recipient -> ([Integer], [(Activations.Activations, [(Bool, Maybe (Maybe Integer), Claim.Type.Claim)], Mana.Yield, ManaCost.ManaCost)]))
aimingSignature sentences pid oid gs cost =
  let criteria = Foldable.concatMap criteriaOf (Cost.components cost)
   in if not (Foldable.all onlyExcludesTargets criteria)
        -- A condition reading a target may ask anything of it (Lullmage's
        -- Domination asks its controller's graveyard), so no signature covers it.
        || Foldable.any (conditionReadsTarget oid gs) sentences
        -- One excluded slot across the whole cost: aimingsBy fixes each class's
        -- union over the slots and each slot's draw, which settles how many targets
        -- one slot excludes, but not the overlap of two excluded slots beside a third.
        || Set.size (Set.fromList (Foldable.concatMap excludedSlots criteria)) > 1
        || Foldable.any ((> 1) . Foldable.length . excludedSlots) criteria
        then Nothing
        else
          let context = Projection.sourceContext gs (Just pid) oid
              wanted = Maybe.mapMaybe CostReduction.whichTargets sentences
              claims = claimsOf Map.empty pid oid (Cost.components cost) gs
              computed = Foldable.any targetComputed (Cost.components cost)
              -- One gather for every target asked.
              viewOf = Projection.viewsOf gs
              ofObject r f = maybe 0 f (Recipient.objectOf r)
              self r = fmap (\w -> ofObject r (\o -> toInteger (fromEnum (Filter.matches context (viewOf o) w)))) wanted
              claimed r = Foldable.concatMap (\c -> [ofObject r (toInteger . fromEnum . (\x -> Set.member x (Claim.Type.pool c))), maybe 0 (\t -> ofObject r (\o -> Map.findWithDefault 0 o (Threshold.amounts t))) (Claim.thresholdOf c)]) claims
              evidence r = if computed then [ofObject r (\o -> toInteger (fromEnum (Game.zoneOf o gs == Just Zone.Battlefield))), ofObject r (evidenceValue viewOf)] else []
              axes = Set.fromList (fmap Claim.Type.axis claims)
              effects = PlayerEffect.applying pid gs
              questions = PlayerEffect.targetQuestions effects (Just . viewOf) pid gs
              capacity = Mana.supplyCapacity (midPayment (manaActivationsGiven effects))
              borrowed = PlayerEffect.tapForManaGrants effects gs
              (pcs, off) = Projection.projectBoard gs
              watch = Mana.watchOf pcs (Projection.controlGrants gs) gs
              readings = Production.readingsOf gs (Just pid)
              -- A route announcing an X is read at X = 0 alone: what it claims is
              -- the same at every X.
              supplies =
                if Set.null axes
                  then []
                  else do
                    source <- Mana.manaSourcesGiven Set.empty capacity (Projection.controlGrants gs) pcs off effects pid gs
                    supply <- Mana.manaSuppliesGiven 0 capacity watch readings pcs pid (borrowed source) source gs
                    pure (source, supply)
              -- The yield's OWN claims, narrowed per sacrifice candidate where the
              -- supply prices one (Mana.manaSuppliesGiven's fourth element).
              relevant (_, _, _, own) = filter ((\x -> Set.member x axes) . Claim.Type.axis) (Activations.claims own)
              -- Is the target in each source's claim pool, one entry per claim for
              -- every target alike, so the lists line up by source. A pool of the
              -- source alone is left out: only that source is in it, and its routes
              -- say so, so two Treasures stay alike. A REGRESSION FENCE: no test
              -- puts a source between two self-only sources' ObjectIds.
              pooled r = do
                (source, supply) <- supplies
                c <- relevant supply
                Monad.guard (Claim.Type.pool c /= Set.singleton source)
                pure (ofObject r (\o -> toInteger (fromEnum (Set.member o (Claim.Type.pool c)))))
              -- The target's own routes, itself written out of every pool.
              selfless o c =
                ( Set.member o (Claim.Type.pool c),
                  fmap (Map.lookup o . Threshold.amounts) (Claim.thresholdOf c),
                  Claim.without o c
                )
              routes r = case Recipient.objectOf r of
                Nothing -> []
                Just o -> do
                  (source, supply@(_, mana, cost', activations)) <- supplies
                  Monad.guard (source == o)
                  Monad.guard (not (Foldable.null (relevant supply)))
                  pure (activations {Activations.claims = []}, fmap (selfless o) (relevant supply), mana, cost')
              -- A claim reading its objects' values tells targets apart by what
              -- no Integer here carries: every subset instead.
              grouping = Foldable.any Claim.readsValues (claims <> Foldable.concatMap (relevant . snd) supplies)
           in if grouping then Nothing else Just (\r -> (questions r <> self r <> claimed r <> evidence r <> pooled r, routes r))

-- aimingSignature as the key Parun.Engine.Target.aimingsBy classes targets by:
-- the target itself where no signature can be given, so the search falls back
-- to every subset. Bind the partial application outside the loop over targets,
-- or each target rebuilds the signature.
aimingKey :: [CostReduction.CostReduction] -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Cost.Cost Keyword.Type.Keyword -> Recipient.Recipient -> Either Recipient.Recipient ([Integer], [(Activations.Activations, [(Bool, Maybe (Maybe Integer), Claim.Type.Claim)], Mana.Yield, ManaCost.ManaCost)])
aimingKey sentences pid oid gs cost = maybe Left (Right .) (aimingSignature sentences pid oid gs cost)

-- What a recipient IS, for aimingsBy: a creature, a planeswalker and a permanent
-- named generically are one object, so one object answering two slots under two
-- tags counts once, as PlayerEffect.perTargetCount counts it.
aimedReferent :: Recipient.Recipient -> Recipient.Recipient
aimedReferent r = maybe r Recipient.ToObject (Recipient.objectOf r)

-- The slots a criterion excludes with a top-level Not (IsBound _), or every
-- target at once with Not IsTarget -- Nothing, which aimingsBy's per-class
-- union over the slots settles exactly.
excludedSlots :: Filter.Type.Filter Keyword.Type.Keyword -> [Maybe SlotName.SlotName]
excludedSlots criterion =
  let excluded f = case f of
        Filter.Type.Not (Filter.Type.IsBound name) -> [Just name]
        Filter.Type.Not Filter.Type.IsTarget -> [Nothing]
        _ -> []
   in case criterion of
        Filter.Type.And conjuncts -> Foldable.concatMap excluded conjuncts
        _ -> excluded criterion

-- Does this criterion read a slot only as "isn't a target" -- a top-level
-- Not (IsBound _) or Not IsTarget, alone or as a conjunct beside slotless ones? aimingSignature's
-- condition.
onlyExcludesTargets :: Filter.Type.Filter Keyword.Type.Keyword -> Bool
onlyExcludesTargets criterion =
  let excludes f = case f of
        Filter.Type.Not (Filter.Type.IsBound _) -> True
        Filter.Type.Not Filter.Type.IsTarget -> True
        _ -> False
      rest = case criterion of
        Filter.Type.And conjuncts -> filter (not . excludes) conjuncts
        _ -> Monad.guard (not (excludes criterion)) *> [criterion]
   in Foldable.all (Set.null . BoundSlots.boundSlots) rest

-- Every criterion a cost component carries, as the Filters a slot name could
-- hide in. EXHAUSTIVE with no wildcard, claimOf's posture: a new component with
-- a criterion has to answer here or the gate above stops seeing it.
criteriaOf :: CostComponent.CostComponent Keyword.Type.Keyword -> [Filter.Type.Filter Keyword.Type.Keyword]
criteriaOf component = case component of
  CostComponent.Sacrifice sacrifice -> [Sacrifice.whichPermanents sacrifice]
  CostComponent.TapForTotalPower tap -> [TapForTotalPower.whichPermanents tap]
  CostComponent.TapPermanents tap -> [TapPermanents.whichPermanents tap]
  CostComponent.ReturnPermanents ret -> [ReturnPermanents.whichPermanents ret]
  CostComponent.ExilePermanents exiled -> [ExilePermanents.whichPermanents exiled]
  CostComponent.Unattach criterion -> [criterion]
  CostComponent.DiscardCards discard -> [DiscardCards.whichCards discard]
  CostComponent.PutCardFromHandOntoBattlefield criterion -> [criterion]
  CostComponent.MoveCardsFromHand exile -> [MoveCardsFromHand.whichCards exile]
  CostComponent.RevealCardsFromHand reveal -> [CardsFromHand.whichCards reveal]
  CostComponent.Behold behold -> [Behold.whichObjects behold]
  CostComponent.BeholdAndExile criterion -> [criterion]
  CostComponent.MoveCardsFromGraveyard exile -> [MoveCardsFromGraveyard.whichCards exile]
  CostComponent.ExileCardsTotalling exile -> [ExileCardsTotalling.whichCards exile]
  CostComponent.ExileMaterials materials -> ExileMaterials.whichObjects materials : ExileMaterials.oneEach materials
  CostComponent.ExileTopFromGraveyard exile -> [ExileTopFromGraveyard.whichCards exile]
  CostComponent.PutExiledIntoGraveyard criterion -> [criterion]
  CostComponent.RemoveCounters remove -> [CountersFromPermanents.whichPermanent remove]
  -- A plain counter cost's permanent; CR 701.68a's blight names none.
  CostComponent.Blight blight -> foldMap (pure . ChosenCounters.whichPermanent) (BlightCost.plain blight)
  -- No criterion: rule 701.59a describes the cards by a TOTAL and by nothing else,
  -- so this belongs with the amount-carrying arms below.
  CostComponent.CollectEvidence {} -> []
  CostComponent.CollectEvidenceOfTargets -> []
  -- The rest carry no criterion at all: each names either the source object or
  -- a bare amount.
  CostComponent.TapThis -> []
  CostComponent.UntapThis -> []
  CostComponent.ExertThis -> []
  CostComponent.SacrificeThis -> []
  CostComponent.ReturnThis -> []
  CostComponent.PayLife _ -> []
  CostComponent.PayComputedLife _ -> []
  CostComponent.DiscardThis _ -> []
  CostComponent.RevealThis -> []
  CostComponent.PayEnergy _ -> []
  CostComponent.AddLoyaltyToThis _ -> []
  CostComponent.RemoveLoyaltyFromThis _ -> []
  CostComponent.RemoveCountersFromThis _ -> []
  CostComponent.PutCountersOnThis _ -> []
  CostComponent.PutCountersOnPayer _ -> []
  -- The Foods' narrowing, which only withoutForbiddenPayments writes.
  CostComponent.Forage foods -> [foods]
  CostComponent.RollDie _ -> []
  CostComponent.FlipCoin -> []
  CostComponent.ChooseOpponent _ -> []
  CostComponent.PlayersAct _ -> []
  CostComponent.AddMana _ -> []
  CostComponent.GainControl criterion -> [criterion]
  CostComponent.ChooseQuality _ -> []
  -- The criterion the licence leads to is MINTED by `waterbendCriterion` from
  -- rule 701.67a's own words rather than printed, `manaSubstitutesFor`'s posture:
  -- no word of a card's is in it, so CR 612.2 has nothing to swap.
  CostComponent.Waterbend _ -> []
  CostComponent.WaterbendInstead _ -> []
  -- PRINTED, unlike the two above, so CR 612.2 has a word to swap in it.
  CostComponent.TapInsteadOfMana criterion -> [criterion]
  CostComponent.VariableAtLeast _ -> []
  CostComponent.OneInstruction _ -> []
  CostComponent.PayManaCostOf _ -> []
  CostComponent.MoveThisFrom _ -> []
  CostComponent.MoveTopOfLibrary _ -> []
  CostComponent.RevealTopOfLibrary _ -> []
  CostComponent.DrawCard -> []
  CostComponent.RevealSecretChoice -> []

-- CR 734.1: put back what an action the player could not legally complete did.
--
-- `before` is where the failed ACTION began, which is the caller's to name: a
-- cast's is ahead of CR 601.2a's move, an activation's ahead of CR 602.2a's
-- reveal, a combat declaration's ahead of CR 508.1a's or 509.1a's record. No
-- caller unwinds a wider snapshot afterwards, so nothing discards what a payer
-- kept. Everything the rule reverses unconditionally -- the announcement, and
-- every payment made -- is undone by going back to it.
--
-- `windows` are the CR 605.3a mana windows the action opened, oldest first,
-- each holding the states it opened and closed on, its activations -- nested
-- ones included -- and the stretches each of them wrote. A window's `closed`
-- holds its activations with nothing paid out of them yet, and it is what its
-- payer gets by keeping every one: the sources stay tapped, the mana they made
-- stays in the pool (CR 106.4), and CR 405.6c's other effects -- Ancient
-- Tomb's 2 damage -- stay done.
--
-- The CHOICE is each payer's because rule 734.1 says "each player MAY also
-- reverse ANY" of exactly these, where the rest of the sentence is flat: one
-- question per activation. Most actions open one window; a cast with CR
-- 702.132a's assist opens the chosen player's ahead of the caster's
-- (`offerAssist`), so two players can each be asked. They answer in APNAP
-- order (CR 101.4), each against the state the cancellation and the earlier
-- answers leave, with everything not yet answered still standing -- so a later
-- answer sees what an earlier one chose (CR 101.4b).
--
-- One payer's activations are asked NEWEST FIRST, in the order they finished,
-- which is what makes the rule's "unless" clause a question about answers
-- already given: mana is only ever spent on an activation that finished later,
-- so whether reversing one leaves its mana spent on another that was kept is
-- settled once every later one is answered. Such an activation is not asked,
-- since the rule leaves nothing to ask. `spendable` is that check: replayed in
-- the order they finished, each kept activation must still be able to take
-- what it spent out of the pool the window opened on and what the kept ones
-- before it added. A unit has no identity beyond its fields
-- (Parun.Types.ManaUnit), so where two equal units could have paid, either is
-- taken to have. CostSpec's Skyshroud Elf and Mystic Gate cases are the proof.
--
-- Where each kept stretch OPENED is what tells the sides apart: everything
-- between one kept stretch's close (or `before`) and the next one's opening is
-- reversed, and everything a kept stretch wrote stays. `composeReversal` builds
-- the state for a set of answers out of
-- Parun.Engine.Reversal.withoutAnnouncement, which answers Nothing where two
-- sides wrote one leaf irreconcilably. An activation is offered only where
-- reversing it composes, with every one not yet answered kept, so the final
-- state is always one already composed: the one the last "reverse" answer was
-- checked against.
--
-- Unprinted: a set of answers that does not compose, which needs a leaf both
-- sides write irreconcilably (Parun.Engine.Reversal.withoutAnnouncement).
-- There, with everything kept the whole action goes back unasked, a combat
-- toll's mill (`unreversibleStretch`) with it; otherwise the activation stands
-- unasked. The one such shape card data could write, an exert, Parun.CardSpec
-- lints out (Parun.Engine.Reversal.objectWith).
--
-- The special actions and CR 118.12's payment announce nothing that writes:
-- their two states differ only in CR 104.4b's tallies and, at
-- Parun.Engine.Companion.take, in Bookkeeping.nextObjectId, both of which ride at
-- `closed`'s value by rule, so the composed state IS `closed` there.
--
-- CostSpec's "Reversal" group proves it at CR 118.12's payment,
-- the cr-734-1 scenarios in data/scenarios/face-down at a special
-- action's, CostSpec's "Reversal after an announcement" group at a cast, an
-- activation and a mana ability's own cost, CombatCostSpec's "Reversal at a
-- combat toll" group at CR 508.1's and CR 509.1's declarations, CostSpec's
-- "Charging Binox" group at an assisted cast's two windows, and CostSpec's
-- "Reversing some mana abilities" group at a subset, a nested activation and
-- the "unless" clause.
--
-- A nested window's kept activations come back to the enclosing window when
-- the activation they paid for failed, each re-based onto the states keeping
-- only it and the ones before it, so the enclosing reversal offers each again
-- on its own; the scenario
-- cost/cr-734-1-what-a-nested-window-kept-is-offered-again-one-activation-at-a-time
-- is the proof.
--
-- Unprinted: a re-based state that does not compose, which needs the same
-- irreconcilable leaf; they come back as one (`groupActivations`).
--
-- The CANCELLATION HAPPENS FIRST, before the question: rule 734.1 reverses the
-- action and cancels the payments flat, and only its last-but-one sentence
-- offers the mana abilities back. So the payers are asked against the state
-- that cancellation leaves -- the announcement undone and nothing of the cost
-- paid -- rather than against the half-paid state the refusal left, which is
-- what Parun.Engine.Game.ask hands the answerer. It also keeps CR 104.4b's
-- tallies: `Game.choose` restarts them, and each state an answer leaves is put
-- with the live ones rather than those it was composed with, and with the live
-- Bookkeeping.nextTimestamp, which their `halfway` is drawn from.
--
-- Every restore goes through `keepingLibraryActions` rather than a bare
-- State.put, CR 734.1's last sentence's reason: a shuffle, a reveal or a look
-- (CR 701.20e) the reversed action performed outside a mana ability stands
-- even though the rest of it goes back. The no-activation arm reads the LIVE
-- state rather than a window's `closed`, which is what the callers it took this
-- restore over from did.
--
-- The answer is the activations that STAND, empty unless a payer kept them: a
-- nested window's caller (`tapForManaWith`) hands them to the window it is
-- nested in, whose own reversal then offers them too.
reverseIllegal :: [ManaWindow.ManaWindow] -> GameState.GameState -> Game.Type.Game ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
reverseIllegal = reverseAmong (const True)

-- `reverseIllegal` over the activations `among` admits, by window and position,
-- the rest standing.
--
-- CR 724.7: a payer who may activate only for mana the play spends
-- (Decide.landManaOnly) keeps nothing the reversal can take back, so is not
-- asked. The scenario
-- cr-724-7-word-of-command-keeps-no-mana-from-a-cast-taken-back proves it.
reverseAmong :: ((Int, Int) -> Bool) -> [ManaWindow.ManaWindow] -> GameState.GameState -> Game.Type.Game ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
reverseAmong among windows before =
  let indexed = do
        (w, window) <- zip [0 :: Int ..] windows
        (i, activation) <- zip [0 :: Int ..] (ManaWindow.activated window)
        pure ((w, i), window, activation)
      segmentsOf =
        Map.fromListWith
          (flip (<>))
          ( do
              (w, window) <- zip [0 :: Int ..] windows
              segment <- ManaWindow.segments window
              pure ((w, ManaSegment.activation segment), [segment])
          )
      -- CR 734.1's last sentence (`touchedLibrary`): an activation that moved
      -- a card to or from a library -- a CR 605.1b triggered mana ability that
      -- draws (Synthetic Wellspring Growth) -- shuffled one (Synthetic
      -- Shuffling Tomb), or revealed or looked at a card in one
      -- (Under-Construction Skyscraper's scry) stands WHOLE and unasked, its
      -- tap and its mana included; so does a combat toll's mill or reveal
      -- (ManaWindow.unreversible). The scenario
      -- cost/cr-734-1-the-skyscraper-s-scry-keeps-the-whole-mana-ability is the
      -- proof. CR 734.1 offers back mana abilities alone, so Channel's special
      -- action stands too (ManaActivation.reversible); the scenario
      -- channel/channel-stands-when-the-cast-it-paid-for-is-reversed is the proof.
      touchedLibraryAt key = Foldable.any (\segment -> touchedLibrary (ManaSegment.opened segment) (ManaSegment.closed segment)) (Map.findWithDefault [] key segmentsOf)
      askers = do
        entry@(key, window, activation) <- indexed
        Monad.guard (among key)
        Monad.guard (ManaActivation.reversible activation)
        Monad.guard (not (touchedLibraryAt key || ManaWindow.unreversible window))
        pure entry
      compose reversed = composeReversal before windows (\w i -> Set.notMember (w, i) reversed)
      -- CR 734.1's "unless", per payer, replayed from the pool their first
      -- window opened on.
      spendable reversed =
        Foldable.all
          ( \window ->
              let pid = ManaWindow.payer window
                  kept = fmap (\(_, _, activation) -> activation) (filter (\(key, owner, _) -> (ManaWindow.payer owner == pid) && Set.notMember key reversed) indexed)
               in Maybe.isJust (replayActivations (Mana.Type.unwrap (Game.poolOf pid (ManaWindow.opened window))) kept)
          )
          (ListUtils.nubOrdOn ManaWindow.payer windows)
   in case (indexed, compose Set.empty) of
        ([], _) -> noActivations <$ restoreKeepingLibraryActions before
        (_, Nothing) -> noActivations <$ restoreKeepingLibraryActions before
        (_, Just _) -> do
          -- The state the answers given so far leave, everything not yet
          -- answered still standing, put so that no answer's restart of the CR
          -- 104.4b tallies is discarded (Game.rollBackTo).
          let settle = Foldable.traverse_ Game.rollBackTo . compose
          settle Set.empty
          cancelled <- State.get
          let rank (_, window, _) = List.elemIndex (ManaWindow.payer window) (Game.apnapOrder cancelled)
          reversed <-
            Foldable.foldlM
              ( \given (key, window, activation) ->
                  let trying = Set.insert key given
                   in if not (spendable trying) || Maybe.isNothing (compose trying)
                        then pure given
                        else do
                          -- CR 101.4b: the board already shows the earlier answers.
                          settle given
                          current <- State.get
                          answer <-
                            if Decide.landManaOnly (ManaWindow.payer window) current
                              then pure OptionalDecision.Exercises
                              else Game.choose (Prompt.ReverseManaAbilities (Decide.deciderFor (ManaWindow.payer window) current) (ManaWindow.payer window) (ManaActivation.sources activation))
                          pure $ case answer of
                            OptionalDecision.Exercises -> trying
                            OptionalDecision.Declines -> given
              )
              Set.empty
              (List.sortOn rank (reverse askers))
          settle reversed
          live <- State.get
          -- What stands, each re-based onto the states keeping only it and
          -- the ones that finished before it, so that the window this one is
          -- nested in can offer each back on its own; the last closes on the
          -- live state, the enclosing window's next activation opening on it.
          let standing = do
                (key, _, activation) <- indexed
                Monad.guard (Set.notMember key reversed)
                pure (key, activation)
              keepingFirst k = compose (Set.union reversed (Set.fromList (fmap fst (drop k standing))))
              rebased i activation opened closed = ([activation], [ManaSegment.MkManaSegment {ManaSegment.activation = i, ManaSegment.opened = opened, ManaSegment.closed = closed}])
          pure $ case NonEmpty.nonEmpty standing of
            Nothing -> noActivations
            Just stood -> case traverse keepingFirst [0 .. Foldable.length standing - 1] of
              Just states -> mconcat (List.zipWith4 rebased [0 ..] (fmap snd standing) states (drop 1 states <> [live]))
              Nothing ->
                rebased 0 (groupActivations (fmap snd stood)) (Maybe.fromMaybe before (keepingFirst 0)) live

-- CR 734.1's "unless" replayed over `held`: each activation, in order, takes
-- what it spent and then gives what it added; Nothing where one spent mana not
-- there to take.
replayActivations :: [ManaUnit.ManaUnit] -> [ManaActivation.ManaActivation] -> Maybe [ManaUnit.ManaUnit]
replayActivations =
  Foldable.foldlM (\held activation -> fmap (<> ManaActivation.added activation) (Foldable.foldlM takeUnit held (ManaActivation.spent activation)))

-- Activations `reverseIllegal` cannot tell apart, as the one it offers back:
-- it spent what its members took from outside the group and added what they
-- left of their own mana, so `replayActivations` reads it as it reads them in
-- order. CostSpec's "Grouped mana activations" group is the proof.
groupActivations :: NonEmpty.NonEmpty ManaActivation.ManaActivation -> ManaActivation.ManaActivation
groupActivations activations =
  let step (outside, own) activation =
        let (outside', own') = Foldable.foldl' spendOne (outside, own) (ManaActivation.spent activation)
         in (outside', own' <> ManaActivation.added activation)
      spendOne (outside, own) unit = maybe (outside <> [unit], own) (\rest -> (outside, rest)) (takeUnit own unit)
      (spentOutside, leftOver) = Foldable.foldl' step ([], []) activations
   in ManaActivation.MkManaActivation
        { ManaActivation.sources = Semigroup.sconcat (fmap ManaActivation.sources activations),
          ManaActivation.spent = spentOutside,
          ManaActivation.added = leftOver,
          ManaActivation.reversible = Foldable.all ManaActivation.reversible activations
        }

-- CR 724.7: the positions of the activations none of whose mana is in `spent`,
-- read newest first: where two equal units could have paid, the newer is taken
-- to have. One whose mana paid for another activation is among them, and
-- `reverseAmong` keeps it for as long as that one stands (CR 734.1's "unless").
idleActivations :: [ManaUnit.ManaUnit] -> [ManaActivation.ManaActivation] -> Set.Set Int
idleActivations spent activated =
  let step (i, activation) (wanted, idle) =
        let (used, left) = Foldable.foldl' takeWanted (False, wanted) (ManaActivation.added activation)
            takeWanted (found, units) unit = maybe (found, units) ((,) True) (takeUnit units unit)
         in if used then (left, idle) else (wanted, Set.insert i idle)
   in snd (Foldable.foldr step (spent, Set.empty) (zip [0 ..] activated))

-- `held` less one `unit`, or Nothing where it holds none.
takeUnit :: [ManaUnit.ManaUnit] -> ManaUnit.ManaUnit -> Maybe [ManaUnit.ManaUnit]
takeUnit held unit = case break (== unit) held of
  (above, _ : below) -> Just (above <> below)
  (_, []) -> Nothing

-- No activations, and so no stretches.
noActivations :: ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
noActivations = ([], [])

-- `later`'s activations after `earlier`'s, its stretches renumbered to match.
spliceActivations :: ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]) -> ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]) -> ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
spliceActivations (earlier, earlierSegments) (later, laterSegments) =
  let shift segment = segment {ManaSegment.activation = ManaSegment.activation segment + Foldable.length earlier}
   in (earlier <> later, earlierSegments <> fmap shift laterSegments)

-- The activation of `oid` that ran from `start` to `end` and paid, after the
-- nested activations that paid for it: it owns the stretches either side of
-- theirs, and what it ADDED to `pid`'s pool is what those stretches changed
-- there plus what its cost took out.
withParent :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]) -> [ManaUnit.ManaUnit] -> ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment])
withParent pid oid start end (children, childSegments) spentUnits =
  let parent = Foldable.length children
      own = zipWith (\opened closed -> ManaSegment.MkManaSegment {ManaSegment.activation = parent, ManaSegment.opened = opened, ManaSegment.closed = closed}) (start : fmap ManaSegment.closed childSegments) (fmap ManaSegment.opened childSegments <> [end])
      counted units = Map.fromListWith (+) (fmap (\unit -> (unit, 1 :: Int)) units)
      pooled gs = counted (Mana.Type.unwrap (Game.poolOf pid gs))
      change segment = Map.unionWith (+) (pooled (ManaSegment.closed segment)) (fmap negate (pooled (ManaSegment.opened segment)))
      added =
        Foldable.concatMap (\(unit, n) -> replicate n unit) (filter (\(_, n) -> n > 0) (Map.toList (Map.unionsWith (+) (counted spentUnits : fmap change own))))
      activation = ManaActivation.MkManaActivation {ManaActivation.sources = oid :| [], ManaActivation.spent = spentUnits, ManaActivation.added = added, ManaActivation.reversible = True}
   in (children <> [activation], Foldable.concat (zipWith (\mine theirs -> [mine, theirs]) own childSegments) <> drop (Foldable.length childSegments) own)

-- One set of CR 734.1's answers composed into the state it leaves: `windows`
-- oldest first, `keeps w i` whether the payer keeps window `w`'s activation
-- `i`.
--
-- A window's kept stretches are taken in maximal runs, each from its first
-- stretch's opening to its last one's close -- from the window's own opening
-- or to its own close where the run reaches that end, so a window kept whole
-- is the one stretch it always was. The stretches that go back are the gaps
-- between one kept run's close (or `before`) and the next one's opening, which
-- hold the announcement and everything reversed in between. Each is undone
-- with Parun.Engine.Reversal.withoutAnnouncement, NEWEST FIRST: that function
-- reads the log of its first state as a prefix of its third's, which holds
-- only while nothing earlier has been cut out. A stretch past the newest kept
-- one is dropped by going back to that one's close, keeping the library
-- actions the rest performed (`keepingLibraryActions`).
composeReversal :: GameState.GameState -> [ManaWindow.ManaWindow] -> (Int -> Int -> Bool) -> Maybe GameState.GameState
composeReversal before windows keeps = case NonEmpty.nonEmpty windows of
  Nothing -> Just before
  Just ws ->
    let final = ManaWindow.closed (NonEmpty.last ws)
        newestWindow = Foldable.length windows - 1
        -- Each run as its opening, its close, whether it is the newest
        -- window's and reaches that window's close, and the states its
        -- stretches passed through between those two.
        stretches w window =
          let segments = zip [0 :: Int ..] (ManaWindow.segments window)
              lastIndex = Foldable.length segments - 1
              kept = keeps w . ManaSegment.activation . snd
              runs = filter (kept . NonEmpty.head) (NonEmpty.groupWith kept segments)
              stretch run =
                let (first, firstSegment) = NonEmpty.head run
                    (end, endSegment) = NonEmpty.last run
                 in ( if first == 0 then ManaWindow.opened window else ManaSegment.opened firstSegment,
                      if end == lastIndex then ManaWindow.closed window else ManaSegment.closed endSegment,
                      w == newestWindow && end == lastIndex,
                      Foldable.concatMap (\(_, segment) -> [ManaSegment.opened segment, ManaSegment.closed segment]) (NonEmpty.toList run)
                    )
           in fmap stretch runs
        keptRuns = Foldable.concat (zipWith stretches [0 :: Int ..] windows)
     in case reverse keptRuns of
          [] -> Just (keepingLibraryActions final before)
          (_, newest, reachesFinal, _) : _ ->
            let tailState = if reachesFinal then newest else keepingLibraryActions final newest
                starts = before : fmap (\(_, closed, _, _) -> closed) keptRuns
             in Foldable.foldr (\(start, (opened, _, _, between)) rest -> rest >>= Reversal.withoutAnnouncement start opened between) (Just tailState) (zip starts keptRuns)

-- CR 734.1's last sentence: shuffling a library or revealing cards from one --
-- or looking at them, which CR 701.20e has follow a reveal's rules -- is never
-- reversed. A mana ability that did so stands whole (`touchedLibrary`); this is
-- for the rest of the action. Restoring `snapshot` with those things taken from
-- `since` (the state as the mana window closed, still carrying them) keeps
-- every OTHER write reversed while they stand.
--
-- A library takes `since`'s ORDER, with whatever `snapshot` held that `since`
-- lacks put back at the index it held (Parun.Engine.Reversal.restoredOrder). The
-- card that goes back is one the reversed action took, and CR 734.1 reverses a
-- move from a library to the stack: a spell cast from a library (Panglacial
-- Wurm) returns, and a shuffle performed beside it stands.
-- Parun.CastSpec's "a refused library cast puts Panglacial back" is the proof
-- that the card comes back; ReversalSpec's `restoredOrder` case that the shuffle
-- stands. A MoveTopOfLibrary cost never reaches this: CR 601.2h pays it in a second pass
-- that nothing can refuse after (`pay`), and a combat toll whose LATER tag
-- refuses keeps it by composition instead (`unreversibleStretch`).
--
-- `events` keeps only the reveals and looks (`shownCard`) `since` gained past
-- `snapshot`'s own length whose card is in a library on BOTH sides, not the
-- whole suffix: a tap or a mana addition the window performed is exactly what
-- the surrounding reversal DOES undo, and a card revealed from a hand (CR 602.2a's activation
-- reveal, logged inside Parun.Engine.Activate's announcement) is not what the
-- rule's "revealed from a library" protects. `nextEventGroup` rides at
-- `since`'s value, since a carried-over entry may already hold a group
-- `snapshot`'s own counter would otherwise repeat -- TurnRegisters.events' groups
-- are non-decreasing along the log. Each kept entry's card stays exposed
-- (Event.expose), its id having reached a seat.
--
-- The `events` carry is a REGRESSION FENCE: a mana ability that revealed or
-- looked stands whole, so only a reversed cost could bring a reveal here, and
-- `RevealTopOfLibrary` in data/cards/ (2026-10-15) is Synthetic Tithe of Omens'
-- combat toll alone, which `unreversibleStretch` keeps. Emptying it reddens
-- nothing.
keepingLibraryActions :: GameState.GameState -> GameState.GameState -> GameState.GameState
keepingLibraryActions since snapshot =
  let keep pid held = case Map.lookup pid (GameState.library since) of
        Just reordered -> Seq.fromList (Reversal.restoredOrder (Foldable.toList held) (Foldable.toList reordered))
        Nothing -> held
      inLibraryOf gs oid = Foldable.any (Foldable.elem oid) (GameState.library gs)
      revealedFromLibrary logged = Foldable.any (\oid -> inLibraryOf snapshot oid && inLibraryOf since oid) (shownCard logged)
      kept = Seq.filter revealedFromLibrary (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn snapshot))) (TurnRegisters.events (GameState.turn since)))
      restored =
        snapshot
          { GameState.library = Map.mapWithKey keep (GameState.library snapshot),
            GameState.turn =
              (GameState.turn snapshot)
                { TurnRegisters.events = TurnRegisters.events (GameState.turn snapshot) <> kept
                },
            GameState.bookkeeping = (GameState.bookkeeping snapshot) {Bookkeeping.nextEventGroup = Bookkeeping.nextEventGroup (GameState.bookkeeping since)}
          }
   in Foldable.foldl' (\g logged -> maybe g (\x -> Event.expose x g) (shownCard logged)) restored kept

-- The restore every caller that reverts a failed payment to its own snapshot
-- performs: `before` with what CR 734.1's last sentence keeps standing, read off
-- the live state. One body so a new caller cannot regress to a bare State.put.
restoreKeepingLibraryActions :: GameState.GameState -> Game.Type.Game ()
restoreKeepingLibraryActions before = do
  gs <- State.get
  State.put (keepingLibraryActions gs before)

-- CR 702.51b / 702.66b / 702.126b / 701.67a: the payer picks which of
-- `substituting`'s entries this cast or activation takes -- after CR 601.2f
-- locked the total cost in, which is where the three keyword rules say the
-- substitution applies and CR 701.67a's taps stand in the same way, and before
-- CR 601.2h's payment. WHICH offer is the
-- caller's: a cast passes `manaSubstitutions` and every other payment
-- `statedSubstitutions`.
--
-- FILTERED, NOT TRUSTED. CR 118.3 is the filter: an entry whose taps or exiles
-- the board cannot satisfy together is never offered. An unrecognised answer reads as the
-- FIRST entry, which both offers make the substitute-nothing one -- a
-- fallback must not tap a creature the payer did not offer up.
--
-- ELIDED where one entry is left, which is every cast by a spell with none of
-- the keywords, every activation of a cost stating no offer, and every board
-- with no eligible object: rule 702.51a's and rule 701.67a's "you may" then have
-- nothing to ask.
--
-- RUN INSIDE THE PAYMENT, once CR 601.2g's window has closed and before a symbol
-- is spent -- the order the reminder text describes ("each artifact you tap
-- after you're done activating mana abilities"). Parun.Engine.Cost.paySubstituting
-- is what holds it there; Parun.CostSpec's "CR 601.2g the mana window opens
-- before the payer says how much of a Siege Wurm's cost is convoked" is the
-- proof.
--
-- The answer is the residual cost and the SUBSTITUTES APART, rather than one
-- cost with their components folded in: CR 702.51c's record is of the
-- creatures tapped THIS way, and Binding.tappedPermanent names only what the
-- cost's own tap components took (`paySubstituting`).
announceSubstitutions :: ([CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, [(Keyword.Substitute, Natural.Type.Natural)])
announceSubstitutions substituting pid oid cost = do
  slots <- State.gets (announcedSlots (Just oid))
  announceSubstitutionsReading slots substituting pid oid cost

-- `announceSubstitutions` with the slot map its component criteria read handed
-- in (`payReading`).
announceSubstitutionsReading :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ([CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, [(Keyword.Substitute, Natural.Type.Natural)])
announceSubstitutionsReading slots substituting pid oid cost = case Cost.mana cost of
  -- CR 118.6: an unpayable cost states no symbol to substitute for.
  Nothing -> pure (cost, [])
  Just manaCost -> do
    gs <- State.get
    let variant (residual, extra) = (cost {Cost.mana = Just residual}, extra)
        whole (candidate, extra) = candidate {Cost.components = Cost.components candidate <> substituteComponents extra}
        offered = filter (\candidate -> componentsPayable slots pid oid (Cost.components (whole candidate)) gs) (fmap variant (substituting (Cost.components cost) slots pid oid gs manaCost))
    case offered of
      -- REACHABLE, and not by the gate's measurement: this runs after CR 601.2g's
      -- window, so a mana ability may have tapped the very permanent the cost's
      -- own component needed and left even the substitute-nothing entry
      -- unpayable. Answered with the cost unchanged rather than with an error,
      -- because the offer is not the place that reports an unpayable cost -- CR
      -- 601.2h's payment is, and CR 734.1 reverses the cast.
      [] -> pure (cost, [])
      [only] -> pure only
      first : rest -> do
        chosen <- Game.choose (Prompt.ChooseCost (Decide.deciderFor pid gs) pid oid (fmap (untagged . whole) (first : rest)) Seq.empty CostStep.Elsewhere)
        pure (Maybe.fromMaybe first (Foldable.find ((== chosen) . untagged . whole) offered))

-- CR 601.2h: where the subject's spend rule admits no mana, the entries of a
-- substitution offer that leave none to spend (Hogaak, Arisen Necropolis); every
-- other entry is unpayable whatever the payer's pool holds. K'rrik's life still
-- pays a symbol, so the residue is asked of `canPayReading`. Any other subject's
-- offer stands whole.
withoutSpending :: PaymentSubject.PaymentSubject -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])] -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]
withoutSpending subject slots pid oid cost gs
  | Mana.admitsNothing (Mana.narrowingOf subject) =
      filter (\(residual, extra) -> canPayReading slots subject pid oid cost {Cost.mana = Just residual, Cost.components = Cost.components cost <> substituteComponents extra} gs)
  | otherwise = id

-- Whether `announceSubstitutions` could pay any of `cost`'s mana some other way
-- on this board: a payer who shuts CR 601.2g's window short of the cost leaves
-- it unpaid only where it could not (Prompt.ChooseManaSource's last field).
-- Unfiltered by CR 118.3, so it errs toward a substitute.
substitutesOffered :: ([CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
substitutesOffered substituting pid oid cost gs = substitutesOfferedReading (announcedSlots (Just oid) gs) substituting pid oid cost gs

-- `substitutesOffered` with the slot map handed in
-- (`announceSubstitutionsReading`).
substitutesOfferedReading :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ([CostComponent.CostComponent Keyword.Type.Keyword] -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [(ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])]) -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
substitutesOfferedReading slots substituting pid oid cost gs = case Cost.mana cost of
  Nothing -> False
  Just manaCost -> Foldable.any (\(residual, extra) -> residual /= manaCost || not (Foldable.null extra)) (substituting (Cost.components cost) slots pid oid gs manaCost)

-- CR 601.2g then 601.2h: the mana window first, then the payment, whose order is
-- the PAYER's (payComponents below).
--
-- The cost is the one the CALLER determined, taken as a value and never re-read
-- -- CR 601.2f's lock-in (see `total`). CR 118.14's `spending` arrives the same
-- way, and for a sharper reason: CR 601.2a moved the card to the stack, so the
-- object that granted the permission is not the one being paid for.
--
-- A payment can still go Unpaid where `canPay` called the cost payable: an order,
-- or an answer to a component's own prompt, that spends the wrong object loses it.
--
-- All or nothing (CR 601.2h). An Unpaid result unwinds the whole ACTION even
-- though paying is monadic, and the caller does nothing more. WHAT goes back is
-- rule 734.1's partition and not the whole state: the announcement and the
-- payments go unasked, and the mana abilities activated in the CR 605.3a window
-- go back only if the payer says so (`reverseIllegal` above).
--
-- Rule 734.1's MOVE limb -- an action that moved cards to or from a library may
-- NOT be reversed -- reaches the window through CR 605.1b alone: CR 605.1a
-- disqualifies an ACTIVATED ability whose cost or effect moves a card to or from
-- a library (Parun.Engine.ManaAbility.costMovesLibraryCard is the cost half), but
-- a triggered mana ability may draw, and `reverseIllegal` leaves a window that
-- moved one standing. The components can, and one that did stands likewise
-- though a later one fails (`payKeeping`).
--
-- Rule 734.1's SHUFFLE and REVEAL clauses, which CR 605.1a does NOT exclude --
-- Parun.Engine.ManaAbility.movesLibraryCard answers False of Effect.Shuffle and
-- Effect.Reveal, so a mana ability may carry one -- are why `reverseIllegal`
-- above restores through `keepingLibraryActions` rather than a bare State.put:
-- CostSpec's "Reversal" group proves the library stands at CR 118.12's moment,
-- and its "Synthetic Reversal Rig" group at an activation.
--
-- `began` is WHERE the failed action began -- the caller's snapshot ahead of its
-- own announcement, CR 601.2a's move for a cast and CR 602.2a's reveal for an
-- activation. Everything between it and the window is what rule 734.1 reverses
-- unasked (Parun.Engine.Reversal).
--
-- `moment` is which of CR 601.2h and CR 118.12 this payment is (see
-- Parun.Types.PaymentMoment). Taken from the CALLER and never derived, since the
-- cost itself does not say -- `payComponent` below is what reads it, and the
-- parameter is what makes a new caller state its moment rather than inherit a
-- default.
--
-- `subject` is WHAT this payment is for (Parun.Types.PaymentSubject): CR 601.2h's
-- spell at Parun.Engine.Cast, CR 602.2b's ability source at Parun.Engine.Activate,
-- the permanent being unlocked at Parun.Engine.Room or turned face up at
-- Parun.Engine.FaceDown, and none of those at a combat toll and CR 118.12's
-- resolution-time payment. It is not `oid` under another name -- `oid` is
-- whatever object the cost belongs to -- and CR 106.6's restrictions name one of
-- the subjects, so the two questions are different ones. Mana.spendableFor is
-- what reads it.
--
-- `announced` is the object the announcement put on the stack -- CR 601.2a's
-- spell, or CR 602.2a's ability object rather than the source `subject` carries
-- -- and nothing for every other payment. A third question again, read three
-- times: it is where CR 400.7d's record of the mana spent goes (`recordSpent` in
-- payManaExcept), its Object.bindings are the targets CR 601.2c chose, which CR
-- 601.2h's payment comes after -- so a component's criterion can name them
-- (announcedSlots below) -- and it is what CR 701.20a keeps a cost's revealed
-- card revealed for (`revealPaying`). Both callers stamp the bindings before
-- calling this: Parun.Engine.Cast.castProposed and
-- Parun.Engine.Activate.activateAbility.
--
-- `perform` is CR 405.6c's executor, carried down to the mana window for a mana
-- ability that has an effect beyond its mana (Parun.Types.ManaAbilityPerformer).
--
-- CR 701.67a's taps are offered (`statedSubstitutions`), `canPay`'s offer, so
-- the gate and the payment agree about a waterbend cost.
pay :: ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> Maybe ObjectId.ObjectId -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game Payment.Payment
pay perform began moment subject announced spending pid oid cost = fmap (\(payment, _, _) -> payment) (paySubstituting (const False) perform began [] moment subject announced spending pid oid (announceSubstitutions statedSubstitutions pid oid) (substitutesOffered statedSubstitutions pid oid cost) Set.empty [] cost)

-- CR 116's special actions pay their costs here, every one of them, in the
-- rules' order: gate at the least X (`actionPayableAt`), name CR 107.3d's X
-- "immediately before they pay that cost", gate again at the named X, announce
-- CR 118.13c's symbols, pay. Answers the X named (0 for a cost with none) when
-- the cost was paid, and Nothing when the action does not happen, which it
-- notes (Bookkeeping.undone).
--
-- `leastX` is CR 101.1's least legal X: 0, or a card's own ("Suspend X ... X
-- can't be 0"). The X prompt's bound is advisory (Prompt.ChooseX) and states no
-- ceiling, since no special action's cost prints one. REJECT-NOT-REPAIR,
-- Cast.castProposed's posture: an X below the floor or one the board cannot pay
-- takes the whole action away rather than being clamped. The gate at the named
-- X is a fence and no test observes it: an X the board cannot pay also fails
-- inside Cost.pay, whose reversal leaves the same state.
--
-- A payment that took what the action acts on (`actedOn`) is refused, the action
-- no longer being one the payer can complete (CR 734.1;
-- docs/decisions/a-special-action-that-spends-its-own-card-is-reversed.md).
--
-- `before` is where the action began, and CR 734.1's reversal returns there
-- inside Cost.pay, offering the payer back the mana abilities the CR 605.3a
-- window activated: the special action IS the whole of what failed, so nothing
-- is left for the caller to restore. The cr-734-1 scenarios in data/scenarios/face-down prove it. The payment's bound slots are dropped: a special
-- action puts nothing on the stack (CR 116.1), so no resolving object can read
-- one.
--
-- CR 601.2f's totalling is `pure`: that rule totals the cost of a spell being
-- cast or an ability being activated, and a special action is neither, so the
-- announced cost IS the cost paid and the announcement offers exactly what the
-- gate measured (see #90). A cost an effect changes (CR 118.7) arrives changed
-- from the caller, as Room.unlock's and Plot.plot's do. The announcement's
-- Phyrexian count is discarded: rule 702.150a asks about the player who CAST
-- the object.
payAction :: ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> PaymentSubject.PaymentSubject -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Maybe Natural.Type.Natural)
payAction perform before unannounced leastX pid oid printed =
  let subject = announcingFor printed unannounced
      payableOf cost x = actionPayableAt subject x pid oid cost before
      payableAt = payableOf printed
      reversed = Nothing <$ Game.noteUndoing pid Undoing.UnpaidCost
      withdrawn = restoreKeepingLibraryActions before >> reversed
      -- Whether paying moved what the action acts on.
      displaced entry gs = Foldable.any (\acted -> Game.zoneOf acted gs /= Game.zoneOf acted entry) (actedOn subject)
   in if not (payableAt leastX)
        then withdrawn
        else do
          answered <-
            if hasVariable printed
              then Game.choose (Prompt.ChooseX (Decide.deciderFor pid before) pid oid Binding.variableX leastX (greatestPayableX 0 Nothing payableOf printed))
              else pure (XDecision.Announces 0)
          case answered of
            XDecision.Announces named
              | not (hasVariable printed && named < leastX) && payableAt named -> do
                  (announced, _, _) <- announce subject ManaSpending.AsProduced pid oid pure (substituteX named printed)
                  entry <- State.get
                  (payment, _, _) <- paySubstituting (displaced entry) perform before [] PaymentMoment.OutsideResolution subject Nothing ManaSpending.AsProduced pid oid (announceSubstitutions statedSubstitutions pid oid) (substitutesOffered statedSubstitutions pid oid announced) Set.empty [] announced
                  case payment of
                    Payment.Unpaid -> reversed
                    Payment.Paid _ -> pure (Just named)
            -- A withdrawal takes the action away as a refused X does.
            _ -> withdrawn

-- CR 107.3d: is a special action's cost payable with its X named as this
-- number? Cost.canPay and not CR 601.2f's totalling, `payAction`'s reason. The
-- substitution is the identity on a cost with no X, and the subject keeps the
-- cost as announced (`announcingFor`).
actionPayableAt :: PaymentSubject.PaymentSubject -> Natural.Type.Natural -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> GameState.GameState -> Bool
actionPayableAt subject x pid oid cost = canPay (announcingFor cost subject) pid oid (substituteX x cost)

-- `pay` with no announcement and the component criteria reading `slots`
-- instead, `canPayReading`'s payment. No announcement, so CR 400.7d's record of
-- the mana spent goes on no object, as for every CR 118.12 payment: a paid one
-- binds it under Binding.paidMana instead, which is what PayGate.marks reports
-- (Balduvian Fallen's "spent this way").
--
-- CR 701.67a's taps are offered against the same `slots`: The Unagi of Kyoshi
-- Island's ward and Waterbending Lesson's unless cost are waterbend costs paid
-- here (Parun.CostSpec's groups of those names).
payReading :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game Payment.Payment
payReading slots perform began moment subject spending pid oid cost = ($ []) =<< payReadingThen slots perform began moment subject spending pid oid cost

-- `payReading` split at its mana window (`paySubstitutingReadingThen`), the
-- rest handed what other players did in between.
payReadingThen :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game ([ManaWindow.ManaWindow] -> Game.Type.Game Payment.Payment)
payReadingThen slots perform began moment subject spending pid oid cost = fmap (fmap (fmap (\(payment, _, spent) -> case payment of Payment.Paid bound -> Payment.Paid (Binding.setPaidMana (Mana.Type.MkMana (foldMap ManaPayment.units spent)) bound); Payment.Unpaid -> Payment.Unpaid))) (paySubstitutingReadingThen (const False) slots perform began [] moment subject Nothing spending pid oid (announceSubstitutionsReading slots statedSubstitutions pid oid) (substitutesOfferedReading slots statedSubstitutions pid oid cost) Set.empty [] cost)

-- `pay` with CR 702.51a's, CR 702.66a's and CR 702.126a's substitution offered
-- INSIDE the mana window rather than ahead of it, and the components it adds
-- kept APART from the cost's own.
--
-- WHERE THE OFFER SITS is CR 601.2g and the reminder text: the window comes
-- after the total cost is determined and before the cost is paid, and convoke's
-- and improvise's reminders put the taps after it ("each artifact you tap after
-- you're done activating mana abilities pays for {1}"). So `announce` is run by
-- `payManaWindow` once the window has CLOSED -- a payer holding Birds of
-- Paradise sees what colour it made before saying how many creatures convoke the
-- spell, and a creature tapped for mana in the window is no longer an untapped
-- creature the offer can spend.
--
-- KEPT APART is the other half, and CR 702.51c's: the record is of the creatures
-- tapped THIS way, where Binding.tappedPermanent names only what the cost's own
-- tap components took. The second answer is the slots the CONVOKING
-- substitutes bound alone (`convokes`), and Parun.Engine.Cast reads it.
--
-- `earlier` are the mana windows the announcement already ran for OTHER
-- players, oldest first -- CR 702.132a's assisting player's, and nothing
-- otherwise. A refused payment reverses them with its own, so each of those
-- players is asked too (`reverseIllegal`).
--
-- The substitutes are paid inside CR 601.2h's first pass over the cost's own
-- parts, each group by a payComponents of its own.
--
-- `refuses` asks of the state a completed payment leaves whether CR 733.3
-- forbids the game choice it completes (Parun.Engine.Activate), or whether the
-- special action it pays for can no longer be completed (`payAction`); a refused
-- one is reversed as an unpaid one is.
--
-- `picked` is what else the caller chose for this payment (`pickedBy`).
--
-- `lent` marks, by position, the components of `cost` another effect's cost
-- lent it (`lentAt`), which the payment's slots leave out (`payKeeping`).
--
-- `follows` asks of the board whether `substituting` could still pay some of
-- the cost once the window shuts (`substitutesOffered`): where it could not, a
-- payer shutting it short leaves `announced` unpaid (Prompt.ChooseManaSource).
paySubstituting :: (GameState.GameState -> Bool) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> [ManaWindow.ManaWindow] -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> Maybe ObjectId.ObjectId -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, [(Keyword.Substitute, Natural.Type.Natural)])) -> (GameState.GameState -> Bool) -> Set.Set ObjectId.ObjectId -> [Bool] -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Payment.Payment, Map.Map SlotName.SlotName Binding.Type.Binding, Maybe ManaPayment.ManaPayment)
paySubstituting refuses perform began earlier moment subject announced spending pid oid substituting follows picked lent cost = do
  slots <- State.gets (announcedSlots announced)
  paySubstitutingReading refuses slots perform began earlier moment subject announced spending pid oid substituting follows picked lent cost

-- `paySubstituting` with the slot map its component criteria read handed in
-- rather than read off `announced` (`payReading`).
paySubstitutingReading :: (GameState.GameState -> Bool) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> [ManaWindow.ManaWindow] -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> Maybe ObjectId.ObjectId -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, [(Keyword.Substitute, Natural.Type.Natural)])) -> (GameState.GameState -> Bool) -> Set.Set ObjectId.ObjectId -> [Bool] -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Payment.Payment, Map.Map SlotName.SlotName Binding.Type.Binding, Maybe ManaPayment.ManaPayment)
paySubstitutingReading refuses slots perform began earlier moment subject announced spending pid oid substituting follows picked lent cost = ($ []) =<< paySubstitutingReadingThen refuses slots perform began earlier moment subject announced spending pid oid substituting follows picked lent cost

-- CR 118.5: no symbol, or only {0}s, asks for no mana, so no window opens
-- (docs/decisions/whether-a-total-cost-of-0-opens-a-mana-window.md). The
-- {0}s are a gate's (`Clash of Wills` at X of 0) and a toll's (Collective Restraint
-- with no basic land type); a cast's or an activation's total drops the symbol.
requiresNoMana :: ManaCost.ManaCost -> Bool
requiresNoMana = Foldable.all (== ManaSymbol.Generic 0) . ManaCost.unwrap

-- `paySubstitutingReading` with its mana window's activations run and the rest
-- of the payment handed back unrun (`payManaWindowThen`): what
-- Parun.Engine.Resolve.Effect.payGatePaid needs to run every payer's window
-- ahead of the one event their payments are (CR 101.4). That rest takes what
-- other players did meanwhile, as stretches (`unreversibleStretch`) a reversal
-- of this payment leaves standing: CR 734.1 reverses the payer's own action.
paySubstitutingReadingThen :: (GameState.GameState -> Bool) -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> [ManaWindow.ManaWindow] -> PaymentMoment.PaymentMoment -> PaymentSubject.PaymentSubject -> Maybe ObjectId.ObjectId -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ObjectId.ObjectId -> (Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword, [(Keyword.Substitute, Natural.Type.Natural)])) -> (GameState.GameState -> Bool) -> Set.Set ObjectId.ObjectId -> [Bool] -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game ([ManaWindow.ManaWindow] -> Game.Type.Game (Payment.Payment, Map.Map SlotName.SlotName Binding.Type.Binding, Maybe ManaPayment.ManaPayment))
paySubstitutingReadingThen refuses slots perform began earlier moment subject announced spending pid oid substituting follows picked lent cost =
  case Cost.mana cost of
    -- CR 118.6: attempting to pay an unpayable cost is an illegal action, and
    -- CR 734.1 reverses it with no window to ask about.
    Nothing -> pure $ \beside -> do
      Monad.void (reverseIllegal (earlier <> beside) began)
      pure (Payment.Unpaid, Map.empty, Nothing)
    -- CR 601.2g: the window PROMPTS for which sources to activate, so it is
    -- monadic, and it hands back how to reverse itself rather than reversing
    -- itself -- one question has to cover the components below too.
    Just manaCost -> do
      let announceMana mc = do
            (chosen, extra) <- substituting cost {Cost.mana = Just mc}
            pure (Maybe.fromMaybe mc (Cost.mana chosen), extra)
          -- Paid with no `paidFor`, so linkPaidExiles never reads a
          -- substitute's exile by its shape, and linked by the keyword that
          -- stated it instead (linkSubstitutedExiles). What arrived is what
          -- exile gained: a tap or an exile from a graveyard is the only move
          -- a substitute makes.
          paySubstitutes substitutes = do
            before <- State.gets GameState.exile
            paid <- payComponents perform moment Nothing slots pid oid (substituteComponents substitutes)
            arrived <- State.gets (Set.toAscList . (\x -> Set.difference x before) . GameState.exile)
            linkSubstitutedExiles pid announced oid (fmap fst substitutes) arrived
            pure paid
      -- CR 601.2g / 605.3a: no window where the total cost holds no mana payment
      -- (docs/decisions/whether-a-total-cost-of-0-opens-a-mana-window.md).
      entry <- State.get
      settle <-
        if requiresNoMana manaCost
          then pure (fmap (\(residual, extra) -> (True, extra, 0, ManaWindow.MkManaWindow {ManaWindow.payer = pid, ManaWindow.activated = [], ManaWindow.segments = [], ManaWindow.payment = Just ManaPayment.MkManaPayment {ManaPayment.units = [], ManaPayment.cost = residual, ManaPayment.spending = spending, ManaPayment.clauses = []}, ManaWindow.opened = entry, ManaWindow.closed = entry, ManaWindow.unreversible = False})) (announceMana manaCost))
          else payManaWindowThen perform Set.empty (pickedBy (Set.insert oid picked) slots (Cost.components cost)) announced subject spending pid (Just (oid, \gs -> lifeOwedBy pid oid gs (Cost.components cost))) announceMana (\gs -> announced <* Monad.guard (not (follows gs))) manaCost
      pure $ \beside -> do
        (paidMana, substitutes, symbolLife, own) <- settle
        -- CR 101.2 / 601.2h: what an effect forbids paying toward this
        -- subject (Karn's Sylex, Yasharn, Implacable Earth) is taken out on
        -- the board the window left. The gates refuse it ahead of the cast;
        -- this is what refuses a cost CR 601.2f added after them (Terror of
        -- the Peaks's), and what keeps a forbidden permanent out of the
        -- sacrifice prompt. data/scenarios/cant-pay-life and
        -- data/scenarios/yasharn-implacable-earth prove it.
        allowed <- State.gets (\gs -> withoutForbiddenPayments slots subject pid oid gs cost)
        -- CR 601.2h pays the parts in any order, so a substitute is paid while
        -- what it spends is there: a tap after the parts that only tap (Heirloom
        -- Epic's own {T}) and ahead of the first other one, which may take
        -- the creature tapped (Inspiring Statuary's ruling of 2017-02-09);
        -- an exile after them all, which may put the card there, and ahead of
        -- the second pass. The cr-601-2h-* scenarios in data/scenarios/cost
        -- named for Fling, Wretched Gryff, Heirloom Epic and Sonic Burst prove
        -- it.
        --
        -- The convoking taps are paid as a group of their own so that their
        -- bindings stay apart (CR 702.51c), after the other taps. The
        -- payer still picks every permanent in each group, so the order between
        -- the groups decides nothing.
        --
        -- The payment's slots are the cost's OWN components' alone: a
        -- substitute pays the mana cost (CR 702.51a), so "the creature tapped
        -- to pay this spell's additional cost" never names a convoker.
        -- data/scenarios/swallow-whole-convoked-grows-only-the-creature-tapped-for-its-additional-cost
        -- proves it.
        let (convoking, others) = List.partition (convokes . fst) substitutes
            (exiling, tapping) = List.partition (exiles . fst) others
            own_ = toward . payKeeping perform moment announced slots pid
            toward = payingToward pid subject
            after outcome next = case outcome of
              Payment.Unpaid -> pure Payment.Unpaid
              Payment.Paid _ -> next
            keeping outcome next = case outcome of
              Payment.Unpaid -> pure (Payment.Unpaid, [])
              Payment.Paid _ -> next
        (first, second) <- case allowed of
          Just payable | paidMana -> State.gets (passesOf slots pid (lifeForSymbolsPart pid oid subject symbolLife <> partsOf oid lent (Cost.components payable)))
          _ -> pure ([], [])
        ordered <- orderedFor moment slots pid first
        let (ahead, behind) = span (Foldable.all leavesTaps . instruction) ordered
        (paidAhead, keptAhead) <- if paidMana && Maybe.isJust allowed then own_ ahead else pure (Payment.Unpaid, [])
        tapped <- after paidAhead (paySubstitutes tapping)
        convoked <- after tapped (paySubstitutes convoking)
        (paidBehind, keptBehind) <- keeping convoked (own_ behind)
        exiled <- after paidBehind (paySubstitutes exiling)
        (paidSecond, keptSecond) <- keeping exiled (own_ =<< orderedFor moment slots pid second)
        let (outcome, substituted) = case (paidAhead, convoked, paidBehind) of
              (Payment.Paid boundAhead, Payment.Paid byConvoking, Payment.Paid boundBehind)
                | Payment.Paid _ <- paidSecond -> (mergeBound boundAhead (mergeBound boundBehind paidSecond), byConvoking)
              _ -> (Payment.Unpaid, Map.empty)
            -- CR 734.1: what a reversal of this payment goes through, the parts
            -- it may not take back (`payKeeping`) after the windows.
            unwinding = earlier <> [own] <> beside <> keptAhead <> keptBehind <> keptSecond
        -- CR 733.3 via 734.1: a payment completing a game choice the caller
        -- may not make again (Parun.Engine.Fragmented.forbidden) is reversed
        -- like an unpaid one, each window its payer's to keep, and noted as
        -- refused, which the caller's note of an unpaid cost leaves standing.
        refused <- State.gets refuses
        case outcome of
          Payment.Paid _
            | refused -> do
                Monad.void (reverseIllegal unwinding began)
                Game.noteUndoing pid Undoing.RepeatedLoop
                pure (Payment.Unpaid, Map.empty, Nothing)
          -- The components' bound slots ride out unchanged: the mana window
          -- above binds none, and a caller that has a binding environment to
          -- write them into is the only thing between here and CR 608.2h. The
          -- window's payment rides beside them, for payReadingThen and
          -- recordXShares.
          Payment.Paid _ -> pure (outcome, substituted, ManaWindow.payment own)
          -- CR 734.1: the action is reversed back to `began`, and each window is
          -- its payer's to keep.
          Payment.Unpaid -> do
            Monad.void (reverseIllegal unwinding began)
            pure (Payment.Unpaid, Map.empty, Nothing)

-- CR 508.1h-508.1j and CR 509.1d-509.1f: pay a COMBAT TOLL -- the costs to attack
-- or to block that one declaration incurred, each tagged with the permanent that
-- printed it (Parun.Engine.AttackCost.totalCost).
--
-- The mana halves are ADDED and the non-mana halves are not, which is what "the
-- total cost" means once CR 508.1h's list is read past its first item: two
-- Ghostly Prisons owe {4} in one payment, and two Exalted Dragons owe two
-- sacrifices that each keep the permanent that demanded them. So CR 508.1i and CR
-- 509.1e open ONE mana window, here, and the components follow it.
--
-- Skipped at {0}, so a toll of components alone never opens a window: both rules
-- say "if any of the costs require mana".
--
-- ALL OR NOTHING (CR 508.1j, CR 509.1f: "partial payments are not allowed"). A
-- payer who sacrifices the first land and then cannot find a second ends up
-- having sacrificed nothing. CR 508.1's and CR 509.1's preambles send the
-- illegal declaration to rule 734, so a Nothing here has reversed the whole
-- declaration back to `began`, the caller's snapshot ahead of CR 508.1a's or
-- 509.1a's record, and the mana abilities the window activated go back only if
-- the payer says so (`reverseIllegal` above) -- `pay`'s posture for CR 601.2h.
-- A part that moved a card into or out of a library, or revealed one there,
-- stands (`payTagged`).
-- The declaration's own writes include CR 508.1f's tap and CR 508.1g's exert on
-- a creature the window may tap for mana too, which is why
-- Parun.Engine.Reversal descends inside an Object.
--
-- `earlier` is what the players ahead of this one in the same declaration left
-- standing -- their mana windows and their unreversible stretches, oldest first
-- -- and a Just hands it back with this payer's appended, so that a later
-- payer's refusal reverses the WHOLE declaration with each of them asked
-- (Parun.Engine.Combat.payTolls). The scenario
-- team/cr-734-1-a-card-one-teammate-milled-to-attack-stays-milled-when-the-other-s-toll-fails
-- is the proof.
--
-- The bound slots ride out unread. A component of a combat toll binds what
-- payComponent binds it (Sacrifice, TapPermanents, TapForTotalPower
-- and MoveThisFrom's exile each reserve a name), and there is no resolving ability
-- holding a binding environment to write them into -- CR 508.1j and CR 509.1f name a payment and no effect, where CR
-- 601.2f's components are paid for a spell that goes on to resolve.
--
-- The ORDER is the payer's across every charge's parts at once, which is what
-- "in any order" says about a toll two permanents taxed (`payTagged`).
-- The scenario
-- combat-cost/cr-508-1j-the-payer-orders-the-two-taxing-permanents-hollow-warrior-before-exalt
-- is the proof.
--
-- The mana window (CR 508.1i, 509.1e) precedes payment, and the pooled MANA is
-- paid first by parun's choice, since CR 508.1j and 509.1f take any order, and
-- `pay` above takes the same posture for CR 601.2g.
--
-- `held` is the permanents CR 508.1g's optional costs already tapped or exerted
-- at the choice, ahead of the window rather than among CR 508.1j's payments. A
-- window that takes one off the battlefield leaves that cost unpayable (CR
-- 118.3), so the toll is refused. The combat-cost scenarios
-- cr-508-1i-the-enlisted-creature-sacrificed-for-the-toll-reverses-the-attack
-- and its exerted sibling, each feeding Ashnod's Altar, are the proof.
payToll :: ManaAbilityPerformer.ManaAbilityPerformer -> GameState.GameState -> Set.Set ObjectId.ObjectId -> [ManaWindow.ManaWindow] -> PlayerId.PlayerId -> [(ObjectId.ObjectId, Cost.Cost Keyword.Type.Keyword)] -> Game.Type.Game (Maybe [ManaWindow.ManaWindow])
payToll perform began held earlier pid charges =
  let refused windows = Nothing <$ reverseIllegal windows began
   in -- CR 118.6: a toll one of whose parts is unpayable is unpayable whole.
      --
      -- `earlier` rides along here as it does below, a FENCE rather than proven
      -- behaviour: nothing in the suite reaches this arm behind another payer.
      case traverse (Cost.mana . snd) charges of
        Nothing -> refused earlier
        Just _ -> do
          announced <- announceToll pid charges
          let pooled = ManaCost.MkManaCost (Foldable.concatMap (foldMap ManaCost.unwrap . Cost.mana . snd) announced)
          (paidMana, windows) <-
            if requiresNoMana pooled
              then pure (True, [])
              -- No subject (ForNeither), so mana a CR 106.6 permission restricts
              -- cannot pay a combat toll and mana a prohibition restricts can
              -- (Parun.Engine.Mana.admitsUnder). Exact: every printed restriction
              -- names a cast, an activation, a special action, a keyword
              -- ability's cost (cumulative upkeep) or a cost containing {C}, and
              -- CR 508.1j's toll is none of those.
              else do
                -- K'rrik's question names the first charge's permanent, CR 508.1h's
                -- total being on none.
                let owed gs = Foldable.sum (fmap (\(tag, charge) -> lifeOwedBy pid tag gs (Cost.components charge)) announced)
                (paid, _, window) <- payManaWindow perform Set.empty Nothing (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced pid (fmap (\(tag, _) -> (tag, owed)) (Maybe.listToMaybe announced)) (\mc -> pure (mc, [])) pooled
                pure (paid, [window])
          standing <- State.gets (Set.isSubsetOf held . GameState.battlefield)
          if not (paidMana && standing)
            then refused (earlier <> windows)
            else do
              (outcome, stretches) <- payTagged perform pid (fmap (fmap Cost.components) announced)
              case outcome of
                Payment.Paid _ -> pure (Just (earlier <> windows <> stretches))
                Payment.Unpaid -> refused (earlier <> windows <> stretches)

-- Which way each of the toll's symbols payable in more than one way will be
-- paid, chosen by the PAYER immediately before CR 508.1j's and CR 509.1f's
-- payment -- so after CR 508.1h's and CR 509.1d's lock-in, and before CR 508.1i's
-- and CR 509.1e's mana window, which `payToll` above opens.
--
-- NOT one of rule 118.13's moments, and that rule states no fourth: 118.13a names
-- a spell's or an activated ability's cost, 118.13b a cost paid during a
-- resolution and 118.13c a special action's, and a cost to attack or block is
-- none of the three. What puts the choice with the payer is that it IS a choice
-- -- docs/design.md's second invariant -- and the placement is the one both
-- rules that do state a moment for a cost already settled use, "immediately
-- before they pay that cost". Norn's Annex is the only printing that reaches
-- this: Scryfall `o:/unless .* pays? \{/`, 2026-09-01, 294 printings and its
-- {W/P} the only one payable in more than one way.
--
-- ONE ANNOUNCEMENT PER CHARGE, tagged with the permanent that printed it, so the
-- prompt names an object even though CR 508.1h's total is on none
-- (Parun.Engine.AttackCost.costsOn). Payability is still measured across the WHOLE
-- toll: `total_` hands Mana.announce the charges already announced beside the
-- ones still to come, and `committed` carries the life earlier charges took, so a
-- route offered here is one the rest of the toll survives. Norn's Annex taxing
-- two attackers is the board that needs it -- at 3 life and no white source
-- neither {W/P} may take the life route, where a per-charge measure would offer
-- both and strand the payment.
--
-- The life a charge's announcement commits becomes a CostComponent.PayLife on
-- THAT charge, which payTagged pays against that same permanent -- `announce`
-- above, one charge at a time. Its Natural is discarded for Activate's reason:
-- rule 702.150a asks about the player who CAST an object.
announceToll :: PlayerId.PlayerId -> [(ObjectId.ObjectId, Cost.Cost Keyword.Type.Keyword)] -> Game.Type.Game [(ObjectId.ObjectId, Cost.Cost Keyword.Type.Keyword)]
announceToll pid charges = do
  start <- State.get
  let symbolsOf = foldMap ManaCost.unwrap . Cost.mana . snd
      -- CR 118.3 makes the whole toll one demand on one life total, so every
      -- charge's own CR 119.4 payments ride on every route offered for any of them.
      outside = Foldable.sum (fmap (\(charged, charge) -> lifeOwedBy pid charged start (Cost.components charge)) charges)
      outsideEnergy = Foldable.sum (fmap (energyOwedBy . Cost.components . snd) charges)
      outsideCounters = Foldable.concatMap (\(charged, charge) -> counterClaimsOf Map.empty pid charged (Cost.components charge) start) charges
      go done committed remaining = case remaining of
        [] -> pure (reverse done)
        (tag, cost) : rest -> case Cost.mana cost of
          -- CR 118.6: nothing to announce, and unreachable besides -- payToll
          -- refuses a toll holding an unpayable charge before calling this.
          Nothing -> go ((tag, cost) : done) committed rest
          Just manaCost -> do
            gs <- State.get
            -- Order within the probe carries nothing -- payability is a question
            -- about a multiset of symbols -- so `done` rides in reversed.
            --
            -- `others` and `committed` below are REDUNDANT with each other on
            -- every board `data/cards/` can build, the pool's only hybrid toll
            -- being Norn's Annex's {W/P}: dropping either alone leaves
            -- CombatEffectSpec's "CR 508.1h two taxed attackers at 3 life"
            -- green, and dropping both puts alice at -1. Both are kept because
            -- they answer different halves of CR 118.3 -- what the rest of the
            -- toll still needs, and what earlier answers have already spent.
            let others = Foldable.concatMap symbolsOf done <> Foldable.concatMap symbolsOf rest
                total_ mana = [ManaCost.MkManaCost (ManaCost.unwrap mana <> others)]
                claimed = Foldable.concatMap (\(t, c) -> paymentClaimsOf Map.empty pid t (Cost.components c) gs) charges
            (settled, _, life, _) <-
              Mana.announce
                (PaymentSubject.ForNeither Nothing ManaNarrowing.none)
                (midPayment (manaActivationsGiven (PlayerEffect.applying pid gs)))
                ManaSpending.AsProduced
                pid
                tag
                total_
                (outside + committed)
                outsideEnergy
                outsideCounters
                claimed
                (\under extra -> payableLater (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced pid (fmap (fmap Cost.components) charges) manaCost total_ (midPaymentSources pid gs) gs under (committed + extra))
                manaCost
            let paid =
                  cost
                    { Cost.mana = Just settled,
                      Cost.components = Cost.components cost <> (if life > 0 then [CostComponent.PayLife (CostAmount.Fixed life)] else [])
                    }
            go ((tag, paid) : done) (committed + life) rest
  go [] 0 charges

-- payToll's components, each against the permanent that printed it, stopping at
-- the first refusal.
--
-- ONE PASS over every charge's parts together, in the payer's order
-- (`orderPass`): CR 508.1j and CR 509.1f say only "in any order", with none of CR
-- 601.2h's two passes, so a mill may come before the other parts. The scenario
-- combat-cost/cr-508-1j-milling-first-feeds-the-exile-a-tithe-of-ashes-attacks
-- is the proof of that, and
-- combat-cost/cr-508-1j-an-annex-s-life-is-paid-before-transcendence-is-returned
-- that two charges' parts are ordered together.
--
-- The stretches CR 734.1 forbids reversing come back with it (`payKeeping`).
payTagged :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> [(ObjectId.ObjectId, [CostComponent.CostComponent Keyword.Type.Keyword])] -> Game.Type.Game (Payment.Payment, [ManaWindow.ManaWindow])
payTagged perform pid charges =
  -- No slots: a declaration announces no targets (CR 508.1, CR 509.1 list no
  -- such step), so there is nothing for a toll's criterion to be bound to. CR
  -- 508.1j / 509.1f: a toll is paid during the declaration, which is a turn-based
  -- action and not a resolution (PaymentMoment's own reason).
  payKeeping perform PaymentMoment.OutsideResolution Nothing Map.empty pid =<< orderPass Map.empty pid (Foldable.concatMap (\(oid, components) -> partsOf oid [] components) charges)

-- A stretch of a payment that did what CR 734.1's last sentence names
-- (`touchedLibrary`), which that rule forbids reversing, or what other players
-- did in the middle of it (`paySubstitutingReadingThen`), shaped as a window
-- holding one activation so that `composeReversal` keeps it in order beside the real ones.
-- It is NOT a CR 605.3a window: `oid` is the permanent whose charge it paid, and
-- ManaWindow.unreversible keeps `reverseIllegal` from offering it back.
unreversibleStretch :: PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState -> ManaWindow.ManaWindow
unreversibleStretch pid oid opened closed =
  ManaWindow.MkManaWindow
    { ManaWindow.payer = pid,
      ManaWindow.activated = [ManaActivation.MkManaActivation {ManaActivation.sources = oid :| [], ManaActivation.spent = [], ManaActivation.added = [], ManaActivation.reversible = True}],
      ManaWindow.segments = [ManaSegment.MkManaSegment {ManaSegment.activation = 0, ManaSegment.opened = opened, ManaSegment.closed = closed}],
      ManaWindow.payment = Nothing,
      ManaWindow.opened = opened,
      ManaWindow.closed = closed,
      ManaWindow.unreversible = True
    }

-- CR 734.1's last sentence, whole: between the two states, did a card go into
-- or out of a library, a library get shuffled, or a card in one get revealed or
-- looked at? An action that did any of it may not be reversed.
touchedLibrary :: GameState.GameState -> GameState.GameState -> Bool
touchedLibrary opened closed = libraryMembershipChanged opened closed || shuffledLibrary opened closed || revealsLibraryCard opened closed

-- CR 734.1: did a card go into or out of a library between the two states? Its
-- "moved cards to a library [or] from a library to any zone other than the
-- stack", read off membership: nothing that reaches here moves a card from a
-- library to the stack.
libraryMembershipChanged :: GameState.GameState -> GameState.GameState -> Bool
libraryMembershipChanged opened closed =
  let held gs = Set.fromList (foldMap Foldable.toList (GameState.library gs))
   in held opened /= held closed

-- CR 734.1: did the log gain a reveal or a look (`shownCard`) of a card that is
-- in a library, its "caused cards from a library to be revealed"?
-- `keepingLibraryActions`' test, read over one stretch.
revealsLibraryCard :: GameState.GameState -> GameState.GameState -> Bool
revealsLibraryCard opened closed =
  let inLibrary oid = Foldable.any (Foldable.elem oid) (GameState.library closed)
   in Foldable.any (Foldable.any inLibrary . shownCard) (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn opened))) (TurnRegisters.events (GameState.turn closed)))

-- CR 734.1: did the log gain a shuffle (CR 701.24a), its "caused a library to
-- be shuffled"?
shuffledLibrary :: GameState.GameState -> GameState.GameState -> Bool
shuffledLibrary opened closed =
  let shuffle logged = case LoggedEvent.event logged of
        GameEvent.PlayerActed acted -> PlayerActed.action acted == PlayerAction.Shuffle
        _ -> False
   in Foldable.any shuffle (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn opened))) (TurnRegisters.events (GameState.turn closed)))

-- Event.shownCard off the log: CR 734.1's last sentence keeps a reveal and a
-- look standing alike.
shownCard :: LoggedEvent.LoggedEvent -> Maybe ObjectId.ObjectId
shownCard = Event.shownCard . LoggedEvent.event

-- CR 601.2h: the parts are paid "in any order", and the ORDER IS THE PAYER'S.
-- Observable: Brittle Effigy's "{T}, Exile this artifact" is payable, and a payer
-- who exiles it first loses the cost.
--
-- TWO PASSES, which is CR 601.2h's own structure: everything that moves no card
-- out of a library into a public zone first, in any order, then everything left
-- (`paidInSecondPass` below). Each pass is ordered on its own, so a cost holding
-- one part of each kind asks NOTHING -- Millikin's "{T}, Mill a card" is that
-- cost -- where one list of both would have offered orders the rules forbid.
--
-- Asked ONCE PER PASS; each component's own prompts are still issued as it is
-- paid.
--
-- FILTERED, NOT TRUSTED: Game.permute keeps the printed order for an answer that
-- is not a permutation of the offered indices.
--
-- What is ordered is the cost's INSTRUCTIONS (`instructionsOf`): the parts of one
-- are paid together, so no order among them exists.
payComponents :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Game.Type.Game Payment.Payment
payComponents perform moment paidFor slots pid oid = fmap fst . payParts perform moment paidFor slots pid . partsOf oid []

-- `payComponents` over a cost's parts, those that aren't components of it (the
-- life a colored symbol asks) among them, with the stretches CR 734.1 forbids
-- reversing (`payKeeping`).
payParts :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> Game.Type.Game (Payment.Payment, [ManaWindow.ManaWindow])
payParts perform moment paidFor slots pid parts = do
  gs <- State.get
  let (first, second) = passesOf slots pid parts gs
  (outcome, kept) <- payPass perform moment paidFor slots pid first
  case outcome of
    Payment.Unpaid -> pure (Payment.Unpaid, kept)
    Payment.Paid bound -> fmap (Bifunctor.bimap (mergeBound bound) (kept <>)) (payPass perform moment paidFor slots pid second)

-- These parts split into CR 601.2h's two passes on this board.
passesOf :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> GameState.GameState -> ([Part], [Part])
passesOf slots pid parts gs = List.partition (\part -> not (Foldable.any (paidInSecondPass slots pid (costOf part) gs) (instruction part))) parts

-- ONE of CR 601.2h's two passes: the payer orders it where the order is
-- observable, then it is paid in that order. A loop's payments are made at once
-- (CR 101.4, PaymentMoment.DuringResolution), so nobody orders them: the
-- scenario rottenmouth-viper-each-opponent-makes-every-choice-before-the-next
-- proves it.
payPass :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> Game.Type.Game (Payment.Payment, [ManaWindow.ManaWindow])
payPass perform moment paidFor slots pid instructions = payKeeping perform moment paidFor slots pid =<< orderedFor moment slots pid instructions

-- One pass's parts in the order they are paid in.
orderedFor :: PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> Game.Type.Game [Part]
orderedFor moment slots pid instructions =
  let atOnce = case moment of
        PaymentMoment.OutsideResolution -> False
        PaymentMoment.DuringResolution _ simultaneous -> simultaneous
   in if atOnce then pure instructions else orderPass slots pid instructions

-- One instruction of a cost.
data Part = MkPart
  { -- | The object whose cost it is part of: for a combat toll's, the permanent
    -- that taxed (CR 508.1h, 509.1d).
    costOf :: ObjectId.ObjectId,
    -- | Whether it may still be paid as its turn comes.
    stillAllowed :: GameState.GameState -> Bool,
    -- | Whether another effect's cost lent it (CR 118.8, 118.9).
    isLent :: Bool,
    instruction :: NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Type.Keyword)
  }

-- The components of this object's cost as its parts, `lent` marking by position
-- those another effect's cost lent, and none past its end.
partsOf :: ObjectId.ObjectId -> [Bool] -> [CostComponent.CostComponent Keyword.Type.Keyword] -> [Part]
partsOf oid lent components = fmap (\group -> MkPart {costOf = oid, stillAllowed = const True, isLent = Foldable.all fst group, instruction = fmap snd group}) (instructionsBy snd (zip (lent <> repeat False) components))

-- CR 601.2h: the life the payer pays for colored symbols (K'rrik, Son of
-- Yawgmoth) as a part of the cost, payable while an effect still lets them
-- (CR 604.2). The scenarios under data/scenarios/krrik-son-of-yawgmoth named
-- for Vilis and for K'rrik's own sacrifice prove both.
--
-- Unprinted: a second effect letting life pay for another color, whose leaving
-- this doesn't tell from K'rrik's.
lifeForSymbolsPart :: PlayerId.PlayerId -> ObjectId.ObjectId -> PaymentSubject.PaymentSubject -> Natural.Type.Natural -> [Part]
lifeForSymbolsPart pid oid subject life = Monad.guard (life > 0) *> [MkPart {costOf = oid, stillAllowed = not . Set.null . lifeForSymbols pid subject, isLent = False, instruction = CostComponent.PayLife (CostAmount.Fixed life) :| []}]

-- A cost's components as the instructions printed: those a
-- CostComponent.OneInstruction groups are one, any other is its own.
instructionsOf :: [CostComponent.CostComponent keyword] -> [NonEmpty.NonEmpty (CostComponent.CostComponent keyword)]
instructionsOf = instructionsBy id

-- `instructionsOf` over things that each carry a component.
instructionsBy :: (a -> CostComponent.CostComponent keyword) -> [a] -> [NonEmpty.NonEmpty a]
instructionsBy componentOf things = case things of
  [] -> []
  thing : rest -> case componentOf thing of
    CostComponent.OneInstruction n ->
      let (joined, others) = List.genericSplitAt n rest
       in Maybe.maybeToList (NonEmpty.nonEmpty joined) <> instructionsBy componentOf others
    _ -> pure thing : instructionsBy componentOf rest

-- The payer's order for one pass, asked only where it is observable: where two
-- parts compete (`orderObservable`), or where the life paid is seen differently
-- before and after a part (`lifeOrderObservable`).
orderPass :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> Game.Type.Game [Part]
orderPass slots pid parts = do
  gs <- State.get
  if orderObservable (fmap instruction parts) || lifeOrderObservable slots pid parts gs
    then do
      answer <- Game.choose (Prompt.OrderCostComponents (Decide.deciderFor pid gs) pid (fmap (\part -> (costOf part, instruction part)) parts))
      pure (Game.permute parts answer)
    else pure (movesLast parts)

-- The one payable order where the source's own parts force it (`sourceForced`):
-- the parts touching the source in place, then the part moving it. Stable, and
-- the identity on any other cost.
movesLast :: [Part] -> [Part]
movesLast parts =
  let (movers, stay) = List.partition ((== Just True) . sourceTouch . instruction) parts
   in if sourceForced (filter (Foldable.any orderSensitive) (fmap instruction parts)) && Foldable.any (Foldable.elem (Just False) . fmap sourceOnly . instruction) stay
        then stay <> movers
        else parts

-- CR 601.2h: can the payer tell paying this pass's life before a part that takes
-- permanents off the battlefield from paying it after? Only where one of the
-- permanents that part may take matters to the life lost (CR 119.4): some
-- ability triggers on the loss differently with it gone (CR 603.2, Vilis, Broker
-- of Blood), some effect replaces the loss differently (CR 614.6, Ashiok, Wicked
-- Manipulator), or the permanent itself reads the life total or the life lost this
-- turn, so what it last was (CR 608.2h) turns on the order (Death's Shadow,
-- Essence Channeler). The scenarios under
-- data/scenarios/cost named for each prove it; the fetch land's proves a cost
-- none of them reaches is not asked.
--
-- Gone, it also ends what lasted only while it stayed: a permanent it had
-- stolen goes back (CR 611.2b) and one it held returns (CR 610.3), and either
-- may be what hears the loss. The combat-cost scenarios
-- cr-508-1j-an-annex-s-life-is-paid-while-the-akroan-war-holds-vilis
-- and cr-508-1j-an-annex-s-life-is-paid-before-exquisite-blood-is-freed
-- prove them.
--
-- Each candidate is taken off alone, and all of them together where the parts
-- take more than one, since two permanents may matter only as a pair. That last
-- is a FENCE: no scenario's board needs both gone.
lifeOrderObservable :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> GameState.GameState -> Bool
lifeOrderObservable slots pid parts gs =
  let owed = Foldable.sum (fmap (\part -> lifeOwedBy pid (costOf part) gs (Foldable.toList (instruction part))) parts)
      removals = filter ((== ClaimAxis.Removal Zone.Battlefield) . Claim.Type.axis) (Foldable.concatMap (\part -> claimsOf slots pid (costOf part) (Foldable.toList (instruction part)) gs) parts)
      leaving = Set.unions (fmap Claim.Type.pool removals)
      taken = fmap Set.singleton (Set.toList leaving) <> (Monad.guard (Foldable.sum (fmap Claim.Type.count removals) > 1) *> [leaving])
      afterLoss = Game.adjustLife pid (negate (toInteger owed))
      paid = afterLoss (Event.recordEvent (Event.lifeLost LifeLossCause.ByPayment pid owed gs) gs)
      heard gone =
        let bare = gs {GameState.battlefield = Set.difference (GameState.battlefield gs) gone}
            without = returning gone (Maybe.fromMaybe bare (Expiry.sweptConditional Nothing bare))
         in ( Trigger.triggersOn (Event.lifeLost LifeLossCause.ByPayment pid owed without) (afterLoss without),
              fmap ReplacementCandidate.identity (Replacement.applicable (Projection.replacementsAffecting without) Nothing without (ProposedEvent.WouldLoseLife LifeLossCause.ByPayment pid owed))
            )
      -- CR 610.3: what each permanent gone was holding off the battlefield.
      returning gone board =
        let freed = Map.keysSet (Map.filter (\watch -> ReturnWatch.zone watch == Zone.Battlefield && Foldable.any ((== ReturnWatch.ending watch) . ReturnEnding.Leaves) gone) (GameState.movedUntil board))
            arrive obj = obj {Object.zone = Zone.Battlefield}
         in board
              { GameState.battlefield = Set.union (GameState.battlefield board) freed,
                GameState.exile = Set.difference (GameState.exile board) freed,
                GameState.objects = Foldable.foldl' (flip (Map.adjust arrive)) (GameState.objects board) freed
              }
      -- With the loss in the turn's log, for one reading it (Essence Channeler).
      readsLife candidate = Projection.project candidate gs /= Projection.project candidate paid
   in owed > 0
        && not (Set.null leaving)
        && (Foldable.any ((/= heard Set.empty) . heard) taken || Foldable.any readsLife leaving)

-- CR 601.2h: is this part paid in the SECOND pass -- "all costs that don't
-- involve random elements or moving objects from the library to a public zone"
-- being the first, and this the rest?
--
-- CostComponent.FlipCoin, CostComponent.RollDie, a random
-- CostComponent.DiscardCards and a CostComponent.PutExiledIntoGraveyard drawn out
-- of a pile are the RANDOM half's arms; every other answer below is decided by the
-- library half alone. One predicate for both,
-- because rule 601.2h's two criteria select one pass between them.
--
-- EXHAUSTIVE with no wildcard, `orderSensitive`'s posture and for its reason.
--
-- Asked of the board and the payer because PutExiledIntoGraveyard is random for
-- one payer and not another (CR 406.4).
paidInSecondPass :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> CostComponent.CostComponent Keyword.Type.Keyword -> Bool
paidInSecondPass slots pid oid gs component = case component of
  -- CR 701.17a moves cards from a library to a graveyard, CR 406.2 to exile,
  -- and CR 400.2 makes the one hidden and the others public.
  CostComponent.MoveTopOfLibrary _ -> True
  -- CR 701.20a shows the cards and CR 701.20b moves none, so the first pass holds it.
  CostComponent.RevealTopOfLibrary _ -> False
  -- CR 121.1 moves the card into the hand, a hidden zone (CR 400.2), so the
  -- first pass holds it.
  CostComponent.DrawCard -> False
  CostComponent.RevealSecretChoice -> False
  CostComponent.RevealThis -> False
  -- CR 601.2h's RANDOM half reaches a discard only at random; Parun.CostSpec's
  -- "a random discard is paid after a chosen one" proves it, and the scenario
  -- cr-601-2h-sonic-burst-under-dream-halls-discards-the-chosen-card-before-the-random-one
  -- at gameplay level.
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly _) _ CardSelection.AtRandom _ _) -> True
  CostComponent.DiscardCards {} -> False
  -- A HAND is not a library (CR 400.2 makes both hidden, which is not what rule
  -- 601.2h asks), and a graveyard, a battlefield and a stack are not either, so
  -- every other component that moves an object stays in the first pass.
  CostComponent.DiscardThis _ -> False
  CostComponent.PutCardFromHandOntoBattlefield _ -> False
  CostComponent.SacrificeThis -> False
  CostComponent.Sacrifice {} -> False
  CostComponent.ReturnThis -> False
  CostComponent.ReturnPermanents {} -> False
  CostComponent.ExilePermanents {} -> False
  CostComponent.Unattach _ -> False
  CostComponent.MoveThisFrom _ -> False
  CostComponent.MoveCardsFromGraveyard {} -> False
  CostComponent.ExileMaterials {} -> False
  CostComponent.ExileTopFromGraveyard _ -> False
  CostComponent.CollectEvidence {} -> False
  CostComponent.CollectEvidenceOfTargets -> False
  CostComponent.ExileCardsTotalling _ -> False
  CostComponent.MoveCardsFromHand {} -> False
  -- CR 601.2h's RANDOM half where CR 406.4 would have the payer draw out of a
  -- pile, and the first pass where every candidate is one they may name.
  -- Parun.CostSpec's "CR 601.2h a draw out of a face-down pile is paid after a
  -- chosen discard" proves it.
  CostComponent.PutExiledIntoGraveyard criterion -> drawsFromPile slots pid oid criterion gs
  -- These move no object at all.
  CostComponent.TapThis -> False
  CostComponent.UntapThis -> False
  CostComponent.ExertThis -> False
  CostComponent.TapForTotalPower {} -> False
  CostComponent.TapPermanents {} -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.PayEnergy _ -> False
  CostComponent.AddLoyaltyToThis _ -> False
  CostComponent.RemoveLoyaltyFromThis _ -> False
  CostComponent.RemoveCountersFromThis _ -> False
  CostComponent.RemoveCounters {} -> False
  CostComponent.PutCountersOnThis _ -> False
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> False
  -- CR 701.61a moves cards from a graveyard to exile, or a Food from the
  -- battlefield to a graveyard, and neither is a library, so the first pass holds
  -- it -- the header's reading.
  CostComponent.Forage _ -> False
  -- CR 601.2h's RANDOM half too: a die roll (CR 706.1). A fence: Clay Golem's
  -- cost has no other component to pay ahead of it.
  CostComponent.RollDie _ -> True
  -- CR 601.2h's RANDOM half: a coin flip (CR 705.1) is a cost involving a
  -- random element, so it is paid after every part that does not.
  CostComponent.FlipCoin -> True
  -- CR 702.174a's choice moves no object and involves no random element, so
  -- neither half of rule 601.2h's first criterion reaches it.
  CostComponent.ChooseOpponent _ -> False
  CostComponent.PlayersAct _ -> False
  CostComponent.AddMana _ -> False
  CostComponent.GainControl _ -> False
  CostComponent.ChooseQuality _ -> False
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False
  -- CR 701.20b moves nothing out of any zone, so rule 601.2h's library half has
  -- nothing to ask of it.
  CostComponent.RevealCardsFromHand _ -> False
  -- CR 701.4a moves nothing out of any zone, RevealCardsFromHand's arm above.
  CostComponent.Behold _ -> False
  -- The exile moves a card out of a hand or off the battlefield, neither a
  -- library, so the header's first pass holds it.
  CostComponent.BeholdAndExile _ -> False

-- One pass's parts, paid in this order, and the slots they bind.
--
-- CR 607.2i: a part another effect's cost lent binds only what a keyword ability
-- it came with, or an activation's record, reads (`lentBound`). The other slots
-- are read by the paid-for object's own text, whose "the sacrificed creature"
-- and "if evidence was collected" mean its own cost (Fling's ruling of 2019-10-04,
-- Conspiracy Unraveler's of 2024-02-02). The cr-607-2i-* scenarios in
-- data/scenarios/cost prove it.
--
-- With it the parts, oldest first, that did what CR 734.1's last
-- sentence names (`touchedLibrary`), as stretches that rule forbids reversing
-- (`unreversibleStretch`): "in any order" lets one finish before a LATER part
-- refuses, and the reversal that follows must keep it. The scenario
-- combat-cost/cr-734-1-a-card-milled-to-attack-stays-milled-when-a-later-toll-fails
-- is the proof for a mill, CombatCostSpec's "CR 734.1 a card revealed to attack
-- stays revealed when a later toll fails" for a reveal, and
-- tresserhorns-lord-returned/cr-734-1-cards-drawn-to-pay-stay-drawn-when-the-sacrifice-then-fails
-- for a draw.
payKeeping :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> [Part] -> Game.Type.Game (Payment.Payment, [ManaWindow.ManaWindow])
payKeeping perform moment paidFor slots pid parts = case parts of
  [] -> pure (bindsNothing, [])
  part : rest -> do
    opened <- State.get
    outcome <- payPart perform moment paidFor slots pid part
    closed <- State.get
    let kept = Monad.guard (touchedLibrary opened closed) *> [unreversibleStretch pid (costOf part) opened closed]
    case outcome of
      Payment.Unpaid -> pure (Payment.Unpaid, kept)
      Payment.Paid bound -> do
        (rested, standing) <- payKeeping perform moment paidFor slots pid rest
        pure (mergeBound (if isLent part then lentBound bound else bound) rested, kept <> standing)

-- One part paid, and what its event ends or returns observed before anything
-- else is paid: the step every payment takes, a combat toll's (`payTagged`)
-- among them.
payPart :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> Part -> Game.Type.Game Payment.Payment
payPart perform moment paidFor slots pid part = do
  permitted <- State.gets (stillAllowed part)
  outcome <- if permitted then payInstruction perform moment paidFor slots pid (costOf part) (instruction part) else pure Payment.Unpaid
  -- CR 603.4: this part's event is over, and the next part may take a
  -- permanent away.
  State.modify' Trigger.fileBoards
  -- CR 610.3 / 610.4 / 611.2b: what this part ends or returns comes "immediately
  -- after" it, so before the next part, before the spell becomes cast (CR
  -- 601.2i) and before a chosen creature attacks (CR 508.1k), and the board it
  -- leaves is filed in turn, a fence: no scenario reads an intervening "if" off a
  -- return. A payment made during a resolution is observed by it
  -- (Resolve.Common.observeAction). {T} alone moves nothing, and is every tap for
  -- mana. The two cr-610-3-*-freed-by-the-priest-* scenarios in
  -- data/scenarios/cost prove it, and
  -- combat-cost/cr-508-1k-a-thief-the-returned-akroan-war-had-stolen-never-attacks
  -- for a toll.
  Monad.when (moment == PaymentMoment.OutsideResolution && instruction part /= CostComponent.TapThis :| []) $ do
    Settle.observed (ManaAbilityPerformer.settle perform)
    State.modify' Trigger.fileBoards
  pure outcome

-- What a lent keyword's own rules read of its cost: the creature sneak returned
-- (CR 702.190a, Parun.Engine.Keyword; the scenario
-- ninja-teen-drains-pumps-and-sneaks-creatures-out-of-the-graveyard proves it)
-- and the creatures teamwork tapped, which Parun.Engine.Cast records. The second
-- is a fence: no card in data/cards/ grants teamwork.
--
-- And what was paid to activate the ability, which a lent part is as much as
-- its own (CR 601.2f, Game.activationPaidFor): the life, a Phyrexian symbol's
-- included (`addedPast`), and the permanents sacrificed, apart from the
-- ability's own. The scenarios
-- verrak-copies-an-ability-whose-phyrexian-symbol-was-paid-with-life and
-- ashnod-counts-the-land-brutal-suppression-has-a-rebel-s-ability-sacrifice
-- prove it.
lentBound :: Map.Map SlotName.SlotName Binding.Type.Binding -> Map.Map SlotName.SlotName Binding.Type.Binding
lentBound bound =
  Binding.mergePaid
    (Map.restrictKeys bound (Set.fromList [Binding.returnedPermanent, Binding.tappedForTotalPower, Binding.lifePaid, Binding.sacrificedBeside]))
    (maybe Map.empty (Map.singleton Binding.sacrificedBeside) (Map.lookup Binding.sacrificedPermanent bound))

-- Which of `components`, by position, are these `lent` ones: each takes the last
-- it equals with every amount blanked, CR 601.2b's announced counts and X being
-- substituted into the one paid. Last, since a permission's cost joins after the
-- spell's own (Cast.withPermissionCosts), so Fling's own sacrifice is the first
-- asked for beside Maestros Ascendancy's equal one.
lentAt :: [CostComponent.CostComponent Keyword.Type.Keyword] -> [CostComponent.CostComponent Keyword.Type.Keyword] -> [Bool]
lentAt lent components =
  let step component (left, marks) =
        let blank = withoutAmounts component
         in if Foldable.elem blank left then (List.delete blank left, True : marks) else (left, False : marks)
   in snd (Foldable.foldr step (fmap withoutAmounts lent, []) components)

-- The marks (`lentAt`) of a cost's components where every one past `own`'s was
-- added to it (CR 601.2f, `plusComponents`).
addedPast :: Cost.Cost Keyword.Type.Keyword -> [Bool]
addedPast own = fmap (const False) (Cost.components own) <> repeat True

-- CR 118.8 / 118.9: the components another effect lends the spell `sid` as it
-- is cast for `candidate`: the cost a grant applies (Dream Halls) or the effect
-- offering the cast states (The Infamous Cruelclaw), what a
-- keyword ability its face doesn't print asks (an escape Underworld Breach
-- gives), and the optional costs `paid` for such a keyword (a casualty
-- Silverquill, the Disputant gives).
lentBy :: ObjectId.ObjectId -> GameState.GameState -> CandidateCost.CandidateCost -> Map.Map Keyword.Type.Keyword (Map.Map KeywordInstance.KeywordInstance Natural.Type.Natural) -> [CostComponent.CostComponent Keyword.Type.Keyword]
lentBy sid gs candidate paid =
  let applied = grantedComponents (CandidateCost.granted candidate) <> CandidateCost.stated candidate
      whole = Cost.components (CandidateCost.cost candidate)
      own face =
        CastingCosts.additionalCosts (Face.castingCosts face)
          <> Foldable.concatMap (\(index, choice) -> foldMap Cost.components (take 1 (List.genericDrop index (NonEmpty.toList (CostChoice.unwrap choice))))) (zip (CandidateCost.printedChoices candidate) (CastingCosts.additionalCostChoices (Face.castingCosts face)))
      cast = faceCast sid gs
      printed keyword = Foldable.any (Map.member keyword . Face.keywords) cast
      offered = case (CandidateCost.keyword candidate, cast) of
        (Just keyword, Just face) | not (printed keyword) -> do
          (component, False) <- zip whole (lentAt (own face <> applied) whole)
          pure component
        _ -> []
      optional = do
        (keyword, instances) <- Map.toList paid
        Monad.guard (not (printed keyword))
        cost <- Maybe.maybeToList (Keyword.optionalCost keyword)
        Foldable.concat (List.genericReplicate (Foldable.sum instances) (Cost.components (OptionalCost.cost cost)))
   in applied <> offered <> optional

-- CR 118.9: the components of the alternative cost a grant applies, evidence
-- among them marked as no additional cost, which is what `announcedRecord` asks.
grantedComponents :: Maybe (PermissionCost.PermissionCost, [CostComponent.CostComponent Keyword.Type.Keyword], budget, Bool) -> [CostComponent.CostComponent Keyword.Type.Keyword]
grantedComponents granted =
  let alternative component = case component of
        CostComponent.CollectEvidence _ amount -> CostComponent.CollectEvidence CostRole.Alternative amount
        _ -> component
   in foldMap (\(_, components, _, _) -> fmap alternative components) granted

-- The slots two components of one cost bound, in one map: see
-- Parun.Engine.Binding.mergePaid.
mergeBound :: Map.Map SlotName.SlotName Binding.Type.Binding -> Payment.Payment -> Payment.Payment
mergeBound bound outcome = case outcome of
  Payment.Unpaid -> Payment.Unpaid
  Payment.Paid rest -> Payment.Paid (Binding.mergePaid bound rest)

-- A component that bound no slot.
bindsNothing :: Payment.Payment
bindsNothing = Payment.Paid Map.empty

-- The payment a MoveThisFrom component's exile makes: CR 601.2h
-- pays it, and Binding.exiledCard names what CR 400.7 put into exile.
--
-- An empty arrival binds NOTHING rather than an empty set, a replacement effect
-- having sent the object somewhere other than exile: the two spellings read
-- differently where a slot's PRESENCE is the question, and
-- Parun.Engine.Resolve.clauseIsInert asks exactly that -- a present key naming
-- nobody would make the clause look answerable and raise its CR 603.5 offer.
bindExiled :: Seq.Seq ObjectId.ObjectId -> Payment.Payment
bindExiled = bindArrivals Binding.exiledCard . Foldable.toList

-- CR 400.7j: the payment binding `slot` to the arrivals a later instruction can
-- still find, those in a PUBLIC zone, and bindExiled's empty arrival otherwise.
bindFindable :: (Foldable.Foldable t) => SlotName.SlotName -> GameState.GameState -> t ObjectId.ObjectId -> Payment.Payment
bindFindable slot gs arrived = bindArrivals slot (filter (\a -> maybe False (not . Game.isHiddenZone . Object.zone) (Game.lookupObject a gs)) (Foldable.toList arrived))

-- The binding bindExiled and bindFindable make, of arrivals already picked.
bindArrivals :: SlotName.SlotName -> [ObjectId.ObjectId] -> Payment.Payment
bindArrivals slot arrived = case arrived of
  [] -> bindsNothing
  ids -> Payment.Paid (Binding.paidObjects slot (Set.fromList (fmap Recipient.ToObject ids)))

-- CR 601.2h: can this cost's payer tell one order from another? Two conditions,
-- and the prompt above is asked only when both hold.
--
-- TWO OR MORE parts that touch objects (`orderSensitive` below): a part that
-- spends only a per-player scalar changes nothing another part pays with. What a
-- life payment's place in the order shows is `lifeOrderObservable`'s question.
--
-- And NOT ALL EQUAL, Prompt.OrderTriggers' `interchangeable` elision: equal
-- parts draw on one pool for one count each and are asked their own choices when
-- their turn comes. Where another effect's cost lent one of them, the spell's own
-- is asked first (`lentAt`): the scenario
-- cr-607-2i-fling-through-maestros-ascendancy-reads-only-its-own-sacrifice
-- proves it. A combat toll's parts are compared without the permanents that
-- taxed: two Exalted Dragons' sacrifices are equal, and no toll in `data/cards/`
-- prints a part naming the permanent it is on.
--
-- And NOT `sourceForced`: CR 601.2h's "unpayable costs can't be paid" leaves
-- one order where the source's own parts are all there is. Parun.CostSpec's
-- "CR 601.2h Evolving Wilds is tapped then sacrificed without being asked" is
-- the proof.
orderObservable :: [NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Type.Keyword)] -> Bool
orderObservable instructions = case filter (Foldable.any orderSensitive) instructions of
  sensitive@(first : rest@(_ : _)) -> not (Foldable.all (== first) rest) && not (sourceForced sensitive)
  _ -> False

-- Do these order-sensitive instructions each move the source or touch nothing
-- else, one or more of them moving it? CR 400.7 makes the moved object a new
-- one, so a part paid after the move has nothing left to tap, untap or count on
-- (CR 118.3): the movers go last, and with two movers no order is payable at all.
sourceForced :: [NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Type.Keyword)] -> Bool
sourceForced sensitive =
  let touched = fmap sourceTouch sensitive
   in Foldable.all Maybe.isJust touched && Foldable.elem (Just True) touched

-- `sourceOnly` over one instruction: one taking the source with other objects
-- moves it ("Sacrifice this land and a creature you control"), the parts of an
-- instruction being paid together. The scenario
-- great-hall-of-starnheim-enters-tapped-and-sacrifices-with-a-creature-for-an-angel-as-a-sorcery
-- proves it.
sourceTouch :: NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Type.Keyword) -> Maybe Bool
sourceTouch components =
  let touched = fmap sourceOnly components
   in if Foldable.elem (Just True) touched then Just True else fmap Foldable.or (sequenceA touched)

-- Does this part touch only the cost's source: Just True where it moves the
-- source out of its zone, Just False where it leaves it there, Nothing where it
-- reaches another object or none.
--
-- EXHAUSTIVE with no wildcard, `orderSensitive`'s posture and for its reason.
sourceOnly :: CostComponent.CostComponent Keyword.Type.Keyword -> Maybe Bool
sourceOnly component = case component of
  CostComponent.SacrificeThis -> Just True
  CostComponent.ReturnThis -> Just True
  CostComponent.MoveThisFrom _ -> Just True
  CostComponent.DiscardThis _ -> Just True
  CostComponent.RevealThis -> Just False
  CostComponent.TapThis -> Just False
  CostComponent.UntapThis -> Just False
  CostComponent.ExertThis -> Just False
  CostComponent.AddLoyaltyToThis _ -> Just False
  CostComponent.RemoveLoyaltyFromThis _ -> Just False
  CostComponent.RemoveCountersFromThis _ -> Just False
  CostComponent.PutCountersOnThis _ -> Just False
  CostComponent.PutCountersOnPayer _ -> Nothing
  CostComponent.Sacrifice {} -> Nothing
  CostComponent.ReturnPermanents {} -> Nothing
  CostComponent.ExilePermanents {} -> Nothing
  CostComponent.Unattach _ -> Nothing
  CostComponent.DiscardCards {} -> Nothing
  CostComponent.PutCardFromHandOntoBattlefield _ -> Nothing
  CostComponent.MoveCardsFromGraveyard {} -> Nothing
  CostComponent.ExileMaterials {} -> Nothing
  CostComponent.ExileTopFromGraveyard _ -> Nothing
  CostComponent.PutExiledIntoGraveyard _ -> Nothing
  CostComponent.CollectEvidence {} -> Nothing
  CostComponent.CollectEvidenceOfTargets -> Nothing
  CostComponent.ExileCardsTotalling _ -> Nothing
  CostComponent.MoveCardsFromHand {} -> Nothing
  CostComponent.RevealCardsFromHand _ -> Nothing
  CostComponent.Behold _ -> Nothing
  CostComponent.BeholdAndExile _ -> Nothing
  CostComponent.TapForTotalPower {} -> Nothing
  CostComponent.TapPermanents {} -> Nothing
  CostComponent.RemoveCounters {} -> Nothing
  CostComponent.Blight _ -> Nothing
  CostComponent.Forage _ -> Nothing
  CostComponent.RollDie _ -> Nothing
  CostComponent.FlipCoin -> Nothing
  CostComponent.ChooseOpponent _ -> Nothing
  CostComponent.PlayersAct _ -> Nothing
  CostComponent.AddMana _ -> Nothing
  CostComponent.GainControl _ -> Nothing
  CostComponent.ChooseQuality _ -> Nothing
  CostComponent.Waterbend _ -> Nothing
  CostComponent.WaterbendInstead _ -> Nothing
  CostComponent.TapInsteadOfMana _ -> Nothing
  CostComponent.VariableAtLeast _ -> Nothing
  CostComponent.OneInstruction _ -> Nothing
  CostComponent.PayManaCostOf _ -> Nothing
  CostComponent.MoveTopOfLibrary _ -> Nothing
  CostComponent.RevealTopOfLibrary _ -> Nothing
  CostComponent.DrawCard -> Nothing
  CostComponent.RevealSecretChoice -> Just False -- the source alone, left where it is
  CostComponent.PayLife _ -> Nothing
  CostComponent.PayComputedLife _ -> Nothing
  CostComponent.PayEnergy _ -> Nothing

-- Does a part of this cost need its source where it is, no part moving it
-- (Activations.rooted)?
rootedIn :: [CostComponent.CostComponent Keyword.Type.Keyword] -> Bool
rootedIn components =
  let fromSource component = case component of
        -- Morselhoarder, Petalmane Baku.
        CostComponent.RemoveCounters removal -> CountersFromPermanents.whichPermanent removal == Filter.Type.IsSource
        _ -> sourceOnly component == Just False
   in Foldable.any fromSource components && Foldable.notElem (Just True) (fmap sourceOnly components)

-- Can paying this part change what another part of the same cost can pay with?
-- True for every part that moves an object out of a zone, taps or untaps one, or
-- changes the counters on one; False for the per-player scalars.
--
-- EXHAUSTIVE with no wildcard, `claimOf`'s posture. Asked WITHIN one of CR
-- 601.2h's passes rather than across the whole cost -- `paidInSecondPass` above
-- is what splits them -- so a True here only ever competes with the other parts
-- of its own pass.
orderSensitive :: CostComponent.CostComponent Keyword.Type.Keyword -> Bool
orderSensitive component = case component of
  CostComponent.Sacrifice {} -> True
  CostComponent.SacrificeThis -> True
  -- Blighted Nightmare pays this beside a blight:
  -- activate/cr-101-1-601-2c-whole-card-blighted-nightmare-at-x-3-returns-the-mana-value-3-ca
  -- proves it.
  CostComponent.ReturnThis -> True
  -- Master Transmuter pays this beside its {T}:
  -- master-transmuter-returns-an-artifact-to-put-an-artifact-card-from-hand-onto-the-battlefield
  -- proves it.
  CostComponent.ReturnPermanents {} -> True
  CostComponent.ExilePermanents {} -> True
  CostComponent.Unattach _ -> True
  CostComponent.DiscardCards {} -> True
  CostComponent.DiscardThis _ -> True
  -- CR 701.20b leaves the card in the hand and changes nothing another part
  -- pays with.
  CostComponent.RevealThis -> False
  CostComponent.PutCardFromHandOntoBattlefield _ -> True
  CostComponent.MoveCardsFromGraveyard {} -> True
  CostComponent.ExileMaterials {} -> True
  CostComponent.ExileTopFromGraveyard _ -> True
  CostComponent.PutExiledIntoGraveyard _ -> True
  CostComponent.CollectEvidence {} -> True
  CostComponent.CollectEvidenceOfTargets -> True
  CostComponent.ExileCardsTotalling _ -> True
  CostComponent.MoveCardsFromHand {} -> True
  -- FALSE, one of the two object-choosing components that answer so: CR 701.20b
  -- leaves the card where it was, so paying this changes no other part's pool.
  CostComponent.RevealCardsFromHand _ -> False
  -- FALSE, RevealCardsFromHand's arm above and for its reason: CR 701.4a leaves the
  -- card in the hand and the permanent on the battlefield, so paying this changes
  -- no other part's pool.
  CostComponent.Behold _ -> False
  -- TRUE, unlike Behold above: the exile takes the object out of a pool another
  -- part could draw on.
  CostComponent.BeholdAndExile _ -> True
  CostComponent.MoveThisFrom _ -> True
  CostComponent.TapThis -> True
  CostComponent.UntapThis -> True
  -- False: CR 701.43a changes only the permanent's next untap step, which no
  -- other part pays with.
  CostComponent.ExertThis -> False
  CostComponent.TapForTotalPower {} -> True
  CostComponent.TapPermanents {} -> True
  CostComponent.AddLoyaltyToThis _ -> True
  -- True: the counters come off the permanent the cost is on, an object. A FENCE
  -- rather than proven behaviour: Barkhide Troll's cost has no second
  -- order-sensitive part, and Hickory Woodlot's {T} beside it makes the order a
  -- question no board in the suite reads.
  CostComponent.RemoveCountersFromThis _ -> True
  -- True, the arm above's reading over another permanent: paying this takes the
  -- counters a second part of the same cost could have taken. A FENCE rather
  -- than proven behaviour -- Zameck Guildmage's cost's other part is mana, which
  -- is not a component at all, so `orderObservable` is False either way.
  CostComponent.RemoveCounters {} -> True
  CostComponent.RemoveLoyaltyFromThis _ -> True
  CostComponent.PutCountersOnThis _ -> True
  CostComponent.PutCountersOnPayer _ -> False
  CostComponent.Blight _ -> True
  -- True: CR 701.61a moves three cards out of a graveyard or a Food off the
  -- battlefield, either of which another part of the same cost could have spent.
  -- Thornvault Forager is the one card in `data/cards/` printing this
  -- component, and its "{T}, Forage" is asked its order on this answer, though
  -- no board in the suite reads that order.
  CostComponent.Forage _ -> True
  -- CR 706.1's roll, FlipCoin's answer just below and for its reason.
  CostComponent.RollDie _ -> False
  -- False: CR 705.1's flip spends nothing another part of the same cost could
  -- have spent, the per-player scalars' answer. Alone in CR 601.2h's second pass
  -- on this pool, so `orderObservable` is False either way.
  CostComponent.FlipCoin -> False
  -- False: rule 702.174a's choice spends nothing another part of the same cost
  -- could have spent, FlipCoin's answer just above.
  CostComponent.ChooseOpponent _ -> False
  -- False: a life gain is a per-player scalar, and the token another player
  -- creates is one no part the payer pays spends; Varchild's War-Riders, the
  -- one printed creator, has no other part. True for a draw, which a permanent
  -- the payer sacrifices for another part may replace (Notion Thief): the
  -- scenarios under data/scenarios/tresserhorns-lord-returned named for it
  -- prove it.
  CostComponent.PlayersAct cost -> case PlayersActCost.action cost of
    PlayerCostAction.GainLife _ -> False
    PlayerCostAction.CreateToken _ -> False
    PlayerCostAction.DrawCards _ -> True
  -- False: mana is no object, so what it adds is spent by no other part
  -- whichever order CR 601.2h pays them in -- the per-player scalars' answer.
  CostComponent.AddMana _ -> False
  -- True: a permanent the payer now controls is one a later part, a
  -- sacrifice of one they control, can spend.
  CostComponent.GainControl _ -> True
  -- False, ChooseOpponent's answer and for its reason.
  CostComponent.ChooseQuality _ -> False
  -- False: rule 701.67a's licence spends nothing another part of the same cost
  -- could have spent, ChooseOpponent's answer above.
  CostComponent.Waterbend _ -> False
  CostComponent.WaterbendInstead _ -> False
  CostComponent.TapInsteadOfMana _ -> False
  CostComponent.VariableAtLeast _ -> False
  CostComponent.OneInstruction _ -> False
  CostComponent.PayManaCostOf _ -> False
  -- CR 701.17a puts a card into a graveyard, which a graveyard-reading part of
  -- the same cost could then spend (Circling Vultures' "the top creature card of
  -- your graveyard"), and CR 406.2 one into exile, which an exile-reading part
  -- could (Void Maw). Alone in CR 601.2h's second pass on this pool, but a combat
  -- toll pays in one pass (`payTagged`), where Synthetic Tithe of Ashes' exile
  -- competes with it: the scenario
  -- combat-cost/cr-508-1j-milling-first-feeds-the-exile-a-tithe-of-ashes-attacks
  -- is the proof.
  CostComponent.MoveTopOfLibrary _ -> True
  -- CR 701.20b leaves the cards where they were, so no other part's pool changes.
  CostComponent.RevealTopOfLibrary _ -> False
  -- CR 121.1 takes the top card out of the library and puts it in the hand,
  -- both pools another part could spend.
  CostComponent.DrawCard -> True
  CostComponent.RevealSecretChoice -> False
  CostComponent.PayLife _ -> False
  CostComponent.PayComputedLife _ -> False
  CostComponent.PayEnergy _ -> False

-- CR 601.2g: if the total cost includes a mana payment, the player then has a
-- chance to activate mana abilities. Reached from an ability too, by CR 602.2b.
--
-- HERE rather than in Parun.Engine.Mana because CR 602.2b makes the window
-- recursive -- a mana ability is activated by paying ITS cost -- and Mana cannot
-- reach this module, so the mutual recursion lives on this side of the edge.
--
-- Returns whether it was paid; on failure nothing is spent (CR 601.2h), though
-- the prompts are NOT rolled back -- they live in the Program, outside the state.
--
-- Failure is REACHABLE: canPay asks whether SOME sequence of choices pays the
-- cost, and this asks the player to make them, so they may tap their only Birds
-- of Paradise for green and then be unable to pay {B}, or decline to tap anything
-- (CR 118.3c). One prompt per source tapped, against a shrinking candidate list;
-- the window CLOSES when the player says so and not when the cost is covered, CR
-- 605.3a not being rationed by what the cost needs.
--
-- `refused` keeps the loop finite now that activating a mana ability can FAIL:
-- re-offering an untapped source that just refused to pay would ask the same
-- question forever. What reaches it is a payment REFUSED and not one that was
-- never payable, CR 118.3's gate keeping an unpayable option off the offer.
-- Keyed by ROUTE, the (permanent, ability) pair Mana.InFlight uses, since CR
-- 605.3a goes on offering a permanent's other mana abilities: declining Skyshroud
-- Elf's {1} leaves its {T} on the window (data/scenarios'
-- skyshroud-elf-declined-route-keeps-tap is the proof).
--
-- The life budget only ever binds a cost NOTHING ANNOUNCED for, and every road
-- into this function now runs `announce` first: a cast, an activation, a CR
-- 118.12 pay gate, a special action, a combat toll, and a mana ability's own
-- activation cost. So no gameplay path reaches it with a Phyrexian symbol still
-- in the cost, and it is a regression fence rather than live behaviour --
-- Parun.ManaSpec drives it by calling `payMana` directly. Recomputed on EVERY pass
-- all the same, a tap being able to change it -- a Birds of Paradise tapped for
-- blue takes the mana way to an unannounced {G/P} off the board, leaving CR
-- 107.4f's 2 life.
--
-- The window in full. `inFlight` is Parun.Engine.Mana.InFlight, the ABILITIES
-- mid-activation, which is the one thing that has to bound the recursion CR
-- 602.2b creates; `subject` is payMana's own first argument, what this payment is
-- for. `inFlight` is non-empty only where `subject` is not a Casting: an
-- activation is not a cast.
--
-- CR 605.3c is what the set says -- an ability being activated cannot be
-- activated again until it has resolved -- and it TERMINATES the recursion,
-- since every nested activation adds one (permanent, ability) pair to a set the
-- battlefield and the abilities printed on it bound.
--
-- The rule narrows the ABILITY and not the permanent, so a permanent's OTHER
-- mana ability stays on the window its first one opened: Skyshroud Elf's
-- "{1}: Add {R} or {W}" is paid by tapping the same Elf for its "{T}: Add {G}"
-- (scenario mana/cr-605-3c-the-elf-s-other-mana-ability-pays-for-this-one-the-rule-excluding-only-the-ability is what proves it).
payManaExcept :: ManaAbilityPerformer.ManaAbilityPerformer -> Mana.InFlight -> Maybe ObjectId.ObjectId -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ManaCost.ManaCost -> Game.Type.Game Bool
payManaExcept perform inFlight record subject spending pid cost = do
  before <- State.get
  -- No substitution: CR 702.51a, CR 702.66a and CR 702.126a all function while a
  -- SPELL is on the stack, and every road into this one is something else.
  (paid, _, window) <- payManaWindow perform inFlight record subject spending pid Nothing (\mc -> pure (mc, [])) cost
  -- CR 734.1, this payment being the whole of what failed: the payer may keep
  -- what the window activated.
  Monad.unless paid (Monad.void (reverseIllegal [window] before))
  pure paid

-- payManaExcept's window, handing back what CR 734.1 needs to reverse it: the
-- outcome, and the window itself (`reverseIllegal`), whose reversal also takes
-- the state the payment began in -- which is the CALLER's, since a payment goes
-- on past the window and one question has to cover the whole reversal. `pay`,
-- `payToll` and `payActivation` hold it until the components have settled.
--
-- `substituting` is CR 702.51b's, CR 702.66b's and CR 702.126b's offer, run once the
-- window has CLOSED and before a symbol is spent: it takes the total cost's mana
-- and answers what is left of it after the substitutes the payer chose, beside
-- the components that spending is written as. `settle` plans against that
-- residual, and the caller pays those components (`paySubstituting`).
--
-- The window LOOP still reads the unsubstituted cost, which is what `covered`
-- below asks about: nothing has been substituted yet while the window is open,
-- so CR 118.3c's question is put against the whole of it.
payManaWindow :: ManaAbilityPerformer.ManaAbilityPerformer -> Mana.InFlight -> Maybe ObjectId.ObjectId -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, GameState.GameState -> Natural.Type.Natural) -> (ManaCost.ManaCost -> Game.Type.Game (ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])) -> ManaCost.ManaCost -> Game.Type.Game (Bool, [(Keyword.Substitute, Natural.Type.Natural)], ManaWindow.ManaWindow)
payManaWindow perform inFlight record subject spending pid paidFor substituting cost = do
  (paid, extra, symbolLife, window) <- Monad.join (payManaWindowThen perform inFlight (const False) record subject spending pid paidFor substituting (const Nothing) cost)
  Monad.when (paid && symbolLife > 0) (Monad.void (Event.payLife (ManaAbilityPerformer.settle perform) pid symbolLife))
  pure (paid, extra, window)

-- What a payment's own choices single out while no state records the pick, so
-- that its mana window offers each beside its twin (Prompt.ChooseManaSource):
-- the object whose cost it is and any other the caller names, what the cost's
-- slots hold (Cut the Tethers' Spirit), and a permanent a component was built
-- for at CR 601.2b, which has to be able to pay it at CR 601.2h (harmonize's
-- creature, CR 702.180b; emerge's, CR 702.119c; offering's, CR 702.48b).
pickedBy :: Set.Set ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> [CostComponent.CostComponent Keyword.Type.Keyword] -> ObjectId.ObjectId -> Bool
pickedBy named slots components oid =
  Set.member oid named
    || Foldable.any (Foldable.any ((== Just oid) . Recipient.objectOf)) slots
    || Foldable.any (Interchangeable.componentNames oid) components

-- `payManaWindow` with the window's activations run and the payment out of the
-- pool handed back unrun: CR 601.2g puts CR 605.3a's activations before CR
-- 601.2h's payment, so a caller making several payments as one event (CR
-- 101.4) runs every window ahead of all of them (`paySubstitutingReadingThen`).
-- `withdrawn` is what a decline on the board of the pass leaves unpaid
-- (Prompt.ChooseManaSource); `payManaWindow`'s callers have nothing.
--
-- `picked` is `pickedBy`'s answer, handed down to the windows nested in this
-- one. `payManaWindow`'s callers pick nothing the state does not hold: a combat
-- toll's creatures are in the declaration already (Combat.declaredAttackers,
-- Combat.declaredBlockers).
--
-- `paidFor` is the object whose cost this is and the life the rest of that cost
-- owes, which K'rrik, Son of Yawgmoth's 2 life for a {B} is asked about and kept
-- clear of (CR 118.3). Nothing for a cost holding no colored symbol. That life
-- is handed back unpaid, the number beside the window: a part of the cost the
-- payer orders among its components (CR 601.2h, `lifeForSymbolsPart`), which
-- `payManaWindow` pays at once.
payManaWindowThen :: ManaAbilityPerformer.ManaAbilityPerformer -> Mana.InFlight -> (ObjectId.ObjectId -> Bool) -> Maybe ObjectId.ObjectId -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> Maybe (ObjectId.ObjectId, GameState.GameState -> Natural.Type.Natural) -> (ManaCost.ManaCost -> Game.Type.Game (ManaCost.ManaCost, [(Keyword.Substitute, Natural.Type.Natural)])) -> (GameState.GameState -> Maybe ObjectId.ObjectId) -> ManaCost.ManaCost -> Game.Type.Game (Game.Type.Game (Bool, [(Keyword.Substitute, Natural.Type.Natural)], Natural.Type.Natural, ManaWindow.ManaWindow))
payManaWindowThen perform inFlight picked record subject spending pid paidFor substituting withdrawn cost = do
  -- Where the window OPENED, which is the far end of the announcement's diff:
  -- everything between the caller's own snapshot and this is what the
  -- announcement wrote, and everything after it is the window's. Taken here
  -- because this is the one place that can name the boundary (`reverseIllegal`).
  entry <- State.get
  let -- What the pool would leave if the cost were paid out of it right now.
      --
      -- CR 609.4b's clauses are resolved from the board on EVERY pass rather than
      -- captured at entry: they are a CR 613.11 continuous effect and not a
      -- permission the cast carried in, so a Celestial Dawn that leaves
      -- mid-payment stops applying (CR 604.2) -- the opposite of `spending`, which
      -- rule 118.14 fixes when the cast was permitted.
      -- `life` is Mana.lifeNeeded's answer on `gs`.
      --
      -- Asked only where some resolution pays life (Mana.spendsLife): the
      -- budget gates nothing else, and the question sweeps the board.
      settlement life gs = Mana.spend (PlayerEffect.spendManaAsThoughFor pid subject gs) spending (if Mana.spendsLife spending cost then Maybe.fromMaybe 0 life else 0) cost (Mana.Type.MkMana (fst (Mana.spendableFor subject cost pid gs)))
      -- Whether 2 life for each of some symbols and the pool would pay the cost,
      -- so that a decline leaves nothing unpaid.
      lifeCovers gs =
        let (colors, budget) = lifeForSymbolsWithin gs
            (available, _) = Mana.spendableFor subject cost pid gs
         in not (Set.null colors) && Maybe.isJust (Mana.spend (PlayerEffect.spendManaAsThoughFor pid subject gs) (Mana.spendingWithLife colors spending) budget (Mana.payableWithLife colors cost) (Mana.Type.MkMana available))
      -- Read off the board at hand: a K'rrik that a mana ability sacrificed
      -- lets no life be paid (CR 604.2).
      lifeForSymbolsWithin gs = case paidFor of
        Nothing -> (Set.empty, 0)
        Just (_, owed) -> (lifeForSymbols pid subject gs, Natural.minusSaturating (Event.mostLifePayable pid gs) (owed gs))
      -- `activated` is the mana abilities this window has run, in the order
      -- they finished, with what each wrote -- CR 734.1's "any legal mana
      -- abilities that player activated", gathered because that rule offers
      -- each of them back.
      --
      -- CR 116.2c: Channel's life for mana is offered first on every pass, so any
      -- order of it among the activations is reachable, and never elided, for
      -- `chooseSource`'s reason.
      window refused activated = do
        gs <- State.get
        paying <- firstLifeForMana pid (lifeForManaOffers (PlayerEffect.applying pid gs) pid gs) gs
        case paying of
          Just (life, mana) -> do
            taken <- payLifeForMana perform pid life mana
            window refused (spliceActivations activated taken)
          Nothing -> sourcesPass refused activated
      sourcesPass refused activated = do
        gs <- State.get
        let covered = Maybe.isJust (settlement (Mana.lifeNeededGiven subject windowCapacity spending grants pcs off pid cost gs) gs)
            -- One projection per pass, shared by the settlement, the enumeration
            -- and the interchangeability test rather than computed again:
            -- Mana.manaSources is this same call.
            (pcs, off) = Projection.projectBoard gs
            grants = Projection.controlGrants gs
            -- CR 605.3a offers every source, and this window narrows it by CR
            -- 605.3c alone: the ABILITY mid-activation is off its own window and
            -- off every window nested inside it, while the permanent's other mana
            -- abilities stay on. Applied inside Mana.manaSourcesGiven, beside the
            -- CR 118.3 gate it cannot be asked apart from: a permanent is still a
            -- source when some route of it is both payable and not in flight.
            --
            -- The capacity is taken on the board of the PASS rather than once for
            -- the payment: a tap changes the board, and
            -- Parun.Engine.PlayerEffect.applying is a function of it. `pid` is the
            -- payer, and CR 113.8 makes the payer the controller of every mana
            -- ability activated here, so the capacity's own `pid` is this one.
            effects = PlayerEffect.applying pid gs
            windowCapacity = midPayment (manaActivationsGiven effects)
            --
            -- The routes this window saw REFUSED join the in-flight ones for the
            -- offer alone: a permanent stays on while some other route of it is
            -- open, and `refused` is not handed down to a nested window.
            offered = Mana.manaSourcesGiven (Set.union inFlight refused) windowCapacity grants pcs off effects pid gs
        case offered of
          [] -> shut activated
          -- CR 724.7: no more mana could be spent on the play. The scenario
          -- cr-724-7-word-of-command-taps-no-land-past-the-covered-cost proves
          -- it.
          _ | covered && Decide.landManaOnly pid gs -> shut activated
          candidate : rest -> do
            answer <- chooseSource covered cost pid (Interchangeable.representatives picked pcs gs (candidate :| rest)) (withdrawn gs <* Monad.guard (not (lifeCovers gs))) gs
            case answer of
              Nothing -> shut activated
              Just oid -> do
                start <- State.get
                (produced, nested, nestedSpent, failed) <- tapForManaWith perform midPayment picked inFlight refused pid oid
                end <- State.get
                -- An activation that FAILED reversed itself already (payActivation
                -- below), so it is not one of rule 734.1's to offer back -- but
                -- the activations its own nested window ran and the payer KEPT
                -- are, since they stand in this window. One that PAID is offered
                -- back beside the nested activations that paid for it: CR 734.1
                -- offers "any legal mana abilities", and a nested one is one.
                window (Set.union failed refused) (spliceActivations activated (if produced then withParent pid oid start end nested nestedSpent else nested))
      -- CR 601.2h: the window is closed, so the cost is paid out of what is there
      -- -- and simply is not paid when the player floated too little.
      --
      -- WHICH mana goes is the payer's (Mana.spendChosen), so this asks rather
      -- than reading `settlement`'s assignment: that one answers only whether the
      -- pool pays.
      --
      -- `closed` is the state the window CLOSED on, which is the one a payer who
      -- declines to reverse their mana abilities goes back to: this is after
      -- every activation and before a symbol of the cost has been paid out of
      -- the pool. Taken AHEAD of `substituting`, since CR 702.132a's assisting
      -- player pays there and CR 734.1 cancels that payment too, and as the
      -- window shuts, so another payer's window run before `settle` is not in it.
      shut activated = fmap (\x -> settle x activated) State.get
      settle :: GameState.GameState -> ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]) -> Game.Type.Game (Bool, [(Keyword.Substitute, Natural.Type.Natural)], Natural.Type.Natural, ManaWindow.ManaWindow)
      settle closed (activated, segments) = do
        -- CR 601.2g then the reminder text: the substitutes are offered HERE,
        -- with the window shut and nothing spent, so the payer answers knowing
        -- what their mana abilities produced.
        (unsubstituted, extra) <- substituting cost
        gs <- State.get
        -- The window's own facts, which CR 734.1's reversal (`reverseIllegal`)
        -- takes beside the state the caller's action began in. Built here and
        -- not in the caller because this is the one place that holds them.
        --
        -- CR 106.6: the payment sees only the mana it may spend, and the rest of
        -- the pool goes back beside what it leaves (CR 106.4 -- unspent mana stays
        -- unspent, it does not vanish because one cost could not use it).
        let shutWindow = ManaWindow.MkManaWindow {ManaWindow.payer = pid, ManaWindow.activated = activated, ManaWindow.segments = segments, ManaWindow.payment = Nothing, ManaWindow.opened = entry, ManaWindow.closed = closed, ManaWindow.unreversible = False}
            (available, withheld) = Mana.spendableFor subject cost pid gs
            (colors, budget) = lifeForSymbolsWithin gs
            clauses = PlayerEffect.spendManaAsThoughFor pid subject gs
        (residual, residualSpending, chosenLife) <- case paidFor of
          Just (oid, _) | not (Set.null colors) -> Mana.chooseLifeForSymbols colors clauses spending budget pid oid (Mana.Type.MkMana available) unsubstituted
          _ -> pure (unsubstituted, spending, 0)
        case Mana.plan clauses residualSpending (if Mana.spendsLife residualSpending residual then Maybe.fromMaybe 0 (Mana.lifeNeeded subject (midPayment (manaActivationsGiven (PlayerEffect.applying pid gs))) residualSpending pid residual gs) else 0) residual (Mana.Type.MkMana available) of
          Nothing -> pure (False, extra, 0, shutWindow)
          Just (steps, life) -> do
            (Mana.Type.MkMana left, spent) <- Mana.spendChosen pid (Mana.withSpending residualSpending clauses) steps (Mana.Type.MkMana available)
            -- Three writes in the order the one composed `State.modify'` they
            -- replace applied them in: the pool goes back, then the life is paid,
            -- then CR 400.7d's record of what was spent. Event.payLife is monadic
            -- because CR 119.4's loss goes through the replacement funnel.
            leftover <- takingBackIdle closed shutWindow (Mana.Type.unwrap spent) (withheld <> left)
            State.modify' (Mana.setPool pid (Mana.Type.MkMana leftover))
            _ <- Event.payLife (ManaAbilityPerformer.settle perform) pid life
            State.modify' (recordSpent spent)
            pure (True, extra, chosenLife, shutWindow {ManaWindow.payment = Just ManaPayment.MkManaPayment {ManaPayment.units = Mana.Type.unwrap spent, ManaPayment.cost = residual, ManaPayment.spending = residualSpending, ManaPayment.clauses = clauses}})
      -- CR 724.7: under Decide.landManaOnly an activation whose mana went unspent
      -- was not allowed, so it is taken back; the pool left beside `spent` is the
      -- answer. The outermost window asks it for those nested in it, so that no
      -- nested one hands back a stretch it undid; a fence, no test telling the two
      -- apart. One spent in part stands with the rest of its mana
      -- (docs/decisions/what-word-of-command-leaves-of-mana-spent-in-part.md).
      -- The scenarios
      -- cr-724-7-word-of-command-takes-back-a-land-whose-mana-the-cost-leaves,
      -- cr-724-7-word-of-command-takes-back-a-land-another-lands-mana-ability-leaves and
      -- cr-724-7-word-of-command-keeps-a-land-tapped-for-another-lands-mana-ability
      -- prove it.
      takingBackIdle closed shutWindow spent left = do
        gs <- State.get
        let idle = idleActivations spent (ManaWindow.activated shutWindow)
            sources = foldMap (Foldable.toList . ManaActivation.sources) (ManaWindow.activated shutWindow)
        case sources of
          source : _ | Set.null inFlight && Decide.landManaOnly pid gs && not (Set.null idle) -> do
            -- What assist paid since the window shut (`substituting`) stands.
            _ <- reverseAmong (\(w, i) -> w == 0 && Set.member i idle) [shutWindow, unreversibleStretch pid source closed gs] entry
            pool <- State.gets (Mana.Type.unwrap . Game.poolOf pid)
            pure (Maybe.fromMaybe left (Foldable.foldlM takeUnit pool spent))
          _ -> pure left
      -- CR 400.7d's cost record for the MANA, kept where CR 107.4h's third
      -- sentence can be asked about it afterwards -- "the {S} symbol can also be
      -- used to refer to mana of any type produced by a snow source spent to pay a
      -- cost". Berg Strider and Forsworn Paladin are the readers.
      --
      -- `record` is the object it goes on, and it is the CALLER's rather than the
      -- subject's: CR 601.2h's payer names the spell (Parun.Engine.Cast), and CR
      -- 602.2b's names the CR 602.2a ability object on the stack rather than the
      -- source permanent PaymentSubject.Activating carries (Parun.Engine.Activate).
      -- Writing an activation's units onto the source would clobber the record of
      -- the mana that cast it, which is the one CR 400.7d is about.
      --
      -- Nothing for the payments with no object to name: a special action's cost, a
      -- combat toll, CR 118.12's resolution-time payment, and a mana ability's own
      -- cost, which CR 605.3b keeps off the stack entirely.
      --
      -- Written HERE rather than by the caller because this is where the caster's
      -- units are known (an assisting player's are `payAssist`'s). An unpaid cost
      -- writes nothing: `payMana` restores the state it entered with, and this
      -- line is only reached once the payment has settled.
      recordSpent spent gs = maybe gs (\sid -> recordPayment sid spent gs) record
  window Set.empty noActivations

-- PlayerEffect.lifeForSymbols toward one payment on this board.
lifeForSymbols :: PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> GameState.GameState -> Set.Set Color.Color
lifeForSymbols pid subject gs = PlayerEffect.lifeForSymbolsOf (PlayerEffect.lifeForSymbols (PlayerEffect.applying pid gs)) subject pid gs

-- CR 400.7d's record of mana spent on `sid`, ADDED to what is there: CR
-- 702.132a's assisting player pays ahead of the caster (`payAssist`), and both
-- payments are "what mana was spent to pay those costs". The record starts
-- empty, since CR 400.7 makes the spell a new object.
--
-- CR 106.6a's eagerly created effects go up beside the record and on the same
-- state, since this is where the units spent are known:
-- ManaRider.granted mints one continuous effect or entry row per unit whose
-- rider the paid-for object matches (Generator Servant, Guildmages' Forum).
-- AFTER the record, so that the condition is matched on the board CR 400.7d
-- has already described -- a rider clause reading the payment would otherwise
-- see none.
recordPayment :: ObjectId.ObjectId -> Mana.Type.Mana -> GameState.GameState -> GameState.GameState
recordPayment sid spent gs =
  let add o = o {Object.manaSpent = Mana.Type.MkMana (Mana.Type.unwrap (Object.manaSpent o) <> Mana.Type.unwrap spent)}
      recorded = gs {GameState.objects = Map.adjust add sid (GameState.objects gs)}
   in ManaRider.granted sid spent recorded

-- CR 106.6 / 603.7a: each delayed ability on this mana, held by the player who
-- spent it, triggers where it watches this spending (`watches`) and its
-- controller is the one it says must spend it (SpendTrigger.spender) -- one per
-- unit (CR 106.6a). Armed as a reflexive entry, whose existence is the trigger
-- (Parun.Engine.Event.Trigger.isReflexive), so it goes on the stack the next
-- time a player would receive priority (CR 603.3).
--
-- The entry's creation moment is minted here rather than at production. Only
-- CR 701.27g reads it, and no spend trigger in data/cards/ transforms anything.
armSpendTriggers :: (SpendTrigger.SpendTrigger -> Bool) -> Map.Map SlotName.SlotName Binding.Type.Binding -> [(PlayerId.PlayerId, [ManaUnit.ManaUnit])] -> GameState.GameState -> GameState.GameState
armSpendTriggers watches captured spent gs =
  let spentBy payer trigger = PlayerRelation.holds (Game.teams gs) (SpendTrigger.spender trigger) (SpendTrigger.controller trigger) payer
      fired = Foldable.concatMap (\(payer, units) -> filter (\trigger -> spentBy payer trigger && watches trigger) (Maybe.mapMaybe ManaUnit.spendTrigger units)) spent
      arm g trigger =
        Event.armDelayed
          DelayedKind.Ordinary
          (SpendTrigger.ability trigger)
          (Projection.delayedSnapshotOf (SpendTrigger.source trigger) g)
          (SpendTrigger.source trigger)
          (Game.acquisitionOf (SpendTrigger.source trigger) g)
          Nothing
          (SpendTrigger.controller trigger)
          captured
          (Just TurnWindow.AnyTurn)
          Nothing
          g
   in Foldable.foldl' arm gs fired

-- `armSpendTriggers` for the mana spent to cast `sid` (Object.manaSpent): what
-- the caster's own payment holds, and the rest the assisting player's (CR
-- 702.132a), recorded ahead of it and spent by them to cast it
-- (docs/decisions/mana-paid-through-assist-is-the-helpers-expend.md). Each filter is matched with "you" its
-- controller (CR 603.7e), and "that spell" is bound as Binding.castSpell.
--
-- Called by Parun.Engine.Cast as the spell becomes cast (CR 601.2i), not as the
-- mana is paid: Path of Ancestry's 2023-07-28 ruling checks the commander's
-- types "immediately after you cast", when the whole cost is paid.
-- data/scenarios/commander's cr-601-2i-903-3e pair proves it.
armSpentOnSpell :: PlayerId.PlayerId -> Maybe PlayerId.PlayerId -> Maybe ManaPayment.ManaPayment -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
armSpentOnSpell caster helper payment sid gs =
  let recorded = foldMap (Mana.Type.unwrap . Object.manaSpent) (Game.lookupObject sid gs)
      own = foldMap ManaPayment.units payment
      assisted = take (Foldable.length recorded - Foldable.length own) recorded
      watches trigger = ManaRider.spentOnMatches (Just (SpendTrigger.controller trigger)) sid gs (SpendTrigger.casts trigger)
   in armSpendTriggers watches (Map.singleton Binding.castSpell (Binding.toObject sid)) (foldMap (\x -> [(x, assisted)]) helper <> [(caster, own)]) gs

-- `armSpendTriggers` for the mana this player spent to activate an ability (CR
-- 602.2b), called as it becomes activated. "That ability" is bound as
-- Binding.thatAbility where one is on the stack. A mana ability never is (CR
-- 605.3b), so the trigger copies nothing: Sunken Palace's "Mana abilities can't
-- be copied."
armSpentOnAbility :: PlayerId.PlayerId -> [ManaUnit.ManaUnit] -> Maybe ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
armSpentOnAbility activator units abilId =
  armSpendTriggers SpendTrigger.activations (foldMap (Map.singleton Binding.thatAbility . Binding.toObject) abilId) [(activator, units)]

payMana :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentSubject.PaymentSubject -> ManaSpending.ManaSpending -> PlayerId.PlayerId -> ManaCost.ManaCost -> Game.Type.Game Bool
payMana perform = payManaExcept perform Set.empty Nothing

-- CR 116.2c: the first of these offers the payer takes, each asked in turn.
firstLifeForMana :: PlayerId.PlayerId -> [(Natural.Type.Natural, ManaType.ManaType)] -> GameState.GameState -> Game.Type.Game (Maybe (Natural.Type.Natural, ManaType.ManaType))
firstLifeForMana pid offers gs = case offers of
  [] -> pure Nothing
  (life, mana) : rest -> do
    answer <- Game.choose (Prompt.PayLifeForMana (Decide.deciderFor pid gs) pid life mana)
    case answer of
      OptionalDecision.Exercises -> pure (Just (life, mana))
      OptionalDecision.Declines -> firstLifeForMana pid rest gs

-- Which source to tap next, or none. `covered` says whether the pool already
-- pays `cost`, which picks between CR 118.3c's question and CR 601.2g's; the
-- latter carries `cost` so that the payer is told what they are paying.
--
-- Asked on every pass, and NEVER elided, not even for a single candidate:
-- declining is an answer on every board, and Mana Confluence's "{T}, Pay 1 life"
-- is a cost a player at 1 life would rather not pay.
--
-- The CANDIDATES are collapsed, one per interchangeability class
-- (Parun.Engine.Interchangeable.representatives), which is a different question:
-- two Llanowar Elves are one option only where nothing on the board or picked
-- for this payment (`pickedBy`) tells them apart, and printed identity is
-- nowhere near enough to say so.
--
-- FILTERED, NOT TRUSTED. An unrecognised id reads as declining rather than as
-- the head candidate, since the fallback must not tap something for the player.
chooseSource :: Bool -> ManaCost.ManaCost -> PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> Maybe ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game (Maybe ObjectId.ObjectId)
chooseSource covered cost pid candidates withdrawn gs = do
  let decider = Decide.deciderFor pid gs
  answer <-
    Game.choose $
      if covered
        then Prompt.ChooseExtraManaSource decider pid candidates
        else Prompt.ChooseManaSource decider pid cost candidates withdrawn
  pure $ case answer of
    Just oid | Foldable.elem oid (NonEmpty.toList candidates) -> Just oid
    _ -> Nothing

-- CR 107.4b: how much GENERIC mana a cost states -- the amount CR 702.132a's
-- chosen player may pay any part of. Only the generic symbol: CR 107.4e's {2/B}
-- is one symbol two mana pay rather than a generic component, and rule 702.132a
-- names the component. A confined X's mana is generic too (CR 107.4b).
genericMana :: Cost.Cost Keyword.Type.Keyword -> Natural.Type.Natural
genericMana = maybe 0 (\mana -> CostAdjustments.Engine.genericIn mana + Natural.length (filter isConfinedX (ManaCost.unwrap mana))) . Cost.mana

-- CR 702.132a / 601.2h: the parts of a cost's confined X a player could pay for,
-- none of it first, each once however many of its symbols are equal.
confinedParts :: ManaCost.ManaCost -> [[ManaSymbol.ManaSymbol]]
confinedParts = fmap Foldable.concat . traverse (List.inits . Foldable.toList) . NonEmpty.group . List.sort . filter isConfinedX . ManaCost.unwrap

-- A cost less these symbols of it.
withoutSymbols :: [ManaSymbol.ManaSymbol] -> ManaCost.ManaCost -> ManaCost.ManaCost
withoutSymbols symbols (ManaCost.MkManaCost whole) = ManaCost.MkManaCost (whole List.\\ symbols)

-- CR 702.132a's first three sentences: before the caster activates mana
-- abilities they may choose another player, and that player then has a chance to
-- activate mana abilities of their own. Answers WHO was chosen; `payAssist`
-- below is the rule's last sentence.
--
-- Asked only where the total cost holds generic mana, which is rule 702.132a's
-- own condition -- a cost with none leaves the chosen player nothing to pay and
-- the rule offers no choice.
--
-- The candidates are every OTHER player still in the game (CR 104.2a) within
-- the caster's range (CR 801.5a), not the caster's opponents: rule 702.132a
-- says "another player", and a teammate is one (CR 102.3).
--
-- NEVER ELIDED for a lone candidate, `chooseSource`'s posture: declining is an
-- answer on every board, and a player who is asked gets a mana window the
-- caster's board can see. FILTERED, NOT TRUSTED for the same reason -- an
-- unrecognised answer reads as choosing nobody, since the fallback must not
-- draft a player into the cast.
--
-- The chosen player's window is `payManaWindow` over an EMPTY cost: rule 702.132a
-- gives them a chance to activate mana abilities and nothing yet to pay, so the
-- loop is the ordinary CR 605.3a one and its settlement spends no symbol. It runs
-- HERE, ahead of the caster's, which is the order rule 702.132a states. The
-- window comes back beside the player, since CR 734.1 lets the helper keep
-- what they activated in it if the cast is reversed (`reverseIllegal`).
offerAssist :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Maybe (PlayerId.PlayerId, ManaWindow.ManaWindow))
offerAssist perform subject pid sid cost = do
  gs <- State.get
  if genericMana cost == 0 || not (Map.member Keyword.Type.Assist (spellKeywords pid sid gs))
    then pure Nothing
    else case NonEmpty.nonEmpty (filter (/= pid) (Players.offer pid gs PlayerRelation.AnyPlayer)) of
      Nothing -> pure Nothing
      Just candidates -> do
        answer <- Game.choose (Prompt.ChooseAssistant (Decide.deciderFor pid gs) pid sid candidates)
        let chosen = case answer of
              Just helper | Foldable.elem helper (NonEmpty.toList candidates) -> Just helper
              _ -> Nothing
        Traversable.for
          chosen
          ( \helper -> do
              (_, _, window) <- payManaWindow perform Set.empty Nothing subject ManaSpending.AsProduced helper Nothing (\mc -> pure (mc, [])) (ManaCost.MkManaCost [])
              pure (helper, window)
          )

-- CR 702.132a at the castability gate: a totalled mana cost less the generic
-- mana the best-placed other player could pay of it. CR 601.2 lets a player
-- propose a cast whatever they can pay, so a gate on payability has to count
-- what the chosen player COULD add; whether they do is theirs to answer at
-- `payAssist`, and a cast they decline to help fails CR 601.2h and unwinds
-- (CR 734.1).
--
-- The HELPER's supply is measured apart from the caster's, which is exact: each
-- pays from their own pool and the mana abilities of what they control, so
-- neither payment can spend what the other's needs, and paying more of the
-- generic only makes the caster's residual easier.
--
-- One residual where nothing confines X, the helper with the most mana being the
-- best placed; otherwise one for each helper and each most of the confined X
-- they could pay, since the mana one of them has for it another may not. The
-- most of it is enough: whatever pays X pays the unconfined generic mana too, so
-- X first leaves the caster the easier rest.
--
-- `spell` is asSpellProjected's answer on `gs`, as spellAdjustments takes it.
assistable :: PC.ProjectedCharacteristics -> PaymentSubject.PaymentSubject -> PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> ManaCost.ManaCost -> [ManaCost.ManaCost]
assistable spell subject pid oid gs manaCost
  | not (Map.member Keyword.Type.Assist (PC.keywords spell)) = [manaCost]
  | otherwise =
      let generic = CostAdjustments.Engine.genericIn manaCost
          pays helper symbols = canPaySomeCompletion Map.empty subject ManaSpending.AsProduced helper oid pure (\_ mc -> [(mc, [])]) (Cost.MkCost (Just (ManaCost.MkManaCost symbols)) []) gs
          capacity helper onX = Natural.length (takeWhile (\n -> pays helper (ManaSymbol.Generic n : onX)) [1 .. generic])
          helpers = filter (/= pid) (Game.stillPlaying gs)
          best = Foldable.maximum (0 : fmap (\helper -> capacity helper []) helpers)
          -- Any number of generic mana (`endlessX`), and so all of it: X's
          -- own, unconfined or confined (`confineX`), or the mana beside it.
          endless symbol = case symbol of
            ManaSymbol.Endless ManaSymbol.Variable -> Just (ManaSymbol.Endless (ManaSymbol.Generic 1))
            ManaSymbol.Endless (ManaSymbol.Generic 1) -> Just symbol
            ManaSymbol.Endless (ManaSymbol.ConfinedX _) -> Just symbol
            _ -> Nothing
          unending = Maybe.mapMaybe endless (ManaCost.unwrap manaCost)
          ending = ManaCost.MkManaCost (filter (Maybe.isNothing . endless) (ManaCost.unwrap manaCost))
          endlessly helper = not (Foldable.null unending) && Foldable.all (pays helper . pure) unending
          parts = confinedParts manaCost
          mostOfX helper =
            let payable = filter (\part -> Foldable.null part || pays helper part) parts
                most = Foldable.maximum (0 : fmap Foldable.length payable)
             in filter ((== most) . Foldable.length) payable
          confinedLeft helper = do
            onX <- mostOfX helper
            pure $
              if endlessly helper
                then withoutMana (ManaSymbol.Generic 0) generic (withoutSymbols onX ending)
                else withoutMana (ManaSymbol.Generic 0) (capacity helper onX) (withoutSymbols onX manaCost)
          confines = Foldable.any isConfinedX (ManaCost.unwrap manaCost) || Foldable.any (/= ManaSymbol.Endless (ManaSymbol.Generic 1)) unending
       in if confines
            then manaCost : foldMap confinedLeft helpers
            else
              if Foldable.any endlessly helpers
                then [withoutMana (ManaSymbol.Generic 0) generic ending]
                else [withoutMana (ManaSymbol.Generic 0) best manaCost]

-- CR 702.132a's last sentence: before the caster begins to pay the total cost,
-- the player they chose may pay for any amount of the generic mana in it.
-- Answers the cost that is LEFT for the caster.
--
-- Run at the seam rule 702.132a names and CR 601.2g fixes -- both windows shut,
-- no symbol of the cost spent -- which is where `paySubstituting` already runs CR
-- 702.51b's substitution offer, so this rides that hook
-- (Parun.Engine.Cast.castProposed) rather than opening a seam of its own.
--
-- The BOUND offered is what their pool actually pays, walked up from one rather
-- than named as a ceiling: CR 118.3 governs what a player may pay, and a generic
-- demand any unit serves makes the payable amounts a prefix.
--
-- Where the total holds a confined X (CR 601.2h's "Spend only black mana on X"),
-- which of the generic mana they pay for matters beside how much, so the parts
-- their pool pays are offered as costs instead, nothing first. What of theirs
-- paid X is stored (Object.manaSpentOnX) for `recordXShares` to add to. The
-- scenarios soul-burn/bob-s-black-mana-paid-through-assist-is-black-spent-on-x
-- and its -control prove it.
--
-- CLAMPED, not rejected -- Prompt.ChoosePaidEnergy's posture: rule 702.132a
-- states an amount a player may pay rather than an announcement the cast rests
-- on, so an answer past the bound is enforced down to it.
--
-- CR 118.14's permission is the CASTER's and is not extended here: rule 118.14
-- scopes it to "mana that player spends to cast spells that way", and the
-- assisting player is not casting. CR 609.4b's per-player half IS theirs, so
-- `spendManaAsThough` is read off them.
--
-- The units spent go on CR 400.7d's record of the spell (`recordPayment`), so
-- CR 106.6a's rider on the helper's mana matches the spell it paid for --
-- Parun.CostSpec's "CR 106.6a the Binox bob's Generator Servant helped pay for
-- attacks the turn it arrives" is the proof.
payAssist :: PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> ObjectId.ObjectId -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Cost.Cost Keyword.Type.Keyword)
payAssist helper subject sid cost = case Cost.mana cost of
  Nothing -> pure cost
  Just manaCost -> do
    gs <- State.get
    let asThough = PlayerEffect.spendManaAsThough helper gs
        decider = Decide.deciderFor helper gs
        (available, withheld) = Mana.spendableFor subject manaCost helper gs
        planFor symbols = Mana.plan asThough ManaSpending.AsProduced 0 (ManaCost.MkManaCost symbols) . Mana.Type.MkMana
        amountsBeside onX = takeWhile (\n -> Maybe.isJust (planFor (ManaSymbol.Generic n : onX) available)) [1 .. CostAdjustments.Engine.genericIn manaCost]
        bound = Natural.length (amountsBeside [])
        -- Each part of the generic mana the pool pays: of the confined X, and
        -- how much beside it.
        parts = do
          onX <- filter (\part -> Maybe.isJust (planFor part available)) (confinedParts manaCost)
          amount <- 0 : amountsBeside onX
          pure (onX, amount)
        offer (onX, amount) = untagged (Cost.MkCost (Just (ManaCost.MkManaCost (filter (/= ManaSymbol.Generic 0) [ManaSymbol.Generic amount] <> onX))) [])
        spending symbols units = case planFor symbols units of
          Nothing -> pure (units, [])
          Just (steps, _) -> do
            (Mana.Type.MkMana left, spent) <- Mana.spendChosen helper asThough steps (Mana.Type.MkMana units)
            pure (left, Mana.Type.unwrap spent)
    (onX, amount) <-
      if Foldable.any isConfinedX (ManaCost.unwrap manaCost)
        then case parts of
          first : rest@(_ : _) -> do
            answer <- Game.choose (Prompt.ChooseCost decider helper sid (fmap offer (first : rest)) Seq.empty CostStep.Elsewhere)
            pure (Maybe.fromMaybe first (Foldable.find ((== answer) . offer) parts))
          _ -> pure ([], 0)
        else
          if bound == 0
            then pure ([], 0)
            else fmap ((,) [] . min bound) (Game.choose (Prompt.ChooseAssistAmount decider helper sid bound))
    if Foldable.null onX && amount == 0
      then pure cost
      else do
        (beside, spentOnX) <- spending onX available
        (left, spentBeside) <- spending [ManaSymbol.Generic amount] beside
        State.modify' (Mana.setPool helper (Mana.Type.MkMana (withheld <> left)))
        State.modify' (recordPayment sid (Mana.Type.MkMana (spentOnX <> spentBeside)))
        Monad.unless (Foldable.null onX) $
          State.modify' (\g -> g {GameState.objects = Map.adjust (\o -> o {Object.manaSpentOnX = Just (Mana.Type.MkMana spentOnX)}) sid (GameState.objects g)})
        pure cost {Cost.mana = Just (withoutMana (ManaSymbol.Generic 0) amount (withoutSymbols onX manaCost))}

-- CR 106.12's "tap [a permanent] for mana" -- activate one of its mana
-- abilities, which by CR 602.2b means paying that ability's whole cost and then
-- adding what it yields. CR 605.3b keeps it off the stack, so this is immediate,
-- which is also why the colour choice is made HERE and not by Resolve.
--
-- Monadic because of that choice: a Mountain offers one yield and is never
-- asked, while Birds of Paradise (CR 105.4) and an Urborg'd Mountain (CR
-- 305.6/305.7) offer several. The whole yield lands, so Sol Ring's "{T}: Add
-- {C}{C}" adds two units from one activation; the TAP is the CR 107.5 component
-- of the cost being paid, so Mana Confluence's life is charged with it.
--
-- CR 118.3 GATES the options first, so a tapped permanent adds nothing and
-- Phyrexian Tower with no creature offers only its {C}. Asked here as well as at
-- the offer (Mana.manaSourcesGiven), the two differing: a source is offered on
-- having SOME payable option, and this picks among those.
--
-- The ability's NON-MANA clauses run too (CR 405.6c), through the injected
-- Parun.Types.ManaAbilityPerformer rather than a call into Parun.Engine.Resolve,
-- which sits above this module.
--
-- `pid` is the player activating it (CR 602.1a), who need not control the
-- permanent where the route says any player may (CR 602.1b).
tapForMana :: ManaAbilityPerformer.ManaAbilityPerformer -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game Bool
tapForMana perform pid oid = fmap (\(produced, _, _, _) -> produced) (tapForManaWith perform id (const False) Set.empty Set.empty pid oid)

-- The same activation carrying the abilities already mid-activation (CR
-- 605.3c), which is payManaExcept's one narrowing: the route CHOSEN here joins
-- the set before its cost opens a window of its own, so the recursion cannot
-- revisit that ability -- and the options are filtered by the set too, since a
-- nested window reaching this permanent must not re-offer it. Added here rather
-- than in `payActivation`, which is the only caller and cannot see which route
-- was chosen. CR 605.3a's priority window starts from the empty set, nothing
-- being in flight there.
--
-- `singled` is payManaWindowThen's `picked`, for the window this ability's own cost opens.
--
-- `window` narrows the capacity to the window the activation is made in:
-- `midPayment` inside a payment, the identity at priority (`tapForMana`).
--
-- `refused` is payManaWindow's routes already declined on this window, kept off
-- the choice here as on the offer there; the answer's last part is the route
-- this activation adds to them, empty when it paid. Its second and third are
-- what CR 734.1 reads of the activation's own cost: the nested activations
-- that stand (`payActivation`) and the mana it took from the pool.
tapForManaWith :: ManaAbilityPerformer.ManaAbilityPerformer -> (Mana.Capacity -> Mana.Capacity) -> (ObjectId.ObjectId -> Bool) -> Mana.InFlight -> Mana.InFlight -> PlayerId.PlayerId -> ObjectId.ObjectId -> Game.Type.Game (Bool, ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]), [ManaUnit.ManaUnit], Mana.InFlight)
tapForManaWith perform window singled inFlight refused activator oid = do
  gs <- State.get
  -- Every route of this permanent, off the offer's own list
  -- (Production.manaRoutesOfGiven), which is what a source with no route left to
  -- choose answers as refused. A FENCE: the offer and the filter below agree,
  -- so this only keeps payManaWindow's loop finite should they ever not.
  let everyRoute = Set.fromList (fmap (\(_, _, ability, _) -> (oid, ability)) (Production.manaRoutesOfGiven (Just activator) (Projection.project oid gs) oid gs))
  case Game.lookupObject oid gs of
    Nothing -> pure (False, noActivations, [], everyRoute)
    Just _ -> do
      -- CR 109.4a/113.8: the mana ability's controller is the player
      -- activating it -- the permanent's controller, anyone at all for a
      -- route its ability opens to another (CR 602.1b), or
      -- a player an effect lets tap it for mana (Piracy), all through
      -- Mana.routeAccess. That player makes the colour choice and pays the
      -- cost (CR 602.1a).
      --
      -- Not whose POOL the mana lands in, which each AddMana's own reference
      -- names (CR 106.4) and CR 109.5 makes this player only by default:
      -- Yurlok of Scorch Thrash's "Each player adds {B}{R}{G}" fills the whole
      -- table's. See the Payment.Paid branch below.
      let controller = activator
          -- ONE gather of the player's effects for the grants and for every option
          -- this permanent offers, rather than one per option: `manaActivations`
          -- would take its own, and that walk is the shape #1073 was about.
          effects = PlayerEffect.applying controller gs
          borrowed = PlayerEffect.tapForManaGrants effects gs oid
          access option = Mana.routeAccess (Mana.mayTakeRoute (Projection.controllerOf oid gs == Just activator) activator oid gs) borrowed (ManaOption.cost option) (ManaOption.ability option)
          permitted = Maybe.isJust . access
          capacity = window (manaActivationsGiven effects)
      case filter (\option -> permitted option && not (Mana.inFlightRoute (Set.union inFlight refused) oid (ManaOption.ability option)) && Activations.times (capacity Mana.ForOffer Map.empty controller oid (ManaOption.cost option) (ManaOption.restrictions option) (ManaOption.ability option) gs) > 0) (Production.manaOptionsOf (Just activator) oid gs) of
        [] -> pure (False, noActivations, [], everyRoute)
        first : rest -> do
          -- CR 106.3 / 608.2d: the activator picks the route and the mana for
          -- their OWN pool (@Relative You@). A share under any other reference
          -- is its recipient's to pick as it is added (`pickShare` below), so routes differing only
          -- there are one choice here -- Spectral Searchlight's five colours
          -- are one route until "that player" is known.
          let ownPart option = option {ManaOption.yield = Map.filterWithKey (\ref _ -> ref == you) (ManaOption.yield option), ManaOption.steps = fmap (fmap (Map.filterWithKey (\ref _ -> ref == you))) (ManaOption.steps option)}
              you = PlayerRef.Relative PlayerRelation.You
          -- A color somebody else is to choose is no choice of theirs, so it
          -- is one route too (Production.undecided).
          chosen <- chooseManaYield controller oid (distinctOn ownPart (fmap Production.undecided (first :| rest))) gs
          let alike = filter (\option -> ownPart (Production.undecided option) == ownPart chosen) (first : rest)
          -- CR 601.2f, reached by CR 602.2b: what is paid is the TOTAL, and the
          -- gate above measured that same total through `capacity`. Off ONE
          -- gather (`manaActivationAdjustments`), so the offer and the payment
          -- cannot read different reducers -- Cast.castSpell's and
          -- Activate.activateAbility's arrangement, on the path CR 605.3b leaves
          -- them no stack window in.
          --
          -- `gs` is still current: chooseManaYield only prompts.
          let gathered = manaActivationAdjustments (ManaOption.ability chosen) controller oid gs
              printedX = hasVariable (ManaOption.cost chosen)
              payableOf cost x = Activations.times (capacity Mana.ForOffer Map.empty controller oid (substituteX x cost) (ManaOption.restrictions chosen) (ManaOption.ability chosen) gs) > 0
          -- CR 601.2b through CR 602.2b: the activation cost's {X} is announced
          -- first, bounded by what the gate above measures (Prompt.ChooseX), and
          -- bound under Binding.variableX for the yield's price below: Wizard's
          -- Rockets' "{X}, {T}, Sacrifice this artifact: Add X mana"
          -- (data/scenarios/mana/cr-106-1a-601-2b-wizard-s-rockets-adds-x-mana-in-any-combination-of-colors.json).
          -- An X the board cannot pay loses the activation at the payment,
          -- Activate.activateAbility's posture.
          -- A withdrawal loses the activation as an unpaid cost does.
          xAnswer <- if printedX then Game.choose (Prompt.ChooseX (Decide.deciderFor controller gs) controller oid Binding.variableX 0 (greatestPayableX 0 Nothing payableOf (ManaOption.cost chosen))) else pure (XDecision.Announces 0)
          case xAnswer of
            XDecision.Withdraws -> pure (False, noActivations, [], Set.singleton (oid, ManaOption.ability chosen))
            XDecision.Announces x -> do
              let printed = substituteX x (ManaOption.cost chosen)
                  withComponents = plusComponents gathered printed
                  narrowing = announcing (ManaOption.cost chosen) ManaNarrowing.none
              -- CR 118.13a: a mana ability is an activated ability (CR 605.1a) and
              -- CR 602.2b sends its activation cost through CR 601.2b, so a symbol
              -- payable in several ways is announced as the ability is activated
              -- rather than left to the payment. BEFORE announceReductions, which is
              -- CR 601.2f -- Cast.castSpell's and Activate.activateAbility's order,
              -- and rule 601.2b's own. Mystic Gate's "{W/U}, {T}" is what observes it
              -- (scenario mana/cr-118-13a-the-player-announces-the-w-u-in-a-mana-ability-s-own-activation-cost).
              --
              -- The Phyrexian life record is DISCARDED, Activate's reason: rule
              -- 702.150a reads what the player who CAST a spell announced.
              (announcedCost, _, _) <- announce (PaymentSubject.Activating oid AbilityKind.ManaAbility (ActivatedAbility.name =<< ManaOption.ability chosen) Nothing narrowing) ManaSpending.AsProduced controller oid (totalManas gathered) withComponents
              -- CR 118.7e's half of each hybrid symbol in a reduction, and CR
              -- 601.2f's order of several reductions -- both the payer's, and both
              -- elided by announceReductions wherever the answers cannot differ,
              -- which is every board `data/cards/` can build today.
              announced <- announceReductions controller oid gs announcedCost gathered
              (outcome, nested, nestedSpent) <- payActivation perform singled (Set.insert (oid, ManaOption.ability chosen) inFlight) controller oid (ActivatedAbility.name =<< ManaOption.ability chosen) narrowing (addedPast printed) (totalWith announced announcedCost)
              case outcome of
                Payment.Unpaid -> pure (False, nested, [], Set.singleton (oid, ManaOption.ability chosen))
                Payment.Paid paidSlots -> do
                  -- CR 601.2h / 608.2h: the yield is priced again with the slots
                  -- the payment bound, since an offer cannot know which artifact
                  -- Priest of Yawgmoth's cost will sacrifice (Parun.ManaSpec's Priest
                  -- of Yawgmoth group). Every pair whose offer the activator picked
                  -- among is a candidate, so a colour choice the offer collapsed is
                  -- asked now -- Food Chain's colour (Parun.ManaSpec's Food Chain
                  -- group) -- and a yield the slots leave unchanged asks nothing.
                  -- It is priced on gsPaid, the board the payment LEFT, where CR
                  -- 605.3b resolves the ability (Production.manaRepricingsGiven):
                  -- a Nyxbloom Ancient sacrificed to the cost triples nothing, and
                  -- Doubling Cube's {3} paid from the pool shrinks what it doubles.
                  -- A color another player's replacement effect gives them to choose
                  -- is asked here too (settleManaYield). The slots' amounts reach CR
                  -- 405.6c's other effects through the clause fold below.
                  --
                  -- Unprinted: the objects they name reaching those effects, which
                  -- run with none of them. Parun.AbilitySlotLintSpec's "CR 405.6c no
                  -- card writes a mana ability whose other effects read an object
                  -- its cost paid" keeps that read out of card data.
                  gsPaid <- State.get
                  let paid = if printedX then Map.insert Binding.variableX (Binding.toAmount x) paidSlots else paidSlots
                      pricedAlike = fmap snd (filter (\(offered, _) -> Foldable.elem offered alike) (Production.manaRepricingsGiven Production.Activating (Just activator) paid (Just gsPaid) Map.empty oid gs))
                  pricedChosen <- case pricedAlike of
                    route : routes -> settleManaYield ownPart controller oid (route :| routes) gsPaid
                    [] -> pure chosen
                  let pricedShares = filter (\option -> ownPart option == ownPart pricedChosen) pricedAlike
                  -- CR 608.2c: the clauses in printed order, each decided as it is
                  -- reached, on the board the cost and the earlier clauses left --
                  -- Hickory Woodlot's "if there are no depletion counters" reads the
                  -- counter its own cost removed (data/scenarios/mana/cr-608-2c-the-sacrifice-reads-the-counter-its-own-cost-removed.json). The source stands in for the ability object CR 605.3b
                  -- leaves uncreated, and CR 608.2h's last-known information answers
                  -- for a source the cost sacrificed.
                  --
                  -- A clause that happens adds its share of the yield, then runs the
                  -- other effects printed after it -- CR 405.6c's "the mana is
                  -- produced and the other effect happens immediately", HERE, inside
                  -- the window this activation was made in. Ancient Tomb's 2 damage
                  -- is charged before the rest of the payment can spend the mana it
                  -- just made (Parun.ManaSpec's Ancient Tomb group). The performer runs them;
                  -- Parun.Engine.Resolve.Effect.performManaAbility is where the source
                  -- stands in for the ability object.
                  --
                  -- CR 106.4: each share goes to the players its own reference
                  -- names, resolved through Mana.recipientsOf -- the same function
                  -- Mana.manaSuppliesGiven keeps the payer's share by, so the offer
                  -- and the payment cannot disagree about whose pool a route fills.
                  -- Yurlok of Scorch Thrash is the printing that observes it, and
                  -- data/scenarios/mana/cr-106-4-a-mana-ability-s-named-recipient-may-spend-what-it-adds-mid-payment.json proves it. ORDER across
                  -- recipients is unobservable: a pool is a multiset
                  -- (Parun.Types.Mana) and CR 101.4's ordering rule is about CHOICES,
                  -- of which the addition itself makes none.
                  --
                  -- A clause offers mana only where its "if" held at the OFFER, so one
                  -- whose "if" only the cost makes true adds none. MTGJSON's dump of
                  -- 2026-08-23 prints no such clause (mana-ability lines matching
                  -- "Add ... . If ... add", every hit an "instead" whose "if" no cost
                  -- of its own touches); a land whose cost removes the counter its
                  -- "instead" reads would refute this.
                  --
                  -- CR 118.12 after the "if", Parun.Types.Clause's printed order:
                  -- Rhystic Cave's "unless any player pays {1}" is offered to the
                  -- table by the performer, the source standing in for the ability
                  -- object here too, and a clause whose gate says no adds no mana.
                  --
                  -- CR 608.2c / 608.2d inside a clause: the effects printed BEFORE its
                  -- first addition run first, and the slots they bind are what the
                  -- addition's recipient reads -- Valleymaker's "Choose a player.
                  -- That player adds {G}{G}{G}" (scenario mana/cr-608-2c-the-player-chosen-as-the-mana-ability-resolves-is-the-one-who-adds-its-mana).
                  -- The slots are threaded through the performer, CR 605.3b leaving
                  -- no ability object to hold them. A share under any reference but
                  -- @Relative You@ is then picked by each RECIPIENT among the routes
                  -- alike in the activator's own part: Spectral Searchlight's "any
                  -- color they choose" (data/scenarios/mana/cr-608-2d-the-chosen-player-picks-the-colour-of-the-mana-they-add.json).
                  let shareAt i ref option = Map.lookup ref . snd =<< Maybe.listToMaybe (drop i (ManaOption.steps option))
                      pickShare shares i ref recipient mana = case ListUtils.nubOrdOn (shareAt i ref) shares of
                        representative : more@(_ : _) | ref /= you -> do
                          gsNow <- State.get
                          picked <- chooseManaYield recipient oid (representative :| more) gsNow
                          pure (maybe (Production.unitsOf mana) Production.unitsOf (shareAt i ref picked))
                        _ -> pure (Production.unitsOf mana)
                      happens clause = do
                        gsNow <- State.get
                        let context = Projection.sourceContext gsNow (Just controller) oid
                        pure (maybe True (Condition.holds (Projection.viewWithLastKnownAnywhere gsNow) context gsNow oid) (Clause.condition clause))
                      gated cIdx answers clause = case Clause.payGate clause of
                        Nothing -> pure (True, answers)
                        Just gate -> ManaAbilityPerformer.payGate perform oid controller cIdx gate answers
                      -- CR 613.1f: the ability's name, which is how its effects
                      -- read the card it was acquired from (CR 605.3b leaves no
                      -- ability object to carry it).
                      reader = ActivatedAbility.name =<< ManaOption.ability chosen
                      -- CR 608.2c: a count reading what the ability's own earlier
                      -- effects bound or settled is read once they have run: Sacellum
                      -- Godspeaker's "for each card revealed this way"
                      -- (data/scenarios/sacellum-godspeaker-*), the counters on
                      -- Empowered Autogenerator (data/scenarios/mana's
                      -- cr-616-1-*-empowered-autogenerator-*). Once they do
                      -- either, the chosen route is priced again with those slots
                      -- beside the cost's, on the board they left, which holds the
                      -- reveal Count.findableAfterMove reads. The share picked at the
                      -- offer stands where it is still one of them; otherwise shares
                      -- differing in the activator's own part are a CR 608.2d choice,
                      -- asked now.
                      repriced i bound bound1 settled offeredShare gsNow
                        | bound1 == bound && not settled = pure (offeredShare, pricedShares)
                        | otherwise =
                            let slotted = Map.union paid (fmap Binding.paidRecipients bound1)
                                shareOf option = maybe Map.empty snd (Maybe.listToMaybe (drop i (ManaOption.steps option)))
                                ownAt = Map.filterWithKey (\ref _ -> ref == you) . shareOf
                                candidates = filter (\option -> ManaOption.ability option == ManaOption.ability pricedChosen) (fmap snd (Production.manaRepricingsGiven Production.Resolving (Just activator) slotted Nothing Map.empty oid gsNow))
                                standing = filter (\option -> ownAt option == Map.filterWithKey (\ref _ -> ref == you) offeredShare) candidates
                                settle picked = (shareOf picked, filter (\option -> ownAt option == ownAt picked) candidates)
                             in case (standing, candidates) of
                                  (picked : _, _) -> pure (settle picked)
                                  ([], []) -> pure (offeredShare, pricedShares)
                                  ([], route : routes) -> settle <$> settleManaYield ownAt controller oid (route :| routes) gsNow
                      step (answers, bound, filled, made) (cIdx, (i, (clause, offeredShare))) = do
                        holds <- happens clause
                        (admitted, answers2) <- if holds then gated cIdx answers clause else pure (False, answers)
                        if not admitted
                          then pure (answers2, bound, filled, made)
                          else do
                            let (leading, trailing) = List.break (Maybe.isJust . ManaAbility.manaProduced) (Foldable.toList (Clause.effects clause))
                                followed = Foldable.concatMap (Foldable.toList . Clause.effects . fst) (take i (ManaOption.steps pricedChosen)) <> leading
                            bound1 <- ManaAbilityPerformer.effects perform oid reader controller bound leading
                            gsNow <- State.get
                            (share, sharesNow) <- repriced i bound bound1 (Foldable.any (Maybe.isJust . ManaAbility.settles) followed) offeredShare gsNow
                            let chosenPlayers = Map.filter (not . Set.null) (fmap (Set.fromList . Maybe.mapMaybe Recipient.playerOf . Set.toList) bound1)
                            parts <- traverse (\(ref, mana) -> traverse (\recipient -> fmap ((,) recipient) (pickShare sharesNow i ref recipient mana)) (Mana.recipientsOf controller chosenPlayers gsNow ref)) (Map.toList share)
                            let shares = Foldable.concat parts
                                -- CR 106.12a's "produced", once per addition whoever's
                                -- pool it reached: the first recipient's pick, or the
                                -- offered share where it reached nobody.
                                produced = Foldable.concat (zipWith (\(_, mana) part -> maybe (Production.unitsOf mana) snd (Maybe.listToMaybe part)) (Map.toList share) parts)
                            -- CR 106.6: mana made under a grant (Piracy) carries the
                            -- grant's restriction, whoever's pool it reaches, as
                            -- Mana.manaSuppliesGiven counted it.
                            let activated = fmap (fmap (fmap (maybe id Mana.restrictUnit (Monad.join (access chosen))))) shares
                            State.modify' (\g -> Foldable.foldl' (\acc (recipient, units) -> Mana.addMana recipient units acc) g activated)
                            -- CR 608.2c: the "that color" the trailing effects read,
                            -- Resolve.Arms.Damage.addMana's write. A clause's shares
                            -- are added as one, so its additions are not told apart:
                            -- Parun.CardSpec keeps a choosing addition alone in its clause.
                            --
                            -- The write ends with the clause, the source's choice put
                            -- back as it stood: "that color" is this ability's own, no
                            -- CR 607.2d choice another ability or a later unit of
                            -- mana (Production.sourceChoicesOf) may read. Proved by
                            -- data/scenarios/mana-source's two Foraging Wickermaw
                            -- scenarios.
                            let choosing = Foldable.any ManaAddition.choosesColor (Maybe.mapMaybe ManaAbility.manaProduced (Foldable.toList (Clause.effects clause)))
                                acquisition = Game.readingAcquisition oid oid gsNow oid
                                standing = Game.choiceWithLastKnown Chosen.Colors acquisition oid gsNow
                            Monad.when choosing $
                              State.modify' (Game.recordChoice Chosen.Colors acquisition (const (Just (Mana.colorsAmong (fmap ManaUnit.manaType (Foldable.concatMap snd shares))))) oid)
                            bound2 <- ManaAbilityPerformer.effects perform oid reader controller bound1 (filter (Maybe.isNothing . ManaAbility.manaProduced) trailing)
                            Monad.when choosing $
                              State.modify' (Game.recordChoice Chosen.Colors acquisition (const standing) oid)
                            pure (answers2, bound2, filled <> shares, made <> produced)
                  -- CR 602.2's history, off `gs`, the board the activation began on:
                  -- a Treasure its own cost sacrificed is still logged as what it was.
                  -- The intrinsic route is logged too; CR 305.6 makes it an activated
                  -- ability all the same. Ahead of the clauses, which resolve after it is
                  -- activated (CR 605.3b): Initiates of the Ebon Hand's
                  -- "has been activated four or more times" counts this one.
                  State.modify' (ActivationRestriction.logActivation gs controller oid (ManaOption.ability chosen) AbilityKind.ManaAbility Set.empty)
                  -- CR 602.2b / 605.3b: the activation, at the same moment and for
                  -- the same reason, with no stack object to name.
                  State.modify' (Event.recordEvent (GameEvent.AbilityActivated (Game.activationPaidFor paidSlots (Game.activationBy AbilityKind.ManaAbility controller Nothing oid (ManaOption.ability chosen)))))
                  -- CR 106.6: the delayed abilities on the mana spent to activate it.
                  State.modify' (armSpentOnAbility controller nestedSpent Nothing)
                  -- CR 107.3a / 608.2h: the other effects read the amounts the cost
                  -- paid, as the yield does -- Springjack Pasture's "You gain X
                  -- life" (data/scenarios/mana/cr-107-3a-405-6c-springjack-pasture-*).
                  -- CR 605.3b leaves no ability object to bind them on, so they are
                  -- published on Scratch.ambientAmounts for the fold's span and
                  -- restored after it, Resolve.runPreventionRider's posture.
                  ambientBefore <- State.gets (Scratch.ambientAmounts . GameState.scratch)
                  let setAmbient amounts = State.modify' (\g -> g {GameState.scratch = (GameState.scratch g) {Scratch.ambientAmounts = amounts}})
                  setAmbient (Map.union (Map.mapMaybe Binding.Type.amount paid) ambientBefore)
                  (_, _, shares, producedUnits) <- Foldable.foldlM step (Map.empty, Map.empty, [], []) (zip (fmap ClauseIndex.MkClauseIndex [0 ..]) (zip [0 :: Int ..] (ManaOption.steps pricedChosen)))
                  setAmbient ambientBefore
                  -- CR 605.1b's "mana being added to a player's mana pool", one event
                  -- per player whose pool this activation filled, and CR 106.12a's
                  -- "produced": what the clauses that happened added, whoever's pool.
                  let added =
                        Map.fromListWith
                          Set.union
                          (fmap (\(recipient, units) -> (recipient, Set.fromList (fmap ManaUnit.manaType units))) (filter (\(_, units) -> not (Foldable.null units)) shares))
                  -- CR 602.5b: record that THIS ability of this permanent has now
                  -- been activated, which is the whole of both counted riders'
                  -- storage (`capacity` above is where they are read on this path).
                  -- CR 605.3b leaves a mana ability no stack object, so this is the
                  -- activation and Activate.activateAbility never sees it -- and
                  -- ActivationRestriction.recordActivation is the writer the two
                  -- roads share, so they cannot disagree about what was spent.
                  --
                  -- Only after Payment.Paid, so a route refused mid-payment leaves no
                  -- record. CR 305.6's intrinsic route has no ability and prints no
                  -- rider, so it can never reach this.
                  case ManaOption.ability chosen of
                    Just spent -> State.modify' (ActivationRestriction.recordActivation oid spent)
                    Nothing -> pure ()
                  -- CR 106.12: this activation "tapped [the permanent] for mana"
                  -- exactly when {T} was in its cost and it produced mana, which is
                  -- what CR 106.12a's condition watches. Recorded LAST, after CR
                  -- 405.6c's other effects, because CR 605.4a puts what it triggers
                  -- immediately after the whole mana ability.
                  --
                  -- The events, not the board: a permanent tapped by {T} is also
                  -- tapped by Icy Manipulator, and Parun.Engine.Event.Core.tap has already
                  -- written GameEvent.BecameTapped for both.
                  -- Every unit produced and not the payer's share: CR 106.12a asks
                  -- whether the activation PRODUCED mana, which it did whoever's
                  -- pool it went to.
                  --
                  -- The snapshot is off `gs`, the board the activation began on, for
                  -- the history's reason above: a land its own cost sacrificed
                  -- (Crystal Vein) was still a land tapped for mana.
                  let tappedForMana =
                        fmap (\snapshot -> GameEvent.TappedForMana (TappedForMana.MkTappedForMana {TappedForMana.permanent = oid, TappedForMana.mana = Set.fromList (fmap ManaUnit.manaType producedUnits), TappedForMana.player = controller, TappedForMana.snapshot = snapshot})) (filter (\_ -> Foldable.elem CostComponent.TapThis (Cost.components (ManaOption.cost chosen)) && not (Foldable.null producedUnits)) (Maybe.maybeToList (Projection.objectSnapshot oid gs)))
                      -- CR 605.1b's other event, whether or not {T} was paid, and
                      -- recorded at the same moment for the same CR 605.4a reason.
                      manaAdded = fmap (\(recipient, types) -> GameEvent.ManaAdded (ManaAdded.MkManaAdded {ManaAdded.player = recipient, ManaAdded.source = oid, ManaAdded.mana = types, ManaAdded.cause = ManaAddedCause.ManaAbility})) (Map.toList added)
                      -- CR 605.3b's own moment: the ability "resolves immediately
                      -- after it is activated", and this line is where that has just
                      -- finished happening. UNCONDITIONAL where the tap event is
                      -- gated on {T} and on a yield -- CR 605.2 keeps an ability that
                      -- produced nothing a mana ability, and it resolved either way.
                      --
                      -- Every unit produced and not the payer's share, TappedForMana's
                      -- reason: "the amount of mana this creature produced" (Tyvar
                      -- the Bellicose) asks what the permanent made, whoever's pool
                      -- CR 106.4 sent it to.
                      manaAbilityResolved = GameEvent.ManaAbilityResolved (ManaAbilityResolved.MkManaAbilityResolved {ManaAbilityResolved.permanent = oid, ManaAbilityResolved.amount = Natural.length producedUnits})
                  applyManaTriggers perform (tappedForMana <> manaAdded <> [manaAbilityResolved])
                  pure (True, nested, nestedSpent, Set.empty)

-- CR 605.4a: record the events one activated mana ability wrote -- CR 106.12a's
-- tap for mana, CR 605.1b's mana being added and CR 605.3b's own resolution --
-- and apply, where they stand,
-- the triggered mana abilities they fired: "a triggered mana ability doesn't go
-- on the stack ... it resolves immediately after the mana ability that
-- triggered it, without waiting for priority".
--
-- Each event carries the mana TYPES it is about, which the "of a specified
-- type" narrowings read -- Gauntlet of Power's "for mana of the chosen color",
-- Caged Sun's "one or more mana of the chosen color". Recorded on the event
-- because nothing else can answer for it afterwards: the mana is a
-- Parun.Types.ManaUnit in a pool carrying no reference to its source.
--
-- The events are recorded whatever they fire, since an ordinary triggered ability
-- watching the same moment is CR 603.3's business and reaches the stack through
-- Parun.Engine.Engine.placePendingTriggers like any other. What this consumes is
-- only the CR 605.1b subset, and that same predicate is what
-- placePendingTriggers uses to refuse them a stack object -- one classifier, two
-- readers, so an ability cannot both resolve here and be placed there.
--
-- Gathered against the events just recorded rather than everything unscanned:
-- a payment taps several permanents in turn (payManaWindow), and the earlier
-- taps' triggers have already been applied here. The watermark is deliberately
-- NOT moved -- it belongs to the CR 117.5 scan, and moving it would swallow the
-- ordinary triggers these same events owe that scan.
--
-- CR 603.4's intervening "if" is applied, Event.reactionTriggers doing it.
--
-- Implementation-defined: where ONE activation fires several triggered mana
-- abilities -- two Wild Growths enchanting one Forest, or a Caged Sun beside a
-- Gauntlet of Power -- they run in gather order. CR 605.4a keeps them off the
-- stack and names no order among several.
--
-- Unprinted: a "triggers only once" rider (Parun.Types.TriggerLimit) on a
-- triggered mana ability, which nothing here spends. Parun.CardSpec's "CR 605.1b
-- no card writes a trigger limit or a mode choice on a triggered mana ability"
-- keeps it out of card data.
applyManaTriggers :: ManaAbilityPerformer.ManaAbilityPerformer -> [GameEvent.GameEvent] -> Game.Type.Game ()
applyManaTriggers perform events = do
  Foldable.traverse_ (State.modify' . Event.recordEvent) events
  gs <- State.get
  let recorded = Foldable.toList (Seq.drop (Seq.length (TurnRegisters.events (GameState.turn gs)) - Foldable.length events) (TurnRegisters.events (GameState.turn gs)))
      isMana p = ManaAbility.isTriggeredManaAbility (fmap (LoggedEvent.event . NonEmpty.head) (PendingTrigger.firedBy p)) (PendingTrigger.ability p)
      watches = ManaAbility.mayBeTriggeredManaAbility . DelayedTrigger.ability
      store = StoredEffects.delayedTriggers (GameState.stored gs)
  -- CR 605.1b holds of a delayed ability too (Molten Tide), so CR 603.7's store
  -- is scanned here, only its entries that could be mana abilities, and a
  -- one-shot entry is spent here rather than by the CR 117.5 gather.
  (delayed, kept) <- Trigger.delayedPending recorded gs {GameState.stored = (GameState.stored gs) {StoredEffects.delayedTriggers = Seq.filter watches store}}
  State.modify' (\g -> g {GameState.stored = (GameState.stored g) {StoredEffects.delayedTriggers = keepSurvivors watches kept store}})
  Foldable.traverse_ (ManaAbilityPerformer.triggered perform) (filter isMana (Event.reactionTriggers recorded gs <> delayed))

-- The store with its `watched` entries cut down to `kept`, an in-order
-- subsequence of them, every other entry where it stood: the arming order is
-- what later passes read (delayedPending).
keepSurvivors :: (DelayedTrigger.DelayedTrigger -> Bool) -> Seq.Seq DelayedTrigger.DelayedTrigger -> Seq.Seq DelayedTrigger.DelayedTrigger -> Seq.Seq DelayedTrigger.DelayedTrigger
keepSurvivors watched kept store = case Seq.viewl store of
  Seq.EmptyL -> Seq.empty
  entry :< rest
    | not (watched entry) -> entry <| keepSurvivors watched kept rest
    | otherwise -> case Seq.viewl kept of
        survivor :< later | survivor == entry -> entry <| keepSurvivors watched later rest
        _ -> keepSurvivors watched kept rest

-- CR 602.2b sends an activation cost through CR 601.2b-i, so a mana ability pays
-- its whole cost. All or nothing, `pay`'s posture and for CR 601.2h's reason,
-- and CR 734.1's question with it: the mana abilities a NESTED window activated
-- are the payer's to keep, and the outer window goes on with them. A part that
-- did what that rule forbids reversing stands (`payKeeping`): the scenario
-- cost/cr-734-1-a-mana-source-sacrificed-into-a-library-stays-there-when-its-own-tap-then-fails
-- proves it. Nothing is
-- written between `before` and the nested window -- the announcement ahead of
-- this only prompts -- so no announcement is undone here.
--
-- MANA FIRST (CR 601.2g), then the components (CR 601.2h), which is what lets
-- Transmogrant Altar's "{B}, {T}, Sacrifice a creature" tap the one creature for
-- its {B} and then sacrifice that same creature. Paid the other way round the
-- sacrifice takes the only black source off the board before the window opens,
-- and the activation fails on a board the rules say it succeeds on.
--
-- The EMPTY mana part still short-circuits, and CR 601.2g is why as well as
-- speed: the window is conditioned on the total cost including a mana payment,
-- so a cost with none opens none. That is most of `data/cards/`, and this is on
-- the path of every tap for mana.
--
-- The recursion CR 602.2b makes of that window is bounded by the in-flight set
-- `tapForManaWith` added this route to (CR 605.3c), not by the order.
payActivation :: ManaAbilityPerformer.ManaAbilityPerformer -> (ObjectId.ObjectId -> Bool) -> Mana.InFlight -> PlayerId.PlayerId -> ObjectId.ObjectId -> Maybe AbilityName.AbilityName -> ManaNarrowing.ManaNarrowing -> [Bool] -> Cost.Cost Keyword.Type.Keyword -> Game.Type.Game (Payment.Payment, ([ManaActivation.ManaActivation], [ManaSegment.ManaSegment]), [ManaUnit.ManaUnit])
payActivation perform picked inFlight pid oid named narrowing lent cost = do
  before <- State.get
  (paid, windows, symbolLife) <- case Cost.mana cost of
    Just (ManaCost.MkManaCost []) -> pure (True, [], [])
    -- CR 609.4b's clause about an activation reaches this through the subject
    -- (PlayerEffect.spendManaAsThoughFor).
    --
    -- CR 106.6 is a different sentence and answers differently: this is CR 602.2b's
    -- payment, so mana restricted to activations may pay it -- Omen Hawker's {C} into
    -- Chromatic Star's {1} -- and mana restricted to casts may not. `oid` is the
    -- ability's SOURCE, which is what "abilities of artifacts" reads.
    Just manaCost -> do
      let subject = PaymentSubject.Activating oid AbilityKind.ManaAbility named Nothing narrowing
      (windowPaid, _, symbolLife, window) <- Monad.join (payManaWindowThen perform inFlight (\x -> picked x || pickedBy (Set.singleton oid) Map.empty (Cost.components cost) x) Nothing subject ManaSpending.AsProduced pid (Just (oid, \gs -> lifeOwedBy pid oid gs (Cost.components cost))) (\mc -> pure (mc, [])) (const Nothing) manaCost)
      pure (windowPaid, [window], lifeForSymbolsPart pid oid subject symbolLife)
    -- CR 118.6: attempting to pay an unpayable cost is an illegal action.
    Nothing -> pure (False, [], [])
  -- CR 602.2b sends this through CR 601.2h, so the payment is made while the
  -- ability is being ACTIVATED and no resolution is behind it.
  --
  -- No slots, by CR 605.1a rather than by this caller's position: a mana ability
  -- "doesn't require a target", so its announcement binds nothing a criterion
  -- could read.
  --
  -- withoutForbiddenPayments on the board the window left, for the reason
  -- paySubstitutingReadingThen reads it there: Yasharn, Implacable Earth's
  -- reach into a mana ability past manaActivationsOn's gate, which a Dryad
  -- Arbor beside Ashnod's Altar passes. Its scenario under
  -- data/scenarios/yasharn-implacable-earth proves it.
  allowed <- State.gets (\gs -> withoutForbiddenPayments Map.empty (PaymentSubject.Activating oid AbilityKind.ManaAbility named Nothing ManaNarrowing.none) pid oid gs cost)
  (outcome, kept) <- case allowed of
    Just payable | paid -> payingToward pid (PaymentSubject.Activating oid AbilityKind.ManaAbility named Nothing narrowing) (payParts perform PaymentMoment.OutsideResolution Nothing Map.empty pid (symbolLife <> partsOf oid lent (Cost.components payable)))
    _ -> pure (Payment.Unpaid, [])
  let settled = case outcome of
        Payment.Paid _ -> paid
        Payment.Unpaid -> False
  standing <- if settled then pure (Foldable.foldr (spliceActivations . \window -> (ManaWindow.activated window, ManaWindow.segments window)) noActivations windows) else reverseIllegal (windows <> kept) before
  -- `outcome` and not a fresh Paid: the components' bound slots are what the
  -- payment bound, the mana half binding none of its own. `standing` is the
  -- nested activations that stand -- every one of a paid window's, and what
  -- the payer chose to keep of a refused one's -- and the mana is what the
  -- payment took from the pool, which CR 734.1's "unless" clause reads.
  pure (if settled then outcome else Payment.Unpaid, standing, if settled then foldMap (foldMap ManaPayment.units . ManaWindow.payment) windows else [])

-- Which way this source is tapped -- which mana ability, in which mode, and
-- which colour each of that mode's AddMana effects makes -- asked as ONE
-- question because the answer is one activation.
--
-- The COST rides along with the yield (Parun.Types.ManaOption): two of one
-- permanent's mana abilities can add the same mana for different costs, an
-- Urborg'd Mana Confluence adding {B} for {T} and {B} for {T} plus a life, so a
-- yield-only answer names both.
--
-- Elided exactly when the source offers ONE option -- Production.manaOptionsOf has
-- already collapsed routes alike in cost, yield and ability.
--
-- FILTERED, NOT TRUSTED: honouring an option the source does not offer would
-- mint mana out of nothing, or charge the wrong cost for it.
--
-- `pid` is whoever picks: the activator for the route and their own share, and
-- the recipient for a share under any other reference (tapForManaWith's
-- `pickShare`).
chooseManaYield :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaOption.ManaOption -> GameState.GameState -> Game.Type.Game ManaOption.ManaOption
chooseManaYield pid oid candidates gs = case candidates of
  only :| [] -> pure only
  _ -> do
    answer <- Game.choose (Prompt.ChooseManaYield (Decide.deciderFor pid gs) pid oid candidates)
    pure $
      if Foldable.elem answer (NonEmpty.toList candidates)
        then answer
        else NonEmpty.head candidates

-- CR 608.2d / 109.5: which of these priced routes a resolving mana ability
-- takes, told apart by `part`: the activator's pick among the ones they can tell
-- apart, then, where a replacement gives its color to another player
-- (ManaOption.chooser), that player's among the colors. Bob's Pulse of Llanowar
-- under alice's Piracy is the scenario
-- cr-105-4-pulse-of-llanowar-s-controller-chooses-the-color-another-player-taps-for.
settleManaYield :: (Ord a) => (ManaOption.ManaOption -> a) -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaOption.ManaOption -> GameState.GameState -> Game.Type.Game ManaOption.ManaOption
settleManaYield part activator oid options gs = do
  route <- chooseManaYield activator oid (distinctOn part (fmap Production.undecided options)) gs
  case (ManaOption.chooser route, NonEmpty.filter ((== part route) . part . Production.undecided) options) of
    (Just pid, first : rest) -> chooseManaYield pid oid (distinctOn part (first :| rest)) gs
    _ -> pure route

-- The first of each run of routes `part` cannot tell apart.
distinctOn :: (Ord a) => (ManaOption.ManaOption -> a) -> NonEmpty.NonEmpty ManaOption.ManaOption -> NonEmpty.NonEmpty ManaOption.ManaOption
distinctOn part options = Maybe.fromMaybe options (NonEmpty.nonEmpty (ListUtils.nubOrdOn part (NonEmpty.toList options)))

-- CR 702.174a: the key of the NEXT promise of this gift on the object -- the
-- first instance Parun.Engine.Cast's announcement paid for that has no promise
-- yet, Object.paidCosts being keyed by the instances as announced. So each
-- promise is its own instance's, the Prompt.ChooseOpponent asking it names that
-- instance, and a granter that leaves between CR 601.2b's announcement and this
-- payment (a CR 601.2g mana ability sacrificing it) moves no other instance's
-- payment; the scenario
-- cr-601-2f-the-altar-eats-the-first-host-mid-payment-and-carol-still-gets-the-second-s-gift
-- proves it. The gift is put back as printed (Keyword.printedGift), the key
-- Parun.Engine.Cast files the payment under.
nextPromise :: ObjectId.ObjectId -> Gift.Gift -> GameState.GameState -> PlayerChoice.PlayerChoice
nextPromise oid printed gs =
  let gift = Keyword.printedGift printed
      keyword = Keyword.Type.Gift gift
      promised = foldMap Map.keys (Game.currentChoice Chosen.Players oid gs)
      paid = foldMap (Map.findWithDefault Map.empty keyword . Object.paidCosts) (Game.lookupObject oid gs)
      owed = fmap (\(which, _) -> PlayerChoice.Promised gift which) (filter (\(_, times) -> times > 0) (Map.toAscList paid))
      -- Past every instance the object can have, for a payment no instance is
      -- left to take.
      spare = PlayerChoice.Promised gift (KeywordInstance.Own (Natural.length paid + Natural.length promised + 1))
   in Maybe.fromMaybe spare (Foldable.find (\x -> Foldable.notElem x promised) owed)

-- CR 118.3 asked AGAIN as each component is paid, and not only at the gate: CR
-- 601.2g's window activates mana abilities before any part is paid and CR 601.2h
-- lets the payer order the parts, so either can spend what a later part needs --
-- Brittle Effigy's exile of itself ahead of its own {T}, Cadaverous Bloom exiling the
-- Trumpeting Carnosaur whose "discard this card" is still owed, an Aether Hub
-- spending the energy "Pay X {E}" counts. That makes the ORDER
-- unpayable rather than the cost, so `canPay` was right to allow it, and CR
-- 601.2h refuses the payment whole: Unpaid rather than a funnel's silent no-op
-- or floor, which `pay` turns into CR 734.1's reversal of the entire action.
-- Refusing an order is not choosing one for the player. Nothing narrows the
-- window's offer either: CR 605.3a lets a player activate any mana ability at a
-- payment, and refusing the payment afterwards is the rules' own answer.
--
-- ONE guard ahead of every arm, so the gate and the payment ask one question.
-- Parun.CostSpec's Hanweir Battlements, Ashnod's Altar, Brittle Effigy and
-- Trumpeting Carnosaur groups and Parun.ActivateSpec's "CR 601.2h energy an
-- Aether Hub spends mid-payment is not there for Pay X {E}" are the proofs.
--
-- `paidFor` is the stack object the cost is paid for, `pay`'s `announced`, which
-- a cost's reveal is kept for (`revealPaying`).
--
-- CR 609.1: a cost to cast or activate causes nothing (Guerrilla Tactics'
-- ruling of 2004-10-04), so nothing a component moves records a cause, though a
-- life gain in a move's place is the spell's or ability's paid for
-- (`payingToward`). A CR 118.12 cost paid on resolution keeps the resolving
-- spell's or ability's cause (Tamiyo, Collector of Tales' ruling of 2019-05-03;
-- Ajani's Last Stand's of 2018-07-13).
--
-- A fence rather than a proof: no test pays a cost that moves a card inside an effect's scope, such
-- as a sacrificing mana ability activated to pay a resolving pay gate.
payComponent :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> Game.Type.Game Payment.Payment
payComponent perform moment paidFor slots pid oid component = uncausedAt moment $ do
  gs <- State.get
  if canPayComponent slots pid oid component (judgedOn component gs)
    then payPayable perform moment paidFor slots pid oid component
    else pure Payment.Unpaid

-- CR 609.1's cause of what a payment made at this moment moves, `payComponent`'s
-- note.
uncausedAt :: PaymentMoment.PaymentMoment -> Game.Type.Game a -> Game.Type.Game a
uncausedAt moment = case moment of
  PaymentMoment.OutsideResolution -> \body -> do
    paidFor <- State.gets (Scratch.payingFor . GameState.scratch)
    Event.payingFor paidFor body
  PaymentMoment.DuringResolution _ _ -> id

-- CR 601.2h / 602.2b: run `body` as `pid` paying the cost of the spell or
-- ability `subject` names (Event.payingFor), which causes the life changes and
-- draws in it, by Firesong and Sunspeaker's ruling of 2018-04-27; as it stands
-- for a payment made for neither. Around each payment and never a reversal,
-- whose merge wants the scratch as the payment found it (Reversal). See
-- docs/decisions/which-spell-or-ability-causes-a-gain-or-a-draw-a-replacement-substitutes.md.
payingToward :: PlayerId.PlayerId -> PaymentSubject.PaymentSubject -> Game.Type.Game a -> Game.Type.Game a
payingToward pid subject = case subject of
  PaymentSubject.Casting oid _ -> Event.payingFor (Just (Cause.MkCause pid oid Nothing (Just StackObjectKind.Spell)))
  PaymentSubject.Activating source kind _ keyword _ ->
    let stacked = case kind of
          AbilityKind.NonManaAbility -> Just StackObjectKind.ActivatedAbility
          AbilityKind.ManaAbility -> Nothing
     in Event.payingFor (Just (Cause.MkCause pid source (Keyword.familyOf =<< keyword) stacked))
  PaymentSubject.ForNeither _ _ -> id
  PaymentSubject.Unlocking _ -> id
  PaymentSubject.TurningFaceUp {} -> id
  PaymentSubject.Foretelling _ -> id
  PaymentSubject.SettingAside _ _ -> id

-- One printed instruction of a cost: its lone component, or the several a
-- CostComponent.OneInstruction groups, paid as ONE event
-- (docs/decisions/one-verb-of-a-cost-is-one-event.md).
payInstruction :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Type.Keyword) -> Game.Type.Game Payment.Payment
payInstruction perform moment paidFor slots pid oid parts = case parts of
  component :| [] -> payComponent perform moment paidFor slots pid oid component
  component :| more -> uncausedAt moment $ do
    gs <- State.get
    let every = component : more
    if Foldable.all (\part -> canPayComponent slots pid oid part (judgedOn part gs)) every
      then payTogether perform moment paidFor slots pid oid every
      else pure Payment.Unpaid

-- CR 118.1 / 608.2f: several parts of one instruction, every object chosen
-- before any moves, then moved as one event. The payer chooses which object pays
-- which part, in the order printed, and one object pays one part (Angel's
-- Herald's ruling of 2008-10-01); a part naming the source has it from the
-- start. That last is a FENCE where such a part is printed after the choosing
-- one: no scenario makes Sandstone Deadfall a land. An assignment leaving a later part short is Unpaid, `payComponent`'s
-- posture: the scenario
-- cost/cr-601-2h-the-payer-s-choice-decides-whether-one-bayou-and-one-swamp-pay--control
-- proves it.
--
-- Each part binds and links what it would alone.
--
-- Unprinted: parts of more than one verb, or of one `jointAct` doesn't
-- name; Parun.CardSpec's "one instruction of a cost groups two or more parts of
-- one verb" keeps them out of card data.
payTogether :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> [CostComponent.CostComponent Keyword.Type.Keyword] -> Game.Type.Game Payment.Payment
payTogether perform moment paidFor slots pid oid parts = do
  let settle = ManaAbilityPerformer.settle perform
      named = Set.fromList (oid <$ filter ((== Just True) . sourceOnly) parts)
      choosing taken remaining = case remaining of
        [] -> pure (Just [])
        part : rest -> do
          picked <-
            if sourceOnly part == Just True
              then pure (Just (Set.singleton oid))
              else chosenFor moment slots pid oid (\candidate -> Set.notMember candidate taken) part
          case picked of
            Nothing -> pure Nothing
            Just chosen -> fmap (fmap ((part, chosen) :)) (choosing (Set.union taken chosen) rest)
  selection <- choosing named parts
  case (selection, ListUtils.nubOrd (fmap jointAct parts)) of
    (Just picks, [Just act]) -> do
      let members = Foldable.concatMap (Set.toAscList . snd) picks
      case act of
        CausedAct.Sacrifice -> do
          Event.sacrificeAll settle (fmap ((,) pid) members)
          let slotOf part = if Maybe.isNothing (sourceOnly part) then Binding.sacrificedPermanent else Binding.sacrificedBeside
          pure (Foldable.foldr (\(part, chosen) -> mergeBound (Binding.paidObjects (slotOf part) (Set.map Recipient.ToObject chosen))) bindsNothing picks)
        CausedAct.Discard -> discardsBound CardSelection.ByChoice settle pid members
        CausedAct.Exile -> do
          arrived <- Event.changeZonesTogether settle (fmap (\member -> (member, Zone.Exile)) members)
          let became = Map.fromList (zip members arrived)
          bound <- Traversable.for picks $ \(part, chosen) -> exiledFor paidFor pid oid part chosen (Foldable.fold (Map.restrictKeys became chosen))
          pure (Foldable.foldr (\outcome rest -> case outcome of Payment.Unpaid -> Payment.Unpaid; Payment.Paid slotted -> mergeBound slotted rest) bindsNothing bound)
        _ -> pure Payment.Unpaid
    _ -> pure Payment.Unpaid

-- The one verb a part pays with where OneInstruction may group it.
jointAct :: CostComponent.CostComponent keyword -> Maybe CausedAct.CausedAct
jointAct component = case component of
  CostComponent.SacrificeThis -> Just CausedAct.Sacrifice
  CostComponent.Sacrifice _ -> Just CausedAct.Sacrifice
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly _) _ CardSelection.ByChoice Nothing axes) | Set.null axes -> Just CausedAct.Discard
  CostComponent.MoveThisFrom move | MoveThisFrom.destination move == CostDestination.Exile -> Just CausedAct.Exile
  CostComponent.MoveCardsFromGraveyard move | MoveCardsFromGraveyard.destination move == CostDestination.Exile -> Just CausedAct.Exile
  CostComponent.ExilePermanents _ -> Just CausedAct.Exile
  _ -> Nothing

-- What the payer chooses to pay a sacrificing, discarding or exiling part with,
-- out of the candidates `free` leaves, before anything moves: Nothing where the
-- part goes unpaid. The arms of `payPayable` below that move what is chosen here
-- say why each is asked as it is.
chosenFor :: PaymentMoment.PaymentMoment -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> (ObjectId.ObjectId -> Bool) -> CostComponent.CostComponent Keyword.Type.Keyword -> Game.Type.Game (Maybe (Set.Set ObjectId.ObjectId))
chosenFor moment slots pid oid free component = do
  gs <- State.get
  let decider = Decide.deciderFor pid gs
      countOf count pool = case count of
        ObjectCount.Exactly (CostAmount.Fixed n) -> Just n
        ObjectCount.Exactly _ -> Nothing
        ObjectCount.Every -> Just (Natural.length pool)
      -- Elided only when forced: a count of 0, or no more candidates than it.
      picking n pool asked admits
        | n == 0 || Natural.length pool <= n = pure (settled n pool admits (Set.fromList (List.genericTake n pool)))
        | otherwise = fmap (settled n pool admits) asked
      settled n pool admits chosen
        | Set.isSubsetOf chosen (Set.fromList pool) && Natural.length chosen == n && admits (Set.toList chosen) = Just chosen
        | otherwise = Nothing
  case component of
    CostComponent.Sacrifice (Sacrifice.MkSacrifice count criterion axes) -> do
      pool <- fmap (filter free) (offeredFrom (Replacement.sacrificeCandidates (Just pid) slots pid (Just oid) criterion))
      case countOf count pool of
        Nothing -> pure Nothing
        Just n -> picking n pool (Game.choose (Prompt.ChooseSacrifices decider pid oid pool n (earlierPayers moment))) (\chosen -> allApart axes chosen gs)
    CostComponent.ExilePermanents exile -> do
      let pool = filter free (exilePermanentsCandidatesGiven (Snapshot.onDemand gs) slots pid oid exile gs)
          n = ExilePermanents.count exile
      picking n pool (Game.choose (Prompt.ChooseExiles decider pid oid pool n)) (const True)
    CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard count criterion _ scope sharing) -> do
      let every = filter free (exileCandidates slots pid oid scope criterion gs)
      case countOf count every of
        Nothing -> pure Nothing
        Just n -> do
          let pool = sharingAtLeast sharing n every gs
          picking n pool (Game.choose (Prompt.ChooseExilesFromGraveyard decider pid oid pool n)) (\chosen -> sharesOne sharing chosen gs)
    CostComponent.DiscardCards (DiscardCards.MkDiscardCards count criterion how sharing axes) -> do
      pool <- fmap (filter free) (offeredFrom (discardCandidates slots pid oid criterion))
      case countOf count pool of
        Nothing -> pure Nothing
        Just n ->
          let asked = case how of
                CardSelection.ByChoice -> Game.choose (Prompt.ChooseDiscard decider pid pool n (earlierPayers moment))
                CardSelection.AtRandom -> Game.drawDistinct Prompt.RandomObject n pool
           in picking n pool (fmap Set.fromList asked) (\chosen -> sharesOne sharing chosen gs && allApart axes chosen gs)
    _ -> pure Nothing

-- What an exiling part links (`linkPaidExiles`) and binds, `chosen` the ids it
-- took and `arrived` what they became in exile (CR 400.7).
exiledFor :: Maybe ObjectId.ObjectId -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> Set.Set ObjectId.ObjectId -> Seq.Seq ObjectId.ObjectId -> Game.Type.Game Payment.Payment
exiledFor paidFor pid oid component chosen arrived = case component of
  CostComponent.MoveThisFrom _ -> pure (bindExiled arrived)
  _ -> do
    linkPaidExiles pid paidFor oid component (Foldable.toList arrived)
    after <- State.get
    let found = bindFindable Binding.exiledCard after arrived
    pure $ case component of
      CostComponent.ExilePermanents _ -> mergeBound (Binding.paidObjects Binding.exiledPermanent (Set.map Recipient.ToObject chosen)) found
      _ -> found

-- CR 101.4b: what a payment's prompts tell the payer the earlier payers of the
-- same offer took, nobody's at a moment with no offer.
earlierPayers :: PaymentMoment.PaymentMoment -> Seq.Seq (PlayerId.PlayerId, Set.Set ObjectId.ObjectId)
earlierPayers moment = case moment of
  PaymentMoment.OutsideResolution -> Seq.empty
  PaymentMoment.DuringResolution earlier _ -> earlier

-- `payComponent`'s arms, each reached only once CR 118.3 holds.
payPayable :: ManaAbilityPerformer.ManaAbilityPerformer -> PaymentMoment.PaymentMoment -> Maybe ObjectId.ObjectId -> Map.Map SlotName.SlotName (Set.Set Recipient.Recipient) -> PlayerId.PlayerId -> ObjectId.ObjectId -> CostComponent.CostComponent Keyword.Type.Keyword -> Game.Type.Game Payment.Payment
payPayable perform moment paidFor slots pid oid component = case component of
  -- CR 701.26a through tapObject; CR 107.5's "already tapped" is `payComponent`'s
  -- guard.
  CostComponent.TapThis -> do
    tapObject pid oid
    pure bindsNothing
  -- Through Parun.Engine.Event.Propose.untap, the CR 701.26b funnel, exactly as TapThis
  -- above goes through Event.tap -- and rule 701.26b draws no such distinction
  -- between the two. A permanent with a stun counter therefore stays tapped and
  -- sheds a counter (CR 122.1d) when this cost is paid.
  --
  -- The payment is still MADE when CR 122.1d takes the untap, which is the rule
  -- rather than a shortcut: CR 614.6 replaces the EVENT the paying produces, and
  -- CR 601.2h's "partial payments are not allowed" is about what the player
  -- performs, not about what the event turns into. That is a replaced event and
  -- not an unpayable part, so it is `payComponent`'s guard that has to be able
  -- to tell them apart -- CR 122.1d leaves the permanent on the battlefield and tapped,
  -- which `canPayComponent` calls payable.
  CostComponent.UntapThis -> do
    Event.untap oid
    pure bindsNothing
  -- Through Event.exert, the CR 701.43a write CR 508.1g's exert also makes, but
  -- through no CR 701.43d paragraph (CR 607.2h).
  CostComponent.ExertThis -> do
    State.modify' (Event.exert pid Nothing oid)
    pure bindsNothing
  -- Through Event.sacrifice, the CR 701.21 funnel, and never a direct zone poke:
  -- a cost payment is a game event, so dies-triggers, replacement effects and the
  -- turn history all see it. `pid` is the player paying, who for "sacrifice
  -- this" is its controller.
  CostComponent.SacrificeThis -> do
    Event.sacrifice (ManaAbilityPerformer.settle perform) pid oid
    pure (Payment.Paid (Binding.paidObjects Binding.sacrificedBeside (Set.singleton (Recipient.ToObject oid))))
  -- Through Event.changeZone, the CR 400.7 funnel, and never a direct zone poke,
  -- SacrificeThis' call above and for its reason. CR 400.3 is what makes the bare
  -- Zone.Hand right: an object that would go to a hand other than its owner's
  -- goes to its owner's, so the funnel already spells the printed "its owner's".
  CostComponent.ReturnThis -> do
    Event.changeZone (ManaAbilityPerformer.settle perform) oid Zone.Hand
    pure bindsNothing
  -- CR 119.4: the payment is subtracted from the life total. A component a
  -- cost effect adds per target (Terror of the Peaks' `whichTargets`) reached
  -- the gate under SOME aiming only, so for the one CR 601.2c chose
  -- `payComponent`'s guard is the only CR 119.4 check it gets.
  -- The cast-restriction scenario "CR 601.2h a caster without the life to pay
  -- has the cast rewound" is the proof.
  CostComponent.PayLife amount -> paidAnnounced amount $ \n -> do
    paid <- Event.payLife (ManaAbilityPerformer.settle perform) pid n
    pure (Payment.Paid (Binding.setLifePaid paid Map.empty))
  -- PayLife's arm over the live half: `announce` fixes the component first, so
  -- only one joining after it (PayLife's caveat above) is measured here. A FENCE:
  -- no card in `data/cards/` adds a computed life cost that way. Undefined is
  -- Unpaid, `paidAnnounced`'s reading (CR 903.4f).
  CostComponent.PayComputedLife computed -> do
    gs <- State.get
    maybe (pure Payment.Unpaid) (payPayable perform moment paidFor slots pid oid . CostComponent.PayLife . CostAmount.Fixed) (computedLifeOf computed pid oid gs)
  -- CR 701.17a: the top `n` cards of the PAYING player's own library (CR 400.3),
  -- moved to their graveyard. `canPayComponent` above has already refused a cost
  -- milling more than the library holds (CR 701.17b); an InstructionR row resizing
  -- the instruction can still take it past that, which is why the funnel clamps.
  --
  -- Through Event.millFrom, which is CR 614.1a's road as well as CR 400.7's and
  -- records the mill: rule 701.17a makes this a mill wherever it happens, so
  -- Bruvac the Grandiloquent sees a cost's mill exactly as it sees a
  -- resolution's.
  --
  -- Binds Binding.milledCard off what ARRIVED, a card put into a library
  -- included, as Effect.Mill's slot does
  -- (docs/decisions/whether-a-milled-card-hidden-in-a-library-answers.md):
  -- Charmed Pendant's "the milled card".
  --
  -- CR 406.2: an exile instead is no mill, so it goes around that funnel as ONE
  -- move of the top `n`, millFrom's batch. Binds Binding.exiledCard off what
  -- arrived (CR 400.7j), MoveCardsFromHand's exile: Storm Elemental's and
  -- Phyrexian Devourer's "the exiled card". The scenarios under
  -- data/scenarios/cost named for them are the proof.
  CostComponent.MoveTopOfLibrary move
    | MoveTopOfLibrary.destination move == Zone.Graveyard -> do
        arrived <- Event.millFrom (ManaAbilityPerformer.settle perform) pid (MoveTopOfLibrary.count move)
        pure (bindArrivals Binding.milledCard arrived)
    | otherwise -> do
        gs <- State.get
        let cards = List.genericTake (MoveTopOfLibrary.count move) (Game.cardsIn Zone.Library pid gs)
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\card -> (card, MoveTopOfLibrary.destination move)) cards)
        State.gets (\after -> bindFindable Binding.exiledCard after (foldMap Foldable.toList arrived))
  -- CR 121.2a: an instruction to draw one card, Effect.Draw's funnel, so a
  -- replacement of the instruction (Quantum Riddler) sees it and what a draw's
  -- replacement queued is done before the next age counter's draw (CR
  -- 614.11a). One instruction per age counter, not one of N
  -- (docs/decisions/each-age-counters-payment-of-a-cumulative-upkeep-is-its-own-event.md).
  -- Paid even where a replacement takes the draw (Psychic Vortex's ruling of
  -- 2008-04-01), and an empty library's draw loses only by CR 704.5b. Binds no
  -- slot: no card that prints this reads back the card.
  CostComponent.DrawCard -> do
    Event.drawInstruction (ManaAbilityPerformer.settle perform) DrawKind.Other Set.empty pid 1
    pure bindsNothing
  -- CR 701.20a: one Revealed per card, top first. Binds no slot: no card that
  -- prints this reads back what it showed.
  CostComponent.RevealTopOfLibrary n -> do
    gs <- State.get
    Foldable.traverse_ (revealPaying paidFor pid) (List.genericTake n (Game.cardsIn Zone.Library pid gs))
    pure bindsNothing
  -- A Killer Among Us's ruling: the secret choice, shown to every player.
  -- Binds no slot: the reading ability asks ObjectChoices.subtype itself.
  CostComponent.RevealSecretChoice -> do
    gs <- State.get
    case secretChoiceOf pid oid gs of
      Nothing -> pure Payment.Unpaid
      Just secret -> do
        Event.revealSecretChoice (Game.acquisitionOf oid gs) secret
        pure bindsNothing
  -- CR 701.21a: the player chooses which of their permanents dies, so this is a
  -- prompt. Elided only when forced -- exactly as many candidates as the count,
  -- or a count of 0, which an X announced at 0 leaves.
  -- Three payable Mountains and a count of two IS asked: they differ in tap
  -- state, counters and attached auras.
  --
  -- Reject-not-repair: an answer that is not a size-`n` subset of the offered
  -- candidates makes the whole payment Unpaid, which pay's restore turns into a
  -- no-op.
  --
  -- The sacrifices are ONE event on ONE board (Event.sacrificeAll),
  -- MoveCardsFromGraveyard's reason below. Parun.CostSpec's "CR 601.2h Phyrexian
  -- Tribute's two sacrifices grow Vengeful Townsfolk once" proves the event, and
  -- its Anafenza case the board.
  --
  -- Every matching permanent counts the candidates there are, so the elision
  -- above takes them all and asks nothing: CR 701.21a leaves no choice.
  --
  -- Different names (CR 201.2b) are asked of the CHOSEN set, reject-not-repair:
  -- TapPermanents' shared creature type below.
  CostComponent.Sacrifice _ -> do
    picked <- chosenFor moment slots pid oid (const True) component
    case picked of
      Nothing -> pure Payment.Unpaid
      Just chosen -> do
        Event.sacrificeAll (ManaAbilityPerformer.settle perform) (fmap ((,) pid) (Set.toAscList chosen))
        -- CR 608.2h: the permanents are gone by the time anything this cost paid
        -- for resolves, so an effect that reads one ("the sacrificed creature's
        -- power") needs a name for it. One of the components that bind a slot
        -- -- TapPermanents and TapForTotalPower below, and the exiling
        -- components through `bindExiled` and `bindFindable`, among others.
        --
        -- Bound under the id it had on the battlefield, which is the id
        -- Event.changeZone files its last known information under -- the graveyard
        -- incarnation is a different object (CR 400.7) and carries none of it.
        pure (Payment.Paid (Binding.paidObjects Binding.sacrificedPermanent (Set.map Recipient.ToObject chosen)))
  -- CR 702.122a: the payer chooses WHICH permanents to tap and HOW MANY, so this
  -- is a prompt, and unlike Sacrifice above it is NEVER elided -- whether the
  -- answer is forced is a question about subsets rather than a count, and getting
  -- it wrong decides for the player.
  --
  -- Reject-not-repair, Sacrifice's posture. The total is summed over the answer
  -- as given, INCLUDING any negative power: CR 702.122a measures the creatures
  -- that were tapped, not a best case. The tap goes through tapObject, TapThis'
  -- route, so each one is a becomes-tapped event (CR 701.26a).
  --
  -- Binds Binding.tappedForTotalPower, which is CR 702.122b's "crews a Vehicle"
  -- relation: Parun.Engine.Activate reads the slot off this payment and records
  -- GameEvent.Crewed, so Gearshift Ace's crewer-side trigger can find itself
  -- among them. Its own slot and NOT the sibling arm's Binding.tappedPermanent:
  -- see that slot's comment for why one name for both questions would go quiet
  -- on a cost carrying both components.
  --
  -- This component is not crew's alone
  -- (data/cards/synthetic-crewed-battery.json), which is why the binding is
  -- unconditional here and the crew reading is made where the keyword is known
  -- -- CR 702.122d's prohibition is made there too, as the criterion atom
  -- `tapCandidates` above supplies the set for.
  --
  -- The taps are ONE event group, TapPermanents' reason below.
  --
  -- A sacrifice (Phyrexian Dreadnought) is the same choice out of Sacrifice's
  -- pool, the prompt carrying its act so a replay cannot tap what it should
  -- have sacrificed, each power read off the permanent's
  -- projection as it is when chosen. The chosen set is then paid as Sacrifice's arm above
  -- pays exactly that many of them: one event (the 2004-10-04 ruling), bound as
  -- Binding.sacrificedPermanent, never as the crewing set.
  --
  -- Unprinted: what the offer's earlier payers chose (CR 101.4b), which the
  -- prompt does not carry; Parun.EffectLintSpec's "no card offers a
  -- total-power cost to several payers severally" keeps it out of card data.
  CostComponent.TapForTotalPower payload@(TapForTotalPower.MkTapForTotalPower n criterion keyword act) -> do
    gs <- State.get
    let candidates = totalPowerCandidates slots pid oid payload gs
        decider = Decide.deciderFor pid gs
        powers = fmap (\c -> (c, tapPower keyword pid oid c gs)) candidates
    chosen <- Game.choose (Prompt.ChooseForTotalPower decider pid oid act powers n)
    let totalPower = Foldable.sum (fmap (\c -> tapPower keyword pid oid c gs) (Set.toAscList chosen))
    if Set.isSubsetOf chosen (Set.fromList candidates) && totalPower >= toInteger n
      then case act of
        TotalPowerAct.Tap -> do
          Event.simultaneously (Foldable.traverse_ (tapObject pid) (Set.toAscList chosen))
          pure (Payment.Paid (Binding.paidObjects Binding.tappedForTotalPower (Set.map Recipient.ToObject chosen)))
        TotalPowerAct.Sacrifice ->
          payPayable perform moment paidFor slots pid oid (CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed (Natural.length chosen))) (Filter.Type.And [criterion, Filter.Type.Or (fmap Filter.Type.IsObject (Set.toAscList chosen))]) Set.empty))
      else pure Payment.Unpaid
  -- The payer chooses WHICH permanents to tap, so this is a prompt. Sacrifice's
  -- posture rather than TapForTotalPower's: the count is exact, so as many
  -- candidates as the count leaves one legal answer and the prompt is elided,
  -- where a THRESHOLD would have left a choice among subsets. So does an
  -- announced count of 0 (CR 601.2b), a FENCE: no test casts Explosive
  -- Singularity tapping none beside a creature it could tap.
  --
  -- Reject-not-repair, Sacrifice's posture again; the tap goes through tapObject,
  -- TapThis' route.
  --
  -- Binds Binding.tappedPermanent (CR 601.2h): Unerring Sling's "damage equal
  -- to the tapped creature's power" needs a name for what its own cost tapped. Unlike Sacrifice's arm the object
  -- is still on the battlefield, so the read is CR 608.2h's CURRENT information
  -- rather than last known.
  --
  -- The taps are ONE event group, Sacrifice's reason; Parun.CostSpec's "CR 601.2h
  -- Adaptive Gemguard's two tapped Merfolk make one Deeproot Pilgrimage token"
  -- proves it.
  --
  -- A shared value (CR 205.3m) is asked of the CHOSEN set, reject-not-repair: a
  -- set holding none in common is unpaid.
  --
  -- An untap is the same choice, through Event.untap, binding
  -- Binding.untappedPermanent: Benthic Explorers' "that land".
  CostComponent.TapPermanents tap@(TapPermanents.MkTapPermanents amount _ sharing becoming) -> paidAnnounced amount $ \n -> do
    gs <- State.get
    let candidates = turnCandidatesGiven (Snapshot.onDemand gs) slots pid oid tap gs
        turn = case becoming of
          TapState.Tapped -> tapObject pid
          TapState.Untapped -> Event.untap
        decider = Decide.deciderFor pid gs
    chosen <-
      if n == 0 || Natural.length candidates <= n
        then pure (Set.fromList (List.genericTake n candidates))
        else Game.choose (Prompt.ChooseTaps decider pid oid becoming candidates n)
    if Set.isSubsetOf chosen (Set.fromList candidates) && Natural.length chosen == n && sharesOne sharing (Set.toList chosen) gs
      then do
        Event.simultaneously (Foldable.traverse_ turn (Set.toAscList chosen))
        pure (Payment.Paid (Binding.paidObjects (Binding.tapStatePermanent becoming) (Set.map Recipient.ToObject chosen)))
      else pure Payment.Unpaid
  -- CR 118.1 as a cost: the payer chooses WHICH permanents go back, so this is a
  -- prompt. TapPermanents' posture above -- the count is exact, so as many
  -- candidates as the count, or an announced X of 0, leaves one legal answer
  -- and the prompt is elided (data/scenarios/cost's "Infernal Harvest cast for
  -- X 0" proves the latter) -- and reject-not-repair, Sacrifice's.
  --
  -- Through Event.changeZonesTogether, the CR 400.7 funnel's batch door, and
  -- never a direct zone poke: ReturnThis' reason, with CR 400.3 making the bare
  -- Zone.Hand the printed "its owner's". The returns are ONE event on ONE board,
  -- Sacrifice's reason; Parun.CostSpec's "CR 601.2h Gush's two returned Islands draw once for
  -- Synthetic Return Ledger" proves it.
  --
  -- Binds Binding.returnedPermanent, the ids as they were BEFORE the move: CR
  -- 702.49c's ninja reads what the returned creature was attacking, which CR
  -- 608.2h's last known information answers off the old id (CR 400.7).
  CostComponent.ReturnPermanents (ReturnPermanents.MkReturnPermanents amount criterion) -> paidAnnounced amount $ \n -> do
    gs <- State.get
    let candidates = returnCandidates slots pid oid criterion gs
        decider = Decide.deciderFor pid gs
    chosen <-
      if n == 0 || Natural.length candidates <= n
        then pure (Set.fromList (List.genericTake n candidates))
        else Game.choose (Prompt.ChooseReturns decider pid oid candidates n)
    if Set.isSubsetOf chosen (Set.fromList candidates) && Natural.length chosen == n
      then do
        Monad.void (Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\returned -> (returned, Zone.Hand)) (Set.toAscList chosen)))
        pure (Payment.Paid (Binding.paidObjects Binding.returnedPermanent (Set.map Recipient.ToObject chosen)))
      else pure Payment.Unpaid
  -- CR 406.2 as a cost: Food Chain's "Exile a creature you control", or
  -- Nivmagus Elemental's spell, which CR 601.2h via 602.2b exiles before it
  -- can resolve. The payer chooses (CR 118.1), ReturnPermanents' prompt
  -- posture, and the exiles are ONE event, its reason. Binds
  -- Binding.exiledPermanent, the ids as they were BEFORE the move: "the exiled
  -- creature's mana value" is CR 608.2h's last known information of the
  -- permanent. Binds Binding.exiledCard too, the cards they became (CR 400.7j):
  -- Primordial Mist's "that card".
  CostComponent.ExilePermanents _ -> do
    picked <- chosenFor moment slots pid oid (const True) component
    case picked of
      Nothing -> pure Payment.Unpaid
      Just chosen -> do
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\exiled -> (exiled, Zone.Exile)) (Set.toAscList chosen))
        exiledFor paidFor pid oid component chosen (Foldable.fold arrived)
  -- CR 701.3d as a cost: the payer chooses which permanent, asked only between
  -- two or more (Game.chooseAmong), and Event.detach records the
  -- becomes-unattached event. Binds nothing: a division reading it was bound
  -- at the announcement (unattachChoices).
  CostComponent.Unattach criterion -> do
    gs <- State.get
    chosen <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who oid pool Seq.empty Nothing) pid (unattachCandidates slots pid oid criterion gs)
    case chosen of
      Nothing -> pure Payment.Unpaid
      Just subject -> do
        Event.detach subject
        pure (Payment.Paid Map.empty)
  -- CR 701.9b: the discarding player chooses which cards, so this is a prompt.
  -- Elided only when forced -- as many MATCHING cards in hand as the count, which
  -- the criterion decides and not the hand's size: Magmatic Insight beside one
  -- land and three other cards asks nothing.
  --
  -- Reject-not-repair, matching Sacrifice above and deliberately NOT matching the
  -- Discard effect, which completes an undersized answer: a cost may simply go
  -- unpaid, where an effect has no such out. The answer is read as a SET of card
  -- ids and rejected unless that set is exactly `n` cards drawn from `held`, so
  -- the Set `chosenFor` makes of it is what the Sacrifice arm already accepts rather than
  -- the repair it looks like.
  --
  -- CR 701.9a's move goes through Event.discard, so the card gets a CR 400.7
  -- incarnation, Rest in Peace's redirect composes, and the discard is recorded
  -- for a rule 701.9a trigger to read.
  --
  -- The discards are ONE event group, Sacrifice's reason; Parun.CostSpec's "CR
  -- 601.2h Cathartic Reunion's two discards fire Magmakin Artillerist once, for 2"
  -- proves it. discardsBound binds what arrived.
  --
  -- CR 701.9b's random discard asks nobody: Prompt.RandomObject is the draw, one
  -- card at a time, and data/scenarios' coral-helm-discards-the-card-randomness-named
  -- proves it.
  --
  -- A shared name (CR 201.2a) is asked of the chosen cards, TapPermanents'
  -- reject-not-repair: Sphinx of the Chimes's two names are unpaid. Different
  -- names (CR 201.2b) are asked likewise: the scenario
  -- ormos-archive-keeper-refuses-three-cards-two-of-which-share-a-name.
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly _) _ how _ _) -> do
    picked <- chosenFor moment slots pid oid (const True) component
    maybe (pure Payment.Unpaid) (discardsBound how (ManaAbilityPerformer.settle perform) pid . Set.toAscList) picked
  -- Every matching card, Slate of Ancestry's "Discard your hand": nothing is
  -- chosen, so nothing is asked (CR 701.9b's choice has one answer), and the
  -- cards go as ONE event group and are bound, the arm above's reasons.
  CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every criterion _ _ _) -> do
    gs <- State.get
    discardsBound CardSelection.ByChoice (ManaAbilityPerformer.settle perform) pid (discardCandidates slots pid oid criterion gs)
  -- CR 701.9a's move, through the funnel DiscardCards uses above. No prompt: the
  -- cost names this card.
  --
  -- The card is in the GRAVEYARD (or wherever the funnel redirected it) by the
  -- time the ability resolves, which is CR 702.29c's "from whatever zone the card
  -- winds up in after it's cycled".
  --
  -- CR 702.29c's "of a CYCLING ability" is the one thing this site cannot see for
  -- itself, so the cause rides on the component: Keyword.cycling mints rule
  -- 702.29a's discard as ToPayCyclingCost and Keyword.reinforce mints rule
  -- 702.77a's as Ordinary, rule 702.77 never making reinforce a cycling ability.
  -- Parun.ActivateSpec's "CR 702.77a a reinforce discard is not a cycle" proves it.
  --
  -- Binds Binding.discardedCard off what ARRIVED, bindExiled's posture, and only
  -- where CR 400.7j lets the ability find it: in a PUBLIC zone.
  --
  -- CR 107.3e: the X `paidFor` announced rides on the event, which CR 702.29c's
  -- trigger reads (Webstrike Elite's "mana value X").
  -- CR 602.2a has already revealed the card, and CR 701.20a gives that reveal
  -- this one's duration, so paying spends nothing (Keyword.ninjutsu's reading).
  CostComponent.RevealThis -> pure (Payment.Paid Map.empty)
  CostComponent.DiscardThis cause -> do
    announcedX <- State.gets (\g -> paidFor >>= (\x -> Game.lookupObject x g) >>= Binding.amountOf Binding.variableX . Object.bindings)
    arrived <- Event.discardReturning (ManaAbilityPerformer.settle perform) cause announcedX pid oid
    State.gets (\gs -> bindFindable Binding.discardedCard gs arrived)
  -- CR 118.12's hand-to-battlefield cost. The candidates are re-read HERE rather
  -- than carried from `canPayComponent`'s check: CR 118.12 pays as the ability
  -- resolves, and an earlier component of the same cost may have emptied the
  -- hand, so an empty pool at this moment is Unpaid rather than a partial
  -- payment.
  --
  -- Asked only at TWO or more, which is Prompt.ChooseCardInHand's own posture
  -- where Parun.Engine.Resolve gathers the same ref: one candidate leaves one
  -- legal answer and nothing to put to anybody. FILTERED and not trusted (#222),
  -- discardCandidates' reading: an answer naming a card that was never offered
  -- falls back to the first rather than moving it.
  --
  -- Through Event.changeZone, CR 400.7's funnel, so the arrival is an entry like
  -- any other -- CR 614.1c's as-enters replacements run and a CR 603.6a enters
  -- trigger fires. NO controller rider is handed to it, and none is owed: CR
  -- 110.2a gives the permanent to the player who put it there, and this
  -- component reads only the PAYER's own hand (CR 402.3), so the payer is the
  -- owner the default already names.
  CostComponent.PutCardFromHandOntoBattlefield criterion -> do
    gs <- State.get
    picked <- Game.chooseAmong (\decider who -> Prompt.ChooseCardInHand decider who oid) pid (putOntoBattlefieldCandidates slots pid oid criterion gs)
    case picked of
      Nothing -> pure Payment.Unpaid
      Just chosen -> do
        Event.changeZone (ManaAbilityPerformer.settle perform) chosen Zone.Battlefield
        pure bindsNothing
  -- CR 406.2's move out of the hidden hand, PutCardFromHandOntoBattlefield's arm
  -- above with the other destination: the candidates are re-read HERE so an
  -- earlier component of the same cost that emptied the hand leaves this Unpaid,
  -- and asked through Game.chooseAmong.
  --
  -- Through CR 400.7's funnel, so the move is a zone change like any other and a
  -- CR 603.6 leaves-the-hand watcher sees it.
  --
  -- One card is asked as Prompt.ChooseCardInHand, the arm above's prompt; more
  -- are asked at once as Prompt.ChooseExiles, ExilePermanents' elision and
  -- reject-not-repair posture, and exiled as ONE event (Event.changeZonesTogether),
  -- MoveCardsFromGraveyard's reason, which BINDS what arrived under
  -- Binding.exiledCard (CR 400.7j) as that arm does: Jhoira of the Ghitu's "the
  -- exiled card". The scenarios under data/scenarios/cost named for her are the
  -- proof.
  --
  -- Leashling's card goes on top of its owner's library (CR 400.3) instead, and
  -- links nothing. One card, which Parun.Codec.MoveCardsFromHand's fence keeps
  -- it to, leaves CR 401.4 no order to ask. The scenario
  -- cost/leashling-puts-the-chosen-card-on-top-of-the-library is the proof.
  CostComponent.MoveCardsFromHand (MoveCardsFromHand.MkMoveCardsFromHand amount criterion destination) -> paidAnnounced amount $ \n -> do
    gs <- State.get
    let candidates = moveFromHandCandidates slots pid oid criterion gs
        decider = Decide.deciderFor pid gs
    -- A count of 0 (the March cycle announcing none) has the empty set as its
    -- one answer, so nothing is asked.
    chosen <-
      if n == 0
        then pure Set.empty
        else
          if n == 1
            then fmap (maybe Set.empty Set.singleton) (Game.chooseAmong (\asked who -> Prompt.ChooseCardInHand asked who oid) pid candidates)
            else
              if Natural.length candidates <= n
                then pure (Set.fromList candidates)
                else Game.choose (Prompt.ChooseExiles decider pid oid candidates n)
    if Set.isSubsetOf chosen (Set.fromList candidates) && Natural.length chosen == n
      then do
        case destination of
          CostDestination.Exile -> do
            arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\c -> (c, Zone.Exile)) (Set.toAscList chosen))
            linkPaidExiles pid paidFor oid component (foldMap Foldable.toList arrived)
            State.gets (\after -> bindFindable Binding.exiledCard after (foldMap Foldable.toList arrived))
          CostDestination.LibraryTop -> do
            Foldable.for_ chosen (\c -> Event.changeZoneAttaching (ManaAbilityPerformer.settle perform) Nothing Set.empty c Zone.Library LibraryPosition.Top Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty)
            pure bindsNothing
          CostDestination.LibraryBottom -> do
            Monad.void (Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\c -> (c, Zone.Library)) (Set.toAscList chosen)))
            pure bindsNothing
          -- Refused by Parun.Codec.MoveCardsFromHand.
          CostDestination.Hand -> pure Payment.Unpaid
      else pure Payment.Unpaid
  -- CR 701.20a's reveal as a cost, the arm above's pool and prompt with no zone
  -- change at the end of it (CR 701.20b): the candidates are re-read HERE so an
  -- earlier component of the same cost that emptied the hand leaves this Unpaid,
  -- and asked through Game.chooseAmong.
  --
  -- `n` distinct cards, asked one at a time through `pickDistinct`, Behold's
  -- posture below.
  --
  -- Binds Binding.revealedCard, so "the revealed card's mana value" has a name to
  -- read at resolution (Living Destiny); Parun.Engine.Cast folds the payment's slots
  -- onto the spell.
  --
  -- CR 701.20a keeps the cards revealed while the spell or ability is on the stack
  -- (`revealPaying`); the scenarios
  -- cost/cr-701-20a-lasting-reveal-living-destiny-s-revealed-card-stays-revealed-while-it-is-cast
  -- and
  -- cost/cr-701-20a-lasting-reveal-martyr-of-sands-revealed-cards-stay-revealed-while-its-ability-is-on
  -- are the proof.
  --
  -- A shared trait is asked of the chosen cards, DiscardCards' reject-not-repair:
  -- Illuminated Folio's two cards of no common colour are unpaid, the scenario
  -- illuminated-folio-refuses-two-cards-sharing-no-color.
  --
  -- Every card, Sasaya, Orochi Ascendant's "Reveal your hand", is the whole pool,
  -- which `pickDistinct` takes unasked.
  CostComponent.RevealCardsFromHand (CardsFromHand.MkCardsFromHand amount criterion sharing) -> do
    gs <- State.get
    let candidates = revealFromHandCandidates slots pid oid criterion gs
    paidCount amount (Natural.length candidates) $ \n -> do
      picked <- pickDistinct (\decider who -> Prompt.ChooseCardInHand decider who oid) pid candidates n
      case picked of
        Nothing -> pure Payment.Unpaid
        Just chosen | not (sharesOne sharing chosen gs) -> pure Payment.Unpaid
        Just chosen -> do
          Foldable.for_ chosen (revealPaying paidFor pid)
          pure (Payment.Paid (Binding.paidObjects Binding.revealedCard (Set.fromList (fmap Recipient.ToObject chosen))))
  -- CR 701.4a's two-zone choice through `beholdObjects`: this many distinct
  -- objects out of the payer's hand and the permanents they control taken
  -- together, each revealed where it came out of the hand, and kept revealed
  -- while the spell is on the stack (`revealPaying`): the scenario
  -- cost/cr-701-20a-lasting-reveal-caustic-exhale-s-beheld-card-stays-revealed-while-it-is-cast
  -- is the proof.
  --
  -- BINDS the objects under Binding.beheldObject, which is what CR 701.4b's "if a
  -- [quality] was beheld" is read off -- through Quantity.WasBound, which asks
  -- whether the slot is bound and never goes back to the board for the quality.
  -- Osseous Exhale is the card, and the scenario
  -- cr-701-4b-beholding-a-dragon-card-in-hand-gains-the-2-life-too, whose Dragon
  -- is in a hidden zone, is the proof.
  --
  -- Where Behold.chosenType asks, the payer first chooses a type among
  -- `beholdableTypes`, as part of paying (CR 601.2h), written to `oid` as
  -- Event.chooseQuality writes a resolution's, so the criterion's
  -- Filter.HasChosenSubtype and the spell's own read it. The scenarios under
  -- data/scenarios/cost named for Celestial Reunion are the proof.
  CostComponent.Behold behold -> do
    let n = Behold.count behold
        criterion = Behold.whichObjects behold
    Foldable.for_ (Behold.chosenType behold) $ \family -> do
      gs <- State.get
      picked <- Game.chooseAmong (\decider who offered -> Prompt.ChooseSubtype decider who oid family (Just offered)) pid (beholdableTypes slots pid oid behold family gs)
      Foldable.for_ picked $ \subtype -> State.modify' (\g -> Game.recordChoice Chosen.Subtype (Game.acquisitionOf oid g) (const (Just (NonEmpty.singleton (ChosenSubtype.MkChosenSubtype pid subtype)))) oid g)
    beheld <- beholdObjects paidFor (Behold.cardZone behold) slots pid oid n criterion
    pure (maybe Payment.Unpaid (Payment.Paid . Binding.paidObjects Binding.beheldObject . Set.fromList . fmap Recipient.ToObject) beheld)
  -- CR 701.4a's behold of ONE object, `beholdObjects` as the arm above, then CR
  -- 406.2's exile of what was beheld through Event.changeZoneReturning.
  --
  -- LINKS the card CR 400.7 put into exile to `oid`, the spell, which is CR
  -- 607.2q's "cards exiled to pay the cost of the spell"; Event.carryOver hands
  -- the link to the permanent the spell becomes. Parun.CostSpec's Champion of the
  -- Weird group is the proof.
  CostComponent.BeholdAndExile criterion -> do
    beheld <- beholdObjects paidFor Zone.Hand slots pid oid 1 criterion
    case beheld of
      Just [chosen] -> do
        arrived <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) chosen Zone.Exile
        linkPaidExiles pid paidFor oid component (Foldable.toList arrived)
        pure bindsNothing
      _ -> pure Payment.Unpaid
  -- CR 107.14: paying energy removes that many energy counters from the player.
  -- Natural subtraction is PARTIAL, so `left` is guarded; `payComponent`'s guard
  -- has already refused `have < n`, and this keeps the arm total anyway.
  CostComponent.PayEnergy amount -> paidAnnounced amount $ \n -> do
    spendEnergy pid n
    pure bindsNothing
  -- CR 606.4's placement, through Event.putCounters -- CR 122.6's funnel, the
  -- road PutCountersOnThis below takes and for its reason: WHICH
  -- replacements see the counters is settled by the CAUSE, rather than by
  -- which door the placement came in at.
  --
  -- A cost is no effect (Doubling Season's ruling of 2024-11-08), so a loyalty
  -- symbol arrives as CounterCause.ByPayment. That is the whole of the split
  -- Replacement.matchesPutter draws: CR 614.16's effect-grain row (Doubling
  -- Season, "if an EFFECT would put") refuses a ByPayment placement, and CR
  -- 614.1's player-grain row (Vorinclex, Monstrous Raider, "if YOU would put")
  -- takes it, the payer being a player. Parun.PlaneswalkerSpec pins the pair on
  -- one board --
  -- "CR 614.16 Doubling Season does not double a loyalty ability's own cost"
  -- and "CR 614.1 Vorinclex doubles a loyalty ability's own cost" -- against
  -- CR 306.5b's entry counters, which both cards do double.
  --
  -- What the funnel adds over the direct write this used to be: the
  -- GameEvent.CountersPut record a counter-watching trigger reads (the trade
  -- RemoveLoyaltyFromThis below already made for CountersRemoved) and CR
  -- 613.7c's timestamp on the loyalty counters, which the direct write left
  -- stale.
  CostComponent.AddLoyaltyToThis n -> do
    Monad.void (Event.putCounters (CounterCause.ByPayment pid) oid CounterKind.Loyalty n)
    pure bindsNothing
  -- CR 606.4's other half, through Event.removeCounters -- CR 122's removal
  -- funnel, the sibling of the placement funnel above -- so the removal is
  -- recorded as a GameEvent.CountersRemoved a trigger can see (Chandra, Fire
  -- Artisan's "whenever one or more loyalty counters are removed from Chandra",
  -- which her own -7 fires).
  --
  -- This half owes none of the CR 614.16-versus-CR 614.1 argument above: rule
  -- 614.16 is about REPLACING a placement, and Event.removeCounters runs no
  -- replacement loop at all -- its own Haddock gives the reason, that no
  -- ReplacementEffect class pairs with a removal a cost makes.
  -- So the cause the placement above must carry has no analogue here; what this
  -- funnel adds is the record alone.
  --
  -- The funnel saturates, which is the floor a direct write would have had to
  -- apply itself: CR 606.6 has already refused an activation the permanent
  -- cannot pay for, so a saturating removal is unreachable through this door
  -- anyway.
  --
  -- Binds HOW MANY it removed under Binding.loyaltyRemoved: after
  -- combineLoyalty this is CR 606.5's one combined cost, so the amount is what
  -- was paid, an announced X and Carth the Lion's [+1] included.
  CostComponent.RemoveLoyaltyFromThis amount -> paidAnnounced amount $ \n -> do
    Event.removeCounters (Just pid) oid CounterKind.Loyalty n
    pure (Payment.Paid (Map.singleton Binding.loyaltyRemoved (Binding.toAmount n)))
  -- CR 118.1's removal as a cost, through Event.removeCounters -- CR 122's
  -- removal funnel, RemoveLoyaltyFromThis' road above and for its reason: what
  -- the funnel adds is the GameEvent.CountersRemoved record a counter-watching
  -- trigger reads. CR 614.16 does not arise, being about PLACING a counter, so
  -- this arm owes none of AddLoyaltyToThis' argument above.
  --
  -- The funnel saturates, which canPayComponent has already made unreachable
  -- through this door: CR 118.3 refuses an activation the permanent cannot pay
  -- for.
  CostComponent.RemoveCountersFromThis removal -> paidAnnounced (CountersOnThis.count removal) $ \n -> case counterHolder slots oid removal of
    Nothing -> pure Payment.Unpaid
    Just holder -> do
      Event.removeCounters (Just pid) holder (CountersOnThis.kind removal) n
      pure bindsNothing
  -- The same removal aimed at ANOTHER permanent, so the payer chooses which one
  -- and this is a prompt -- elided at exactly one candidate, where the rules
  -- leave nothing to ask. Sacrifice's posture, read over one object rather than
  -- a subset: the count is counters and not permanents, so what forcedness
  -- measures is how many permanents the criterion and CR 118.3 leave.
  --
  -- Reject-not-repair, Sacrifice's posture again: an answer naming something
  -- never offered makes the whole payment Unpaid, which `pay`'s restore turns
  -- into a no-op.
  --
  -- Through Event.removeCounters, CR 122's removal funnel -- the arm above's
  -- road and for its reason, so a counter-watching trigger reads the same
  -- GameEvent.CountersRemoved whichever component spent it. Saturation is
  -- unreachable through this door, `counterRemovalCandidates` having refused
  -- every permanent short of `n`.
  --
  -- Binds HOW MANY it removed under Binding.removedCounters, and not what it
  -- took them off: no printing of this cost goes on to name the permanents.
  --
  -- Spread FROM AMONG several permanents, the payer divides the count instead,
  -- and the prompt is elided where `fillInOrder`'s division is the only one: a
  -- single candidate, or candidates carrying exactly the count between them.
  -- Parun.CostSpec's Novijen Sages group proves the division.
  --
  -- With the count a FLOOR (FromAmongAtLeast), the payer also settles how many,
  -- so the prompt stands even over one candidate and is elided only where the
  -- candidates carry exactly the floor. Parun.CostSpec's Ooze Flux group proves it.
  --
  -- EVERY counter the criterion reaches comes off, so nothing is chosen and the
  -- prompt never arises; none at all binds zero. Hankyu's scenarios prove it.
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents ObjectCount.Every which criterion _ partner) -> do
    gs <- State.get
    let flat = flattenMixed (mixedRemovalCandidates slots pid oid which partner criterion gs)
    Foldable.for_ (Map.toList flat) (\((chosen, kind), taken) -> Event.removeCounters (Just pid) chosen kind taken)
    pure (Payment.Paid (Map.singleton Binding.removedCounters (Binding.toAmount (Foldable.sum flat))))
  CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly amount) which criterion spread partner) -> paidAnnounced amount $ \n -> do
    gs <- State.get
    let decider = Decide.deciderFor pid gs
        removed taken = Payment.Paid (Map.singleton Binding.removedCounters (Binding.toAmount taken))
    case which of
      -- CR 122.1: with no kind named, the payer divides by kind as well, and a
      -- spread FromOne is that division off a single permanent. Parun.CostSpec's
      -- Tayam, Luminous Enigma and Soul Diviner groups prove it.
      WhichCounters.OfAnyKind -> do
        let offered = case spread of
              CounterSpread.FromOne -> Map.filter (\kinds -> Foldable.sum kinds >= n) (mixedRemovalCandidates slots pid oid which partner criterion gs)
              CounterSpread.FromAmong -> mixedRemovalCandidates slots pid oid which partner criterion gs
              CounterSpread.FromAmongAtLeast -> mixedRemovalCandidates slots pid oid which partner criterion gs
              CounterSpread.FromAmongAtMost -> mixedRemovalCandidates slots pid oid which partner criterion gs
        division <- case onlyMixedDivision spread n offered of
          Just only -> pure only
          Nothing -> Game.choose (Prompt.ChooseMixedCounterRemoval decider pid oid spread n offered)
        if dividesMixedRemoval spread n offered division
          then do
            let flat = flattenMixed division
            Foldable.for_ (Map.toList flat) (\((chosen, kind), taken) -> Event.removeCounters (Just pid) chosen kind taken)
            pure (removed (Foldable.sum flat))
          else pure Payment.Unpaid
      WhichCounters.OfKind kind -> do
        let removeDivision division = do
              Foldable.for_ (Map.toList (Map.filter (> 0) division)) (\(chosen, taken) -> Event.removeCounters (Just pid) chosen kind taken)
              pure (removed (Foldable.sum division))
        case spread of
          CounterSpread.FromOne -> case counterRemovalCandidates slots pid oid n which partner criterion gs of
            -- CR 118.3's board, which canPayComponent has already refused, so reaching
            -- it means the counters left between the check and the payment.
            [] -> pure Payment.Unpaid
            candidates@(first : rest) -> do
              chosen <- case rest of
                [] -> pure first
                second : more -> Game.choose (Prompt.ChooseCounterRemoval decider pid oid (first :| (second : more)))
              if Foldable.elem chosen candidates
                then do
                  Event.removeCounters (Just pid) chosen kind n
                  pure (removed n)
                else pure Payment.Unpaid
          CounterSpread.FromAmong -> do
            let offered = spreadRemovalCandidates slots pid oid which partner criterion gs
                carried = Foldable.sum offered
            division <-
              if Map.size offered <= 1 || carried == n
                then pure (fillInOrder n offered)
                else Game.choose (Prompt.ChooseCounterRemovalAmong decider pid oid n offered)
            -- CR 118.3's board again where `carried` falls short, which the division
            -- then cannot add up to.
            if dividesRemoval n offered division
              then removeDivision division
              else pure Payment.Unpaid
          CounterSpread.FromAmongAtLeast -> do
            let offered = spreadRemovalCandidates slots pid oid which partner criterion gs
            division <-
              if Foldable.sum offered == n
                then pure offered
                else Game.choose (Prompt.ChooseCounterRemovalAtLeast decider pid oid n offered)
            -- CR 118.3's board where the candidates fall short of the floor, which
            -- no division then reaches.
            if dividesRemovalAtLeast n offered division
              then removeDivision division
              else pure Payment.Unpaid
          -- Refused by Parun.Codec.CountersFromPermanents, as canPayComponent
          -- refuses it.
          CounterSpread.FromAmongAtMost -> pure Payment.Unpaid
  -- CR 122.6's placement, through the Event.putCounters funnel -- the same call
  -- AddLoyaltyToThis above makes, and for its reason. CR 118.12's endure, paid
  -- as the spell or ability RESOLVES, is a cost all the same; see
  -- docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md.
  -- Doubling Season doubles neither endure's counter nor a planeswalker's +1:
  -- the scenarios "CR 118.12 Doubling Season does not double endure's counter"
  -- and Parun.PlaneswalkerSpec's pair pin it. Yisan, the Wanderer Bard's verse
  -- counter is an activation cost, paid while ACTIVATING (CR 602.2b, 601.2h),
  -- so it goes on before the ability resolves and its effect counts it. CR
  -- 614.1's passive subject -- Hardened Scales -- reaches the placement either
  -- way. Paid whatever the funnel then places.
  CostComponent.PutCountersOnThis placement -> paidAnnounced (CountersOnThis.count placement) $ \n -> case counterHolder slots oid placement of
    Nothing -> pure Payment.Unpaid
    Just holder -> do
      Monad.void (Event.putCounters (CounterCause.ByPayment pid) holder (CountersOnThis.kind placement) n)
      pure bindsNothing
  -- The arm above on the payer, through Event.putPlayerCounters and with the
  -- same cause, so a cost's counters meet the replacements an effect's do.
  CostComponent.PutCountersOnPayer placement -> do
    Event.putPlayerCounters [(pid, Map.singleton (CounterCause.ByPayment pid) (Map.singleton (CountersOnPayer.kind placement) (CountersOnPayer.count placement)))]
    pure bindsNothing
  -- CR 701.68a's whole procedure, which Parun.Engine.Blight owns. Unpaid on rule
  -- 701.68b's board, which canPayComponent has already refused, so reaching it
  -- means the creature left between the check and the payment.
  --
  -- Paid at both moments -- Soul Immolation's additional cost under CR 601.2h,
  -- Boggart Mischief's "unless you blight 1" under CR 118.12 -- and a cost at
  -- either, so Doubling Season doubles neither and Vorinclex, Monstrous Raider
  -- doubles both.
  CostComponent.Blight (BlightCost.MkBlightCost amount plain) -> paidAnnounced amount $ \n -> do
    blighted <- case plain of
      Nothing -> Blight.blight Nothing Blight.payable (CounterCause.ByPayment pid) oid n
      Just chosen -> Blight.blight (Just (ChosenCounters.kind chosen)) (\payer g -> plainCounterPool (Snapshot.onDemand g) slots oid chosen payer g) (CounterCause.ByPayment pid) oid n
    -- The creature chosen is DISCARDED here, where the effect arm binds it: CR
    -- 701.68c's "blighted creature" is read by a later clause of the same
    -- resolution, and a cost is paid before there is one. The AMOUNT is bound
    -- under Binding.blightCost, Waterbend's arm below's reason: it is what "if
    -- this spell's additional cost was paid" reads (Quantity.WasBound).
    -- The scenario cinder-strike-deals-4-damage-when-its-blight-was-paid is the
    -- proof.
    -- A plain counter cost binds nothing, since no blight was paid (CR
    -- 701.68a); kept as the rule states it, with no printing to observe it.
    pure $ case blighted of
      Nothing -> Payment.Unpaid
      Just _
        | Maybe.isNothing plain -> Payment.Paid (Map.singleton Binding.blightCost (Binding.toAmount n))
        | otherwise -> bindsNothing
  -- CR 701.61a's whole procedure, which Parun.Engine.Forage owns -- the Blight arm
  -- above's shape. Unpaid on the board CR 118.3 refuses, which canPayComponent
  -- has already checked, so reaching it means the graveyard or the Food went away
  -- between the check and the payment.
  --
  -- The Food is bound for an activation's record alone (Game.activationPaidFor),
  -- and the cards exiled not at all: no printing names either afterwards.
  CostComponent.Forage foods -> do
    admitted <- State.gets (admitsFood pid oid foods)
    did <- Forage.forage (ManaAbilityPerformer.settle perform) admitted pid oid
    pure (maybe Payment.Unpaid (maybe bindsNothing (Payment.Paid . Binding.paidObjects Binding.sacrificedBeside . Set.singleton . Recipient.ToObject)) did)
  -- CR 705.1's flip as a payment, through Event.flipTogether so a cost's coin
  -- is the same CR 705.1 event an effect's coin is -- Karplusan Minotaur's own
  -- two triggers watch the flip its cumulative upkeep pays.
  --
  -- CR 705.2's win/lose kind rather than the face-only kind: the cost names no
  -- face and prints no consequence of its own, so the flip has a caller and the
  -- outcome is the one rule 705.2's fourth and fifth sentences describe.
  --
  -- ALWAYS PAID. The outcome is not a payment condition -- `canPayComponent`
  -- above says why -- and the flip BINDS NOTHING: rule 705.1 names nothing the
  -- rest of the cost or a later clause could read.
  --
  -- Pokey, the Scallywagg's roll instead (CR 614.6) is thrown through the
  -- performer's CR 706 road. The scenario
  -- coin/cr-614-6-pokey-rolls-a-d20-to-pay-karplusan-minotaur-s-cumulative-upkeep
  -- is the proof.
  CostComponent.FlipCoin -> do
    _ <- Event.flipTogether (ManaAbilityPerformer.settle perform) CoinReading.Wins [(pid, [Nothing])]
    pure bindsNothing
  -- CR 706.1's roll as a payment, through the resolver's own CR 706 road, so
  -- every replacement, reroll and modifier reaches it. ALWAYS PAID, whatever the
  -- result, which it binds for the ability to read. The scenario
  -- clay-golem-rolls-its-d8-as-a-cost-and-grows-by-the-result proves both.
  CostComponent.RollDie sides -> do
    result <- Settle.rollDie (ManaAbilityPerformer.settle perform) pid sides
    pure (maybe bindsNothing (Payment.Paid . Map.singleton Binding.rollTotal . Binding.toAmount) result)
  -- CR 702.174a's first ability, paid by naming the opponent the gift is
  -- promised to, through Prompt.ChooseOpponent carrying the promise it records,
  -- so a spell with two gifts has each promise asked apart.
  --
  -- Written to ObjectChoices.players rather than bound as a slot: CR 702.174b's
  -- payoff is a triggered ability of the PERMANENT the spell becomes, and CR
  -- 400.7 clears a spell's bindings on that move where
  -- Parun.Engine.Event.Core.changeZoneAttaching carries this field across it under CR
  -- 400.7d. Parun.Types.PlayerRef's ChosenPlayerOfBound is what reads it back.
  --
  -- ALWAYS PAID where the gate allowed the offer at all: the payer has an
  -- opponent, and naming one spends nothing that could run out.
  CostComponent.ChooseOpponent gift -> do
    gs <- State.get
    let promise = nextPromise oid gift gs
    chosen <- Players.chooseOne pid oid (Just (OpponentPurpose.Records promise)) (Players.offer pid gs PlayerRelation.Opponent)
    case chosen of
      -- Unreachable behind `payComponent`'s guard, which reads the same offer;
      -- defensive, as CR 118.3 would have it.
      Nothing -> pure Payment.Unpaid
      Just opponent -> do
        State.modify' $ \g -> Game.recordChoice Chosen.Players (Game.acquisitionOf oid g) (Just . Map.insert promise opponent . Maybe.fromMaybe Map.empty) oid g
        pure bindsNothing
  -- CR 119.3 / 111.2 / 121.2a: the payer chooses one of `costActors`
  -- (AnyMember), or each of them (EachMember), and each draws the cards as one
  -- instruction, DrawCard's funnel, gains the life through
  -- Event.resolveLifeGain, CR 614.1's funnel for the gain class, so a gain a
  -- replacement resizes is still the payment (CR 118.12's "does" asks what the
  -- payer did), or creates the token through Event.createTokens, under
  -- Event.payingOnResolution since CR 702.24a's "you may pay" is CR 118.12a's
  -- cost and no effect (CR 614.16, Doubling Season;
  -- docs/decisions/whether-a-cost-paid-on-resolution-is-an-effect.md). One chosen player per
  -- component, so a cost `repeated` for each age counter asks again each time
  -- (the rulings of Wall of Shards and Varchild's War-Riders). Unpaid only
  -- where the cost stopped being payable since the gate.
  -- data/scenarios/reverent-silence is the proof of EachMember,
  -- data/scenarios/varchilds-war-riders of CreateToken,
  -- data/scenarios/tresserhorns-lord-returned of DrawCards.
  CostComponent.PlayersAct cost -> do
    gs <- State.get
    chosen <- case (costActors slots pid cost gs, PlayersActCost.quantifier cost) of
      (Nothing, _) -> pure Nothing
      (Just able, GroupQuantifier.EachMember) -> pure (Just able)
      (Just able, _) -> fmap (fmap pure) (Players.chooseOne pid oid Nothing able)
    case chosen of
      Nothing -> pure Payment.Unpaid
      Just players -> do
        Foldable.for_ players $ \player -> case PlayersActCost.action cost of
          PlayerCostAction.GainLife amount -> do
            settled <- Event.resolveLifeGain (ManaAbilityPerformer.settle perform) player amount
            Event.gainLifeTotal player settled
          PlayerCostAction.DrawCards n -> Event.drawInstruction (ManaAbilityPerformer.settle perform) DrawKind.Other Set.empty player n
          PlayerCostAction.CreateToken token ->
            Monad.void (Event.payingOnResolution True (Event.Create.createTokens (ManaAbilityPerformer.settle perform) player (NonEmpty.singleton (Keyword.vanillaCreatureToken token, Nothing, 1)) Nothing TapState.Untapped Map.empty Nothing Set.empty))
        pure bindsNothing
  -- CR 106.3 / 106.4: one mana of the type into the payer's pool, its source
  -- the object the cost is on. CR 605.5a: paid while a triggered ability
  -- resolves, which is no mana ability, so the record's cause is Resolution.
  -- data/scenarios/braid-of-fire is the proof. CR 614.1a: the ability adding
  -- it is the payer's, so False Dawn's row retypes it as
  -- Resolve.Arms.Damage.addMana's does.
  CostComponent.AddMana printed -> do
    State.modify' $ \g ->
      let here = Projection.project oid g
          stamped manaType = (Mana.lifeForManaUnit manaType) {ManaUnit.tags = Production.productionTagsGiven here oid g, ManaUnit.producer = Production.producerOf here oid g}
          unit = Replacement.resolutionUnit g pid oid (stamped printed)
          added = ManaAdded.MkManaAdded {ManaAdded.player = pid, ManaAdded.source = oid, ManaAdded.mana = Set.singleton (ManaUnit.manaType unit), ManaAdded.cause = ManaAddedCause.Resolution}
       in Event.recordEvent (GameEvent.ManaAdded added) (Mana.addMana pid [unit] g)
    pure bindsNothing
  -- CR 613.1b: the payer chooses among `criterionPool` and gains control of it
  -- indefinitely, a layer-2 effect from the object the cost is on (CR
  -- 611.2c), through `storeControl`. One permanent per component, so a cost
  -- `repeated` for each age counter asks again; Herald of Leshrac's "you don't
  -- control" takes the last answer out of the pool (its ruling).
  -- data/scenarios/herald-of-leshrac is the proof.
  CostComponent.GainControl criterion -> do
    gs <- State.get
    chosen <- Game.chooseAmong (\decider who pool -> Prompt.ChoosePermanent decider who oid pool Seq.empty Nothing) pid (controllablePoolGiven (Snapshot.onDemand gs) slots pid oid criterion gs)
    case chosen of
      Nothing -> pure Payment.Unpaid
      Just subject -> do
        State.modify' (storeControl oid pid Expiry.Type.Never [subject])
        -- A regression fence: the settle after the payment sickens it too.
        Monad.void Summoning.checkControlContinuity
        pure bindsNothing
  -- CR 601.2h: the payer chooses the quality through Event.chooseQuality as a
  -- resolution's choice is made, written to `oid` under its acquisition.
  -- Event.changeZoneWithCause carries a subtype to the permanent under CR 400.7d. The
  -- scenarios under data/scenarios/cost named for Caller of the Hunt and Liquid
  -- Fire are the proof. ALWAYS PAID, a choice spending nothing that could run
  -- out.
  CostComponent.ChooseQuality quality -> do
    gs <- State.get
    Event.announce pid oid =<< Event.chooseQuality quality pid Nothing (Game.acquisitionOf oid gs) oid
    pure bindsNothing
  -- NOTHING TO PAY. Rule 701.67a's waterbend cost is the mana this component
  -- scopes, and that mana is in the cost's own mana part, paid by `payMana`
  -- like every other symbol; what the component states is the licence to
  -- substitute taps for it, which `announceSubstitutions` has already
  -- cashed into a TapPermanents component of its own by the time any component
  -- is paid.
  --
  -- CR 701.67c's trigger is written from here all the same, "regardless of how
  -- they paid that cost": this arm is the one place a waterbend cost is reached
  -- whether the generic mana went out as mana or as rule 701.67a's taps, since
  -- the substitution `announceSubstitutions` cashed is a TapPermanents component
  -- that says nothing about which licence bought it.
  --
  -- Binds the amount under Binding.waterbendCost for the same reason: it is
  -- what "if this spell's additional cost was paid" reads (Quantity.WasBound).
  CostComponent.Waterbend amount -> paidAnnounced amount $ \n -> do
    State.modify' (Event.recordEvent (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.Waterbend pid)))
    pure (Payment.Paid (Map.singleton Binding.waterbendCost (Binding.toAmount n)))
  -- CR 701.67c's event, Waterbend's reason, and NO record: this waterbend is
  -- CR 118.9's alternative cost, so "if this spell's additional cost was paid"
  -- must not read it. Parun.CostSpec's "CR 118.8b Spirit Water Revival cast
  -- through Hama without its {6} draws two" is the proof.
  CostComponent.WaterbendInstead _ -> do
    State.modify' (Event.recordEvent (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.Waterbend pid)))
    pure bindsNothing
  -- NOTHING TO PAY, Waterbend's reason: a licence `announceSubstitutions` has
  -- already cashed into a TapPermanents component. No rule gives it an event.
  CostComponent.TapInsteadOfMana _ -> pure bindsNothing
  CostComponent.VariableAtLeast _ -> pure bindsNothing
  CostComponent.OneInstruction _ -> pure bindsNothing
  CostComponent.PayManaCostOf _ -> pure bindsNothing
  -- CR 406.2's move, or CR 400.3's to the bottom of its OWNER's library (Daniels,
  -- Temporal Agent, Timestream Navigator), through the Event.changeZone funnel,
  -- so the card gets a CR 400.7 incarnation and anything watching the move sees
  -- it. No prompt: the cost names this card, and one card leaves CR 401.4 nothing
  -- to arrange. Off the battlefield (Brittle Effigy), CR 118.3 is asked again,
  -- SacrificeThis' reason above; Parun.CostSpec's "CR 118.3 the Altar eats the
  -- Executioner before its own exile is paid" is the proof.
  --
  -- The card has LEFT the zone by the time the ability resolves, which is what
  -- makes CR 113.7a load-bearing here -- Loxodon Surveyor's draw resolves off a
  -- source that has already left the graveyard the cost read.
  --
  -- An exile binds Binding.exiledCard, so that a later clause of the same ability
  -- can name the card this payment put into exile -- CR 702.167a's "Return this
  -- card to the battlefield" after craft's "Exile this permanent". The card CR
  -- 400.7 made, not the object that left, which is why the binding is taken off
  -- what arrived; see that slot. The library move binds nothing,
  -- MoveCardsFromGraveyard's LibraryBottom arm.
  CostComponent.MoveThisFrom move -> case MoveThisFrom.destination move of
    CostDestination.Exile -> do
      arrived <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) oid Zone.Exile
      pure (bindExiled arrived)
    CostDestination.LibraryBottom -> do
      _ <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) oid Zone.Library
      pure bindsNothing
    CostDestination.LibraryTop -> do
      _ <- Event.changeZoneAttaching (ManaAbilityPerformer.settle perform) Nothing Set.empty oid Zone.Library LibraryPosition.Top Nothing TapState.Untapped Map.empty Nothing Nothing Facing.FaceUp False False CarryOver.NotCarried False Seq.empty
      pure bindsNothing
    -- Refused by Parun.Codec.MoveThisFrom.
    CostDestination.Hand -> pure Payment.Unpaid
  -- CR 406.2's move again, for CHOSEN cards: the payer picks which, so this is a
  -- prompt. Elided only when forced, Sacrifice's elision.
  --
  -- Gurzigost's cards go to the library's bottom instead, in an order their
  -- owner states, each owner their own (CR 400.3; Jötun Grunt's from another
  -- player's graveyard)
  -- (docs/decisions/who-orders-the-cards-a-cost-puts-on-the-bottom-of-a-library.md):
  -- asked at two or more, answered from the bottom inward and moved in reverse,
  -- Resolve.Common.settleArrivals' order.
  --
  -- Reject-not-repair, Sacrifice's posture verbatim. The candidates are read
  -- ONCE, before the prompt, so the answer is checked against the same list the
  -- player was offered.
  --
  -- The exiles are ONE event on ONE board (Event.changeZonesTogether): paying
  -- CR 601.2h's cost exiles them as a single action (Rakshasa Vizier's ruling,
  -- 2014-09-20), so a "one or more cards" trigger fires once for the lot.
  -- Parun.CostSpec's "CR 601.2h delving three cards fires Rakshasa Vizier once,
  -- for three counters" proves it; ExileMaterials and CollectEvidence below
  -- follow.
  --
  -- LINKS the exiled cards to `oid` (linkPaidExiles), and BINDS them under
  -- Binding.exiledCard (CR 400.7j), Lamplight Phoenix's "return this card".
  --
  -- A count of 0 (Gorex, the Tombshell announcing none) has the empty set as
  -- its one answer, so nothing is asked.
  --
  -- Cards from a single graveyard (Trait.Owner, CR 400.3) are offered from the
  -- graveyards holding enough (`sharingAtLeast`) and asked of the answer,
  -- DiscardCards' shared name: two graveyards mixed are unpaid.
  --
  -- Every matching card counts the candidates there are, so the elision below
  -- takes them all and asks nothing.
  CostComponent.MoveCardsFromGraveyard move -> do
    gs <- State.get
    let destination = MoveCardsFromGraveyard.destination move
    picked <- chosenFor moment slots pid oid (const True) component
    -- Unpaid where Parun.Codec.MoveCardsFromGraveyard's fence keeps a card from
    -- reaching: the top would owe CR 401.4's order, which nothing asks.
    case picked of
      Just chosen | destination /= CostDestination.LibraryTop -> do
        moves <- case destination of
          CostDestination.Exile -> pure (fmap (\c -> (c, Zone.Exile)) (Set.toAscList chosen))
          CostDestination.LibraryBottom -> do
            let ownerOf c = maybe pid Object.owner (Game.lookupObject c gs)
                byOwner = Map.toAscList (Map.fromListWith (flip (<>)) (fmap (\c -> (ownerOf c, [c])) (Set.toAscList chosen)))
            fmap Foldable.concat . Traversable.for byOwner $ \(owner, cards) -> do
              ordered <- case cards of
                batch@(_ : _ : _) -> do
                  asked <- State.get
                  order <- Game.choose (Prompt.ArrangeLibraryArrivals (Decide.deciderFor owner asked) owner LibraryPosition.Bottom batch)
                  pure (Game.permute batch order)
                batch -> pure batch
              pure (fmap (\c -> (c, Zone.Library)) (reverse ordered))
          CostDestination.LibraryTop -> pure []
          CostDestination.Hand -> pure (fmap (\c -> (c, Zone.Hand)) (Set.toAscList chosen))
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) moves
        case destination of
          CostDestination.Exile -> exiledFor paidFor pid oid component chosen (Foldable.fold arrived)
          CostDestination.LibraryBottom -> pure bindsNothing
          CostDestination.LibraryTop -> pure bindsNothing
          CostDestination.Hand -> pure bindsNothing
      _ -> pure Payment.Unpaid
  -- CR 702.167a's [materials]: the arm above over the battlefield and the
  -- graveyard at once, with `materialCandidates` for the pool and
  -- Prompt.ChooseMaterials for the ask. Elided only when forced, and
  -- reject-not-repair, both that arm's posture verbatim.
  --
  -- `orMore` is rule 702.167a's "one or more", which makes the count a MINIMUM:
  -- the size the answer is checked against becomes a floor rather than an
  -- equality, and nothing else moves. The ELISION is the same test under both
  -- readings -- with no more candidates than the count there is exactly one legal
  -- answer either way, the whole pool, so eliding decides nothing for the payer;
  -- with fewer the check below leaves the component Unpaid.
  --
  -- BINDS the materials' exile incarnations under Binding.craftMaterials, which
  -- is CR 702.167c's "the exiled cards used to craft it": the craft ability's
  -- return links them to the permanent it puts onto the battlefield.
  --
  -- `oneEach` is checked of the answer, not the offer: the chosen set must meet
  -- each of its criteria by a different object (`materialsMatch`).
  --
  -- `sharing` is asked of both, MoveCardsFromGraveyard's posture: the offer
  -- leaves out an object too few others share a value with (`sharingAtLeast`),
  -- and the chosen set must hold one in common (`sharesOne`).
  CostComponent.ExileMaterials (ExileMaterials.MkExileMaterials n orMore criterion oneEach sharing) -> do
    gs <- State.get
    let candidates = sharingAtLeast sharing n (materialCandidates slots pid oid criterion gs) gs
        decider = Decide.deciderFor pid gs
        enough chosen = (if orMore then Natural.length chosen >= n else Natural.length chosen == n) && materialsMatch slots pid oid oneEach chosen gs && sharesOne sharing (Set.toList chosen) gs
    chosen <-
      if Natural.length candidates <= n
        then pure (Set.fromList candidates)
        else Game.choose (Prompt.ChooseMaterials decider pid oid candidates n orMore)
    if Set.isSubsetOf chosen (Set.fromList candidates) && enough chosen
      then do
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\c -> (c, Zone.Exile)) (Set.toAscList chosen))
        pure (Payment.Paid (Binding.paidObjects Binding.craftMaterials (Set.fromList (fmap Recipient.ToObject (foldMap Foldable.toList arrived)))))
      else pure Payment.Unpaid
  -- CR 701.59a: a threshold exile (`exileTotalling`) that is the keyword action.
  --
  -- BINDS the exiled cards under Binding.collectedEvidence, which is what CR
  -- 701.59c's linked "if evidence was collected" is read off, through
  -- Quantity.WasBound -- Behold's route above. The scenario
  -- cr-701-59c-vitu-ghazi-inspector-s-enters-ability-reads-the-evidence-its-spell-collected
  -- is the proof. LINKS what arrived to `oid` (linkPaidExiles), Kylox's
  -- Voltstrider's "cards exiled with it".
  CostComponent.CollectEvidence _ (CostAmount.Fixed n) -> do
    exiled <- exileTotalling perform slots pid oid (evidenceExile n)
    case exiled of
      Nothing -> pure Payment.Unpaid
      Just (chosen, arrived) -> do
        linkPaidExiles pid paidFor oid component arrived
        -- Evidence Examiner's "Whenever you collect evidence" reads this.
        State.modify' (Event.recordEvent (GameEvent.PlayerActed (PlayerActed.MkPlayerActed PlayerAction.CollectEvidence pid)))
        pure (Payment.Paid (Binding.paidObjects Binding.collectedEvidence (Set.map Recipient.ToObject chosen)))
  -- An unannounced amount is unpaid, payableAnnounced's fence.
  CostComponent.CollectEvidence {} -> pure Payment.Unpaid
  -- The Fixed arm above with its own filter and tally, and no keyword action (Baron
  -- Helmut Zemo). BINDS what ARRIVED in exile under Binding.totalledExiles,
  -- craftMaterials' reason: "copy those exiled cards" copies the cards in exile.
  CostComponent.ExileCardsTotalling exile -> do
    exiled <- exileTotalling perform slots pid oid exile
    case exiled of
      Nothing -> pure Payment.Unpaid
      Just (_, arrived) -> do
        linkPaidExiles pid paidFor oid component arrived
        pure (Payment.Paid (Binding.paidObjects Binding.totalledExiles (Set.fromList (fmap Recipient.ToObject arrived))))
  -- The arm above at the amount these slots fix (fixComputed). A REGRESSION
  -- FENCE: Cast.castProposed fixes the amount before CR 601.2h pays, per Urgent
  -- Necropsy's ruling, so a payment reaching here unfixed has no caller.
  CostComponent.CollectEvidenceOfTargets -> do
    gs <- State.get
    payPayable perform moment paidFor slots pid oid (fixComputed slots gs component)
  -- CR 406.2 with no prompt: CR 404.2's order determines the cards. Unpaid where
  -- the graveyard holds too few matching cards, agreeing with canPayComponent
  -- above. One event, MoveCardsFromGraveyard's reason.
  CostComponent.ExileTopFromGraveyard exile -> do
    gs <- State.get
    case topExileCandidates slots pid oid exile gs of
      Nothing -> pure Payment.Unpaid
      Just candidates -> do
        arrived <- Event.changeZonesTogether (ManaAbilityPerformer.settle perform) (fmap (\c -> (c, Zone.Exile)) candidates)
        linkPaidExiles pid paidFor oid component (foldMap Foldable.toList arrived)
        pure bindsNothing

  -- CR 406.4: the payer picks a card they may look at, or a face-down pile, out
  -- of which a card is drawn at random (Prompt.RandomObject). Elided only at one
  -- option. The draw is over the whole pile, rule 406.4's "from within that
  -- pile", so the drawn card is judged by the criterion afterwards, Target's
  -- drawFromPiles posture: a card it refuses leaves the cost unpaid.
  --
  -- CR 400.3 sends the card to its OWNER's graveyard, which
  -- Event.changeZoneReturning's graveyard is, so Oracle of Dust's "that
  -- player's graveyard" needs no slot.
  --
  -- Binds Binding.graveyardedCard off what ARRIVED, DiscardThis's posture:
  -- Jester's Scepter's "that card".
  CostComponent.PutExiledIntoGraveyard criterion -> do
    gs <- State.get
    let candidates = exiledCandidatesGiven (Snapshot.onDemand gs) slots pid oid criterion gs
    picked <- Game.chooseAmong (\decider asked offered -> Prompt.ChoosePile decider asked oid offered Seq.empty) pid (exiledOffer slots pid oid criterion gs)
    drawn <- traverse (Game.drawAmong Prompt.RandomObject . Set.toAscList) picked
    case Monad.join drawn of
      Just card | Foldable.elem card candidates -> do
        arrived <- Event.changeZoneReturning (ManaAbilityPerformer.settle perform) card Zone.Graveyard
        State.gets (\after -> bindFindable Binding.graveyardedCard after arrived)
      _ -> pure Payment.Unpaid

-- CR 107.14: pay this much {E} -- remove that many energy counters from the
-- player, through Event.removePlayerCounters. Every caller has already measured
-- against Game.energyOf, and the floor keeps this total anyway.
--
-- The one writer, so Parun.Engine.Resolve's Effect.PayAny spends through
-- exactly the same edit CostComponent.PayEnergy does.
spendEnergy :: PlayerId.PlayerId -> Natural.Type.Natural -> Game.Type.Game ()
spendEnergy pid n = State.modify' (snd . Event.removePlayerCounters PlayerCounterKind.Energy pid n)
