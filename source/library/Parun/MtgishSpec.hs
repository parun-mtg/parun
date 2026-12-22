{-# LANGUAGE Safe #-}

-- Covers Parun.Mtgish and Parun.Mtgish.Node on small committed mtgish ASTs,
-- each a line of mtgish's data/mtgish.lines.json (MIT) with its card's
-- Oracle text from MTGJSON.
module Parun.MtgishSpec where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Functor as Functor
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Mtgish as Mtgish
import qualified Parun.Mtgish.Node as Node
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Trigger as Oracle.Trigger
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Amass as Amass
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.Count as Count
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForEach as ForEach
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Vanguard as Vanguard
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Mtgish" $ do
  Spec.it s "reads a node's family, constructor and arguments" $ do
    Spec.assertEq s (Right (Node.MkNode "Action" "DrawACard" Nothing)) (Common.parse (Text.pack "{\"_Action\":\"DrawACard\"}") >>= Node.node)
    Spec.assertEq s (Left (Text.pack "_Action:DrawACard")) (Common.parse (Text.pack "{\"_Action\":\"DrawACard\"}") >>= Node.node >>= Node.untranslated :: Either Text.Text ())

  Spec.it s "accepts a translation that renders back to its Oracle text" $ do
    Spec.assertEq s (Right ()) (accepts shock)
    Spec.assertEq s (Right ()) (accepts giantGrowth)

  Spec.it s "rejects a translation whose rendering is not its Oracle text" $ do
    Spec.assertEq s (Left (Text.pack "renders as: Shock deals 2 damage to any target.")) (accepts (fst shock, "Shock deals 3 damage to any target."))

  -- A node not translated rejects the whole card, never only its ability:
  -- Index is nothing but the look at the top of its library it stops at.
  Spec.it s "rejects a card at the first node it does not translate" $ do
    Spec.assertEq s (Left (Text.pack "_Action:LookAtTheTopNumberCardsOfLibrary")) (accepts index)

  -- CR 601.2i: "the second spell cast this turn", every player's casts.
  Spec.it s "reads a target spell's place among the turn's casts" $ do
    Spec.assertEq s (Right ()) (accepts secondGuess)
    Spec.assertEq
      s
      [Just (Filter.Measures (Measures.MkMeasures Measure.CastOrdinal Comparison.Exactly (Operand.Literal 2)))]
      (fmap TargetSlot.filter (spellSlots (translated secondGuess)))

  -- CR 701.17a: "Target player mills two cards."
  Spec.it s "reads milling" $ do
    Spec.assertEq s (Right ()) (accepts millstone)
    Spec.assertEq
      s
      [Quantity.Literal 2]
      ( do
          Effect.Mill m <- activatedEffects (translated millstone)
          pure (Mill.quantity m)
      )

  -- CR 602.5: "Activate only ..." as the ability's restrictions.
  Spec.it s "reads the restrictions on activating an ability" $ do
    Spec.assertEq s (Right ()) (accepts spittingDrake)
    Spec.assertEq s (Right ()) (accepts vampireBats)
    Spec.assertEq s (Right ()) (accepts disruptingScepter)
    Spec.assertEq s [[ActivationRestriction.TimesEachTurn 1]] (fmap ActivatedAbility.restrictions (Face.activatedAbilities (translated spittingDrake)))
    Spec.assertEq s [[ActivationRestriction.TimesEachTurn 2]] (fmap ActivatedAbility.restrictions (Face.activatedAbilities (translated vampireBats)))
    Spec.assertEq s [[ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))]] (fmap ActivatedAbility.restrictions (Face.activatedAbilities (translated disruptingScepter)))

  -- CR 701.23a: a search for a card of a description, revealed and put on
  -- top after the shuffle.
  Spec.it s "reads a search of your library" $ do
    Spec.assertEq s (Right ()) (accepts worldlyTutor)
    Spec.assertEq
      s
      [(Filter.HasCardType CardType.Creature, SearchDestination.RevealThenTop)]
      ( do
          Effect.Search x <- spellEffects (translated worldlyTutor)
          pure (Search.filter x, Search.destination x)
      )

  -- CR 401.7: the find put Nth from the top after the shuffle, as many
  -- cards above it as the ordinal names less one.
  Spec.it s "reads a search put third from the top" $ do
    Spec.assertEq s (Right ()) (accepts longTermPlans)
    Spec.assertEq
      s
      [SearchDestination.Top 2]
      ( do
          Effect.Search x <- spellEffects (translated longTermPlans)
          pure (Search.destination x)
      )

  -- CR 508.1c / 509.1b: rules each permanent of a description follows.
  Spec.it s "reads rules on attacking and blocking" $ do
    Spec.assertEq s (Right ()) (accepts lightOfDay)
    let black = AffectedUnless.MkAffectedUnless (Affected.Matching (Filter.And [Filter.HasColor Color.Black, Filter.HasCardType CardType.Creature])) Nothing Nothing Nothing
    Spec.assertEq s [CombatRestriction.CantAttack black, CombatRestriction.CantBlock black] (Face.combatRestrictions (translated lightOfDay))

  -- CR 303.4b: an Aura's instructions name the creature it enchants.
  Spec.it s "reads the host of an Aura in its instructions" $ do
    Spec.assertEq s (Right ()) (accepts firebreathing)
    Spec.assertEq
      s
      [ObjectRef.EachMatching Filter.IsHostOfSource]
      ( do
          Effect.ModifyTarget m <- activatedEffects (translated firebreathing)
          pure (ModifyTarget.ref m)
      )

  -- CR 601.2f: "Red spells cost {2} more to cast."
  Spec.it s "reads a rule making spells cost more to cast" $ do
    Spec.assertEq s (Right ()) (accepts chill)
    Spec.assertEq
      s
      [(PlayerScope.Related PlayerRelation.AnyPlayer, Filter.HasColor Color.Red, CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 2]))]
      ( do
          a <- Face.playerAbilities (translated chill)
          PlayerEffect.ModifyCost m <- [PlayerStaticAbility.effect a]
          pure (PlayerStaticAbility.scope a, CostModifier.matching m, CostModifier.change m)
      )

  -- CR 701.19a: "Regenerate this creature" is a shield on the source, for
  -- the rest of the turn and used up once.
  Spec.it s "reads regeneration as a shield on the source" $ do
    Spec.assertEq s (Right ()) (accepts drudgeSkeletons)
    Spec.assertEq
      s
      [Nothing]
      ( do
          Effect.Replace r <- activatedEffects (translated drudgeSkeletons)
          Monad.guard (Replace.duration r == Duration.UntilEndOfTurn)
          Monad.guard (Replace.uses r == Uses.Once)
          ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate Seq.Empty)) <- [Replace.effect r]
          pure matching
      )

  -- CR 701.19a / 608.2h: "Regenerate enchanted creature" shields the host the
  -- Aura has as the ability resolves, bound once by a loop, never re-read.
  Spec.it s "reads regeneration of the enchanted creature as a shield on the bound host" $ do
    Spec.assertEq s (Right ()) (accepts regeneration)
    let regenerated = SlotName.MkSlotName (Text.pack "regenerated")
    Spec.assertEq
      s
      [(ObjectRef.EachMatching Filter.IsHostOfSource, [Just (Filter.IsBound regenerated)])]
      ( do
          Effect.ForEach l <- activatedEffects (translated regeneration)
          Monad.guard (ForEach.slot l == regenerated)
          pure
            ( ForEach.ref l,
              do
                Effect.Replace r <- Foldable.toList (ForEach.body l)
                ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate Seq.Empty)) <- [Replace.effect r]
                pure matching
            )
      )

  -- CR 614.1d: "This artifact enters tapped."
  Spec.it s "reads entering tapped as a replacement effect of the source" $ do
    Spec.assertEq s (Right ()) (accepts charcoalDiamond)
    Spec.assertEq s [ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped))] (fmap PrintedReplacement.effect (Face.replacementEffects (translated charcoalDiamond)))

  -- CR 723: a preparation card is its own face and then its prepare spell's,
  -- each held to its own Oracle text; the first "enters prepared" (CR
  -- 723.3a).
  Spec.it s "reads a preparation card as its own face and its prepare spell's" $ do
    let (ast, (creature, spell)) = emergencyPhytomedic
    case acceptFaces ast [creature, spell] of
      Left reason -> Spec.assertFailure s (Text.unpack reason)
      Right card -> do
        Spec.assertEq s Layout.Preparation (Card.layout card)
        Spec.assertEq s [Text.pack "Emergency Phytomedic", Text.pack "Seed Suture"] (fmap (CardName.unwrap . Face.name) (NonEmpty.toList (Card.faces card)))
        Spec.assertEq s [[ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource EntryRewrite.Prepared)], []] (fmap (fmap PrintedReplacement.effect . Face.replacementEffects) (NonEmpty.toList (Card.faces card)))
        Spec.assertEq s [False, True] (fmap ((/= Face.defaultSpell) . Face.spell) (NonEmpty.toList (Card.faces card)))
    Spec.assertEq s (Left (Text.pack "renders as: Put a +1/+1 counter on target creature and you gain 1 life.")) (Functor.void (acceptFaces ast [creature, "You gain 1 life."]))
    Spec.assertEq s (Left (Text.pack "renders as: Emergency Phytomedic enters prepared.")) (Functor.void (acceptFaces ast [spell, creature]))

  -- CR 313: a vanguard card is read as one face, its modifiers left to
  -- CANDIDATES' record ('Parun.Ingest.reprint'), and a face carrying them
  -- still renders: they are printed, not rules text (CR 313.6, CR 313.7).
  Spec.it s "reads a vanguard card as one face, its modifiers the record's" $ do
    case accept ertai of
      Left reason -> Spec.assertFailure s (Text.unpack reason)
      Right card -> do
        let face = NonEmpty.head (Card.faces card)
        Spec.assertEq s Layout.Normal (Card.layout card)
        Spec.assertEq s (Set.singleton CardType.Vanguard) (TypeLine.types (Face.typeLine face))
        Spec.assertEq s Nothing (Face.vanguard face)
        Spec.assertEq s (Right ()) (Functor.void (Mtgish.accepted card {Card.faces = face {Face.vanguard = Just (Vanguard.MkVanguard (-1) 4)} :| []}))

  -- CR 314, CR 904.9: a scheme card is read as one face, its "When you set
  -- this scheme in motion" the trigger on its own turning up.
  Spec.it s "reads a scheme card as one face, setting it in motion its trigger" $ do
    case accept rootsOfAllEvil of
      Left reason -> Spec.assertFailure s (Text.unpack reason)
      Right card -> do
        let face = NonEmpty.head (Card.faces card)
        Spec.assertEq s (Set.singleton CardType.Scheme) (TypeLine.types (Face.typeLine face))
        Spec.assertEq s [TriggerCondition.TurnedUpOffDeck ActingPermanent.Self] (fmap TriggeredAbility.condition (Face.triggeredAbilities face))
    Spec.assertEq s (Left (Text.pack "renders as: When you set Roots of All Evil in motion, create five 1/1 green Saproling creature tokens.")) (Functor.void (acceptFaces (fst rootsOfAllEvil) ["When you set this scheme in motion, create five 1/1 green Plant creature tokens."]))

  -- CR 701.33: "abandon this scheme", of the scheme itself and no other.
  Spec.it s "reads abandoning this scheme" $ do
    Spec.assertEq s (Right ()) (accepts theVerySoilShallShake)
    Spec.assertEq
      s
      [Effect.Abandon]
      ( do
          t <- Face.triggeredAbilities (translated theVerySoilShallShake)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          c <- Foldable.toList (Mode.clauses m)
          Foldable.toList (Clause.effects c)
      )
    let other :: String
        other = Text.unpack (Text.Extra.replace ('"' :| "_SingleScheme\":\"ThisScheme\"") (Text.pack "\"_SingleScheme\":\"ThatScheme\"") (Text.pack (fst theVerySoilShallShake)))
    Spec.assertEq s (Left (Text.pack "_SingleScheme:ThatScheme")) (accepts (other, snd theVerySoilShallShake))

  -- CR 701.33, CR 118.12: "you may abandon this scheme. If you do", an
  -- optional clause and one that runs if it ran.
  Spec.it s "reads abandoning this scheme by choice as gating what follows" $ do
    Spec.assertEq s (Right ()) (accepts realityIsMineToControl)
    let copy = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = ObjectRef.InSlot Oracle.Trigger.castSpell, CopyStackObject.targets = CopyTargets.ChosenByController, CopyStackObject.quantity = CopyStackObject.defaultQuantity, CopyStackObject.copier = CopyStackObject.defaultCopier, CopyStackObject.exceptions = [], CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing}
    Spec.assertEq
      s
      [ [ (Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst, Nothing, [Effect.Abandon]),
          (Optionality.Mandatory, Just (IfTaken.AnyTaken (pure (ClauseIndex.MkClauseIndex 0))), [copy])
        ]
      ]
      ( do
          t <- Face.triggeredAbilities (translated realityIsMineToControl)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          pure (fmap (\c -> (Clause.optionality c, Clause.ifTaken c, Foldable.toList (Clause.effects c))) (Foldable.toList (Mode.clauses m)))
      )

  -- CR 311, CR 311.7, CR 701.31d: a plane card is read as one face, its
  -- chaos ability, its arrival joined to an upkeep, and its leaving each a
  -- trigger.
  Spec.it s "reads a plane card as one face, with chaos, arrival and leaving triggers" $ do
    case accept letheLake of
      Left reason -> Spec.assertFailure s (Text.unpack reason)
      Right card -> do
        let face = NonEmpty.head (Card.faces card)
        Spec.assertEq s (Set.singleton CardType.Plane) (TypeLine.types (Face.typeLine face))
        Spec.assertEq s [TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))), TriggerCondition.ChaosEnsues] (fmap TriggeredAbility.condition (Face.triggeredAbilities face))
    let conditions (ast, text) = fmap (fmap TriggeredAbility.condition . Face.triggeredAbilities . NonEmpty.head . Card.faces) (acceptFaces ast [text])
    Spec.assertEq s (Right [TriggerCondition.AnyOf [TriggerCondition.TurnedUpOffDeck ActingPermanent.Self, TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))]]) (conditions inysHaenArrival)
    Spec.assertEq s (Right [TriggerCondition.SelfPlaneswalkedAwayFrom]) (conditions sanctumOfSerraLeaving)

  -- CR 614.1d: "This land enters tapped unless [condition]" applies while
  -- the condition fails, so it is held as the complement of what it names.
  Spec.it s "reads entering tapped unless a condition as entering tapped under its complement" $ do
    Spec.assertEq s (Right ()) (accepts fateholdAnnex)
    Spec.assertEq s (Right ()) (accepts desertedBeach)
    let yours fs = Quantity.Count (Count.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And (fs <> [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])) Aggregation.Members)
        atMost q k = Just (Condition.Compares (Compares.MkCompares q Comparison.AtMost (Quantity.Literal k)))
        tapped = ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped))
    Spec.assertEq s [(atMost (yours [Filter.HasCardType CardType.Planeswalker]) 0, tapped)] (fmap (\r -> (PrintedReplacement.condition r, PrintedReplacement.effect r)) (Face.replacementEffects (translated fateholdAnnex)))
    Spec.assertEq s [(atMost (yours [Filter.Not Filter.IsSource, Filter.HasCardType CardType.Land]) 1, tapped)] (fmap (\r -> (PrintedReplacement.condition r, PrintedReplacement.effect r)) (Face.replacementEffects (translated desertedBeach)))

  -- CR 701.71a: "Empower Jace 6", the amass of a Jace; and a second
  -- instruction of "you" in a sentence of its own.
  Spec.it s "reads empowering Jace as an amass of a Jace" $ do
    Spec.assertEq s (Right ()) (accepts protegesAwakening)
    Spec.assertEq
      s
      [Amass.MkAmass (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 6) AmassKind.EmpowerJace Nothing]
      ( do
          Effect.Amass a <- spellEffects (translated protegesAwakening)
          pure a
      )

  -- CR 601.2i / 112.2: the caster of a spell is its controller, which a
  -- cast trigger's filter names; "a player" names none.
  Spec.it s "reads a cast trigger's caster as the spell's controller" $ do
    Spec.assertEq s (Right ()) (accepts verduranEnchantress)
    Spec.assertEq s (Right ()) (accepts crystalRod)
    Spec.assertEq s [Filter.And [Filter.HasCardType CardType.Enchantment, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]] (castFilters verduranEnchantress)
    Spec.assertEq s [Filter.HasColor Color.Blue] (castFilters crystalRod)

  -- CR 602.1a / 701.21a: "Sacrifice a creature" as a cost.
  Spec.it s "reads sacrificing a permanent of a description as a cost" $ do
    Spec.assertEq s (Right ()) (accepts fallenAngel)
    Spec.assertEq s [[CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasCardType CardType.Creature) Set.empty)]] (fmap (Cost.components . ActivatedAbility.cost) (Face.activatedAbilities (translated fallenAngel)))

  -- CR 701.9b: "Discard a card at random" as a cost.
  Spec.it s "reads discarding a card at random as a cost" $ do
    Spec.assertEq s (Right ()) (accepts coralHelm)
    Spec.assertEq s [[CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.And []) CardSelection.AtRandom Nothing)]] (fmap (Cost.components . ActivatedAbility.cost) (Face.activatedAbilities (translated coralHelm)))

  -- CR 106.1: "Add {W} or {U}" is one mode for each kind of mana, the rest
  -- of the instructions in each.
  Spec.it s "reads an or of mana as one mode per kind" $ do
    Spec.assertEq s (Right ()) (accepts adarkarWastes)
    Spec.assertEq s [1, 2] (fmap (Foldable.length . Modal.modes . ActivatedAbility.modal) (Face.activatedAbilities (translated adarkarWastes)))

  -- CR 109.2: "target creature" is a creature target, not a permanent one
  -- of a description, as the pool writes it.
  Spec.it s "reads a creature target as a creature slot" $ do
    Spec.assertEq s [Pool.Creatures] (fmap TargetSlot.pool (spellSlots (translated giantGrowth)))

  -- A printed "another target creature" (against CR 601.2c's default) is
  -- another than the first target, which mtgish names by its reference, not the
  -- source.
  Spec.it s "reads another target as other than the target it names" $ do
    Spec.assertEq s (Right ()) (accepts fallOfTheHammer)
    let filters = fmap TargetSlot.filter (Map.elems (spellSlotMap (translated fallOfTheHammer)))
    Spec.assertEq s [Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)), Just (Filter.Not (Filter.IsBound (SlotName.MkSlotName (Text.pack "target1"))))] filters

  -- CR 608.2f: one instruction's two placements are one PutCounters.
  Spec.it s "reads counters put on two targets at once as one instruction" $ do
    Spec.assertEq s (Right ()) (accepts standTogether)
    let named = do
          Effect.PutCounters p <- spellEffects (translated standTogether)
          pure (fmap PutCountersPart.ref (Foldable.toList (PutCounters.parts p)))
    Spec.assertEq s [fmap (ObjectRef.InSlot . SlotName.MkSlotName . Text.pack) ["target1", "target2"]] named

  -- CR 700.2: two modes each targeting name their slot "target", which would
  -- fuse their targets (Parun.CardSpec's "no card's modes share a target slot
  -- name"), so the card is refused rather than written.
  Spec.it s "rejects a choice of modes whose targets share a slot name" $ do
    Spec.assertEq s (Left (Text.pack "_Actions:Modal_ChooseOne")) (accepts recklessAirStrike)

  -- CR 301.5a: what an Equipment's static ability affects is the creature
  -- it is attached to.
  Spec.it s "reads the host of an Equipment as the creature it is attached to" $ do
    Spec.assertEq s (Right ()) (accepts bonesplitter)
    Spec.assertEq s [Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HasAttached Filter.IsSource])] (fmap StaticAbility.affected (Face.staticAbilities (translated bonesplitter)))

  -- CR 602.2b: an "or" in equip's cost is a choice inside it.
  Spec.it s "reads a choice inside an equip cost" $
    Spec.assertEq s (Right ()) (accepts bloodthornFlail)

  -- CR 113.1a: "with no abilities" is the negated ability atom.
  Spec.it s "reads a creature with no abilities" $ do
    Spec.assertEq s (Right ()) (accepts muragandaPetroglyphs)
    Spec.assertEq s [Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasAbility Nothing)])] (fmap StaticAbility.affected (Face.staticAbilities (translated muragandaPetroglyphs)))

  -- CR 500.12: a count of the board as the turn began, and the trigger's player it names.
  Spec.it s "translates Power Surge" $ do
    Spec.assertEq s (Right ()) (accepts powerSurge)

  -- CR 604.3: Nightmare's two abilities define one star each, and Dakmor
  -- Sorceress's one is written into both boxes, as the pool writes it; the
  -- printed 4 in the other box is what the engine reads there.
  Spec.it s "writes a characteristic-defining ability into both boxes" $ do
    Spec.assertEq s (Right ()) (accepts nightmare)
    Spec.assertEq s (Right ()) (accepts dakmorSorceress)
    let defined = Face.characteristicPT (translated dakmorSorceress)
    Spec.assertNe s Nothing defined
    Spec.assertEq s (fmap CharacteristicPT.power defined) (fmap CharacteristicPT.toughness defined)

  -- CR 118.12: "you may pay {1}{U}. If you do, draw a card."
  Spec.it s "gates the instructions after an optional cost on its payment" $ do
    Spec.assertEq s (Right ()) (accepts merfolkSeer)
    let gates = do
          t <- Face.triggeredAbilities (translated merfolkSeer)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          c <- Foldable.toList (Mode.clauses m)
          Just g <- [Clause.payGate c]
          pure (PayGate.branch g)
    Spec.assertEq s [PayBranch.IfPaid Nothing] gates

  -- CR 118.12a: "destroy that land unless that player pays {1} or 1 life", the
  -- player being the one the upkeep trigger names.
  Spec.it s "offers the trigger's player a choice of costs for the instructions" $ do
    Spec.assertEq s (Right ()) (accepts erosion)
    let gates = do
          t <- Face.triggeredAbilities (translated erosion)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          c <- Foldable.toList (Mode.clauses m)
          Just g <- [Clause.payGate c]
          pure g
    Spec.assertEq s [(PayBranch.IfNotPaid, PlayerRef.InSlot Oracle.Trigger.thatPlayer, 2)] (fmap (\g -> (PayGate.branch g, PayGate.payer g, Foldable.length (CostChoice.unwrap (PayGate.cost g)))) gates)

  -- CR 601.2d: damage divided among one or two targets.
  Spec.it s "divides damage among the targets it is divided among" $ do
    Spec.assertEq s (Right ()) (accepts twinBolt)
    let slots = spellSlots (translated twinBolt)
    Spec.assertEq s [Just (Quantity.Literal 2)] (fmap TargetSlot.divided slots)
    Spec.assertEq s [SlotCount.Printed (TargetCount.MkTargetCount 1 (Just 2))] (fmap TargetSlot.count slots)

  -- CR 120.3a: "each opponent" is dealt damage as the players a relation
  -- names.
  Spec.it s "reads damage to each opponent as the opponents a PlayerRef names" $ do
    Spec.assertEq s (Right ()) (accepts sizzle)
    Spec.assertEq
      s
      [[ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing)]]
      ( do
          Effect.DealDamage d <- spellEffects (translated sizzle)
          pure (fmap DamagePart.ref (Foldable.toList (DealDamage.parts d)))
      )

  -- CR 603.1b, CR 509.3d: "that creature" of blocks or becomes blocked by
  -- a creature is whichever of the two the event that fired bound.
  Spec.it s "reads a name two events bind differently as both slots" $ do
    Spec.assertEq s (Right ()) (accepts orneryGoblin)
    let both = ObjectRef.AllOf (ObjectRef.InSlot Oracle.Trigger.thatAttacker :| [ObjectRef.InSlot Oracle.Trigger.thatBlocker])
    Spec.assertEq
      s
      [[both]]
      ( do
          t <- Face.triggeredAbilities (translated orneryGoblin)
          m <- Foldable.toList (Modal.modes (TriggeredAbility.modal t))
          c <- Foldable.toList (Mode.clauses m)
          Effect.DealDamage d <- Foldable.toList (Clause.effects c)
          pure (fmap DamagePart.ref (Foldable.toList (DealDamage.parts d)))
      )

  -- No card prints it: an event naming the source and one naming another
  -- creature leave "that creature" unread, since the source"s slot is
  -- never empty.
  Spec.it s "leaves a name one event binds to the source unread" $ do
    let attacksOrDies = "{\"_Trigger\":\"Or\",\"args\":[{\"_Trigger\":\"WhenACreatureAttacks\",\"args\":{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}},{\"_Trigger\":\"WhenAPermanentDies\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}}]}"
        doctored :: String
        doctored = Text.unpack (Text.Extra.replace ('T' :| "rigger_ThatOtherPermanent") (Text.pack "Trigger_ThatCreature") (Text.Extra.replace blocksOrBlocked (Text.pack attacksOrDies) (Text.pack (fst orneryGoblin))))
        blocksOrBlocked = '{' :| "\"_Trigger\":\"Or\",\"args\":[{\"_Trigger\":\"WhenACreatureBlocksACreature\",\"args\":[{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]},{\"_Trigger\":\"WhenACreatureBecomesBlockedByACreature\",\"args\":[{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]}]}"
    Spec.assertBool s (doctored /= fst orneryGoblin) "the doctored AST is Ornery Goblin's"
    Spec.assertEq s (Left (Text.pack "_Permanent:Trigger_ThatCreature")) (Common.parse (Text.pack doctored) >>= Mtgish.card)

  -- CR 107.4e: a hybrid symbol, as Parun.Ingest reads MTGJSON's "{R/W}".
  Spec.it s "reads a hybrid mana symbol" $ do
    Spec.assertEq s (Right ()) (accepts borosRecruit)
    Spec.assertEq s (Just (ManaCost.MkManaCost [ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.Red) (ManaType.Colored Color.White))])) (Face.manaCost (translated borosRecruit))

  -- CR 603.4: "if there are no Zombies on the battlefield".
  Spec.it s "reads an intervening if clause" $ do
    Spec.assertEq s (Right ()) (accepts sarcomancy)
    Spec.assertEq s [False, True] (fmap (Maybe.isJust . TriggeredAbility.intervening) (Face.triggeredAbilities (translated sarcomancy)))

  -- CR 603.2b / 102.1: "the upkeep of enchanted creature's controller", a
  -- named player's turn read off the source slot.
  Spec.it s "reads a step trigger on enchanted creature's controller's turn" $ do
    Spec.assertEq s (Right ()) (accepts soulBleed)
    Spec.assertEq s [TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Host (SlotName.MkSlotName (Text.pack "self")))))] (fmap TriggeredAbility.condition (Face.triggeredAbilities (translated soulBleed)))

  -- CR 611.3a: "as long as" as the condition of the static abilities within.
  Spec.it s "reads a static ability that applies as long as a condition holds" $ do
    Spec.assertEq s (Right ()) (accepts kirdApe)
    Spec.assertEq s (Right ()) (accepts wuAdmiral)
    Spec.assertEq s (Right ()) (accepts castleRaptors)
    let battlefield f = Quantity.Count (Count.MkCount (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) f Aggregation.Members)
        atLeastOne f = Just (Condition.Compares (Compares.MkCompares (battlefield f) Comparison.AtLeast (Quantity.Literal 1)))
    Spec.assertEq s [atLeastOne (Filter.And [Filter.HasSubtype Subtype.Forest, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])] (fmap StaticAbility.condition (Face.staticAbilities (translated kirdApe)))
    Spec.assertEq s [atLeastOne (Filter.And [Filter.HasSubtype Subtype.Island, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)])] (fmap StaticAbility.condition (Face.staticAbilities (translated wuAdmiral)))
    Spec.assertEq s [atLeastOne (Filter.And [Filter.IsSource, Filter.Not Filter.IsTapped])] (fmap StaticAbility.condition (Face.staticAbilities (translated castleRaptors)))
    Spec.assertEq s (Right ()) (accepts gaelicat)
    Spec.assertEq s (Right ()) (accepts anuridBarkripper)
    let atLeast q k = Just (Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k)))
    Spec.assertEq s [atLeast (battlefield (Filter.And [Filter.HasCardType CardType.Artifact, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])) 2] (fmap StaticAbility.condition (Face.staticAbilities (translated gaelicat)))
    Spec.assertEq s [atLeast (Quantity.Count (Count.MkCount (Scope.InZone (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) (Filter.And []) Aggregation.Members)) 7] (fmap StaticAbility.condition (Face.staticAbilities (translated anuridBarkripper)))
    Spec.assertEq s (Right ()) (accepts bloodBurglar)
    Spec.assertEq s [Just (Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 1)))] (fmap StaticAbility.condition (Face.staticAbilities (translated bloodBurglar)))

  -- CR 701.22a: "Scry 2."
  Spec.it s "reads scrying" $ do
    Spec.assertEq s (Right ()) (accepts crystalBall)
    Spec.assertEq
      s
      [PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2)]
      ( do
          Effect.Scry q <- activatedEffects (translated crystalBall)
          pure q
      )

  -- CR 509.1b: can't be blocked, by creatures of a description, or except
  -- by them.
  Spec.it s "reads a creature that can't be blocked" $ do
    Spec.assertEq s (Right ()) (accepts phantomWarrior)
    Spec.assertEq s (Right ()) (accepts bogRats)
    Spec.assertEq s (Right ()) (accepts invisibility)
    let blockers face = do
          CombatRestriction.CantBeBlockedBy b <- Face.combatRestrictions face
          pure (CantBeBlockedBy.blockers b)
    Spec.assertEq s [Filter.And []] (blockers (translated phantomWarrior))
    Spec.assertEq s [Filter.HasSubtype Subtype.Wall] (blockers (translated bogRats))
    Spec.assertEq s [Filter.Not (Filter.HasSubtype Subtype.Wall)] (blockers (translated invisibility))

  -- CR 509.1b / 506.8a: a creature that can't be blocked this turn, by an
  -- ability activated only during your turn, before attackers are declared.
  Spec.it s "reads a creature that can't be blocked this turn" $ do
    Spec.assertEq s (Right ()) (accepts zhugeJin)
    Spec.assertEq s [[ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)), ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers)]] (fmap ActivatedAbility.restrictions (Face.activatedAbilities (translated zhugeJin)))
    let bound f = case ForbidBeingBlocked.affected f of
          Filter.IsBound _ -> True
          _ -> False
    Spec.assertEq
      s
      [(Duration.UntilEndOfTurn, True, Filter.And [])]
      ( do
          Effect.ForbidBeingBlocked f <- activatedEffects (translated zhugeJin)
          pure (ForbidBeingBlocked.duration f, bound f, ForbidBeingBlocked.blockers f)
      )

  -- Every keyword that stands alone, as the rule naming it, round-trips to
  -- its own printed name: the round trip over the whole of that table.
  Spec.it s "round-trips every keyword that stands alone" $ do
    let failures = do
          k <- Oracle.Keyword.standalone
          name : _ <- [Oracle.Keyword.printed Text.empty k]
          let result = accept (keywordCard name, Text.unpack name)
          Monad.guard (either (const True) (const False) result)
          pure (name, result)
    Spec.assertEq s [] failures

-- | The AST translated, each face stamped with its own Oracle text in
-- order, and held to it.
acceptFaces :: (Stack.HasCallStack) => String -> [String] -> Either Text.Text Card.Card
acceptFaces ast texts = do
  value <- Common.parse (Text.pack ast)
  card <- Mtgish.card value
  Mtgish.accepted card {Card.faces = NonEmpty.fromList (zipWith (\f text -> f {Face.oracleText = Just (Text.pack text)}) (NonEmpty.toList (Card.faces card)) texts)}

-- | The AST translated, stamped with the Oracle text, and held to it.
accept :: (String, String) -> Either Text.Text Card.Card
accept (ast, text) = do
  value <- Common.parse (Text.pack ast)
  card <- Mtgish.card value
  Mtgish.accepted card {Card.faces = fmap (\f -> f {Face.oracleText = Just (Text.pack text)}) (Card.faces card)}

-- | Whether the AST translates and is held to its text.
accepts :: (String, String) -> Either Text.Text ()
accepts = Functor.void . accept

-- | The AST's one face, which the test has already accepted.
translated :: (Stack.HasCallStack) => (String, String) -> Face.Face Card.Card
translated (ast, _) = case Common.parse (Text.pack ast) >>= Mtgish.card of
  Right card -> NonEmpty.head (Card.faces card)
  Left reason -> error (Text.unpack reason)

spellSlotMap :: Face.Face Card.Card -> Map.Map SlotName.SlotName TargetSlot.TargetSlot
spellSlotMap face = foldMap Mode.targetSlots (Modal.modes (Face.spell face))

spellSlots :: Face.Face Card.Card -> [TargetSlot.TargetSlot]
spellSlots = Map.elems . spellSlotMap

-- | Every instruction of the face's activated abilities.
activatedEffects :: Face.Face Card.Card -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
activatedEffects face = do
  a <- Face.activatedAbilities face
  m <- Foldable.toList (Modal.modes (ActivatedAbility.modal a))
  c <- Foldable.toList (Mode.clauses m)
  Foldable.toList (Clause.effects c)

-- | Every instruction of the face's spell.
spellEffects :: Face.Face Card.Card -> [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)]
spellEffects face = do
  m <- Foldable.toList (Modal.modes (Face.spell face))
  c <- Foldable.toList (Mode.clauses m)
  Foldable.toList (Clause.effects c)

-- | The filters of the cast triggers of the AST's face, which the test has
-- already accepted.
castFilters :: (Stack.HasCallStack) => (String, String) -> [Filter.Filter Keyword.Keyword]
castFilters card = do
  t <- Face.triggeredAbilities (translated card)
  TriggerCondition.SpellCast c <- [TriggeredAbility.condition t]
  ActingPermanent.Matching f <- [SpellCast.spell c]
  pure f

-- | A vanilla creature's AST with one keyword rule, named as mtgish names
-- it: the printed name's words run together ("FirstStrike", "JumpStart").
keywordCard :: Text.Text -> String
keywordCard name =
  let tag = Foldable.concatMap (\w -> filter Char.isAlpha (Text.unpack (Text.toUpper (Text.take 1 w) <> Text.drop 1 w))) (Text.split (\c -> Foldable.elem c (" -" :: String)) name)
   in "{\"_OracleCard\":\"Card\",\"Name\":\"Kith\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[]},\"ManaCost\":[],\"Rules\":[{\"_Rule\":\"" <> tag <> "\"}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}"

-- | Shock's AST, and its Oracle text.
shock :: (String, String)
shock =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Shock\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"AnyTarget\"}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SpellDealsDamage\",\"args\":[{\"_Spell\":\"ThisSpell\"},{\"_GameNumber\":\"Integer\",\"args\":2},{\"_DamageRecipient\":\"Ref_AnyTarget\"}]}]}]}}]}",
    "Shock deals 2 damage to any target."
  )

-- | Ertai's AST, a vanguard card's (CR 313), and its Oracle text.
ertai :: (String, String)
ertai =
  ( "{\"_OracleCard\":\"Vanguard\",\"Name\":\"Ertai\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Vanguard\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"EachPermanentLayerEffect\",\"args\":[{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]},[{\"_StaticLayerEffect\":\"AddAbility\",\"args\":[{\"_Rule\":\"Hexproof\"}]}]]}],\"LifeModifier\":4,\"HandModifier\":-1}",
    "Creatures you control have hexproof. (They can't be the targets of spells or abilities your opponents control.)"
  )

-- | Roots of All Evil's AST, a scheme card's (CR 314), and its Oracle text.
rootsOfAllEvil :: (String, String)
rootsOfAllEvil =
  ( "{\"_OracleCard\":\"Scheme\",\"Name\":\"Roots of All Evil\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Scheme\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPlayerSetsASchemeInMotion\",\"args\":[{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}},{\"_Schemes\":\"SingleScheme\",\"args\":{\"_SingleScheme\":\"ThisScheme\"}}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreateTokens\",\"args\":[[{\"_CreatableToken\":\"NumberTokens\",\"args\":[{\"_GameNumber\":\"Integer\",\"args\":5},{\"_CreatableToken\":\"TokenWithPT\",\"args\":[{\"_PT\":\"PT\",\"args\":[1,1]},{\"_TokenColorList\":\"Colors\",\"args\":[\"Green\"]},[],[\"Creature\"],{\"_TokenSubtypes\":\"SubtypesList\",\"args\":[\"Saproling\"]},[]]}]}],[]]}]}]}]}",
    "When you set this scheme in motion, create five 1/1 green Saproling creature tokens."
  )

-- | Reality Is Mine to Control's AST, and its Oracle text less its reminders.
realityIsMineToControl :: (String, String)
realityIsMineToControl =
  ( "{\"_OracleCard\":\"Scheme\",\"Name\":\"Reality Is Mine to Control\",\"Typeline\":{\"Supertypes\":[\"Ongoing\"],\"Cardtypes\":[\"Scheme\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPlayerCastsASpell\",\"args\":[{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}},{\"_Spells\":\"AnySpell\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MayCost\",\"args\":{\"_Cost\":\"AbandonScheme\",\"args\":{\"_SingleScheme\":\"ThisScheme\"}}},{\"_Action\":\"If\",\"args\":[{\"_Condition\":\"CostWasPaid\"},[{\"_Action\":\"CopySpellAndMayChooseNewTargets\",\"args\":{\"_Spell\":\"Trigger_ThatSpell\"}}]]}]}]}]}",
    "Whenever you cast a spell, you may abandon this scheme. If you do, copy that spell, and you may choose new targets for the copy."
  )

-- | The Very Soil Shall Shake's AST, and its Oracle text less its reminder.
theVerySoilShallShake :: (String, String)
theVerySoilShallShake =
  ( "{\"_OracleCard\":\"Scheme\",\"Name\":\"The Very Soil Shall Shake\",\"Typeline\":{\"Supertypes\":[\"Ongoing\"],\"Cardtypes\":[\"Scheme\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"EachPermanentLayerEffect\",\"args\":[{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,2]},{\"_StaticLayerEffect\":\"AddAbility\",\"args\":[{\"_Rule\":\"Trample\"}]}]]},{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPermanentDies\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AbandonScheme\",\"args\":{\"_SingleScheme\":\"ThisScheme\"}}]}]}]}",
    "Creatures you control get +2/+2 and have trample.\nWhen a creature you control dies, abandon this scheme."
  )

-- | Lethe Lake's AST, a plane card's (CR 311), and its Oracle text.
letheLake :: (String, String)
letheLake =
  ( "{\"_OracleCard\":\"Planar\",\"Name\":\"Lethe Lake\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Plane\"],\"Subtypes\":[\"Arkhos\"]},\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MillNumberCards\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":10}}]}]},{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenChaosEnsues\"},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPlayer\",\"args\":{\"_Players\":\"AnyPlayer\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PlayerAction\",\"args\":[{\"_Player\":\"Ref_TargetPlayer\"},{\"_Action\":\"MillNumberCards\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":10}}]}]}]}]}]}",
    "At the beginning of your upkeep, mill ten cards.\nWhenever chaos ensues, target player mills ten cards."
  )

-- | Inys Haen's AST cut to its first ability, and that ability's Oracle text.
inysHaenArrival :: (String, String)
inysHaenArrival =
  ( "{\"_OracleCard\":\"Planar\",\"Name\":\"Inys Haen\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Plane\"],\"Subtypes\":[\"Cridhe\"]},\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"Or\",\"args\":[{\"_Trigger\":\"WhenAPlayerPlaneswalksToAPlane\",\"args\":[{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}},{\"_Planes\":\"SinglePlane\",\"args\":{\"_Plane\":\"ThisPlane\"}}]},{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MillNumberCards\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":3}}]}]}]}",
    "When you planeswalk to Inys Haen and at the beginning of your upkeep, mill three cards."
  )

-- | Sanctum of Serra's AST cut to its first ability, and that ability's
-- Oracle text.
sanctumOfSerraLeaving :: (String, String)
sanctumOfSerraLeaving =
  ( "{\"_OracleCard\":\"Planar\",\"Name\":\"Sanctum of Serra\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Plane\"],\"Subtypes\":[\"SerrasRealm\"]},\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPlayerPlaneswalksAwayFromAPlane\",\"args\":[{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}},{\"_Planes\":\"SinglePlane\",\"args\":{\"_Plane\":\"ThisPlane\"}}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"DestroyEachPermanent\",\"args\":{\"_Permanents\":\"IsNonCardtype\",\"args\":\"Land\"}}]}]}]}",
    "When you planeswalk away from Sanctum of Serra, destroy all nonland permanents."
  )

-- | Sizzle's AST, and its Oracle text.
sizzle :: (String, String)
sizzle =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Sizzle\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Sorcery\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SpellDealsDamage\",\"args\":[{\"_Spell\":\"ThisSpell\"},{\"_GameNumber\":\"Integer\",\"args\":3},{\"_DamageRecipient\":\"EachPlayer\",\"args\":{\"_Players\":\"Opponent\"}}]}]}}]}",
    "Sizzle deals 3 damage to each opponent."
  )

-- | Giant Growth's AST, and its Oracle text.
giantGrowth :: (String, String)
giantGrowth =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Giant Growth\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"Ref_TargetPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[3,3]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]}]}}]}",
    "Target creature gets +3/+3 until end of turn."
  )

-- | Fall of the Hammer's AST, and its Oracle text.
fallOfTheHammer :: (String, String)
fallOfTheHammer =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Fall of the Hammer\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]}},{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"Other\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent1\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PermanentDealsDamage\",\"args\":[{\"_Permanent\":\"Ref_TargetPermanent1\"},{\"_GameNumber\":\"PowerOfPermanent\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent1\"}},{\"_DamageRecipient\":\"Permanent\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent2\"}}]}]}]}}]}",
    "Target creature you control deals damage equal to its power to another target creature."
  )

-- | Bonesplitter's AST, and its Oracle text.
bonesplitter :: (String, String)
bonesplitter =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Bonesplitter\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[\"Equipment\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}],\"Rules\":[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"HostPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,0]}]]},{\"_Rule\":\"Equip\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}]}]}]}",
    "Equipped creature gets +2/+0.\nEquip {1}"
  )

-- | Bloodthorn Flail's AST, and its Oracle text.
bloodthornFlail :: (String, String)
bloodthornFlail =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Bloodthorn Flail\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[\"Equipment\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"HostPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,1]}]]},{\"_Rule\":\"Equip\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Cost\":\"Or\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}]},{\"_Cost\":\"DiscardACard\"}]}]}]}",
    "Equipped creature gets +2/+1.\nEquip\8212Pay {3} or discard a card."
  )

-- | Nightmare's AST, and its Oracle text.
nightmare :: (String, String)
nightmare =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Nightmare\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Nightmare\",\"Horse\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":5},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"CDA_Power\",\"args\":{\"_GameNumber\":\"TheNumberOfPermanentsOnTheBattlefield\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsLandType\",\"args\":\"Swamp\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]}}},{\"_Rule\":\"CDA_Toughness\",\"args\":{\"_GameNumber\":\"TheNumberOfPermanentsOnTheBattlefield\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsLandType\",\"args\":\"Swamp\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]}}}],\"CardPT\":{\"Power\":0,\"Toughness\":0}}",
    "Flying (This creature can't be blocked except by creatures with flying or reach.)\nNightmare's power and toughness are each equal to the number of Swamps you control."
  )

-- | Merfolk Seer's AST, and its Oracle text.
merfolkSeer :: (String, String)
merfolkSeer =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Merfolk Seer\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Merfolk\",\"Wizard\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPermanentDies\",\"args\":{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MayCost\",\"args\":{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostU\"}]}},{\"_Action\":\"If\",\"args\":[{\"_Condition\":\"CostWasPaid\"},[{\"_Action\":\"DrawACard\"}]]}]}]}],\"CardPT\":{\"Power\":2,\"Toughness\":2}}",
    "When this creature dies, you may pay {1}{U}. If you do, draw a card."
  )

-- | Erosion's AST, and its Oracle text.
erosion :: (String, String)
erosion =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Erosion\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[\"Aura\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostU\"},{\"_ManaSymbol\":\"ManaCostU\"},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"EnchantPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Land\"}},{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"HostController\"}}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PlayerMayCost\",\"args\":[{\"_Player\":\"HostController\"},{\"_Cost\":\"Or\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}]},{\"_Cost\":\"PayLife\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":1}}]}]},{\"_Action\":\"Unless\",\"args\":[{\"_Condition\":\"CostWasPaid\"},[{\"_Action\":\"DestroyPermanent\",\"args\":{\"_Permanent\":\"HostPermanent\"}}]]}]}]}]}",
    "Enchant land\nAt the beginning of the upkeep of enchanted land's controller, destroy that land unless that player pays {1} or 1 life."
  )

-- | Reckless Air Strike's AST, and its Oracle text.
recklessAirStrike :: (String, String)
recklessAirStrike =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Reckless Air Strike\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Sorcery\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Modal_ChooseOne\",\"args\":[{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"HasAbility\",\"args\":{\"_CheckHasable\":\"Flying\"}}]}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SpellDealsDamage\",\"args\":[{\"_Spell\":\"ThisSpell\"},{\"_GameNumber\":\"Integer\",\"args\":3},{\"_DamageRecipient\":\"Permanent\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent\"}}]}]}]},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Artifact\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"DestroyPermanent\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent\"}}]}]}]}}]}",
    "Choose one \8212\n\8226 Reckless Air Strike deals 3 damage to target creature with flying.\n\8226 Destroy target artifact."
  )

-- | Twin Bolt's AST, and its Oracle text.
twinBolt :: (String, String)
twinBolt =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Twin Bolt\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"TargetedDistributed\",\"args\":[[{\"_DistributedTarget\":\"BetweenOneAndNumberAnyTargets\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}}],{\"_Distribution\":\"DistributeNumberAmongTargets\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SpellDealsDistributedDamage\",\"args\":{\"_Spell\":\"ThisSpell\"}}]}]}}]}",
    "Twin Bolt deals 2 damage divided as you choose among one or two targets."
  )

-- | Boros Recruit's AST, and its Oracle text.
borosRecruit :: (String, String)
borosRecruit =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Boros Recruit\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Goblin\",\"Soldier\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostRW\"}],\"Rules\":[{\"_Rule\":\"FirstStrike\"}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}",
    "({R/W} can be paid with either {R} or {W}.)\nFirst strike"
  )

-- | Drudge Skeletons's AST, and its Oracle text.
drudgeSkeletons :: (String, String)
drudgeSkeletons =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Drudge Skeletons\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Skeleton\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostB\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"RegeneratePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}]}]}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}",
    "{B}: Regenerate this creature. (The next time this creature would be destroyed this turn, instead tap it, remove it from combat, and heal all damage on it.)"
  )

-- | Regeneration's AST, and its Oracle text.
regeneration :: (String, String)
regeneration =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Regeneration\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[\"Aura\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"EnchantPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostG\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"RegeneratePermanent\",\"args\":{\"_Permanent\":\"HostPermanent\"}}]}]}]}",
    "Enchant creature (Target a creature as you cast this. This card enters attached to that creature.)\n{G}: Regenerate enchanted creature. (The next time that creature would be destroyed this turn, instead tap it, remove it from combat, and heal all damage on it.)"
  )

-- | Soul Bleed's AST, and its Oracle text.
soulBleed :: (String, String)
soulBleed =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Soul Bleed\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[\"Aura\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"EnchantPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"HostController\"}}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PlayerAction\",\"args\":[{\"_Player\":\"Trigger_ThatPlayer\"},{\"_Action\":\"LoseLife\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":1}}]}]}]}]}",
    "Enchant creature\nAt the beginning of the upkeep of enchanted creature's controller, that player loses 1 life."
  )

-- | Sarcomancy's AST, and its Oracle text.
sarcomancy :: (String, String)
sarcomancy =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Sarcomancy\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPermanentEntersTheBattlefield\",\"args\":{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreateTokens\",\"args\":[[{\"_CreatableToken\":\"TokenWithPT\",\"args\":[{\"_PT\":\"PT\",\"args\":[2,2]},{\"_TokenColorList\":\"Colors\",\"args\":[\"Black\"]},[],[\"Creature\"],{\"_TokenSubtypes\":\"SubtypesList\",\"args\":[\"Zombie\"]},[]]}],[]]}]}]},{\"_Rule\":\"TriggerI\",\"args\":[{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}},{\"_Condition\":\"NoPermanentsPassFilter\",\"args\":[{\"_Permanents\":\"IsCreatureType\",\"args\":\"Zombie\"},{\"_Permanents\":\"OnTheBattlefield\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PermanentDealsDamage\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},{\"_GameNumber\":\"Integer\",\"args\":1},{\"_DamageRecipient\":\"Player\",\"args\":{\"_Player\":\"You\"}}]}]}]}]}",
    "When this enchantment enters, create a 2/2 black Zombie creature token.\nAt the beginning of your upkeep, if there are no Zombies on the battlefield, this enchantment deals 1 damage to you."
  )

-- | Power Surge's AST, and its Oracle text.
muragandaPetroglyphs :: (String, String)
muragandaPetroglyphs =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Muraganda Petroglyphs\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"EachPermanentLayerEffect\",\"args\":[{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"},{\"_Permanents\":\"HasNoAbilities\"}]},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,2]}]]}]}",
    "Creatures with no abilities get +2/+2."
  )

powerSurge :: (String, String)
powerSurge =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Power Surge\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostR\"},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"AtTheBeginningOfAPlayersUpkeep\",\"args\":{\"_Players\":\"AnyPlayer\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PermanentDealsDamage\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},{\"_GameNumber\":\"TheNumberOfPermanentsOnTheBattlefieldAtBeginningOfTurn\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsUntapped\"},{\"_Permanents\":\"IsCardtype\",\"args\":\"Land\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"Trigger_ThatPlayer\"}}}]}},{\"_DamageRecipient\":\"Player\",\"args\":{\"_Player\":\"Trigger_ThatPlayer\"}}]}]}]}]}",
    "At the beginning of each player's upkeep, this enchantment deals X damage to that player, where X is the number of untapped lands they controlled at the beginning of this turn."
  )

-- | Dakmor Sorceress's AST, and its Oracle text.
dakmorSorceress :: (String, String)
dakmorSorceress =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Dakmor Sorceress\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Human\",\"Wizard\",\"Sorcerer\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":5},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"CDA_Power\",\"args\":{\"_GameNumber\":\"TheNumberOfPermanentsOnTheBattlefield\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsLandType\",\"args\":\"Swamp\"},{\"_Permanents\":\"ControlledByAPlayer\",\"args\":{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}}}]}}}],\"CardPT\":{\"Power\":0,\"Toughness\":4}}",
    "Dakmor Sorceress's power is equal to the number of Swamps you control."
  )

-- | Millstone's AST, and its Oracle text.
millstone :: (String, String)
millstone =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Millstone\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2}],\"Rules\":[{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"And\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2}]},{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}]},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPlayer\",\"args\":{\"_Players\":\"AnyPlayer\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PlayerAction\",\"args\":[{\"_Player\":\"Ref_TargetPlayer\"},{\"_Action\":\"MillNumberCards\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}}]}]}]}]}]}",
    "{2}, {T}: Target player mills two cards."
  )

-- | Stand Together's AST, and its Oracle text.
standTogether :: (String, String)
standTogether =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Stand Together\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostG\"},{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"Other\",\"args\":{\"_Permanent\":\"Ref_TargetPermanent1\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PutCounters\",\"args\":[{\"_PutCountersAction\":\"NumberCountersOfTypeOnPermanent\",\"args\":[{\"_GameNumber\":\"Integer\",\"args\":2},{\"_CounterType\":\"PTCounter\",\"args\":[1,1]},{\"_Permanent\":\"Ref_TargetPermanent1\"}]},{\"_PutCountersAction\":\"NumberCountersOfTypeOnPermanent\",\"args\":[{\"_GameNumber\":\"Integer\",\"args\":2},{\"_CounterType\":\"PTCounter\",\"args\":[1,1]},{\"_Permanent\":\"Ref_TargetPermanent2\"}]}]}]}]}}]}",
    "Put two +1/+1 counters on target creature and two +1/+1 counters on another target creature."
  )

-- | Second Guess's AST, and its Oracle text.
secondGuess :: (String, String)
secondGuess =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Second Guess\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetSpell\",\"args\":{\"_Spells\":\"TheNthSpellCastThisTurn\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CounterSpell\",\"args\":{\"_Spell\":\"Ref_TargetSpell\"}}]}]}}]}",
    "Counter target spell that's the second spell cast this turn."
  )

-- | Verduran Enchantress's AST, and its Oracle text.
verduranEnchantress :: (String, String)
verduranEnchantress =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Verduran Enchantress\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Human\",\"Druid\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostG\"},{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPlayerCastsASpell\",\"args\":[{\"_Players\":\"SinglePlayer\",\"args\":{\"_Player\":\"You\"}},{\"_Spells\":\"IsCardtype\",\"args\":\"Enchantment\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MayAction\",\"args\":{\"_Action\":\"DrawACard\"}}]}]}],\"CardPT\":{\"Power\":0,\"Toughness\":2}}",
    "Whenever you cast an enchantment spell, you may draw a card."
  )

-- | Crystal Rod's AST, and its Oracle text.
crystalRod :: (String, String)
crystalRod =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Crystal Rod\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"WhenAPlayerCastsASpell\",\"args\":[{\"_Players\":\"AnyPlayer\"},{\"_Spells\":\"IsColor\",\"args\":{\"_Color\":\"Blue\"}}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"MayCost\",\"args\":{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}]}},{\"_Action\":\"If\",\"args\":[{\"_Condition\":\"CostWasPaid\"},[{\"_Action\":\"GainLife\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":1}}]]}]}]}]}",
    "Whenever a player casts a blue spell, you may pay {1}. If you do, you gain 1 life."
  )

-- | Fallen Angel's AST, and its Oracle text.
fallenAngel :: (String, String)
fallenAngel =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Fallen Angel\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Angel\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostB\"},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"SacrificeAPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[2,1]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]}]}],\"CardPT\":{\"Power\":3,\"Toughness\":3}}",
    "Flying\nSacrifice a creature: This creature gets +2/+1 until end of turn."
  )

-- | Coral Helm's AST, and its Oracle text.
coralHelm :: (String, String)
coralHelm =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Coral Helm\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}],\"Rules\":[{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"And\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}]},{\"_Cost\":\"DiscardACardAtRandom\"}]},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"Ref_TargetPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[2,2]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]}]}]}]}",
    "{3}, Discard a card at random: Target creature gets +2/+2 until end of turn."
  )

-- | Adarkar Wastes's AST, and its Oracle text.
adarkarWastes :: (String, String)
adarkarWastes =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Adarkar Wastes\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Land\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AddMana\",\"args\":{\"_ManaProduce\":\"ManaProduceC\"}}]}]},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AddMana\",\"args\":{\"_ManaProduce\":\"Or\",\"args\":[{\"_ManaProduce\":\"ManaProduceW\"},{\"_ManaProduce\":\"ManaProduceU\"}]}},{\"_Action\":\"PermanentDealsDamage\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},{\"_GameNumber\":\"Integer\",\"args\":1},{\"_DamageRecipient\":\"Player\",\"args\":{\"_Player\":\"You\"}}]}]}]}]}",
    "{T}: Add {C}.\n{T}: Add {W} or {U}. This land deals 1 damage to you."
  )

-- | Emergency Phytomedic's AST, and its faces' Oracle texts.
emergencyPhytomedic :: (String, (String, String))
emergencyPhytomedic =
  ( "{\"_OracleCard\":\"Preparer\",\"Name\":\"Emergency Phytomedic\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Dryad\",\"Cleric\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGW\"}],\"Rules\":[{\"_Rule\":\"AsPermanentEnters\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_ReplacementActionWouldEnter\":\"EntersPrepared\"}]]}],\"CardPT\":{\"Power\":1,\"Toughness\":1},\"Prepared\":{\"_OracleCard\":\"Card\",\"Name\":\"Seed Suture\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Sorcery\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGW\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PutCounters\",\"args\":[{\"_PutCountersAction\":\"ACounterOfTypeOnPermanent\",\"args\":[{\"_CounterType\":\"PTCounter\",\"args\":[1,1]},{\"_Permanent\":\"Ref_TargetPermanent\"}]}]},{\"_Action\":\"GainLife\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":1}}]}]}}]}}",
    ( "This creature enters prepared. (While it's prepared, you may cast a copy of its spell. Doing so unprepares it.)",
      "Put a +1/+1 counter on target creature. You gain 1 life."
    )
  )

-- | Charcoal Diamond's AST, and its Oracle text.
charcoalDiamond :: (String, String)
charcoalDiamond =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Charcoal Diamond\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2}],\"Rules\":[{\"_Rule\":\"AsPermanentEnters\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_ReplacementActionWouldEnter\":\"EntersTapped\"}]]},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AddMana\",\"args\":{\"_ManaProduce\":\"ManaProduceB\"}}]}]}]}",
    "This artifact enters tapped.\n{T}: Add {B}."
  )

-- | Spitting Drake's AST, and its Oracle text.
vampireBats :: (String, String)
vampireBats =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Vampire Bats\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Bat\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"ActivatedWithModifiers\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostB\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[1,0]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]},{\"_ActivateModifier\":\"ActivateNoMoreThanNumberTimesEachTurn\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}}]}],\"CardPT\":{\"Power\":0,\"Toughness\":1}}",
    "Flying\n{B}: This creature gets +1/+0 until end of turn. Activate no more than twice each turn."
  )

spittingDrake :: (String, String)
spittingDrake =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Spitting Drake\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Drake\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"ActivatedWithModifiers\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostR\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[1,0]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]},{\"_ActivateModifier\":\"ActivateOnlyOnceEachTurn\"}]}],\"CardPT\":{\"Power\":2,\"Toughness\":2}}",
    "Flying\n{R}: This creature gets +1/+0 until end of turn. Activate only once each turn."
  )

-- | Disrupting Scepter's AST, and its Oracle text.
disruptingScepter :: (String, String)
disruptingScepter =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Disrupting Scepter\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}],\"Rules\":[{\"_Rule\":\"ActivatedWithModifiers\",\"args\":[{\"_Cost\":\"And\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}]},{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}]},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPlayer\",\"args\":{\"_Players\":\"AnyPlayer\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PlayerAction\",\"args\":[{\"_Player\":\"Ref_TargetPlayer\"},{\"_Action\":\"DiscardACard\"}]}]}]},{\"_ActivateModifier\":\"ActivateOnlyIf\",\"args\":{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"IsTheirTurn\"}]}}]}]}",
    "{3}, {T}: Target player discards a card. Activate only during your turn."
  )

-- | Worldly Tutor's AST, and its Oracle text.
worldlyTutor :: (String, String)
worldlyTutor =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Worldly Tutor\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SearchLibrary\",\"args\":[{\"_SearchLibraryAction\":\"FindACardOfType\",\"args\":{\"_CardsInLibrary\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_SearchLibraryAction\":\"RevealFoundCards\"},{\"_SearchLibraryAction\":\"SetAsideFoundCards\"},{\"_SearchLibraryAction\":\"Shuffle\"},{\"_SearchLibraryAction\":\"PutSetAsideCardsOnTopOfLibrary\"}]}]}}]}",
    "Search your library for a creature card, reveal it, then shuffle and put the card on top."
  )

-- | Long-Term Plans' AST, and its Oracle text.
longTermPlans :: (String, String)
longTermPlans =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Long-Term Plans\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Instant\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"SearchLibrary\",\"args\":[{\"_SearchLibraryAction\":\"FindAGenericCard\"},{\"_SearchLibraryAction\":\"SetAsideFoundCards\"},{\"_SearchLibraryAction\":\"Shuffle\"},{\"_SearchLibraryAction\":\"PutSetAsideCardsNthFromTheTop\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":3}}]}]}}]}",
    "Search your library for a card, then shuffle and put that card third from the top."
  )

-- | Light of Day's AST, and its Oracle text.
lightOfDay :: (String, String)
lightOfDay =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Light of Day\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostW\"}],\"Rules\":[{\"_Rule\":\"EachPermanentRuleEffect\",\"args\":[{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"IsColor\",\"args\":{\"_Color\":\"Black\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]},[{\"_PermanentRule\":\"CantAttack\"},{\"_PermanentRule\":\"CantBlock\"}]]}]}",
    "Black creatures can't attack or block."
  )

-- | Firebreathing's AST, and its Oracle text.
firebreathing :: (String, String)
firebreathing =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Firebreathing\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[\"Aura\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"EnchantPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostR\"}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentLayerEffectUntil\",\"args\":[{\"_Permanent\":\"HostPermanent\"},[{\"_LayerEffect\":\"AdjustPT\",\"args\":[1,0]}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]}]}]}",
    "Enchant creature\n{R}: Enchanted creature gets +1/+0 until end of turn."
  )

-- | Chill's AST, and its Oracle text.
chill :: (String, String)
chill =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Chill\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"EachPlayerEffect\",\"args\":[{\"_Players\":\"AnyPlayer\"},[{\"_PlayerEffect\":\"IncreaseSpellCost\",\"args\":[{\"_Spells\":\"IsColor\",\"args\":{\"_Color\":\"Red\"}},{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2}]}]}]]}]}",
    "Red spells cost {2} more to cast."
  )

-- | Index's AST, and its Oracle text.
index :: (String, String)
index =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Index\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Sorcery\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"LookAtTheTopNumberCardsOfLibrary\",\"args\":[{\"_GameNumber\":\"Integer\",\"args\":5},[{\"_LookAtTopOfLibraryAction\":\"PutTheRemainingCardsOnTopOfLibraryInAnyOrder\"}]]}]}}]}",
    "Look at the top five cards of your library, then put them back in any order."
  )

-- | Kird Ape's AST, and its Oracle text.
kirdApe :: (String, String)
kirdApe =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Kird Ape\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Ape\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"ControlsA\",\"args\":{\"_Permanents\":\"IsLandType\",\"args\":\"Forest\"}}]},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[1,2]}]]}]]}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}",
    "This creature gets +1/+2 as long as you control a Forest."
  )

-- | Wu Admiral's AST, and its Oracle text.
wuAdmiral :: (String, String)
wuAdmiral =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Wu Admiral\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Human\",\"Soldier\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":4},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"APlayerPassesFilter\",\"args\":[{\"_Players\":\"Opponent\"},{\"_Players\":\"ControlsA\",\"args\":{\"_Permanents\":\"IsLandType\",\"args\":\"Island\"}}]},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[1,1]}]]}]]}],\"CardPT\":{\"Power\":3,\"Toughness\":3}}",
    "This creature gets +1/+1 as long as an opponent controls an Island."
  )

-- | Castle Raptors's AST, and its Oracle text.
castleRaptors :: (String, String)
castleRaptors =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Castle Raptors\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Bird\",\"Soldier\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":4},{\"_ManaSymbol\":\"ManaCostW\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"PermanentPassesFilter\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},{\"_Permanents\":\"IsUntapped\"}]},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[0,2]}]]}]]}],\"CardPT\":{\"Power\":3,\"Toughness\":3}}",
    "Flying\nAs long as this creature is untapped, it gets +0/+2."
  )

-- | Crystal Ball's AST, and its Oracle text.
crystalBall :: (String, String)
crystalBall =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Crystal Ball\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Artifact\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3}],\"Rules\":[{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"And\",\"args\":[{\"_Cost\":\"PayMana\",\"args\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1}]},{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"Scry\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}}]}]}]}",
    "{1}, {T}: Scry 2. (Look at the top two cards of your library, then put any number of them on the bottom and the rest on top in any order.)"
  )

-- | Phantom Warrior's AST, and its Oracle text.
phantomWarrior :: (String, String)
phantomWarrior =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Phantom Warrior\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Illusion\",\"Warrior\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostU\"},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"PermanentRuleEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_PermanentRule\":\"CantBeBlocked\"}]]}],\"CardPT\":{\"Power\":2,\"Toughness\":2}}",
    "This creature can't be blocked."
  )

-- | Bog Rats's AST, and its Oracle text.
bogRats :: (String, String)
bogRats =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Bog Rats\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Rat\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"PermanentRuleEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_PermanentRule\":\"CantBeBlockedByDefenders\",\"args\":{\"_Permanents\":\"IsCreatureType\",\"args\":\"Wall\"}}]]}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}",
    "This creature can't be blocked by Walls."
  )

-- | Invisibility's AST, and its Oracle text.
invisibility :: (String, String)
invisibility =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Invisibility\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Enchantment\"],\"Subtypes\":[\"Aura\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostU\"},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"EnchantPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}},{\"_Rule\":\"PermanentRuleEffect\",\"args\":[{\"_Permanent\":\"HostPermanent\"},[{\"_PermanentRule\":\"CantBeBlockedExceptByDefenders\",\"args\":{\"_Permanents\":\"IsCreatureType\",\"args\":\"Wall\"}}]]}]}",
    "Enchant creature\nEnchanted creature can't be blocked except by Walls."
  )

-- | Zhuge Jin, Wu Strategist's AST, and its Oracle text.
zhugeJin :: (String, String)
zhugeJin =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Zhuge Jin, Wu Strategist\",\"Typeline\":{\"Supertypes\":[\"Legendary\"],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Human\",\"Advisor\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostU\"},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"ActivatedWithModifiers\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"Targeted\",\"args\":[[{\"_Target\":\"TargetPermanent\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}}],{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"CreatePermanentRuleEffectUntil\",\"args\":[{\"_Permanent\":\"Ref_TargetPermanent\"},[{\"_PermanentRule\":\"CantBeBlocked\"}],{\"_Expiration\":\"UntilEndOfTurn\"}]}]}]},{\"_ActivateModifier\":\"ActivateOnlyIf\",\"args\":{\"_Condition\":\"And\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"IsTheirTurn\"}]},{\"_Condition\":\"IsBeforeAttackersDeclared\"}]}}]}],\"CardPT\":{\"Power\":1,\"Toughness\":1}}",
    "{T}: Target creature can't be blocked this turn. Activate only during your turn, before attackers are declared."
  )

-- | Gaelicat's AST, and its Oracle text.
gaelicat :: (String, String)
gaelicat =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Gaelicat\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Cat\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":2},{\"_ManaSymbol\":\"ManaCostW\"}],\"Rules\":[{\"_Rule\":\"Flying\"},{\"_Rule\":\"Vigilance\"},{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"ControlsNum\",\"args\":[{\"_Comparison\":\"GreaterThanOrEqualTo\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Artifact\"}]}]},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,0]}]]}]]}],\"CardPT\":{\"Power\":1,\"Toughness\":3}}",
    "Flying, vigilance\nAs long as you control two or more artifacts, this creature gets +2/+0."
  )

-- | Anurid Barkripper's AST, and its Oracle text.
anuridBarkripper :: (String, String)
anuridBarkripper =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Anurid Barkripper\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Frog\",\"Beast\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostG\"},{\"_ManaSymbol\":\"ManaCostG\"}],\"Rules\":[{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"NumCardsInGraveyardIs\",\"args\":{\"_Comparison\":\"GreaterThanOrEqualTo\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":7}}}]},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AdjustPT\",\"args\":[2,2]}]]}]]}],\"CardPT\":{\"Power\":2,\"Toughness\":2}}",
    "Threshold \8212 This creature gets +2/+2 as long as there are seven or more cards in your graveyard."
  )

-- | Blood Burglar's AST, and its Oracle text.
bloodBurglar :: (String, String)
bloodBurglar =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Blood Burglar\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Vampire\",\"Rogue\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostB\"}],\"Rules\":[{\"_Rule\":\"If\",\"args\":[{\"_Condition\":\"IsPlayersTurn\",\"args\":{\"_Player\":\"You\"}},[{\"_Rule\":\"PermanentLayerEffect\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_StaticLayerEffect\":\"AddAbility\",\"args\":[{\"_Rule\":\"Lifelink\"}]}]]}]]}],\"CardPT\":{\"Power\":2,\"Toughness\":2}}",
    "During your turn, this creature has lifelink.(Damage dealt by this creature also causes you to gain that much life.)"
  )

-- | Protege's Awakening's AST, and its Oracle text.
protegesAwakening :: (String, String)
protegesAwakening =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Protege's Awakening\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Sorcery\"],\"Subtypes\":[]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":3},{\"_ManaSymbol\":\"ManaCostU\"}],\"Rules\":[{\"_Rule\":\"SpellActions\",\"args\":{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"EmpowerJace\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":6}},{\"_Action\":\"DrawACard\"}]}}]}",
    "Empower Jace 6. (Put six loyalty counters on a Jace token you control. If you don't control one, first create a blue Jace planeswalker token with \"[\8722\&1]: Surveil 1\" and \"[\8722\&3]: Draw a card.\")\nDraw a card."
  )

-- | Deserted Beach's AST, and its Oracle text.
desertedBeach :: (String, String)
desertedBeach =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Deserted Beach\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Land\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"AsPermanentEnters\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_ReplacementActionWouldEnter\":\"Unless\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"ControlsNum\",\"args\":[{\"_Comparison\":\"GreaterThanOrEqualTo\",\"args\":{\"_GameNumber\":\"Integer\",\"args\":2}},{\"_Permanents\":\"And\",\"args\":[{\"_Permanents\":\"Other\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Land\"}]}]}]},[{\"_ReplacementActionWouldEnter\":\"EntersTapped\"}]]}]]},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AddMana\",\"args\":{\"_ManaProduce\":\"Or\",\"args\":[{\"_ManaProduce\":\"ManaProduceW\"},{\"_ManaProduce\":\"ManaProduceU\"}]}}]}]}]}",
    "This land enters tapped unless you control two or more other lands.\n{T}: Add {W} or {U}."
  )

-- | Fatehold Annex's AST, and its Oracle text.
fateholdAnnex :: (String, String)
fateholdAnnex =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Fatehold Annex\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Land\"],\"Subtypes\":[]},\"Rules\":[{\"_Rule\":\"AsPermanentEnters\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},[{\"_ReplacementActionWouldEnter\":\"Unless\",\"args\":[{\"_Condition\":\"PlayerPassesFilter\",\"args\":[{\"_Player\":\"You\"},{\"_Players\":\"ControlsA\",\"args\":{\"_Permanents\":\"IsCardtype\",\"args\":\"Planeswalker\"}}]},[{\"_ReplacementActionWouldEnter\":\"EntersTapped\"}]]}]]},{\"_Rule\":\"Activated\",\"args\":[{\"_Cost\":\"TapPermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"AddMana\",\"args\":{\"_ManaProduce\":\"Or\",\"args\":[{\"_ManaProduce\":\"ManaProduceW\"},{\"_ManaProduce\":\"ManaProduceU\"}]}}]}]}]}",
    "This land enters tapped unless you control a planeswalker.\n{T}: Add {W} or {U}."
  )

-- | Ornery Goblin's AST, and its Oracle text.
orneryGoblin :: (String, String)
orneryGoblin =
  ( "{\"_OracleCard\":\"Card\",\"Name\":\"Ornery Goblin\",\"Typeline\":{\"Supertypes\":[],\"Cardtypes\":[\"Creature\"],\"Subtypes\":[\"Goblin\",\"Warrior\"]},\"ManaCost\":[{\"_ManaSymbol\":\"ManaCostGeneric\",\"args\":1},{\"_ManaSymbol\":\"ManaCostR\"}],\"Rules\":[{\"_Rule\":\"TriggerA\",\"args\":[{\"_Trigger\":\"Or\",\"args\":[{\"_Trigger\":\"WhenACreatureBlocksACreature\",\"args\":[{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]},{\"_Trigger\":\"WhenACreatureBecomesBlockedByACreature\",\"args\":[{\"_Permanents\":\"SinglePermanent\",\"args\":{\"_Permanent\":\"ThisPermanent\"}},{\"_Permanents\":\"IsCardtype\",\"args\":\"Creature\"}]}]},{\"_Actions\":\"ActionList\",\"args\":[{\"_Action\":\"PermanentDealsDamage\",\"args\":[{\"_Permanent\":\"ThisPermanent\"},{\"_GameNumber\":\"Integer\",\"args\":1},{\"_DamageRecipient\":\"Permanent\",\"args\":{\"_Permanent\":\"Trigger_ThatOtherPermanent\"}}]}]}]}],\"CardPT\":{\"Power\":2,\"Toughness\":1}}",
    "Whenever this creature blocks or becomes blocked by a creature, this creature deals 1 damage to that creature."
  )
