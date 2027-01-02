{-# LANGUAGE Safe #-}

-- Covers Parun.Oracle and its modules on hand-built cards. Parun.IngestSpec
-- checks it against the pool and the keyword codec.
module Parun.OracleSpec where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AffectedUnless as AffectedUnless
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.AttackTrigger as AttackTrigger
import qualified Parun.Types.AttackerTrigger as AttackerTrigger
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.BlightCost as BlightCost
import qualified Parun.Types.BlockCount as BlockCount
import qualified Parun.Types.BlockRole as BlockRole
import qualified Parun.Types.BlockTrigger as BlockTrigger
import qualified Parun.Types.CantBeBlockedBy as CantBeBlockedBy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastingCosts as CastingCosts
import qualified Parun.Types.Casualty as Casualty
import qualified Parun.Types.CharacteristicColors as CharacteristicColors
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChooseBetween as ChooseBetween
import qualified Parun.Types.ChooseInstead as ChooseInstead
import qualified Parun.Types.ChoosePawprints as ChoosePawprints
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CoinReading as CoinReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorWording as ColorWording
import qualified Parun.Types.CombatRestriction as CombatRestriction
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Compares as Compares
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.CostDirection as CostDirection
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostPortion as CostPortion
import qualified Parun.Types.CostReduction as CostReduction
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.Count as Count
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.Counter as Counter
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.CountersOnPayer as CountersOnPayer
import qualified Parun.Types.CountersOnThis as CountersOnThis
import qualified Parun.Types.Create as Create
import qualified Parun.Types.Crew as Crew
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.DeckLimit as DeckLimit
import qualified Parun.Types.Destroy as Destroy
import qualified Parun.Types.DestructionR as DestructionR
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.ForbidBeingBlocked as ForbidBeingBlocked
import qualified Parun.Types.GainControl as GainControl
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GroupQuantifier as GroupQuantifier
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.IfTaken as IfTaken
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.LeavesTrigger as LeavesTrigger
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpent as ManaSpent
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Mill as Mill
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeListing as ModeListing
import qualified Parun.Types.ModeMemory as ModeMemory
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyPowerToughness as ModifyPowerToughness
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.MoveThisFrom as MoveThisFrom
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.OrElse as OrElse
import qualified Parun.Types.OwnedZone as OwnedZone
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PayBranch as PayBranch
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PayObligation as PayObligation
import qualified Parun.Types.PayerGrouping as PayerGrouping
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.PermanentPartner as PermanentPartner
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerCostAction as PlayerCostAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PlayersActCost as PlayersActCost
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.Power as Power
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Prohibit as Prohibit
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.PutCounters as PutCounters
import qualified Parun.Types.PutCountersPart as PutCountersPart
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Replace as Replace
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.Sacrifice as Sacrifice
import qualified Parun.Types.SacrificeEffect as SacrificeEffect
import qualified Parun.Types.Sacrificer as Sacrificer
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Search as Search
import qualified Parun.Types.SearchDestination as SearchDestination
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotCount as SlotCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpellCast as SpellCast
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Tap as Tap
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetCount as TargetCount
import qualified Parun.Types.TargetSlot as TargetSlot
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.Times as Times
import qualified Parun.Types.Together as Together
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.TurnTrait as TurnTrait
import qualified Parun.Types.TurnsSince as TurnsSince
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger
import qualified Parun.Types.Untap as Untap
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Ward as Ward
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR
import qualified Parun.Types.ZoneScope as ZoneScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Oracle" $ do
  Spec.it s "normalise drops reminder text and splits a keyword line" $ do
    Spec.assertEq s (fmap Text.pack ["flying", "trample", "vigilance"]) (Normalise.normalise TypeLine.empty x (Text.pack "Flying, vigilance\nTrample (This creature can deal excess combat damage.)"))
    Spec.assertEq s [] (Normalise.normalise TypeLine.empty x (Text.pack "({T}: Add {G}.)"))
    Spec.assertEq s [Text.pack "you get {e} equal to its power."] (Normalise.normalise TypeLine.empty x (Text.pack "You get {E} (an energy counter) equal to its power (as it resolves)."))
    Spec.assertEq s (fmap Text.pack ["haste", "horsemanship"]) (Normalise.normalise TypeLine.empty x (Text.pack "Haste; horsemanship (This creature can't be blocked except by creatures with horsemanship.)"))

  Spec.it s "CR 207.2a reminders cuts out nested reminder text, and a line break inside one" $ do
    let cut text = let pieces = Text.Extra.reminders (Text.pack text) in (fmap (fmap Text.unpack) pieces, Text.unpack (Text.Extra.withoutReminders (Text.pack text)))
    Spec.assertEqWith s "nested" (cut "Flash (Any time (even now).) here") ([(False, "Flash"), (True, " (Any time (even now).)"), (False, " here")], "Flash here")
    Spec.assertEqWith s "over a line break" (cut "(As\nstep.)\nDraw.") ([(True, "(As"), (False, "\n"), (True, "step.)"), (False, "\n"), (False, "Draw.")], "\n\nDraw.")

  -- CR 207.2c / 207.2d / 715.2: a flavor word goes, past a mode's bullet too,
  -- an ability word or a chapter numeral stays, and so does a dash that heads
  -- no phrase.
  Spec.it s "withoutFlavorWords drops a flavor word alone" $ do
    let kept = Text.pack "Enrage \8212 Whenever this creature is dealt damage, draw a card.\nI \8212 Draw a card.\nAt the beginning of combat, each opponent faces a villainous choice \8212 Draw a card."
    Spec.assertEq s kept (Normalise.withoutFlavorWords kept)
    Spec.assertEq s (Text.pack "Whenever ~ attacks, draw a card.\n{1}: Draw a card.") (Normalise.withoutFlavorWords (Text.pack "Do You Like Squirrels? \8212 Whenever ~ attacks, draw a card.\nI LOVE Squirrels! \8212 {1}: Draw a card."))
    Spec.assertEq s (Text.pack "\8226 Draw a card.\n\8226 {1} \8212 Draw a card.") (Normalise.withoutFlavorWords (Text.pack "\8226 Technopathy \8212 Draw a card.\n\8226 {1} \8212 Draw a card."))
    Spec.assertEq s (Text.pack "Whenever ~ attacks, choose one \8212\n\8226 Draw a card.") (Normalise.withoutFlavorWords (Text.pack "Whenever ~ attacks, choose one\8212\n\8226 Burn the village \8212 Draw a card."))
    let choice = Text.pack "IV \8212 Target opponent faces a villainous choice \8212 Draw a card."
    Spec.assertEq s (Text.pack "II, III \8212 Draw a card.") (Normalise.withoutFlavorWords (Text.pack "II, III \8212 Gestalt Mode \8212 Draw a card."))
    Spec.assertEq s (Text.pack "8+ | Draw a card.") (Normalise.withoutFlavorWords (Text.pack "8+ | Multivector Assault Mode \8212 Draw a card."))
    Spec.assertEq s (Text.pack "Suspend 17\8212{0}") (Normalise.withoutFlavorWords (Text.pack "Suspend 17 \8212 {0}"))
    Spec.assertEq s (Text.pack "Fixed commander ninjutsu\8212{B}{B}, Discard a card. (Reminder.)") (Normalise.withoutFlavorWords (Text.pack "Fixed commander ninjutsu \8212 {B}{B}, Discard a card (Reminder.)"))
    Spec.assertEq s choice (Normalise.withoutFlavorWords choice)

  -- CR 201.5 / 201.5c / 700.7: a card names itself by its name, a legendary one by
  -- the part before the comma, the word before " of " or its first and last
  -- words, and newer Oracle text as "this creature".
  Spec.it s "normalise writes every self-reference alike, and only whole words" $ do
    let rograkh = CardName.MkCardName (Text.pack "Rograkh, Son of Rohgahh")
        shock = CardName.MkCardName (Text.pack "Shock")
        kiora = CardName.MkCardName (Text.pack "Kiora of Fire and Ashes")
    Spec.assertEq s (Normalise.normalise TypeLine.empty rograkh (Text.pack "Rograkh, Son of Rohgahh deals 1 damage.")) (Normalise.normalise TypeLine.empty rograkh (Text.pack "Rograkh deals 1 damage."))
    Spec.assertEq s [Text.pack "when ~ enters"] (Normalise.normalise TypeLine.empty kiora (Text.pack "When Kiora enters"))
    Spec.assertEq s [Text.pack "whenever ~ attacks"] (Normalise.normalise TypeLine.empty (CardName.MkCardName (Text.pack "Captain James T. Kirk")) (Text.pack "Whenever Captain Kirk attacks"))
    Spec.assertEq s (Normalise.normalise TypeLine.empty rograkh (Text.pack "Rograkh deals 1 damage.")) (Normalise.normalise TypeLine.empty rograkh (Text.pack "This creature deals 1 damage."))
    Spec.assertEq s [Text.pack "~ deals 2 damage to any target."] (Normalise.normalise TypeLine.empty shock (Text.pack "Shock deals 2 damage to any target."))
    Spec.assertEq s [Text.pack "shockwave."] (Normalise.normalise TypeLine.empty shock (Text.pack "Shockwave."))

  -- CR 201.5c: a legendary card or a planeswalker by its first name, where that is
  -- not a word its text uses for something else.
  Spec.it s "normalise takes a first name for the card, and no other word" $ do
    let legend = TypeLine.empty {TypeLine.supertypes = Set.singleton (Supertype.Listed ListedSupertype.Legendary)}
        ajani = TypeLine.empty {TypeLine.types = Set.singleton CardType.Planeswalker, TypeLine.subtypes = [Subtype.Listed ListedSubtype.Ajani]}
        said line name text = Normalise.normalise line (CardName.MkCardName (Text.pack name)) (Text.pack text)
        reads_ line name text expected = Spec.assertEqWith s name (said line name text) [Text.pack expected]
    reads_ legend "Zurgo Helmsmasher" "Zurgo attacks each combat if able." "~ attacks each combat if able."
    reads_ legend "Ezio Auditore da Firenze" "Whenever Ezio deals combat damage to a player" "whenever ~ deals combat damage to a player"
    reads_ legend "Tor Wauki the Younger" "Tor Wauki deals 2 damage to any target." "~ deals 2 damage to any target."
    reads_ legend "Shang-Chi and the Ten Rings" "Put a +1/+1 counter on Shang-Chi." "put a +1/+1 counter on ~."
    reads_ ajani "Ajani Resolute" "Put a loyalty counter on Ajani." "put a loyalty counter on ~."
    reads_ ajani "Ajani Resolute" "Create a token named Ajani's Pridemate." "create a token named ajani's pridemate."
    reads_ legend "Dragon Cultist" "Create a 4/4 red Dragon creature token." "create a 4/4 red dragon creature token."
    reads_ legend "Don Andres, the Renegade" "Each creature you control but don't own" "each creature you control but don't own"
    reads_ legend "Space Beleren" "Space sculptor" "space sculptor"
    reads_ legend "The Ring" "Draw the top card." "draw the top card."
    reads_ TypeLine.empty "Goblin Assassin" "Whenever this creature or another Goblin enters" "whenever ~ or another goblin enters"
    reads_ TypeLine.empty "Mana Leak" "Add one mana." "add one mana."

  Spec.it s "render prints one keyword per line, and nothing for a vanilla face" $ do
    Spec.assertEq s (Just (Text.pack "Flying\nVigilance")) (Oracle.render (card Layout.Normal [[Keyword.Flying, Keyword.Vigilance]]))
    Spec.assertEq s (Just Text.empty) (Oracle.render (card Layout.Normal [[]]))

  -- CR 709.1, CR 713.1b, CR 723.2: each face prints its own text, and a meld
  -- card has the one.
  Spec.it s "render answers only for as many faces as the layout has" $ do
    Spec.assertEq s Nothing (Oracle.render (card Layout.Normal [[Keyword.Flying], [Keyword.Flying]]))
    Spec.assertEq s Nothing (Oracle.render (card Layout.Split [[Keyword.Flying]]))
    Foldable.for_ [Layout.Split, Layout.Room Nothing, Layout.Flip, Layout.Adventure, Layout.Omen, Layout.Preparation, Layout.Transforming, Layout.ModalDoubleFaced] $ \layout ->
      Spec.assertEqWith s (show layout) (Just (Text.pack "Flying\n//\nVigilance")) (Oracle.render (card layout [[Keyword.Flying], [Keyword.Vigilance]]))
    let meld = Layout.Meld (CardName.MkCardName (Text.pack "Shock"))
    Spec.assertEq s (Just (Text.pack "Flying")) (Oracle.render (card meld [[Keyword.Flying]]))
    Spec.assertEq s Nothing (Oracle.render (card meld [[Keyword.Flying], [Keyword.Vigilance]]))

  -- CR 702: a keyword's number or cost follows it, a cost of more than mana
  -- after a dash; a quality reads as a colour's name or a plural.
  Spec.it s "render prints a keyword with its payload" $ do
    Spec.assertEq s (Just (Text.pack "Rampage 2")) (Oracle.render (card Layout.Normal [[Keyword.Rampage 2]]))
    Spec.assertEq s (Just (Text.pack "Echo {1}{G}")) (Oracle.render (card Layout.Normal [[Keyword.Echo (Echo.MkEcho (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, green])) []) Nothing)]]))
    Spec.assertEq s (Just (Text.pack "Ward\8212Pay 3 life.")) (Oracle.render (card Layout.Normal [[Keyword.Ward (Ward.MkWard (NonEmpty.singleton (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.PayLife (CostAmount.Fixed 3)])) Nothing)]]))
    Spec.assertEq s (Just (Text.pack "Hexproof from activated and triggered abilities")) (Oracle.render (card Layout.Normal [[Keyword.Hexproof (Just Filter.IsAbility)]]))
    Spec.assertEq s (Just (Text.pack "Protection from red")) (Oracle.render (card Layout.Normal [[Keyword.Protection (Protection.MkProtection (Filter.HasColor Color.Red) Nothing)]]))
    Spec.assertEq s (Just (Text.pack "Affinity for artifacts")) (Oracle.render (card Layout.Normal [[Keyword.Affinity (Filter.HasCardType CardType.Artifact)]]))
    Spec.assertEq s (Just (Text.pack "Nonbasic landwalk")) (Oracle.render (card Layout.Normal [[Keyword.Landwalk (Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)))]]))

  -- CR 602.5b: a rider printed after equip is a sentence of its own, Leather
  -- Armor's after a mana cost and Shredder's Armor's after a sentence.
  Spec.it s "render prints an equip ability's once-each-turn rider" $ do
    let equip cost = Keyword.Equip (Equip.MkEquip cost [] Nothing Nothing EquipTarget.Creature (Just 1))
        another = Filter.And [Filter.Not Filter.IsSource, Filter.Not (Filter.HasCardType CardType.Land)]
    Spec.assertEq s (Just (Text.pack "Equip {0}. Activate only once each turn.")) (Oracle.render (card Layout.Normal [[equip (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 0])) [])]]))
    Spec.assertEq
      s
      (Just (Text.pack "Equip\8212Sacrifice another nonland permanent. Activate only once each turn."))
      (Oracle.render (card Layout.Normal [[equip (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) another Set.empty)])]]))

  -- CR 602.2b: a choice inside equip's cost is a sentence after the dash,
  -- Bloodthorn Flail's.
  Spec.it s "render prints a choice inside an equip cost" $ do
    let three = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) []
        discarding = Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.And []) CardSelection.ByChoice Nothing Set.empty)]
        equip = Keyword.Equip (Equip.MkEquip (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) [three :| [discarding]] Nothing Nothing EquipTarget.Creature Nothing)
    Spec.assertEq s (Just (Text.pack "Equip\8212Pay {3} or discard a card.")) (Oracle.render (card Layout.Normal [[equip]]))

  -- CR 602.5b: crew's rider, Luxurious Locomotive's, likewise.
  Spec.it s "render prints a crew ability's once-each-turn rider" $ do
    Spec.assertEq s (Just (Text.pack "Crew 1. Activate only once each turn.")) (Oracle.render (card Layout.Normal [[Keyword.Crew (Crew.MkCrew 1 (Just 1))]]))
    Spec.assertEq s (Just (Text.pack "Crew 3")) (Oracle.render (card Layout.Normal [[Keyword.Crew (Crew.MkCrew 3 Nothing)]]))

  -- CR 702.153a / 707.9b: casualty's N or X, and the copy's exceptions as a
  -- sentence of their own (Ob Nixilis, the Adversary).
  Spec.it s "render prints casualty X and its copy's exceptions" $ do
    Spec.assertEq s (Just (Text.pack "Casualty 2")) (Oracle.render (card Layout.Normal [[Keyword.Casualty (Casualty.MkCasualty (Just 2) Set.empty Nothing)]]))
    Spec.assertEq
      s
      (Just (Text.pack "Casualty X. The copy isn't legendary and has starting loyalty X."))
      (Oracle.render (card Layout.Normal [[Keyword.Casualty (Casualty.MkCasualty Nothing (Set.singleton (Supertype.Listed ListedSupertype.Legendary)) (Just Loyalty.Variable))]]))

  -- CR 100.2a: a card's own deck limit, named by the card itself.
  Spec.it s "render prints a deck limit" $ do
    Spec.assertEq s (Just (Text.pack "A deck can have up to nine cards named Spark.")) (Oracle.render (withFace (\f -> f {Face.deckLimit = Just (DeckLimit.UpTo 9)})))
    Spec.assertEq s (Just (Text.pack "A deck can have any number of cards named Spark.")) (Oracle.render (withFace (\f -> f {Face.deckLimit = Just DeckLimit.AnyNumber})))

  -- CR 602.1a: "[Cost]: [Effect.]"; CR 107.5's {T}; CR 106.1's mana.
  Spec.it s "render prints an activated mana ability" $ do
    let ability = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (addMana 1)
        twice = activated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) [CostComponent.TapThis, CostComponent.SacrificeThis]) (addMana 2)
    Spec.assertEq s (Just (Text.pack "{T}: Add {G}.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [ability]})))
    Spec.assertEq s (Just (Text.pack "{1}, {T}, Sacrifice Spark: Add {G}{G}.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [twice]})))

  -- CR 120.1 / 115.4: the source deals the damage, to "any target".
  Spec.it s "render prints a damage spell" $ do
    let bolt = spell [clause [damage [(target, 3)]]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s (Just (Text.pack "Spark deals 3 damage to any target.")) (Oracle.render bolt)
    let char = spell [clause [damage [(target, 4), (you, 2)]]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s (Just (Text.pack "Spark deals 4 damage to any target and 2 damage to you.")) (Oracle.render char)

  -- CR 601.2d: damage divided among a slot's targets.
  Spec.it s "render prints damage divided among targets" $ do
    let slot = (TargetSlot.required Pool.AnyTarget Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 1 (Just 3)), TargetSlot.divided = Just (Quantity.Literal 3)}
        arc = spell [clause [Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot target) (Quantity.Share target))) Nothing Nothing Nothing Nothing Nothing Nothing False False)]] [(target, slot)]
    Spec.assertEq s (Just (Text.pack "Spark deals 3 damage divided as you choose among one, two, or three targets.")) (Oracle.render arc)

  -- CR 701.8 / 608.2c: "destroy", and "can't be regenerated" after it; the
  -- type adjective before the colour one, as Terror prints them.
  Spec.it s "render prints a destroy spell and its filter" $ do
    let terror = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.CantBeRegenerated]] [(target, TargetSlot.required Pool.Creatures (Just (Filter.And [Filter.Not (Filter.HasColor Color.Black), Filter.Not (Filter.HasCardType CardType.Artifact)])))]
    Spec.assertEq s (Just (Text.pack "Destroy target nonartifact, nonblack creature. It can't be regenerated.")) (Oracle.render terror)
    let wrath = spell [clause [destroy (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Regenerability.CantBeRegenerated]] []
    Spec.assertEq s (Just (Text.pack "Destroy all creatures. They can't be regenerated.")) (Oracle.render wrath)
    let salt = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable]] [(target, (TargetSlot.required Pool.Permanents (Just (Filter.HasCardType CardType.Land))) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2))})]
    Spec.assertEq s (Just (Text.pack "Destroy two target lands.")) (Oracle.render salt)

  -- "You" is left out of a sentence of its own and kept before "and", where
  -- older Oracle text may differ; the cases below are the variations a second
  -- instruction or another player's brings.
  Spec.it s "render leaves out a lone you and keeps one before and" $ do
    let divination = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 2]] []
    Spec.assertEq s [[Text.pack "Draw two cards.", Text.pack "You draw two cards."]] (Oracle.abilities divination)
    let craving = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 3, loseLife (PlayerRef.Relative PlayerRelation.You) 3]] []
    Spec.assertEq s [[Text.pack "You draw three cards and you lose 3 life.", Text.pack "You draw three cards and lose 3 life.", Text.pack "Draw three cards, then lose 3 life.", Text.pack "Draw three cards, then you lose 3 life.", Text.pack "Draw three cards. You lose 3 life.", Text.pack "Draw three cards.\nYou lose 3 life.", Text.pack "Draw three cards. Then you lose 3 life.", Text.pack "Draw three cards and you lose 3 life.", Text.pack "You draw three cards. You lose 3 life.", Text.pack "You draw three cards.\nYou lose 3 life.", Text.pack "Draw three cards.\nThen you lose 3 life.", Text.pack "You draw three cards. Then you lose 3 life.", Text.pack "You draw three cards.\nThen you lose 3 life.", Text.pack "You draw three cards, then lose 3 life.", Text.pack "You draw three cards, then you lose 3 life."]] (Oracle.abilities craving)
    let insurance = spell [clause [loseLife (PlayerRef.InSlot target) 2, draw (PlayerRef.Relative PlayerRelation.You) 1]] [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s [[Text.pack "Target player loses 2 life. Draw a card.", Text.pack "Target player loses 2 life.\nDraw a card.", Text.pack "Target player loses 2 life. Then draw a card.", Text.pack "Target player loses 2 life. You draw a card.", Text.pack "Target player loses 2 life.\nYou draw a card.", Text.pack "Target player loses 2 life. Then you draw a card.", Text.pack "Target player loses 2 life and you draw a card.", Text.pack "Target player loses 2 life, then draw a card.", Text.pack "Target player loses 2 life.\nThen draw a card.", Text.pack "Target player loses 2 life.\nThen you draw a card.", Text.pack "Target player loses 2 life and draw a card.", Text.pack "Target player loses 2 life, then you draw a card."]] (Oracle.abilities insurance)
    -- One instruction to "you" and another player reads "each" (Commander
    -- William Riker); two instructions do not (CR 121.2c).
    let riker = spell [clause [draw (PlayerRef.Together (PlayerRef.Relative PlayerRelation.You :| [PlayerRef.InSlot target])) 2]] [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s [[Text.pack "You and target player each draw two cards."]] (Oracle.abilities riker)
    let split = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 2, draw (PlayerRef.InSlot target) 2]] [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertBool s (not (Foldable.any (Foldable.any (Text.isInfixOf (Text.pack " each "))) (Oracle.abilities split))) "two instructions read each"

  -- CR 113.2c: text pairs with a card's abilities as a multiset, each ability in
  -- one of its own wordings. This tool pairs a spell's instructions as one unit,
  -- even across paragraphs (Bargain).
  Spec.it s "says matches each ability against its own wordings" $ do
    let ring = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (addMana 1)
        tomb = ring {ActivatedAbility.modal = payload [clause [addMana 1, damage [(you, 2)]]] []}
        insurance = payload [clause [loseLife (PlayerRef.InSlot target) 2, draw (PlayerRef.Relative PlayerRelation.You) 1]] [(target, TargetSlot.required Pool.Players Nothing)]
        both = withFace (\f -> f {Face.keywords = Map.fromList [(Keyword.Flying, 1), (Keyword.Vigilance, 1)], Face.activatedAbilities = [tomb], Face.spell = insurance})
        rest = "Target player loses 2 life.\nDraw a card.\n{T}: Add {G}. Then Spark deals 2 damage to you.\n"
    Spec.assertEq s [1, 1, 12, 8] (fmap Foldable.length (Oracle.abilities both))
    Spec.assertEq s (Just (Text.pack "Flying\nVigilance\nTarget player loses 2 life. Draw a card.\n{T}: Add {G}. Spark deals 2 damage to you.")) (Oracle.render both)
    Spec.assertBool s (Oracle.says both spark (Text.pack (rest <> "Flying, vigilance"))) "every ability unsaid"
    Spec.assertBool s (not (Oracle.says both spark (Text.pack (rest <> "Flying")))) "an ability left out said"
    Spec.assertBool s (not (Oracle.says both spark (Text.pack (rest <> "Flying, vigilance, trample")))) "an ability added said"
    let partly = withFace (\f -> f {Face.keywords = Map.singleton Keyword.Flying 1, Face.activatedAbilities = [tomb], Face.anteOnly = True})
    Spec.assertEq s Nothing (Oracle.render partly)
    Spec.assertBool s (not (Oracle.says partly spark (Text.pack "Flying\n{T}: Add {G}. Spark deals 2 damage to you."))) "a card not rendered in full said"

  Spec.it s "described says which part of a face each ability is read from" $ do
    let ring = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (addMana 1)
        kinds change = foldMap (fmap (\a -> (Oracle.kind a, Foldable.null (Oracle.wordings a))) . Oracle.described) (Card.faces (withFace change))
    Spec.assertEq s [(Oracle.Keyword, False), (Oracle.Keyword, False), (Oracle.Activated, False)] (kinds (\f -> f {Face.keywords = Map.fromList [(Keyword.Flying, 1), (Keyword.Vigilance, 1)], Face.activatedAbilities = [ring]}))
    Spec.assertEq s [(Oracle.Unread, True)] (kinds (\f -> f {Face.anteOnly = True}))
  Spec.it s "constructors skips string literals" $ do
    Spec.assertEq s (Set.fromList ["MkFoo", "Just", "Qux"]) (Oracle.constructors "MkFoo {name = \"Bar \\\"Baz\\\"\", x = Just Qux, y = fromList []}")
  Spec.it s "blockers counts constructors only unworded abilities hold" $ do
    let ability shown worded =
          Oracle.MkDescribed
            Oracle.Static
            shown
            (Monad.guard worded *> [Text.pack "Worded."])
    Spec.assertEq s (Map.fromList [("C", (1, 2)), ("D", (0, 1))]) (Oracle.blockers [ability "A B" True, ability "A C" False, ability "C D" False, ability "B" False, Oracle.MkDescribed Oracle.Unread "E" []])

  -- A second instruction for the same player drops the subject; for another
  -- player it is joined by "and" (Vampiric Feast), starts a sentence (Soul
  -- Shred), one opened by "Then" (Return of the Nightstalkers), or starts a
  -- paragraph (Bargain), as printings differ, "and" first.
  Spec.it s "render strings a clause's instructions together" $ do
    let sign = spell [clause [draw (PlayerRef.InSlot target) 2, loseLife (PlayerRef.InSlot target) 2]] [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s [[Text.pack "Target player draws two cards and loses 2 life.", Text.pack "Target player draws two cards, then loses 2 life.", Text.pack "Target player draws two cards. That player loses 2 life.", Text.pack "Target player draws two cards.\nThat player loses 2 life.", Text.pack "Target player draws two cards. They lose 2 life.", Text.pack "Target player draws two cards.\nThey lose 2 life.", Text.pack "Target player draws two cards. Then that player loses 2 life.", Text.pack "Target player draws two cards.\nThen that player loses 2 life.", Text.pack "Target player draws two cards. Then they lose 2 life.", Text.pack "Target player draws two cards.\nThen they lose 2 life.", Text.pack "Target player draws two cards and that player loses 2 life.", Text.pack "Target player draws two cards and they lose 2 life.", Text.pack "Target player draws two cards, then that player loses 2 life.", Text.pack "Target player draws two cards, then they lose 2 life."]] (Oracle.abilities sign)
    let feast = spell [clause [damage [(target, 4)], gainLife 4]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s [[Text.pack "Spark deals 4 damage to any target and you gain 4 life.", Text.pack "Spark deals 4 damage to any target. You gain 4 life.", Text.pack "Spark deals 4 damage to any target.\nYou gain 4 life.", Text.pack "Spark deals 4 damage to any target. Then you gain 4 life.", Text.pack "Spark deals 4 damage to any target.\nThen you gain 4 life.", Text.pack "Spark deals 4 damage to any target, then you gain 4 life."]] (Oracle.abilities feast)

  -- CR 601.2c: each target slot is announced once, so text naming a slot
  -- twice, or never, is not the mode's; a later instruction names it again
  -- only by a back-reference, which "target permanent or player" has none of.
  Spec.it s "render answers nothing for a mode naming a slot other than once" $ do
    let twice = spell [clause [damage [(target, 1)]], clause [damage [(target, 1)]]] [(target, TargetSlot.required (Pool.PermanentsAnd PermanentPartner.Players) Nothing)]
        never = spell [clause [gainLife 1]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s Nothing (Oracle.render twice)
    Spec.assertEq s Nothing (Oracle.render never)

  -- CR 608.2c: a replacing instruction of two sentences takes "instead" on
  -- the first, the one it replaces with, or after the condition (Toxic
  -- Stench), never after the second.
  Spec.it s "render ends an instruction's first sentence with instead or its condition" $ do
    let life comparison n = Just (Condition.Compares (Compares.MkCompares (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You)) comparison (Quantity.Literal n)))
        stench = spell [(clause [damage [(target, 1)]]) {Clause.condition = life Comparison.AtMost 13}, (clause [destroy (ObjectRef.InSlot target) Regenerability.CantBeRegenerated]) {Clause.condition = life Comparison.AtLeast 14}] [(target, TargetSlot.required Pool.Creatures Nothing)]
        says = Oracle.says stench spark . Text.pack . ("Spark deals 1 damage to target creature. " <>)
    Spec.assertBool s (says "If you have 14 or more life, destroy that creature instead. It can't be regenerated.") "led"
    Spec.assertBool s (says "If you have 14 or more life, instead destroy that creature. It can't be regenerated.") "opened"
    Spec.assertBool s (says "Destroy that creature instead if you have 14 or more life. It can't be regenerated.") "trailed"
    Spec.assertBool s (not (says "If you have 14 or more life, destroy that creature. It can't be regenerated instead.")) "last sentence"
    -- A trailing condition ends the first sentence likewise.
    let gated = spell [(clause [destroy (ObjectRef.InSlot target) Regenerability.CantBeRegenerated]) {Clause.condition = life Comparison.AtLeast 14}] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertBool s (Oracle.says gated spark (Text.pack "Destroy target creature if you have 14 or more life. It can't be regenerated.")) "if first"
    Spec.assertBool s (not (Oracle.says gated spark (Text.pack "Destroy target creature. It can't be regenerated if you have 14 or more life."))) "if last"

  -- CR 702.16a: protection from one quality per condition reads as one
  -- sentence before any wording of several (Dominaria's Judgment).
  Spec.it s "render lists gated protections in one sentence" $ do
    let life n = Just (Condition.Compares (Compares.MkCompares (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You)) Comparison.AtLeast (Quantity.Literal n)))
        mine = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
        from n color = (clause [modify mine Duration.UntilEndOfTurn (Modification.GainKeyword (Keyword.Protection (Protection.MkProtection (Filter.HasColor color) Nothing)))]) {Clause.condition = life n}
    Spec.assertEq s [[Text.pack "Until end of turn, creatures you control gain protection from white if you have 10 or more life and from blue if you have 20 or more life.", Text.pack "Until end of turn, all creatures you control gain protection from white if you have 10 or more life and from blue if you have 20 or more life.", Text.pack "Until end of turn, each creature you control gains protection from white if you have 10 or more life and from blue if you have 20 or more life."]] (fmap (take 3) (Oracle.abilities (spell [from 10 Color.White, from 20 Color.Blue] [])))
    Spec.assertEq s (Just (Text.pack "Until end of turn, creatures you control gain protection from white if you have 1 or more life, from blue if you have 2 or more life, and from black if you have 3 or more life.")) (Oracle.render (spell [from 1 Color.White, from 2 Color.Blue, from 3 Color.Black] []))

  -- CR 115.4: "any target" named again reads "that permanent or player"
  -- (Lightning Surge).
  Spec.it s "render names any target again as that permanent or player" $ do
    let twice = spell [clause [damage [(target, 1)]], clause [damage [(target, 2)]]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s (Just (Text.pack "Spark deals 1 damage to any target. Spark deals 2 damage to that permanent or player.")) (Oracle.render twice)

  -- Oracle text writes consecutive mana in one "Add" (Sol Ring) and ends the
  -- sentence there (Ancient Tomb), repeats an amount for a target (Brothers of
  -- Fire) and shares it among groups (Earthquake), and deals damage to "each
  -- of" several targets (Jagged Lightning).
  Spec.it s "render joins mana and damage as Oracle text does" $ do
    let ring = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (addMana 1)
        sol = ring {ActivatedAbility.modal = payload [clause [addMana 1, addMana 1]] []}
    Spec.assertEq s (Just (Text.pack "{T}: Add {G}{G}.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [sol]})))
    let brothers = spell [clause [damage [(target, 1), (you, 1)]]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s [[Text.pack "Spark deals 1 damage to any target and 1 damage to you.", Text.pack "Spark deals 1 damage to any target and you."]] (Oracle.abilities brothers)
    let tomb = ring {ActivatedAbility.modal = payload [clause [addMana 1, damage [(you, 2)]]] []}
    Spec.assertEq s [[Text.pack "{T}: Add {G}. Spark deals 2 damage to you.", Text.pack "{T}: Add {G}. Then Spark deals 2 damage to you.", Text.pack "{T}: Add {G}. It deals 2 damage to you.", Text.pack "{T}: Add {G}. Then it deals 2 damage to you.", Text.pack "{T}: Add {G} and Spark deals 2 damage to you.", Text.pack "{T}: Add {G} and it deals 2 damage to you.", Text.pack "{T}: Add {G}, then Spark deals 2 damage to you.", Text.pack "{T}: Add {G}, then it deals 2 damage to you."]] (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [tomb]})))
    let earthquake = spell [clause [Effect.DealDamage (DealDamage.MkDealDamage (Seq.fromList [DamagePart.MkDamagePart (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) (Quantity.Literal 2), DamagePart.MkDamagePart (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)) (Quantity.Literal 2)]) Nothing Nothing Nothing Nothing Nothing Nothing False False)]] []
    Spec.assertEq s [[Text.pack "Spark deals 2 damage to each creature and each player.", Text.pack "Spark deals 2 damage to each creature and 2 damage to each player."]] (Oracle.abilities earthquake)
    let jagged = spell [clause [damage [(target, 3)]]] [(target, (TargetSlot.required Pool.Creatures Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2))})]
    Spec.assertEq s (Just (Text.pack "Spark deals 3 damage to each of two target creatures.")) (Oracle.render jagged)

  -- CR 701.6a: "counter"; CR 603.5: "you may".
  Spec.it s "render prints a counterspell and an optional instruction" $ do
    let cancel = spell [clause [Effect.Counter (Counter.MkCounter (ObjectRef.InSlot target) Nothing Nothing Nothing)]] [(target, TargetSlot.required Pool.Spells (Just (Filter.Not (Filter.HasCardType CardType.Creature))))]
    Spec.assertEq s (Just (Text.pack "Counter target noncreature spell.")) (Oracle.render cancel)
    let maybeDraw = spell [(clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.optionality = Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst}] []
    Spec.assertEq s (Just (Text.pack "You may draw a card.")) (Oracle.render maybeDraw)

  -- CR 603.6a / 700.4: "When [this] enters" and "When [this] dies" ("die"
  -- for a plural name, The Duras Sisters), the effect naming the source again
  -- as "it"; a noncreature "is put into a graveyard from the battlefield"
  -- (Chromatic Star).
  Spec.it s "render prints a trigger on entering or dying" $ do
    let imp = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [clause [damage [(target, 2)]]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s [[Text.pack "When Spark enters, it deals 2 damage to target creature.", Text.pack "When Spark enters, Spark deals 2 damage to target creature.", Text.pack "Whenever Spark enters, it deals 2 damage to target creature.", Text.pack "Whenever Spark enters, Spark deals 2 damage to target creature."]] (Oracle.abilities (withFace (\f -> f {Face.triggeredAbilities = [imp]})))
    let star = triggered (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) [clause [draw (PlayerRef.Relative PlayerRelation.You) 1]] []
    Spec.assertEq s [[Text.pack "When Spark dies, draw a card.", Text.pack "When Spark dies, you draw a card.", Text.pack "When Spark die, draw a card.", Text.pack "When Spark die, you draw a card.", Text.pack "Whenever Spark dies, draw a card.", Text.pack "Whenever Spark dies, you draw a card."]] (Oracle.abilities (withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [star]})))
    Spec.assertEq s [[Text.pack "When Spark is put into a graveyard from the battlefield, draw a card.", Text.pack "When Spark is put into a graveyard from the battlefield, you draw a card.", Text.pack "Whenever Spark is put into a graveyard from the battlefield, draw a card.", Text.pack "Whenever Spark is put into a graveyard from the battlefield, you draw a card."]] (Oracle.abilities (withFace (\f -> (typed [CardType.Artifact] [] f) {Face.triggeredAbilities = [star]})))

  -- CR 603.2b: "At the beginning of [step]", in whose turns the scope says;
  -- the active player the event binds is "that player". Every turn's upkeep
  -- and end step are free, the modern wording first.
  Spec.it s "render prints a trigger at the beginning of a step" $ do
    let at phase scope effects = withFace (\f -> f {Face.triggeredAbilities = [triggered (TriggerCondition.StepBegins (StepBegins.MkStepBegins phase Nothing scope)) [clause effects] []]})
        upkeep = Phase.Beginning BeginningStep.Upkeep
        end = Phase.Ending EndingStep.EndStep
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, you gain 1 life.")) (Oracle.render (at upkeep (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) [gainLife 1]))
    Spec.assertEq s [[Text.pack "At the beginning of each player's upkeep, that player draws a card.", Text.pack "At the beginning of each player's upkeep, they draw a card.", Text.pack "At the beginning of each upkeep, that player draws a card.", Text.pack "At the beginning of each upkeep, they draw a card."]] (Oracle.abilities (at upkeep (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) [draw (PlayerRef.InSlot thatPlayer) 1]))
    Spec.assertEq s (Just (Text.pack "At the beginning of combat on your turn, you gain 1 life.")) (Oracle.render (at (Phase.Combat CombatStep.BeginningOfCombat) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) [gainLife 1]))
    Spec.assertEq s [[Text.pack "At the beginning of each end step, sacrifice Spark.", Text.pack "At the beginning of the end step, sacrifice Spark.", Text.pack "At the beginning of each player's end step, sacrifice Spark."]] (Oracle.abilities (at end (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) [sacrifice]))
    Spec.assertEq s (Just (Text.pack "At the beginning of each opponent's end step, Spark deals 1 damage to that player.")) (Oracle.render (at end (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent)) [damage [(thatPlayer, 1)]]))
    -- Soul Bleed's named player, read off the source slot.
    let hostController = TurnScope.PlayersTurn (PlayerRef.HolderOfBound Holder.Controller Hop.Host (SlotName.MkSlotName (Text.pack "self")))
    Spec.assertEq s (Just (Text.pack "At the beginning of the upkeep of enchanted creature's controller, that player draws a card.")) (Oracle.render (at upkeep hostController [draw (PlayerRef.InSlot thatPlayer) 1]))
    Spec.assertEq s (Just (Text.pack "At the beginning of the end step of enchanted creature's controller, Spark deals 1 damage to that player.")) (Oracle.render (at end hostController [damage [(thatPlayer, 1)]]))
    -- Erosion's "that land", the host as the step began.
    let onHost = withFace (\f -> (typed [CardType.Enchantment] [Subtype.Listed ListedSubtype.Aura] f) {Face.enchant = [TargetSlot.required Pool.Permanents (Just (Filter.HasCardType CardType.Land))], Face.triggeredAbilities = [triggered (TriggerCondition.StepBegins (StepBegins.MkStepBegins upkeep Nothing hostController)) [clause [Effect.Untap (Untap.plain (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatHost"))))]] []]})
    Spec.assertEq s (Just (Text.pack "Enchant land\nAt the beginning of the upkeep of enchanted land's controller, untap that land.")) (Oracle.render onHost)

  -- CR 508.3a / 509.3a / 510.2: the source's combat events, which can recur
  -- and so open with "Whenever", or "When" on a source that destroys itself
  -- (Loyal Sentry); the defending player and the creature it blocks are named
  -- as the event names them. Once named, the source is "it" or its name.
  Spec.it s "render prints a trigger on attacking, blocking and combat damage" $ do
    let on event effects = withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [triggered event [clause effects] []]})
    Spec.assertEq s [[Text.pack "Whenever Spark attacks, defending player discards a card.", Text.pack "When Spark attacks, defending player discards a card."]] (Oracle.abilities (on (TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)) [discard (PlayerRef.InSlot thatPlayer) 1]))
    let raiders = on (TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)) [discard (PlayerRef.InSlot thatPlayer) 1]
    Spec.assertEq s (Just (Text.pack "Whenever Spark deals combat damage to an opponent, that player discards a card.")) (Oracle.render raiders)
    -- Free: the player the event names is "they" too (Mai, Scornful Striker).
    Spec.assertBool s (Foldable.elem (Text.pack "Whenever Spark deals combat damage to an opponent, they discard a card.") (Foldable.concat (Oracle.abilities raiders))) "no \"they\" for the player an event names"
    Spec.assertBool s (Oracle.says raiders spark (Text.pack "Whenever this creature deals combat damage to an opponent, that opponent discards a card.")) "that opponent unsaid"
    -- Spinneret and Spiderling's floor.
    Spec.assertEq s (Just (Text.pack "Whenever Spark deals 4 or more damage, you gain 1 life.")) (Oracle.render (on (TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.AtLeast 4 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)) [gainLife 1]))
    -- Deus of Calamity's, to a player.
    Spec.assertEq s (Just (Text.pack "Whenever Spark deals 6 or more damage to an opponent, that player discards a card.")) (Oracle.render (on (TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.Opponent))) Comparison.AtLeast 6 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)) [discard (PlayerRef.InSlot thatPlayer) 1]))
    -- Stensia's, of any creature, once per creature per turn.
    Spec.assertBool s (Oracle.says (on (TriggerCondition.DealsDamage (DamageTrigger.MkDamageTrigger (ActingPermanent.Matching (Filter.HasCardType CardType.Creature)) Nothing (Set.singleton (DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.AtLeast 0 False TriggerFrequency.FirstTimeEachTurn Batching.EachOccurrence False False)) [gainLife 1]) spark (Text.pack "Whenever a creature deals damage to one or more players for the first time each turn, you gain 1 life.")) "Stensia's first time unsaid"
    let sentry = on (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource (BlockCount.EachCreature (Filter.HasCardType CardType.Creature)) PairwiseFrame.Source Batching.EachOccurrence Nothing)) [destroy (ObjectRef.AllOf (ObjectRef.InSlot thatAttacker :| [ObjectRef.InSlot self])) Regenerability.Regenerable]
    Spec.assertEq s (Just (Text.pack "Whenever Spark blocks a creature, destroy that creature and it.")) (Oracle.render sentry)
    Spec.assertBool s (Oracle.says sentry spark (Text.pack "When this creature blocks a creature, destroy that creature and this creature.")) "Loyal Sentry's wording unsaid"
    Spec.assertBool s (Oracle.says sentry spark (Text.pack "When this creature blocks a creature, destroy both creatures.")) "Alaborn Zealot's wording unsaid"
    -- Two instructions destroy one after the other (CR 608.2c), not as the
    -- one action the sentence names (CR 608.2f).
    let staggered = on (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource (BlockCount.EachCreature (Filter.HasCardType CardType.Creature)) PairwiseFrame.Source Batching.EachOccurrence Nothing)) [destroy (ObjectRef.InSlot thatAttacker) Regenerability.Regenerable, destroy (ObjectRef.InSlot self) Regenerability.Regenerable]
    Spec.assertBool s (not (Oracle.says staggered spark (Text.pack "When this creature blocks a creature, destroy that creature and this creature."))) "two destructions said as one"
    let roc = on (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource (BlockCount.EachCreature (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasKeyword Keyword.Flying)])) PairwiseFrame.Source Batching.EachOccurrence Nothing)) [modify (ObjectRef.InSlot self) Duration.UntilEndOfTurn (pt 1 0)]
    Spec.assertEq s (Just (Text.pack "Whenever Spark blocks a creature without flying, it gets +1/+0 until end of turn.")) (Oracle.render roc)
    Spec.assertBool s (Oracle.says roc spark (Text.pack "Whenever this creature blocks a creature without flying, this creature gets +1/+0 until end of turn.")) "the name after the event unsaid"
    Spec.assertEq s (Just (Text.pack "Whenever Spark enters or attacks, you gain 1 life.")) (Oracle.render (on (TriggerCondition.AnyOf [TriggerCondition.Enters EntersTrigger.defaultValue, TriggerCondition.Attacks (AttackTrigger.Attacker AttackerTrigger.defaultValue)]) [gainLife 1]))
    let creature = Filter.HasCardType CardType.Creature
        both = ObjectRef.AllOf (ObjectRef.InSlot thatAttacker :| [ObjectRef.InSlot thatBlocker])
    Spec.assertEq s (Just (Text.pack "Whenever Spark blocks or becomes blocked by a creature, it deals 3 damage to that creature.")) (Oracle.render (on (TriggerCondition.AnyOf [TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Blocker Filter.IsSource (BlockCount.EachCreature creature) PairwiseFrame.Source Batching.EachOccurrence Nothing), TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker Filter.IsSource (BlockCount.EachCreature creature) PairwiseFrame.Source Batching.EachOccurrence Nothing)]) [damageBy [(both, Quantity.Literal 3)]]))
    let raptor = on (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime)) [gainLifeBy (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch")))]
    Spec.assertEq s (Just (Text.pack "Whenever Spark is dealt damage, you gain that much life.")) (Oracle.render raptor)
    Spec.assertBool s (Oracle.says raptor spark (Text.pack "Enrage \8212 Whenever this creature is dealt damage, you gain that much life.")) "enrage unsaid"
    let hercules = on (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 0 TriggerFrequency.FirstTimeEachTurn)) [gainLifeBy (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch")))]
    Spec.assertEq s (Just (Text.pack "Whenever Spark is dealt damage for the first time each turn, you gain that much life.")) (Oracle.render hercules)
    Spec.assertBool s (not (Oracle.says hercules spark (Text.pack "Whenever this creature is dealt damage, you gain that much life."))) "the first time dropped"
    let essence = on (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Combat) Nothing) Batching.OneOrMore False False 0 TriggerFrequency.EveryTime)) [gainLifeBy (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch")))]
    Spec.assertBool s (Oracle.says essence spark (Text.pack "Whenever this creature is dealt combat damage, you gain that much life.")) "Wall of Essence's wording unsaid"
    Spec.assertBool s (not (Oracle.says essence spark (Text.pack "Enrage \8212 Whenever this creature is dealt combat damage, you gain that much life."))) "enrage said of combat damage alone"
    let bystander = on (TriggerCondition.IsDealtDamage (PermanentIsDealtDamage.MkPermanentIsDealtDamage (DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing) Batching.OneOrMore False False 3 TriggerFrequency.EveryTime)) [gainLifeBy (Quantity.InSlot (SlotName.MkSlotName (Text.pack "thatMuch")))]
    Spec.assertBool s (Oracle.says bystander spark (Text.pack "Whenever this creature is dealt 3 or more damage, you gain that much life.")) "Innocent Bystander's floor unsaid"
    Spec.assertBool s (not (Oracle.says bystander spark (Text.pack "Enrage \8212 Whenever this creature is dealt damage, you gain that much life."))) "the floor dropped"

  -- CR 603.6a / 700.4 read by a bystander: "Whenever a [type] enters" or
  -- "dies", the object "it" or "that creature"; landfall's ability word
  -- (CR 207.2c); the source named beside the objects it watches (Zulaport
  -- Cutthroat) only where the data names it.
  Spec.it s "render prints a trigger on another object entering, dying or becoming blocked" $ do
    let on types event effects = withFace (\f -> (typed types [] f) {Face.triggeredAbilities = [triggered event [clause effects] []]})
        others = Filter.And [Filter.HasCardType CardType.Creature, Filter.Not Filter.IsSource]
        mine = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
    Spec.assertEq s (Just (Text.pack "Whenever another creature enters, you gain 1 life.")) (Oracle.render (on [CardType.Creature] (TriggerCondition.Enters (EntersTrigger.matching others)) [gainLife 1]))
    Spec.assertEq s [[Text.pack "Whenever a creature enters, Spark deals 2 damage to it.", Text.pack "When a creature enters, Spark deals 2 damage to it.", Text.pack "Whenever a creature enters, Spark deals 2 damage to that creature.", Text.pack "When a creature enters, Spark deals 2 damage to that creature."]] (Oracle.abilities (on [CardType.Enchantment] (TriggerCondition.Enters (EntersTrigger.matching (Filter.HasCardType CardType.Creature))) [damageBy [(ObjectRef.InSlot became, Quantity.Literal 2)]]))
    Spec.assertEq s (Just (Text.pack "Landfall \8212 Whenever a land you control enters, you gain 1 life.")) (Oracle.render (on [CardType.Creature] (TriggerCondition.Enters (EntersTrigger.matching (Filter.And [Filter.HasCardType CardType.Land, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))) [gainLife 1]))
    Spec.assertEq s [[Text.pack "Whenever another creature you control enters, you gain 1 life.", Text.pack "Alliance \8212 Whenever another creature you control enters, you gain 1 life.", Text.pack "When another creature you control enters, you gain 1 life.", Text.pack "Whenever a creature other than Spark you control enters, you gain 1 life.", Text.pack "Whenever a creature you control other than Spark enters, you gain 1 life.", Text.pack "When a creature other than Spark you control enters, you gain 1 life.", Text.pack "When a creature you control other than Spark enters, you gain 1 life."]] (Oracle.abilities (on [CardType.Creature] (TriggerCondition.Enters (EntersTrigger.matching (Filter.And [Filter.Not Filter.IsSource, Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))) [gainLife 1]))
    Spec.assertBool s (Foldable.elem (Text.pack "Constellation \8212 Whenever an enchantment you control enters, you gain 1 life.") (Foldable.concat (Oracle.abilities (on [CardType.Creature] (TriggerCondition.Enters (EntersTrigger.matching (Filter.And [Filter.HasCardType CardType.Enchantment, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]))) [gainLife 1])))) "constellation is an ability word of Oracle text"
    Spec.assertEq s [[Text.pack "Whenever a creature you control dies, you gain 1 life.", Text.pack "When a creature you control dies, you gain 1 life.", Text.pack "Whenever a creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "When a creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "Whenever a creature you control is put into a graveyard, you gain 1 life.", Text.pack "Whenever a creature you control is put into a player's graveyard from the battlefield, you gain 1 life.", Text.pack "When a creature you control is put into a graveyard, you gain 1 life.", Text.pack "When a creature you control is put into a player's graveyard from the battlefield, you gain 1 life."]] (Oracle.abilities (on [CardType.Creature] (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching mine))) [gainLife 1]))
    Spec.assertEq s [[Text.pack "Whenever a creature you control dies, you gain 1 life.", Text.pack "When a creature you control dies, you gain 1 life.", Text.pack "Whenever a creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "When a creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "Whenever a creature you control is put into a graveyard, you gain 1 life.", Text.pack "Whenever a creature you control is put into a player's graveyard from the battlefield, you gain 1 life.", Text.pack "When a creature you control is put into a graveyard, you gain 1 life.", Text.pack "When a creature you control is put into a player's graveyard from the battlefield, you gain 1 life."]] (Oracle.abilities (on [CardType.Artifact] (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching mine))) [gainLife 1]))
    -- CR 700.7: the source named beside the others, whatever its own types.
    Foldable.for_ [CardType.Creature, CardType.Artifact] $ \kind ->
      Spec.assertEq s [[Text.pack "Whenever Spark or another creature you control dies, you gain 1 life.", Text.pack "Whenever Spark or another creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "Whenever Spark or another creature you control is put into a graveyard, you gain 1 life.", Text.pack "Whenever Spark or another creature you control is put into a player's graveyard from the battlefield, you gain 1 life.", Text.pack "When Spark or another creature you control dies, you gain 1 life.", Text.pack "When Spark or another creature you control is put into a graveyard from the battlefield, you gain 1 life.", Text.pack "When Spark or another creature you control is put into a graveyard, you gain 1 life.", Text.pack "When Spark or another creature you control is put into a player's graveyard from the battlefield, you gain 1 life."]] (Oracle.abilities (on [kind] (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.Or [Filter.IsSource, mine])))) [gainLife 1]))
    -- CR 700.4 spelled out, one kind being no creature, for a
    -- disjunction that names each kind in full (Long Feng, Grand Secretariat).
    Spec.assertEq s (Just (Text.pack "Whenever another creature you control or a land you control is put into a graveyard from the battlefield, you gain 1 life.")) (Oracle.render (on [CardType.Creature] (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching (Filter.And [Filter.Or [others, Filter.HasCardType CardType.Land], Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))) [gainLife 1]))
    -- CR 509.3c read by a bystander (Somberwald Alpha).
    Spec.assertEq s [[Text.pack "Whenever a creature you control becomes blocked, you gain 1 life.", Text.pack "When a creature you control becomes blocked, you gain 1 life."]] (Oracle.abilities (on [CardType.Artifact] (TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker mine BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)) [gainLife 1]))
    Spec.assertEq s [[Text.pack "Whenever a creature you control attacks and isn't blocked, you gain 1 life.", Text.pack "When a creature you control attacks and isn't blocked, you gain 1 life."]] (Oracle.abilities (on [CardType.Artifact] (TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue {UnblockedTrigger.creature = mine})) [gainLife 1]))
    let dragon = on [CardType.Creature] (TriggerCondition.Leaves LeavesTrigger.defaultValue {LeavesTrigger.destinations = Set.singleton (OwnedZone.MkOwnedZone Zone.Graveyard PlayerRelation.You)}) [Effect.MoveToZone (move (ObjectRef.InSlot became) Zone.Hand)]
    Spec.assertEq s (Just (Text.pack "When Spark is put into your graveyard from the battlefield, return it to your hand.")) (Oracle.render dragon)
    -- The card the source became is yours to return from your graveyard;
    -- another creature's is not.
    let returned = Effect.MoveToZone ((move (ObjectRef.InSlot became) Zone.Hand) {MoveToZone.origin = Just Zone.Graveyard})
    Spec.assertEq s (Just (Text.pack "When Spark dies, return it from your graveyard to your hand.")) (Oracle.render (on [CardType.Creature] (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) [returned]))
    Spec.assertEq s Nothing (Oracle.render (on [CardType.Creature] (TriggerCondition.Leaves (LeavesTrigger.dies (LeavingPermanent.Matching mine))) [returned]))

  -- CR 603.4: "[When/Whenever/At] [event], if [condition], [effect]", the
  -- condition a count of cards in a hand or of permanents, the source's
  -- status, or a player's life; hellbent's and raid's ability words (CR
  -- 207.2c) free.
  Spec.it s "render prints an intervening if clause" $ do
    let endStep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Ending EndingStep.EndStep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))
        upkeeps scope = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing scope)
        gated event condition effects = withFace (\f -> f {Face.triggeredAbilities = [(triggered event [clause effects] []) {TriggeredAbility.intervening = Just condition}]})
        compares q c k = Condition.Compares (Compares.MkCompares q c (Quantity.Literal k))
        hand who = countOf (Filter.And []) (InZone.MkInZone Zone.Hand who)
        academy = gated endStep (compares (hand (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly 0) [draw (PlayerRef.Relative PlayerRelation.You) 1]
    Spec.assertEq s [[Text.pack "At the beginning of your end step, if you have no cards in hand, draw a card.", Text.pack "At the beginning of your end step, if you have no cards in hand, you draw a card.", Text.pack "Hellbent \8212 At the beginning of your end step, if you have no cards in hand, draw a card.", Text.pack "Hellbent \8212 At the beginning of your end step, if you have no cards in hand, you draw a card."]] (Oracle.abilities academy)
    let raided = gated endStep (compares (Quantity.AttackersDeclaredThisTurn (PlayerRef.Relative PlayerRelation.You)) Comparison.AtLeast 1) [draw (PlayerRef.Relative PlayerRelation.You) 1]
    Spec.assertEq s [[Text.pack "At the beginning of your end step, if you attacked this turn, draw a card.", Text.pack "At the beginning of your end step, if you attacked this turn, you draw a card.", Text.pack "Raid \8212 At the beginning of your end step, if you attacked this turn, draw a card.", Text.pack "Raid \8212 At the beginning of your end step, if you attacked this turn, you draw a card."]] (Oracle.abilities raided)
    Spec.assertEq s (Just (Text.pack "At the beginning of each opponent's upkeep, if that player has seven or more cards in hand, Spark deals 4 damage to that player.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.Opponent))) (compares (hand (PlayerRef.InSlot thatPlayer)) Comparison.AtLeast 7) [damage [(thatPlayer, 4)]]))
    Spec.assertEq s [[Text.pack "At the beginning of your upkeep, if there are no Zombies on the battlefield, you gain 1 life.", Text.pack "At the beginning of your upkeep, if no Zombies are on the battlefield, you gain 1 life."]] (Oracle.abilities (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) (compares (countOf (Filter.HasSubtype (Subtype.Listed ListedSubtype.Zombie)) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.Exactly 0) [gainLife 1]))
    Spec.assertEq s [[Text.pack "At the beginning of your upkeep, if there is a Zombie card in your graveyard, you gain 1 life.", Text.pack "At the beginning of your upkeep, if a Zombie card is in your graveyard, you gain 1 life.", Text.pack "At the beginning of your upkeep, if there's a Zombie card in your graveyard, you gain 1 life.", Text.pack "At the beginning of your upkeep, if you have a Zombie card in your graveyard, you gain 1 life."]] (Oracle.abilities (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) (compares (countOf (Filter.HasSubtype (Subtype.Listed ListedSubtype.Zombie)) (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) Comparison.AtLeast 1) [gainLife 1]))
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, if you control no other creatures, you gain 1 life.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) (compares (countOf (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Not Filter.IsSource]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.Exactly 0) [gainLife 1]))
    Spec.assertEq s (Just (Text.pack "At the beginning of each player's upkeep, if Spark is untapped, that player draws a card.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))) (compares (countOf (Filter.And [Filter.IsSource, Filter.Not Filter.IsTapped]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.AtLeast 1) [draw (PlayerRef.InSlot thatPlayer) 1]))
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, if you have 40 or more life, you gain 1 life.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) (compares (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You)) Comparison.AtLeast 40) [gainLife 1]))
    -- CR 500.7: no extra turn begun, alone and after a condition of yours
    -- (H.M.S. Bounty).
    let unextended = compares (Quantity.TurnsBegun TurnKind.ExtraTurn TurnsSince.GameBegan (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly 0
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, if you haven't begun an extra turn this game, you gain 1 life.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) unextended [gainLife 1]))
    let whales = compares (countOf (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Whale), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) Comparison.AtLeast 1
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, if you control a Whale and haven't begun an extra turn this game, you gain 1 life.")) (Oracle.render (gated (upkeeps (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))) (Condition.All [whales, unextended]) [gainLife 1]))
    -- CR 103.8: not the game's first turn (Necropotence Avatar).
    Spec.assertEq s (Just (Text.pack "At the beginning of your end step, if it's not the first turn of the game, you gain 1 life.")) (Oracle.render (gated endStep (compares (Quantity.TurnIs TurnTrait.FirstOfGame) Comparison.Exactly 0) [gainLife 1]))
    -- CR 601.2h: mana of one type spent to cast the source (Gruul Scrapper,
    -- Catharsis), or at least as much of some color (Clockwork Servant's
    -- adamant, CR 207.2c), not of four colors alone. An event that has not
    -- named the source leaves its name to say.
    let spent k color = compares (Quantity.ManaSpent (ManaSpent.OfType (ManaType.Colored color) CostPortion.TotalCost ColorWording.Unwritten)) Comparison.AtLeast k
        entering condition = withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [(triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [clause [gainLife 1]] []) {TriggeredAbility.intervening = Just condition}]})
    Spec.assertBool s (Oracle.says (entering (spent 1 Color.Red)) spark (Text.pack "When Spark enters, if {R} was spent to cast it, you gain 1 life.")) "{R}"
    Spec.assertBool s (Oracle.says (entering (spent 2 Color.White)) spark (Text.pack "When Spark enters, if {W}{W} was spent to cast it, you gain 1 life.")) "{W}{W}"
    Spec.assertBool s (Oracle.says (entering (Condition.Any (fmap (spent 3) Color.five))) spark (Text.pack "Adamant \8212 When Spark enters, if at least three mana of the same color was spent to cast it, you gain 1 life.")) "adamant"
    Spec.assertEq s Nothing (Oracle.render (entering (Condition.Any (fmap (spent 3) [Color.White, Color.Blue, Color.Black, Color.Red]))))
    Spec.assertEq s Nothing (Oracle.render (entering (spent 3 Color.Red)))
    Spec.assertEq s (Just (Text.pack "At the beginning of your end step, if {R} was spent to cast Spark, you gain 1 life.")) (Oracle.render (gated endStep (spent 1 Color.Red) [gainLife 1]))

  -- A creature type names creatures alone ("target attacking Goblin you
  -- control", Boggart Prankster); a change to each of several objects reads
  -- together or one at a time (Zhang He, Wei General); a player a slot names
  -- owns "their" graveyard once named (Guiltfeeder).
  Spec.it s "render names creatures by type and counts in a named player's zone" $ do
    let prankster = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 1 0)]] [(target, TargetSlot.required Pool.Creatures (Just (Filter.And [Filter.IsAttacking Nothing, Filter.HasSubtype (Subtype.Listed ListedSubtype.Goblin), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))]
    Spec.assertEq s (Just (Text.pack "Target attacking Goblin you control gets +1/+0 until end of turn.")) (Oracle.render prankster)
    let he = spell [clause [modify (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Not Filter.IsSource])) Duration.UntilEndOfTurn (pt 1 0)]] []
    Spec.assertEq s (Just (Text.pack "Other creatures you control get +1/+0 until end of turn.")) (Oracle.render he)
    Spec.assertBool s (Oracle.says he spark (Text.pack "Each other creature you control gets +1/+0 until end of turn.")) "each unsaid"
    let feeder = withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [triggered (TriggerCondition.Attacks (AttackTrigger.Unblocked UnblockedTrigger.defaultValue)) [clause [Effect.LoseLife (LifeLoss.MkLifeLoss (PlayerRef.InSlot thatPlayer) (countOf (Filter.And []) (InZone.MkInZone Zone.Graveyard (PlayerRef.InSlot thatPlayer))) LifeLossCause.ByEffect Nothing)]] []]})
    Spec.assertEq s (Just (Text.pack "Whenever Spark attacks and isn't blocked, defending player loses 1 life for each card in that player's graveyard.")) (Oracle.render feeder)
    Spec.assertBool s (Oracle.says feeder spark (Text.pack "Whenever this creature attacks and isn't blocked, defending player loses 1 life for each card in their graveyard.")) "their unsaid"

  -- An activated ability whose cost sacrifices its source calls it "it"
  -- (Mogg Mob), or by its name again (Inferno Fist), "it" first.
  Spec.it s "render calls a sacrificed source it" $ do
    let mob = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.SacrificeThis]) (damage [(you, 3)])
    Spec.assertEq s [[Text.pack "Sacrifice Spark: It deals 3 damage to you.", Text.pack "Sacrifice Spark: Spark deals 3 damage to you."]] (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [mob]})))

  -- CR 602.2b: a choice printed inside an activation cost follows the rest of
  -- it (Bullseye, Death Dealer), and CR 702.21a's ward cost may be one
  -- (Titania, Rugged Rumbler).
  Spec.it s "render prints a cost choice after the shared cost" $ do
    let life = Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.PayLife (CostAmount.Fixed 2)]
        one = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []
        choosing = (activated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [CostComponent.TapThis]) (damage [(you, 3)])) {ActivatedAbility.costChoices = [CostChoice.MkCostChoice (life :| [one])]}
        alone = (activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) []) (damage [(you, 3)])) {ActivatedAbility.costChoices = [CostChoice.MkCostChoice (life :| [one])]}
    Spec.assertBool s (Foldable.elem (Text.pack "{3}, {T}, Pay 2 life or {1}: Spark deals 3 damage to you.") (Foldable.concat (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [choosing]}))))) "after {3}, {T}"
    Spec.assertBool s (Foldable.elem (Text.pack "Pay 2 life or {1}: Spark deals 3 damage to you.") (Foldable.concat (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [alone]}))))) "with no {0} before it"
    Spec.assertBool s (Foldable.elem (Text.pack "Ward\8212Pay 2 life or {1}.") (Foldable.concat (Oracle.abilities (card Layout.Normal [[Keyword.Ward (Ward.MkWard (life :| [one]) Nothing)]])))) "a ward choosing"

  -- CR 602.2b: reconfigure's choice, Razorfield Ripper's.
  Spec.it s "render prints a choice of reconfigure costs" $ do
    let two = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []
        energy = Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Fixed 3)]
    Spec.assertEq s (Just (Text.pack "Reconfigure\8212Pay {2} or {E}{E}{E}.")) (Oracle.render (card Layout.Normal [[Keyword.Reconfigure (two :| [energy])]]))

  -- CR 113.2c: a paragraph break starts another ability, so the renderer breaks
  -- only a spell's instructions, whose sentences it pairs as one unit.
  Spec.it s "render keeps a triggered ability's sentences in one paragraph" $ do
    let slots = [(target, TargetSlot.required Pool.Creatures Nothing)]
        apart = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [clause [damage [(target, 2)]], clause [gainLife 2]] slots
        together = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [clause [damage [(target, 2)], gainLife 2]] slots
    Foldable.for_ [apart, together] $ \t -> do
      let rendered = Foldable.concat (Oracle.abilities (withFace (\f -> f {Face.triggeredAbilities = [t]})))
      Spec.assertBool s (not (Foldable.null rendered)) "no rendering"
      Spec.assertEq s [] (filter (Text.isInfixOf (Text.pack "\n")) rendered)

  -- Protections share a line (Paladin en-Vec), colours in mana-cost order
  -- (Phyrexian Crusader); a disjunction of colours reads
  -- "and/or" in the plural (Ignite Disorder), of other adjectives "or" (Fire at
  -- Will), of card types "and" (Devastation).
  Spec.it s "render shares a line of protections and pluralises a disjunction" $ do
    let from c = Keyword.Protection (Protection.MkProtection (Filter.HasColor c) Nothing)
    Spec.assertEq s [[Text.pack "Protection from black and from red"]] (Oracle.abilities (card Layout.Normal [[from Color.Black, from Color.Red]]))
    Spec.assertEq s [[Text.pack "Protection from red and from white"]] (Oracle.abilities (card Layout.Normal [[from Color.White, from Color.Red]]))
    let devastation = spell [clause [destroy (ObjectRef.EachMatching (Filter.Or [Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Land])) Regenerability.Regenerable]] []
    Spec.assertEq s (Just (Text.pack "Destroy all creatures and lands.")) (Oracle.render devastation)
    let colours = Filter.Or [Filter.HasColor Color.White, Filter.HasColor Color.Blue]
        ignite = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable]] [(target, (TargetSlot.required Pool.Creatures (Just colours)) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2))})]
    Spec.assertEq s [[Text.pack "Destroy two target white and/or blue creatures.", Text.pack "Destroy two target creatures that are white and/or blue.", Text.pack "Destroy two target white or blue creatures."]] (Oracle.abilities ignite)
    let decree = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable]] [(target, TargetSlot.required Pool.Creatures (Just colours))]
    Spec.assertEq s [[Text.pack "Destroy target white or blue creature.", Text.pack "Destroy target creature that's white or blue.", Text.pack "Destroy target white and/or blue creature."]] (Oracle.abilities decree)
    let combatants = Filter.Or [Filter.IsAttacking Nothing, Filter.IsBlocking Nothing]
        fire = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable]] [(target, (TargetSlot.required Pool.Creatures (Just combatants)) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2))})]
    Spec.assertEq s [[Text.pack "Destroy two target attacking or blocking creatures.", Text.pack "Destroy two target creatures that are attacking or blocking."]] (Oracle.abilities fire)
    let yours = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
        sisters = spell [clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable]] [(target, TargetSlot.required Pool.Creatures (Just (Filter.IsBlocking (Just yours))))]
    Spec.assertEq s (Just (Text.pack "Destroy target creature that's blocking a creature you control.")) (Oracle.render sisters)

  -- CR 611.2a: a change to an object "until end of turn", the duration ending
  -- the sentence (Giant Growth) or opening it (Aspirant's Ascent), ending it
  -- first; with no duration stated it lasts indefinitely (Riding the Dilu
  -- Horse).
  Spec.it s "render prints a change to power and toughness and its duration" $ do
    let growth = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 3 3)]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s [[Text.pack "Target creature gets +3/+3 until end of turn.", Text.pack "Until end of turn, target creature gets +3/+3."]] (Oracle.abilities growth)
    let horse = spell [clause [modify (ObjectRef.InSlot target) Duration.Indefinite (pt 2 2), modify (ObjectRef.InSlot target) Duration.Indefinite (Modification.GainKeyword Keyword.Horsemanship)]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s (Just (Text.pack "Target creature gets +2/+2 and gains horsemanship.")) (Oracle.render horse)

  -- A zero takes the other change's sign (Saltfield Recluse); several targets
  -- "each get" a change (Hearts on Fire) but "gain" a keyword (Wind Sail);
  -- keywords gained join, and lost ones too (Xathrid Slyblade).
  Spec.it s "render signs a change and joins the keywords an effect grants" $ do
    let slot = (TargetSlot.required Pool.Creatures Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 1 (Just 2))}
        recluse = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt (-2) 0)]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s (Just (Text.pack "Target creature gets -2/-0 until end of turn.")) (Oracle.render recluse)
    let hearts = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 2 1)]] [(target, slot)]
    Spec.assertEq s (Just (Text.pack "One or two target creatures each get +2/+1 until end of turn.")) (Oracle.render hearts)
    let sail = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Flying)]] [(target, slot)]
    Spec.assertEq s (Just (Text.pack "One or two target creatures gain flying until end of turn.")) (Oracle.render sail)
    let itself = ObjectRef.InSlot self
        changes = [Modification.LoseKeyword Keyword.Shroud, Modification.GainKeyword Keyword.FirstStrike, Modification.GainKeyword Keyword.Deathtouch]
        blade = spell [clause (fmap (modify itself Duration.UntilEndOfTurn) changes)] []
    Spec.assertEq s (Just (Text.pack "Spark loses shroud and gains first strike and deathtouch until end of turn.")) (Oracle.render blade)

  -- CR 604.1: a static ability's objects "get" a change and "have" a
  -- keyword; "all" only before a bare noun (Night of Souls' Betrayal), never
  -- before a described one (Glorious Anthem, Bad Moon).
  Spec.it s "render prints an anthem" $ do
    let mine = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
    Spec.assertEq s (Just (Text.pack "Creatures you control get +1/+1.")) (Oracle.render (withFace (\f -> f {Face.staticAbilities = [static (Affected.Matching mine) [pt 1 1]]})))
    Spec.assertEq s (Just (Text.pack "All creatures get -1/-1.")) (Oracle.render (withFace (\f -> f {Face.staticAbilities = [static (Affected.Matching (Filter.HasCardType CardType.Creature)) [pt (-1) (-1)]]})))
    let black = Filter.And [Filter.HasColor Color.Black, Filter.HasCardType CardType.Creature]
    Spec.assertEq s (Just (Text.pack "Black creatures get +1/+1.")) (Oracle.render (withFace (\f -> f {Face.staticAbilities = [static (Affected.Matching black) [pt 1 1]]})))
    let others = Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Merfolk), Filter.Not Filter.IsSource]
    Spec.assertEq s (Just (Text.pack "Other Merfolk get +1/+1 and have islandwalk.")) (Oracle.render (withFace (\f -> f {Face.staticAbilities = [static (Affected.Matching others) [pt 1 1, Modification.GainKeyword (Keyword.Landwalk (Filter.HasSubtype (Subtype.Listed ListedSubtype.Island)))]]})))

  -- CR 702.5a / 303.4b / 301.5a: an Aura's enchant ability and its "enchanted
  -- creature", an Equipment's "equipped creature"; one enchanting a card in a
  -- graveyard is not rendered yet.
  Spec.it s "render prints an Aura and an Equipment" $ do
    let attached = Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HasAttached Filter.IsSource])
        boost = static attached [pt 2 2, Modification.GainKeyword Keyword.Trample]
        aura = withFace (\f -> (typed [CardType.Enchantment] [Subtype.Listed ListedSubtype.Aura] f) {Face.enchant = [TargetSlot.required Pool.Creatures Nothing], Face.staticAbilities = [boost]})
    Spec.assertEq s (Just (Text.pack "Enchant creature\nEnchanted creature gets +2/+2 and has trample.")) (Oracle.render aura)
    let equipment = withFace (\f -> (typed [CardType.Artifact] [Subtype.Listed ListedSubtype.Equipment] f) {Face.staticAbilities = [static attached [pt 2 0]]})
    Spec.assertEq s (Just (Text.pack "Equipped creature gets +2/+0.")) (Oracle.render equipment)
    let unattached = withFace (\f -> (typed [CardType.Creature] [] f) {Face.staticAbilities = [static attached [pt 2 0]]})
    Spec.assertEq s Nothing (Oracle.render unattached)
    let animate = withFace (\f -> (typed [CardType.Enchantment] [Subtype.Listed ListedSubtype.Aura] f) {Face.enchant = [graveyard PlayerRelation.AnyPlayer (Just (Filter.HasCardType CardType.Creature))]})
    Spec.assertEq s Nothing (Oracle.render animate)

  -- CR 400.7 / 400.3: a card returns to its owner's hand, or from your
  -- graveyard to your hand or the battlefield; it is put on top of or into a
  -- library by place, and exiled (CR 701.13a).
  Spec.it s "render prints a zone change by where it goes" $ do
    let creature = [(target, TargetSlot.required Pool.Creatures Nothing)]
        mine = [(target, graveyard PlayerRelation.You (Just (Filter.HasCardType CardType.Creature)))]
        to zone slots = Foldable.concat (Oracle.abilities (spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) zone)]] slots))
    Spec.assertEq s [Text.pack "Return target creature to its owner's hand."] (to Zone.Hand creature)
    Spec.assertEq s [Text.pack "Return target creature card from your graveyard to your hand."] (to Zone.Hand mine)
    Spec.assertEq s [Text.pack "Exile target creature."] (to Zone.Exile creature)
    Spec.assertEq s [Text.pack "Put target creature on the bottom of its owner's library."] (to Zone.Library creature)
    Spec.assertEq s [Text.pack "Return target creature card from your graveyard to the battlefield."] (to Zone.Battlefield mine)
    Spec.assertEq s [] (to Zone.Battlefield creature)
    let tapped = (move (ObjectRef.InSlot target) Zone.Battlefield) {MoveToZone.riders = EntryRiders.defaultValue {EntryRiders.tapped = TapState.Tapped}}
    Spec.assertEq s [[Text.pack "Return target creature card from your graveyard to the battlefield tapped."]] (Oracle.abilities (spell [clause [Effect.MoveToZone tapped]] mine))
    let placed placement = Foldable.concat (Oracle.abilities (spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Library) {MoveToZone.placement = placement}]] creature))
    Spec.assertEq s [Text.pack "Put target creature on top of its owner's library."] (placed (LibraryPlacement.Stated LibraryPosition.Top))
    Spec.assertEq s (fmap Text.pack ["Put target creature into its owner's library second from the top.", "Target creature's owner puts it into their library second from the top.", "The owner of target creature puts it into their library second from the top."]) (placed (LibraryPlacement.Beneath (Quantity.Literal 1)))
    let theirs = [(target, (graveyard PlayerRelation.Opponent Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2)), TargetSlot.together = Just Together.InOneZone})]
    Spec.assertEq s (fmap (\hand -> Text.pack ("Return two target cards from an opponent's graveyard to " <> hand <> ".")) ["their hand", "their owners' hands", "their owner's hand"]) (to Zone.Hand theirs)
    let oneOfTheirs = [(target, graveyard PlayerRelation.Opponent Nothing)]
    Spec.assertEq s [Text.pack "Return target card from an opponent's graveyard to its owner's hand.", Text.pack "Return target card from an opponent's graveyard to their hand."] (to Zone.Hand oneOfTheirs)
    let single = [(target, (graveyard PlayerRelation.AnyPlayer Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 0 (Just 3)), TargetSlot.together = Just Together.InOneZone})]
    Spec.assertEq s [Text.pack "Exile up to three target cards from a single graveyard."] (to Zone.Exile single)
    let anywhere = [(target, graveyard PlayerRelation.AnyPlayer Nothing)]
    Spec.assertEq s [Text.pack "Exile target card from a graveyard."] (to Zone.Exile anywhere)
    let rest = [(target, (graveyard PlayerRelation.You Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 2 (Just 2)), TargetSlot.together = Just (Together.Differing DifferentIn.ManaValues)})]
    Spec.assertEq s [Text.pack "Return two target cards with different mana values from your graveyard to your hand."] (to Zone.Hand rest)
    let beam = [(target, (TargetSlot.required Pool.Creatures (Just Filter.IsTapped)) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 0 (Just 2)), TargetSlot.together = Just (Together.Differing DifferentIn.Controllers)})]
    Spec.assertEq s [Text.pack "Exile up to two target tapped creatures with different controllers.", Text.pack "Exile up to two target tapped creatures controlled by different players."] (to Zone.Exile beam)

  -- Several objects go to "their owners' hands" (Evacuation) or "their
  -- owner's hand" (Retract), and a description of them reads "all" or, in the
  -- singular, "each" (Denizen of the Deep), as printings differ.
  Spec.it s "render returns several objects to their owners' hands" $ do
    let evacuation = spell [clause [Effect.MoveToZone (move (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature)) Zone.Hand)]] []
    Spec.assertEq s [[Text.pack "Return all creatures to their owners' hands.", Text.pack "Return all creatures to their owner's hand.", Text.pack "Return each creature to its owner's hand."]] (Oracle.abilities evacuation)

  -- CR 400.7 / 603.10a: what a dying creature became is "it" after the event
  -- (Undying Beast); a card returns from your graveyard by name (Reassembling
  -- Skeleton).
  Spec.it s "render calls the card a dying creature became it" $ do
    let beast = triggered (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) [clause [Effect.MoveToZone (move (ObjectRef.InSlot became) Zone.Hand)]] []
    Spec.assertEq s (Just (Text.pack "When Spark dies, return it to its owner's hand.")) (Oracle.render (withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [beast]})))
    let rising = activated (Cost.MkCost (Just (ManaCost.MkManaCost [green])) []) (Effect.MoveToZone (move (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) Zone.Battlefield) {MoveToZone.origin = Just Zone.Graveyard})
    Spec.assertEq s (Just (Text.pack "{G}: Return Spark from your graveyard to the battlefield.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [rising]})))

  -- CR 110.4a: every permanent type is "permanent", and with land negated
  -- "nonland permanent" (Restoration Seminar); every type but land is not,
  -- since it admits an artifact land.
  Spec.it s "render names a permanent card" $ do
    let permanents = [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker]
        seminar f = spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Battlefield)]] [(target, graveyard PlayerRelation.You (Just f))]
        nonland = Filter.And [Filter.Or (fmap Filter.HasCardType permanents), Filter.Not (Filter.HasCardType CardType.Land)]
        allButLand = Filter.Or (fmap Filter.HasCardType (filter (/= CardType.Land) permanents))
    Spec.assertEq s (Just (Text.pack "Return target nonland permanent card from your graveyard to the battlefield.")) (Oracle.render (seminar nonland))
    Spec.assertBool s (Oracle.render (seminar allButLand) /= Oracle.render (seminar nonland)) "all but land read as nonland"

  -- A nonlegendary object reads so (Cytoshape) or as one "that isn't
  -- legendary" (Urza's Ruinous Blast), as printings differ.
  Spec.it s "render prints a negated supertype both ways" $ do
    let blast = spell [clause [Effect.MoveToZone (move (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary))])) Zone.Exile)]] []
    Spec.assertEq s (Just (Text.pack "Exile all nonlegendary creatures.")) (Oracle.render blast)
    Spec.assertBool s (Oracle.says blast (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Exile all creatures that aren't legendary.")) "no \"that aren't legendary\""

  -- CR 700.6: legendary, artifact or Saga, in any order, is "historic".
  Spec.it s "render names historic and nonhistoric" $ do
    let historic = Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga), Filter.HasCardType CardType.Artifact, Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary)]
        exile f = spell [clause [Effect.MoveToZone (move (ObjectRef.EachMatching f) Zone.Exile)]] []
    Spec.assertEq s (Just (Text.pack "Exile all historic creatures.")) (Oracle.render (exile (Filter.And [historic, Filter.HasCardType CardType.Creature])))
    Spec.assertEq s (Just (Text.pack "Exile all creatures that aren't historic.")) (Oracle.render (exile (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not historic])))
  -- CR 700.12: the five outlaw creature types, in any order, are "outlaw".
  Spec.it s "render names outlaws and non-outlaws" $ do
    let outlaws = Filter.Or (fmap Filter.HasSubtype [Subtype.Listed ListedSubtype.Warlock, Subtype.Listed ListedSubtype.Assassin, Subtype.Listed ListedSubtype.Mercenary, Subtype.Listed ListedSubtype.Pirate, Subtype.Listed ListedSubtype.Rogue])
        exile f = spell [clause [Effect.MoveToZone (move (ObjectRef.EachMatching f) Zone.Exile)]] []
    Spec.assertEq s (Just (Text.pack "Exile all outlaws.")) (Oracle.render (exile outlaws))
    Spec.assertEq s (Just (Text.pack "Exile all non-outlaw creatures.")) (Oracle.render (exile (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not outlaws])))

  -- CR 701.7a / 111.4: a token by its size, colours, subtypes in its name's
  -- order, card types and keywords, and its own name where it has one.
  Spec.it s "render prints a token by its characteristics" $ do
    Spec.assertEq s (Just (Text.pack "Create two 1/1 red Goblin creature tokens.")) (Oracle.render (spell [clause [create 2 (token "Goblin Token" [Color.Red] [Subtype.Listed ListedSubtype.Goblin] 1 [])]] []))
    Spec.assertEq s (Just (Text.pack "Create a 1/1 blue Faerie Dragon creature token with flying.")) (Oracle.render (spell [clause [create 1 (token "Faerie Dragon Token" [Color.Blue] [Subtype.Listed ListedSubtype.Dragon, Subtype.Listed ListedSubtype.Faerie] 1 [Keyword.Flying])]] []))
    Spec.assertEq s (Just (Text.pack "Create an 8/8 colorless Elf Warrior creature token.")) (Oracle.render (spell [clause [create 1 (token "Elf Warrior Token" [] [Subtype.Listed ListedSubtype.Elf, Subtype.Listed ListedSubtype.Warrior] 8 [])]] []))
    Spec.assertEq s (Just (Text.pack "Create a 1/1 green and white Elf Warrior creature token.")) (Oracle.render (spell [clause [create 1 (token "Elf Warrior Token" [Color.Green, Color.White] [Subtype.Listed ListedSubtype.Elf, Subtype.Listed ListedSubtype.Warrior] 1 [])]] []))
    Spec.assertEq s (Just (Text.pack "Create a 2/2 green Sheep creature token named Rabid Sheep.")) (Oracle.render (spell [clause [create 1 (token "Rabid Sheep" [Color.Green] [Subtype.Listed ListedSubtype.Sheep] 2 [])]] []))

  -- CR 122.1: counters by kind and number, on "each" of several objects.
  Spec.it s "render puts counters on objects" $ do
    let creature = [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s (Just (Text.pack "Put a +1/+1 counter on target creature.")) (Oracle.render (spell [clause [counters CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot target)]] creature))
    Spec.assertEq s (Just (Text.pack "Put two -1/-1 counters on each creature.")) (Oracle.render (spell [clause [counters CounterKind.MinusOneMinusOne 2 (ObjectRef.EachMatching (Filter.HasCardType CardType.Creature))]] []))
    Spec.assertEq s (Just (Text.pack "Put an indestructible counter on target creature.")) (Oracle.render (spell [clause [counters (CounterKind.Keyword Keyword.Indestructible) 1 (ObjectRef.InSlot target)]] creature))
    -- Raven's Run: three placements on three objects share one verb, the
    -- third slot excluding the other two.
    let slot :: Integer -> SlotName.SlotName
        slot n = SlotName.MkSlotName (Text.pack ("target" <> show n))
        unbound n = Filter.Not (Filter.IsBound (slot n))
        three = [(slot 1, TargetSlot.required Pool.Creatures Nothing), (slot 2, TargetSlot.required Pool.Creatures (Just (unbound 1))), (slot 3, TargetSlot.required Pool.Creatures (Just (Filter.And [unbound 1, unbound 2])))]
        part kind n s_ = PutCountersPart.MkPutCountersPart kind [] (Quantity.Literal n) (ObjectRef.InSlot s_)
        placed = countersAnd CounterKind.MinusOneMinusOne 1 (ObjectRef.InSlot (slot 1)) (fmap (\n -> part CounterKind.MinusOneMinusOne n (slot n)) [2, 3])
    Spec.assertEq s (Just (Text.pack "Put a -1/-1 counter on target creature, two -1/-1 counters on another target creature, and three -1/-1 counters on a third target creature.")) (Oracle.render (spell [clause [placed]] three))
    -- Champion of Dusan: two kinds on one object, in one instruction. Two
    -- instructions are not that sentence.
    Spec.assertEq s (Just (Text.pack "Put a +1/+1 counter and a trample counter on target creature.")) (Oracle.render (spell [clause [countersAnd CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot target) [part (CounterKind.Keyword Keyword.Trample) 1 target]]] creature))
    Spec.assertBool s (not (Oracle.says (spell [clause [counters CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot target), counters (CounterKind.Keyword Keyword.Trample) 1 (ObjectRef.InSlot target)]] creature) (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Put a +1/+1 counter and a trample counter on target creature."))) "two instructions read as one"

  -- CR 701.41a: support names the instruction it means, on a spell for up to
  -- N target creatures (Lead by Example) and on a permanent for up to N other
  -- ones (Joraga Auxiliary); a spell may print the instruction instead (Travel
  -- Preparations), so it renders first.
  Spec.it s "render prints support as the instruction or its name" $ do
    let instruction = counters CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot target)
    Spec.assertEq s [[Text.pack "Put a +1/+1 counter on each of up to two target creatures.", Text.pack "Support 2.", Text.pack "Choose up to two target creatures. Put a +1/+1 counter on each of them."]] (Oracle.abilities (spell [clause [instruction]] [(target, upTo 2 Nothing)]))
    let ability slot = withFace (\f -> f {Face.activatedAbilities = [(activated (Cost.MkCost (Just (ManaCost.MkManaCost [green])) []) instruction) {ActivatedAbility.modal = payload [clause [instruction]] [(target, slot)]}]})
    Spec.assertEq s [[Text.pack "{G}: Put a +1/+1 counter on each of up to two other target creatures.", Text.pack "{G}: Support 2.", Text.pack "{G}: Put a +1/+1 counter on each of up to two target creatures other than ~.", Text.pack "{G}: Put a +1/+1 counter on each of up to two target creatures other than Spark."]] (Oracle.abilities (ability (upTo 2 (Just (Filter.Not Filter.IsSource)))))
    Spec.assertEq s [[Text.pack "{G}: Put a +1/+1 counter on each of up to two target creatures.", Text.pack "{G}: Choose up to two target creatures. Put a +1/+1 counter on each of them."]] (Oracle.abilities (ability (upTo 2 Nothing)))

  -- CR 701.26a: tapping and untapping; "another target" for one other object.
  -- A permanent picked at random is not a chosen one, so it renders nothing.
  Spec.it s "render taps and untaps" $ do
    Spec.assertEq s (Just (Text.pack "Tap another target creature.")) (Oracle.render (spell [clause [Effect.Tap (Tap.plain (ObjectRef.InSlot target))]] [(target, TargetSlot.required Pool.Creatures (Just (Filter.Not Filter.IsSource)))]))
    let untapYours = spell [clause [Effect.Untap (Untap.plain (ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))]] []
    Spec.assertEq s [[Text.pack "Untap all creatures you control.", Text.pack "Untap each creature you control."]] (Oracle.abilities untapYours)
    let lands = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Land) (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo (Just (Quantity.Literal 4))) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty)
    Spec.assertEq s (Just (Text.pack "Untap up to four lands.")) (Oracle.render (spell [clause [Effect.Untap (Untap.plain lands)]] []))
    let randomLands = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Land) (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo (Just (Quantity.Literal 4))) Nothing Zone.Battlefield Set.empty CardSelection.AtRandom Set.empty)
    Spec.assertEq s Nothing (Oracle.render (spell [clause [Effect.Untap (Untap.plain randomLands)]] []))

  -- CR 701.9: a player discards cards of their choice or at random; "you"
  -- discards in the imperative.
  Spec.it s "render prints a discard" $ do
    let player = [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s (Just (Text.pack "Target player discards two cards.")) (Oracle.render (spell [clause [discard (PlayerRef.InSlot target) 2]] player))
    Spec.assertEq s (Just (Text.pack "Discard a card.")) (Oracle.render (spell [clause [discard (PlayerRef.Relative PlayerRelation.You) 1]] []))
    let random = Effect.Discard (Discard.These (TheseDiscard.MkTheseDiscard (ObjectRef.RandomCard (RandomCard.MkRandomCard HiddenZone.Hand (PlayerRef.InSlot target) (Filter.And []) (Quantity.Literal 2))) Nothing))
    Spec.assertEq s (Just (Text.pack "Target player discards two cards at random.")) (Oracle.render (spell [clause [random]] player))
    let loot = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 1, discard (PlayerRef.Relative PlayerRelation.You) 1]] []
    Spec.assertBool s (Foldable.elem (Text.pack "Draw a card, then discard a card.") (Foldable.concat (Oracle.abilities loot))) "no \", then\""

  -- CR 615.7: a shield preventing the next damage this turn.
  Spec.it s "render prints a prevention shield" $ do
    let shield kind ref = Effect.PreventNextDamage (PreventNextDamage.MkPreventNextDamage Duration.UntilEndOfTurn kind (Just ref) Nothing Nothing Nothing (Filter.And []) (Quantity.Literal 3) Seq.empty)
    Spec.assertEq s (Just (Text.pack "Prevent the next 3 damage that would be dealt to any target this turn.")) (Oracle.render (spell [clause [shield Nothing (ObjectRef.InSlot target)]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]))
    Spec.assertEq s (Just (Text.pack "Prevent the next 3 combat damage that would be dealt to you this turn.")) (Oracle.render (spell [clause [shield (Just DamageKind.Combat) (ObjectRef.InSlot you)]] []))

  -- CR 608.2h: a count reads "for each" object or "equal to the number of"
  -- them, as printings differ (Fruition, Clearwater Goblet; Theft of Dreams,
  -- Dream Salvage), "for each" first; permanents nothing else places are "on
  -- the battlefield", and a factor reads before "for each" (Gerrard's Wisdom).
  Spec.it s "render counts objects for each or equal to their number" $ do
    let forests = countOf (Filter.HasSubtype (Subtype.Listed ListedSubtype.Forest)) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
    Spec.assertEq s [[Text.pack "You gain 1 life for each Forest on the battlefield.", Text.pack "You gain life equal to the number of Forests on the battlefield.", Text.pack "You gain X life, where X is the number of Forests on the battlefield.", Text.pack "For each Forest on the battlefield, you gain 1 life."]] (Oracle.abilities (spell [clause [gainLifeBy forests]] []))
    let hand = countOf (Filter.And []) (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You))
    Spec.assertEq s [[Text.pack "You gain 2 life for each card in your hand.", Text.pack "You gain X life, where X is twice the number of cards in your hand.", Text.pack "You gain life equal to twice the number of cards in your hand.", Text.pack "For each card in your hand, you gain 2 life."]] (Oracle.abilities (spell [clause [gainLifeBy (Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal 2) hand)))]] []))
    let tapped = countOf (Filter.And [Filter.HasCardType CardType.Creature, Filter.IsTapped, Filter.HeldByBound Holder.Controller target]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
        opponent = [(target, TargetSlot.required Pool.Players (Just (Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent))))]
    Spec.assertEq s [[Text.pack "Draw a card for each tapped creature target opponent controls.", Text.pack "Draw cards equal to the number of tapped creatures target opponent controls.", Text.pack "Draw X cards, where X is the number of tapped creatures target opponent controls.", Text.pack "You draw X cards, where X is the number of tapped creatures target opponent controls.", Text.pack "You draw a card for each tapped creature target opponent controls.", Text.pack "You draw cards equal to the number of tapped creatures target opponent controls.", Text.pack "For each tapped creature target opponent controls, draw a card.", Text.pack "For each tapped creature target opponent controls, you draw a card."]] (Oracle.abilities (spell [clause [Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) tapped Nothing Nothing Nothing Nothing False)]] opponent))
    -- An instant-or-sorcery count reads "and" (Cosmic Epiphany, Tribute to
    -- Urborg).
    let spells = countOf (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]) (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))
    Spec.assertEq s [[Text.pack "Draw a card for each instant or sorcery card in your graveyard.", Text.pack "Draw a card for each instant and/or sorcery card in your graveyard.", Text.pack "Draw a card for each instant and sorcery card in your graveyard.", Text.pack "Draw cards equal to the number of instant or sorcery cards in your graveyard.", Text.pack "Draw cards equal to the number of instant and sorcery cards in your graveyard.", Text.pack "Draw X cards, where X is the number of instant or sorcery cards in your graveyard.", Text.pack "Draw X cards, where X is the number of instant and sorcery cards in your graveyard.", Text.pack "Draw X cards, where X is the number of instant and/or sorcery cards in your graveyard.", Text.pack "Draw X cards, where X is the number of cards that are instants and/or sorceries in your graveyard.", Text.pack "Draw a card for each card that's an instant or a sorcery in your graveyard.", Text.pack "Draw cards equal to the number of instant and/or sorcery cards in your graveyard.", Text.pack "Draw cards equal to the number of cards that are instants and/or sorceries in your graveyard.", Text.pack "You draw X cards, where X is the number of instant or sorcery cards in your graveyard.", Text.pack "You draw X cards, where X is the number of instant and sorcery cards in your graveyard.", Text.pack "You draw X cards, where X is the number of instant and/or sorcery cards in your graveyard.", Text.pack "You draw X cards, where X is the number of cards that are instants and/or sorceries in your graveyard.", Text.pack "You draw a card for each instant or sorcery card in your graveyard.", Text.pack "You draw a card for each instant and/or sorcery card in your graveyard.", Text.pack "You draw a card for each card that's an instant or a sorcery in your graveyard.", Text.pack "You draw a card for each instant and sorcery card in your graveyard.", Text.pack "You draw cards equal to the number of instant or sorcery cards in your graveyard.", Text.pack "You draw cards equal to the number of instant and sorcery cards in your graveyard.", Text.pack "You draw cards equal to the number of instant and/or sorcery cards in your graveyard.", Text.pack "You draw cards equal to the number of cards that are instants and/or sorceries in your graveyard.", Text.pack "For each instant or sorcery card in your graveyard, draw a card.", Text.pack "For each instant or sorcery card in your graveyard, you draw a card.", Text.pack "For each instant and/or sorcery card in your graveyard, draw a card.", Text.pack "For each instant and/or sorcery card in your graveyard, you draw a card.", Text.pack "For each card that's an instant or a sorcery in your graveyard, draw a card.", Text.pack "For each card that's an instant or a sorcery in your graveyard, you draw a card.", Text.pack "For each instant and sorcery card in your graveyard, draw a card.", Text.pack "For each instant and sorcery card in your graveyard, you draw a card."]] (Oracle.abilities (spell [clause [Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) spells Nothing Nothing Nothing Nothing False)]] []))
    -- A three-type count reads "and" with a serial comma (Toil to Renown).
    let tappedKinds = countOf (Filter.And [Filter.IsTapped, Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Creature, Filter.HasCardType CardType.Land]]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
    Spec.assertBool s (Foldable.elem (Text.pack "You gain 1 life for each tapped artifact, creature, and land on the battlefield.") (Foldable.concat (Oracle.abilities (spell [clause [gainLifeBy tappedKinds]] [])))) "no serial-comma 'and' reading"
    let swamps = countOf (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Swamp), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
        coffers = activated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [CostComponent.TapThis]) (Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Black)) swamps ManaRetention.Ordinary Nothing Nothing Nothing False))
    Spec.assertEq s [[Text.pack "{2}, {T}: Add {B} for each Swamp you control.", Text.pack "{2}, {T}: Add an amount of {B} equal to the number of Swamps you control.", Text.pack "{2}, {T}: For each Swamp you control, add {B}."]] (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [coffers]})))
    let theirs = countOf (Filter.HasCardType CardType.Creature) (InZone.MkInZone Zone.Graveyard PlayerRef.Candidate)
    Spec.assertEq s (Just (Text.pack "Each player draws a card for each creature card in their graveyard.")) (Oracle.render (spell [clause [Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.AnyPlayer) theirs Nothing Nothing Nothing Nothing False)]] []))

  -- CR 120.1: damage reads "equal to" a count after its recipients (Rockslide
  -- Ambush) and a characteristic before them (Soul's Fire), each also the
  -- other way, as printings differ, or 1 damage "for each" object counted
  -- (Lotleth Giant); a player's lands are the ones "they control" (Acidic Soil).
  Spec.it s "render deals damage equal to a number" $ do
    let mountains = countOf (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
        ambush = spell [clause [damageBy [(ObjectRef.InSlot target, mountains)]]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s [[Text.pack "Spark deals 1 damage to target creature for each Mountain you control.", Text.pack "Spark deals damage to target creature equal to the number of Mountains you control.", Text.pack "Spark deals damage equal to the number of Mountains you control to target creature.", Text.pack "Spark deals X damage to target creature, where X is the number of Mountains you control."]] (Oracle.abilities ambush)
    let theirs = countOf (Filter.And [Filter.HasCardType CardType.Land, Filter.HeldByRecipient Holder.Controller]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
    Spec.assertEq s (Just (Text.pack "Spark deals 1 damage to each player for each land they control.")) (Oracle.render (spell [clause [damageBy [(ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing), theirs)]]] []))
    let dealer = SlotName.MkSlotName (Text.pack "dealer")
        fire = Effect.DealDamage (DealDamage.MkDealDamage (Seq.singleton (DamagePart.MkDamagePart (ObjectRef.InSlot target) (powerOf dealer))) (Just dealer) Nothing Nothing Nothing Nothing Nothing False False)
        slots = [(dealer, TargetSlot.required Pool.Creatures (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))), (target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s [[Text.pack "Target creature you control deals damage equal to its power to any target.", Text.pack "Target creature you control deals X damage to any target, where X is its power.", Text.pack "Target creature you control deals damage to any target equal to its power.", Text.pack "Target creature you control deals damage equal to that creature's power to any target.", Text.pack "Target creature you control deals X damage to any target, where X is that creature's power.", Text.pack "Target creature you control deals damage to any target equal to that creature's power."]] (Oracle.abilities (spell [clause [fire]] slots))
    let victim f = [(dealer, TargetSlot.required Pool.Creatures (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)))), (target, TargetSlot.required Pool.Creatures (Just f))]
    Spec.assertEq s (Just (Text.pack "Target creature you control deals damage equal to its power to another target creature.")) (Oracle.render (spell [clause [fire]] (victim (Filter.Not (Filter.IsBound dealer)))))
    Spec.assertEq s (Just (Text.pack "Target creature you control deals damage equal to its power to target creature you don't control.")) (Oracle.render (spell [clause [fire]] (victim (Filter.Not (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))))))
    let eater = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (damageBy [(ObjectRef.InSlot target, Quantity.Measure Measure.Power)])
    Spec.assertEq s (Just (Text.pack "{T}: Spark deals damage equal to its power to any target.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [eater {ActivatedAbility.modal = payload [clause [damageBy [(ObjectRef.InSlot target, Quantity.Measure Measure.Power)]]] [(target, TargetSlot.required Pool.AnyTarget Nothing)]}]})))

  -- CR 208.1 / 601.2c: a target's characteristic is "its" once the target is
  -- named (Swords to Plowshares), and names the target where nothing else
  -- does (Soul's Majesty).
  Spec.it s "render reads a target's characteristic as its own" $ do
    let mine = [(target, TargetSlot.required Pool.Creatures (Just (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You))))]
        majesty = spell [clause [Effect.Draw (Draw.MkDraw (PlayerRef.Relative PlayerRelation.You) (powerOf target) Nothing Nothing Nothing Nothing False)]] mine
    Spec.assertEq s [[Text.pack "Draw cards equal to the power of target creature you control.", Text.pack "Draw X cards, where X is target creature you control's power.", Text.pack "Draw X cards, where X is the power of target creature you control.", Text.pack "Draw cards equal to target creature you control's power.", Text.pack "You draw X cards, where X is target creature you control's power.", Text.pack "You draw X cards, where X is the power of target creature you control.", Text.pack "You draw cards equal to target creature you control's power.", Text.pack "You draw cards equal to the power of target creature you control."]] (Oracle.abilities majesty)
    let plowshares = spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Exile), Effect.GainLife (PlayerQuantity.MkPlayerQuantity (PlayerRef.HolderOfBound Holder.Controller Hop.Itself target) (powerOf target))]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertBool s (Foldable.elem (Text.pack "Exile target creature. Its controller gains life equal to its power.") (Foldable.concat (Oracle.abilities plowshares))) "no \"its power\""
    -- An owner is "that player" too (Recoil).
    let recoil = spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Hand), discard (PlayerRef.HolderOfBound Holder.Owner Hop.Itself target) 1]] [(target, TargetSlot.required Pool.Permanents Nothing)]
    Spec.assertBool s (Foldable.elem (Text.pack "Return target permanent to its owner's hand. Then that player discards a card.") (Foldable.concat (Oracle.abilities recoil))) "no \"that player\" for an owner"

  -- CR 107.3: a change that counts reads "for each" (Empyrial Armor) or "+X"
  -- with what X is (Inner Calm, Outer Strength), "for each" first; a change by
  -- the target's own power reads so floored (CR 107.1b, Rush of Blood) and not
  -- bare, which is doubling (CR 701.10b-c, Unleash Fury).
  Spec.it s "render prints a change to power and toughness that counts" $ do
    let hand = countOf (Filter.And []) (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You))
        creature = [(target, TargetSlot.required Pool.Creatures Nothing)]
        calm = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (ptBy hand hand)]] creature
    Spec.assertEq s (Just (Text.pack "Target creature gets +1/+1 until end of turn for each card in your hand.")) (Oracle.render calm)
    Spec.assertBool s (Oracle.says calm (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Target creature gets +1/+1 for each card in your hand until end of turn.")) "no \"for each\" before the duration (Ral's Staticaster)"
    Spec.assertBool s (Oracle.says calm (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Target creature gets +X/+X until end of turn, where X is the number of cards in your hand.")) "no \"where X is\""
    let artifacts = countOf (Filter.And [Filter.HasCardType CardType.Artifact, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
    Spec.assertEq s (Just (Text.pack "Spark gets +1/+0 for each artifact you control.")) (Oracle.render (withFace (\f -> f {Face.staticAbilities = [static (Affected.Matching Filter.IsSource) [ptBy artifacts (Quantity.Literal 0)]]})))
    Spec.assertEq s (Just (Text.pack "Target creature gets +X/+0 until end of turn, where X is its power.")) (Oracle.render (spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (ptBy (Quantity.Arithmetic (Arithmetic.NonNegative (powerOf target))) (Quantity.Literal 0))]] creature))
    Spec.assertEq s (Just (Text.pack "Double target creature's power until end of turn.")) (Oracle.render (spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (ptBy (powerOf target) (Quantity.Literal 0))]] creature))

  -- CR 604.3 / 208.2: a characteristic-defining ability gives the stars a face
  -- prints, both "each" (Nightmare) or one (Sylvan Yeti).
  Spec.it s "render prints a characteristic-defining power and toughness" $ do
    let swamps = countOf (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Swamp), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))
        starred p t = withFace (\f -> f {Face.power = Just (Power.MkPower p), Face.toughness = Just (Toughness.MkToughness t), Face.characteristicPT = Just (CharacteristicPT.MkCharacteristicPT swamps swamps)})
    Spec.assertEq s (Just (Text.pack "Spark's power and toughness are each equal to the number of Swamps you control.")) (Oracle.render (starred Quantity.Star Quantity.Star))
    Spec.assertEq s (Just (Text.pack "Spark's power is equal to the number of Swamps you control.")) (Oracle.render (starred Quantity.Star (Quantity.Literal 4)))
    let spells = countOf (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]) (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))
        drake = withFace (\f -> f {Face.power = Just (Power.MkPower Quantity.Star), Face.toughness = Just (Toughness.MkToughness (Quantity.Literal 4)), Face.characteristicPT = Just (CharacteristicPT.MkCharacteristicPT spells spells)})
    Spec.assertBool s (Oracle.says drake (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Spark's power is equal to the number of instant and sorcery cards in your graveyard.")) "no \"instant and sorcery cards\""

  -- CR 604.3 / 903.4: a colour-defining ability says so when it leaves the
  -- colour identity alone (Fallaji Wayfarer), and nothing when it does not
  -- (Transguild Courier).
  Spec.it s "render prints a colour-defining ability and whether it reaches the colour identity" $ do
    let defining outside = withFace (\f -> f {Face.characteristicColors = Just CharacteristicColors.MkCharacteristicColors {CharacteristicColors.colors = Set.fromList Color.five, CharacteristicColors.chosen = False, CharacteristicColors.outsideIdentity = outside}})
    Spec.assertEq s (Just (Text.pack "Spark is all colors. This ability doesn't affect its color identity.")) (Oracle.render (defining True))
    Spec.assertEq s (Just (Text.pack "Spark is all colors.")) (Oracle.render (defining False))

  -- CR 111.1 / 122.1: tokens and counters "for each" object counted, or "a
  -- number of" them (Endless Swarm, Tyranid Invasion; Khabal Ghoul, Rhovanion
  -- Rampager), "for each" first; a token's "for each" leads the sentence too
  -- (Crescent Island Temple).
  Spec.it s "render creates tokens and puts counters by a count" $ do
    let hand = countOf (Filter.And []) (InZone.MkInZone Zone.Hand (PlayerRef.Relative PlayerRelation.You))
        snake = token "Snake Token" [Color.Green] [Subtype.Listed ListedSubtype.Snake] 1 []
        swarm = Effect.Create (Create.MkCreate hand snake EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [] False False)
    Spec.assertEq s [[Text.pack "Create a 1/1 green Snake creature token for each card in your hand.", Text.pack "For each card in your hand, create a 1/1 green Snake creature token.", Text.pack "You create a 1/1 green Snake creature token for each card in your hand.", Text.pack "Create a number of 1/1 green Snake creature tokens equal to the number of cards in your hand.", Text.pack "You create a number of 1/1 green Snake creature tokens equal to the number of cards in your hand.", Text.pack "Create X 1/1 green Snake creature tokens, where X is the number of cards in your hand.", Text.pack "You create X 1/1 green Snake creature tokens, where X is the number of cards in your hand.", Text.pack "For each card in your hand, you create a 1/1 green Snake creature token."]] (Oracle.abilities (spell [clause [swarm]] []))
    let opponents = Quantity.Count (Count.MkCount (Scope.OverPlayers (PlayerRef.Relative PlayerRelation.Opponent)) (Filter.And []) Aggregation.Members)
        invasion = Effect.Create (Create.MkCreate opponents snake EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [] False False)
    Spec.assertBool s (Oracle.says (spell [clause [invasion]] []) (CardName.MkCardName (Text.pack "Spark")) (Text.pack "Create a number of 1/1 green Snake creature tokens equal to the number of opponents you have.")) "no \"opponents you have\""
    let ghoul = Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] hand (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) Nothing Nothing Nothing [])
    Spec.assertEq s [[Text.pack "Put a +1/+1 counter on Spark for each card in your hand.", Text.pack "Put a number of +1/+1 counters on Spark equal to the number of cards in your hand.", Text.pack "Put X +1/+1 counters on Spark, where X is the number of cards in your hand.", Text.pack "For each card in your hand, put a +1/+1 counter on Spark."]] (Oracle.abilities (spell [clause [ghoul]] []))

  -- A limit on the total has no wording, so a limited placement can't pass as a plain one.
  Spec.it s "render prints no placement limited by a total" $ do
    let limited = Effect.PutCounters (PutCounters.MkPutCounters CounterKind.PlusOnePlusOne [] (Quantity.Literal 1) (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "self"))) (Just 7) Nothing Nothing [])
    Spec.assertEq s Nothing (Oracle.render (spell [clause [limited]] []))

  -- CR 118.12: a cost paid on resolution. "Unless" makes the instructions
  -- the branch where it wasn't paid (CR 118.12a), whoever is offered it: the
  -- controller of a spell a slot names, you, or any player. A cost may be
  -- paid "for each" object counted (Rakshasa's Disdain).
  Spec.it s "render prints a cost paid on resolution" $ do
    let spellSlot = [(target, TargetSlot.required Pool.Spells Nothing)]
        counter = Effect.Counter (Counter.MkCounter (ObjectRef.InSlot target) Nothing Nothing Nothing)
        leak = spell [(clause [counter]) {Clause.payGate = Just (gate PayBranch.IfNotPaid (PlayerRef.HolderOfBound Holder.Controller Hop.Itself target) (mana [ManaSymbol.Generic 3]))}] spellSlot
    Spec.assertEq s (Just (Text.pack "Counter target spell unless its controller pays {3}.")) (Oracle.render leak)
    let graveyardCards = countOf (Filter.And []) (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))
        disdain = spell [(clause [counter]) {Clause.payGate = Just ((gate PayBranch.IfNotPaid (PlayerRef.HolderOfBound Holder.Controller Hop.Itself target) (mana [ManaSymbol.Generic 1])) {PayGate.perEach = Just graveyardCards})}] spellSlot
    Spec.assertEq s (Just (Text.pack "Counter target spell unless its controller pays {1} for each card in your graveyard.")) (Oracle.render disdain)
    let choosing options = spell [(clause [counter]) {Clause.payGate = Just ((gate PayBranch.IfNotPaid (PlayerRef.HolderOfBound Holder.Controller Hop.Itself target) (mana [ManaSymbol.Generic 1])) {PayGate.cost = CostChoice.MkCostChoice options})}] spellSlot
        life = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = [CostComponent.PayLife (CostAmount.Fixed 1)]}
        discards = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.And []) CardSelection.ByChoice Nothing Set.empty)]}
    Spec.assertEq s (Just (Text.pack "Counter target spell unless its controller pays {1} or 1 life.")) (Oracle.render (choosing (mana [ManaSymbol.Generic 1] :| [life])))
    Spec.assertEq s (Just (Text.pack "Counter target spell unless its controller discards a card or pays 1 life.")) (Oracle.render (choosing (discards :| [life])))
    -- A third option has no rendering yet, so the card stays unrendered.
    Spec.assertEq s Nothing (Oracle.render (choosing (mana [ManaSymbol.Generic 1] :| [life, discards])))
    let seer = triggered (TriggerCondition.Leaves (LeavesTrigger.dies LeavingPermanent.Self)) [(clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.payGate = Just (gate (PayBranch.IfPaid Nothing) (PlayerRef.InSlot you) (mana [ManaSymbol.Generic 1, ManaSymbol.OfType (ManaType.Colored Color.Blue)]))}] []
    Spec.assertEq s [[Text.pack "When Spark dies, you may pay {1}{U}. If you do, draw a card.", Text.pack "When Spark dies, you may pay {1}{U}. If you do, you draw a card.", Text.pack "When Spark die, you may pay {1}{U}. If you do, draw a card.", Text.pack "When Spark die, you may pay {1}{U}. If you do, you draw a card.", Text.pack "Whenever Spark dies, you may pay {1}{U}. If you do, draw a card.", Text.pack "Whenever Spark dies, you may pay {1}{U}. If you do, you draw a card."]] (Oracle.abilities (withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [seer]})))
    let mountain = Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain)) Set.empty)]
        upkeep = TriggerCondition.StepBegins (StepBegins.MkStepBegins (Phase.Beginning BeginningStep.Upkeep) Nothing (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))
        lithophage = triggered upkeep [(clause [sacrifice]) {Clause.payGate = Just (gate PayBranch.IfNotPaid (PlayerRef.InSlot you) mountain)}] []
    Spec.assertEq s (Just (Text.pack "At the beginning of your upkeep, sacrifice Spark unless you sacrifice a Mountain.")) (Oracle.render (withFace (\f -> f {Face.triggeredAbilities = [lithophage]})))
    let shade = activated (mana [ManaSymbol.OfType (ManaType.Colored Color.Black)]) (modify (ObjectRef.InSlot self) Duration.UntilEndOfTurn (pt 1 1))
        unlessAny = shade {ActivatedAbility.modal = payload [(clause [modify (ObjectRef.InSlot self) Duration.UntilEndOfTurn (pt 1 1)]) {Clause.payGate = Just (gate PayBranch.IfNonePaid (PlayerRef.Relative PlayerRelation.AnyPlayer) (mana [ManaSymbol.Generic 2]))}] []}
    Spec.assertEq s (Just (Text.pack "{B}: Spark gets +1/+1 until end of turn unless any player pays {2}.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [unlessAny]})))
    let blight = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [(clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.payGate = Just (gate (PayBranch.IfPaid Nothing) (PlayerRef.InSlot you) (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Blight (BlightCost.MkBlightCost (CostAmount.Fixed 1) Nothing)]))}] []
    Spec.assertEq s (Just (Text.pack "When Spark enters, you may blight 1. If you do, draw a card.")) (Oracle.render (withFace (\f -> (typed [CardType.Enchantment] [] f) {Face.triggeredAbilities = [blight]})))
    -- The "may" of the instruction after the payer's (Wandering Archaic).
    let mayAfter = (clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.optionality = Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst, Clause.payGate = Just (gate PayBranch.IfNotPaid (PlayerRef.InSlot target) (mana [ManaSymbol.Generic 2]))}
        archaic = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [mayAfter] [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s (Just (Text.pack "When Spark enters, target player may pay {2}. If they don't, you may draw a card.")) (Oracle.render (withFace (\f -> (typed [CardType.Enchantment] [] f) {Face.triggeredAbilities = [archaic]})))
    -- The same order under "unless" (Complicate's cycling trigger, CR 118.12a).
    let mayUnless = (clause [counter]) {Clause.optionality = Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst, Clause.payGate = Just (gate PayBranch.IfNotPaid (PlayerRef.HolderOfBound Holder.Controller Hop.Itself target) (mana [ManaSymbol.Generic 1]))}
        complicate = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [mayUnless] spellSlot
        complicateCard = withFace (\f -> (typed [CardType.Enchantment] [] f) {Face.triggeredAbilities = [complicate]})
    Spec.assertBool s (Oracle.says complicateCard spark (Text.pack "When Spark enters, you may counter target spell unless its controller pays {1}.")) "the \"may\" before \"unless\" unsaid"
    let goblin = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 2)) (Filter.HasCardType CardType.Creature) CardSelection.ByChoice Nothing Set.empty)]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Discard two creature cards: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [goblin]})))
    let font = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 3)) (Filter.And [Filter.HasCardType CardType.Artifact, Filter.IsToken]) (Set.singleton DifferentIn.Names))]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Sacrifice three artifact tokens with different names: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [font]})))
    -- Ormos, Archive Keeper's cost.
    let ormos = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 3)) (Filter.And []) CardSelection.ByChoice Nothing (Set.singleton DifferentIn.Names))]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Discard three cards with different names: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [ormos]})))
    let helm = activated (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 3])) [CostComponent.DiscardCards (DiscardCards.MkDiscardCards (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.And []) CardSelection.AtRandom Nothing Set.empty)]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "{3}, Discard a card at random: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [helm]})))
    let slate = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.DiscardCards (DiscardCards.MkDiscardCards ObjectCount.Every (Filter.And []) CardSelection.ByChoice Nothing Set.empty)]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Discard your hand: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [slate]})))

  -- CR 118.1 / CR 107.14: costs that move the source, spend counters or energy,
  -- or tap other permanents.
  Spec.it s "render prints the costs of returning, exiling, tapping and removing counters" $ do
    let costed components = Oracle.render (withFace (\f -> f {Face.activatedAbilities = [activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) components) (draw (PlayerRef.Relative PlayerRelation.You) 1)]}))
        yours = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
        removing n spread f = CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly n) (WhichCounters.OfKind CounterKind.PlusOnePlusOne) f spread Nothing)
    Spec.assertEq s (Just (Text.pack "Return Spark to its owner's hand: Draw a card.")) (costed [CostComponent.ReturnThis])
    Spec.assertEq s (Just (Text.pack "{T}, Exile Spark: Draw a card.")) (costed [CostComponent.TapThis, CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Battlefield CostDestination.Exile)])
    Spec.assertEq s (Just (Text.pack "{T}, Put Spark on the bottom of its owner's library: Draw a card.")) (costed [CostComponent.TapThis, CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Battlefield CostDestination.LibraryBottom)])
    Spec.assertEq s (Just (Text.pack "Exile Spark from your graveyard: Draw a card.")) (costed [CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.Exile)])
    Spec.assertEq s (Just (Text.pack "Exile Spark from your hand: Draw a card.")) (costed [CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Hand CostDestination.Exile)])
    Spec.assertEq s (Just (Text.pack "Reveal Spark from your hand: Draw a card.")) (costed [CostComponent.RevealThis])
    Spec.assertEq s (Just (Text.pack "Put Spark from your graveyard on the bottom of your library: Draw a card.")) (costed [CostComponent.MoveThisFrom (MoveThisFrom.MkMoveThisFrom Zone.Graveyard CostDestination.LibraryBottom)])
    Spec.assertEq s (Just (Text.pack "Pay {E}{E}: Draw a card.")) (costed [CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Fixed 2)])
    Spec.assertEq s (Just (Text.pack "Pay eight {E}: Draw a card.")) (costed [CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Fixed 8)])
    Spec.assertEq s (Just (Text.pack "Pay Spark's mana cost: Draw a card.")) (costed [CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Itself)])
    Spec.assertEq s (Just (Text.pack "Pay enchanted creature's mana cost: Draw a card.")) (costed [CostComponent.PayManaCostOf (ManaCostSource.OfObject Hop.Host)])
    Spec.assertEq s (Just (Text.pack "Pay X {E}: Draw a card.")) (costed [CostComponent.PayPlayerCounters PlayerCounterKind.Energy (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")))])
    Spec.assertEq s (Just (Text.pack "Get five poison counters: Draw a card.")) (costed [CostComponent.PutCountersOnPayer (CountersOnPayer.MkCountersOnPayer PlayerCounterKind.Poison 5)])
    Spec.assertEq s (Just (Text.pack "Get an experience counter: Draw a card.")) (costed [CostComponent.PutCountersOnPayer (CountersOnPayer.MkCountersOnPayer PlayerCounterKind.Experience 1)])
    Spec.assertEq s (Just (Text.pack "Remove two wish counters from Spark: Draw a card.")) (costed [CostComponent.RemoveCountersFromThis (CountersOnThis.MkCountersOnThis (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "wish"))) (CostAmount.Fixed 2) Nothing)])
    Spec.assertEq s (Just (Text.pack "Have target opponent draw three cards: Draw a card.")) (costed [CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.DrawCards 3) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))) GroupQuantifier.EachMember)])
    Spec.assertEq s Nothing (costed [CostComponent.PlayersAct (PlayersActCost.MkPlayersActCost (PlayerCostAction.DrawCards 3) (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "you"))) GroupQuantifier.EachMember)])
    Spec.assertEq s (Just (Text.pack "Remove a -1/-1 counter from Spark: Draw a card.")) (costed [CostComponent.RemoveCountersFromThis (CountersOnThis.MkCountersOnThis CounterKind.MinusOneMinusOne (CostAmount.Fixed 1) Nothing)])
    Spec.assertEq s (Just (Text.pack "Remove a +1/+1 counter from a creature you control: Draw a card.")) (costed [removing (CostAmount.Fixed 1) CounterSpread.FromOne yours])
    Spec.assertEq s (Just (Text.pack "Remove two +1/+1 counters from among creatures you control: Draw a card.")) (costed [removing (CostAmount.Fixed 2) CounterSpread.FromAmong yours])
    Spec.assertEq s (Just (Text.pack "Remove one or more +1/+1 counters from among creatures you control: Draw a card.")) (costed [removing (CostAmount.Fixed 1) CounterSpread.FromAmongAtLeast yours])
    Spec.assertEq s (Just (Text.pack "Remove any number of +1/+1 counters from Spark: Draw a card.")) (costed [removing (CostAmount.Fixed 0) CounterSpread.FromAmongAtLeast Filter.IsSource])
    Spec.assertEq s (Just (Text.pack "Remove X +1/+1 counters from Spark: Draw a card.")) (costed [removing (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))) CounterSpread.FromAmong Filter.IsSource])
    Spec.assertEq s (Just (Text.pack "Remove all wish counters from Spark: Draw a card.")) (costed [CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents ObjectCount.Every (WhichCounters.OfKind (CounterKind.Named (CounterName.UnsafeMkCounterName (Text.pack "wish")))) Filter.IsSource CounterSpread.FromAmong Nothing)])
    Spec.assertEq s (Just (Text.pack "Remove three counters from among creatures you control: Draw a card.")) (costed [CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed 3)) WhichCounters.OfAnyKind yours CounterSpread.FromAmong Nothing)])
    let untapped = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.Not Filter.IsTapped]
    Spec.assertEq s (Just (Text.pack "Tap an untapped creature you control: Draw a card.")) (costed [CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed 1) untapped Nothing TapState.Tapped)])
    Spec.assertEq s (Just (Text.pack "Tap two untapped creatures you control that share a creature type: Draw a card.")) (costed [CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed 2) untapped (Just Trait.CreatureType) TapState.Tapped)])
    Spec.assertEq s (Just (Text.pack "Untap a tapped land an opponent controls: Draw a card.")) (costed [CostComponent.TapPermanents (TapPermanents.MkTapPermanents (CostAmount.Fixed 1) (Filter.And [Filter.IsTapped, Filter.HasCardType CardType.Land, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)]) Nothing TapState.Untapped)])
    Spec.assertEq s (Just (Text.pack "Exile seven other cards from your graveyard: Draw a card.")) (costed [CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed 7)) (Filter.Not Filter.IsSource) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing)])
    Spec.assertEq s (Just (Text.pack "Exile an instant or sorcery card from your graveyard: Draw a card.")) (costed [CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery]) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing)])
    Spec.assertEq s (Just (Text.pack "Exile a creature card from your graveyard and pay its mana cost: Draw a card.")) (costed [CostComponent.MoveCardsFromGraveyard (MoveCardsFromGraveyard.MkMoveCardsFromGraveyard (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasCardType CardType.Creature) CostDestination.Exile (PlayerScope.Related PlayerRelation.You) Nothing), CostComponent.PayManaCostOf ManaCostSource.OfMovedCard])
    Spec.assertEq s Nothing (costed [CostComponent.PayManaCostOf ManaCostSource.OfMovedCard])

  -- CR 705.1 / CR 705.2: "flip a coin", its outcome read by a later clause as
  -- won or lost (Winter Sky), and flipping a coin as a cost (Karplusan Minotaur).
  Spec.it s "render prints a coin flip and the clauses gated on it" $ do
    let coin = SlotName.MkSlotName (Text.pack "flip")
        flipping reading = Effect.FlipCoin FlipCoin.MkFlipCoin {FlipCoin.count = FlipCoin.defaultCount, FlipCoin.reading = reading, FlipCoin.slot = coin, FlipCoin.misses = Nothing, FlipCoin.flipper = FlipCoin.defaultFlipper, FlipCoin.each = Nothing}
        flipped n e = (clause [e]) {Clause.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.InSlot coin) Comparison.Exactly (Quantity.Literal n)))}
        you' = ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.You) Nothing Nothing)
        sky reading = spell [clause [flipping reading], flipped 1 (draw (PlayerRef.Relative PlayerRelation.You) 1), flipped 0 (damageBy [(you', Quantity.Literal 1)])] []
    Spec.assertEq s (Just (Text.pack "Flip a coin. If you win the flip, draw a card. If you lose the flip, Spark deals 1 damage to you.")) (Oracle.render (sky CoinReading.Wins))
    -- A flip no one wins (CR 705.2's first sentence) is no "if you win".
    Spec.assertEq s Nothing (Oracle.render (sky CoinReading.Heads))
    let minotaur = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.FlipCoin]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Flip a coin: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [minotaur]})))

  -- CR 121.1: drawing a card as a cost (Psychic Vortex's cumulative upkeep).
  Spec.it s "render prints a draw as a cost" $ do
    let drawing = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.DrawCard]) (draw (PlayerRef.Relative PlayerRelation.You) 1)
    Spec.assertEq s (Just (Text.pack "Draw a card: Draw a card.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [drawing]})))

  -- CR 107.7: a loyalty ability's cost is its loyalty symbol, the minus a
  -- minus sign; the printed loyalty (CR 306.5a) is no rules text.
  Spec.it s "render prints a loyalty symbol and not the printed loyalty" $ do
    let walker = withFace (\f -> f {Face.loyalty = Just (Loyalty.Literal 3), Face.activatedAbilities = fmap (\c -> activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [c]) (draw (PlayerRef.Relative PlayerRelation.You) 1)) loyalties})
        loyalties = [CostComponent.AddLoyaltyToThis 2, CostComponent.AddLoyaltyToThis 0, CostComponent.RemoveLoyaltyFromThis (CostAmount.Fixed 7), CostComponent.RemoveLoyaltyFromThis (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")))]
    Spec.assertEq s (Just (Text.pack "[+2]: Draw a card.\n[0]: Draw a card.\n[\8722\&7]: Draw a card.\n[\8722X]: Draw a card.")) (Oracle.render walker)

  -- CR 608.2c / 608.2d: a clause hanging off the one before it reads with
  -- it: "If you do" after a "may" (Tweeze), "unless you" before one
  -- (Pillaging Horde), and a pair of which you choose one (Twiddle).
  Spec.it s "render strings a clause with the one it hangs off" $ do
    let mayDiscard = (clause [discard (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.optionality = Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst}
        ifDone = (clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.ifTaken = Just (IfTaken.AnyTaken (NonEmpty.singleton (ClauseIndex.MkClauseIndex 1)))}
        tweeze = spell [clause [damage [(target, 3)]], mayDiscard, ifDone] [(target, TargetSlot.required Pool.AnyTarget Nothing)]
    Spec.assertEq s (Just (Text.pack "Spark deals 3 damage to any target. You may discard a card. If you do, draw a card.")) (Oracle.render tweeze)
    let notDone = (clause [sacrifice]) {Clause.ifTaken = Just (IfTaken.NoneTaken (NonEmpty.singleton (ClauseIndex.MkClauseIndex 0)))}
        horde = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [mayDiscard, notDone] []
    Spec.assertEq s [[Text.pack "When Spark enters, sacrifice it unless you discard a card.", Text.pack "When Spark enters, sacrifice Spark unless you discard a card."]] (Oracle.abilities (withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [horde]})))
    let either' i c = (clause [c]) {Clause.optionality = Optionality.Optional (PlayerRef.Relative PlayerRelation.You) MayPass.AllSeatsFirst, Clause.orElse = Just (OrElse.MkOrElse (Set.singleton (ClauseIndex.MkClauseIndex i)) (PlayerRef.Relative PlayerRelation.You) False CardSelection.ByChoice 1 False Nothing)}
        twiddle = spell [either' 1 (Effect.Tap (Tap.plain (ObjectRef.InSlot target))), either' 0 (Effect.Untap (Untap.plain (ObjectRef.InSlot target)))] [(target, TargetSlot.required Pool.Permanents Nothing)]
    Spec.assertEq s (Just (Text.pack "You may tap or untap target permanent.")) (Oracle.render twiddle)

  -- CR 700.2: modes as a bulleted list after the instruction to choose, each
  -- mode one line; CR 700.2d lets a mode be chosen more than once. Modes that
  -- each only add mana read as one choice of mana (Skyshroud Elf).
  Spec.it s "render prints modes as a bulleted list" $ do
    let chosen selection modes = withFace (\f -> f {Face.spell = Modal.MkModal (Seq.fromList modes) selection ModeMemory.NoMemory ModeListing.Bulleted Seq.empty, Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Instant) []})
        destroying t = Mode.MkMode (Seq.singleton (clause [destroy (ObjectRef.InSlot target) Regenerability.Regenerable])) (Map.singleton target (TargetSlot.required Pool.Permanents (Just (Filter.HasCardType t))))
        drawing = Mode.MkMode (Seq.singleton (clause [draw (PlayerRef.Relative PlayerRelation.You) 1])) Map.empty
    Spec.assertEq s (Just (Text.pack "Choose one \8212\n\8226 Destroy target artifact.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseExactly 1) [destroying CardType.Artifact, drawing]))
    Spec.assertEq s (Just (Text.pack "Choose one or both \8212\n\8226 Destroy target artifact.\n\8226 Destroy target land.")) (Oracle.render (chosen (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 2)) [destroying CardType.Artifact, destroying CardType.Land]))
    Spec.assertEq s (Just (Text.pack "Choose three. You may choose the same mode more than once.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseExactlyWithRepeats (Quantity.Literal 3)) [destroying CardType.Land, drawing]))
    Spec.assertEq s (Just (Text.pack "Choose X. You may choose the same mode more than once.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseExactlyWithRepeats (Quantity.InSlot (SlotName.MkSlotName (Text.pack "X")))) [destroying CardType.Land, drawing]))
    Spec.assertEq s (Just (Text.pack "Choose up to four. You may choose the same mode more than once.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseBetweenWithRepeats (ChooseBetween.MkChooseBetween 0 4)) [destroying CardType.Land, drawing]))
    -- CR 700.2i: each mode headed by its pawprints (CR 107.18), not a bullet.
    Spec.assertEq s (Just (Text.pack "Choose up to five {P} worth of modes. You may choose the same mode more than once.\n{P} \8212 Draw a card.\n{P}{P} \8212 Destroy target land.")) (Oracle.render (chosen (ModeSelection.ChoosePawprints (ChoosePawprints.MkChoosePawprints (Quantity.Literal 5) (Seq.fromList [1, 2]) True False 0)) [drawing, destroying CardType.Land]))
    let remembering memory = withFace (\f -> f {Face.spell = Modal.MkModal (Seq.fromList [destroying CardType.Artifact, drawing]) (ModeSelection.ChooseExactly 1) memory ModeListing.Bulleted Seq.empty, Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Instant) []})
    Spec.assertEq s (Just (Text.pack "Choose one that hasn't been chosen this turn \8212\n\8226 Destroy target artifact.\n\8226 Draw a card.")) (Oracle.render (remembering ModeMemory.ThisTurn))
    let three = [destroying CardType.Artifact, destroying CardType.Land, drawing]
    Spec.assertEq s (Just (Text.pack "Choose two \8212\n\8226 Destroy target artifact.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseExactly 2) three))
    Spec.assertEq s (Just (Text.pack "Choose one or more \8212\n\8226 Destroy target artifact.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 3)) three))
    -- CR 700.2: an instruction replaced while a condition holds (Disciple of
    -- Perdition), "you may" where it only widens the choice.
    let thirteen = Condition.Compares (Compares.MkCompares (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 13))
        instead' = ModeSelection.ChooseInstead . ChooseInstead.MkChooseInstead (Just thirteen) (ModeSelection.ChooseExactly 1)
    Spec.assertEq s (Just (Text.pack "Choose one. If you have exactly 13 life, you may choose both instead.\n\8226 Destroy target artifact.\n\8226 Draw a card.")) (Oracle.render (chosen (instead' (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 2))) [destroying CardType.Artifact, drawing]))
    Spec.assertEq s (Just (Text.pack "Choose one. If you have exactly 13 life, choose one or more instead.\n\8226 Destroy target artifact.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (instead' (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 1 3))) three))
    -- CR 107.1c: "any number" admits zero (Inscription of Insight).
    Spec.assertEq s (Just (Text.pack "Choose one. If you have exactly 13 life, choose any number instead.\n\8226 Destroy target artifact.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (instead' (ModeSelection.ChooseBetween (ChooseBetween.MkChooseBetween 0 3))) three))
    Spec.assertEq s (Just (Text.pack "Choose one. If you have exactly 13 life, choose two instead.\n\8226 Destroy target artifact.\n\8226 Destroy target land.\n\8226 Draw a card.")) (Oracle.render (chosen (instead' (ModeSelection.ChooseExactly 2)) three))
    let adding c = Mode.MkMode (Seq.singleton (clause [Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored c)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False)])) Map.empty
        elf = ActivatedAbility.MkActivatedAbility (mana [ManaSymbol.Generic 1]) [] [] Nothing (Modal.MkModal (Seq.fromList [adding Color.Red, adding Color.White]) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing
    Spec.assertEq s (Just (Text.pack "{1}: Add {R} or {W}.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [elf]})))

  -- CR 608.2c: three or more instructions read one or two at a time (Frantic
  -- Search); an object an earlier instruction named is "it" (Silvar,
  -- Devourer of the Free), a target free as "it" or "that creature"
  -- (Cryogenic Stasis, Burning Cloak), and objects a change to power and
  -- toughness reaches again get "an additional" one (Wild Might, Rhystic
  -- Shield).
  Spec.it s "render strings three instructions and names an object again" $ do
    let lands = ObjectRef.ChosenPermanents (ChosenPermanents.MkChosenPermanents (Filter.HasCardType CardType.Land) (PlayerRef.Relative PlayerRelation.You) (HowMany.UpTo (Just (Quantity.Literal 3))) Nothing Zone.Battlefield Set.empty CardSelection.ByChoice Set.empty)
        search = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 2, discard (PlayerRef.Relative PlayerRelation.You) 2, Effect.Untap (Untap.plain lands)]] []
    Spec.assertBool s (Oracle.says search spark (Text.pack "Draw two cards, then discard two cards. Untap up to three lands.")) "Frantic Search's wording unsaid"
    let pore = spell [clause [draw (PlayerRef.Relative PlayerRelation.You) 3, Effect.Untap (Untap.plain lands), discard (PlayerRef.Relative PlayerRelation.You) 1]] []
    Spec.assertBool s (Oracle.says pore spark (Text.pack "Draw three cards, untap up to three lands, then discard a card.")) "Pore Over the Pages's wording unsaid"
    let creature = [(target, TargetSlot.required Pool.Creatures Nothing)]
        stasis = spell [clause [Effect.Tap (Tap.plain (ObjectRef.InSlot target)), counters CounterKind.Stun 1 (ObjectRef.InSlot target)]] creature
    Spec.assertEq s (Just (Text.pack "Tap target creature and put a stun counter on it.")) (Oracle.render stasis)
    let cloak = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 2 0)], clause [damage [(target, 2)]]] creature
    Spec.assertEq s (Just (Text.pack "Target creature gets +2/+0 until end of turn. Spark deals 2 damage to it.")) (Oracle.render cloak)
    Spec.assertBool s (Oracle.says cloak spark (Text.pack "Target creature gets +2/+0 until end of turn. Spark deals 2 damage to that creature.")) "that creature unsaid"
    let silvar = activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.Sacrifice (Sacrifice.MkSacrifice (ObjectCount.Exactly (CostAmount.Fixed 1)) (Filter.HasSubtype (Subtype.Listed ListedSubtype.Human)) Set.empty)]) (counters CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot self))
        indestructible = silvar {ActivatedAbility.modal = payload [clause [counters CounterKind.PlusOnePlusOne 1 (ObjectRef.InSlot self)], clause [modify (ObjectRef.InSlot self) Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Indestructible)]] []}
    Spec.assertEq s (Just (Text.pack "Sacrifice a Human: Put a +1/+1 counter on Spark. It gains indestructible until end of turn.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [indestructible]})))
    let mine = ObjectRef.EachMatching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])
        shield = spell [clause [modify mine Duration.UntilEndOfTurn (pt 0 1)], clause [modify mine Duration.UntilEndOfTurn (pt 0 2)]] []
    Spec.assertEq s (Just (Text.pack "Creatures you control get +0/+1 until end of turn. They get an additional +0/+2 until end of turn.")) (Oracle.render shield)
    let might = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 1 1)], clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (pt 4 4)]] creature
    Spec.assertBool s (Oracle.says might spark (Text.pack "Target creature gets +1/+1 until end of turn. That creature gets an additional +4/+4 until end of turn.")) "an additional unsaid"

  -- CR 608.2c: "If [condition], [instructions]." A spell's own condition
  -- names it, which the instructions then call "it" (Jilt); an object named
  -- already is "it" in the condition too (Sunpearl Kirin).
  Spec.it s "render prints a condition a clause waits on" $ do
    let kicked = Condition.Compares (Compares.MkCompares (Quantity.TimesPaid (KeywordDesignator.Printed (Just KeywordFamily.Kicker))) Comparison.AtLeast (Quantity.Literal 1))
        other = SlotName.MkSlotName (Text.pack "other")
        jilt = spell [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Hand)], (clause [damage [(other, 2)]]) {Clause.condition = Just kicked}] [(target, TargetSlot.required Pool.Creatures Nothing), (other, TargetSlot.required Pool.Creatures (Just (Filter.Not (Filter.IsBound target))))]
    Spec.assertEq s (Just (Text.pack "Return target creature to its owner's hand. If this spell was kicked, it deals 2 damage to another target creature.")) (Oracle.render jilt)
    let prowled = Condition.Compares (Compares.MkCompares (Quantity.CastUsing (KeywordDesignator.OfFamily KeywordFamily.Prowl)) Comparison.AtLeast (Quantity.Literal 1))
    Spec.assertEq s (Just (Text.pack "You gain 3 life. If this spell's prowl cost was paid, draw a card.")) (Oracle.render (spell [clause [gainLife 3], (clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.condition = Just prowled}] []))
    let wasToken = Condition.Compares (Compares.MkCompares (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot target Quantity.WasToken)) Comparison.AtLeast (Quantity.Literal 1))
        kirin = triggered (TriggerCondition.Enters EntersTrigger.defaultValue) [clause [Effect.MoveToZone (move (ObjectRef.InSlot target) Zone.Hand)], (clause [draw (PlayerRef.Relative PlayerRelation.You) 1]) {Clause.condition = Just wasToken}] [(target, upTo 1 (Just (Filter.Not Filter.IsSource)))]
    Spec.assertEq s (Just (Text.pack "When Spark enters, return up to one other target creature to its owner's hand. If it was a token, draw a card.")) (Oracle.render (withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [kirin]})))

  -- CR 614.1d: a static ability's replacement effect on the source's
  -- entering; one functioning only under a condition is not spelled out.
  Spec.it s "render prints a permanent entering tapped" $ do
    let tapped = PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.EntersTapState TapState.Tapped))) Set.empty Nothing
    Spec.assertEq s (Just (Text.pack "Spark enters tapped.")) (Oracle.render (withFace (\f -> f {Face.replacementEffects = [tapped]})))
    Spec.assertEq s Nothing (Oracle.render (withFace (\f -> f {Face.replacementEffects = [tapped {PrintedReplacement.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 1) Comparison.AtLeast (Quantity.Literal 1)))}]})))

  -- CR 614.1a / 700.4: a creature's dying replaced by its return to hand
  -- (Necromancer's Magemark). Only a permanent is a creature you control (CR
  -- 108.4), whether or not the data says where it is.
  Spec.it s "render prints a creature returned to hand instead of dying" $ do
    let mine = [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You), Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura))]
        returning f = withFace (\g -> g {Face.replacementEffects = [PrintedReplacement.MkPrintedReplacement Nothing (ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR (ZoneChangePattern.MkZoneChangePattern (Just Zone.Graveyard) (ControllerRelation.Related PlayerRelation.AnyPlayer) f Nothing Nothing False) Zone.Hand False False LibraryPosition.defaultValue False Nothing Seq.empty)) Set.empty Nothing]})
    Spec.assertBool s (Oracle.says (returning (Filter.And (Filter.IsInZone Zone.Battlefield : mine))) spark (Text.pack "If a creature you control that's enchanted would die, return it to its owner's hand instead.")) "would die"
    Spec.assertEq s (Just (Text.pack "If an enchanted creature you control would die, return it to its owner's hand instead.")) (Oracle.render (returning (Filter.And mine)))

  -- CR 509.1g: a pump for each creature blocking the source (Gang of Elk) or
  -- the creature an event names (Beastmaster's Magemark).
  Spec.it s "render counts the creatures blocking an attacker" $ do
    let blocked who = TriggerCondition.Blocks (BlockTrigger.MkBlockTrigger BlockRole.Attacker who BlockCount.Once PairwiseFrame.Source Batching.EachOccurrence Nothing)
        blockers f = Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes (Quantity.Literal f) (Quantity.BlockersBeyond 0)))
        pumped ref q = modify ref Duration.UntilEndOfTurn (Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness q q))
        creature' event effect = withFace (\f -> (typed [CardType.Creature] [] f) {Face.triggeredAbilities = [triggered event [clause [effect]] []]})
        attacker = SlotName.MkSlotName (Text.pack "thatAttackingCreature")
        mine = Filter.And [Filter.HasCardType CardType.Creature, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]
    Spec.assertBool s (Oracle.says (creature' (blocked Filter.IsSource) (pumped (ObjectRef.InSlot self) (blockers 2))) spark (Text.pack "Whenever Spark becomes blocked, it gets +2/+2 until end of turn for each creature blocking it.")) "own blockers"
    Spec.assertBool s (Oracle.says (creature' (blocked mine) (pumped (ObjectRef.InSlot attacker) (Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot attacker (Quantity.BlockersBeyond 0))))) spark (Text.pack "Whenever a creature you control becomes blocked, it gets +1/+1 until end of turn for each creature blocking it.")) "its blockers"
    Spec.assertEq s (Just (Text.pack "Whenever Spark becomes blocked, it gets +1/+1 until end of turn for each creature blocking Spark beyond the first.")) (Oracle.render (creature' (blocked Filter.IsSource) (pumped (ObjectRef.InSlot self) (Quantity.BlockersBeyond 1))))

  -- CR 614.10: a player's next step, phase or turn skipped; two of them are
  -- not spelled out.
  Spec.it s "render prints a skipped step, phase or turn" $ do
    let skipping who window n = Effect.SkipPhase SkipPhase.MkSkipPhase {SkipPhase.player = who, SkipPhase.selector = window, SkipPhase.uses = Uses.Once, SkipPhase.duration = Duration.Indefinite, SkipPhase.count = Quantity.Literal n}
        players = [(target, TargetSlot.required Pool.Players Nothing)]
    Spec.assertEq s (Just (Text.pack "Target player skips their next combat phase.")) (Oracle.render (spell [clause [skipping (PlayerRef.InSlot target) (SkipWindow.PartOfTurn PhaseSelector.CombatPhase) 1]] players))
    Spec.assertBool s (Oracle.says (spell [clause [skipping (PlayerRef.Relative PlayerRelation.You) (SkipWindow.WholeTurn TurnKind.AnyTurn) 1]] []) spark (Text.pack "You skip your next turn.")) "you skip"
    Spec.assertEq s Nothing (Oracle.render (spell [clause [skipping (PlayerRef.InSlot target) (SkipWindow.PartOfTurn PhaseSelector.CombatPhase) 2]] players))

  -- CR 601.2i: a cast trigger names the caster as the controller the spell's
  -- filter gives it (CR 112.2), and no controller as "a player".
  Spec.it s "render prints a trigger on casting a spell" $ do
    let cast f = withFace (\g -> g {Face.triggeredAbilities = [triggered (TriggerCondition.SpellCast (SpellCast.matching f)) [clause [gainLife 1]] []]})
    Spec.assertEq s (Just (Text.pack "Whenever a player casts a blue spell, you gain 1 life.")) (Oracle.render (cast (Filter.HasColor Color.Blue)))
    Spec.assertEq s (Just (Text.pack "Whenever you cast an enchantment spell, you gain 1 life.")) (Oracle.render (cast (Filter.And [Filter.HasCardType CardType.Enchantment, Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))
    Spec.assertEq s (Just (Text.pack "Whenever an opponent casts a spell, you gain 1 life.")) (Oracle.render (cast (Filter.And [Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent)])))
    Spec.assertEq s (Just (Text.pack "Whenever you cast an instant or sorcery spell, you gain 1 life.")) (Oracle.render (cast (Filter.And [Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery], Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))
    Spec.assertEq s (Just (Text.pack "Whenever you cast a Zombie spell or creature spell with flying, you gain 1 life.")) (Oracle.render (cast (Filter.And [Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Zombie), Filter.And [Filter.HasCardType CardType.Creature, Filter.HasKeyword Keyword.Flying]], Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)])))

  -- CR 701.19a: regeneration of the source, or of a target.
  Spec.it s "render prints regeneration" $ do
    let shield matching = Effect.Replace (Replace.MkReplace Duration.UntilEndOfTurn Uses.Once ReplacementOrigin.Other Nothing (ReplacementEffect.DestructionR (DestructionR.MkDestructionR matching (DestructionRewrite.Regenerate Seq.Empty))))
        regenerate matching slots = withFace (\f -> f {Face.activatedAbilities = [(activated (mana [green]) (shield matching)) {ActivatedAbility.modal = payload [clause [shield matching]] slots}]})
    Spec.assertEq s (Just (Text.pack "{G}: Regenerate Spark.")) (Oracle.render (regenerate Nothing []))
    Spec.assertEq s (Just (Text.pack "{G}: Regenerate target creature.")) (Oracle.render (regenerate (Just (Filter.IsBound target)) [(target, TargetSlot.required Pool.Creatures Nothing)]))

  -- CR 106.1 / 605.1a: a choice of mana followed by what every choice does
  -- reads as the choice and then the rest (Adarkar Wastes).
  Spec.it s "render prints a choice of mana followed by the same instructions" $ do
    let added colour = Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored colour)) (Quantity.Literal 1) ManaRetention.Ordinary Nothing Nothing Nothing False)
        mode' colour = Mode.MkMode (Seq.singleton (clause [added colour, damage [(you, 1)]])) Map.empty
        pain = (activated (Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.TapThis]) (addMana 1)) {ActivatedAbility.modal = Modal.MkModal (Seq.fromList [mode' Color.White, mode' Color.Blue]) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty}
    Spec.assertEq s [[Text.pack "{T}: Add {W} or {U}. Spark deals 1 damage to you.", Text.pack "{T}: Add {W} or {U}. Then Spark deals 1 damage to you.", Text.pack "{T}: Add {W} or {U}. It deals 1 damage to you.", Text.pack "{T}: Add {W} or {U}. Then it deals 1 damage to you.", Text.pack "{T}: Add {W} or {U} and Spark deals 1 damage to you.", Text.pack "{T}: Add {W} or {U} and it deals 1 damage to you.", Text.pack "{T}: Add {W} or {U}, then Spark deals 1 damage to you.", Text.pack "{T}: Add {W} or {U}, then it deals 1 damage to you."]] (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [pain]})))
    let uneven = pain {ActivatedAbility.modal = Modal.MkModal (Seq.fromList [mode' Color.White, Mode.MkMode (Seq.singleton (clause [added Color.Blue, damage [(you, 2)]])) Map.empty]) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty}
    Spec.assertEq s False (Foldable.any (Foldable.any (Text.isInfixOf (Text.pack "{W} or {U}"))) (Oracle.abilities (withFace (\f -> f {Face.activatedAbilities = [uneven]}))))

  -- CR 602.5: the clauses restricting an activation, joined by "and only".
  Spec.it s "render prints the restrictions on activating an ability" $ do
    let restricted rs = withFace (\f -> f {Face.activatedAbilities = [(activated (mana [green]) (gainLife 1)) {ActivatedAbility.restrictions = rs}]})
        upkeep = ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Beginning BeginningStep.Upkeep)) (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate only once each turn.")) (Oracle.render (restricted [ActivationRestriction.TimesEachTurn 1]))
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate only as a sorcery.")) (Oracle.render (restricted [ActivationRestriction.SorcerySpeed]))
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate only during your turn.")) (Oracle.render (restricted [ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You))]))
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate only during your upkeep and only once each turn.")) (Oracle.render (restricted [upkeep, ActivationRestriction.TimesEachTurn 1]))
    Spec.assertEq s Nothing (Oracle.render (restricted [ActivationRestriction.DuringThrow]))
    -- CR 602.5b counted past once is a sentence of its own (Vampire Bats).
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate no more than twice each turn.")) (Oracle.render (restricted [ActivationRestriction.TimesEachTurn 2]))
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate no more than three times each turn.")) (Oracle.render (restricted [ActivationRestriction.TimesEachTurn 3]))
    Spec.assertEq s Nothing (Oracle.render (restricted [upkeep, ActivationRestriction.TimesEachTurn 2]))

  -- CR 508.1c / 509.1b: rules permanents follow, its own or a description's;
  -- "can't attack" and "can't block" of one permanent are one ability.
  Spec.it s "render prints restrictions on attacking and blocking" $ do
    let unless' a = AffectedUnless.MkAffectedUnless a Nothing Nothing Nothing
        itself = Affected.Matching Filter.IsSource
        combat rs = withFace (\f -> f {Face.combatRestrictions = rs})
    Spec.assertEq s (Just (Text.pack "Spark can't block.")) (Oracle.render (combat [CombatRestriction.CantBlock (unless' itself)]))
    Spec.assertEq s (Just (Text.pack "Spark can't attack or block.")) (Oracle.render (combat [CombatRestriction.CantAttack (unless' itself), CombatRestriction.CantBlock (unless' itself)]))
    Spec.assertEq s (Just (Text.pack "Creatures can't block.")) (Oracle.render (combat [CombatRestriction.CantBlock (unless' (Affected.Matching (Filter.HasCardType CardType.Creature)))]))

  -- CR 701.23a: a search of your library for one card, and where it goes.
  Spec.it s "render prints a search of your library" $ do
    let search f destination = Effect.Search (Search.MkSearch (PlayerRef.Relative PlayerRelation.You) (PlayerRef.Relative PlayerRelation.You) (Set.singleton Zone.Library) False (Just (Quantity.Literal 1)) f Seq.empty False destination Map.empty Nothing Nothing Nothing Nothing Nothing Set.empty False False Nothing CardSelection.ByChoice Nothing Nothing)
        searching f destination = Oracle.abilities (spell [clause [search f destination]] [])
    Spec.assertEq s [[Text.pack "Search your library for a card, put that card into your hand, then shuffle.", Text.pack "Search your library for a card, put it into your hand, then shuffle.", Text.pack "Search your library for a card, put it into your hand, then shuffle your library.", Text.pack "Search your library for a card, put that card into your hand, then shuffle your library.", Text.pack "Search your library for a card, put the card into your hand, then shuffle.", Text.pack "Search your library for a card, put the card into your hand, then shuffle your library.", Text.pack "Search your library for a card and put it into your hand. Then shuffle.", Text.pack "Search your library for a card and put it into your hand.\nThen shuffle.", Text.pack "Search your library for a card and put that card into your hand. Then shuffle.", Text.pack "Search your library for a card and put that card into your hand.\nThen shuffle.", Text.pack "Search your library for a card and put the card into your hand. Then shuffle.", Text.pack "Search your library for a card and put the card into your hand.\nThen shuffle.", Text.pack "You search your library for a card, put it into your hand, then shuffle.", Text.pack "You search your library for a card, put it into your hand, then shuffle your library.", Text.pack "You search your library for a card, put that card into your hand, then shuffle.", Text.pack "You search your library for a card, put that card into your hand, then shuffle your library.", Text.pack "You search your library for a card, put the card into your hand, then shuffle.", Text.pack "You search your library for a card, put the card into your hand, then shuffle your library.", Text.pack "You search your library for a card and put it into your hand. Then shuffle.", Text.pack "You search your library for a card and put it into your hand.\nThen shuffle.", Text.pack "You search your library for a card and put that card into your hand. Then shuffle.", Text.pack "You search your library for a card and put that card into your hand.\nThen shuffle.", Text.pack "You search your library for a card and put the card into your hand. Then shuffle.", Text.pack "You search your library for a card and put the card into your hand.\nThen shuffle."]] (searching (Filter.And []) SearchDestination.Hand)
    Spec.assertEq s [[Text.pack "Search your library for an artifact or enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "Search your library for an artifact or enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "Search your library for an artifact or enchantment card, reveal it, then shuffle and put it on top.", Text.pack "Search your library for an artifact card or enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "Search your library for an artifact card or enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "Search your library for an artifact card or enchantment card, reveal it, then shuffle and put it on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal it, then shuffle and put it on top.", Text.pack "Search your library for an artifact or enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "Search your library for an artifact or enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact or enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "Search your library for an artifact or enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "Search your library for an artifact or enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact or enchantment card, reveal the card, then shuffle and put the card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal it, then shuffle and put it on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put the card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put it on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put that card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put the card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put it on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put that card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put the card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put it on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put that card on top.", Text.pack "Search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put the card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "Search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal it, then shuffle and put it on top.", Text.pack "You search your library for an artifact or enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "You search your library for an artifact or enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "You search your library for an artifact or enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact or enchantment card, reveal the card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal it, then shuffle and put it on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact and/or enchantment card, reveal the card, then shuffle and put the card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put it on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put that card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal it, then shuffle and put the card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put it on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put that card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal that card, then shuffle and put the card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put it on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put that card on top.", Text.pack "You search your library for a card that's an artifact or an enchantment, reveal the card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal it, then shuffle and put it on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal it, then shuffle and put that card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal it, then shuffle and put the card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put it on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal that card, then shuffle and put the card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put it on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put that card on top.", Text.pack "You search your library for an artifact card or an enchantment card, reveal the card, then shuffle and put the card on top."]] (searching (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Enchantment]) SearchDestination.RevealThenTop)
    Spec.assertEq s [[Text.pack "Search your library for a planeswalker card, put that card onto the battlefield, then shuffle.", Text.pack "Search your library for a planeswalker card, put it onto the battlefield, then shuffle.", Text.pack "Search your library for a planeswalker card and put that card onto the battlefield. Then shuffle.", Text.pack "Search your library for a planeswalker card, put it onto the battlefield, then shuffle your library.", Text.pack "Search your library for a planeswalker card, put that card onto the battlefield, then shuffle your library.", Text.pack "Search your library for a planeswalker card, put the card onto the battlefield, then shuffle.", Text.pack "Search your library for a planeswalker card, put the card onto the battlefield, then shuffle your library.", Text.pack "Search your library for a planeswalker card and put it onto the battlefield. Then shuffle.", Text.pack "Search your library for a planeswalker card and put it onto the battlefield.\nThen shuffle.", Text.pack "Search your library for a planeswalker card and put that card onto the battlefield.\nThen shuffle.", Text.pack "Search your library for a planeswalker card and put the card onto the battlefield. Then shuffle.", Text.pack "Search your library for a planeswalker card and put the card onto the battlefield.\nThen shuffle.", Text.pack "You search your library for a planeswalker card, put it onto the battlefield, then shuffle.", Text.pack "You search your library for a planeswalker card, put it onto the battlefield, then shuffle your library.", Text.pack "You search your library for a planeswalker card, put that card onto the battlefield, then shuffle.", Text.pack "You search your library for a planeswalker card, put that card onto the battlefield, then shuffle your library.", Text.pack "You search your library for a planeswalker card, put the card onto the battlefield, then shuffle.", Text.pack "You search your library for a planeswalker card, put the card onto the battlefield, then shuffle your library.", Text.pack "You search your library for a planeswalker card and put it onto the battlefield. Then shuffle.", Text.pack "You search your library for a planeswalker card and put it onto the battlefield.\nThen shuffle.", Text.pack "You search your library for a planeswalker card and put that card onto the battlefield. Then shuffle.", Text.pack "You search your library for a planeswalker card and put that card onto the battlefield.\nThen shuffle.", Text.pack "You search your library for a planeswalker card and put the card onto the battlefield. Then shuffle.", Text.pack "You search your library for a planeswalker card and put the card onto the battlefield.\nThen shuffle."]] (searching (Filter.HasCardType CardType.Planeswalker) SearchDestination.Battlefield)
    Spec.assertEq s [[Text.pack "Search your library for a basic land card, put that card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card, put it onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card, put the card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card and put it onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card and put the card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card, put it onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card, put that card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card, put the card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card and put it onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card and put the card onto the battlefield tapped.\nThen shuffle."]] (searching (Filter.And [Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic), Filter.HasCardType CardType.Land]) SearchDestination.BattlefieldTapped)
    Spec.assertEq s [[Text.pack "Search your library for a blue instant card, reveal it, put it into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal that card, put it into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal it, put it into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal it, put that card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal it, put that card into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal it, put the card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal it, put the card into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal that card, put it into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal that card, put that card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal that card, put that card into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal that card, put the card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal that card, put the card into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal the card, put it into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal the card, put it into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal the card, put that card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal the card, put that card into your hand, then shuffle your library.", Text.pack "Search your library for a blue instant card, reveal the card, put the card into your hand, then shuffle.", Text.pack "Search your library for a blue instant card, reveal the card, put the card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal it, put it into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal it, put it into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal it, put that card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal it, put that card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal it, put the card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal it, put the card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal that card, put it into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal that card, put it into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal that card, put that card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal that card, put that card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal that card, put the card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal that card, put the card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal the card, put it into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal the card, put it into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal the card, put that card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal the card, put that card into your hand, then shuffle your library.", Text.pack "You search your library for a blue instant card, reveal the card, put the card into your hand, then shuffle.", Text.pack "You search your library for a blue instant card, reveal the card, put the card into your hand, then shuffle your library."]] (searching (Filter.And [Filter.HasColor Color.Blue, Filter.HasCardType CardType.Instant]) SearchDestination.RevealThenHand)
    Spec.assertEq s [[Text.pack "Search your library for a basic land or Planet card, put that card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land or Planet card, put it onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or Planet card, put that card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or Planet card, put it onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or a Planet card, put that card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or a Planet card, put it onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or Planet card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or Planet card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or Planet card, put the card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or Planet card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or Planet card and put it onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or Planet card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card or Planet card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or Planet card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card or Planet card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or Planet card and put the card onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card or a Planet card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or a Planet card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or a Planet card, put the card onto the battlefield tapped, then shuffle.", Text.pack "Search your library for a basic land card or a Planet card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "Search your library for a basic land card or a Planet card and put it onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or a Planet card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card or a Planet card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or a Planet card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "Search your library for a basic land card or a Planet card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "Search your library for a basic land card or a Planet card and put the card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or Planet card, put it onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or Planet card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or Planet card, put that card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or Planet card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or Planet card, put the card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or Planet card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or Planet card and put it onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or Planet card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or Planet card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or Planet card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or Planet card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or Planet card and put the card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or a Planet card, put it onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or a Planet card, put it onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or a Planet card, put that card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or a Planet card, put that card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or a Planet card, put the card onto the battlefield tapped, then shuffle.", Text.pack "You search your library for a basic land card or a Planet card, put the card onto the battlefield tapped, then shuffle your library.", Text.pack "You search your library for a basic land card or a Planet card and put it onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or a Planet card and put it onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or a Planet card and put that card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or a Planet card and put that card onto the battlefield tapped.\nThen shuffle.", Text.pack "You search your library for a basic land card or a Planet card and put the card onto the battlefield tapped. Then shuffle.", Text.pack "You search your library for a basic land card or a Planet card and put the card onto the battlefield tapped.\nThen shuffle."]] (searching (Filter.Or [Filter.And [Filter.HasCardType CardType.Land, Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)], Filter.HasSubtype (Subtype.Listed ListedSubtype.Planet)]) SearchDestination.BattlefieldTapped)
    Spec.assertEq s [[]] (searching (Filter.And []) SearchDestination.Stay)
    Spec.assertEq s [[Text.pack "Search your library for a card, then shuffle and put that card third from the top.", Text.pack "Search your library for a card, then shuffle and put the card third from the top.", Text.pack "Search your library for a card, then shuffle and put it third from the top.", Text.pack "You search your library for a card, then shuffle and put it third from the top.", Text.pack "You search your library for a card, then shuffle and put that card third from the top.", Text.pack "You search your library for a card, then shuffle and put the card third from the top."]] (searching (Filter.And []) (SearchDestination.Top 2))

  -- CR 701.17a: "Target player mills two cards."
  Spec.it s "render prints milling" $ do
    let mill = Effect.Mill (Mill.MkMill (PlayerRef.InSlot target) (Quantity.Literal 2) Nothing Nothing)
    Spec.assertEq s (Just (Text.pack "Target player mills two cards.")) (Oracle.render (spell [clause [mill]] [(target, TargetSlot.required Pool.Players Nothing)]))

  -- CR 303.4b / 301.5a: an Aura's or an Equipment's instructions name what
  -- it is attached to.
  Spec.it s "render names the host of an Aura or an Equipment" $ do
    let firebreathing subtype enchants = withFace (\f -> (typed [CardType.Enchantment] [subtype] f) {Face.enchant = enchants, Face.activatedAbilities = [activated (mana [green]) (modify (ObjectRef.EachMatching Filter.IsHostOfSource) Duration.UntilEndOfTurn (pt 1 0))]})
    Spec.assertEq s (Just (Text.pack "Enchant creature\n{G}: Enchanted creature gets +1/+0 until end of turn.")) (Oracle.render (firebreathing (Subtype.Listed ListedSubtype.Aura) [TargetSlot.required Pool.Creatures Nothing]))
    Spec.assertEq s (Just (Text.pack "{G}: Equipped creature gets +1/+0 until end of turn.")) (Oracle.render (firebreathing (Subtype.Listed ListedSubtype.Equipment) []))
    Spec.assertEq s Nothing (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [activated (mana [green]) (modify (ObjectRef.EachMatching Filter.IsHostOfSource) Duration.UntilEndOfTurn (pt 1 0))]})))

  -- CR 601.2f: spells of a description cost more to cast.
  Spec.it s "render prints a rule making spells cost more to cast" $ do
    let tax relation f = withFace (\g -> g {Face.playerAbilities = [PlayerStaticAbility.MkPlayerStaticAbility (PlayerScope.Related relation) Nothing Set.empty Nothing (PlayerEffect.ModifyCost (CostModifier.MkCostModifier CostSubject.Spells f Nothing 1 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 2]))))]})
    Spec.assertEq s (Just (Text.pack "Red spells cost {2} more to cast.")) (Oracle.render (tax PlayerRelation.AnyPlayer (Filter.HasColor Color.Red)))
    Spec.assertEq s (Just (Text.pack "Noncreature spells your opponents cast cost {2} more to cast.")) (Oracle.render (tax PlayerRelation.Opponent (Filter.Not (Filter.HasCardType CardType.Creature))))
    Spec.assertEq s (Just (Text.pack "Artifact and enchantment spells cost {2} more to cast.")) (Oracle.render (tax PlayerRelation.AnyPlayer (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Enchantment])))

  -- CR 601.2f: a spell's own cost change for each target beyond the first
  -- (strive), and the effects of the Journey into Nyx strive cards.
  Spec.it s "render prints a strive cost and the effects a strive card names" $ do
    let beyond = CostReduction.MkCostReduction (ManaCost.MkManaCost [ManaSymbol.Generic 2, green]) [] (Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus (Quantity.BoundCount target) (Quantity.Literal (-1))))) Nothing Nothing False
        anyNumber = (TargetSlot.required Pool.Creatures Nothing) {TargetSlot.count = SlotCount.Printed (TargetCount.MkTargetCount 0 Nothing)}
        flare = spell [clause [Effect.Prohibit (Prohibit.MkProhibit Prohibition.Block Duration.UntilEndOfTurn (RestrictedCreatures.Named (ObjectRef.InSlot target)))]] [(target, anyNumber)]
        harness = spell [clause [Effect.GainControl (GainControl.MkGainControl Duration.UntilEndOfTurn (ObjectRef.InSlot target) Nothing (PlayerRef.Relative PlayerRelation.You)), Effect.Untap (Untap.plain (ObjectRef.InSlot target))]] [(target, anyNumber)]
    Spec.assertEq s [[Text.pack "Any number of target creatures can't block this turn."]] (Oracle.abilities flare)
    Spec.assertEq s (Just (Text.pack "Gain control of any number of target creatures until end of turn and untap those creatures.")) (Oracle.render harness)
    Spec.assertEq s [[Text.pack "This spell costs {2}{G} more to cast for each target beyond the first."]] (Oracle.abilities (withFace (\f -> f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.costReductions = [beyond CostDirection.More]}})))
    Spec.assertEq s [[Text.pack "This spell costs {2}{G} less to cast for each target beyond the first."]] (Oracle.abilities (withFace (\f -> f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.costReductions = [beyond CostDirection.Less]}})))
    Spec.assertEq s [[]] (Oracle.abilities (withFace (\f -> f {Face.castingCosts = (Face.castingCosts f) {CastingCosts.costReductions = [(beyond CostDirection.More) {CostReduction.condition = Just (Condition.Compares (Compares.MkCompares (Quantity.Literal 1) Comparison.AtLeast (Quantity.Literal 1)))}]}})))

  -- CR 611.3a: a static ability that applies while a condition holds, the
  -- condition before or after it (then free to say "also"), and a condition
  -- on the source's own status naming it first.
  Spec.it s "render prints a static ability that applies as long as a condition holds" $ do
    let gated c changes = withFace (\f -> (typed [CardType.Creature] [] f) {Face.staticAbilities = [(static (Affected.Matching Filter.IsSource) changes) {StaticAbility.condition = Just c}]})
        atLeast q k = Condition.Compares (Compares.MkCompares q Comparison.AtLeast (Quantity.Literal k))
        forest = atLeast (countOf (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Forest), Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) 1
        attacking = atLeast (countOf (Filter.And [Filter.IsSource, Filter.IsAttacking Nothing]) (onBattlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) 1
        threshold = atLeast (countOf (Filter.And []) (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) 7
        permanentCard = Filter.Or (fmap Filter.HasCardType [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker])
        descend = atLeast (countOf permanentCard (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) 4
        turn = Condition.Compares (Compares.MkCompares (Quantity.IsActivePlayer (PlayerRef.Relative PlayerRelation.You)) Comparison.Exactly (Quantity.Literal 1))
    Spec.assertEq s [[Text.pack "As long as you control a Forest, Spark gets +1/+2.", Text.pack "Spark gets +1/+2 as long as you control a Forest.", Text.pack "Spark also gets +1/+2 as long as you control a Forest.", Text.pack "Spark gets +1/+2 as long as you control a Forest", Text.pack "gets +1/+2 as long as you control a Forest", Text.pack "gets +1/+2 as long as you control a Forest.", Text.pack "and gets +1/+2 as long as you control a Forest", Text.pack "and gets +1/+2 as long as you control a Forest."]] (Oracle.abilities (gated forest [pt 1 2]))
    Spec.assertEq s [[Text.pack "As long as Spark is attacking, it has first strike.", Text.pack "Spark has first strike as long as it's attacking.", Text.pack "Spark also has first strike as long as it's attacking.", Text.pack "Spark has first strike as long as it's attacking", Text.pack "has first strike as long as it's attacking", Text.pack "has first strike as long as it's attacking.", Text.pack "and has first strike as long as it's attacking", Text.pack "and has first strike as long as it's attacking."]] (Oracle.abilities (gated attacking [Modification.GainKeyword Keyword.FirstStrike]))
    Spec.assertEq s [[Text.pack "As long as there are seven or more cards in your graveyard, Spark gets +1/+1.", Text.pack "Spark gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "Spark also gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "Spark gets +1/+1 as long as there are seven or more cards in your graveyard", Text.pack "gets +1/+1 as long as there are seven or more cards in your graveyard", Text.pack "gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "and gets +1/+1 as long as there are seven or more cards in your graveyard", Text.pack "and gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "Threshold \8212 As long as there are seven or more cards in your graveyard, Spark gets +1/+1.", Text.pack "Threshold \8212 Spark gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "Threshold \8212 Spark also gets +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "Threshold \8212 Spark gets an additional +1/+1 as long as there are seven or more cards in your graveyard.", Text.pack "As long as you have seven or more cards in your graveyard, Spark gets +1/+1.", Text.pack "Spark gets +1/+1 as long as you have seven or more cards in your graveyard.", Text.pack "Spark also gets +1/+1 as long as you have seven or more cards in your graveyard.", Text.pack "Spark gets +1/+1 as long as you have seven or more cards in your graveyard", Text.pack "gets +1/+1 as long as you have seven or more cards in your graveyard", Text.pack "gets +1/+1 as long as you have seven or more cards in your graveyard.", Text.pack "and gets +1/+1 as long as you have seven or more cards in your graveyard", Text.pack "and gets +1/+1 as long as you have seven or more cards in your graveyard."]] (Oracle.abilities (gated threshold [pt 1 1]))
    Spec.assertEq s [[Text.pack "As long as there are four or more permanent cards in your graveyard, Spark gets +3/+0.", Text.pack "Spark gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "Spark also gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "Spark gets +3/+0 as long as there are four or more permanent cards in your graveyard", Text.pack "gets +3/+0 as long as there are four or more permanent cards in your graveyard", Text.pack "gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "and gets +3/+0 as long as there are four or more permanent cards in your graveyard", Text.pack "and gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "Descend 4 \8212 As long as there are four or more permanent cards in your graveyard, Spark gets +3/+0.", Text.pack "Descend 4 \8212 Spark gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "Descend 4 \8212 Spark also gets +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "Descend 4 \8212 Spark gets an additional +3/+0 as long as there are four or more permanent cards in your graveyard.", Text.pack "As long as you have four or more permanent cards in your graveyard, Spark gets +3/+0.", Text.pack "Spark gets +3/+0 as long as you have four or more permanent cards in your graveyard.", Text.pack "Spark also gets +3/+0 as long as you have four or more permanent cards in your graveyard.", Text.pack "Spark gets +3/+0 as long as you have four or more permanent cards in your graveyard", Text.pack "gets +3/+0 as long as you have four or more permanent cards in your graveyard", Text.pack "gets +3/+0 as long as you have four or more permanent cards in your graveyard.", Text.pack "and gets +3/+0 as long as you have four or more permanent cards in your graveyard", Text.pack "and gets +3/+0 as long as you have four or more permanent cards in your graveyard."]] (Oracle.abilities (gated descend [pt 3 0]))
    Spec.assertEq s [[Text.pack "As long as it's your turn, Spark has first strike.", Text.pack "During your turn, Spark has first strike.", Text.pack "Spark has first strike as long as it's your turn.", Text.pack "Spark also has first strike as long as it's your turn.", Text.pack "Spark has first strike as long as it's your turn", Text.pack "has first strike as long as it's your turn", Text.pack "has first strike as long as it's your turn.", Text.pack "and has first strike as long as it's your turn", Text.pack "and has first strike as long as it's your turn."]] (Oracle.abilities (gated turn [Modification.GainKeyword Keyword.FirstStrike]))

  -- CR 701.22a: "Scry 2."
  Spec.it s "render prints scrying" $ do
    let scry = Effect.Scry (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal 2))
    Spec.assertEq s (Just (Text.pack "{G}: Scry 2.")) (Oracle.render (withFace (\f -> f {Face.activatedAbilities = [activated (mana [green]) scry]})))

  -- CR 509.1b: a creature that can't be blocked, by any creature, by
  -- creatures of a description, or except by them.
  Spec.it s "render prints a creature that can't be blocked" $ do
    let unblockable f = CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy (Affected.Matching Filter.IsSource) f PairwiseFrame.Counterpart Nothing Nothing Nothing)
        combat rs = withFace (\f -> f {Face.combatRestrictions = rs})
    Spec.assertEq s (Just (Text.pack "Spark can't be blocked.")) (Oracle.render (combat [unblockable (Filter.And [])]))
    Spec.assertEq s [[Text.pack "Spark can't be blocked by Walls."]] (Oracle.abilities (combat [unblockable (Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall))]))
    Spec.assertEq s (Just (Text.pack "Spark can't be blocked except by Walls.")) (Oracle.render (combat [unblockable (Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall)))]))
    Spec.assertEq s [[Text.pack "Spark can't be blocked by Knights or Walls."]] (Oracle.abilities (combat [unblockable (Filter.Or [Filter.HasSubtype (Subtype.Listed ListedSubtype.Knight), Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall)])]))
    Spec.assertEq s (Just (Text.pack "Spark can't block and can't be blocked.")) (Oracle.render (combat [CombatRestriction.CantBlock (AffectedUnless.MkAffectedUnless (Affected.Matching Filter.IsSource) Nothing Nothing Nothing), unblockable (Filter.And [])]))

  -- CR 509.1b: a static ability and a "can't be blocked" of the same
  -- objects are one sentence.
  Spec.it s "render reads a static ability and a can't be blocked of its objects as one" $ do
    let enchanted = Affected.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.HasAttached Filter.IsSource])
        aura changes = withFace (\f -> (typed [CardType.Enchantment] [Subtype.Listed ListedSubtype.Aura] f) {Face.enchant = [TargetSlot.required Pool.Creatures Nothing], Face.staticAbilities = [static enchanted changes], Face.combatRestrictions = [CombatRestriction.CantBeBlockedBy (CantBeBlockedBy.MkCantBeBlockedBy (Affected.Matching (Filter.HasAttached Filter.IsSource)) (Filter.Not (Filter.HasKeyword Keyword.Flying)) PairwiseFrame.Counterpart Nothing Nothing Nothing)]})
    Spec.assertEq s (Just (Text.pack "Enchant creature\nEnchanted creature gets +1/+1 and can't be blocked except by creatures with flying.")) (Oracle.render (aura [pt 1 1]))
    Spec.assertEq s [[Text.pack "Enchant creature"], [Text.pack "Enchanted creature can't be blocked except by creatures with flying and has shroud.", Text.pack "Enchanted creature has shroud and can't be blocked except by creatures with flying.", Text.pack "Enchanted creature can't be blocked by creatures without flying and has shroud.", Text.pack "Enchanted creature has shroud and can't be blocked by creatures without flying."]] (Oracle.abilities (aura [Modification.GainKeyword Keyword.Shroud]))

  -- CR 509.1b / 611.2a: a creature that can't be blocked for the rest of the
  -- turn, which Oracle text says "this turn".
  Spec.it s "render prints a creature that can't be blocked this turn" $ do
    let unblocked duration blockers = spell [clause [Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked duration (Filter.IsBound target) blockers 0)]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s (Just (Text.pack "Target creature can't be blocked this turn.")) (Oracle.render (unblocked Duration.UntilEndOfTurn (Filter.And [])))
    Spec.assertEq s (Just (Text.pack "Target creature can't be blocked this turn except by Walls.")) (Oracle.render (unblocked Duration.UntilEndOfTurn (Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Wall)))))
    Spec.assertEq s (Just (Text.pack "Target creature can't be blocked this combat.")) (Oracle.render (unblocked Duration.UntilEndOfCombat (Filter.And [])))
    -- A second instruction naming the first's target again drops the subject
    -- (Pym Particles).
    let vigilant = spell [clause [modify (ObjectRef.InSlot target) Duration.UntilEndOfTurn (Modification.GainKeyword Keyword.Vigilance), Effect.ForbidBeingBlocked (ForbidBeingBlocked.MkForbidBeingBlocked Duration.UntilEndOfTurn (Filter.IsBound target) (Filter.And []) 0)]] [(target, TargetSlot.required Pool.Creatures Nothing)]
    Spec.assertEq s (Just (Text.pack "Target creature gains vigilance until end of turn and can't be blocked this turn.")) (Oracle.render vigilant)

  -- CR 506.8a: a time before attackers are declared follows the turn it is
  -- in after a comma.
  Spec.it s "render prints an ability activated only before attackers are declared" $ do
    let restricted rs = withFace (\f -> f {Face.activatedAbilities = [(activated (mana [green]) (gainLife 1)) {ActivatedAbility.restrictions = rs}]})
    Spec.assertEq s (Just (Text.pack "{G}: You gain 1 life. Activate only during your turn, before attackers are declared.")) (Oracle.render (restricted [ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)), ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers)]))

-- A cost paid on resolution, offered to the payer, of which the instructions
-- are this branch.
gate :: PayBranch.PayBranch -> PlayerRef.PlayerRef -> Cost.Cost Keyword.Keyword -> PayGate.PayGate
gate branch payer cost = PayGate.MkPayGate payer PayerGrouping.Severally (CostChoice.MkCostChoice (NonEmpty.singleton cost)) Nothing branch PayObligation.Optional Nothing Nothing Nothing mempty

-- A cost of these mana symbols alone.
mana :: [ManaSymbol.ManaSymbol] -> Cost.Cost Keyword.Keyword
mana symbols = Cost.MkCost (Just (ManaCost.MkManaCost symbols)) []

-- A count of the members of a zone matching the filter.
countOf :: Filter.Filter Keyword.Keyword -> InZone.InZone -> Quantity.Quantity
countOf f zone = Quantity.Count (Count.MkCount (Scope.InZone zone) f Aggregation.Members)

-- The battlefield, as a count's zone.
onBattlefield :: PlayerRef.PlayerRef -> InZone.InZone
onBattlefield = InZone.MkInZone Zone.Battlefield

-- The power of the object a slot names.
powerOf :: SlotName.SlotName -> Quantity.Quantity
powerOf slot = Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Measure Measure.Power))

-- Damage of these amounts to these objects.
damageBy :: [(ObjectRef.ObjectRef, Quantity.Quantity)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
damageBy parts = Effect.DealDamage (DealDamage.MkDealDamage (Seq.fromList (fmap (uncurry DamagePart.MkDamagePart) parts)) Nothing Nothing Nothing Nothing Nothing Nothing False False)

-- You gain this much life.
gainLifeBy :: Quantity.Quantity -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
gainLifeBy = Effect.GainLife . PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You)

-- A change to power and toughness by these amounts.
ptBy :: Quantity.Quantity -> Quantity.Quantity -> Modification.Modification (GrantedAbility.GrantedAbility Card.Card)
ptBy p t = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness p t)

-- A move of these objects to this zone, with nothing else said.
move :: ObjectRef.ObjectRef -> Zone.Zone -> MoveToZone.MoveToZone (GrantedAbility.GrantedAbility Card.Card)
move ref zone = MoveToZone.MkMoveToZone ref zone EntryRiders.defaultValue Nothing Nothing LibraryPlacement.defaultValue Nothing Piling.Unpiled

-- A target slot of cards in your graveyard, or a player's, matching the filter.
graveyard :: PlayerRelation.PlayerRelation -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot.TargetSlot
graveyard whose = TargetSlot.required (Pool.CardsInGraveyard (ZoneScope.Scoped (PlayerScope.Related whose)))

-- A creature token of this name, colours, subtypes, size and keywords.
token :: String -> [Color.Color] -> [Subtype.Subtype] -> Integer -> [Keyword.Keyword] -> Card.Card
token name colours subtypes size keywords =
  let face = Oracle.Face.bare (CardName.MkCardName (Text.pack name)) Nothing Nothing (Set.fromList colours) (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) subtypes) (Just (Power.MkPower (Quantity.Literal size))) (Just (Toughness.MkToughness (Quantity.Literal size))) (Map.fromList (fmap (\k -> (k, 1)) keywords))
   in Card.MkCard Layout.Normal (NonEmpty.singleton face) False False Nothing

-- An instruction creating this many of the token.
create :: Integer -> Card.Card -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
create n t = Effect.Create (Create.MkCreate (Quantity.Literal n) t EntryRiders.defaultValue Nothing (PlayerRef.Relative PlayerRelation.You) False False Nothing Nothing False [] False False)

-- An instruction putting this many counters of the kind on these objects.
counters :: CounterKind.CounterKind Keyword.Keyword -> Integer -> ObjectRef.ObjectRef -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
counters kind n ref = countersAnd kind n ref []

-- `counters` with further placements in the same instruction.
countersAnd :: CounterKind.CounterKind Keyword.Keyword -> Integer -> ObjectRef.ObjectRef -> [PutCountersPart.PutCountersPart] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
countersAnd kind n ref also = Effect.PutCounters (PutCounters.MkPutCounters kind [] (Quantity.Literal n) ref Nothing Nothing Nothing also)

-- An instruction to the player to discard this many cards of their choice.
discard :: PlayerRef.PlayerRef -> Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
discard who n = Effect.Discard (Discard.Counted (CountedDiscard.MkCountedDiscard who (Quantity.Literal n) Nothing False))

-- A slot of up to this many creatures, matching the filter.
upTo :: Natural.Natural -> Maybe (Filter.Filter Keyword.Keyword) -> TargetSlot.TargetSlot
upTo n = TargetSlot.upTo n Pool.Creatures

-- The slot the engine binds the card a dying object became to.
became :: SlotName.SlotName
became = SlotName.MkSlotName (Text.pack "became")

-- The slots the engine binds a trigger event's player, the creature its
-- source blocks, the creature blocking it, and the source itself to.
thatPlayer :: SlotName.SlotName
thatPlayer = SlotName.MkSlotName (Text.pack "thatPlayer")

thatAttacker :: SlotName.SlotName
thatAttacker = SlotName.MkSlotName (Text.pack "thatAttacker")

thatBlocker :: SlotName.SlotName
thatBlocker = SlotName.MkSlotName (Text.pack "thatBlocker")

self :: SlotName.SlotName
self = SlotName.MkSlotName (Text.pack "self")

-- The name the trigger cases' card has.
spark :: CardName.CardName
spark = CardName.MkCardName (Text.pack "Spark")

-- The instruction to sacrifice the source.
sacrifice :: Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
sacrifice = Effect.Sacrifice (SacrificeEffect.MkSacrificeEffect (ObjectRef.InSlot self) Sacrificer.EffectController Nothing Nothing)

-- The name the normalisation cases give their card.
x :: CardName.CardName
x = CardName.MkCardName (Text.pack "X")

-- The slot most cases target through, and the one the engine binds "you" to.
target :: SlotName.SlotName
target = SlotName.MkSlotName (Text.pack "target")

you :: SlotName.SlotName
you = SlotName.MkSlotName (Text.pack "you")

green :: ManaSymbol.ManaSymbol
green = ManaSymbol.OfType (ManaType.Colored Color.Green)

-- Instructions, as the cards above print them.
addMana :: Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
addMana n = Effect.AddMana (ManaAddition.MkManaAddition (PlayerRef.Relative PlayerRelation.You) (ManaProduction.OfType (ManaType.Colored Color.Green)) (Quantity.Literal n) ManaRetention.Ordinary Nothing Nothing Nothing False)

damage :: [(SlotName.SlotName, Integer)] -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
damage parts = Effect.DealDamage (DealDamage.MkDealDamage (Seq.fromList (fmap (\(slot, n) -> DamagePart.MkDamagePart (ObjectRef.InSlot slot) (Quantity.Literal n)) parts)) Nothing Nothing Nothing Nothing Nothing Nothing False False)

destroy :: ObjectRef.ObjectRef -> Regenerability.Regenerability -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
destroy ref regenerability = Effect.Destroy (Destroy.MkDestroy ref regenerability Nothing Nothing Nothing)

draw :: PlayerRef.PlayerRef -> Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
draw who n = Effect.Draw (Draw.MkDraw who (Quantity.Literal n) Nothing Nothing Nothing Nothing False)

loseLife :: PlayerRef.PlayerRef -> Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
loseLife who n = Effect.LoseLife (LifeLoss.MkLifeLoss who (Quantity.Literal n) LifeLossCause.ByEffect Nothing)

gainLife :: Integer -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
gainLife n = Effect.GainLife (PlayerQuantity.MkPlayerQuantity (PlayerRef.Relative PlayerRelation.You) (Quantity.Literal n))

-- A change to an object for a while.
modify :: ObjectRef.ObjectRef -> Duration.Duration -> Modification.Modification (GrantedAbility.GrantedAbility Card.Card) -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)
modify ref duration change = Effect.ModifyTarget (ModifyTarget.MkModifyTarget duration change ref Nothing)

-- A change to power and toughness.
pt :: Integer -> Integer -> Modification.Modification (GrantedAbility.GrantedAbility Card.Card)
pt p t = Modification.ModifyPowerToughness (ModifyPowerToughness.MkModifyPowerToughness (Quantity.Literal p) (Quantity.Literal t))

-- A static ability that always applies these changes to these objects.
static :: (Stack.HasCallStack) => Affected.Affected -> [Modification.Modification (GrantedAbility.GrantedAbility Card.Card)] -> StaticAbility.StaticAbility (GrantedAbility.GrantedAbility Card.Card)
static objects changes = StaticAbility.MkStaticAbility {StaticAbility.affected = objects, StaticAbility.condition = Nothing, StaticAbility.functionsFrom = Set.empty, StaticAbility.lingers = Nothing, StaticAbility.name = Nothing, StaticAbility.characteristicDefining = False, StaticAbility.modifications = NonEmpty.fromList changes}

-- The face with these card types and subtypes.
typed :: [CardType.CardType] -> [Subtype.Subtype] -> Face.Face Card.Card -> Face.Face Card.Card
typed types subtypes f = f {Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.fromList types) subtypes}

-- A triggered ability on this event, of one mode.
triggered :: TriggerCondition.TriggerCondition -> [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [(SlotName.SlotName, TargetSlot.TargetSlot)] -> TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
triggered event clauses slots = TriggeredAbility.MkTriggeredAbility event (payload clauses slots) Nothing InterveningCheck.OnTriggerAndResolution Nothing TriggerLimit.Unlimited Set.empty Nothing []

-- A clause that always happens, of these instructions.
clause :: [Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)
clause effects = Clause.MkClause Nothing Nothing Nothing Optionality.Mandatory Nothing False (Seq.fromList effects)

-- A payload of one mode, of these clauses and target slots.
payload :: [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [(SlotName.SlotName, TargetSlot.TargetSlot)] -> Modal.Modal Card.Card (GrantedAbility.GrantedAbility Card.Card)
payload clauses slots = Modal.MkModal (Seq.singleton (Mode.MkMode (Seq.fromList clauses) (Map.fromList slots))) (ModeSelection.ChooseExactly 1) ModeMemory.NoMemory ModeListing.Bulleted Seq.empty

-- An instant named Spark whose spell is this payload.
spell :: [Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card)] -> [(SlotName.SlotName, TargetSlot.TargetSlot)] -> Card.Card
spell clauses slots = withFace (\f -> f {Face.spell = payload clauses slots, Face.typeLine = TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Instant) []})

-- An activated ability of this cost and the one instruction.
activated :: Cost.Cost Keyword.Keyword -> Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card) -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
activated cost e = ActivatedAbility.MkActivatedAbility cost [] [] Nothing (payload [clause [e]] []) [] (Activator.Related PlayerRelation.You) Nothing Nothing Nothing Copyability.Copyable Nothing

-- A normal card of one face named Spark, changed as given.
withFace :: (Face.Face Card.Card -> Face.Face Card.Card) -> Card.Card
withFace change = Card.MkCard Layout.Normal (NonEmpty.singleton (change (blank []))) False False Nothing

-- A card of the given layout whose faces carry the given keywords and nothing
-- else.
card :: (Stack.HasCallStack) => Layout.Layout -> [[Keyword.Keyword]] -> Card.Card
card layout keywords =
  Card.MkCard
    { Card.layout = layout,
      Card.synthetic = False,
      Card.unCard = False,
      Card.variant = Nothing,
      Card.faces = NonEmpty.fromList (fmap blank keywords)
    }

-- A face named Spark of no type, carrying these keywords and nothing else.
blank :: [Keyword.Keyword] -> Face.Face Card.Card
blank ks = Oracle.Face.bare (CardName.MkCardName (Text.pack "Spark")) Nothing Nothing Set.empty (TypeLine.MkTypeLine Set.empty Set.empty []) Nothing Nothing (Map.fromList (fmap (\k -> (k, 1)) ks))
